package markit.plugins.standard.block.list

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.nodes.*
import markit.core.inline.InlineTextView
import markit.core.source.{SourceSpan, EditableRopeVersion}
import markit.plugins.standard.editing.*
import markit.plugins.standard.block.paragraph.{tryParseMappedParagraphUnit, ParagraphPayload}
import markit.plugins.standard.block.heading.{restoreHeadingAwareSession, revokeHeadingContributions, takeHeadingPayloadUpdates,
    parseMappedHeadingContributions, rebaseHeadingContributions}

public class ListSyntaxState <: IncrementalStatePayload {
    public ListSyntaxState(public let parentId!: Int64 = -1, public let itemIndex!: Int64 = -1,
        public let paragraphId!: Int64 = -1, public let editStart!: Int64 = 0, public let editEnd!: Int64 = 0) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "standard.list.closed.v1" }
}
public class ListEditingFacet <: BlockEditingFacet {
    public prop owner: String { get() { return "ListPlugin" } }
    public prop grammarVersion: String { get() { return "list-v1" } }
    public prop preservesUntouchedChildEffects: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, ListSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.syntaxContext == grammarVersion &&
            saved.payload is ListSyntaxState && context.writeState(owner, saved.payload)
    }
    public func rollbackEffects(context: IncrementalParserContext, _: IncrementalCheckpoint): Bool { return context.revokeOwnerEffects(owner) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.owner == owner && b.owner == owner && a.syntaxContext == grammarVersion && b.syntaxContext == grammarVersion
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func owns(node: RawSyntaxNode): Bool { return node.payload is ListPayload }
    public func restoreSession(context: BlockEditingContext, unit: BlockRecoveryUnit): Bool { return restoreHeadingAwareSession(context, unit) }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let tree = context.previous.getOrThrow()
        var list = node
        // The scheduler may find an item first. Recovery always retains its
        // enclosing list metadata and uses actual stable tree ancestry.
        if (node.payload is ListPayload && (node.payload as ListPayload).getOrThrow().data.content.isSome()) {
            list = tree.parentOf(node.identity.nodeId).getOrThrow().syntax
        }
        var plan = ListSyntaxState(editStart: start, editEnd: end)
        for (item in list.overlappingChildren(start, end, { anchor => context.resolve(anchor) })) {
            let i = list.childPosition(item.identity.nodeId)
            let a = context.resolve(item.startAnchor).getOrThrow(); let b = context.resolve(item.endAnchor).getOrThrow()
            if (start < a || end > b) { continue }
            let payload = (item.payload as ListPayload).getOrThrow()
            let markerEnd = context.resolve(payload.data.contentStart.getOrThrow()).getOrThrow()
            // Changing indentation/marker ownership belongs to the actual
            // continuation grammar, not an inline sub-session.
            if (start >= markerEnd) {
                let paragraph = listParagraphAt(context, item, start, end)
                plan = ListSyntaxState(parentId: list.identity.nodeId, itemIndex: i,
                    paragraphId: paragraph, editStart: start, editEnd: end)
            }
            break
        }
        let saved = (list.payload as ListPayload).getOrThrow().data.recovery
        let syntax = IncrementalCheckpoint(context.documentId, owner, saved.syntax.sourceVersion, plan, syntaxContext: grammarVersion)
        return Some(BlockRecoveryUnit(owner, list.identity.nodeId, list.startAnchor, list.endAnchor,
            saved.session, saved.kernel, syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel), provider: Some(this)))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let plan = (unit.syntax.payload as ListSyntaxState).getOrThrow()
        let tree = context.previous.getOrThrow()
        if (plan.paragraphId >= 0) {
            let paragraph = tree.raw(plan.paragraphId).getOrThrow()
            if (let Some(local) <- tryParseMappedParagraphUnit(context, paragraph, plan.editStart, plan.editEnd)) {
                let updates = ArrayList<BlockPayloadUpdate>()
                for (update in local.payloadUpdates) { updates.add(update) }
                let actualParent = tree.parentOf(paragraph.identity.nodeId).getOrThrow().syntax
                for (update in listAncestorRawUpdates(context, actualParent.identity.nodeId, plan.editStart, plan.editEnd)) { updates.add(update) }
                return BlockUnitParseResult(local.replacement, checkpoint(context).getOrThrow(), rawSplice: local.rawSplice,
                    payloadUpdates: updates.toArray(), reason: "list item inline window")
            }
        }
        if (plan.itemIndex >= 0) {
            let list = tree.raw(plan.parentId).getOrThrow(); let item = list.childAt(plan.itemIndex)
            let payload = (item.payload as ListPayload).getOrThrow()
            let first = context.resolve(payload.data.raw.mapByte(0, AnchorAffinity.Before).getOrThrow()).getOrThrow()
            let last = context.resolve(payload.data.raw.mapByte(payload.data.raw.byteLength, AnchorAffinity.After).getOrThrow()).getOrThrow()
            let lines = context.lines(first, last)
            // A real grammar probe determines whether this item is still an
            // independent list window. Probe state/effects are rolled back.
            let compatible = context.session.sandboxProbe({ =>
                let nodes = context.session.parseDetachedLines(lines)
                return nodes.size == 1 && nodes[0] is EditingListCarrier && nodes[0].kind == "List" &&
                    listSameKind(payload.materializeRenderShallow(), nodes[0])
            })
            if (compatible) {
                revokeHeadingContributions(context, item); revokeListOwners(context, item)
                let nodes = parseMappedHeadingContributions(context.session, { => context.session.parseDetachedLines(lines) })
                let parsed = nodes[0]; rebaseHeadingContributions(context.session, parsed.children.toArray())
                let replacements = ArrayList<InlineTextView>()
                for (child in parsed.children) { replacements.add((child as EditingListCarrier).getOrThrow().listData.getOrThrow().raw) }
                let updates = ArrayList<BlockPayloadUpdate>()
                let loose = (parsed as EditingListCarrier).getOrThrow().listData.getOrThrow().looseItems - payload.data.looseItems
                for (update in listReplaceAncestorRaw(context, plan.parentId, first, last, replacements.toArray(), looseDelta: loose,
                    endAffinity: AnchorAffinity.Before)) { updates.add(update) }
                for (update in takeHeadingPayloadUpdates(context)) { updates.add(update) }
                return BlockUnitParseResult(Node("list-item-splice"), checkpoint(context).getOrThrow(),
                    splice: Some(BlockChildrenEdit(plan.parentId, plan.itemIndex, 1, parsed.children.toArray())),
                    payloadUpdates: updates.toArray(), reason: "list item grammar window")
            }
        }
        // Ownership changes re-enter the original parser. They can alter tight
        // aggregation or merge following content, so use its real suffix exit.
        let old = tree.raw(unit.nodeId).getOrThrow(); let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax
        let first = parent.childPosition(unit.nodeId); let count = parent.childCount - first
        for (i in first..parent.childCount) { revokeListTree(context, parent.childAt(i)) }
        let parsed = ArrayList<Node>(); kernel.setEmissionSink({ value: Node => parsed.add(value) })
        let a = context.resolve(unit.start).getOrThrow()
        let physical = context.source.byteAtLineColumn(context.source.coordinateAtByte(a).getOrThrow().line, 0).getOrThrow()
        for (line in context.lines(physical, context.source.byteLength)) { kernel.feed(line) }
        kernel.finish()
        return BlockUnitParseResult(Node("list-structural-splice"), checkpoint(context).getOrThrow(),
            splice: Some(BlockChildrenEdit(parent.identity.nodeId, first, count, parsed.toArray())),
            payloadUpdates: takeHeadingPayloadUpdates(context), reason: "list marker or item ownership changed")
    }
}
// A mapped enclosing provider has already proved its physical prefixes. List
// still proves item-marker ownership before delegating to the real paragraph.
public func tryParseMappedListUnit(context: BlockEditingContext, list: RawSyntaxNode,
    start: Int64, end: Int64): ?BlockUnitParseResult {
    for (item in list.overlappingChildren(start, end, { anchor => context.resolve(anchor) })) {
        if (let payload: ListPayload <- item.payload) {
            if (payload.data.contentStart.isNone() || start < context.resolve(payload.data.contentStart.getOrThrow()).getOrThrow()) { return None }
            let paragraphId = listParagraphAt(context, item, start, end)
            if (paragraphId < 0) { return None }
            if (let Some(local) <- tryParseMappedParagraphUnit(context, context.previous.getOrThrow().raw(paragraphId).getOrThrow(), start, end)) {
                let updates = ArrayList<BlockPayloadUpdate>()
                for (update in local.payloadUpdates) { updates.add(update) }
                let actualParent = context.previous.getOrThrow().parentOf(paragraphId).getOrThrow().syntax
                for (update in listAncestorRawUpdates(context, actualParent.identity.nodeId, start, end)) { updates.add(update) }
                return Some(BlockUnitParseResult(local.replacement, ListEditingFacet().checkpoint(context).getOrThrow(),
                    rawSplice: local.rawSplice, payloadUpdates: updates.toArray(), reason: "mapped list item inline window"))
            }
        }
    }
    return None
}
private func listParagraphAt(context: BlockEditingContext, root: RawSyntaxNode, start: Int64, end: Int64): Int64 {
    for (child in root.overlappingChildren(start, end, { anchor => context.resolve(anchor) })) {
        let a = context.resolve(child.startAnchor).getOrThrow(); let b = context.resolve(child.endAnchor).getOrThrow()
        if (start < a || end > b) { continue }
        if (child.payload is ParagraphPayload) { return child.identity.nodeId }
        if (!(child.payload is ListPayload)) {
            if (child.payload is StandardMappedRecoveryCarrier) { continue }
            if (let typed: TypedSyntaxPayload <- child.payload) {
                if (typed.materializeShallow() is StandardMappedRecoveryCarrier) { continue }
            }
        }
        let nested = listParagraphAt(context, child, start, end)
        if (nested >= 0) { return nested }
    }
    return -1
}
private func revokeListTree(context: BlockEditingContext, root: RawSyntaxNode): Unit {
    revokeHeadingContributions(context, root); revokeListOwners(context, root)
}
private func revokeListOwners(context: BlockEditingContext, root: RawSyntaxNode): Unit {
    context.effects.revokeOwner(root.identity.nodeId)
    for (i in 0..root.childCount) { revokeListOwners(context, root.childAt(i)) }
}
private func listSameKind(item: Node, list: Node): Bool {
    if (let ordered: OrderedListItemNode <- item) {
        if (let parsed: OrderedListNode <- list) { return ordered.indentLevel == parsed.baseIndent && ordered.delimiter == parsed.delimiter }
        return false
    }
    if (let unordered: UnorderedListItemNode <- item) {
        if (let parsed: UnorderedListNode <- list) { return unordered.indentLevel == parsed.baseIndent }
    }
    return false
}
