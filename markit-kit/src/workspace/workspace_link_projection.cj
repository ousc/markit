package markit_kit.workspace

import std.collection.{ArrayList, HashMap, HashSet}
import markit.core.document.PersistentDocumentVersion
import markit.core.nodes.{Node, RawSyntaxNode, TypedSyntaxPayload, PersistentTextPayload, NodeExportProjection}
import markit.core.editing.*
import markit.core.block.{BlockEditingFacet, BlockEditingContext, BlockRecoveryUnit, BlockUnitParseResult, BlockParsingKernel}
import markit.core.plugin.{Plugin, PluginRegistrar, PostFinalizeProcessor}
import markit.core.session.{SessionSymbolTableStore, OwnedEffectSnapshot}
import markit.plugins.standard.inline.link.{LinkNode, LinkConfig, SmartHeadingLinkResolver, LinkRenderUtils}
import markit.plugins.i18n.I18nExportProjection

private class WorkspaceLinkValue {
    public WorkspaceLinkValue(public let raw: RawSyntaxNode, public let href: String, public let error: ?String) {}
}
public class WorkspaceLinkProjection <: NodeExportProjection {
    public prop owner: String { get() { return "WorkspaceLinks" } }
    public let tree: PersistentDocumentVersion
    private let records: HashMap<Int64, WorkspaceLinkValue>
    private let bindingVersion: Int64
    private let changes: Array<Int64>
    private let reads: Array<WorkspaceReadUpdate>
    public prop readUpdates: Array<WorkspaceReadUpdate> { get() { return reads.clone() } }
    public func renderingChanges(): Array<Int64> { return changes.clone() }
    private init(tree: PersistentDocumentVersion, records: HashMap<Int64, WorkspaceLinkValue>,
        changes: Array<Int64>, reads: Array<WorkspaceReadUpdate>, bindingVersion: Int64) {
        this.bindingVersion = bindingVersion; this.tree = tree; this.records = records; this.changes = changes.clone(); this.reads = reads.clone()
    }
    public func project(root: Node): Unit {
        if (root is LinkNode) {
            root.removeString("link.resolvedUrl"); root.removeString("link.resolutionError")
            if (let Some(value) <- records.get(root.id)) {
                if (tree.raw(root.id).map({ raw => refEq(raw, value.raw) }) == Some(true)) {
                    root.setString("link.resolvedUrl", value.href)
                    if (let Some(error) <- value.error) { root.setString("link.resolutionError", error) }
                }
            }
        }
        for (child in root.children) { project(child) }
    }
    internal static func capture(binding: WorkspaceLinkBinding, tree: PersistentDocumentVersion,
        previous: ?WorkspaceLinkProjection, changedIds: Array<Int64>, forced!: Bool = false): WorkspaceLinkProjection {
        let records = HashMap<Int64, WorkspaceLinkValue>()
        if (let Some(old) <- previous) { for ((id, value) in old.records) { if (tree.raw(id).isSome()) { records[id] = value } } }
        let changed = HashSet<Int64>(); let inspected = HashSet<Int64>()
        let language = tree.exportProjection("I18nPlugin").flatMap({ value => value as I18nExportProjection })
        let oldLanguage = previous.flatMap({ value => value.tree.exportProjection("I18nPlugin") })
            .flatMap({ value => value as I18nExportProjection })
        let viewChanged = (previous.map({ old => old.bindingVersion != binding.scopeRevision }) ?? true) ||
            language.isSome() != oldLanguage.isSome() ||
            (language.isSome() && oldLanguage.isSome() && !language.getOrThrow().sharesHeadingSelection(oldLanguage.getOrThrow()))
        binding.index.beginRead(binding.documentId, replaceExisting: false)
        try {
            if (previous.isNone() || viewChanged) {
                inspectTree(binding, tree, previous, (tree.root as RawSyntaxNode).getOrThrow(), records, changed, inspected, true)
            } else {
                let touched = HashSet<Int64>()
                for (id in changedIds) { touched.add(id) }
                for (id in changedIds) {
                    if (let Some(raw) <- tree.raw(id)) {
                        // Ancestors of a changed owner need no second traversal.
                        var containsChild = false
                        for (candidate in changedIds) {
                            if (candidate == id) { continue }
                            for (ancestor in tree.pathTo(candidate)) { if (ancestor == id) { containsChild = true; break } }
                            if (containsChild) { break }
                        }
                        if (!containsChild) {
                            var cursor: ?RawSyntaxNode = Some(raw)
                            while (let Some(current) <- cursor) {
                                inspectLink(binding, tree, current, records, changed, inspected)
                                cursor = tree.parentOf(current.identity.nodeId).map({ value => value.syntax })
                            }
                            inspectTree(binding, tree, previous, raw, records, changed, inspected, forced)
                        }
                    }
                }
            }
            let updates = ArrayList<Int64>(); for (id in changed) { updates.add(id) }
            return WorkspaceLinkProjection(tree, records, updates.toArray(), binding.index.pendingReadUpdates(), binding.scopeRevision)
        } finally {
            // Capturing a candidate is pure with respect to published project
            // subscriptions. WorkspaceDocument commits reads only after the
            // actual source/view transaction publishes successfully.
            binding.index.endRead(commit: false)
        }
    }
    private static func inspectTree(binding: WorkspaceLinkBinding, tree: PersistentDocumentVersion,
        previous: ?WorkspaceLinkProjection, raw: RawSyntaxNode, records: HashMap<Int64, WorkspaceLinkValue>,
        changed: HashSet<Int64>, inspected: HashSet<Int64>, force: Bool): Unit {
        if (!force && previous.flatMap({ old => old.tree.raw(raw.identity.nodeId) })
            .map({ old => refEq(old, raw) }) == Some(true)) { return }
        if (raw.payload is PersistentTextPayload) {
            inspectLink(binding, tree, raw, records, changed, inspected); return
        }
        inspectLink(binding, tree, raw, records, changed, inspected)
        for (at in 0..raw.childCount) { inspectTree(binding, tree, previous, raw.childAt(at), records, changed, inspected, force) }
    }
    private static func inspectLink(binding: WorkspaceLinkBinding, tree: PersistentDocumentVersion,
        raw: RawSyntaxNode, records: HashMap<Int64, WorkspaceLinkValue>, changed: HashSet<Int64>, inspected: HashSet<Int64>): Unit {
        let payload = raw.payload
        let header: ?Node = if (let typed: TypedSyntaxPayload <- payload) { Some(typed.materializeShallow()) }
            else if (let text: PersistentTextPayload <- payload) {
                Some(text.materializeRenderShell(raw.identity.nodeId, tree.resolvedSpan(raw).getOrThrow()))
            } else { None }
        if (header.isNone()) { return }
        let candidate = header.getOrThrow()
        if (!(candidate is LinkNode) && candidate.string("refLabel").isNone()) { return }
        let id = raw.identity.nodeId
        if (!inspected.add(id)) { return }
        // Only a genuine reference candidate materializes its selected subtree;
        // plain persistent text never materializes its literal to discover links.
        let current = tree.materializeLegacy(nodeId: Some(id))
        if (let link: LinkNode <- current) {
            let (href, error) = binding.resolve(link.url, LinkRenderUtils.extractText(link), id)
            let old = records.get(id)
            if (old.isNone() || old.getOrThrow().href != href || old.getOrThrow().error != error) { changed.add(id) }
            records[id] = WorkspaceLinkValue(raw, href, error)
        } else {
            if (records.contains(id)) { records.remove(id); changed.add(id) }
            // The same raw Text can survive a target switch while no longer
            // producing a Link. An empty owner read revokes its former keys.
            binding.index.observeLink(id)
        }
    }

}

