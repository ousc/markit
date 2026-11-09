package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.commonmark.inline.commonmark_autolink.{CommonMarkAutolinkPlugin, CommonMarkAutolinkNode}

@Test
@Tag[CommonMarkAutolinkEditing, CommonMarkEditing]
class Task08CommonMarkAutolinkEditingTests {
    @TestCase
    func actualTypedGrammarRetainsOldSnapshotAndUntouchedSibling() {
        let app = Markit.empty().use(ParagraphPlugin()).use(CommonMarkAutolinkPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix <https://host/中文> suffix\n\ntail"
        let editing = app.createEditingSession("commonmark-autolink", text, codec)
        let before = editing.snapshot()
        let old = task07StandardInlineFind(before.tree.materializeLegacy(), "CommonMarkAutolink").getOrThrow()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let needle = "文"; let at = text.indexOf(needle).getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + needle.size), "😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let current = task07StandardInlineFind(legacy, "CommonMarkAutolink").getOrThrow()
        let value = (current as CommonMarkAutolinkNode).getOrThrow()
        @Expect(value.url, "https://host/中😀")
        @Expect(value.displayText, "https://host/中😀")
        @Expect(value.autolinkTypeName(), "Url")
        let expected = text[..at] + "😀" + text[at + needle.size..]
        let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html())
        @Expect(legacy.toMarkdown(), fresh.markdown())
        @Expect(legacy.toTypst(), fresh.typst())
        @Expect(old.rawContent(), "<https://host/中文>")
        @Expect(current.rawContent(), "<https://host/中😀>")
        @Expect(refEq(tail, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func failedCandidateBecomesActualSyntaxAfterDelimiterInsertion() {
        let app = Markit.empty().use(ParagraphPlugin()).use(CommonMarkAutolinkPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix <name@example.com suffix\n\ntail"
        let editing = app.createEditingSession("commonmark-autolink-failed", text, codec)
        let before = editing.snapshot()
        @Expect(task07StandardInlineFind(before.tree.materializeLegacy(), "CommonMarkAutolink").isNone(), true)
        let at = text.indexOf(" suffix").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), ">")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let expected = text[..at] + ">" + text[at..]
        @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "CommonMarkAutolink").isSome(), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
}
