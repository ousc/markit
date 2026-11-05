package markit_kit.workspace

import std.collection.{ArrayList, HashMap, HashSet}
import markit.Markit
import std.fs.{Path, exists}
import markit.core.editing.{EditingTextEdit, EditingRange, EditableSourceVersion}
import markit.core.nodes.DocumentNode
import markit.plugins.standard.block.heading.HeadingNumberingConfig
import markit.plugins.standard.block.fenced_code_block.FencedCodeBlockConfig
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.standard.inline.link.{HeadingInfo, LinkConfig}
import markit.plugins.toc.Toc
import markit_kit.workspace.discovery.{DiscoveredProject, WorkspaceLanguageState}
import markit_kit.models.{SummaryConfig, SummaryOptions}
import markit_kit.services.SummaryParser
import markit_kit.utils.{FileHandler, CliMarkitFactory, PathUtils}

public class WorkspaceProject {
    public var descriptor: DiscoveredProject
    public var profile: WorkspaceProfile
    public var index: WorkspaceProjectIndex
    private var numbering: WorkspaceNumberingOrder
    private let documents = HashMap<String, WorkspaceDocument>()
    private let sources = HashMap<String, String>()
    private let summaries = HashSet<String>()
    private var summaryValues = HashMap<String, SummaryConfig>()
    private let readText: (String) -> String
    private let parsed: (String) -> Unit
    private let assetRoot: String
    private let pendingViews = HashSet<String>()
    private let deferredLinks = HashMap<String, HashSet<Int64>>()
    private var ready: Bool = false
    private var orderedFiles: Array<String> = []
    public prop language: String { get() { return profile.language } }
    public prop retainedDocuments: Int64 { get() { return documents.size } }
    public WorkspaceProject(descriptor: DiscoveredProject, language: String, assetRoot: String,
        readText: (String) -> String, parsed: (String) -> Unit) {
        let selected = WorkspaceProfile(descriptor, language, assetRoot)
        this.descriptor = descriptor; profile = selected; index = WorkspaceProjectIndex([])
        numbering = WorkspaceNumberingOrder(selected.render.headingNumberingConfig.getOrThrow(), selected.render.headingResetFor)
        this.readText = readText; this.parsed = parsed; this.assetRoot = assetRoot
    }
    private func idFor(uri: String): String { return descriptor.key + "\n" + WorkspacePaths.key(uri) }
    private func pageFor(uri: String): String {
        let relative = if (exists(uri)) { FileHandler.getRelativePath(uri, profile.inputRoot) }
            else { PathUtils.calculateRelativePath(Path(profile.inputRoot).join("__workspace__.md").toString(), uri) }
        return SummaryOptions.pagePath(relative)
    }
    internal func sourceKey(documentId: String): String { return WorkspacePaths.key(sources.get(documentId).getOrThrow()) }
    public func documentIds(): Array<String> {
        let result = ArrayList<String>(); for ((_, document) in documents) { result.add(document.documentId) }; return result.toArray()
    }
    public func find(documentId: String): ?WorkspaceDocument {
        for ((_, document) in documents) { if (document.documentId == documentId) { return Some(document) } }; return None
    }
    public func sourceText(uri: String): ?String {
        if (let Some(document) <- documents.get(WorkspacePaths.key(uri))) {
            let source = document.session.source.current
            return Some(source.sliceBytes(0, source.byteLength))
        }; return None
    }
    private func remember(uri: String, document: WorkspaceDocument): Unit {
        documents[WorkspacePaths.key(uri)] = document; sources[document.documentId] = WorkspacePaths.filePath(uri)
    }
    private func parseIndex(uri: String, text: String, summary: Bool): DocumentNode {
        let page = pageFor(uri)
        let link = LinkConfig(fileTree: Some(WorkspaceFileTree(index)), currentFilePath: page)
        let parser = CliMarkitFactory.buildWorkspaceIndex(profile.render, link, page, summary)
        parsed(uri)
        return CliMarkitFactory.documentOf(parser.parse(text))
    }
    private func indexFile(uri: String, text: String): Unit {
        let page = pageFor(uri)
        let headings = Toc.extractDetailedHeadingList(parseIndex(uri, text, false))
        let values = Array<HeadingInfo>(headings.size, { at =>
            let (title, level, _, slug) = headings[at]; HeadingInfo(title, slug, page, level)
        })
        index.replaceHeadings(page, values)
        let id = idFor(uri)
        let levels = Array<Int64>(values.size, { at => values[at].level })
        if (numbering.contains(id)) { noteCounters(numbering.updateHeadings(id, levels)) }
        else { numbering.appendHeadings(id, uri, levels, numbering.initialForNext(uri)) }
    }
    private func appFor(page: String, summary: Bool, initial: Array<Int64>): Markit {
        let link = LinkConfig(fileTree: Some(WorkspaceFileTree(index)), currentFilePath: page)
        return if (summary) { CliMarkitFactory.build(profile.render, linkConfig: Some(link), currentPagePath: page,
            headingNumberingOverride: HeadingNumberingConfig(enabled: false), htmlInlineMarkdownParsing: false) }
            else { profile.createApp(index, page, initial) }
    }
    private func makeDocument(uri: String, text: String, summary: Bool, indexed!: Bool = true): WorkspaceDocument {
        let page = pageFor(uri)
        let initial = if (numbering.contains(idFor(uri))) { numbering.input(idFor(uri)) } else { numbering.initialForNext(uri) }
        let link = LinkConfig(fileTree: Some(WorkspaceFileTree(index)), currentFilePath: page)
        let app = appFor(page, summary, initial)
        parsed(uri)
        let contributes = indexed && !summary
        let document = WorkspaceDocument(idFor(uri), page, text, app, index, linkConfig: link,
            contributeHeadings: contributes, fencedConfig: Some(profile.fencedConfig))
        document.bindInitialHeadingConfiguration(CliMarkitFactory.withHeadingState(
            if (summary) { HeadingNumberingConfig(enabled: false) } else { profile.render.headingNumberingConfig.getOrThrow() },
            if (summary) { CliMarkitFactory.defaultHeadingState(profile.render) } else { initial }))
        remember(uri, document)
        if (contributes) {
            if (numbering.contains(document.documentId)) { numbering.attach(document); noteCounters(numbering.update(document.documentId)) }
            else { numbering.append(document, initial, sourcePath: uri) }
        }
        return document
    }
    private func readSummary(uri: String): ?SummaryConfig {
        let key = WorkspacePaths.key(uri)
        if (let Some(document) <- documents.get(key)) {
            document.setHeadingContribution(false)
            let snapshot = document.snapshot()
            try {
                let root = (snapshot.tree.materializeLegacy() as DocumentNode).getOrThrow()
                return Some(SummaryParser.projectDocument(root, includeHomepage: false))
            } finally { snapshot.release() }
        }
        if (let Some(value) <- summaryValues.get(key)) { return Some(value) }
        let content = readText(uri)
        if (content.trimAscii().isEmpty()) { return None }
        let value = SummaryParser.projectDocument(parseIndex(uri, content, true), includeHomepage: false)
        summaryValues[key] = value
        return Some(value)
    }
    private func collectFiles(): Array<String> {
        let result = ArrayList<String>(); let seen = HashSet<String>(); var drafts = false
        for (entry in profile.summary.entries) {
            if (entry.file.isEmpty()) { continue }
            let uri = WorkspacePaths.filePath(Path(profile.inputRoot).join(entry.file).toString())
            if (!WorkspacePaths.inside(descriptor.workspaceRoot, uri)) { continue }
            summaries.add(WorkspacePaths.key(uri))
        }
        for (entry in profile.summary.entries) {
            if (entry.file.isEmpty()) { continue }
            drafts = drafts || entry.showDrafts
            let uri = WorkspacePaths.filePath(Path(profile.inputRoot).join(entry.file).toString())
            if (!WorkspacePaths.inside(descriptor.workspaceRoot, uri)) { continue }
            let value = try { readSummary(uri) } catch (error: Exception) {
                if (profile.summary.explicit) { throw error }; drafts = true; continue
            }
            if (value.isNone()) {
                if (profile.summary.explicit) { throw IllegalArgumentException("Summary '${entry.file}' is empty") }
                drafts = true; continue
            }
            let options = SummaryOptions(file: entry.file, showDrafts: entry.showDrafts, explicit: profile.summary.explicit)
            for (file in SummaryParser.collectConfiguredFiles(profile.inputRoot, options, value.getOrThrow(),
                includeFile: { file => WorkspacePaths.inside(descriptor.workspaceRoot, file) })) {
                let path = WorkspacePaths.filePath(file); let key = WorkspacePaths.key(path)
                if (!summaries.contains(key) && seen.add(key)) { result.add(path) }
            }
        }
        if (drafts) {
            // route_prefix may point at an ancestor. Inventory only the actual
            // intersection instead of walking that ancestor's unrelated tree.
            let draftRoot = if (WorkspacePaths.inside(descriptor.workspaceRoot, profile.inputRoot)) { profile.inputRoot }
                else if (WorkspacePaths.inside(profile.inputRoot, descriptor.workspaceRoot)) { descriptor.workspaceRoot } else { "" }
            for (file in if (draftRoot.isEmpty()) { Array<String>() } else { FileHandler.collectInputFiles(draftRoot) }) {
                let path = WorkspacePaths.filePath(file); let key = WorkspacePaths.key(path)
                if (!summaries.contains(key) && seen.add(key)) { result.add(path) }
            }
        }
        return result.toArray()
    }
    private func initialize(activeUri: String, supplied: ?String, isCurrent: () -> Bool): Unit {
        var committed = false
        try {
            let files = collectFiles(); orderedFiles = files
            let activeKey = WorkspacePaths.key(activeUri)
            for (file in files) { index.addFile(pageFor(file)) }
            for (file in files) {
                if (!isCurrent()) { throw IllegalStateException("Workspace open was cancelled") }
                if (WorkspacePaths.key(file) == activeKey) { makeDocument(file, supplied ?? readText(file), false) }
                else { indexFile(file, readText(file)) }
            }
            if (!isCurrent()) { throw IllegalStateException("Workspace open was cancelled") }
            settleLinks(); ready = true; committed = true
        } finally {
            if (!committed) {
                close()
                summaries.clear(); summaryValues.clear(); orderedFiles = []
                index = WorkspaceProjectIndex([])
                numbering = WorkspaceNumberingOrder(profile.render.headingNumberingConfig.getOrThrow(), profile.render.headingResetFor)
            }
        }
    }
    public func openDocument(uri: String, supplied!: ?String = None, isCurrent!: () -> Bool = { => true }): WorkspaceDocument {
        let path = WorkspacePaths.filePath(uri); let key = WorkspacePaths.key(path)
        if (!WorkspacePaths.inside(descriptor.workspaceRoot, path)) { throw IllegalArgumentException("Document is outside this project's workspace") }
        if (!ready) { initialize(path, supplied, isCurrent) }
        let document = if (let Some(existing) <- documents.get(key)) { existing }
            // Discovery considers all language variants. An explicitly opened
            // page may belong to the project while hidden in the current menu.
            else { makeDocument(path, supplied ?? readText(path), summaries.contains(key), indexed: numbering.contains(idFor(path))) }
        if (let Some(text) <- supplied) {
            let source = document.session.source.current
            if (source.byteLength != text.size || source.sliceBytes(0, source.byteLength) != text) {
                document.change(document.sourceVersion, [EditingTextEdit(EditingRange(0, source.byteLength), text)])
                let result = document.flush()
                if (!result.committed) { throw IllegalArgumentException(result.reason) }
                if (!summaries.contains(key)) { noteCounters(numbering.update(document.documentId)) }
            }
        }
        settleLinks(); return document
    }
    private func noteCounters(changed: Array<String>): Unit { for (id in changed) { pendingViews.add(id) } }
    internal func takeInvalidatedDocuments(): Array<String> {
        let result = ArrayList<String>(); for (id in pendingViews) { result.add(id) }; pendingViews.clear(); return result.toArray()
    }
    public func afterFlush(documentId: String): Unit {
        pendingViews.add(documentId)
        let uri = sources.get(documentId).getOrThrow()
        if (summaries.contains(WorkspacePaths.key(uri))) { refreshStructure() }
        else { if (numbering.contains(documentId)) { noteCounters(numbering.update(documentId)) }; settleLinks() }
    }
    internal func isSummary(uri: String): Bool { return summaries.contains(WorkspacePaths.key(uri)) }
    internal func ownsKnownFile(uri: String): Bool {
        let key = WorkspacePaths.key(uri)
        if (summaries.contains(key) || documents.contains(key)) { return true }
        for (file in orderedFiles) { if (WorkspacePaths.key(file) == key) { return true } }; return false
    }
    private func incomingBoundary(text: String, at: Int64): Bool {
        return at == 0 || at == text.size || text[at] < 0x80 || text[at] >= 0xC0
    }
    // Filesystem notifications provide one complete new file, unlike normal
    // editor ranges. Compare only that file in bounded windows; never join the
    // old rope or feed an artificial whole-document replacement to the parser.
    private func diskPrefix(source: EditableSourceVersion, text: String): Int64 {
        let limit = if (source.byteLength < text.size) { source.byteLength } else { text.size }
        var start: Int64 = 0
        while (start < limit) {
            var end = if (start + 1024 < limit) { start + 1024 } else { limit }
            while (end > start && source.coordinateAtByte(end).isNone()) { end -= 1 }
            if (end == start) { break }
            let window = source.sliceBytes(start, end); var at: Int64 = 0
            while (at < window.size && window[at] == text[start + at]) { at += 1 }
            start += at
            if (at < window.size) { break }
        }
        while (start > 0 && (source.coordinateAtByte(start).isNone() || !incomingBoundary(text, start))) { start -= 1 }
        return start
    }
    private func diskEnds(source: EditableSourceVersion, text: String, prefix: Int64): (Int64, Int64) {
        var oldEnd = source.byteLength; var nextEnd = text.size
        while (oldEnd > prefix && nextEnd > prefix) {
            var width: Int64 = 1024
            if (oldEnd - prefix < width) { width = oldEnd - prefix }
            if (nextEnd - prefix < width) { width = nextEnd - prefix }
            var begin = oldEnd - width
            while (begin < oldEnd && source.coordinateAtByte(begin).isNone()) { begin += 1 }
            if (begin == oldEnd) { break }
            let window = source.sliceBytes(begin, oldEnd); var kept: Int64 = 0
            while (kept < window.size && window[window.size - kept - 1] == text[nextEnd - kept - 1]) { kept += 1 }
            oldEnd -= kept; nextEnd -= kept
            if (kept < window.size) { break }
        }
        // The common suffix may start inside a shared UTF-8 byte sequence.
        // Expand both ends together until both strings are scalar-aligned.
        while (source.coordinateAtByte(oldEnd).isNone() || !incomingBoundary(text, nextEnd)) { oldEnd += 1; nextEnd += 1 }
        return (oldEnd, nextEnd)
    }
    private func applyStoredText(uri: String, text: String): Unit {
        if (let Some(document) <- documents.get(WorkspacePaths.key(uri))) {
            let source = document.session.source.current
            let prefix = diskPrefix(source, text)
            if (prefix == source.byteLength && prefix == text.size) { return }
            let (oldEnd, nextEnd) = diskEnds(source, text, prefix)
            document.change(document.sourceVersion, [EditingTextEdit(EditingRange(prefix, oldEnd), text[prefix..nextEnd])])
            let result = document.flush()
            if (!result.committed) { throw IllegalStateException(result.reason) }
            pendingViews.add(document.documentId)
            if (numbering.contains(document.documentId)) { noteCounters(numbering.update(document.documentId)) }
        }
    }
    internal func applyFileEvent(event: WorkspaceFileEvent): Unit {
        let key = WorkspacePaths.key(event.uri)
        let summary = isSummary(event.uri)
        if (summary) { summaryValues.remove(key) }
        if (event.kind == "deleted") {
            if (summary) { closeDocument(idFor(event.uri)) }
            refreshStructure(); return
        }
        // Only this changed file is read. Unchanged page sources remain in
        // their live sessions or their primitive indexed summaries.
        if (ownsKnownFile(event.uri)) {
            let text = event.text ?? readText(event.uri)
            if (documents.contains(key)) { applyStoredText(event.uri, text) }
            else if (!summary) { indexFile(event.uri, text) }
            if (event.kind == "changed" && !summary) { settleLinks(); return }
        }
        refreshStructure()
    }
    private func refreshStructure(): Unit {
        let next = collectFiles(); let nextKeys = HashSet<String>()
        for (uri in next) { nextKeys.add(WorkspacePaths.key(uri)) }
        for (uri in orderedFiles) {
            if (nextKeys.contains(WorkspacePaths.key(uri))) { continue }
            let id = idFor(uri); noteCounters(numbering.remove(id))
            if (let Some(document) <- documents.get(WorkspacePaths.key(uri))) {
                document.setHeadingContribution(false)
            } else { index.removeFile(pageFor(uri)) }
        }
        for (uri in next) { index.addFile(pageFor(uri)) }
        for (uri in next) {
            let key = WorkspacePaths.key(uri); let id = idFor(uri)
            if (numbering.contains(id)) { continue }
            let initial = numbering.initialForNext(uri)
            if (let Some(document) <- documents.get(key)) {
                document.setHeadingContribution(true); bindHeadingEntry(document, initial)
                numbering.append(document, initial, sourcePath: uri)
            } else { indexFile(uri, readText(uri)) }
        }
        orderedFiles = next
        noteCounters(numbering.reorder(Array<String>(next.size, { i => idFor(next[i]) })))
        index.reorderFiles(Array<String>(next.size, { i => pageFor(next[i]) }))
        settleLinks()
    }
    private func sameNumbering(a: HeadingNumberingConfig, b: HeadingNumberingConfig): Bool {
        if (a.enabled != b.enabled || a.maxDepth != b.maxDepth || a.includeInHtml != b.includeInHtml ||
            a.separator != b.separator || a.resetBeforeParse != b.resetBeforeParse) { return false }
        let x = a.startFrom; let y = b.startFrom
        for (i in 0..6) { if (x[i] != y[i]) { return false } }; return true
    }
    private func bindHeadingEntry(document: WorkspaceDocument, initial: Array<Int64>, summary!: Bool = false): Unit {
        let next = CliMarkitFactory.withHeadingState(if (summary) { HeadingNumberingConfig(enabled: false) }
            else { profile.render.headingNumberingConfig.getOrThrow() }, initial)
        let current = document.headingConfiguration()
        if (!sameNumbering(current, next)) { document.configureHeadingNumbering(next); pendingViews.add(document.documentId); return }
        let starts = current.startFrom
        let old = current.initialCounters ?? Array<Int64>(6, { i => starts[i] - 1 })
        for (i in 0..6) { if (old[i] != initial[i]) { document.setCounters(initial); pendingViews.add(document.documentId); return } }
    }
    private func sameStrings(a: Array<String>, b: Array<String>): Bool {
        if (a.size != b.size) { return false }; for (i in 0..a.size) { if (a[i] != b[i]) { return false } }; return true
    }
    private func sameFences(a: FencedCodeBlockConfig, b: FencedCodeBlockConfig): Bool {
        if (a.enableGroup != b.enableGroup || a.theme != b.theme || a.lightTheme != b.lightTheme || a.darkTheme != b.darkTheme ||
            a.enableCodehl != b.enableCodehl || a.enableMermaid != b.enableMermaid || a.targetLanguage != b.targetLanguage || a.autoAnchor != b.autoAnchor ||
            !sameStrings(a.codehlGrammarDirs, b.codehlGrammarDirs) || !sameStrings(a.codehlThemeDirs, b.codehlThemeDirs) ||
            a.codehlLanguages.size != b.codehlLanguages.size || a.codehlAliases.size != b.codehlAliases.size) { return false }
        for (i in 0..a.codehlLanguages.size) {
            let x = a.codehlLanguages[i]; let y = b.codehlLanguages[i]
            if (x.language != y.language || x.grammar != y.grammar || !sameStrings(x.aliases, y.aliases)) { return false }
        }
        for (i in 0..a.codehlAliases.size) {
            let x = a.codehlAliases[i]; let y = b.codehlAliases[i]
            if (x.alias != y.alias || x.language != y.language) { return false }
        }
        return true
    }
    private func samePreview(a: WorkspaceProfile, b: WorkspaceProfile, ignoreFences!: Bool = false): Bool {
        if (a.inputRoot != b.inputRoot || a.language != b.language || a.config.i18n.default != b.config.i18n.default ||
            (!ignoreFences && !sameFences(a.fencedConfig, b.fencedConfig)) || a.config.codeBlock.autoAnchor != b.config.codeBlock.autoAnchor || a.config.heading.closable != b.config.heading.closable ||
            a.config.heading.number.enabled != b.config.heading.number.enabled || a.config.heading.number.resetFor != b.config.heading.number.resetFor ||
            a.config.list.autoAnchor != b.config.list.autoAnchor || a.config.math.autoAnchor != b.config.math.autoAnchor ||
            a.config.table.autoAnchor != b.config.table.autoAnchor || a.config.table.threeLine != b.config.table.threeLine ||
            a.config.block.autoAnchor != b.config.block.autoAnchor || a.summary.explicit != b.summary.explicit ||
            a.summary.entries.size != b.summary.entries.size) { return false }
        for (i in 0..6) { if (a.config.heading.number.startFrom[i] != b.config.heading.number.startFrom[i]) { return false } }
        for (i in 0..a.summary.entries.size) {
            let x = a.summary.entries[i]; let y = b.summary.entries[i]
            if (x.file != y.file || x.home != y.home || x.showDrafts != y.showDrafts) { return false }
        }
        return true
    }
    internal func setLanguage(language: String): Unit {
        let validated = I18nConfig.validateLanguageId(language)
        if (validated.isNone()) { throw IllegalArgumentException("Invalid I18n target language: ${language}") }
        let normalized = validated.getOrThrow()
        if (normalized == profile.language) { WorkspaceLanguageState.save(descriptor, normalized); return }
        replaceConfiguration(descriptor, language, true)
    }
    internal func configure(nextDescriptor: DiscoveredProject): Unit {
        if (nextDescriptor.key != descriptor.key) { throw IllegalArgumentException("Configuration belongs to a different project") }
        let next = WorkspaceProfile(nextDescriptor, profile.language, assetRoot)
        if (samePreview(profile, next)) { descriptor = nextDescriptor; profile = next; return }
        if (samePreview(profile, next, ignoreFences: true)) {
            for ((_, document) in documents) {
                if (document.sourceVersion != document.parseVersion) { throw IllegalArgumentException("Flush accepted source before changing project configuration") }
            }
            let previous = profile; let changed = ArrayList<WorkspaceDocument>(); var committed = false
            try {
                for ((_, document) in documents) {
                    document.configureFencedCode(next.fencedConfig); changed.add(document); pendingViews.add(document.documentId)
                }
                descriptor = nextDescriptor; profile = next; committed = true
            } finally {
                if (!committed) { for (document in changed) { document.configureFencedCode(previous.fencedConfig) } }
            }
            return
        }
        replaceConfiguration(nextDescriptor, profile.language, false)
    }
    private func replaceConfiguration(nextDescriptor: DiscoveredProject, language: String, persistLanguage: Bool): Unit {
        // Reject before publishing any page view. A source ACK remains owned
        // by that page and is never undone by changing project settings.
        for ((_, document) in documents) {
            if (document.sourceVersion != document.parseVersion) { throw IllegalArgumentException("Flush accepted source before changing project configuration") }
        }
        if (persistLanguage) { WorkspaceLanguageState.load(descriptor) } // Validate before changing views.
        let nextProfile = WorkspaceProfile(nextDescriptor, language, assetRoot)
        let previousDescriptor = descriptor; let previousProfile = profile; let previousIndex = index; let previousOrder = numbering
        let previousFiles = orderedFiles
        let previousSummaryValues = summaryValues
        let previousMembership = HashSet<String>(); for (uri in previousFiles) { previousMembership.add(WorkspacePaths.key(uri)) }
        let previousDocuments = HashMap<String, WorkspaceDocument>()
        let previousHeading = HashMap<String, HeadingNumberingConfig>()
        for ((key, document) in documents) {
            previousDocuments[key] = document; previousHeading[document.documentId] = document.headingConfiguration()
        }
        let previousSummaries = ArrayList<String>(); for (key in summaries) { previousSummaries.add(key) }
        var committed = false
        try {
            descriptor = nextDescriptor; profile = nextProfile; index = WorkspaceProjectIndex([])
            summaryValues = HashMap<String, SummaryConfig>()
            numbering = WorkspaceNumberingOrder(nextProfile.render.headingNumberingConfig.getOrThrow(), nextProfile.render.headingResetFor)
            for (uri in previousFiles) { index.addFile(pageFor(uri)) }
            for ((_, document) in previousDocuments) {
                let uri = sources.get(document.documentId).getOrThrow(); let role = summaries.contains(WorkspacePaths.key(uri))
                if (previousProfile.config.heading.closable != nextProfile.config.heading.closable) {
                    let before = previousHeading.get(document.documentId).getOrThrow()
                    let starts = before.startFrom; let initial = before.initialCounters ?? Array<Int64>(6, { i => starts[i] - 1 })
                    parsed(uri)
                    document.rebuildGrammar(appFor(pageFor(uri), role, initial), index, pageFor(uri), nextProfile.fencedConfig,
                        "heading.closable: constructor matcher changes heading text/inline grammar")
                    document.bindInitialHeadingConfiguration(CliMarkitFactory.withHeadingState(
                        if (role) { HeadingNumberingConfig(enabled: false) } else { nextProfile.render.headingNumberingConfig.getOrThrow() },
                        if (role) { CliMarkitFactory.defaultHeadingState(nextProfile.render) } else { initial }))
                } else {
                    document.configureLanguage(nextProfile.render.i18nConfig.getOrThrow(), nextIndex: index, nextFencedConfig: Some(nextProfile.fencedConfig))
                    document.bindPagePath(pageFor(uri))
                }
                if (previousProfile.config.heading.closable == nextProfile.config.heading.closable && previousProfile.config.table.threeLine != nextProfile.config.table.threeLine) { document.configureTableThreeLine(nextProfile.config.table.threeLine) }
                if (previousProfile.config.heading.closable == nextProfile.config.heading.closable &&
                    (previousProfile.config.list.autoAnchor != nextProfile.config.list.autoAnchor ||
                    previousProfile.config.codeBlock.autoAnchor != nextProfile.config.codeBlock.autoAnchor ||
                    previousProfile.config.math.autoAnchor != nextProfile.config.math.autoAnchor ||
                    previousProfile.config.table.autoAnchor != nextProfile.config.table.autoAnchor ||
                    previousProfile.config.block.autoAnchor != nextProfile.config.block.autoAnchor)) { document.configureAutoAnchor(nextProfile.anchorConfig) }
                if (summaries.contains(WorkspacePaths.key(sources.get(document.documentId).getOrThrow()))) {
                    bindHeadingEntry(document, CliMarkitFactory.defaultHeadingState(nextProfile.render), summary: true)
                }
                pendingViews.add(document.documentId)
            }
            for (uri in previousFiles) {
                let initial = numbering.initialForNext(uri)
                if (let Some(document) <- documents.get(WorkspacePaths.key(uri))) {
                    bindHeadingEntry(document, initial)
                    numbering.append(document, initial, sourcePath: uri)
                } else { indexFile(uri, readText(uri)) }
            }
            // Reuse the selected Summary's parsed navigation; newly visible
            // files are opened once, unchanged live page syntax is retained.
            summaries.clear(); refreshStructure(); settleLinks()
            if (persistLanguage) { WorkspaceLanguageState.save(descriptor, language) }
            committed = true
        } finally {
            if (!committed) {
                let extra = ArrayList<String>()
                for ((key, _) in documents) { if (!previousDocuments.contains(key)) { extra.add(key) } }
                for (key in extra) { let doc = documents.get(key).getOrThrow(); doc.close(); documents.remove(key); sources.remove(doc.documentId) }
                descriptor = previousDescriptor; profile = previousProfile; index = previousIndex; numbering = previousOrder; orderedFiles = previousFiles
                summaryValues = previousSummaryValues
                summaries.clear(); for (key in previousSummaries) { summaries.add(key) }
                for ((key, document) in previousDocuments) {
                    let uri = sources.get(document.documentId).getOrThrow()
                    if (previousProfile.config.heading.closable != nextProfile.config.heading.closable) {
                        let before = previousHeading.get(document.documentId).getOrThrow(); let starts = before.startFrom
                        let initial = before.initialCounters ?? Array<Int64>(6, { i => starts[i] - 1 })
                        parsed(uri)
                        document.rebuildGrammar(appFor(pageFor(uri), summaries.contains(key), initial), previousIndex, pageFor(uri), previousProfile.fencedConfig,
                            "heading.closable: failed project configuration restores the previous grammar")
                    } else {
                        document.configureLanguage(previousProfile.render.i18nConfig.getOrThrow(), nextIndex: previousIndex, nextFencedConfig: Some(previousProfile.fencedConfig))
                        document.bindPagePath(pageFor(uri))
                    }
                    document.setHeadingContribution(previousMembership.contains(key))
                    document.configureHeadingNumbering(previousHeading.get(document.documentId).getOrThrow())
                    document.configureAutoAnchor(previousProfile.anchorConfig)
                    document.configureTableThreeLine(previousProfile.config.table.threeLine)
                }
                settleLinks()
            }
        }
    }
    public func settleLinks(): Unit {
        for (invalidated in index.takeInvalidatedReaders()) {
            if (!deferredLinks.contains(invalidated.documentId)) { deferredLinks[invalidated.documentId] = HashSet<Int64>() }
            let ids = deferredLinks.get(invalidated.documentId).getOrThrow()
            for (id in invalidated.nodeIds) { ids.add(id) }
        }
        let completed = ArrayList<String>()
        for ((id, ids) in deferredLinks) {
            if (let Some(document) <- find(id)) {
                // A disk/index update must not publish over an acknowledged,
                // not-yet-parsed editor source. Its exact owner IDs wait for
                // that page's next successful flush instead.
                if (document.sourceVersion != document.parseVersion) { continue }
                let values = ArrayList<Int64>(); for (node in ids) { values.add(node) }
                document.refreshLinks(values.toArray()); pendingViews.add(id)
            }
            completed.add(id)
        }
        for (id in completed) { deferredLinks.remove(id) }
    }
    public func closeDocument(documentId: String): Unit {
        deferredLinks.remove(documentId); pendingViews.remove(documentId)
        if (let Some(uri) <- sources.get(documentId)) {
            let key = WorkspacePaths.key(uri)
            if (let Some(document) <- documents.get(key)) { numbering.detach(documentId); document.close(); documents.remove(key) }
            summaryValues.remove(key); sources.remove(documentId)
        }
    }
    public func close(): Unit {
        for ((_, document) in documents) { numbering.detach(document.documentId); document.close() }
        documents.clear(); summaryValues.clear(); sources.clear(); pendingViews.clear(); deferredLinks.clear()
    }
}
