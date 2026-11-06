package markit.plugins.standard.block.paragraph

import std.collection.ArrayList
import markit.core.nodes.Node
import markit.core.session.{ParagraphTermination, ParseSession}
import markit.core.source.{SourceLine, SourceSpan}

public class ParagraphChildrenBuilder {
    public static func appendChildren(
        session: ParseSession,
        node: Node,
        lines: ArrayList<SourceLine>,
        termination: ParagraphTermination,
        content!: ?String = None
    ): Unit {
        if (lines.isEmpty()) {
            return
        }

        let inline = paragraphInlineContent(lines, termination, content)
        if (inline.text.isEmpty()) {
            return
        }

        let base = SourceSpan(lines[0].span.startByte, lines[0].span.startByte + inline.text.size,
            lines[0].span.startRune, lines[0].span.startRune + inline.runeCount)
        // The inline grammar sees joined, prefix-trimmed lines. Only the
        // contiguous LF case can use its offsets directly as source offsets.
        if (!ParagraphInlineSourceMap.needed(session, lines, inline.text.size)) {
            session.appendInlineChildren(node, inline.text, base)
            return
        }
        let mapping = ParagraphInlineSourceMap(session, lines, inline.text.size)
        for (child in session.parseInline(inline.text, base)) {
            mapping.restore(child, base)
            node.addChild(child)
        }
    }

    public static func paragraphContent(lines: ArrayList<SourceLine>): String {
        if (lines.isEmpty()) {
            return ""
        }
        if (lines.size == 1) {
            return lines[0].text
        }

        var byteSize: Int64 = lines.size - 1
        for (line in lines) {
            byteSize += line.text.size
        }

        let sb = StringBuilder(if (byteSize > 0) { byteSize } else { 1 })
        for (i in 0..lines.size) {
            if (i > 0) {
                sb.append("\n")
            }
            sb.append(lines[i].text)
        }
        return sb.toString()
    }

    public static func hasTerminalSoftBreak(node: Node): Bool {
        if (node.children.isEmpty()) {
            return false
        }
        return node.children[node.children.size - 1].kind == "SoftBreak"
    }

    public static func shouldAppendTerminalSoftBreak(
        line: SourceLine,
        termination: ParagraphTermination
    ): Bool {
        if (!line.terminated) {
            return false
        }
        match (termination) {
            case BlankLine => return true
            case EndOfInputWithNewline => return true
            case _ => return false
        }
    }

    private static func paragraphInlineContent(
        lines: ArrayList<SourceLine>,
        termination: ParagraphTermination,
        content: ?String
    ): ParagraphInlineContent {
        let appendTerminal = shouldAppendTerminalSoftBreak(lines[lines.size - 1], termination)
        var runeCount: Int64 = 0
        for (line in lines) {
            runeCount += line.span.endRune - line.span.startRune -
                (line.span.endByte - line.span.startByte - line.text.size)
        }
        runeCount += lines.size - 1
        if (appendTerminal) {
            runeCount += 1
        }

        if (!appendTerminal && let Some(text) <- content) {
            return ParagraphInlineContent(text, runeCount)
        }

        var byteSize: Int64 = lines.size - 1
        for (line in lines) {
            byteSize += line.text.size
        }
        if (appendTerminal) {
            byteSize += 1
        }

        let sb = StringBuilder(if (byteSize > 0) { byteSize } else { 1 })
        for (i in 0..lines.size) {
            let line = lines[i]
            sb.append(line.text)
            if (i < lines.size - 1 || (i == lines.size - 1 && appendTerminal)) {
                sb.append("\n")
            }
        }
        return ParagraphInlineContent(sb.toString(), runeCount)
    }
}

class ParagraphInlineContent {
    public ParagraphInlineContent(public let text: String, public let runeCount: Int64) {}
}

