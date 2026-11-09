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
import markit.plugins.commonmark.block.html_block.*
import markit.plugins.commonmark.inline.html_inline.{HTMLInlinePlugin, HTMLInlineNode}

private func htmlBlockTestApp(): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(HTMLBlockPlugin(config: HtmlBlockConfig(enableInlineMarkdownParsing: true)))
}
private func htmlBlockTestCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    registerHTMLBlockEditingCodecs(codec); return codec
}
private func htmlBlockFresh(text: String): Node {
    let session = htmlBlockTestApp().createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
        emitHtmlFragments: false, emitPreview: false))
    session.feed(text); session.finalize(); return session.snapshot().root
}
private func htmlBlockEqual(actual: String, expected: String): Bool {
    if (actual == expected) { return true }
    var at: Int64 = 0; let size = if (actual.size < expected.size) { actual.size } else { expected.size }
    while (at < size && actual[at] == expected[at]) { at += 1 }
    println("HTMLBlock differs at UTF-8 byte ${at}; actual=${actual.size}, expected=${expected.size}")
    return false
}

@Test
@Tag[HTMLBlockEditing, CommonMarkEditing]
class Task08HTMLBlockEditingTests {
    @TestCase
    func inlineContainersInsideBlockKeepActualExtractionAndOldSnapshot() {
        let app = htmlBlockTestApp().use(HTMLInlinePlugin())
        let text = "<div>\n<span title=\"a>b\">中</span>\nalpha\n</div>\n\n# tail"
        let editing = app.createEditingSession("htmlblock-inline-extraction", text, htmlBlockTestCodec())
        let before = editing.snapshot(); let initial = before.tree.materializeLegacy()
        let block = initial.children[0]
        @Expect(block.children[0] is HTMLInlineNode, true)
        @Expect((block.children[0] as HTMLInlineNode).getOrThrow().isContainer(), true)
        @Expect(block.children[1].kind, "Paragraph")
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let at = text.indexOf("alpha").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "X")])
        let result = editing.flush(); if (!result.committed) { println(result.reason) }
        @Expect(result.committed, true)
        let after = editing.snapshot(); let next = text[..at] + "X" + text[at + 1..]
        let full = app.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
            emitHtmlFragments: false, emitPreview: false))
        full.feed(next); full.finalize()
        @Expect(htmlBlockEqual(after.tree.materializeLegacy().toString(), full.snapshot().root.toString()), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(next).html())
        @Expect(after.tree.materializeLegacy().toMarkdown(), app.parse(next).markdown())
        @Expect(after.tree.materializeLegacy().toTypst(), app.parse(next).typst())
        @Expect(refEq((after.tree.root as RawSyntaxNode).getOrThrow().childAt(1), tail), true)
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(initial.children[0].children[0].rawContent(), "<span title=\"a>b\">中</span>")
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func giantProtectedBodyEditKeepsTypedOwnerAndFollowingHeading() {
        let text = "<!--\r\n" + String.fromUtf8(Array<Byte>(65536, repeat: b'x')) + "\r\n-->\r\n\r\n# tail"
        let editing = htmlBlockTestApp().createEditingSession("htmlblock-long", text, htmlBlockTestCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let html = root.childAt(0); let tail = root.childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(100, 101), "A")]); let result = editing.flush()
        if (!result.committed) { println(result.reason) }
        @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(current.childAt(0).identity.nodeId, html.identity.nodeId); @Expect(refEq(current.childAt(1), tail), true)
        let next = text[..100] + "A" + text[101..]
        @Expect(htmlBlockEqual(after.tree.materializeLegacy().toHtml(), htmlBlockTestApp().parse(next).html()), true)
        @Expect(htmlBlockEqual(after.tree.materializeLegacy().toString(), htmlBlockFresh(next).toString()), true)
        @Expect(htmlBlockEqual(before.tree.materializeLegacy().toString(), htmlBlockFresh(text).toString()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func innerMarkdownEditRetainsActualParagraphAndUntouchedInnerHeading() {
        let text = "<div class=\"body\">\nalpha\n\n# inner\n</div>\n\n# tail"
        let editing = htmlBlockTestApp().createEditingSession("htmlblock-inner", text, htmlBlockTestCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let html = root.childAt(0); let paragraph = html.childAt(0); let heading = html.childAt(1)
        let at = text.indexOf("alpha").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "X")]); let result = editing.flush()
        if (!result.committed) { println(result.reason) }; @Expect(result.committed, true)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        @Expect(current.identity.nodeId, html.identity.nodeId); @Expect(current.childAt(0).identity.nodeId, paragraph.identity.nodeId)
        @Expect(refEq(current.childAt(1), heading), true)
        let next = text[..at] + "X" + text[at + 1..]
        @Expect(after.tree.materializeLegacy().toHtml(), htmlBlockTestApp().parse(next).html())
        @Expect(after.tree.materializeLegacy().toString(), htmlBlockFresh(next).toString())
        @Expect(before.tree.materializeLegacy().toString(), htmlBlockFresh(text).toString())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func deletedCloseConsumesActualSuffixAndKeepsOldClosedSnapshot() {
        let text = "<!--\nbody\n-->\n\n# tail"
        let editing = htmlBlockTestApp().createEditingSession("htmlblock-close", text, htmlBlockTestCodec())
        let before = editing.snapshot(); let at = text.indexOf("-->").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 3), "")]); let result = editing.flush()
        if (!result.committed) { println(result.reason) }; @Expect(result.committed, true)
        let after = editing.snapshot(); let next = text[..at] + text[at + 3..]
        @Expect(after.tree.materializeLegacy().toHtml(), htmlBlockTestApp().parse(next).html())
        @Expect(after.tree.materializeLegacy().toString(), htmlBlockFresh(next).toString())
        @Expect(before.tree.materializeLegacy().toString(), htmlBlockFresh(text).toString())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func newlyInsertedCloseReprocessesTheRemainingOriginalWindow() {
        let text = "<!--\nbody aaa\n-->\n\n# tail"
        let editing = htmlBlockTestApp().createEditingSession("htmlblock-early-close", text, htmlBlockTestCodec())
        let before = editing.snapshot(); let at = text.indexOf("aaa").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 3), "-->")]); let result = editing.flush()
        if (!result.committed) { println(result.reason) }; @Expect(result.committed, true)
        let after = editing.snapshot(); let next = text[..at] + "-->" + text[at + 3..]
        @Expect(after.tree.materializeLegacy().toHtml(), htmlBlockTestApp().parse(next).html())
        @Expect(after.tree.materializeLegacy().toString(), htmlBlockFresh(next).toString())
        @Expect(before.tree.materializeLegacy().toString(), htmlBlockFresh(text).toString())
        before.release(); after.release(); editing.close()
    }
}
