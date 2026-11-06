package markit.plugins.anchor

import std.collection.ArrayList
import markit.core.block.{BlockEditingFacet, BlockEditingContext, BlockRecoveryUnit, BlockUnitParseResult, BlockParsingKernel}
import markit.core.document.PersistentDocumentVersion
import markit.core.editing.*
import markit.core.nodes.{Node, RawSyntaxNode, NodeExportProjection}
import markit.core.plugin.PostFinalizeProcessor
import markit.core.session.{SessionSymbolTableStore, OwnedEffectSnapshot}

private class AutoAnchorSyntaxState <: IncrementalStatePayload {
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "anchor.post-only.v1" }
}

// The existing full postprocessor and editing capture are one registered hook.
// No anchor syntax parser or alternative execution mode is introduced.
public class AutoAnchorPostFinalizeProcessor <: PostFinalizeProcessor {
    private let config: AutoAnchorConfig
    private let execution: AutoAnchorEditingFacet
    public AutoAnchorPostFinalizeProcessor(config: AutoAnchorConfig) {
        this.config = config; execution = AutoAnchorEditingFacet(config)
    }
    public func process(root: Node, _: SessionSymbolTableStore): Unit {
        if (!config.anyEnabled()) { return }
        AutoAnchorPostProcessor(config).process(root)
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(execution) }
}
public class AutoAnchorEditingFacet <: BlockEditingFacet {
    public AutoAnchorEditingFacet(private let config: AutoAnchorConfig) {}
    public prop owner: String { get() { return "AutoAnchorPlugin" } }
    public prop grammarVersion: String { get() { return "anchor.post-only.v1" } }
    public prop retainsOnlyRawBirthEpochs: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            AutoAnchorSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner &&
            saved.syntaxContext == grammarVersion && saved.payload is AutoAnchorSyntaxState
    }
    public func rollbackEffects(_: IncrementalParserContext, _: IncrementalCheckpoint): Bool { return true }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.owner == owner && b.owner == owner && a.syntaxContext == grammarVersion && b.syntaxContext == grammarVersion
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func owns(_: RawSyntaxNode): Bool { return false }
    public func recover(_: BlockEditingContext, _: RawSyntaxNode, _: Int64, _: Int64): ?BlockRecoveryUnit { return None }
    public func parseUnit(_: BlockEditingContext, _: BlockRecoveryUnit, _: BlockParsingKernel): BlockUnitParseResult {
        throw IllegalStateException("AutoAnchor has no syntax recovery unit")
    }
    public func captureExportProjection(tree: PersistentDocumentVersion, effects: OwnedEffectSnapshot,
        _: Array<String>, previous: ?NodeExportProjection, changedNodeIds: Array<Int64>): ?NodeExportProjection {
        return Some(AutoAnchorExportProjection.capture(tree, currentAutoAnchorConfiguration(effects, config),
            previous.flatMap({ value => value as AutoAnchorExportProjection }), changedNodeIds))
    }
}
