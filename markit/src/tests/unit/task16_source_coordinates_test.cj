package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.NodeCodec
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}

@Test
@Tag[NativeSourceCoordinates]
class NativeSourceCoordinatesTests {
    @TestCase
    func oldSnapshotCoordinatesUseItsCapturedSourceAndNeverTheStoresCurrentUtf16View() {
        let app = Markit.empty().use(ParagraphPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let session = app.createEditingSession("snapshot-coordinates", "😀a\r\nb", codec)
        let old = session.snapshot()
        try {
            let original = old.tree.sourceCoordinateAtByte(4).getOrThrow()
            @Expect(original.byteOffset, 4); @Expect(original.utf16Offset, 2)
            @Expect(original.line, 0); @Expect(original.utf16Column, 2)
            let middle = old.tree.sourceCoordinateAtByte(6).getOrThrow()
            @Expect(middle.utf16Offset, 4); @Expect(middle.line, -1); @Expect(middle.utf16Column, -1)
            @Expect(old.tree.sourceCoordinateAtByte(1).isNone(), true)
            @Expect(old.tree.sourceCoordinateAtByte(99).isNone(), true)
            session.applyEdits(0, [EditingTextEdit(EditingRange(0, 0), "中")])
            let result = session.flush(); @Expect(result.committed, true); @Expect(result.reason, "")
            let current = session.snapshot()
            try {
                @Expect(current.tree.sourceCoordinateAtByte(4).isNone(), true)
                let shifted = current.tree.sourceCoordinateAtByte(7).getOrThrow()
                @Expect(shifted.utf16Offset, 3); @Expect(shifted.utf16Column, 3)
                @Expect(old.tree.sourceCoordinateAtByte(4).getOrThrow().utf16Offset, 2)
                @Expect(old.tree.sourceCoordinateAtByte(7).getOrThrow().line, 1)
                @Expect(old.tree.version, 0); @Expect(current.tree.version, 1)
            } finally { current.release() }
            session.close()
            @Expect(old.tree.sourceCoordinateAtByte(4).getOrThrow().utf16Offset, 2)
        } finally { old.release(); session.close() }
    }
}
