package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList
import markit.core.inline.{InlineTextView, RopeInlineTextView, MappedInlineTextView}
import markit.core.editing.{SourceVersionIdentity, SourceAnchor, AnchorAffinity, EditingRange, EditingTextEdit}
import markit.core.source.EditableRopeStore

private class SelectedPart {
    public SelectedPart(public let part: InlineTextView, public let offset: Int64,
        public let start: Int64, public let end: Int64) {}
}
private class ColdMappedPart <: InlineTextView {
    private let rope: RopeInlineTextView
    public var armed: Bool = false
    public ColdMappedPart(rope: RopeInlineTextView) { this.rope = rope }
    public prop source: SourceVersionIdentity { get() { return rope.source } }
    public prop mappingIdentity: String { get() { return rope.mappingIdentity } }
    public prop byteLength: Int64 { get() { return rope.byteLength } }
    private func requireCold(): Unit { if (armed) { throw IllegalStateException("Range visitor inspected an unrelated part") } }
    public func readByte(at: Int64): Byte { requireCold(); return rope.readByte(at) }
    public func sliceBytes(start: Int64, end: Int64): String { requireCold(); return rope.sliceBytes(start, end) }
    public func runeOffsetAtByte(at: Int64): Int64 { requireCold(); return rope.runeOffsetAtByte(at) }
    public func mapByte(at: Int64, affinity: AnchorAffinity): ?SourceAnchor { requireCold(); return rope.mapByte(at, affinity) }
}
private class PartsMappedNewline <: InlineTextView {
    public PartsMappedNewline(private let identity: SourceVersionIdentity,
        private let begin: Int64, private let finish: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "parts-mapped-newline" } }
    public prop byteLength: Int64 { get() { return 1 } }
    public func readByte(at: Int64): Byte { if (at != 0) { throw IllegalArgumentException("newline byte") }; return b'\n' }
    public func sliceBytes(start: Int64, end: Int64): String { return if (start == end) { "" } else { "\n" } }
    public func runeOffsetAtByte(at: Int64): Int64 { if (at < 0 || at > 1) { throw IllegalArgumentException("newline scalar") }; return at }
    public func mapByte(at: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (at < 0 || at > 1) { return None }
        return Some(SourceAnchor(identity, if (at == 0) { begin } else { finish }, affinity: affinity))
    }
}
private func selectedParts(view: MappedInlineTextView, start: Int64, end: Int64): ArrayList<SelectedPart> {
    let result = ArrayList<SelectedPart>()
    @Expect(view.visitParts(start, end, { part, offset, first, last => result.add(SelectedPart(part, offset, first, last)) }), true)
    return result
}

@Test
@Tag[NativeMappedParts]
class NativeMappedPartsTests {
    @TestCase
    func tailRangeSkipsAllColdPartsAndRejectsInvalidCutsBeforeVisiting() {
        let text = String.fromUtf8(Array<Byte>(8192, repeat: b'p')) + "A😀中\r\nZ"
        let source = EditableRopeStore("parts-tail", text: text)
        let cold = Array<ColdMappedPart>(256, { i => ColdMappedPart(RopeInlineTextView(source.current, i * 32, (i + 1) * 32)) })
        let all = ArrayList<InlineTextView>(); for (part in cold) { all.add(part) }
        let tail = RopeInlineTextView(source.current, 8192, text.size); all.add(tail)
        let view = MappedInlineTextView(all.toArray(), source.current.identity, "parts-tail")
        for (part in cold) { part.armed = true }
        let selected = selectedParts(view, 8193, 8200)
        @Expect(selected.size, 1)
        @Expect(refEq((selected[0].part as RopeInlineTextView).getOrThrow(), tail), true)
        @Expect(selected[0].offset, 8192); @Expect(selected[0].start, 1); @Expect(selected[0].end, 8)
        @Expect(selected[0].part.sliceBytes(selected[0].start, selected[0].end), "😀中")
        @Expect(selectedParts(view, 8192, 8193).size, 1)
        let rejected = ArrayList<SelectedPart>()
        @Expect(view.visitParts(8194, 8200, { part, offset, first, last => rejected.add(SelectedPart(part, offset, first, last)) }), false)
        @Expect(view.visitParts(-1, 0, { part, offset, first, last => rejected.add(SelectedPart(part, offset, first, last)) }), false)
        @Expect(view.visitParts(0, text.size + 1, { part, offset, first, last => rejected.add(SelectedPart(part, offset, first, last)) }), false)
        @Expect(rejected.size, 0)
        @Expect(selectedParts(view, 8193, 8193).size, 0)
        let empty = MappedInlineTextView([], source.current.identity, "parts-empty")
        @Expect(selectedParts(empty, 0, 0).size, 0)
    }

    @TestCase
    func quoteCrLfPartsKeepActualSourceGapsAndOldPartDescriptorsAcrossEdits() {
        let source = EditableRopeStore("parts-quote", text: "> a\r\n> 中😀")
        let raw = source.current
        let tail = RopeInlineTextView(raw, 7, 14)
        let old = MappedInlineTextView([RopeInlineTextView(raw, 2, 3), PartsMappedNewline(raw.identity, 3, 5), tail], raw.identity, "before-parts")
        let initial = selectedParts(old, 0, 9)
        @Expect(initial.size, 3)
        @Expect(initial[0].part.mapByte(initial[0].start, AnchorAffinity.After).getOrThrow().byteOffset, 2)
        @Expect(initial[0].part.mapByte(initial[0].end, AnchorAffinity.Before).getOrThrow().byteOffset, 3)
        @Expect(initial[1].offset, 1)
        @Expect(initial[1].part.mapByte(0, AnchorAffinity.After).getOrThrow().byteOffset, 3)
        @Expect(initial[1].part.mapByte(1, AnchorAffinity.Before).getOrThrow().byteOffset, 5)
        @Expect(initial[2].offset, 2)
        @Expect(initial[2].part.mapByte(0, AnchorAffinity.After).getOrThrow().byteOffset, 7)
        let changed = source.applyEdits(0, [EditingTextEdit(EditingRange(2, 3), "AB")])
        let next = old.replacePart(0, RopeInlineTextView(changed, 2, 4), changed.identity, "after-part")
        let selected = selectedParts(next, 3, 6)
        @Expect(selected.size, 1); @Expect(selected[0].offset, 3)
        @Expect(selected[0].start, 0); @Expect(selected[0].end, 3)
        @Expect(refEq((selected[0].part as RopeInlineTextView).getOrThrow(), tail), true)
        @Expect(source.resolve(selected[0].part.mapByte(0, AnchorAffinity.After).getOrThrow(), 1), Some(8))
        let twice = source.applyEdits(1, [EditingTextEdit(EditingRange(4, 6), "\r\n\r\n")])
        let spliced = next.spliceBytes(2, 3, [PartsMappedNewline(twice.identity, 4, 6), PartsMappedNewline(twice.identity, 6, 8)], twice.identity, "after-newlines")
        let newlines = selectedParts(spliced, 2, 4)
        @Expect(newlines.size, 2); @Expect(newlines[0].offset, 2); @Expect(newlines[1].offset, 3)
        @Expect(spliced.sliceBytes(0, spliced.byteLength), "AB\n\n中😀")
        @Expect(old.sliceBytes(0, old.byteLength), "a\n中😀")
        let original = selectedParts(old, 2, 5)
        @Expect(original.size, 1); @Expect(original[0].offset, 2)
        @Expect(original[0].part.source.version, 0)
        @Expect(original[0].part.mapByte(0, AnchorAffinity.After).getOrThrow().byteOffset, 7)
    }
}
