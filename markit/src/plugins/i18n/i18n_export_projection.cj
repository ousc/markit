package markit.plugins.i18n

import markit.core.nodes.{Node, NodeExportProjection, RawSyntaxNode}
import markit.core.session.{ParseSession, ParseOptions, SessionSymbolTableStore}
import markit.core.source.SourceBuffer
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.processors.I18nPostProcessor
import markit.plugins.i18n.block.{i18nBlockData, i18nBlockFallback, i18nBlockPrimary, I18nBlockPayload,
    I18nConditionalRecoveryLookup, I18nConditionalWindows}
import markit.core.document.PersistentDocumentVersion
import markit.core.editing.{SourceAnchor, AnchorAffinity}
import markit.plugins.standard.inline.reference_link.ReferenceSemanticDefinitions

// This is the explicit full-output boundary. It reuses the real emission and
// finalization algorithms over freshly restored typed nodes; it never reparses
// syntax or holds a mutable parser/session from a published document.
public class I18nExportProjection <: NodeExportProjection & I18nConditionalRecoveryLookup {
    private let config: I18nConfig
    private let tree: ?PersistentDocumentVersion
    private let facts: ?I18nRenderFacts
    private let changedParents: Array<Int64>
    private let changedMetadata: Array<Int64>
    private let referenceFilterFirst: Bool
    public I18nExportProjection(config: I18nConfig, referenceFilterFirst!: Bool = false) {
        this.config = config; tree = None; facts = None
        this.referenceFilterFirst = referenceFilterFirst
        changedParents = []; changedMetadata = []
    }
    private init(config: I18nConfig, tree: PersistentDocumentVersion, facts: I18nRenderFacts,
        changedParents: Array<Int64>, changedMetadata: Array<Int64>, referenceFilterFirst: Bool) {
        this.config = config; this.tree = Some(tree); this.facts = Some(facts)
        this.changedParents = changedParents.clone(); this.changedMetadata = changedMetadata.clone()
        this.referenceFilterFirst = referenceFilterFirst
    }
    public func sharesHeadingSelection(other: I18nExportProjection): Bool {
        if (let Some(current) <- facts) {
            return other.facts.map({ before => current.sharesSelection(before) }) ?? false
        }
        return other.facts.isNone()
    }
    public prop selectedHeadingIds: Array<Int64> { get() { return facts.map({ value => value.selectedHeadingIds }) ?? [] } }
    public prop configuration: I18nConfig { get() { return config } }
    public prop changedDisplayParents: Array<Int64> { get() { return changedParents.clone() } }
    public prop metadataUpdates: Array<Int64> { get() { return changedMetadata.clone() } }
    public func displayChildren(parentId: Int64): ?Array<Int64> { return facts.flatMap({ value => value.children(parentId) }) }
    public func displayParent(nodeId: Int64): ?Int64 { return facts.flatMap({ value => value.parent(nodeId) }) }
    public func hasDisplayNode(nodeId: Int64): Bool { return facts.map({ value => value.contains(nodeId) }) ?? true }
    public func visible(nodeId: Int64): Bool { return facts.map({ value => value.visible(nodeId) }) ?? true }
    public func projectedShallow(node: Node): Node {
        return facts.map({ value => value.projectedShallow(node) }) ?? node
    }
    public prop conditionalWindows: I18nConditionalWindows { get() { return facts.map({ value => value.conditionalWindows }) ?? I18nConditionalWindows() } }
    public func advance(next: PersistentDocumentVersion, changedIds: Array<Int64>): I18nExportProjection {
        if (let Some(before) <- facts) {
            if (before.canReuse(next, changedIds)) {
                return I18nExportProjection(config, next, before.rebind(next), [], [], referenceFilterFirst)
            }
        }
        // Explicit target initialization and structural grammar changes reuse
        // the existing algorithms. Ordinary body edits take the header-only
        // path above and retain the immutable primitive records.
        let output = next.materializeLegacy()
        replayFull(output, view: Some(next))
        let current = I18nRenderFacts(next, output)
        let parents = facts.map({ before => current.changedParents(before) }) ?? []
        let metadata = facts.map({ before => current.changedMetadata(before) }) ?? []
        return I18nExportProjection(config, next, current, parents, metadata, referenceFilterFirst)
    }
    public func forTarget(language: String): I18nExportProjection {
        let validated = I18nConfig.validateLanguageId(language)
        if (validated.isNone()) { throw IllegalArgumentException("Invalid I18n target language: ${language}") }
        return forConfiguration(I18nConfig(defaultLanguage: config.defaultLanguage,
            targetLanguage: validated.getOrThrow(), homeText: config.homeText, documentationText: config.documentationText))
    }
    public func forConfiguration(configuration: I18nConfig): I18nExportProjection {
        // A different inherited default changes language topology, not raw
        // grammar. Initialize the same explicit view path without old facts.
        let configured = I18nExportProjection(configuration, referenceFilterFirst: referenceFilterFirst)
        if (let Some(current) <- tree) { return configured.advance(current, [(current.root as RawSyntaxNode).getOrThrow().identity.nodeId]) }
        return configured
    }
    public prop owner: String { get() { return "I18nPlugin" } }
    public func projectNode(root: Node): Node {
        if (root.kind == "Document") { project(root); return root }
        if (let Some(current) <- facts) { return current.projectSubtree(root) }
        project(root); return root
    }
    public func project(root: Node): Unit {
        if (root.kind == "Document" && !root.children.isEmpty()) { replayFull(root); return }
        if (let Some(current) <- facts) { current.apply(root); return }
        if (root.kind == "Document") { replayFull(root) }
    }
    private func replayFull(root: Node, view!: ?PersistentDocumentVersion = None): Unit {
        let session = ParseSession(SourceBuffer(), ParseOptions(emitHtmlFragments: false, emitPreview: false),
            SessionSymbolTableStore())
        let state = I18nSessionState(config)
        let original = root.children.toArray(); root.children.clear()
        let currentView = if (view.isSome()) { view } else { tree }
        let definitions = ReferenceSemanticDefinitions()
        replayNodes(original, state, session, root, currentView, definitions)
        state.beforeSessionFinalize(session)
        definitions.apply(root)
        I18nPostProcessor(config).process(root)
    }
    private func replayNodes(nodes: Array<Node>, state: I18nSessionState, session: ParseSession,
        root: Node, view: ?PersistentDocumentVersion, definitions: ReferenceSemanticDefinitions): Int64 {
        var skippedTo: Int64 = -1; var consumedTo: Int64 = -1
        var position: Int64 = 0
        while (position < nodes.size) {
            let node = nodes[position]; position += 1
            if (node.sourceSpan.startByte < skippedTo) { continue }
            if (position < nodes.size) {
                let following = nodes[position]
                if (let Some(data) <- i18nBlockData(following)) {
                    if (let Some(start) <- data.deepPrefixStart) {
                        let end = data.deepPrefixEnd.getOrThrow()
                        let first = view.flatMap({ current => current.resolve(start) }) ?? start.byteOffset
                        let last = view.flatMap({ current => current.resolve(end) }) ?? end.byteOffset
                        if (node.sourceSpan.startByte == first && node.sourceSpan.endByte == last) {
                            // The original kernel attempts the block start
                            // before flushing its pending paragraph. Latch
                            // that real prefix state, then preserve that order.
                            let primary = session.allowDeepIndentedBlockStart()
                            if (primary) {
                                collectDefinitions(definitions, node, view)
                                if (state.beforeTopLevelEmit(session, node)) { root.addChild(node) }
                                skippedTo = replayPrimary(following, state, session, root, view, definitions)
                            } else { skippedTo = replayFallback(following, state, session, root, view, definitions) }
                            if (skippedTo > consumedTo) { consumedTo = skippedTo }
                            position += 1; continue
                        }
                    }
                }
            }
            // The earlier selected emissions establish the original grammar
            // context. Both local outcomes were parsed before publication;
            // changing language only chooses their already captured facts.
            if (let Some(data) <- i18nBlockData(node)) {
                if (data.hasDeepPrimary && session.allowDeepIndentedBlockStart()) {
                    skippedTo = replayPrimary(node, state, session, root, view, definitions)
                    if (skippedTo > consumedTo) { consumedTo = skippedTo }
                    continue
                }
                if (data.hasDeepFallback && !session.allowDeepIndentedBlockStart()) {
                    skippedTo = replayFallback(node, state, session, root, view, definitions)
                    if (skippedTo > consumedTo) { consumedTo = skippedTo }
                    continue
                }
            }
            if (node.sourceSpan.endByte > consumedTo) { consumedTo = node.sourceSpan.endByte }
            collectDefinitions(definitions, node, view)
            if (node.kind == "LinkDefinition" && referenceFilterFirst) { continue }
            // Preserve the actual configured filter order, while the typed
            // source definition stays available to semantic header selection.
            let emitted = state.beforeTopLevelEmit(session, node)
            if (emitted && node.kind != "LinkDefinition") { root.addChild(node) }
        }
        return consumedTo
    }
    private func replayPrimary(node: Node, state: I18nSessionState, session: ParseSession,
        root: Node, view: ?PersistentDocumentVersion, definitions: ReferenceSemanticDefinitions): Int64 {
        if (i18nBlockData(node).map({ data => data.hasDeepPrimary }) ?? false) {
            return replayNodes(i18nBlockPrimary(node), state, session, root, view, definitions)
        }
        collectDefinitions(definitions, node, view)
        if (state.beforeTopLevelEmit(session, node)) { root.addChild(node) }
        return node.sourceSpan.endByte
    }
    private func replayFallback(node: Node, state: I18nSessionState, session: ParseSession,
        root: Node, view: ?PersistentDocumentVersion, definitions: ReferenceSemanticDefinitions): Int64 {
        let selected = replayNodes(i18nBlockFallback(node), state, session, root, view, definitions)
        let data = i18nBlockData(node).getOrThrow()
        let boundary = data.deepFallbackEnd.flatMap({ anchor => view.flatMap({ current => current.resolve(anchor) }) }) ?? selected
        return if (boundary > selected) { boundary } else { selected }
    }
    private func collectDefinitions(definitions: ReferenceSemanticDefinitions, node: Node,
        view: ?PersistentDocumentVersion): Unit {
        definitions.collect(node, { candidate: Node => legacyDefinitionOrder(candidate, view) })
    }
    private func legacyDefinitionOrder(node: Node, view: ?PersistentDocumentVersion): Int64 {
        if (view.isNone()) { return node.sourceSpan.startByte }
        let current = view.getOrThrow(); let raw = current.raw(node.id)
        if (raw.isNone()) { return node.sourceSpan.startByte }
        let physical = current.resolve(raw.getOrThrow().startAnchor).getOrThrow()
        var childId = node.id
        var parent = current.parentOf(childId)
        while (let Some(value) <- parent) {
            // A conditional prefix's auxiliary root is parsed in the real
            // document domain, rather than as a child of the wrapper body.
            if (!value.syntax.containsChild(childId)) { return node.sourceSpan.startByte }
            if (let block: I18nBlockPayload <- value.syntax.payload) {
                // The original full parser registers a nested definition
                // before restoring its span out of this synthetic body.
                let local = block.data.body.projectSourceByte(physical, AnchorAffinity.After,
                    { anchor: SourceAnchor => current.resolve(anchor) })
                if (let Some(order) <- local) { return order }
            }
            childId = value.syntax.identity.nodeId; parent = value.parent()
        }
        return node.sourceSpan.startByte
    }
}
