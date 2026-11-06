package markit_kit.workspace

import markit.Markit
import std.collection.ArrayList
import markit.core.editing.{EditingTextEdit, EditableSourceVersion}
import markit.core.incremental.{DocumentEditingSession, EditingDocumentSnapshot, EditingFlushResult}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.toc.HeadingQuerySnapshot
import markit.plugins.standard.inline.link.LinkConfig
import markit.plugins.standard.block.heading.{setHeadingInitialCounters, setHeadingNumberingConfiguration, HeadingNumberingConfig, headingIndexFor}
import markit.plugins.anchor.{AutoAnchorConfig, setAutoAnchorConfiguration}
import markit.plugins.gfm.block.table.setTableThreeLineConfiguration
import markit.plugins.standard.block.fenced_code_block.{FencedCodeBlockConfig, FencePayload, setFencedCodeConfiguration}
import markit.plugins.i18n.{setI18nConfiguration, I18nExportProjection}
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.standard.pilot.{StandardEditingPilot, StandardPilotResources, PilotRenderTransaction}
import markit.plugins.standard.block.paragraph.registerParagraphEditingCodecs
import markit.plugins.standard.block.heading.registerHeadingEditingCodecs
import markit.plugins.standard.block.blockquote.registerBlockquoteEditingCodecs
import markit.plugins.standard.block.divider.registerDividerEditingCodecs
import markit.plugins.standard.block.fenced_code_block.registerFencedCodeBlockEditingCodecs
import markit.plugins.standard.block.list.registerListEditingCodecs
import markit.plugins.standard.inline.reference_link.registerReferenceEditingCodecs
import markit.plugins.commonmark.block.html_block.registerHTMLBlockEditingCodecs
import markit.plugins.gfm.block.task_list.registerTaskListEditingCodecs
import markit.plugins.gfm.block.alphabetic_list.registerAlphabeticListEditingCodecs
import markit.plugins.gfm.block.math_block.registerMathBlockEditingCodecs
import markit.plugins.gfm.block.table.registerTableEditingCodecs
import markit.plugins.i18n.block.registerI18nEditingCodecs

// Only concrete providers define reconstruction. Inline providers register their
// own codecs while the real paragraph inventory is bound by Markit.
public func workspaceNodeCodec(): NodeCodec {
    let codec = NodeCodec()
    registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    registerBlockquoteEditingCodecs(codec); registerDividerEditingCodecs(codec)
    registerFencedCodeBlockEditingCodecs(codec); registerListEditingCodecs(codec)
    registerReferenceEditingCodecs(codec); registerHTMLBlockEditingCodecs(codec)
    registerTaskListEditingCodecs(codec); registerAlphabeticListEditingCodecs(codec)
    registerMathBlockEditingCodecs(codec); registerTableEditingCodecs(codec); registerI18nEditingCodecs(codec)
    return codec
}

