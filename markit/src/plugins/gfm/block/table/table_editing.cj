package markit.plugins.gfm.block.table

import std.collection.{ArrayList, HashSet}
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.{SourceSpan, SourceLine}
import markit.core.document.PersistentDocumentVersion
import markit.core.session.OwnedEffectSnapshot
import markit.plugins.standard.editing.*
import markit.plugins.standard.block.divider.DividerNode

class TableSyntaxState <: IncrementalStatePayload {
    public TableSyntaxState(public let rowId!: Int64 = -1, public let start!: Int64 = -1,
        public let end!: Int64 = -1, public let structural!: Bool = false) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "gfm.table.v1" }
}
private class TableNewlineView <: InlineTextView {
    public TableNewlineView(private let identity: SourceVersionIdentity, private let begin: Int64, private let end: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "gfm.table.newline" } }
    public prop byteLength: Int64 { get() { return 1 } }
    public func readByte(index: Int64): Byte {
        if (index != 0) { throw IllegalArgumentException("Table newline index") }; return b'\n'
    }
    public func sliceBytes(start: Int64, finish: Int64): String {
        if (start < 0 || finish < start || finish > 1) { throw IllegalArgumentException("Table newline range") }
        return if (start == finish) { "" } else { "\n" }
    }
    public func runeOffsetAtByte(index: Int64): Int64 {
        if (index < 0 || index > 1) { throw IllegalArgumentException("Table newline boundary") }; return index
    }
    public func mapByte(index: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (index < 0 || index > 1) { return None }
        return Some(SourceAnchor(identity, if (index == 0) { begin } else { end }, affinity: affinity))
    }
}


