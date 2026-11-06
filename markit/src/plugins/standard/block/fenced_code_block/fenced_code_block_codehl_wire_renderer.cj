package markit.plugins.standard.block.fenced_code_block

import seajson.JsonWriter
import std.collection.HashSet
import markit.core.nodes.Node
import markit.core.editing.{SourceAnchor, AnchorAffinity}
import markit.core.document.PersistentDocumentVersion
import markit.core.render.{HtmlWriter, RenderRegistry, StringHtmlWriter, writeSourceRange}

// A CodeHL-only projection onto the existing ordered node protocol. The
// caller owns immutable service versions and its negative-even wire allocator.
// No document traversal, native/full export, parser or protocol is defined here.
public class FencedCodeWireRenderer {
    public FencedCodeWireRenderer(private let unitId: Int64, private let payload: FencePayload,
        private let service: FencedCodeLineService, private let wireId: (Int64, Int64, String) -> Int64,
        private let sourceTree!: ?PersistentDocumentVersion = None) {}

    private func findGroup(groups: Array<FencedCodeServiceGroup>, id: Int64): ?FencedCodeServiceGroup {
        for (group in groups) { if (group.groupId == id) { return Some(group) } }
        return None
    }
    private func parts(group: FencedCodeServiceGroup): Array<String> {
        return if (group.useCodehl) { ["light", "dark"] } else { ["plain"] }
    }
    private func childSlot(start: Int64, end: Int64): String {
        return "<markit-slot data-children-start=\"${start}\" data-children-end=\"${end}\"></markit-slot>"
    }
    private func bodySlot(): String { return "<markit-slot data-children=\"preserve\"></markit-slot>" }
    private func body(row: FencedCodeServiceRow, part: String): String {
        return if (part == "dark") { row.darkBody } else { row.lightBody }
    }
    private func rowTemplate(group: FencedCodeServiceGroup, index: Int64): String {
        let row = group.row(index)
        let wrapper = if (group.useCodehl) { fencedCodeServiceRowShell(row, bodySlot()) } else { bodySlot() }
        return group.rowSeparator(index) + wrapper
    }
    private func writeAnchor(w: JsonWriter, anchor: SourceAnchor): Unit {
        w.beginObject().name("documentId").value(anchor.source.documentId).name("version").value(anchor.source.version)
            .name("byteOffset").value(anchor.byteOffset).name("affinity").value(
                if (anchor.affinity == AnchorAffinity.Before) { "before" } else { "after" }).endObject()
    }
    private func writeBody(w: JsonWriter, group: FencedCodeServiceGroup, index: Int64, part: String): Unit {
        let row = group.row(index)
        w.beginObject().name("nodeId").value(wireId(group.groupId, row.lineId, "${part}.body"))
            .name("type").value("element").name("htmlTemplate").value(body(row, part))
            .name("sourceNodeId").value(unitId).name("sourceField").value("literal")
            .name("groupId").value(group.groupId).name("lineId").value(row.lineId)
        if (let Some(anchors) <- row.sourceAnchors) {
            let (start, end) = anchors
            w.name("sourceStart"); writeAnchor(w, start); w.name("sourceEnd"); writeAnchor(w, end)
            if (let Some(tree) <- sourceTree) {
                writeSourceRange(w, tree.version,
                    tree.resolve(start).flatMap({ at => tree.sourceCoordinateAtByte(at) }),
                    tree.resolve(end).flatMap({ at => tree.sourceCoordinateAtByte(at) }))
            }
        }
        w.name("childIds").beginArray().endArray().endObject()
    }
    private func writeRow(w: JsonWriter, group: FencedCodeServiceGroup, index: Int64, part: String): Unit {
        let row = group.row(index)
        w.beginObject().name("nodeId").value(wireId(group.groupId, row.lineId, "${part}.row"))
            .name("type").value("element").name("htmlTemplate").value(rowTemplate(group, index))
            .name("childIds").beginArray().value(wireId(group.groupId, row.lineId, "${part}.body")).endArray()
            .name("children").beginArray()
        writeBody(w, group, index, part)
        w.endArray().endObject()
    }
    private func writeGroup(w: JsonWriter, group: FencedCodeServiceGroup, part: String, retain: Bool): Unit {
        w.beginObject().name("nodeId").value(wireId(group.groupId, 0, "${part}.group"))
        if (retain) { w.name("retain").value(true).endObject(); return }
        w.name("type").value("element").name("htmlTemplate").value(bodySlot()).name("childIds").beginArray()
        for (i in 0..group.lineCount) { w.value(wireId(group.groupId, group.tokens.line(i).id, "${part}.row")) }
        w.endArray().name("children").beginArray()
        for (i in 0..group.lineCount) { writeRow(w, group, i, part) }
        w.endArray().endObject()
    }
    private func grouped(groups: Array<FencedCodeServiceGroup>): Bool {
        return groups.size != 1 || groups[0].grouped
    }
    private func unitTemplate(next: FencedCodeLineService, node: Node, registry: RenderRegistry): String {
        if (node.string("render") == Some("false")) { return "" }
        let groups = next.groups; let source = next.renderPayload
        let renderer = FencedCodeBlockHtmlRenderer(config: source.config); let out = StringHtmlWriter()
        let renderGroup = { index: Int64, writer: HtmlWriter =>
            let group = groups[index]
            // Every CodeHL group has two existing child-group records; plain
            // groups have one. This is a bounded group count, never a row scan.
            var at: Int64 = 0
            for (i in 0..index) { at += if (groups[i].useCodehl) { 2 } else { 1 } }
            let light = childSlot(at, at + 1)
            let dark = if (group.useCodehl) { childSlot(at + 1, at + 2) } else { "" }
            let highlights = if (grouped(groups)) {
                FencedCodeBlockLineRuleUtils.convertGlobalHighlightLinesToLocal(source.highlightLines, group.firstLine + 1, group.lineCount)
            } else { source.highlightLines }
            let translations = if (grouped(groups)) {
                FencedCodeBlockLineRuleUtils.convertGlobalI18nLinesToLocal(source.i18nLines, group.firstLine + 1, group.lineCount)
            } else { source.i18nLines }
            renderer.writeServiceGroup(node, group.language, highlights, translations,
                if (group.useCodehl) { fencedCodeServiceTokenShell(group, source, light) } else { light },
                if (group.useCodehl) { fencedCodeServiceTokenShell(group, source, dark) } else { "" }, group.useCodehl, writer, registry)
        }
        if (grouped(groups)) {
            renderer.writeGroupContainers(node, Array<String>(groups.size, { i => groups[i].filename }), out, registry, renderGroup)
        } else { renderGroup(0, out) }
        return out.toString()
    }
    private func writeUnit(w: JsonWriter, next: FencedCodeLineService, node: Node, registry: RenderRegistry,
        children: Bool, retained: Array<FencedCodeServiceGroup>): Unit {
        w.beginObject().name("nodeId").value(unitId).name("type").value("element")
            .name("htmlTemplate").value(unitTemplate(next, node, registry))
        if (let Some(tree) <- sourceTree) {
            writeSourceRange(w, tree.version, tree.sourceCoordinateAtByte(node.sourceSpan.startByte),
                tree.sourceCoordinateAtByte(node.sourceSpan.endByte))
        }
        if (!children) { w.name("preserveChildren").value(true).endObject(); return }
        w.name("childIds").beginArray()
        for (group in next.groups) { for (part in parts(group)) { w.value(wireId(group.groupId, 0, "${part}.group")) } }
        w.endArray().name("children").beginArray()
        for (group in next.groups) {
            let old = findGroup(retained, group.groupId)
            let reuse = old.map({ before => before.useCodehl == group.useCodehl }) ?? false
            for (part in parts(group)) { writeGroup(w, group, part, reuse) }
        }
        w.endArray().endObject()
    }
    public func writeTemplate(w: JsonWriter, node: Node, registry: RenderRegistry): Unit {
        writeUnit(w, service, node, registry, false, [])
    }
    public func writeInitial(w: JsonWriter, node: Node, registry: RenderRegistry): Unit {
        writeUnit(w, service, node, registry, true, [])
    }
    private func metadata(w: JsonWriter, group: FencedCodeServiceGroup, index: Int64, written: HashSet<Int64>): Unit {
        let row = group.row(index)
        for (part in parts(group)) {
            let id = wireId(group.groupId, row.lineId, "${part}.row")
            if (written.contains(id)) { continue }; written.add(id)
            w.beginObject().name("op").value("nodeTemplate").name("node").beginObject()
                .name("nodeId").value(id).name("type").value("element").name("htmlTemplate").value(rowTemplate(group, index))
                .name("preserveChildren").value(true).endObject().endObject()
        }
    }
    public func writeChanges(w: JsonWriter, update: FencedCodeLineServiceUpdate, node: Node, registry: RenderRegistry): Unit {
        let next = update.nextService; let groups = next.groups; let oldGroups = service.groups
        var topology = update.regroup || groups.size != oldGroups.size
        if (!topology) {
            for (i in 0..groups.size) {
                if (groups[i].groupId != oldGroups[i].groupId || groups[i].useCodehl != oldGroups[i].useCodehl) {
                    topology = true; break
                }
            }
        }
        let written = HashSet<Int64>()
        for (splice in update.rowSplices) {
            let found = findGroup(groups, splice.groupId); let previous = findGroup(oldGroups, splice.groupId)
            if (found.isNone() || previous.isNone()) { continue }
            let group = found.getOrThrow(); let old = previous.getOrThrow()
            if (group.useCodehl != old.useCodehl) { continue }
            let rows = splice.rows
            var same = splice.deleteCount == rows.size && splice.start + splice.deleteCount <= old.lineCount
            if (same) {
                for (i in 0..rows.size) {
                    if (old.tokens.line(splice.start + i).id != rows[i].lineId) { same = false; break }
                }
            }
            if (same) {
                for (i in 0..rows.size) {
                    let index = splice.start + i; let before = old.row(index); let after = group.row(index)
                    for (part in parts(group)) {
                        if (body(before, part) != body(after, part)) {
                            w.beginObject().name("op").value("nodeTemplate").name("node")
                            writeBody(w, group, index, part); w.endObject()
                        }
                    }
                    if (before.lineNumber != after.lineNumber || before.highlighted != after.highlighted ||
                        before.visible != after.visible || old.rowSeparator(index) != group.rowSeparator(index)) {
                        metadata(w, group, index, written)
                    }
                }
            } else {
                for (part in parts(group)) {
                    w.beginObject().name("op").value("spliceChildren").name("parentId").value(wireId(group.groupId, 0, "${part}.group"))
                        .name("start").value(splice.start).name("deleteCount").value(splice.deleteCount).name("inserted").beginArray()
                    for (i in 0..rows.size) { writeRow(w, group, splice.start + i, part) }
                    w.endArray().endObject()
                }
            }
        }
        for (range in update.metadataUpdates) {
            let found = findGroup(groups, range.groupId); let before = findGroup(oldGroups, range.groupId)
            if (found.isNone() || before.isNone() || found.getOrThrow().useCodehl != before.getOrThrow().useCodehl) { continue }
            let group = found.getOrThrow(); let old = before.getOrThrow()
            for (i in range.start..range.start + range.count) {
                if (i < old.lineCount && group.tokens.line(i).id == old.tokens.line(i).id) {
                    let current = group.row(i); let previous = old.row(i)
                    if (current.lineNumber == previous.lineNumber && current.highlighted == previous.highlighted &&
                        current.visible == previous.visible && group.rowSeparator(i) == old.rowSeparator(i)) { continue }
                }
                metadata(w, group, i, written)
            }
        }
        // Source/anchor and wrapper metadata use only the tiny typed shell.
        // Real regroup changes child topology; unchanged group records retain.
        w.beginObject().name("op").value("nodeTemplate").name("node")
        writeUnit(w, next, node, registry, topology, oldGroups)
        w.endObject()
    }
}
