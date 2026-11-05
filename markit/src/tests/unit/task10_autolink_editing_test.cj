package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.bundles.GFMBundle
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.heading.registerHeadingEditingCodecs
import markit.plugins.gfm.inline.autolink.{AutolinkPlugin, AutolinkNode}
import markit.plugins.standard.pilot.StandardEditingPilot

@Test
@Tag[GfmAutolinkEditing, GfmEditing]
class Task10AutolinkEditingTests {
    @TestCase
    func longPlainWordWithoutRequiredBytesKeepsBoundedLiteralSplice() {
        let app = Markit.empty().use(GFMBundle())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        registerHeadingEditingCodecs(codec)
        let word = String.fromUtf8(Array<Byte>(8192, repeat: b'a'))
        let prefix = "# Probe\n\n"
        let text = prefix + word + "\n\nCold tail probe."
        let editing = app.createEditingSession("gfm-autolink-long-plain", text, codec)
        let before = editing.snapshot()
        let old = (before.tree.root as RawSyntaxNode).getOrThrow()
        let paragraphId = old.childAt(1).identity.nodeId
        let textId = old.childAt(1).childAt(0).identity.nodeId
        let at = prefix.size + 4096
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "z")])
        let result = editing.flush()
        @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot()
        let next = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(next.childAt(1).identity.nodeId, paragraphId)
        @Expect(next.childAt(1).childAt(0).identity.nodeId, textId)
        @Expect(refEq(next.childAt(0), old.childAt(0)), true)
        @Expect(refEq(next.childAt(2), old.childAt(2)), true)
        @Expect(StandardEditingPilot.renderChanges(after, previous: Some(before)).size < 4096, true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(text[..at] + "z" + text[at + 1..]).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }

    @TestCase
    func insertionAndRemovalOfFirstRequiredByteReconsiderEarlierOpeners() {
        let app = Markit.empty().use(ParagraphPlugin()).use(AutolinkPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        for ((text, marker, at) in [("nameexample.com", "@", 4), ("https//example.com", ":", 5)]) {
            let editing = app.createEditingSession("gfm-autolink-trigger:${marker}", text, codec)
            let before = editing.snapshot()
            editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), marker)])
            @Expect(editing.flush().committed, true)
            let middle = editing.snapshot()
            let linked = text[..at] + marker + text[at..]
            @Expect(task07StandardInlineFind(middle.tree.materializeLegacy(), "Autolink").isSome(), true)
            @Expect(middle.tree.materializeLegacy().toHtml(), app.parse(linked).html())
            editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at + 1), "")])
            @Expect(editing.flush().committed, true)
            let after = editing.snapshot()
            @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "Autolink").isNone(), true)
            @Expect(after.tree.materializeLegacy().toHtml(), app.parse(text).html())
            @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
            before.release(); middle.release(); after.release(); editing.close()
        }
    }

    @TestCase
    func actualTypedGrammarRetainsOldSnapshotAndUntouchedSibling() {
        let app = Markit.empty().use(ParagraphPlugin()).use(AutolinkPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix https://host/path, 中文 suffix\n\ntail"
        let editing = app.createEditingSession("gfm-autolink", text, codec)
        let before = editing.snapshot()
        let old = task07StandardInlineFind(before.tree.materializeLegacy(), "Autolink").getOrThrow()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let needle = "h,"; let at = text.indexOf(needle).getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + needle.size), "z,")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let current = task07StandardInlineFind(legacy, "Autolink").getOrThrow()
        let value = (current as AutolinkNode).getOrThrow()
        @Expect(value.url, "https://host/patz")
        @Expect(value.displayText, "https://host/patz")
        @Expect(value.autolinkTypeName(), "Url")
        let expected = text[..at] + "z," + text[at + needle.size..]
        let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html())
        @Expect(legacy.toMarkdown(), fresh.markdown())
        @Expect(legacy.toTypst(), fresh.typst())
        @Expect(old.rawContent(), "https://host/path")
        @Expect(current.rawContent(), "https://host/patz")
        @Expect(refEq(tail, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func failedCandidateBecomesActualSyntaxAfterDelimiterInsertion() {
        let app = Markit.empty().use(ParagraphPlugin()).use(AutolinkPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix name@example suffix\n\ntail"
        let editing = app.createEditingSession("gfm-autolink-failed", text, codec)
        let before = editing.snapshot()
        @Expect(task07StandardInlineFind(before.tree.materializeLegacy(), "Autolink").isNone(), true)
        let at = text.indexOf(" suffix").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), ".com")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let expected = text[..at] + ".com" + text[at..]
        @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "Autolink").isSome(), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
}