// Caller serialization is explicit: a workspace owns this instance and never
// routes another project's mutable GlobalContext through its parsing/rendering.
public class WorkspaceDocument {
    public let documentId: String
    public var filePath: String
    private var activeSession: DocumentEditingSession
    public prop session: DocumentEditingSession { get() { return activeSession } }
    private var latest: EditingDocumentSnapshot
    private var query: HeadingQuerySnapshot
    private var index: WorkspaceProjectIndex
    private var resources = StandardPilotResources()
    private var configResourceKey: String = "initial"
    private var grammarResourceKey: String = "initial"
    private var wasResync: Bool = false
    private var resyncCount: Int64 = 0
    private var pendingGrammarReset: Bool = false
    private var pendingClientReset: Bool = false
    private var initialPrefixCommitted: Bool = false
    private var grammarReason: String = ""
    private var resetReason: String = ""
    public prop lastResynchronizationReason: String { get() { return resetReason } }
    public prop lastRenderWasResync: Bool { get() { return wasResync } }
    public prop lastCodeTokenizeCalls: Int64 { get() { return resources.lastTokenizeCalls } }
    public prop lastCodeLineWriterCalls: Int64 { get() { return resources.lastLineWriterCalls } }
    public prop resynchronizations: Int64 { get() { return resyncCount } }
    public let linkBinding: WorkspaceLinkBinding
    private var contributesToIndex: Bool
    private var knownFenceConfig: ?FencedCodeBlockConfig
    private var initialHeadingConfiguration: ?HeadingNumberingConfig = None
    private var published: ?EditingDocumentSnapshot = None
    private var epoch: Int64 = 0
    private var closed: Bool = false
    public prop sourceVersion: Int64 { get() { return session.versions.sourceVersion } }
    public prop parseVersion: Int64 { get() { return session.versions.parseVersion } }
    public prop contextVersion: Int64 { get() { return epoch } }
    public prop headings: HeadingQuerySnapshot { get() { requireOpen(); return query } }
    public WorkspaceDocument(documentId: String, filePath: String, text: String,
        app: Markit, index: WorkspaceProjectIndex, linkConfig!: LinkConfig = LinkConfig(), contributeHeadings!: Bool = true,
        fencedConfig!: ?FencedCodeBlockConfig = None) {
        let binding = WorkspaceLinkBinding(documentId, filePath, index, config: linkConfig)
        let parser = app.use(WorkspaceLinkPlugin(binding)).createEditingSession(documentId, text, workspaceNodeCodec())
        let snapshot = parser.snapshot(); let headings = HeadingQuerySnapshot(snapshot.tree)
        this.documentId = documentId; this.filePath = filePath; this.index = index
        activeSession = parser; latest = snapshot; query = headings; linkBinding = binding; contributesToIndex = contributeHeadings; knownFenceConfig = fencedConfig
        commitLinkReads(snapshot)
        if (contributesToIndex) { index.replace(filePath, headings) }
    }
    private func commitLinkReads(snapshot: EditingDocumentSnapshot): Unit {
        if (let Some(value) <- snapshot.tree.exportProjection("WorkspaceLinks")) {
            if (let links: WorkspaceLinkProjection <- value) { index.applyReadUpdates(documentId, links.readUpdates) }
        }
    }
    private func requireOpen(): Unit { if (closed) { throw IllegalStateException("Workspace document is closed") } }
    public func snapshot(): EditingDocumentSnapshot { requireOpen(); return session.snapshot() }
    public func change(expectedVersion: Int64, edits: Array<EditingTextEdit>): Int64 {
        requireOpen(); let accepted = session.applyEdits(expectedVersion, edits)
        epoch += 1; return accepted.identity.version
    }
    public func flush(): EditingFlushResult {
        requireOpen(); let result = session.flush()
        if (result.committed) {
            let next = session.snapshot(); let nextQuery = query.advance(next.tree)
            let old = latest; latest = next; query = nextQuery
            commitLinkReads(next)
            if (contributesToIndex) { index.replace(filePath, nextQuery) }
            index.pruneReaders(documentId, { id => next.tree.raw(id).isSome() })
            epoch += 1; old.release()
        }
        return result
    }
    private func currentFenceConfig(): ?FencedCodeBlockConfig {
        if (knownFenceConfig.isSome()) { return knownFenceConfig }
        // Bare SDK callers need not carry a project profile. An existing
        // Fence supplies the exact immutable constructor/runtime configuration;
        // ordinary text is never materialized to discover it.
        let stack = ArrayList<RawSyntaxNode>(); stack.add((latest.tree.root as RawSyntaxNode).getOrThrow())
        while (!stack.isEmpty()) {
            let raw = stack.remove(at: stack.size - 1)
            if (let fence: FencePayload <- raw.payload) { knownFenceConfig = Some(fence.config); return knownFenceConfig }
            var at = raw.childCount
            while (at > 0) { at -= 1; stack.add(raw.childAt(at)) }
        }
        return None
    }
    private func forFenceTarget(config: FencedCodeBlockConfig, language: String): FencedCodeBlockConfig {
        return FencedCodeBlockConfig(enableGroup: config.enableGroup, theme: config.theme,
            lightTheme: config.lightTheme, darkTheme: config.darkTheme, enableCodehl: config.enableCodehl,
            enableMermaid: config.enableMermaid, targetLanguage: language,
            codehlGrammarDirs: config.codehlGrammarDirs.clone(), codehlThemeDirs: config.codehlThemeDirs.clone(),
            codehlLanguages: config.codehlLanguages.clone(), codehlAliases: config.codehlAliases.clone(), autoAnchor: config.autoAnchor)
    }
    public func setLanguage(language: String, nextIndex!: ?WorkspaceProjectIndex = None,
        nextFencedConfig!: ?FencedCodeBlockConfig = None): Unit {
        requireOpen()
        let validated = I18nConfig.validateLanguageId(language)
        if (validated.isNone()) { throw IllegalArgumentException("Invalid I18n target language: ${language}") }
        let before = (latest.tree.exportProjection("I18nPlugin").getOrThrow() as I18nExportProjection).getOrThrow().configuration
        configureLanguage(I18nConfig(defaultLanguage: before.defaultLanguage, targetLanguage: validated.getOrThrow(),
            homeText: before.homeText, documentationText: before.documentationText), nextIndex: nextIndex, nextFencedConfig: nextFencedConfig)
    }
    internal func configureLanguage(configuration: I18nConfig, nextIndex!: ?WorkspaceProjectIndex = None,
        nextFencedConfig!: ?FencedCodeBlockConfig = None): Unit {
        requireOpen()
        if (sourceVersion != parseVersion) { throw IllegalArgumentException("Language publication requires a current parsed source") }
        let normalized = configuration.targetLanguage
        let originalLanguage = (latest.tree.exportProjection("I18nPlugin").getOrThrow() as I18nExportProjection).getOrThrow().configuration
        let originalConfig = currentFenceConfig()
        let configured = if (nextFencedConfig.isSome()) { nextFencedConfig }
            else { originalConfig.map({ value => forFenceTarget(value, normalized) }) }
        let originalIndex = index; let selected = nextIndex ?? index
        linkBinding.bindIndex(selected); epoch += 1
        var publishedView = false; var configuredView = false
        try {
            // Publish typed configuration before deriving the final I18n view.
            // No intermediate view is exposed through this document adapter.
            if (let Some(value) <- configured) {
                let prepared = setFencedCodeConfiguration(session, value); prepared.release(); configuredView = true
            }
            let next = setI18nConfiguration(session, configuration)
            let previous = latest; latest = next; index = selected; knownFenceConfig = configured
            query = query.advance(next.tree)
            if (!refEq(originalIndex, selected)) { originalIndex.closeReader(documentId) }
            commitLinkReads(next)
            if (contributesToIndex) { index.replace(filePath, query) }
            publishedView = true; previous.release()
        } finally {
            if (!publishedView) {
                linkBinding.bindIndex(originalIndex)
                // Restore only attempted semantic/view publications. The source
                // ACK and its sourceVersion are independent and never rewound.
                if (configuredView) {
                    if (let Some(value) <- originalConfig) { let restored = setFencedCodeConfiguration(session, value); restored.release() }
                    let restored = setI18nConfiguration(session, originalLanguage); restored.release()
                }
            }
        }
    }
    public func setCounters(counters: Array<Int64>): Unit {
        requireOpen()
        let next = setHeadingInitialCounters(session, counters)
        let old = latest; latest = next; query = query.advance(next.tree)
        commitLinkReads(next); if (contributesToIndex) { index.replace(filePath, query) }; epoch += 1; old.release()
    }
    public func refreshLinks(nodeIds: Array<Int64>): Unit {
        requireOpen()
        if (nodeIds.isEmpty()) { return }
        let projection = linkBinding.capture(latest.tree, latest.tree.exportProjection("WorkspaceLinks"), nodeIds, forced: true)
        let next = session.publishProjection(sourceVersion, projection)
        let old = latest; latest = next; query = query.advance(next.tree)
        commitLinkReads(next); epoch += 1; old.release()
    }
    internal func rebuildGrammar(app: Markit, nextIndex: WorkspaceProjectIndex, path: String,
        configuration: FencedCodeBlockConfig, reason: String): Unit {
        requireOpen()
        if (sourceVersion != parseVersion) { throw IllegalArgumentException("Grammar configuration requires a current parsed source") }
        let before = session; let store = before.source; let version = sourceVersion
        let beforeIndex = index; let beforePath = filePath
        epoch += 1; let expected = epoch
        linkBinding.bindIndex(nextIndex); linkBinding.bindPath(path)
        var candidate: ?DocumentEditingSession = None; var staged: ?EditingDocumentSnapshot = None; var committed = false
        try {
            let parser = app.use(WorkspaceLinkPlugin(linkBinding)).createEditingSession(documentId, store, workspaceNodeCodec())
            candidate = Some(parser)
            let next = parser.snapshot(); staged = Some(next); let nextQuery = HeadingQuerySnapshot(next.tree)
            if (epoch != expected || !refEq(activeSession, before) || store.current.identity.version != version || sourceVersion != parseVersion) {
                throw IllegalArgumentException("Stale grammar configuration candidate")
            }
            let replacementResources = StandardPilotResources(configRevision: configResourceKey, grammarRevision: grammarResourceKey)
            // Caller serialization is the same as normal editing/rendering.
            // Closing before swapping keeps a rejected active render from
            // leaving a half-installed document adapter.
            resources.close()
            if (let Some(rendered) <- published) { rendered.release(); published = None }
            beforeIndex.closeReader(documentId)
            if (!refEq(beforeIndex, nextIndex)) { nextIndex.closeReader(documentId) }
            let previous = latest
            activeSession = parser; latest = next; query = nextQuery; index = nextIndex; filePath = path
            knownFenceConfig = Some(configuration); resources = replacementResources
            pendingGrammarReset = true; grammarReason = reason
            commitLinkReads(next); if (contributesToIndex) { index.replace(filePath, query) }
            committed = true; staged = None; candidate = None
            previous.release(); before.close()
        } finally {
            if (!committed) {
                linkBinding.bindIndex(beforeIndex); linkBinding.bindPath(beforePath)
                if (let Some(value) <- staged) { value.release() }
                if (let Some(value) <- candidate) { value.close() }
            }
        }
    }
    internal func bindInitialHeadingConfiguration(config: HeadingNumberingConfig): Unit { initialHeadingConfiguration = Some(config) }
    internal func headingConfiguration(): HeadingNumberingConfig {
        if (let Some(value) <- headingIndexFor(latest.effects)) { return value.numberingConfiguration }
        return initialHeadingConfiguration.getOrThrow()
    }
    internal func configureHeadingNumbering(config: HeadingNumberingConfig): Unit {
        requireOpen(); let next = setHeadingNumberingConfiguration(session, config)
        let old = latest; latest = next; query = query.advance(next.tree); initialHeadingConfiguration = Some(config)
        commitLinkReads(next); if (contributesToIndex) { index.replace(filePath, query) }
        epoch += 1; old.release()
    }
    internal func configureTableThreeLine(enabled: Bool): Unit {
        requireOpen(); let next = setTableThreeLineConfiguration(session, enabled)
        let old = latest; latest = next; query = query.advance(next.tree)
        commitLinkReads(next); epoch += 1; old.release()
    }
    internal func configureAutoAnchor(config: AutoAnchorConfig): Unit {
        requireOpen(); let next = setAutoAnchorConfiguration(session, config)
        let old = latest; latest = next; query = query.advance(next.tree)
        commitLinkReads(next); epoch += 1; old.release()
    }
    internal func bindPagePath(path: String): Unit {
        requireOpen()
        if (path == filePath) { return }
        let beforePath = filePath; linkBinding.bindPath(path)
        var committed = false
        try {
            let projection = linkBinding.capture(latest.tree, latest.tree.exportProjection("WorkspaceLinks"),
                [latest.tree.root.identity.nodeId], forced: true)
            let next = session.publishProjection(sourceVersion, projection)
            let old = latest; latest = next; filePath = path; query = query.advance(next.tree)
            commitLinkReads(next)
            if (contributesToIndex) { index.removeFile(beforePath); index.replace(filePath, query) }
            epoch += 1; committed = true; old.release()
        } finally { if (!committed) { linkBinding.bindPath(beforePath) } }
    }
    internal func configureFencedCode(config: FencedCodeBlockConfig): Unit {
        requireOpen()
        let next = setFencedCodeConfiguration(session, config)
        let old = latest; latest = next; query = query.advance(next.tree)
        commitLinkReads(next)
        if (contributesToIndex) { index.replace(filePath, query) }
        knownFenceConfig = Some(config); epoch += 1; old.release()
    }
    internal func setHeadingContribution(enabled: Bool): Unit {
        requireOpen()
        if (contributesToIndex == enabled) { return }
        contributesToIndex = enabled
        if (enabled) { index.replace(filePath, query) } else { index.removeFile(filePath) }
    }
    public func setResourceRevisions(configRevision: String, grammarRevision: String): Unit {
        requireOpen(); resources.setRevisions(configRevision, grammarRevision)
        configResourceKey = configRevision; grammarResourceKey = grammarRevision; epoch += 1
    }
    public func cancel(): Unit { requireOpen(); epoch += 1; session.cancelComputation() }
    // A lost transport/display base requests initialization, never a source
    // edit or grammar reparse. The old display remains valid until commit.
    public func requestResync(): Unit { requireOpen(); pendingClientReset = true; epoch += 1 }
    public func publishIfCurrent(publish: (String, () -> Bool) -> Bool,
        isCurrent!: () -> Bool = { => true }): Bool {
        return publishTransactionsIfCurrent({ transaction, canCommit => publish(transaction.json, canCommit) }, isCurrent: isCurrent)
    }
    public func publishTransactionsIfCurrent(publish: (PilotRenderTransaction, () -> Bool) -> Bool,
        isCurrent!: () -> Bool = { => true }): Bool {
        requireOpen()
        if (sourceVersion != parseVersion) { return false }
        let expected = epoch; let version = sourceVersion; let indexVersion = index.revision
        let candidate = session.snapshot()
        let gap = published.map({ old => old.tree.version != candidate.patchBaseVersion &&
            old.tree.version != candidate.tree.version }) ?? false
        let interrupted = initialPrefixCommitted
        let resync = gap || pendingGrammarReset || pendingClientReset || interrupted
        let initial = published.isNone() || resync
        let renderResources = if (initial) { StandardPilotResources(configRevision: configResourceKey, grammarRevision: grammarResourceKey) }
            else { resources }
        let guard = { => !closed && epoch == expected && sourceVersion == version && parseVersion == version &&
            index.revision == indexVersion && isCurrent() }
        let commits = ArrayList<Int64>()
        let emit = { transaction: PilotRenderTransaction, canCommit: () -> Bool =>
            if (!canCommit()) { false }
            else {
                let accepted = publish(transaction, canCommit)
                if (accepted) { commits.add(0) }
                accepted
            }
        }
        var complete = false
        try {
            complete = if (initial) { StandardEditingPilot.publishInitialTransactionsIfCurrent(candidate, guard, emit, resources: Some(renderResources)) }
                else { StandardEditingPilot.publishChangeTransactionIfCurrent(candidate, guard, emit, previous: published, resources: Some(renderResources)) }
            if (complete) {
                if (let Some(old) <- published) { old.release() }
                published = Some(candidate)
            }
            return complete
        } finally {
            if (!commits.isEmpty()) {
                if (initial) {
                    let stale = resources; resources = renderResources; stale.close()
                    if (!complete) {
                        if (let Some(old) <- published) { old.release(); published = None }
                    }
                    initialPrefixCommitted = !complete
                }
                wasResync = resync
                if (resync) {
                    resetReason = if (pendingGrammarReset) { grammarReason } else if (pendingClientReset) { "client-request" }
                        else if (interrupted) { "initial-publication-interrupted" } else { "source-patch-gap" }
                    resyncCount += 1
                }
                if (complete) { pendingGrammarReset = false; pendingClientReset = false; initialPrefixCommitted = false }
            } else if (initial) { renderResources.close() }
            if (!complete) { candidate.release() }
        }
    }
    public func renderIfCurrent(isCurrent!: () -> Bool = { => true }): ?String {
        requireOpen()
        if (sourceVersion != parseVersion) { return None }
        let expected = epoch; let version = sourceVersion; let indexVersion = index.revision
        let candidate = session.snapshot(); var retained = false
        let gap = published.map({ old => old.tree.version != candidate.patchBaseVersion &&
            old.tree.version != candidate.tree.version }) ?? false
        let resetResources = gap || pendingClientReset || initialPrefixCommitted
        let renderResources = if (resetResources) { StandardPilotResources(configRevision: configResourceKey, grammarRevision: grammarResourceKey) }
            else { resources }
        let resync = resetResources || pendingGrammarReset
        let previous = if (resync) { Option<EditingDocumentSnapshot>.None } else { published }
        try {
            let output = StandardEditingPilot.renderChangesIfCurrent(candidate, { =>
                !closed && epoch == expected && sourceVersion == version && parseVersion == version &&
                    index.revision == indexVersion && isCurrent()
            }, previous: previous, resources: Some(renderResources))
            if (output.isSome()) {
                if (let Some(old) <- published) { old.release() }
                published = Some(candidate); retained = true
                wasResync = resync
                if (resync) {
                    resetReason = if (pendingGrammarReset) { grammarReason } else if (pendingClientReset) { "client-request" }
                        else if (initialPrefixCommitted) { "initial-publication-interrupted" } else { "source-patch-gap" }
                    resyncCount += 1; pendingGrammarReset = false; pendingClientReset = false; initialPrefixCommitted = false
                }
                if (resetResources) { let stale = resources; resources = renderResources; stale.close() }
            }
            return output
        } finally {
            if (!retained) { candidate.release(); if (resetResources) { renderResources.close() } }
        }
    }
    public func close(): Unit {
        if (closed) { return }
        closed = true; epoch += 1
        if (let Some(old) <- published) { old.release(); published = None }
        latest.release(); resources.close(); index.closeReader(documentId); session.close()
    }
}