public class TableEditingData {
    public TableEditingData(public let source: EditableSourceVersion, public let raw: MappedInlineTextView,
        public let recovery: StandardBlockRecovery, public let span: SourceSpan) {}
}
public func tableEditingData(state: TableState, context: BlockEditingContext): TableEditingData {
    let lines = ArrayList<SourceLine>(); lines.add(state.headerLine); lines.add(state.alignmentLine)
    for (line in state.bodyLines) { lines.add(line) }
    let parts = ArrayList<InlineTextView>()
    for (i in 0..lines.size) {
        let line = lines[i]; parts.add(RopeInlineTextView(context.source, line.span.startByte, line.span.endByte))
        if (line.terminated) {
            let coordinate = context.source.coordinateAtByte(line.span.endByte).getOrThrow()
            let end = context.source.byteAtLineColumn(coordinate.line + 1, 0) ?? line.span.endByte
            parts.add(TableNewlineView(context.source.identity, line.span.endByte, end))
        }
    }
    return TableEditingData(context.source, MappedInlineTextView(parts.toArray(), context.source.identity,
        "table:${state.headerLine.span.startByte}"), state.editingRecovery.getOrThrow(), state.sourceSpan)
}
public class TablePayload <: MaterializableNodePayload & StandardBlockRecoveryCarrier & StandardRenderPayload {
    private let base: TableNode
    public TablePayload(node: TableNode, public let data: TableEditingData) {
        let shell = TableNode(node.id, node.sourceSpan, node.alignments.clone(), node.columnCount)
        node.copyBaseTo(shell); shell.setRawContent(""); this.base = shell
    }
    public prop codecId: String { get() { return "gfm.table.persistent.v1" } }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(data.recovery) } }
    public prop alignments: ArrayList<TableAlignment> { get() { return base.alignments.clone() } }
    public func clonePayload(): SyntaxNodePayload { return this }
    public func references(): Array<Int64> { return [] }
    public func originalSpan(): ?SourceSpan { return Some(data.span) }
    public func restore(_: Node, references: Array<Node>): Unit {
        if (!references.isEmpty()) { throw IllegalArgumentException("Unexpected table references") }
    }
    public func materializeShallow(): Node {
        let node = TableNode(base.id, data.span, base.alignments.clone(), base.columnCount)
        base.copyBaseTo(node); node.sourceSpan = data.span
        node.setRawContent(data.raw.sliceBytes(0, data.raw.byteLength)); return node
    }
    public func materializeRenderShallow(): Node {
        let node = TableNode(base.id, data.span, base.alignments.clone(), base.columnCount)
        base.copyBaseTo(node); node.sourceSpan = data.span; return node
    }
    public func updated(data: TableEditingData): TablePayload { return TablePayload(base, data) }
}
public class TableNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.table.v1" } }
    public func accepts(node: Node): Bool { return node is TableNode || node is TableRowNode || node is TableCellNode }
    public func capturePayload(node: Node, _: SourceVersionIdentity): ?SyntaxNodePayload {
        if (let table: TableNode <- node) {
            if (let Some(data) <- table.editingData) { return Some(TablePayload(table, data)) }
        }; return None
    }
    public func createShallow(node: Node): Node {
        if (let table: TableNode <- node) { return TableNode(table.id, table.sourceSpan, table.alignments.clone(), table.columnCount) }
        if (let row: TableRowNode <- node) { return TableRowNode(row.id, row.sourceSpan, row.isHeader) }
        let cell = (node as TableCellNode).getOrThrow()
        return TableCellNode(cell.id, cell.sourceSpan, cell.content, cell.alignment, cell.isHeader)
    }
}
public func registerTableEditingCodecs(codec: NodeCodec): Unit { codec.register(TableNodeCodec()) }
public class TableEditingFacet <: BlockEditingFacet {
    private let threeLine: Bool
    public init(threeLine!: Bool = false) { this.threeLine = threeLine }
    public prop owner: String { get() { return "TablePlugin" } }
    public prop grammarVersion: String { get() { return "gfm.table.v1" } }
    public prop preservesUntouchedChildEffects: Bool { get() { return true } }
    public func captureExportProjection(tree: PersistentDocumentVersion, effects: OwnedEffectSnapshot,
        _: Array<String>, previous: ?NodeExportProjection, changedNodeIds: Array<Int64>): ?NodeExportProjection {
        return Some(TableThreeLineExport(tree, changedNodeIds, previous,
            enabled: currentTableThreeLineConfiguration(effects, threeLine)))
    }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, TableSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.payload is TableSyntaxState
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool { return restore(context, saved) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool { return a.owner == owner && b.owner == owner }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func owns(node: RawSyntaxNode): Bool { return node.payload is TablePayload }
    public func restoreSession(_: BlockEditingContext, _: BlockRecoveryUnit): Bool { return true }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let payload = (node.payload as TablePayload).getOrThrow(); let data = payload.data
        var rowId: Int64 = -1
        let oldStart = standardProjectMappedRaw(data.raw,
            SourceAnchor(context.source.identity, start, affinity: AnchorAffinity.Before), context)
        let oldEnd = standardProjectMappedRaw(data.raw,
            SourceAnchor(context.source.identity, end, affinity: AnchorAffinity.After), context)
        var oneLine = oldStart.isSome() && oldEnd.isSome() && oldEnd.getOrThrow() >= oldStart.getOrThrow()
        if (oneLine) {
            for (at in oldStart.getOrThrow()..oldEnd.getOrThrow()) {
                if (data.raw.readByte(at) == b'\n' || data.raw.readByte(at) == b'\r') { oneLine = false; break }
            }
        }
        for (row in node.overlappingChildren(start, end, { anchor => context.resolve(anchor) })) {
            if (!oneLine) { break }
            let begin = context.resolve(row.startAnchor).getOrThrow(); let finish = context.resolve(row.endAnchor).getOrThrow()
            let position = context.source.coordinateAtByte(begin).getOrThrow(); let line = context.source.lineAt(position.line).getOrThrow()
            if (begin == line.startByte && finish == begin + line.content.size && start >= begin && end <= finish && TableParsingUtils.isTableRow(line.content)) {
                rowId = row.identity.nodeId; break
            }
        }
        let syntax = IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            TableSyntaxState(rowId: rowId, start: start, end: end, structural: rowId < 0), syntaxContext: grammarVersion)
        return Some(BlockRecoveryUnit(owner, node.identity.nodeId, node.startAnchor,
            if (rowId < 0) { SourceAnchor(context.source.identity, context.source.byteLength, affinity: AnchorAffinity.After) } else { node.endAnchor },
            data.recovery.session, data.recovery.kernel, syntax, expectedExit: Some(data.recovery.expectedExit), expectedKernel: Some(data.recovery.expectedKernel)))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let ownerNode = context.previous.getOrThrow().raw(unit.nodeId).getOrThrow(); let old = (ownerNode.payload as TablePayload).getOrThrow()
        let state = (unit.syntax.payload as TableSyntaxState).getOrThrow()
        if (state.structural) {
            let allocationFloor = context.session.nextNodeId
            if (!context.session.restoreEditingCheckpoint(old.data.recovery.session, remapLine: Some({ line, pending =>
                context.remapRawLine(line, old.data.recovery.syntax.sourceVersion, pending) }))) { throw IllegalArgumentException("Table structural entry unavailable") }
            context.session.setNextNodeIdForEditing(allocationFloor); context.session.lineIndex.bindEditableSource(context.source)
            let output = ArrayList<Node>(); kernel.setEmissionSink({ node => output.add(node) })
            for (line in context.lines(context.resolve(unit.start).getOrThrow(), context.source.byteLength)) { kernel.feed(line) }
            kernel.finish()
            let parent = context.previous.getOrThrow().parentOf(unit.nodeId).getOrThrow().syntax; let at = parent.childPosition(unit.nodeId)
            return BlockUnitParseResult(Node("table-structural-suffix"), checkpoint(context).getOrThrow(),
                splice: Some(BlockChildrenEdit(parent.identity.nodeId, at, parent.childCount - at, output.toArray())))
        }
        let row = context.previous.getOrThrow().raw(state.rowId).getOrThrow()
        let position = context.source.coordinateAtByte(context.resolve(row.startAnchor).getOrThrow()).getOrThrow()
        let line = context.source.lineAt(position.line).getOrThrow()
        let finish = line.startByte + line.content.size; let end = context.source.coordinateAtByte(finish).getOrThrow()
        let rowSpan = SourceSpan(line.startByte, finish, position.runeOffset, end.runeOffset)
        let header = ((row.payload as TypedSyntaxPayload).getOrThrow().materializeShallow() as TableRowNode).getOrThrow().isHeader
        let replacement = TableParser.buildRow(context.session, SourceLine(line.content, rowSpan, terminated: !line.lineEnding.isEmpty()), old.alignments, header)
        let a = standardProjectMappedRaw(old.data.raw, SourceAnchor(context.source.identity, state.start, affinity: AnchorAffinity.Before), context).getOrThrow()
        let b = standardProjectMappedRaw(old.data.raw, SourceAnchor(context.source.identity, state.end, affinity: AnchorAffinity.After), context).getOrThrow()
        let raw = old.data.raw.spliceBytes(a, b, [RopeInlineTextView(context.source, state.start, state.end)], context.source.identity, old.data.raw.mappingIdentity)
        let start = context.resolve(unit.start).getOrThrow(); let ownerEnd = context.resolve(unit.end).getOrThrow()
        let span = SourceSpan(start, ownerEnd, context.source.coordinateAtByte(start).getOrThrow().runeOffset, context.source.coordinateAtByte(ownerEnd).getOrThrow().runeOffset)
        return BlockUnitParseResult(Node("table-row-splice"), checkpoint(context).getOrThrow(),
            splice: Some(BlockChildrenEdit(unit.nodeId, ownerNode.childPosition(state.rowId), 1, [replacement])),
            payloadUpdates: [BlockPayloadUpdate(old.updated(TableEditingData(context.source, raw, old.data.recovery, span)), unit.nodeId)])
    }
}

