package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.inline.image.{ImagePlugin, ImageNode}

@Test
@Tag[StandardImageEditing, StandardEditing]
class Task07ImageEditingTests {
    @TestCase
    func actualGrammarKeepsTypedFieldsRawOldSnapshotAndUntouchedUnits() {
        let app = Markit.empty().use(ParagraphPlugin()).use(ImagePlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix ![中\\]文](/one \"T\") suffix\n\ntail"; let needle = "/one"
        let editing = app.createEditingSession("standard-image", text, codec)
        let before = editing.snapshot(); let old = task07StandardInlineFind(before.tree.materializeLegacy(), "Image").getOrThrow()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let at = text.indexOf(needle).getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + needle.size), "/two")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let expected = text[..at] + "/two" + text[at + needle.size..]
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let current = task07StandardInlineFind(legacy, "Image").getOrThrow()
        let value = (current as ImageNode).getOrThrow()
        @Expect(value.alt, "中]文")
        @Expect(value.src, "/two")
        @Expect(value.title, "T")
        @Expect(current.rawContent(), "![中\\]文](/two \"T\")")
        @Expect(old.rawContent(), "![中\\]文](/one \"T\")")
        @Expect(legacy.toHtml(), app.parse(expected).html())
        @Expect(refEq(tail, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
        let untouched = after.tree.raw(current.id).getOrThrow()
        editing.applyEdits(1, [EditingTextEdit(EditingRange(3, 4), "X")])
        let second = editing.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let finalSnapshot = editing.snapshot()
        @Expect(refEq(untouched, finalSnapshot.tree.raw(current.id).getOrThrow()), true)
        @Expect(finalSnapshot.tree.materializeLegacy().toHtml(), app.parse(expected[..3] + "X" + expected[4..]).html())
        before.release(); after.release(); finalSnapshot.release(); editing.close()
    }
    @TestCase
    func failedOrEscapedCandidateUsesItsActualDependencyWhenSyntaxChanges() {
        let app = Markit.empty().use(ParagraphPlugin()).use(ImagePlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix \\![x](/one) suffix\n\ntail"
        let editing = app.createEditingSession("standard-image-negative", text, codec)
        let before = editing.snapshot()
        let at = text.indexOf("\\").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let expected = text[..at] + text[at + 1..]
        @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "Image").isSome(), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
}
