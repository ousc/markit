package markit.plugins.gfm.inline.footnote

import std.collection.ArrayList
import markit.core.block.{BlockFrame, BlockState, ContinuationBlockParser, ContinueResult, BlockEditingContext}
import markit.core.editing.{IncrementalParseRequest, SourceAnchor}
import markit.plugins.standard.editing.{StandardBlockRecovery, standardLeafSessionCheckpoint, standardClosedKernelCheckpoint}
import markit.core.inline.InlineUtils
import markit.core.nodes.Node
import markit.core.session.ParseSession
import markit.core.source.{SourceLine, SourceSpan}
import markit.plugins.standard.block.fenced_code_block.FencedCodeBlockParsingUtils

public class FootnoteDefinitionParser <: ContinuationBlockParser {
    private let facet = FootnoteDefinitionFacet()
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(facet) }
    public prop name: String {
        get() {
            return "FootnoteDefinitionParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "FootnotePlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 40
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'[']
        }
    }

    public func tryStart(session: ParseSession, line: String): ?BlockFrame {
        if (let Some(info) <- parseMarker(line)) {
            let state = FootnoteDefinitionState(
                info.id,
                info.content,
                info.contentStartByte,
                info.contentStartRune,
                SourceLine(line, session.currentLineSpan(), terminated: session.currentSourceLine().terminated)
            )
            if (let Some(context) <- session.editingContext) {
                let saved = standardLeafSessionCheckpoint(session); let entry = facet.checkpoint(context).getOrThrow()
                let closed = standardClosedKernelCheckpoint(session)
                state.editingRecovery = Some(StandardBlockRecovery(saved, entry, closed, entry, closed))
            }
            return Some(BlockFrame(state))
        }
        return None
    }

    public func continueBlock(session: ParseSession, frame: BlockFrame, line: String): ContinueResult {
        let state = (frame.state as FootnoteDefinitionState).getOrThrow()
        let trimmed = line.trimAscii()
        if (trimmed.isEmpty()) {
            state.addLine(SourceLine(line, session.currentLineSpan(), terminated: session.currentSourceLine().terminated))
            return Open
        }
        if (indentOf(line) >= 4) {
            state.addLine(SourceLine(
                removeLeadingIndent(line, 4),
                session.currentLineSpan(),
                terminated: session.currentSourceLine().terminated
            ))
            return Open
        }
        return ClosedAndReprocess
    }

    public func finalize(session: ParseSession, frame: BlockFrame): Node {
        let state = (frame.state as FootnoteDefinitionState).getOrThrow()
        let content = state.content()
        let editing = session.editingContext
        let added = if (editing.isSome()) { true } else { session.symbolTables.get(FootnotePlugin.stateKey).addDefinition(state.footnoteId, content) }
        let number = if (editing.isSome()) { 0 } else {
            session.symbolTables.get(FootnotePlugin.stateKey).getDefinition(state.footnoteId).map({ value => value.number }) ?? 0
        }
        let id = session.allocateNodeId()
        let node = session.attachNode(if (let Some(recovery) <- state.editingRecovery) {
            EditingFootnoteDefinitionNode(id, state.sourceSpan, state.footnoteId, content, number, state.rawContent(), recovery)
        } else { FootnoteDefinitionNode(id, state.sourceSpan, state.footnoteId, content, number, state.rawContent()) })
        if (let Some(context) <- editing) { facet.contribute((context as BlockEditingContext).getOrThrow(), (node as FootnoteDefinitionNode).getOrThrow()) }
        node.setBool("duplicateDefinition", !added)
        if (added && !content.isEmpty()) {
            let append = { => session.appendInlineChildren(
                node,
                content,
                SourceSpan(
                    state.contentStartSpan.startByte,
                    state.contentStartSpan.startByte + content.size,
                    state.contentStartSpan.startRune,
                    state.contentStartSpan.startRune + countRunes(content)
                )
            ) }
            if (let Some(context) <- editing) {
                let previous = context.readState("gfm.footnote.parent-definition") ??
                    FootnoteDefinitionScope("", SourceAnchor((context as BlockEditingContext).getOrThrow().source.identity, 0))
                context.writeState("gfm.footnote.parent-definition", FootnoteDefinitionScope(state.footnoteId,
                    SourceAnchor((context as BlockEditingContext).getOrThrow().source.identity, state.sourceSpan.startByte)))
                try { append() } finally { context.writeState("gfm.footnote.parent-definition", previous) }
            } else { append() }
        }
        if (editing.isNone() && added) {
            session.symbolTables.get(FootnotePlugin.stateKey).retainRenderDefinition((node as FootnoteDefinitionNode).getOrThrow())
        }
        return node
    }

    private func parseMarker(line: String): ?FootnoteDefinitionStart {
        if (line.size < 5 || line[0] != b'[' || line[1] != b'^') {
            return None
        }
        var cursor: Int64 = 2
        while (cursor < line.size && line[cursor] != b']') {
            if (line[cursor] == b' ' || line[cursor] == b'\t' || line[cursor] == b'\n' || line[cursor] == b'\r') {
                return None
            }
            cursor += 1
        }
        if (cursor >= line.size || line[cursor] != b']' || cursor == 2) {
            return None
        }
        cursor += 1
        if (cursor >= line.size || line[cursor] != b':') {
            return None
        }
        cursor += 1
        while (cursor < line.size && (line[cursor] == b' ' || line[cursor] == b'\t')) {
            cursor += 1
        }
        return Some(FootnoteDefinitionStart(
            line[2..cursorOfClose(line)],
            if (cursor < line.size) { line[cursor..] } else { "" },
            cursor,
            countRunes(line[0..cursor])
        ))
    }

    private func cursorOfClose(line: String): Int64 {
        var cursor: Int64 = 2
        while (cursor < line.size && line[cursor] != b']') {
            cursor += 1
        }
        return cursor
    }

    private func indentOf(line: String): Int64 {
        return FencedCodeBlockParsingUtils.indentationWidth(line)
    }

    private func removeLeadingIndent(line: String, indent: Int64): String {
        return FencedCodeBlockParsingUtils.removeLeadingIndent(line, indent)
    }

    private func countRunes(text: String): Int64 {
        return InlineUtils.countRunes(text)
    }
}

