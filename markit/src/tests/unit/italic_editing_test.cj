package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.inline.italic.{ItalicPlugin, ItalicNode}
import markit.plugins.standard.inline.bold.{BoldPlugin, BoldNode}

@Test
@Tag[StandardItalicEditing, StandardEditing]
class Task07ItalicEditingTests {
    @TestCase
    func actualGrammarKeepsTypedFieldsRawOldSnapshotAndUntouchedUnits() {
        let app = Markit.empty().use(ParagraphPlugin()).use(ItalicPlugin()).use(BoldPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix _中 **b** 文_ suffix\n\ntail"; let needle = "文"
        let editing = app.createEditingSession("standard-italic", text, codec)
        let before = editing.snapshot(); let old = task07StandardInlineFind(before.tree.materializeLegacy(), "Italic").getOrThrow()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let at = text.indexOf(needle).getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + needle.size), "😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let expected = text[..at] + "😀" + text[at + needle.size..]
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let current = task07StandardInlineFind(legacy, "Italic").getOrThrow()
        let value = (current as ItalicNode).getOrThrow()
        @Expect(value.content, "中 **b** 😀")
        @Expect(value.delimiter, "_")
        @Expect(task07StandardInlineFind(current, "Bold").isSome(), true)
        @Expect(current.rawContent(), "_中 **b** 😀_")
        @Expect(old.rawContent(), "_中 **b** 文_")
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
        let app = Markit.empty().use(ParagraphPlugin()).use(ItalicPlugin()).use(BoldPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix *ab suffix\n\ntail"
        let editing = app.createEditingSession("standard-italic-negative", text, codec)
        let before = editing.snapshot()
        let at = text.indexOf(" suffix").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), "*")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let expected = text[..at] + "*" + text[at..]
        @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "Italic").isSome(), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
}
