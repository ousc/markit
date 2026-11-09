package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.core.inline.{InlineTextView, RopeInlineTextView, InlineTextWindow, MappedInlineTextView, UnmappedInlineTextView}
import markit.core.editing.{SourceVersionIdentity, SourceAnchor, AnchorAffinity, EditingRange, EditingTextEdit}
import markit.core.source.{EditableRopeStore, EditableRopeVersion}

// An old-style custom view deliberately has no UTF-16 override. A short
// normalized newline can expose logical text even when its raw width is CRLF.
private class CoordinateLegacyShortView <: InlineTextView {
    private let identity: SourceVersionIdentity
    private let bytes: Array<Byte>
    private let begin: Int64
    private let finish: Int64
    public var readCalls: Int64 = 0
    public CoordinateLegacyShortView(identity: SourceVersionIdentity, bytes: Array<Byte>, begin: Int64, finish: Int64) {
        this.identity = identity; this.bytes = bytes.clone(); this.begin = begin; this.finish = finish
    }
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "coordinate-legacy-short" } }
    public prop byteLength: Int64 { get() { return bytes.size } }
    public func readByte(index: Int64): Byte { readCalls += 1; return bytes[index] }
    public func sliceBytes(start: Int64, end: Int64): String { return String.fromUtf8(bytes[start..end]) }
    public func runeOffsetAtByte(index: Int64): Int64 {
        var count: Int64 = 0
        for (_ in String.fromUtf8(bytes[..index]).runes()) { count += 1 }; return count
    }
    public func mapByte(index: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (index == 0) { return Some(SourceAnchor(identity, begin, affinity: affinity)) }
        if (index == bytes.size) { return Some(SourceAnchor(identity, finish, affinity: affinity)) }
        return None
    }
}
private class CoordinateUnknownLongView <: InlineTextView {
    private let identity: SourceVersionIdentity
    public var readCalls: Int64 = 0
    public var sliceCalls: Int64 = 0
    public CoordinateUnknownLongView(identity: SourceVersionIdentity) { this.identity = identity }
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "coordinate-legacy-long" } }
    public prop byteLength: Int64 { get() { return 4096 } }
    public func readByte(_: Int64): Byte { readCalls += 1; throw IllegalStateException("Unknown view must not be scanned") }
    public func sliceBytes(_: Int64, _: Int64): String { sliceCalls += 1; throw IllegalStateException("Unknown view must not be materialized") }
    public func runeOffsetAtByte(index: Int64): Int64 { return index }
    public func mapByte(_: Int64, _: AnchorAffinity): ?SourceAnchor { return None }
}
private func expectMappedUtf16(view: InlineTextView, expected: String): Unit {
    let source = EditableRopeVersion("mapped-coordinate-oracle", expected)
    @Expect(view.byteLength, source.byteLength)
    @Expect(view.sliceBytes(0, view.byteLength) == expected, true)
    for (at in 0..=source.byteLength) {
        @Expect(view.utf16OffsetAtByte(at), source.coordinateAtByte(at).map({ position => position.utf16Offset }))
    }
    @Expect(view.utf16OffsetAtByte(-1).isNone(), true)
    @Expect(view.utf16OffsetAtByte(view.byteLength + 1).isNone(), true)
}

@Test
@Tag[NativeMappedCoordinates]
class NativeMappedCoordinatesTests {
    @TestCase
    func logicalLfQuoteGapsEmojiAndNestedWindowUseViewUtf16() {
        let raw = EditableRopeVersion("mapped-quote", "> A😀\r\n> 中B\r\n")
        let newline = CoordinateLegacyShortView(raw.identity, "\n".toArray(), 7, 9)
        let view = MappedInlineTextView([RopeInlineTextView(raw, 2, 7), newline, RopeInlineTextView(raw, 11, 15)],
            raw.identity, "quote-with-logical-lf")
        expectMappedUtf16(view, "A😀\n中B")
        @Expect(view.utf16OffsetAtByte(5), Some(3))
        @Expect(view.utf16OffsetAtByte(6), Some(4))
        @Expect(view.utf16OffsetAtByte(10), Some(6))
        @Expect(view.mapByte(6, AnchorAffinity.Before).getOrThrow().byteOffset, 9)
        @Expect(view.mapByte(6, AnchorAffinity.After).getOrThrow().byteOffset, 11)
        let window = InlineTextWindow(view, 1, 9)
        expectMappedUtf16(window, "😀\n中")
        let nested = InlineTextWindow(window, 4, 8)
        expectMappedUtf16(nested, "\n中")
        @Expect(nested.mapByte(1, AnchorAffinity.After).getOrThrow().byteOffset, 11)
        let physical = RopeInlineTextView(raw, 7, 9)
        @Expect(physical.utf16OffsetAtByte(2), Some(2))
        @Expect(newline.utf16OffsetAtByte(1), Some(1))
    }

