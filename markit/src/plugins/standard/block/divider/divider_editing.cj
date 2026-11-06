package markit.plugins.standard.block.divider

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*

class DividerSyntaxState <: IncrementalStatePayload {
    public DividerSyntaxState(public let structural!: Bool = false, public let bornVersion!: Int64 = -1) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "standard.divider.v1" }
}
public class DividerNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.divider.v1" } }
    public func accepts(node: Node): Bool { return node is DividerNode }
    public func rawContentFollowsSource(_: Node): Bool { return true }
    public func createShallow(node: Node): Node {
        let value = (node as DividerNode).getOrThrow()
        return DividerNode(value.id, value.sourceSpan, marker: value.marker, markerCount: value.markerCount, editingRecovery: value.editingRecovery)
    }
}
public func registerDividerEditingCodecs(codec: NodeCodec): Unit { codec.register(DividerNodeCodec()) }

public class DividerEditingFacet <: BlockEditingFacet {
    public prop owner: String { get() { return "DividerPlugin" } }
    public prop grammarVersion: String { get() { return "standard.divider.v1" } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, DividerSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.payload is DividerSyntaxState
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool { return restore(context, saved) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool { return a.owner == owner && b.owner == owner }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func restoreSession(context: BlockEditingContext, unit: BlockRecoveryUnit): Bool {
        let state = (unit.syntax.payload as DividerSyntaxState).getOrThrow()
        let born = if (state.bornVersion < 0) { unit.syntax.sourceVersion } else { state.bornVersion }
        return context.session.restoreEditingCheckpoint(unit.session, remapLine: Some({ line, pending => context.remapRawLine(line, born, pending) }))
    }
    public func owns(node: RawSyntaxNode): Bool {
        if (let typed: TypedSyntaxPayload <- node.payload) {
            if (let value: DividerNode <- typed.materializeShallow()) { return value.editingRecovery.isSome() }
        }; return false
    }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let begin = context.resolve(node.startAnchor).getOrThrow(); let finish = context.resolve(node.endAnchor).getOrThrow()
        let position = context.source.coordinateAtByte(begin).getOrThrow()
        let line = context.source.lineAt(position.line).getOrThrow()
        // Keeping the separator grammar and the exact physical line proves
        // adjacent pending paragraphs remain separated. Otherwise use full.
        let value = ((node.payload as TypedSyntaxPayload).getOrThrow().materializeShallow() as DividerNode).getOrThrow()
        if (begin != line.startByte || finish != line.startByte + line.content.size ||
            !context.session.sandboxProbe({ => DividerBlockParser().tryParse(context.session, line.content).isSome() })) {
            let parent = context.previous.getOrThrow().parentOf(node.identity.nodeId).getOrThrow().syntax
            let at = parent.childPosition(node.identity.nodeId)
            var first = node; var saved = value.blockRecovery.getOrThrow()
            if (at > 0) {
                let preceding = parent.childAt(at - 1)
                if (let carrier: StandardBlockRecoveryCarrier <- preceding.payload) {
                    first = preceding; saved = carrier.blockRecovery.getOrThrow()
                }
            }
            let syntax = IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
                DividerSyntaxState(structural: true, bornVersion: saved.syntax.sourceVersion), syntaxContext: grammarVersion)
            return Some(BlockRecoveryUnit(owner, first.identity.nodeId, first.startAnchor,
                SourceAnchor(context.source.identity, context.source.byteLength, affinity: AnchorAffinity.After),
                saved.session, saved.kernel, syntax, expectedExit: Some(checkpoint(context).getOrThrow()),
                expectedKernel: Some(saved.expectedKernel), provider: Some(this)))
        }
        return Some(value.blockRecovery.getOrThrow().unit(owner, node))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let output = ArrayList<Node>(); kernel.setEmissionSink({ node => output.add(node) })
        for (line in context.lines(context.resolve(unit.start).getOrThrow(), context.resolve(unit.end).getOrThrow())) { kernel.feed(line) }
        kernel.finish()
        let tree = context.previous.getOrThrow(); let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax
        let at = parent.childPosition(unit.nodeId)
        let structural = (unit.syntax.payload as DividerSyntaxState).getOrThrow().structural
        return BlockUnitParseResult(Node("divider-local-splice"), checkpoint(context).getOrThrow(),
            splice: Some(BlockChildrenEdit(parent.identity.nodeId, at, if (structural) { parent.childCount - at } else { 1 }, output.toArray())))
    }
}
