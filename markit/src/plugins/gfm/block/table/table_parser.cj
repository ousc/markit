package markit.plugins.gfm.block.table

import std.collection.ArrayList
import markit.core.block.{BlockFrame, ContinuationBlockParser, ContinueResult}
import markit.core.nodes.Node
import markit.core.session.{ParseSession, ParseSessionCheckpoint}
import markit.core.source.{SourceLine, SourceSpan}
import markit.plugins.gfm.block.BlockLineUtils
import markit.core.editing.IncrementalParseRequest
import markit.core.block.BlockEditingContext
import markit.plugins.standard.editing.{StandardBlockRecovery, standardLeafSessionCheckpoint, standardClosedKernelCheckpoint}

public class TableParser <: ContinuationBlockParser {
    private let facet: TableEditingFacet
    public init(threeLine!: Bool = false) { facet = TableEditingFacet(threeLine: threeLine) }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(facet) }
    public prop name: String {
        get() {
            return "TableParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "TablePlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 40
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'|', b'-', b':']
        }
    }

    public func tryStart(session: ParseSession, line: String): ?BlockFrame {
        if (session.pendingParagraphLines.size != 1) {
            return None
        }

        let alignments = TableParsingUtils.parseAlignmentRow(line)
        if (alignments.isEmpty()) {
            return None
        }

        let headerLine = session.pendingParagraphLines[0]
        if (!TableParsingUtils.isTableRow(headerLine.text)) {
            return None
        }

        let headerCells = TableParsingUtils.parseRow(headerLine.text)
        if (headerCells.size != alignments.size) {
            return None
        }

        let saved: ?ParseSessionCheckpoint = if (session.editingContext.isSome()) { Some(standardLeafSessionCheckpoint(session)) } else { Option<ParseSessionCheckpoint>.None }
        session.clearPendingParagraph()
        let state = TableState(
            headerLine,
            session.currentSourceLine(),
            alignments
        )
        if (let Some(context) <- session.editingContext) {
            let entry = facet.checkpoint(context).getOrThrow(); let closed = standardClosedKernelCheckpoint(session)
            state.editingRecovery = Some(StandardBlockRecovery(saved.getOrThrow(), entry, closed, entry, closed))
        }
        return Some(BlockFrame(state))
    }

    public func continueBlock(session: ParseSession, frame: BlockFrame, line: String): ContinueResult {
        let state = (frame.state as TableState).getOrThrow()
        if (line.trimAscii().isEmpty() || !TableParsingUtils.isTableRow(line)) {
            return ClosedAndReprocess
        }
        state.addBodyLine(session.currentSourceLine())
        return Open
    }

    public func finalize(session: ParseSession, frame: BlockFrame): Node {
        let state = (frame.state as TableState).getOrThrow()
        let id = session.allocateNodeId()
        let editing = session.editingContext.map({ value => tableEditingData(state, (value as BlockEditingContext).getOrThrow()) })
        let table = session.attachNode(TableNode(
            id,
            state.sourceSpan,
            state.alignments,
            state.alignments.size,
            editingData: editing
        ))

        let header = buildRow(session, state.headerLine, state.alignments, true)
        table.addChild(header)
        for (line in state.bodyLines) {
            table.addChild(buildRow(session, line, state.alignments, false))
        }
        if (editing.isNone()) { table.setRawContent(buildRawContent(state)) }
        return table
    }

    public static func buildRow(
        session: ParseSession,
        line: SourceLine,
        alignments: ArrayList<TableAlignment>,
        isHeader: Bool
    ): TableRowNode {
        let row = session.attachNode(TableRowNode(
            session.allocateNodeId(),
            line.span,
            isHeader
        ))
        row.setRawContent(line.text)

        let positions = ArrayList<(Int64, Int64)>()
        let cells = TableParsingUtils.parseRow(line.text, spans: Some(positions))
        for (i in 0..alignments.size) {
            let content = if (i < cells.size) { cells[i].trimAscii() } else { "" }
            let cell = session.attachNode(TableCellNode(
                session.allocateNodeId(),
                line.span,
                content,
                alignments[i],
                isHeader
            ))
            cell.setRawContent(content)
            if (!content.isEmpty()) {
                let (begin, end) = positions[i]
                let raw = line.text[begin..end]
                let leading = raw.size - raw.trimAsciiStart().size
                session.appendInlineChildren(cell, content, BlockLineUtils.lineSubSpan(line.span, line.text,
                    begin + leading, begin + leading + content.size))
            }
            row.addChild(cell)
        }
        return row
    }

    private func cellSpan(line: SourceLine, content: String): SourceSpan {
        if (let Some(index) <- line.text.indexOf(content)) {
            return BlockLineUtils.lineSubSpan(line.span, line.text, index, index + content.size)
        }
        return line.span
    }

    private func buildRawContent(state: TableState): String {
        let sb = StringBuilder()
        appendLine(sb, state.headerLine)
        appendLine(sb, state.alignmentLine)
        for (line in state.bodyLines) {
            appendLine(sb, line)
        }
        return sb.toString()
    }

    private func appendLine(sb: StringBuilder, line: SourceLine): Unit {
        sb.append(line.text)
        if (line.terminated) {
            sb.append("\n")
        }
    }
}