    @TestCase
    func partAndByteSplicesKeepCapturedOldCoordinatesAndColdPartIdentity() {
        let prefix = String.fromUtf8(Array<Byte>(1023, repeat: b'a'))
        let suffix = String.fromUtf8(Array<Byte>(1025, repeat: b'b'))
        let original = prefix + "😀中" + suffix
        let store = EditableRopeStore("mapped-edits", text: original)
        let source = store.current
        let first = RopeInlineTextView(source, 0, 1023)
        let middle = RopeInlineTextView(source, 1023, 1030)
        let last = RopeInlineTextView(source, 1030, source.byteLength)
        let old = MappedInlineTextView([first, middle, last], source.identity, "before")
        @Expect(last.byteLength > 1024, true)
        @Expect(last.utf16OffsetAtByte(last.byteLength), Some(1025))
        let changed = store.applyEdits(0, [EditingTextEdit(EditingRange(1023, 1030), "中")])
        let next = old.replacePart(1, RopeInlineTextView(changed, 1023, 1026), changed.identity, "after-part")
        expectMappedUtf16(next, prefix + "中" + suffix)
        @Expect(refEq(first, (next.partAt(0) as RopeInlineTextView).getOrThrow()), true)
        @Expect(refEq(last, (next.partAt(2) as RopeInlineTextView).getOrThrow()), true)
        @Expect(store.resolve(next.mapByte(1026, AnchorAffinity.After).getOrThrow(), 1), Some(1026))
        let twice = store.applyEdits(1, [EditingTextEdit(EditingRange(1022, 1027), "😀\n")])
        let spliced = next.spliceBytes(1022, 1027, [RopeInlineTextView(twice, 1022, 1027)], twice.identity, "after-bytes")
        let expected = prefix[..1022] + "😀\n" + suffix[1..]
        expectMappedUtf16(spliced, expected)
        let generated = UnmappedInlineTextView(twice.identity,
            CoordinateLegacyShortView(twice.identity, "\n".toArray(), 0, 0), "generated-lf")
        let appended = spliced.splicingParts(spliced.partCount, 0, [generated], twice.identity, "append-lf")
        expectMappedUtf16(appended, expected + "\n")
        @Expect(appended.mapByte(appended.byteLength, AnchorAffinity.Before).isNone(), true)
        expectMappedUtf16(old, original)
        expectMappedUtf16(next, prefix + "中" + suffix)
        @Expect(old.source.version, 0); @Expect(next.source.version, 1)
    }

    @TestCase
    func legacyDefaultsValidateShortScalarsAndDoNotReadUnknownLongViews() {
        let source = EditableRopeVersion("legacy-coordinate", "A")
        let unknown = CoordinateUnknownLongView(source.identity)
        @Expect(unknown.utf16OffsetAtByte(0), Some(0))
        @Expect(unknown.utf16OffsetAtByte(1).isNone(), true)
        @Expect(unknown.utf16OffsetAtByte(4096).isNone(), true)
        @Expect(unknown.utf16OffsetAtByte(-1).isNone(), true)
        let mapped = MappedInlineTextView([RopeInlineTextView(source, 0, 1), unknown], source.identity, "unknown-tail")
        @Expect(mapped.utf16OffsetAtByte(1), Some(1))
        @Expect(mapped.utf16OffsetAtByte(2).isNone(), true)
        @Expect(mapped.utf16OffsetAtByte(mapped.byteLength).isNone(), true)
        @Expect(unknown.readCalls, 0); @Expect(unknown.sliceCalls, 0)
        let empty = MappedInlineTextView([], source.identity, "empty")
        @Expect(empty.utf16OffsetAtByte(0), Some(0))
        @Expect(empty.utf16OffsetAtByte(1).isNone(), true)
        let short = CoordinateLegacyShortView(source.identity, "中😀".toArray(), 0, 1)
        @Expect(short.utf16OffsetAtByte(7), Some(3))
        @Expect(short.utf16OffsetAtByte(4).isNone(), true)
        let invalid = CoordinateLegacyShortView(source.identity, [UInt8(195), b'('], 0, 1)
        @Expect(invalid.utf16OffsetAtByte(1).isNone(), true)
        @Expect(invalid.utf16OffsetAtByte(2).isNone(), true)
    }
}