private func tableAdjacencyHeader(record: RawSyntaxNode): Node {
    let node = if (let table: TablePayload <- record.payload) { table.materializeRenderShallow() }
        else if (let typed: TypedSyntaxPayload <- record.payload) { typed.materializeShallow() }
        else { Node("other-adjacent-block", id: record.identity.nodeId) }
    if (node is TableNode) { node.removeString("tableStyle") }
    return node
}
private func tableAdjacencyCandidate(parent: RawSyntaxNode, position: Int64): Bool {
    if (position <= 0 || position + 1 >= parent.childCount) { return false }
    if (!(parent.childAt(position).payload is TablePayload)) { return false }
    let local = Node("table-adjacency")
    for (at in position - 1..position + 2) { local.addChild(tableAdjacencyHeader(parent.childAt(at))) }
    TablePlugin.markThreeLineTables(local)
    return local.children[1].string("tableStyle") == Some("three-line")
}
private func tableAdjacencyActive(parent: RawSyntaxNode, position: Int64): Bool {
    var cursor = position; var count: Int64 = 0
    while (tableAdjacencyCandidate(parent, cursor)) { count += 1; cursor -= 2 }
    // The original lifecycle greedily consumes Divider/Table/Divider triples.
    // Shared dividers therefore alternate ownership across a candidate run.
    return count % 2 == 1
}

