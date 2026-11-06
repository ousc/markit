package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{Node, NodeCodec, RawSyntaxNode}
import markit.core.session.ParseOptions
import markit.core.source.SourceRetentionMode
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.heading.{HeadingPlugin, registerHeadingEditingCodecs}
import markit.plugins.standard.block.blockquote.{BlockquotePlugin, registerBlockquoteEditingCodecs}
import markit.plugins.standard.inline.link.LinkPlugin
import markit.plugins.standard.inline.reference_link.{ReferenceLinkPlugin, registerReferenceEditingCodecs}
import markit.plugins.commonmark.block.setext_heading.SetextHeadingPlugin
import markit.plugins.commonmark.block.html_block.{HTMLBlockPlugin, HtmlBlockConfig, registerHTMLBlockEditingCodecs}
import markit.plugins.commonmark.inline.html_inline.{HTMLInlinePlugin, HTMLInlineNode, htmlBlockInlineRenderGroups}
import markit.plugins.commonmark.inline.commonmark_autolink.CommonMarkAutolinkPlugin
import markit.plugins.commonmark.inline.entity_reference.EntityReferencePlugin

private func cmCombinationFresh(app: Markit, text: String): Node {
    let full = app.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
        emitHtmlFragments: false, emitPreview: false))
    full.feed(text); full.finalize(); return full.snapshot().root
}
private func cmCombinationEqual(actual: String, expected: String): Bool {
    if (actual == expected) { return true }
    var at: Int64 = 0; let end = if (actual.size < expected.size) { actual.size } else { expected.size }
    while (at < end && actual[at] == expected[at]) { at += 1 }
    println("CommonMark combination differs at UTF-8 byte ${at}: actual=${actual.size}, expected=${expected.size}")
    println("actual: ${cmCombinationSnippet(actual, at)}")
    println("fresh: ${cmCombinationSnippet(expected, at)}")
    return false
}
private func cmCombinationSnippet(text: String, at: Int64): String {
    var first = if (at > 64) { at - 64 } else { 0 }
    var last = if (at + 80 < text.size) { at + 80 } else { text.size }
    while (first > 0 && first < text.size && (text[first] & 0xC0) == 0x80) { first -= 1 }
    while (last < text.size && (text[last] & 0xC0) == 0x80) { last += 1 }
    return text[first..last]
}
private func cmCombinationSpans(actual: Node, expected: Node): Bool {
    if (actual.kind != expected.kind || actual.children.size != expected.children.size ||
        actual.sourceSpan.startByte != expected.sourceSpan.startByte || actual.sourceSpan.endByte != expected.sourceSpan.endByte ||
        actual.sourceSpan.startRune != expected.sourceSpan.startRune || actual.sourceSpan.endRune != expected.sourceSpan.endRune) {
        println("CommonMark source mismatch ${actual.kind} bytes=${actual.sourceSpan.startByte}..${actual.sourceSpan.endByte} runes=${actual.sourceSpan.startRune}..${actual.sourceSpan.endRune} children=${actual.children.size} / ${expected.kind} bytes=${expected.sourceSpan.startByte}..${expected.sourceSpan.endByte} runes=${expected.sourceSpan.startRune}..${expected.sourceSpan.endRune} children=${expected.children.size}")
        return false
    }
    for (i in 0..actual.children.size) { if (!cmCombinationSpans(actual.children[i], expected.children[i])) { return false } }
    return true
}

