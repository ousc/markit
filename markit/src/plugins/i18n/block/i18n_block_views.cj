package markit.plugins.i18n.block

import std.collection.ArrayList
import markit.core.block.BlockEditingContext
import markit.core.editing.*
import markit.core.inline.*
import markit.core.source.SourceLine

private class I18nGeneratedPrefix <: InlineTextView {
    public I18nGeneratedPrefix(private let identity: SourceVersionIdentity,
        private let key: String, private let text: String) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return key } }
    public prop byteLength: Int64 { get() { return text.size } }
    public func readByte(at: Int64): Byte { return text[at] }
    public func sliceBytes(start: Int64, end: Int64): String { return text[start..end] }
    public func runeOffsetAtByte(at: Int64): Int64 {
        var count: Int64 = 0; for (_ in text[..at].runes()) { count += 1 }; return count
    }
    public func mapByte(_: Int64, _: AnchorAffinity): ?SourceAnchor { return None }
}

private class I18nNormalizedNewline <: InlineTextView {
    public I18nNormalizedNewline(private let identity: SourceVersionIdentity,
        private let first: Int64, private let last: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "i18n.raw.newline:${first}:${last}" } }
    public prop byteLength: Int64 { get() { return 1 } }
    public func readByte(at: Int64): Byte {
        if (at != 0) { throw IllegalArgumentException("Invalid i18n newline offset") }; return b'\n'
    }
    public func sliceBytes(start: Int64, end: Int64): String {
        if (start < 0 || end < start || end > 1) { throw IllegalArgumentException("Invalid i18n newline range") }
        return if (start == end) { "" } else { "\n" }
    }
    public func runeOffsetAtByte(at: Int64): Int64 {
        if (at < 0 || at > 1) { throw IllegalArgumentException("Invalid i18n newline boundary") }; return at
    }
    public func mapByte(at: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (at < 0 || at > 1) { return None }
        return Some(SourceAnchor(source, if (at == 0) { first } else { last }, affinity: affinity))
    }
}

// The original I18n grammar removes indentation and joins body lines with LF.
// A partial tab can generate spaces; only the unchanged physical suffix receives
// source anchors. Generated prefix bytes never acquire fabricated raw proof.
public func i18nLinesView(context: BlockEditingContext, lines: ArrayList<SourceLine>,
    terminal: Bool, identity: String): MappedInlineTextView {
    let parts = ArrayList<InlineTextView>()
    for (i in 0..lines.size) {
        let line = lines[i]; var suffix: Int64 = 0
        let width = line.span.endByte - line.span.startByte
        let physical = RopeInlineTextView(context.source, line.span.startByte, line.span.endByte)
        while (suffix < line.text.size && suffix < width &&
            physical.readByte(width - suffix - 1) == line.text[line.text.size - suffix - 1]) { suffix += 1 }
        let generated = line.text.size - suffix
        if (generated > 0) { parts.add(I18nGeneratedPrefix(context.source.identity,
            "${identity}:generated:${i}", line.text[..generated])) }
        parts.add(RopeInlineTextView(context.source, line.span.endByte - suffix, line.span.endByte))
        if (i + 1 < lines.size || terminal && line.terminated) {
            let coordinate = context.source.coordinateAtByte(line.span.endByte).getOrThrow()
            let next = context.source.byteAtLineColumn(coordinate.line + 1, 0) ?? line.span.endByte
            parts.add(I18nNormalizedNewline(context.source.identity, line.span.endByte, next))
        }
    }
    return MappedInlineTextView(parts.toArray(), context.source.identity, identity)
}