private func tablePresentationTarget(record: RawSyntaxNode): Bool {
    if (record.payload is TablePayload) { return true }
    if (let typed: TypedSyntaxPayload <- record.payload) {
        return typed.materializedKind == Some("Divider") && typed.materializeShallow() is DividerNode
    }
    return false
}

// Only real changed headers and their necessary overlapping candidate run are
// revisited. Ordinary row bodies, Text values and native payloads are not read.
public class TableThreeLineExport <: NodeExportProjection {
    private let tree: PersistentDocumentVersion
    private let changed: Array<Int64>
    public let enabled: Bool
    public prop metadataUpdates: Array<Int64> { get() { return changed.clone() } }
    public func renderingChanges(): Array<Int64> { return metadataUpdates }
    public TableThreeLineExport(tree: PersistentDocumentVersion, ids: Array<Int64>, previous: ?NodeExportProjection,
        enabled!: Bool = true) {
        this.tree = tree; this.enabled = enabled
        let old = previous.flatMap({ value => value as TableThreeLineExport })
        let toggled = old.map({ value => value.enabled != enabled }) ?? false
        // An explicit option switch refreshes actual Table/adjacent Divider
        // headers. It never reads row literals or invokes Markdown grammar.
        let tables = ArrayList<Int64>()
        if (toggled) {
            let pending = ArrayList<RawSyntaxNode>(); pending.add((tree.root as RawSyntaxNode).getOrThrow())
            let visited = HashSet<Int64>()
            while (!pending.isEmpty()) {
                let node = pending.remove(at: pending.size - 1)
                if (!visited.add(node.identity.nodeId)) { continue }
                if (node.payload is TablePayload) {
                    if (let Some(parent) <- tree.parentOf(node.identity.nodeId)) {
                        // Adjacency is the existing canonical sibling matcher;
                        // an auxiliary ownership edge is not a child position.
                        if (parent.syntax.containsChild(node.identity.nodeId)) { tables.add(node.identity.nodeId) }
                    }
                }
                for (at in 0..node.childCount) { pending.add(node.childAt(at)) }
                for (id in node.referenceIds()) { if (let Some(reference) <- tree.raw(id)) { pending.add(reference) } }
            }
        }
        let requested = if (toggled) { tables.toArray() } else { ids }
        let affected = ArrayList<Int64>(); let seen = HashSet<Int64>(); let traversed = HashSet<Int64>()
        for (id in requested) {
            var parent = tree.parentOf(id)
            var position: Int64 = -1
            if (let Some(view) <- parent) { position = view.syntax.childPosition(id) }
            else if (let Some(old) <- previous.flatMap({ value => value as TableThreeLineExport })) {
                if (let Some(view) <- old.tree.parentOf(id)) {
                    position = view.syntax.childPosition(id); parent = tree.view(view.syntax.identity.nodeId)
                }
            }
            if (let Some(view) <- parent) {
                let start = if (position > 2) { position - 2 } else { 0 }
                let end = if (position + 3 < view.syntax.childCount) { position + 3 } else { view.syntax.childCount }
                for (at in start..end) {
                    let candidate = view.syntax.childAt(at)
                    if (tablePresentationTarget(candidate) && seen.add(candidate.identity.nodeId)) {
                        affected.add(candidate.identity.nodeId)
                    }
                    var following = at
                    while (tableAdjacencyCandidate(view.syntax, following)) {
                        if (!traversed.add(view.syntax.childAt(following).identity.nodeId)) { break }
                        for (near in following - 1..following + 2) {
                            let id = view.syntax.childAt(near).identity.nodeId
                            if (seen.add(id)) { affected.add(id) }
                        }
                        following += 2
                    }
                }
            }
        }
        changed = affected.toArray()
    }
    public prop owner: String { get() { return "TablePlugin" } }
    public func project(root: Node): Unit {
        if (!enabled) { return }
        TablePlugin.markThreeLineTables(root)
        if (!(root is TableNode) && !(root is DividerNode)) { return }
        let parent = tree.parentOf(root.id)
        if (parent.isNone()) { return }; let raw = parent.getOrThrow().syntax
        let position = raw.childPosition(root.id)
        if (root is TableNode) {
            if (tableAdjacencyActive(raw, position)) { root.setString("tableStyle", "three-line") }
            else { root.removeString("tableStyle") }
        } else {
            if (tableAdjacencyActive(raw, position - 1) || tableAdjacencyActive(raw, position + 1)) { root.setString("render", "false") }
            else { root.removeString("render") }
        }
    }
}
