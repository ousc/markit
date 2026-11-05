package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.inline.hard_break.{HardBreakPlugin, HardBreakNode}

@Test
@Tag[StandardHardBreakEditing, StandardEditing]
class Task07HardBreakEditingTests {
    @TestCase
    func actualGrammarKeepsTypedFieldsRawOldSnapshotAndUntouchedUnits() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HardBreakPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix x\\   \ny\n\ntail"; let needle = "\\"
        let editing = app.createEditingSession("standard-hard_break", text, codec)
        let before = editing.snapshot(); let old = task07StandardInlineFind(before.tree.materializeLegacy(), "HardBreak").getOrThrow()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let at = text.indexOf(needle).getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + needle.size), "")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let expected = text[..at] + "" + text[at + needle.size..]
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let current = task07StandardInlineFind(legacy, "HardBreak").getOrThrow()
        let value = (current as HardBreakNode).getOrThrow()
        @Expect(value.breakType.toString(), "TwoSpaces")
        @Expect(current.rawContent(), "  \n")
        @Expect(old.rawContent(), "\\   \n")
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
        let app = Markit.empty().use(ParagraphPlugin()).use(HardBreakPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix x  \ny\n\ntail"
        let editing = app.createEditingSession("standard-hard_break-negative", text, codec)
        let before = editing.snapshot()
        let at = text.indexOf("  ").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let expected = text[..at] + text[at + 1..]
        @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "HardBreak").isNone(), true)
        @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "SoftBreak").isSome(), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
}
