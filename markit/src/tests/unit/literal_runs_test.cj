package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList
import markit.Markit
import markit.core.block.BlockEditingContext
import markit.core.document.PersistentDocumentVersion
import markit.core.editing.{SourceVersionIdentity, SourceAnchor, AnchorAffinity, EditingRange, EditingTextEdit}
import markit.core.inline.{InlineTextView, RopeInlineTextView, MappedInlineTextView}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.core.session.{ParseSession, ParseOptions, SessionSymbolTableStore, OwnedEffectStore}
import markit.core.source.{EditableRopeStore, SourceBuffer}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, ParagraphPayload, registerParagraphEditingCodecs}
import markit.plugins.standard.editing.StandardParagraphInlineView

private class LiteralRun {
    public LiteralRun(public let viewStart: Int64, public let viewEnd: Int64,
        public let decodedStart: Int64, public let decodedEnd: Int64) {}
}
private class LiteralRunNewline <: InlineTextView {
    public LiteralRunNewline(private let identity: SourceVersionIdentity,
        private let start: Int64, private let end: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "literal-run-newline" } }
    public prop byteLength: Int64 { get() { return 1 } }
    public func readByte(at: Int64): Byte {
        if (at != 0) { throw IllegalArgumentException("newline byte") }; return b'\n'
    }
    public func sliceBytes(start: Int64, end: Int64): String { return if (start == end) { "" } else { "\n" } }
    public func runeOffsetAtByte(at: Int64): Int64 {
        if (at < 0 || at > 1) { throw IllegalArgumentException("newline scalar") }; return at
    }
    public func mapByte(at: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (at < 0 || at > 1) { return None }
        return Some(SourceAnchor(identity, if (at == 0) { start } else { end }, affinity: affinity))
    }
}
private func literalRuns(view: StandardParagraphInlineView, start: Int64, end: Int64): ArrayList<LiteralRun> {
    let result = ArrayList<LiteralRun>()
    @Expect(view.visitLiteralCoordinateRuns(start, end, { a, b, c, d => result.add(LiteralRun(a, b, c, d)) }), true)
    return result
}
private func expectLiteralRun(run: LiteralRun, a: Int64, b: Int64, c: Int64, d: Int64): Unit {
    @Expect(run.viewStart, a); @Expect(run.viewEnd, b)
    @Expect(run.decodedStart, c); @Expect(run.decodedEnd, d)
}