// Full parsing uses the same original line origins as incremental mapped views.
// Keep the ordinary single-line/contiguous-LF path allocation-free per node.
private class ParagraphInlineSourceMap {
    private let lines: ArrayList<SourceLine>
    private let byteStarts = ArrayList<Int64>()
    private let runeStarts = ArrayList<Int64>()
    private let breaks = ArrayList<Int64>()
    public static func needed(session: ParseSession, lines: ArrayList<SourceLine>, length: Int64): Bool {
        var bytes: Int64 = 0
        var runes: Int64 = 0
        for (line in lines) {
            let trim = line.span.endByte - line.span.startByte - line.text.size
            if (trim != 0 || line.span.startByte != lines[0].span.startByte + bytes ||
                line.span.startRune != lines[0].span.startRune + runes) { return true }
            bytes += line.text.size
            runes += line.span.endRune - line.span.startRune -
                (line.span.endByte - line.span.startByte - line.text.size)
            // Interior CRLF is already visible as a gap at the next line.
            // Only a retained terminal break needs a separate width check.
            if (bytes + 1 == length && endingWidth(session, lines, lines.size - 1) == 2) { return true }
            bytes += 1; runes += 1
        }
        return false
    }

    private static func endingWidth(session: ParseSession, lines: ArrayList<SourceLine>, index: Int64): Int64 {
        let line = lines[index]
        let active = session.currentSourceLine().span.startByte
        let next = if (index + 1 < lines.size) { lines[index + 1].span.startByte }
            else if (active > line.span.endByte) { active } else { session.source.byteSize }
        // SourceBuffer.byteAt walks streamed segments. Ordinary LF is proved
        // by adjacent line origins, without searching the retained buffer.
        if (next == line.span.endByte + 1) { return 1 }
        if (line.span.endByte + 1 < session.source.byteSize &&
            session.source.byteAt(line.span.endByte) == b'\r' &&
            session.source.byteAt(line.span.endByte + 1) == b'\n') { return 2 }
        return 1
    }

    public ParagraphInlineSourceMap(session: ParseSession, lines: ArrayList<SourceLine>, inlineLength: Int64) {
        this.lines = lines
        var bytes: Int64 = 0
        var runes: Int64 = 0
        for (i in 0..lines.size) {
            let line = lines[i]
            byteStarts.add(bytes)
            runeStarts.add(runes)
            bytes += line.text.size
            runes += line.span.endRune - line.span.startRune -
                (line.span.endByte - line.span.startByte - line.text.size)
            breaks.add(if (bytes < inlineLength) { endingWidth(session, lines, i) } else { 1 })
            bytes += 1
            runes += 1
        }
    }

    private func lineAt(offset: Int64, runeOffset: Bool, after: Bool): Int64 {
        let starts = if (runeOffset) { runeStarts } else { byteStarts }
        var low: Int64 = 0
        var high = starts.size
        while (low < high) {
            let mid = low + (high - low) / 2
            if (starts[mid] < offset || (after && starts[mid] == offset)) { low = mid + 1 }
            else { high = mid }
        }
        return if (low > 0) { low - 1 } else { 0 }
    }

    private func offsetAt(offset: Int64, runeOffset: Bool, after: Bool): Int64 {
        let index = lineAt(offset, runeOffset, after)
        let line = lines[index]
        let local = offset - if (runeOffset) { runeStarts[index] } else { byteStarts[index] }
        // Legacy kernels retain the original pre-normalization SourceLine
        // span. Prefix trimming removes ASCII bytes/runes from its left edge.
        let trim = line.span.endByte - line.span.startByte - line.text.size
        let length = if (runeOffset) { line.span.endRune - line.span.startRune - trim } else { line.text.size }
        let start = if (runeOffset) { line.span.startRune + trim } else { line.span.startByte + trim }
        if (local <= length) { return start + local }
        return start + length + if (runeOffset) { 1 } else { breaks[index] }
    }

    public func restore(node: Node, base: SourceSpan): Unit {
        let span = node.sourceSpan
        let start = span.startByte - base.startByte
        let end = span.endByte - base.startByte
        // Preserve the node's own raw getter/override and retention contract.
        // Full retention reads the corrected physical span lazily; Essential
        // retains the plugin's original literal/explicit-raw fallback.
        node.sourceSpan = SourceSpan(offsetAt(start, false, true), offsetAt(end, false, false),
            offsetAt(span.startRune - base.startRune, true, true),
            offsetAt(span.endRune - base.startRune, true, false))
        for (child in node.children) { restore(child, base) }
    }
}
