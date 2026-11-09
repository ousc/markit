package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.inline.inline_code.{InlineCodePlugin, InlineCodeNode}

@Test
@Tag[StandardInlineCodeEditing, StandardEditing]
class Task07InlineCodeEditingTests {
    @TestCase
    func actualGrammarKeepsTypedFieldsRawOldSnapshotAndUntouchedUnits() {
        let app = Markit.empty().use(ParagraphPlugin()).use(InlineCodePlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix `中\\*文` suffix\n\ntail"; let needle = "文"
        let editing = app.createEditingSession("standard-inline_code", text, codec)
        let before = editing.snapshot(); let old = task07StandardInlineFind(before.tree.materializeLegacy(), "InlineCode").getOrThrow()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let at = text.indexOf(needle).getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + needle.size), "😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let expected = text[..at] + "😀" + text[at + needle.size..]
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let current = task07StandardInlineFind(legacy, "InlineCode").getOrThrow()
        let value = (current as InlineCodeNode).getOrThrow()
        @Expect(value.content, "中*😀")
        @Expect(value.fenceLength, 1)
        @Expect(current.rawContent(), "`中\\*😀`")
        @Expect(old.rawContent(), "`中\\*文`")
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
        let app = Markit.empty().use(ParagraphPlugin()).use(InlineCodePlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix `ab suffix\n\ntail"
        let editing = app.createEditingSession("standard-inline_code-negative", text, codec)
        let before = editing.snapshot()
        let at = text.indexOf(" suffix").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), "`")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let expected = text[..at] + "`" + text[at..]
        @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "InlineCode").isSome(), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
}