@Test
@Tag[NativeLiteralRuns]
class NativeLiteralRunsTests {
    @TestCase
    func localEscapeAndEmojiRunsRejectPartialTokensAndKeepOldViews() {
        let prefix = String.fromUtf8(Array<Byte>(8192, repeat: b'x'))
        let text = prefix + "a\\*b😀"
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let app = Markit(ParagraphPlugin())
        let editing = app.createEditingSession("literal-runs", text, codec)
        let before = editing.snapshot()
        try {
            let paragraph = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
            let view = (paragraph.payload as ParagraphPayload).getOrThrow().view
            let runs = literalRuns(view, 8192, 8200)
            @Expect(runs.size, 3)
            expectLiteralRun(runs[0], 8192, 8193, 0, 1)
            expectLiteralRun(runs[1], 8193, 8195, 1, 2)
            expectLiteralRun(runs[2], 8195, 8200, 2, 7)
            let escaped = literalRuns(view, 8193, 8195)
            @Expect(escaped.size, 1); expectLiteralRun(escaped[0], 8193, 8195, 0, 1)
            let invalid = ArrayList<LiteralRun>()
            @Expect(view.visitLiteralCoordinateRuns(8194, 8195, { a, b, c, d => invalid.add(LiteralRun(a, b, c, d)) }), false)
            @Expect(view.visitLiteralCoordinateRuns(8192, 8194, { a, b, c, d => invalid.add(LiteralRun(a, b, c, d)) }), false)
            @Expect(view.visitLiteralCoordinateRuns(8197, 8200, { a, b, c, d => invalid.add(LiteralRun(a, b, c, d)) }), false)
            @Expect(view.visitLiteralCoordinateRuns(-1, 1, { a, b, c, d => invalid.add(LiteralRun(a, b, c, d)) }), false)
            @Expect(view.visitLiteralCoordinateRuns(0, 8201, { a, b, c, d => invalid.add(LiteralRun(a, b, c, d)) }), false)
            @Expect(invalid.size, 0)
            @Expect(literalRuns(view, 8195, 8195).size, 0)
            editing.applyEdits(0, [EditingTextEdit(EditingRange(8195, 8196), "c")])
            @Expect(editing.flush().committed, true)
            let after = editing.snapshot()
            try {
                let current = ((after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).payload as ParagraphPayload).getOrThrow().view
                let next = literalRuns(current, 8192, 8200)
                @Expect(next.size, 3); expectLiteralRun(next[1], 8193, 8195, 1, 2)
                @Expect(before.tree.materializeLegacy().toHtml() == app.parse(text).html(), true)
                @Expect(after.tree.materializeLegacy().toHtml() == app.parse(prefix + "a\\*c😀").html(), true)
                let old = literalRuns(view, 8192, 8200)
                @Expect(old.size, 3); expectLiteralRun(old[2], 8195, 8200, 2, 7)
                let source = editing.source.current
                let unready = StandardParagraphInlineView(MappedInlineTextView([RopeInlineTextView(source, 0, source.byteLength)],
                    source.identity, "unready"), 1)
                @Expect(unready.visitLiteralCoordinateRuns(0, source.byteLength,
                    { a, b, c, d => invalid.add(LiteralRun(a, b, c, d)) }), false)
                @Expect(invalid.size, 0)
            } finally { after.release() }
        } finally { before.release(); editing.close() }
    }

    @TestCase
    func mappedCrLfAndQuotePrefixRemainPhysicalDiscontinuities() {
        let source = EditableRopeStore("literal-runs-quote", text: "> a\\*b\r\n> 中😀")
        let raw = source.current
        let mapped = MappedInlineTextView([RopeInlineTextView(raw, 2, 6), LiteralRunNewline(raw.identity, 6, 8),
            RopeInlineTextView(raw, 10, 17)], raw.identity, "literal-run-quote")
        let view = StandardParagraphInlineView(mapped, 1)
        let parser = ParseSession(SourceBuffer(editableSource: Some(raw)), ParseOptions(), SessionSymbolTableStore(checkpointEnabled: true))
        let effects = OwnedEffectStore().beginTransaction()
        let block = BlockEditingContext(parser, raw, Option<PersistentDocumentVersion>.None, effects)
        view.captureLiteralCoordinates(block); effects.commit()
        let newline = literalRuns(view, 4, 5)
        @Expect(newline.size, 1); expectLiteralRun(newline[0], 4, 5, 0, 1)
        @Expect(mapped.mapByte(4, AnchorAffinity.After).getOrThrow().byteOffset, 6)
        @Expect(mapped.mapByte(5, AnchorAffinity.Before).getOrThrow().byteOffset, 8)
        let second = literalRuns(view, 5, 12)
        @Expect(second.size, 1); expectLiteralRun(second[0], 5, 12, 0, 7)
        @Expect(mapped.mapByte(5, AnchorAffinity.Before).getOrThrow().byteOffset, 8)
        @Expect(mapped.mapByte(5, AnchorAffinity.After).getOrThrow().byteOffset, 10)
        @Expect(mapped.mapByte(12, AnchorAffinity.Before).getOrThrow().byteOffset, 17)
        let (_, spellingRaw) = view.literalCoordinatesAt(5)
        @Expect(spellingRaw, 6) // not physical byte10: the quote prefix is a gap.
        source.applyEdits(0, [EditingTextEdit(EditingRange(2, 3), "A")])
        let old = literalRuns(view, 1, 3)
        @Expect(old.size, 1); expectLiteralRun(old[0], 1, 3, 0, 1)
        @Expect(view.source.version, 0); @Expect(view.sliceBytes(0, view.byteLength), "a\\*b\n中😀")
    }
}