private class FootnoteDefinitionStart {
    public FootnoteDefinitionStart(public let id: String, public let content: String, public let contentStartByte: Int64, public let contentStartRune: Int64) {}
}

private class FootnoteDefinitionState <: BlockState {
    public var editingRecovery: ?StandardBlockRecovery = None
    public let footnoteId: String
    public let contentStartSpan: SourceSpan
    public var sourceSpan: SourceSpan
    private let lines = ArrayList<SourceLine>()
    private let firstLine: SourceLine

    public FootnoteDefinitionState(
        footnoteId: String,
        firstContent: String,
        contentStartByte: Int64,
        contentStartRune: Int64,
        firstLine: SourceLine
    ) {
        this.footnoteId = footnoteId
        this.firstLine = firstLine
        this.sourceSpan = firstLine.span
        this.contentStartSpan = SourceSpan(
            firstLine.span.startByte + contentStartByte,
            firstLine.span.endByte,
            firstLine.span.startRune + contentStartRune,
            firstLine.span.endRune
        )
        lines.add(SourceLine(firstContent, contentStartSpan, terminated: firstLine.terminated))
    }

    public func addLine(line: SourceLine): Unit {
        sourceSpan = sourceSpan.merge(line.span)
        lines.add(line)
    }

    public func content(): String {
        let sb = StringBuilder()
        for (i in 0..lines.size) {
            if (i > 0) {
                sb.append("\n")
            }
            sb.append(lines[i].text.trimAscii())
        }
        return sb.toString().trimAscii()
    }

    public func rawContent(): String {
        let sb = StringBuilder()
        sb.append(firstLine.text)
        if (firstLine.terminated) {
            sb.append("\n")
        }
        for (i in 1..lines.size) {
            sb.append(lines[i].text)
            if (lines[i].terminated) {
                sb.append("\n")
            }
        }
        return sb.toString()
    }
}
