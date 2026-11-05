package markit.plugins.commonmark.block.setext_heading

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.nodes.*
import markit.plugins.standard.editing.recoverStandardMappedAncestor
import markit.plugins.standard.block.heading.{HeadingEditingFacet, EditingHeadingNode, HeadingSyntaxState,
    restoreHeadingAwareSession, revokeHeadingContributions, takeHeadingPayloadUpdates}

public class SetextHeadingEditingFacet <: BlockEditingFacet {
    public prop owner: String { get() { return "SetextHeadingPlugin" } }
    public prop grammarVersion: String { get() { return "setext-v1" } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, HeadingSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.syntaxContext == grammarVersion && saved.payload is HeadingSyntaxState
    }
    public func rollbackEffects(context: IncrementalParserContext, _: IncrementalCheckpoint): Bool { return context.revokeOwnerEffects(owner) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.owner == owner && b.owner == owner && a.syntaxContext == grammarVersion && b.syntaxContext == grammarVersion
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func owns(node: RawSyntaxNode): Bool {
        if (let typed: TypedSyntaxPayload <- node.payload) {
            if (let heading: EditingHeadingNode <- typed.materializeShallow()) {
                return heading.blockRecovery.getOrThrow().syntax.owner == owner
            }
        }
        return false
    }
    public func restoreSession(context: BlockEditingContext, unit: BlockRecoveryUnit): Bool { return restoreHeadingAwareSession(context, unit) }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let heading = ((node.payload as TypedSyntaxPayload).getOrThrow().materializeShallow() as EditingHeadingNode).getOrThrow()
        let saved = heading.blockRecovery.getOrThrow()
        let first = context.resolve(node.startAnchor).getOrThrow(); let last = context.resolve(node.endAnchor).getOrThrow()
        let markerLine = context.source.lineAt(context.source.coordinateAtByte(last).getOrThrow().line).getOrThrow()
        let remainsHeading = SetextHeadingParser().markerLevel(markerLine.content) != 0
        let physical = context.source.byteAtLineColumn(context.source.coordinateAtByte(first).getOrThrow().line, 0).getOrThrow()
        return Some(BlockRecoveryUnit(owner, node.identity.nodeId,
            SourceAnchor(context.source.identity, physical, affinity: AnchorAffinity.Before),
            SourceAnchor(context.source.identity, if (remainsHeading) { last } else { context.source.byteLength }, affinity: AnchorAffinity.After),
            saved.session, saved.kernel, saved.syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel), provider: Some(this)))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let tree = context.previous.getOrThrow(); let old = tree.raw(unit.nodeId).getOrThrow()
        let end = context.resolve(unit.end).getOrThrow(); let oldEnd = context.resolve(old.endAnchor).getOrThrow()
        if (end == oldEnd) {
            let actual = HeadingEditingFacet().parseUnit(context, unit, kernel)
            return BlockUnitParseResult(actual.replacement, checkpoint(context).getOrThrow(), payloadUpdates: actual.payloadUpdates,
                converged: actual.converged, reason: "setext title and underline window", splice: actual.splice,
                rawReplacement: actual.rawReplacement, rawSplice: actual.rawSplice)
        }
        let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax; let first = parent.childPosition(unit.nodeId)
        for (i in first..parent.childCount) {
            revokeHeadingContributions(context, parent.childAt(i)); revokeSetextOwners(context, parent.childAt(i))
        }
        let output = ArrayList<Node>(); kernel.setEmissionSink({ value: Node => output.add(value) })
        for (line in context.lines(context.resolve(unit.start).getOrThrow(), end)) { kernel.feed(line) }
        kernel.finish()
        let updates = ArrayList<BlockPayloadUpdate>()
        for (update in takeHeadingPayloadUpdates(context)) {
            if (setextUpdateSurvives(context, parent.identity.nodeId, first, update.nodeId)) { updates.add(update) }
        }
        return BlockUnitParseResult(Node("setext-structural-splice"), checkpoint(context).getOrThrow(),
            splice: Some(BlockChildrenEdit(parent.identity.nodeId, first, parent.childCount - first, output.toArray())),
            payloadUpdates: updates.toArray(), reason: "setext underline ownership changed")
    }
}
private func setextUpdateSurvives(context: BlockEditingContext, parentId: Int64, first: Int64, nodeId: Int64): Bool {
    let tree = context.previous.getOrThrow()
    var current = nodeId; var cursor = tree.parentOf(current)
    while (let Some(parent) <- cursor) {
        if (parent.syntax.identity.nodeId == parentId) { return parent.syntax.childPosition(current) < first }
        current = parent.syntax.identity.nodeId; cursor = parent.parent()
    }
    return true
}
private func revokeSetextOwners(context: BlockEditingContext, node: RawSyntaxNode): Unit {
    context.effects.revokeOwner(node.identity.nodeId)
    for (i in 0..node.childCount) { revokeSetextOwners(context, node.childAt(i)) }
}
