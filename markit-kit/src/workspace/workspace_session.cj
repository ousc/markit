package markit_kit.workspace

import std.collection.{ArrayList, HashMap, HashSet}
import std.fs.Path
import markit_kit.config.ConfigLoader
import markit.plugins.i18n.config.I18nConfig
import markit.core.editing.EditingTextEdit
import markit.core.incremental.EditingFlushResult
import markit_kit.workspace.discovery.{DiscoveredProject, WorkspaceDiscovery, WorkspaceLanguageState}
import markit_kit.utils.{FileHandler, PathUtils}

public class WorkspaceOpenResult {
    private let owners: Array<DiscoveredProject>
    public let document: ?WorkspaceDocument
    public let projectKey: ?String
    public prop candidates: Array<DiscoveredProject> { get() { return owners.clone() } }
    public prop requiresChoice: Bool { get() { return document.isNone() && owners.size > 1 } }
    public WorkspaceOpenResult(document: ?WorkspaceDocument, projectKey: ?String, candidates: Array<DiscoveredProject>) {
        this.document = document; this.projectKey = projectKey; owners = candidates.clone()
    }
}
public class WorkspaceSession {
    private let roots: Array<String>
    private let assetRoot: String
    private let reader: (String) -> String
    private var descriptors: Array<DiscoveredProject> = []
    private let projectsByKey = HashMap<String, WorkspaceProject>()
    private let documentProjects = HashMap<String, String>()
    private let choices = HashMap<String, String>()
    private let suppliedText = HashMap<String, String>()
    // Explicit file inputs survive until a newer event supplies or clears them.
    // Disk notifications omit text and do not retain a copy of the file.
    private let fileText = HashMap<String, String>()
    private let reads = HashMap<String, Int64>()
    private let parses = HashMap<String, Int64>()
    private let dirtyFiles = HashSet<String>()
    private let fileVersions = HashMap<String, Int64>()
    private let configurationText = HashMap<String, String>()
    private var closed: Bool = false
    public prop projects: Array<DiscoveredProject> { get() { return descriptors.clone() } }
    public WorkspaceSession(roots: Array<String>, assetRoot!: String = "",
        readText!: (String) -> String = { path: String => FileHandler.readFileContent(path) }) {
        this.roots = roots.clone(); this.assetRoot = assetRoot; reader = readText
        descriptors = WorkspaceDiscovery.discover(roots, readText: { path => readEffective(path) })
    }
    private func requireOpen(): Unit { if (closed) { throw IllegalStateException("Workspace is closed") } }
    private func readEffective(uri: String): String {
        let key = WorkspacePaths.key(uri)
        if (let Some(value) <- suppliedText.get(key)) { return value }
        if (let Some(value) <- configurationText.get(key)) { return value }
        for ((_, project) in projectsByKey) { if (let Some(value) <- project.sourceText(uri)) { return value } }
        if (let Some(value) <- fileText.get(key)) { return value }
        reads[key] = (reads.get(key) ?? 0) + 1
        let text = reader(WorkspacePaths.filePath(uri))
        if (isConfigurationPath(uri)) { configurationText[key] = text }
        return text
    }
    private func recordParse(uri: String): Unit { let key = WorkspacePaths.key(uri); parses[key] = (parses.get(key) ?? 0) + 1 }
    private func replaceFileText(key: String, text: ?String): Unit {
        if (let Some(value) <- text) { fileText[key] = value } else { fileText.remove(key) }
    }
    public func fileReadCount(uri: String): Int64 { return reads.get(WorkspacePaths.key(uri)) ?? 0 }
    public func fileParseCount(uri: String): Int64 { return parses.get(WorkspacePaths.key(uri)) ?? 0 }
    public func resetWorkCounts(): Unit { reads.clear(); parses.clear() }
    public func open(uri: String, text!: ?String = None, projectKey!: ?String = None,
        isCurrent!: () -> Bool = { => true }): WorkspaceOpenResult {
        requireOpen(); let path = WorkspacePaths.filePath(uri); let key = WorkspacePaths.key(path)
        if (let Some(value) <- text) { suppliedText[key] = value }
        try {
            let candidates = WorkspaceDiscovery.owners(descriptors, path, readText: { file => readEffective(file) })
            var selected: ?DiscoveredProject = None
            if (candidates.size == 1) { selected = Some(candidates[0]) }
            let preferred = if (projectKey.isSome()) { projectKey } else { choices.get(key) }
            if (let Some(preference) <- preferred) {
                for (candidate in candidates) { if (candidate.key == preference) { selected = Some(candidate); break } }
                if (projectKey.isSome() && selected.map({ value => value.key == preference }) != Some(true)) {
                    throw IllegalArgumentException("Selected project is not an owner of this document")
                }
            }
            if (selected.isNone()) { return WorkspaceOpenResult(None, None, candidates) }
            let project = selected.getOrThrow(); choices[key] = project.key
            if (!projectsByKey.contains(project.key)) {
                let saved = WorkspaceLanguageState.load(project)
                let base = project.variants[0].config.i18n.target
                let language = saved ?? base
                projectsByKey[project.key] = WorkspaceProject(project, language, assetRoot,
                    { file => readEffective(file) }, { file => recordParse(file) })
            }
            let context = projectsByKey.get(project.key).getOrThrow()
            let document = context.openDocument(path, supplied: text, isCurrent: isCurrent)
            documentProjects[document.documentId] = project.key
            if (text.isSome()) { dirtyFiles.add(key) }
            return WorkspaceOpenResult(Some(document), Some(project.key), candidates)
        } finally { suppliedText.remove(key) }
    }
    private func projectFor(documentId: String): WorkspaceProject {
        requireOpen(); return projectsByKey.get(documentProjects.get(documentId).getOrThrow()).getOrThrow()
    }
    public func change(documentId: String, expectedVersion: Int64, edits: Array<EditingTextEdit>): Int64 {
        let context = projectFor(documentId); let document = context.find(documentId).getOrThrow()
        let accepted = document.change(expectedVersion, edits)
        dirtyFiles.add(context.sourceKey(documentId)); return accepted
    }
    public func flush(documentId: String): EditingFlushResult {
        let context = projectFor(documentId); let result = context.find(documentId).getOrThrow().flush()
        if (result.committed) { context.afterFlush(documentId) }; return result
    }
    public func render(documentId: String, isCurrent!: () -> Bool = { => true }): ?String {
        let context = projectFor(documentId); context.settleLinks()
        return context.find(documentId).getOrThrow().renderIfCurrent(isCurrent: isCurrent)
    }
    public func closeDocument(documentId: String): Unit {
        let context = projectFor(documentId); dirtyFiles.remove(context.sourceKey(documentId))
        context.closeDocument(documentId); documentProjects.remove(documentId)
    }
    // One coalesced notification batch. A disk version never overwrites an
    // acknowledged editor buffer; an exact saved echo only marks that buffer
    // clean. Versions are kept separately from document source versions.
    public func files(events: Array<WorkspaceFileEvent>): Array<String> {
        requireOpen(); let notified = HashSet<String>()
        for (event in events) {
            let path = WorkspacePaths.filePath(event.uri); let key = WorkspacePaths.key(path)
            if (event.version <= (fileVersions.get(key) ?? -1)) { continue }
            var incoming: ?String = event.text
            if (event.kind != "deleted" && incoming.isNone()) {
                reads[key] = (reads.get(key) ?? 0) + 1; incoming = Some(reader(path))
            }
            let oldConfig = event.oldUri.map({ old => isConfigurationPath(old) }) ?? false
            if (isConfigurationPath(path) || oldConfig) {
                if (let Some(content) <- incoming) { suppliedText[key] = content }
                try {
                    let known = knownVariantProject(path)
                    if (event.kind == "changed" && known.isSome() && incoming.isSome()) {
                        for (id in config(known.getOrThrow().key, path, incoming.getOrThrow())) { notified.add(id) }
                    } else { rediscoverConfigurationDirectory(path) }
                    if (let Some(content) <- incoming) { configurationText[key] = content }
                    if (event.kind == "deleted") { configurationText.remove(key) }
                    if (let Some(oldPath) <- event.oldUri) { configurationText.remove(WorkspacePaths.key(oldPath)); fileVersions[WorkspacePaths.key(oldPath)] = event.version }
                    fileVersions[key] = event.version
                } finally { suppliedText.remove(key) }
                continue
            }
            if (dirtyFiles.contains(key)) {
                var identical = false
                if (let Some(content) <- incoming) {
                    for ((_, context) in projectsByKey) {
                        if (let Some(current) <- context.sourceText(path)) { identical = identical || current == content }
                    }
                }
                if (identical) { dirtyFiles.remove(key); replaceFileText(key, event.text) }
                fileVersions[key] = event.version; continue
            }
            if (let Some(content) <- incoming) { suppliedText[key] = content }
            try {
                var knownBody = false; var summary = false
                if (event.kind == "changed") {
                    for ((_, context) in projectsByKey) {
                        summary = summary || context.isSummary(path)
                        knownBody = knownBody || (context.ownsKnownFile(path) && !context.isSummary(path))
                    }
                }
                // Content changes cannot change the already indexed URI's
                // project membership. Structural/Summary notifications retain
                // the original discovery scorer and dirty-buffer reader.
                let owners = if (knownBody && !summary) { Array<DiscoveredProject>() }
                    else { WorkspaceDiscovery.owners(descriptors, path, readText: { file => readEffective(file) }) }
                let ownerKeys = HashSet<String>(); for (owner in owners) { ownerKeys.add(owner.key) }
                let actual = WorkspaceFileEvent(path, event.version, kind: event.kind, oldUri: event.oldUri, text: incoming)
                for ((projectKey, context) in projectsByKey) {
                    let oldKnown = event.oldUri.map({ old => context.ownsKnownFile(old) }) ?? false
                    if (!context.ownsKnownFile(path) && !ownerKeys.contains(projectKey) && !oldKnown) { continue }
                    if (event.kind == "renamed") {
                        let oldPath = event.oldUri.getOrThrow()
                        if (!dirtyFiles.contains(WorkspacePaths.key(oldPath)) && context.ownsKnownFile(oldPath)) {
                            context.applyFileEvent(WorkspaceFileEvent(oldPath, event.version, kind: "deleted"))
                        }
                    }
                    context.applyFileEvent(actual)
                }
                fileVersions[key] = event.version
                if (event.kind == "deleted") { fileText.remove(key) } else { replaceFileText(key, event.text) }
                if (let Some(oldPath) <- event.oldUri) {
                    let oldKey = WorkspacePaths.key(oldPath)
                    fileVersions[oldKey] = event.version; fileText.remove(oldKey)
                }
            } finally { suppliedText.remove(key) }
        }
        for (id in takeInvalidatedDocuments()) { notified.add(id) }
        let result = ArrayList<String>(); for (id in notified) { result.add(id) }; return result.toArray()
    }
    public func takeInvalidatedDocuments(): Array<String> {
        requireOpen(); let result = ArrayList<String>(); let seen = HashSet<String>()
        for ((_, project) in projectsByKey) {
            for (id in project.takeInvalidatedDocuments()) {
                if (documentProjects.contains(id) && project.find(id).isSome() && seen.add(id)) { result.add(id) }
            }
        }
        return result.toArray()
    }
    private func isConfigurationPath(uri: String): Bool {
        let name = Path(WorkspacePaths.filePath(uri)).fileName.toAsciiLower()
        return name == "markit.json" || (name.startsWith("markit.") && name.endsWith(".json"))
    }
    private func knownVariantProject(path: String): ?DiscoveredProject {
        let key = WorkspacePaths.key(path)
        for (project in descriptors) {
            for (variant in project.variants) { if (WorkspacePaths.key(variant.configPath) == key) { return Some(project) } }
        }
        return None
    }
    private func rediscoverConfigurationDirectory(path: String): Unit {
        let directory = WorkspacePaths.filePath(Path(path).parent.toString())
        var ownerRoot: ?String = None
        for (root in roots) { if (WorkspacePaths.inside(root, directory)) { ownerRoot = Some(WorkspacePaths.filePath(root)); break } }
        if (ownerRoot.isNone()) { return }
        let root = ownerRoot.getOrThrow(); let next = ArrayList<DiscoveredProject>()
        for (project in descriptors) { if (!WorkspacePaths.inside(directory, project.directory)) { next.add(project) } }
        for (project in WorkspaceDiscovery.discover([directory], readText: { file => readEffective(file) })) {
            let id = PathUtils.calculateRelativePath(Path(root).join("__workspace__.md").toString(), project.configPath)
            next.add(DiscoveredProject(root, project.directory, project.configPath, id, project.title, project.languages, project.variants))
        }
        let changed = ArrayList<(WorkspaceProject, DiscoveredProject)>()
        var committed = false
        try {
            for (project in next) {
                if (let Some(context) <- projectsByKey.get(project.key)) {
                    changed.add((context, context.descriptor)); context.configure(project)
                }
            }
            // Removed configurations stop owning new opens. Their already
            // accepted editor documents retain the last valid instance until
            // explicit close, so deleting a config never discards user input.
            descriptors = next.toArray(); committed = true
        } finally {
            if (!committed) { for ((context, previous) in changed) { context.configure(previous) } }
        }
    }
    private func descriptorFor(projectKey: String): DiscoveredProject {
        for (project in descriptors) { if (project.key == projectKey) { return project } }
        throw IllegalArgumentException("Unknown workspace project")
    }
    public func config(projectKey: String, configPath: String, content: String): Array<String> {
        requireOpen(); let previous = descriptorFor(projectKey); let path = WorkspacePaths.filePath(configPath)
        if (WorkspacePaths.key(Path(path).parent.toString()) != WorkspacePaths.key(previous.directory) || !isConfigurationPath(path)) {
            throw IllegalArgumentException("Configuration is outside this project's configuration directory")
        }
        var known = false
        for (variant in previous.variants) { if (WorkspacePaths.key(variant.configPath) == WorkspacePaths.key(path)) { known = true; break } }
        if (!known) { throw IllegalArgumentException("Configuration is not a known variant; use a structural file notification") }
        ConfigLoader.fromContent(content)
        let key = WorkspacePaths.key(path); suppliedText[key] = content
        try {
            let next = WorkspaceDiscovery.refresh(previous, readText: { file => readEffective(file) })
            if (let Some(context) <- projectsByKey.get(projectKey)) { context.configure(next) }
            descriptors = Array<DiscoveredProject>(descriptors.size, { i => if (descriptors[i].key == projectKey) { next } else { descriptors[i] } })
            configurationText[key] = content
            return takeInvalidatedDocuments()
        } finally { suppliedText.remove(key) }
    }
    public func projectLanguage(projectKey: String): String {
        requireOpen()
        if (let Some(project) <- projectsByKey.get(projectKey)) { return project.language }
        let project = descriptorFor(projectKey)
        return WorkspaceLanguageState.load(project) ?? project.variants[0].config.i18n.target
    }
    public func setLanguage(projectKey: String, language: String): Unit {
        requireOpen()
        if (I18nConfig.validateLanguageId(language).isNone()) { throw IllegalArgumentException("Invalid I18n target language: ${language}") }
        if (let Some(project) <- projectsByKey.get(projectKey)) { project.setLanguage(language) }
        else { WorkspaceLanguageState.save(descriptorFor(projectKey), language) }
    }
    public func closeProject(projectKey: String): Unit {
        requireOpen()
        if (let Some(context) <- projectsByKey.get(projectKey)) {
            for (id in context.documentIds()) { dirtyFiles.remove(context.sourceKey(id)); documentProjects.remove(id) }
            context.close(); projectsByKey.remove(projectKey)
        }
    }
    public func close(): Unit {
        if (closed) { return }
        for ((_, context) in projectsByKey) { context.close() }
        projectsByKey.clear(); documentProjects.clear(); choices.clear(); suppliedText.clear(); fileText.clear()
        dirtyFiles.clear(); fileVersions.clear(); configurationText.clear(); closed = true
    }
}
