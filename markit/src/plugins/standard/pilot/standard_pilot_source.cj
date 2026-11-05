package markit.plugins.standard.pilot

import seajson.JsonWriter
import std.collection.ArrayList
import markit.core.document.PersistentDocumentVersion
import markit.core.nodes.{RawSyntaxNode, PersistentTextPayload}
import markit.core.editing.{AnchorAffinity, SourceAnchor}
import markit.core.inline.InlineTextView
import markit.plugins.standard.block.paragraph.ParagraphPayload
import markit.plugins.standard.editing.StandardParagraphInlineView

private func pilotLiteralView(tree: PersistentDocumentVersion, record: RawSyntaxNode): ?InlineTextView {
    let path = ArrayList<Int64>()
    var parent = tree.parentOf(record.identity.nodeId)
    while (let Some(node) <- parent) {
        if (let paragraph: ParagraphPayload <- node.syntax.payload) {
            var snapshot = paragraph.snapshot
            var view: InlineTextView = paragraph.view
            var at = path.size
            while (at > 0) {
                at -= 1
                if (let Some(holder) <- snapshot.nestedOwner(path[at])) {
                    snapshot = holder.snapshot; view = snapshot.view
                }
            }
            return Some(view)
        }
        path.add(node.syntax.identity.nodeId)
        parent = node.parent()
    }
    return None
}

// Initial records and hot literal splices consume the same original mapper.
// The raw wholeSpan may contain a quote prefix; exact runs start only at the
// actual After/Before content boundaries supplied by that mapper.
internal func writePilotLiteralSourceRuns(w: JsonWriter, tree: PersistentDocumentVersion,
    record: RawSyntaxNode, text: PersistentTextPayload): Unit {
    let optional = pilotLiteralView(tree, record)
    let span = tree.resolvedSpan(record)
    if (span.isNone()) { return }; let physical = span.getOrThrow()
    if (optional.isNone()) {
        // Heading/other owned inline Text has no Paragraph mapper. Grant only
        // byte-for-byte captured-source identity, never an equal-width guess.
        // Existing mappers that return unknown never enter this fallback.
        if (!tree.sourceTextEquals(physical.startByte, physical.endByte, text)) { return }
        let first = tree.sourceCoordinateAtByte(physical.startByte)
        let last = tree.sourceCoordinateAtByte(physical.endByte)
        if (first.isNone() || last.isNone() || last.getOrThrow().utf16Offset - first.getOrThrow().utf16Offset != text.utf16Length) { return }
        w.name("sourceRuns").beginArray()
        if (text.byteLength > 0) {
            w.beginArray().value(0).value(text.utf16Length).value(first.getOrThrow().utf16Offset).value(last.getOrThrow().utf16Offset).endArray()
        }
        w.endArray(); return
    }
    // Keep an actual unknown/unmapped owned view distinct from no owner: it
    // must not be replaced by the standalone source-identity fallback above.
    let typed = optional.getOrThrow() as StandardParagraphInlineView
    if (typed.isNone()) { return }; let view = typed.getOrThrow()
    let resolve = { anchor: SourceAnchor => tree.resolve(anchor) }
    let start = view.mapped.projectSourceByte(physical.startByte, AnchorAffinity.After, resolve)
    let end = view.mapped.projectSourceByte(physical.endByte, AnchorAffinity.Before, resolve)
    if (start.isNone() || end.isNone()) { return }
    if (let Some(runs) <- view.literalSourceRuns(start.getOrThrow(), end.getOrThrow(), text,
        resolve, { at => tree.sourceCoordinateAtByte(at) })) {
        w.name("sourceRuns").beginArray()
        for ((a, b, c, d) in runs) { w.beginArray().value(a).value(b).value(c).value(d).endArray() }
        w.endArray()
    }
}
