package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.*
import markit.core.nodes.*
import markit.core.session.ParseOptions
import markit.core.source.SourceRetentionMode
import markit.plugins.standard.block.heading.*
import markit.plugins.standard.block.paragraph.*
import markit.plugins.commonmark.block.setext_heading.*

private func setextTestApp(): Markit { return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(SetextHeadingPlugin()) }
private func setextTestCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec); return codec
}
private func setextFresh(text: String): Node {
    let session = setextTestApp().createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
        emitHtmlFragments: false, emitPreview: false))
    session.feed(text); session.finalize(); return session.snapshot().root
}

@Test
@Tag[SetextEditing, CommonMarkEditing]
class Task08SetextEditingTests {
    @TestCase
    func titleRenameUsesSetextRecoveryAndKeepsFollowingBody() {
        let text = "title\n=====\n\nbody\n\n# tail"
        let editing = setextTestApp().createEditingSession("setext-title", text, setextTestCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow(); let body = root.childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(1, 2), "X")]); let result = editing.flush()
        @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); @Expect(refEq((after.tree.root as RawSyntaxNode).getOrThrow().childAt(1), body), true)
        let next = "tXtle\n=====\n\nbody\n\n# tail"
        @Expect(after.tree.materializeLegacy().toHtml(), setextTestApp().parse(next).html())
        @Expect(after.tree.materializeLegacy().toString(), setextFresh(next).toString())
        @Expect(before.tree.materializeLegacy().toString(), setextFresh(text).toString())
        @Expect(after.tree.materializeLegacy().toJson(), setextFresh(next).toJson())
        @Expect(before.tree.materializeLegacy().toJson(), setextFresh(text).toJson())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func underlineRemovalMergesItsRealFollowingParagraphAndRetainsOldSnapshot() {
        let text = "title\n---\nbody\n\n# tail"
        let editing = setextTestApp().createEditingSession("setext-remove", text, setextTestCodec())
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(6, 8), "")])
        let result = editing.flush(); if (!result.committed) { println("Setext flush: " + result.reason) }
        @Expect(result.committed, true)
        let after = editing.snapshot(); let next = "title\n-\nbody\n\n# tail"
        @Expect(after.tree.materializeLegacy().toHtml(), setextTestApp().parse(next).html())
        @Expect(after.tree.materializeLegacy().toString(), setextFresh(next).toString())
        @Expect(before.tree.materializeLegacy().toString(), setextFresh(text).toString())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func newlyCompletedUnderlineUsesOriginalPendingParagraphGrammar() {
        let text = "title\n--\n\n# tail"
        let editing = setextTestApp().createEditingSession("setext-create", text, setextTestCodec())
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(8, 8), "-")]); @Expect(editing.flush().committed, true)
        let after = editing.snapshot(); let next = "title\n---\n\n# tail"
        @Expect(after.tree.materializeLegacy().toHtml(), setextTestApp().parse(next).html())
        @Expect(after.tree.materializeLegacy().toString(), setextFresh(next).toString())
        @Expect(before.tree.materializeLegacy().toString(), setextFresh(text).toString())
        before.release(); after.release(); editing.close()
    }
}
