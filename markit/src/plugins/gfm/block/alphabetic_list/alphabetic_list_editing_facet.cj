package markit.plugins.gfm.block.alphabetic_list

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*
import markit.plugins.standard.block.paragraph.{ParagraphPayload, tryParseMappedParagraphUnit}
import markit.plugins.standard.block.heading.{restoreHeadingAwareSession, revokeHeadingContributions,
    parseMappedHeadingContributions, rebaseHeadingContributions, takeHeadingPayloadUpdates}

class AlphabeticListSyntaxState <: IncrementalStatePayload {
    public AlphabeticListSyntaxState(public let itemId!: Int64 = -1, public let paragraphId!: Int64 = -1,
        public let start!: Int64 = 0, public let end!: Int64 = 0) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "gfm.alphabetic-list.v1" }
}
public class AlphabeticListEditingFacet <: BlockEditingFacet {
    public prop owner: String { get() { return "AlphabeticListPlugin" } }
    public prop grammarVersion: String { get() { return "gfm.alphabetic-list.v1" } }
    public prop preservesUntouchedChildEffects: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, AlphabeticListSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.payload is AlphabeticListSyntaxState
    }
    public func rollbackEffects(_: IncrementalParserContext, _: IncrementalCheckpoint): Bool { return true }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool { return a.owner == owner && b.owner == owner }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func owns(node: RawSyntaxNode): Bool { return node.payload is AlphabeticListPayload }
    public func restoreSession(context: BlockEditingContext, unit: BlockRecoveryUnit): Bool { return restoreHeadingAwareSession(context, unit) }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let tree = context.previous.getOrThrow()
        let payload = (node.payload as AlphabeticListPayload).getOrThrow()
        let list = if (payload.data.content.isSome()) { tree.parentOf(node.identity.nodeId).getOrThrow().syntax } else { node }
        var plan = AlphabeticListSyntaxState(start: start, end: end)
        for (item in list.overlappingChildren(start, end, { anchor => context.resolve(anchor) })) {
            let a = context.resolve(item.startAnchor).getOrThrow(); let b = context.resolve(item.endAnchor).getOrThrow()
            if (start < a || end > b) { continue }
            let data = (item.payload as AlphabeticListPayload).getOrThrow().data
            var paragraphId: Int64 = -1
            if (start >= context.resolve(data.contentStart.getOrThrow()).getOrThrow()) {
                paragraphId = alphabeticListParagraph(context, item, start, end)
            }
            plan = AlphabeticListSyntaxState(itemId: item.identity.nodeId, paragraphId: paragraphId, start: start, end: end)
            break
        }
        let saved = (list.payload as AlphabeticListPayload).getOrThrow().data.recovery
        let syntax = IncrementalCheckpoint(context.documentId, owner, saved.syntax.sourceVersion, plan, syntaxContext: grammarVersion)
        return Some(BlockRecoveryUnit(owner, list.identity.nodeId, list.startAnchor, list.endAnchor,
            saved.session, saved.kernel, syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel), provider: Some(this)))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let state = (unit.syntax.payload as AlphabeticListSyntaxState).getOrThrow(); let tree = context.previous.getOrThrow()
        if (state.paragraphId >= 0) {
            let item = (tree.raw(state.itemId).getOrThrow().payload as AlphabeticListPayload).getOrThrow()
            if (let Some(result) <- tryParseMappedParagraphUnit(context, tree.raw(state.paragraphId).getOrThrow(), state.start, state.end,
                inlineFirstLineStart: item.data.contentStart)) {
                let updates = ArrayList<BlockPayloadUpdate>()
                for (update in result.payloadUpdates) { updates.add(update) }
                let begin = tree.parentOf(state.paragraphId).getOrThrow().syntax.identity.nodeId
                for (update in alphabeticListRawUpdates(context, begin, state.start, state.end,
                    [RopeInlineTextView(context.source, state.start, state.end)])) { updates.add(update) }
                return BlockUnitParseResult(result.replacement, checkpoint(context).getOrThrow(), rawSplice: result.rawSplice,
                    payloadUpdates: updates.toArray())
            }
        }
        if (state.itemId >= 0) {
            let item = tree.raw(state.itemId).getOrThrow(); let payload = (item.payload as AlphabeticListPayload).getOrThrow()
            let first = context.resolve(item.startAnchor).getOrThrow(); let last = context.resolve(item.endAnchor).getOrThrow()
            let lines = context.lines(first, last)
            let compatible = context.session.sandboxProbe({ =>
                let nodes = context.session.parseDetachedLines(lines)
                return nodes.size == 1 && nodes[0] is AlphabeticListNode && nodes[0].children.size == 1 &&
                    (nodes[0] as AlphabeticListNode).getOrThrow().baseIndent ==
                    (payload.materializeRenderShallow() as AlphabeticListItemNode).getOrThrow().indentLevel &&
                    (nodes[0] as AlphabeticListNode).getOrThrow().startLetter ==
                    (payload.materializeRenderShallow() as AlphabeticListItemNode).getOrThrow().letter &&
                    (nodes[0] as AlphabeticListNode).getOrThrow().delimiter ==
                    (payload.materializeRenderShallow() as AlphabeticListItemNode).getOrThrow().delimiter
            })
            if (compatible) {
                alphabeticListRevoke(context, item)
                let parsed = parseMappedHeadingContributions(context.session, { => context.session.parseDetachedLines(lines) })[0]
                rebaseHeadingContributions(context.session, parsed.children.toArray())
                let nextItem = (parsed.children[0] as AlphabeticListItemNode).getOrThrow()
                let nextData = nextItem.editingData.getOrThrow()
                let parent = tree.parentOf(state.itemId).getOrThrow().syntax
                let updates = ArrayList<BlockPayloadUpdate>()
                for (update in alphabeticListRawUpdates(context, parent.identity.nodeId, first, last, [nextData.raw],
                    looseDelta: nextData.looseItems - payload.data.looseItems, endAffinity: AnchorAffinity.Before)) { updates.add(update) }
                for (update in takeHeadingPayloadUpdates(context)) { updates.add(update) }
                return BlockUnitParseResult(Node("alphabetic-list-item-splice"), checkpoint(context).getOrThrow(),
                    splice: Some(BlockChildrenEdit(parent.identity.nodeId, parent.childPosition(state.itemId), 1, [nextItem])),
                    payloadUpdates: updates.toArray())
            }
        }
        let old = tree.raw(unit.nodeId).getOrThrow(); let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax
        let index = parent.childPosition(unit.nodeId); let saved = (old.payload as AlphabeticListPayload).getOrThrow().data.recovery
        for (at in index..parent.childCount) { alphabeticListRevoke(context, parent.childAt(at)) }
        let nextId = context.session.nextNodeId
        if (!context.session.restoreEditingCheckpoint(saved.session, remapLine: Some({ line, pending =>
            context.remapRawLine(line, saved.syntax.sourceVersion, pending) }))) {
            throw IllegalArgumentException("AlphabeticList recovery could not map the original entry")
        }
        context.session.setNextNodeIdForEditing(nextId); context.session.lineIndex.bindEditableSource(context.source)
        let nodes = ArrayList<Node>(); kernel.setEmissionSink({ node => nodes.add(node) })
        for (line in context.lines(context.resolve(unit.start).getOrThrow(), context.source.byteLength)) { kernel.feed(line) }
        kernel.finish()
        return BlockUnitParseResult(Node("alphabetic-list-suffix"), checkpoint(context).getOrThrow(),
            splice: Some(BlockChildrenEdit(parent.identity.nodeId, index, parent.childCount - index, nodes.toArray())),
            payloadUpdates: takeHeadingPayloadUpdates(context))
    }
}
private func alphabeticListParagraph(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): Int64 {
    for (child in node.overlappingChildren(start, end, { anchor => context.resolve(anchor) })) {
        if (start < context.resolve(child.startAnchor).getOrThrow() || end > context.resolve(child.endAnchor).getOrThrow()) { continue }
        if (child.payload is ParagraphPayload) { return child.identity.nodeId }
        if (child.payload is StandardMappedRecoveryCarrier && !(child.payload is AlphabeticListPayload)) { continue }
        let nested = alphabeticListParagraph(context, child, start, end); if (nested >= 0) { return nested }
    }; return -1
}
private func alphabeticListRevoke(context: BlockEditingContext, node: RawSyntaxNode): Unit {
    revokeHeadingContributions(context, node); context.effects.revokeOwner(node.identity.nodeId)
    for (at in 0..node.childCount) { alphabeticListRevoke(context, node.childAt(at)) }
}
private func alphabeticListRawUpdates(context: BlockEditingContext, id: Int64, start: Int64, end: Int64,
    replacement: Array<InlineTextView>, looseDelta!: Int64 = 0, endAffinity!: AnchorAffinity = AnchorAffinity.After): Array<BlockPayloadUpdate> {
    let output = ArrayList<BlockPayloadUpdate>(); var cursor = context.previous.getOrThrow().view(id)
    while (let Some(view) <- cursor) {
        if (let old: AlphabeticListPayload <- view.syntax.payload) {
            let a = standardProjectMappedRaw(old.data.raw, SourceAnchor(context.source.identity, start, affinity: AnchorAffinity.Before), context).getOrThrow()
            let b = standardProjectMappedRaw(old.data.raw, SourceAnchor(context.source.identity, end, affinity: endAffinity), context).getOrThrow()
            let raw = old.data.raw.spliceBytes(a, b, replacement, context.source.identity, old.data.raw.mappingIdentity)
            var content = old.data.content
            if (let Some(value) <- content) {
                let left = standardProjectMappedRaw(value, SourceAnchor(context.source.identity, start, affinity: AnchorAffinity.Before), context)
                let right = standardProjectMappedRaw(value, SourceAnchor(context.source.identity, end, affinity: AnchorAffinity.After), context)
                if (left.isSome() && right.isSome()) { content = Some(value.spliceBytes(left.getOrThrow(), right.getOrThrow(), replacement, context.source.identity, value.mappingIdentity)) }
            }
            let first = context.resolve(view.syntax.startAnchor).getOrThrow(); let last = context.resolve(view.syntax.endAnchor).getOrThrow()
            let span = SourceSpan(first, last, context.source.coordinateAtByte(first).getOrThrow().runeOffset, context.source.coordinateAtByte(last).getOrThrow().runeOffset)
            let loose = old.data.looseItems + if (view.syntax.identity.nodeId == id) { looseDelta } else { 0 }
            let data = AlphabeticListEditingData(raw, old.data.recovery, old.data.provider, content: content,
                contentStart: old.data.contentStart, inlineOnly: old.data.inlineOnly, looseItems: loose)
            let tight: ?Bool = if (view.syntax.identity.nodeId == id && looseDelta != 0) { Some(loose == 0) } else { None }
            output.add(BlockPayloadUpdate(old.updated(data, span, tight: tight), view.syntax.identity.nodeId))
        }; cursor = view.parent()
    }; return output.toArray()
}