@Test
@Tag[CommonMarkCombinationEditing, CommonMarkEditing]
class Task08CommonMarkCombinationTests {
    @TestCase
    func protectedTagRoundTripRevokesAndRestoresActualNestedHeadingAndDefinition() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin())
            .use(HTMLBlockPlugin(config: HtmlBlockConfig(enableInlineMarkdownParsing: true))).use(HTMLInlinePlugin())
            .use(LinkPlugin()).use(ReferenceLinkPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
        registerHTMLBlockEditingCodecs(codec); registerReferenceEditingCodecs(codec)
        let text = "<div>\n# inner\n\n[r]: /one\n\n[r]\n</div>\n\noutside [r]"
        let editing = app.createEditingSession("cm-protected-semantics", text, codec)
        let before = editing.snapshot(); let old = before.tree.materializeLegacy()
        @Expect(old.toHtml(), app.parse(text).html())
        let end = text.indexOf("</div>").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(1, 4), "pre"), EditingTextEdit(EditingRange(end, end + 3), "pre")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let middle = editing.snapshot(); let protectedText = "<pre>" + text[5..end] + "pre" + text[end + 3..]
        let protectedNode = middle.tree.materializeLegacy(); let protectedFull = app.parse(protectedText)
        @Expect(protectedNode.toHtml(), protectedFull.html()); @Expect(protectedNode.toMarkdown(), protectedFull.markdown())
        @Expect(protectedNode.toTypst(), protectedFull.typst())
        @Expect(task07StandardInlineFind(protectedNode, "Heading").isNone(), true)
        @Expect(task07StandardInlineFind(protectedNode, "Link").isNone(), true)
        @Expect(cmCombinationEqual(protectedNode.toString(), cmCombinationFresh(app, protectedText).toString()), true)
        @Expect(cmCombinationSpans(protectedNode, cmCombinationFresh(app, protectedText)), true)
        editing.applyEdits(1, [EditingTextEdit(EditingRange(1, 4), "div"), EditingTextEdit(EditingRange(end, end + 3), "div")])
        let restored = editing.flush(); @Expect(restored.reason, ""); @Expect(restored.committed, true)
        let after = editing.snapshot(); let actual = after.tree.materializeLegacy(); let fresh = app.parse(text)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(task07StandardInlineFind(actual, "Heading").isSome(), true)
        @Expect(task07StandardInlineFind(actual, "Link").isSome(), true)
        @Expect(cmCombinationEqual(actual.toString(), cmCombinationFresh(app, text).toString()), true)
        @Expect(cmCombinationSpans(actual, cmCombinationFresh(app, text)), true)
        @Expect(cmCombinationEqual(before.tree.materializeLegacy().toString(), old.toString()), true)
        @Expect(middle.tree.materializeLegacy().toHtml(), protectedFull.html())
        before.release(); middle.release(); after.release(); editing.close()
    }
    @TestCase
    func shortcutVisibilityRetainsActualPendingParagraphFlushOrder() {
        let variants = ["prefix <span>[r]</span>\n[r]: /one",
            "[r]: /one\n\nprefix <span>[r]</span>", "prefix <span>[r]</span>\n\n[r]: /one"]
        for (i in 0..variants.size) {
            let app = Markit.empty().use(ParagraphPlugin()).use(HTMLInlinePlugin()).use(LinkPlugin()).use(ReferenceLinkPlugin())
            let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerReferenceEditingCodecs(codec)
            let text = variants[i]
            let editing = app.createEditingSession("cm-shortcut-order:${i}", text, codec)
            let before = editing.snapshot(); let old = before.tree.materializeLegacy(); let initial = app.parse(text)
            @Expect(old.toHtml(), initial.html()); @Expect(old.toMarkdown(), initial.markdown()); @Expect(old.toTypst(), initial.typst())
            let at = text.indexOf("/one").getOrThrow()
            editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 4), "/two")])
            let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
            let after = editing.snapshot(); let changed = text[..at] + "/two" + text[at + 4..]
            let actual = after.tree.materializeLegacy(); let fresh = app.parse(changed)
            @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
            @Expect(cmCombinationEqual(actual.toString(), cmCombinationFresh(app, changed).toString()), true)
            @Expect(cmCombinationEqual(before.tree.materializeLegacy().toString(), old.toString()), true)
            if (i == 2) {
                // Removing only the separating blank line changes the real
                // dispatcher order: the next definition is now tried before
                // the pending paragraph's inline children are constructed.
                let gap = changed.indexOf("\n\n[r]:").getOrThrow()
                editing.applyEdits(1, [EditingTextEdit(EditingRange(gap, gap + 1), "")])
                let joined = editing.flush(); @Expect(joined.reason, ""); @Expect(joined.committed, true)
                let adjacent = editing.snapshot(); let joinedText = changed[..gap] + changed[gap + 1..]
                let joinedNode = adjacent.tree.materializeLegacy(); let joinedFull = app.parse(joinedText)
                @Expect(joinedNode.toHtml(), joinedFull.html()); @Expect(joinedNode.toMarkdown(), joinedFull.markdown())
                @Expect(joinedNode.toTypst(), joinedFull.typst())
                @Expect(cmCombinationEqual(joinedNode.toString(), cmCombinationFresh(app, joinedText).toString()), true)
                editing.applyEdits(2, [EditingTextEdit(EditingRange(gap, gap), "\n")])
                let split = editing.flush(); @Expect(split.reason, ""); @Expect(split.committed, true)
                let restored = editing.snapshot()
                @Expect(restored.tree.materializeLegacy().toHtml(), fresh.html())
                @Expect(cmCombinationEqual(restored.tree.materializeLegacy().toString(), actual.toString()), true)
                @Expect(after.tree.materializeLegacy().toHtml(), fresh.html())
                adjacent.release(); restored.release()
            }
            before.release(); after.release(); editing.close()
        }
    }
    @TestCase
    func mappedCrLfHtmlChildrenReplayReferencesAndRetainTheirPhysicalCoordinates() {
        let app = Markit.empty().use(ParagraphPlugin()).use(BlockquotePlugin()).use(HTMLInlinePlugin())
            .use(CommonMarkAutolinkPlugin()).use(EntityReferencePlugin()).use(LinkPlugin()).use(ReferenceLinkPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerBlockquoteEditingCodecs(codec)
        registerReferenceEditingCodecs(codec)
        let text = "> lead <span title=\"中\">alpha &amp; <https://host/中> [r]</span> tail\r\n>\r\n> [r]: /one\r\n\r\noutside"
        let editing = app.createEditingSession("cm-mapped-combination", text, codec)
        let before = editing.snapshot(); let original = before.tree.materializeLegacy()
        @Expect(cmCombinationEqual(original.toString(), cmCombinationFresh(app, text).toString()), true)
        @Expect(cmCombinationSpans(original, cmCombinationFresh(app, text)), true)
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let at = text.indexOf("/one").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 4), "/two")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let middle = editing.snapshot(); let next = text[..at] + "/two" + text[at + 4..]
        let current = middle.tree.materializeLegacy(); let expected = app.parse(next)
        @Expect(current.toHtml(), expected.html()); @Expect(current.toMarkdown(), expected.markdown()); @Expect(current.toTypst(), expected.typst())
        @Expect(cmCombinationEqual(current.toString(), cmCombinationFresh(app, next).toString()), true)
        @Expect(cmCombinationSpans(current, cmCombinationFresh(app, next)), true)
        let body = next.indexOf("alpha").getOrThrow()
        editing.applyEdits(1, [EditingTextEdit(EditingRange(body, body + 5), "😀")])
        let second = editing.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let after = editing.snapshot(); let changed = next[..body] + "😀" + next[body + 5..]
        let actual = after.tree.materializeLegacy(); let fresh = app.parse(changed)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(cmCombinationEqual(actual.toString(), cmCombinationFresh(app, changed).toString()), true)
        @Expect(cmCombinationSpans(actual, cmCombinationFresh(app, changed)), true)
        let html = (task07StandardInlineFind(actual, "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow()
        @Expect(html.rawContent().contains("😀 &amp; <https://host/中> [r]"), true)
        @Expect(html.sourceSpan.startByte, changed.indexOf("<span").getOrThrow())
        @Expect(task07StandardInlineFind(html, "EntityReference").isSome(), true)
        @Expect(task07StandardInlineFind(html, "CommonMarkAutolink").isSome(), true)
        @Expect(refEq(tail, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
        @Expect(cmCombinationEqual(before.tree.materializeLegacy().toString(), original.toString()), true)
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse(next).html())
        before.release(); middle.release(); after.release(); editing.close()
    }

    @TestCase
    func setextAndExtractedHtmlShareOriginalGrammarWithAutolinkEntityAndReference() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(SetextHeadingPlugin())
            .use(HTMLBlockPlugin(config: HtmlBlockConfig(enableInlineMarkdownParsing: true))).use(HTMLInlinePlugin())
            .use(CommonMarkAutolinkPlugin()).use(EntityReferencePlugin()).use(LinkPlugin()).use(ReferenceLinkPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
        registerHTMLBlockEditingCodecs(codec); registerReferenceEditingCodecs(codec)
        let text = "<div>\nTitle\n-----\nbefore <span>&amp; [r] <https://host/中></span> after\n</div>\n\n[r]: /one\n\n# tail"
        let editing = app.createEditingSession("cm-five-combination", text, codec)
        let before = editing.snapshot(); let old = before.tree.materializeLegacy()
        @Expect(cmCombinationEqual(old.toString(), cmCombinationFresh(app, text).toString()), true)
        let block = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let heading = block.childAt(0); @Expect(old.children[0].children[0].kind, "Heading")
        @Expect(htmlBlockInlineRenderGroups(before.tree, block.identity.nodeId).isSome(), true)
        let at = text.indexOf("amp;").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 3), "copy")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let changed = text[..at] + "copy" + text[at + 3..]
        let actual = after.tree.materializeLegacy(); let fresh = app.parse(changed)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(cmCombinationEqual(actual.toString(), cmCombinationFresh(app, changed).toString()), true)
        @Expect(cmCombinationSpans(actual, cmCombinationFresh(app, changed)), true)
        @Expect(refEq(heading, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(0)), true)
        @Expect(cmCombinationEqual(before.tree.materializeLegacy().toString(), old.toString()), true)
        before.release(); after.release(); editing.close()
    }
}
