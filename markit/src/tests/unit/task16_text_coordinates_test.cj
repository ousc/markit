package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.core.nodes.{PersistentTextPayload, TextNode}
import markit.core.source.{EditableRopeVersion, SourceSpan}

// Compare every local byte boundary with the already independent raw source
// coordinate implementation, including continuation-byte rejection.
private func expectNativeTextCoordinates(value: PersistentTextPayload, expected: String): Unit {
    let source = EditableRopeVersion("text-coordinate-oracle", expected)
    @Expect(value.byteLength, source.byteLength)
    @Expect(value.utf16Length, source.utf16Length)
    @Expect(value.materialize() == expected, true)
    for (at in 0..=source.byteLength) {
        @Expect(value.utf16OffsetAtByte(at), source.coordinateAtByte(at).map({ position => position.utf16Offset }))
    }
    @Expect(value.utf16OffsetAtByte(-1).isNone(), true)
    @Expect(value.utf16OffsetAtByte(source.byteLength + 1).isNone(), true)
}

@Test
@Tag[NativeTextCoordinates]
class NativeTextCoordinatesTests {
    @TestCase
    func scalarInteriorEmptyAndPhysicalCrLfCoordinatesAreExact() {
        let empty = PersistentTextPayload("")
        @Expect(empty.utf16Length, 0); @Expect(empty.utf16OffsetAtByte(0), Some(0))
        @Expect(empty.utf16OffsetAtByte(-1).isNone(), true)
        @Expect(empty.utf16OffsetAtByte(1).isNone(), true)
        let value = PersistentTextPayload("a中😀\r\nz")
        expectNativeTextCoordinates(value, "a中😀\r\nz")
        @Expect(value.utf16Length, 7)
        @Expect(value.utf16OffsetAtByte(1), Some(1))
        @Expect(value.utf16OffsetAtByte(4), Some(2))
        @Expect(value.utf16OffsetAtByte(8), Some(4))
        @Expect(value.utf16OffsetAtByte(9), Some(5))
        @Expect(value.utf16OffsetAtByte(10), Some(6))
        @Expect(value.utf16OffsetAtByte(11), Some(7))
    }

    @TestCase
    func crossLeafSpliceSliceAndConcatKeepOldRootsAndCachedSums() {
        let prefix = String.fromUtf8(Array<Byte>(1023, repeat: b'a'))
        let suffix = String.fromUtf8(Array<Byte>(1020, repeat: b'b')) + "🙂"
        let original = prefix + "中😀" + suffix
        let before = PersistentTextPayload(original)
        let oldSegments = before.segments(0, before.byteLength)
        @Expect(before.utf16Length, 2048)
        let after = before.splice(1023, 1030, "😀中e")
        expectNativeTextCoordinates(after, prefix + "😀中e" + suffix)
        @Expect(after.utf16Length, 2049)
        let nextSegments = after.segments(0, after.byteLength)
        @Expect(refEq(oldSegments[0], nextSegments[0]), true)
        @Expect(refEq(oldSegments[oldSegments.size - 1], nextSegments[nextSegments.size - 1]), true)
        let slice = after.sliced(1023, 1031)
        expectNativeTextCoordinates(slice, "😀中e")
        @Expect(slice.utf16Length, 4)
        let joined = PersistentTextPayload("尾").concatenated(slice).concatenated(PersistentTextPayload("!"))
        expectNativeTextCoordinates(joined, "尾😀中e!")
        @Expect(joined.utf16Length, 6)
        let clone = (after.clonePayload() as PersistentTextPayload).getOrThrow()
        @Expect(clone.sharesTextRoot(after), true); @Expect(clone.utf16Length, after.utf16Length)
        @Expect(after.sliced(0, after.byteLength).sharesTextRoot(after), true)
        expectNativeTextCoordinates(before, original)
        @Expect(refEq(oldSegments[0], before.segments(0, before.byteLength)[0]), true)
    }

    @TestCase
    func decodedTextCoordinatesDoNotUseIndependentRawSpelling() {
        let decoded = "*😀&"; let raw = "\\*😀&amp;"
        let before = PersistentTextPayload.withRawSpelling(decoded, raw)
        expectNativeTextCoordinates(before, decoded)
        @Expect(before.utf16Length, 4); @Expect(before.rawByteLength, 11)
        @Expect(before.utf16OffsetAtByte(5), Some(3))
        @Expect(before.utf16OffsetAtByte(before.rawByteLength).isNone(), true)
        let sliced = before.slicedSpelling(1, 5, 2, 6)
        expectNativeTextCoordinates(sliced, "😀")
        @Expect(sliced.materializeNode(1, SourceSpan.empty()).rawContent(), "😀")
        let joined = before.concatenatedSpelling(PersistentTextPayload.withRawSpelling("中", "&#20013;"))
        expectNativeTextCoordinates(joined, "*😀&中")
        @Expect(joined.utf16Length, 5); @Expect(joined.rawByteLength, 19)
        @Expect(joined.materializeNode(1, SourceSpan.empty()).rawContent(), raw + "&#20013;")
        let clone = (before.clonePayload() as PersistentTextPayload).getOrThrow()
        @Expect(clone.sharesTextRoot(before), true); @Expect(clone.utf16Length, 4)
        let node = TextNode(17, SourceSpan.empty(), decoded); node.setRawContent(raw)
        let typed = PersistentTextPayload.fromNode(node)
        expectNativeTextCoordinates(typed, decoded)
        @Expect(typed.materializeNode(17, SourceSpan.empty()).rawContent(), raw)
        @Expect(before.materializeNode(1, SourceSpan.empty()).rawContent(), raw)
        expectNativeTextCoordinates(before, decoded)
    }
}