public class WorkspaceLinkBinding {
    public let documentId: String
    public var filePath: String
    public var index: WorkspaceProjectIndex
    private let config: LinkConfig
    private var resolver: SmartHeadingLinkResolver
    public var resolverCalls: Int64 = 0
    private var scopeValue: Int64 = 0
    internal prop scopeRevision: Int64 { get() { return scopeValue } }
    public WorkspaceLinkBinding(documentId: String, filePath: String, index: WorkspaceProjectIndex,
        config!: LinkConfig = LinkConfig()) {
        this.documentId = documentId; this.filePath = filePath; this.index = index; this.config = config
        resolver = SmartHeadingLinkResolver(LinkConfig(fileTree: Some(WorkspaceFileTree(index)), renderMode: config.renderMode,
            outputExtension: config.outputExtension, preserveFlatFilePaths: config.preserveFlatFilePaths, currentFilePath: filePath))
    }
    private func effectiveConfig(index: WorkspaceProjectIndex): LinkConfig {
        return LinkConfig(fileTree: Some(WorkspaceFileTree(index)), renderMode: config.renderMode,
            outputExtension: config.outputExtension, preserveFlatFilePaths: config.preserveFlatFilePaths, currentFilePath: filePath)
    }
    public func bindIndex(index: WorkspaceProjectIndex): Unit {
        if (!refEq(this.index, index)) { scopeValue += 1 }
        this.index = index; resolver = SmartHeadingLinkResolver(effectiveConfig(index))
    }
    internal func bindPath(path: String): Unit {
        if (filePath == path) { return }
        filePath = path; scopeValue += 1; resolver = SmartHeadingLinkResolver(effectiveConfig(index))
    }
    public func resolve(url: String, text: String, nodeId: Int64): (String, ?String) {
        resolverCalls += 1; return resolver.resolve(url, text, nodeId: nodeId)
    }
    public func capture(tree: PersistentDocumentVersion, previous: ?NodeExportProjection,
        changedIds: Array<Int64>, forced!: Bool = false): WorkspaceLinkProjection {
        return WorkspaceLinkProjection.capture(this, tree,
            previous.flatMap({ value => value as WorkspaceLinkProjection }), changedIds, forced: forced)
    }
}
private class WorkspaceLinkState <: IncrementalStatePayload {
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "workspace.links.v1" }
}
private class WorkspaceLinkFacet <: BlockEditingFacet {
    public WorkspaceLinkFacet(private let binding: WorkspaceLinkBinding) {}
    public prop owner: String { get() { return "WorkspaceLinks" } }
    public prop grammarVersion: String { get() { return "workspace.links.v1" } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, WorkspaceLinkState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.syntaxContext == grammarVersion
    }
    public func rollbackEffects(_: IncrementalParserContext, _: IncrementalCheckpoint): Bool { return true }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool { return a.owner == owner && b.owner == owner }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func owns(_: RawSyntaxNode): Bool { return false }
    public func recover(_: BlockEditingContext, _: RawSyntaxNode, _: Int64, _: Int64): ?BlockRecoveryUnit { return None }
    public func parseUnit(_: BlockEditingContext, _: BlockRecoveryUnit, _: BlockParsingKernel): BlockUnitParseResult {
        throw IllegalStateException("Workspace links have no Markdown syntax parser")
    }
    public func captureExportProjection(tree: PersistentDocumentVersion, _: OwnedEffectSnapshot,
        _: Array<String>, previous: ?NodeExportProjection, changedIds: Array<Int64>): ?NodeExportProjection {
        return Some(binding.capture(tree, previous, changedIds))
    }
}
private class WorkspaceLinkProcessor <: PostFinalizeProcessor {
    private let facet: WorkspaceLinkFacet
    public WorkspaceLinkProcessor(binding: WorkspaceLinkBinding) { facet = WorkspaceLinkFacet(binding) }
    public func process(_: Node, _: SessionSymbolTableStore): Unit {}
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(facet) }
}
public class WorkspaceLinkPlugin <: Plugin {
    public WorkspaceLinkPlugin(private let binding: WorkspaceLinkBinding) {}
    public prop name: String { get() { return "WorkspaceLinks" } }
    public prop version: String { get() { return "1" } }
    public func register(registrar: PluginRegistrar): Unit { registrar.registerPostFinalizeProcessor(WorkspaceLinkProcessor(binding)) }
}
