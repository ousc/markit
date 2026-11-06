package markit.plugins.standard.block.list

import std.collection.ArrayList
import markit.core.block.{BlockEditingContext, BlockPayloadUpdate}
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.standardProjectMappedRaw
import markit.utils.TextRenderUtils

// Canonical marker spelling and normalized LF are grammar output. Synthetic
// marker interiors collapse onto the token's physical start; this monotone
// coordinate relation cannot prove an individual physical scalar's spelling.
private class ListRawSpelling <: InlineTextView {
    public ListRawSpelling(private let identity: SourceVersionIdentity, private let text: String,
        private let first: Int64, private let last: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "list.spelling:${first}:${last}" } }
    public prop byteLength: Int64 { get() { return text.size } }
    public func readByte(at: Int64): Byte { return text[at] }
    public func sliceBytes(a: Int64, b: Int64): String { return text[a..b] }
    public func runeOffsetAtByte(at: Int64): Int64 {
        var count: Int64 = 0; for (_ in text[0..at].runes()) { count += 1 }; return count
    }
    public func mapByte(at: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (at >= 0 && at < byteLength) { return Some(SourceAnchor(source, first, affinity: affinity)) }
        if (at == byteLength) { return Some(SourceAnchor(source, last, affinity: affinity)) }
        return None
    }
}
public func listItemRawView(context: BlockEditingContext, item: ListItemData, last: Bool, id: Int64): MappedInlineTextView {
    let parts = ArrayList<InlineTextView>()
    let prefix = TextRenderUtils.indentSpaces(item.indent) + if (item.number > 0) {
        item.number.toString() + String.fromUtf8([item.delimiter]) + " "
    } else { String.fromUtf8([item.marker]) + " " }
    parts.add(ListRawSpelling(context.source.identity, prefix, item.firstLineSpan.startByte, item.firstLineContentSpan.startByte))
    parts.add(RopeInlineTextView(context.source, item.firstLineContentSpan.startByte, item.firstLineContentSpan.endByte))
    var previousEnd = item.firstLineSpan.endByte
    for (line in item.continuationLines) {
        parts.add(ListRawSpelling(context.source.identity, "\n", previousEnd, line.span.startByte))
        parts.add(RopeInlineTextView(context.source, line.span.endByte - line.text.size, line.span.endByte))
        previousEnd = line.span.endByte
    }
    if (!last || item.endsWithTerminator()) {
        let line = context.source.coordinateAtByte(previousEnd).getOrThrow().line
        let next = context.source.byteAtLineColumn(line + 1, 0) ?? previousEnd
        parts.add(ListRawSpelling(context.source.identity, "\n", previousEnd, next))
    }
    return MappedInlineTextView(parts.toArray(), context.source.identity, "list.item.raw:${id}")
}
private func listSpliceView(context: BlockEditingContext, old: MappedInlineTextView,
    start: Int64, end: Int64, replacement: Array<InlineTextView>, endAffinity!: AnchorAffinity = AnchorAffinity.After): ?MappedInlineTextView {
    let a = standardProjectMappedRaw(old, SourceAnchor(context.source.identity, start, affinity: AnchorAffinity.Before), context)
    let b = standardProjectMappedRaw(old, SourceAnchor(context.source.identity, end, affinity: endAffinity), context)
    if (a.isNone() || b.isNone() || a.getOrThrow() > b.getOrThrow()) { return None }
    return Some(old.spliceBytes(a.getOrThrow(), b.getOrThrow(), replacement,
        context.source.identity, old.mappingIdentity))
}
public func listAncestorRawUpdates(context: BlockEditingContext, ownerId: Int64,
    start: Int64, end: Int64): Array<BlockPayloadUpdate> {
    return listReplaceAncestorRaw(context, ownerId, start, end, [RopeInlineTextView(context.source, start, end)])
}
public func listReplaceAncestorRaw(context: BlockEditingContext, ownerId: Int64,
    start: Int64, end: Int64, replacement: Array<InlineTextView>, looseDelta!: Int64 = 0,
    endAffinity!: AnchorAffinity = AnchorAffinity.After): Array<BlockPayloadUpdate> {
    let output = ArrayList<BlockPayloadUpdate>()
    var cursor = context.previous.getOrThrow().view(ownerId)
    while (let Some(view) <- cursor) {
        if (let old: ListPayload <- view.syntax.payload) {
            let raw = listSpliceView(context, old.data.raw, start, end, replacement, endAffinity: endAffinity).getOrThrow()
            var content = old.content
            if (let Some(value) <- content) {
                if (let Some(updated) <- listSpliceView(context, value, start, end, replacement)) { content = Some(updated) }
            }
            let a = context.resolve(view.syntax.startAnchor).getOrThrow(); let b = context.resolve(view.syntax.endAnchor).getOrThrow()
            let span = SourceSpan(a, b, context.source.coordinateAtByte(a).getOrThrow().runeOffset,
                context.source.coordinateAtByte(b).getOrThrow().runeOffset)
            let data = ListEditingData(raw, old.data.recovery, old.data.provider, inlineOnly: old.data.inlineOnly,
                contentStart: old.data.contentStart, contentEnd: old.data.contentEnd, content: content,
                looseItems: old.data.looseItems + if (view.syntax.identity.nodeId == ownerId) { looseDelta } else { 0 })
            let tight = if (view.syntax.identity.nodeId == ownerId && looseDelta != 0) { Some(data.looseItems == 0) } else { Option<Bool>.None }
            output.add(BlockPayloadUpdate(old.updated(data, span, content, tight: tight), view.syntax.identity.nodeId))
        }
        cursor = view.parent()
    }
    return output.toArray()
}
