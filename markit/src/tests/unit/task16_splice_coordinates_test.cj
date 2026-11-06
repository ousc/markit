package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingCoordinate, EditingRange, EditingTextEdit}
import markit.core.nodes.NodeCodec
import markit.core.source.EditableRopeVersion
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.fenced_code_block.{FencedCodeBlockPlugin, FencedCodeBlockConfig, registerFencedCodeBlockEditingCodecs}
import markit.plugins.standard.pilot.StandardEditingPilot

@Test
@Tag[NativeSpliceCoordinates]
class NativeSpliceCoordinatesTests {
    @TestCase
    func eachSpliceCapturesUtf16FromItsOwnBeforePayloadInTheSameTextBatch() {
        let app = Markit.empty().use(ParagraphPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let source = "😀abc🌍tail"
        let session = app.createEditingSession("utf16-splice-batch", source, codec)
        let old = session.snapshot()
        try {
            session.applyEdits(0, [EditingTextEdit(EditingRange(4, 5), "中😀"), EditingTextEdit(EditingRange(11, 12), "日")])
            let result = session.flush(); @Expect(result.committed, true); @Expect(result.reason, "")
            let next = session.snapshot()
            try {
                var text = source; var count: Int64 = 0
                for (patch in next.patches) {
                    for (splice in patch.textSplices) {
                        let (a, b) = splice.utf16Range.getOrThrow()
                        let before = EditableRopeVersion("before-literal", text)
                        @Expect(before.byteAtCoordinate(a, EditingCoordinate.Utf16), Some(splice.startByte))
                        @Expect(before.byteAtCoordinate(b, EditingCoordinate.Utf16), Some(splice.endByte))
                        @Expect(splice.insertedUtf16Length, EditableRopeVersion("inserted-literal", splice.inserted).utf16Length)
                        if (count == 0) { @Expect(a, 2); @Expect(b, 3) }
                        else { @Expect(a, 9); @Expect(b, 10) }
                        text = text[..splice.startByte] + splice.inserted + text[splice.endByte..]
                        count += 1
                    }
                }
                @Expect(count, 2); @Expect(text, "😀中😀bc🌍日ail")
                @Expect(next.tree.materializeLegacy().toHtml(), app.parse(text).html())
                let wire = StandardEditingPilot.renderChanges(next, previous: Some(old))
                @Expect(wire.contains("\"startUtf16\":2,\"endUtf16\":3,\"insertedUtf16Length\":3"), true)
                @Expect(wire.contains("\"startUtf16\":9,\"endUtf16\":10"), true)
                @Expect(old.tree.materializeLegacy().toHtml(), app.parse(source).html())
            } finally { next.release() }
        } finally { old.release(); session.close() }
    }
    @TestCase
    func plainFenceWireUsesTheCanonicalLiteralBeforeItsUnicodeEdit() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: FencedCodeBlockConfig(enableCodehl: false)))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec)
        let source = "```text\n😀ab\n```\n\noutside"
        let session = app.createEditingSession("utf16-fence-splice", source, codec); let old = session.snapshot()
        try {
            let at = source.indexOf("😀").getOrThrow() + 4
            session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "中😀")])
            let result = session.flush(); @Expect(result.committed, true); @Expect(result.reason, "")
            let next = session.snapshot()
            try {
                var count: Int64 = 0
                for (patch in next.patches) { for (splice in patch.textSplices) {
                    let (a, b) = splice.utf16Range.getOrThrow(); @Expect(a, 2); @Expect(b, 3)
                    @Expect(splice.insertedUtf16Length, 3); count += 1
                } }
                @Expect(count, 1)
                let wire = StandardEditingPilot.renderChanges(next, previous: Some(old))
                @Expect(wire.contains("\"startUtf16\":2,\"endUtf16\":3,\"insertedUtf16Length\":3"), true)
                @Expect(next.tree.materializeLegacy().toHtml(), app.parse(source[..at] + "中😀" + source[at + 1..]).html())
            } finally { next.release() }
        } finally { old.release(); session.close() }
    }
}
