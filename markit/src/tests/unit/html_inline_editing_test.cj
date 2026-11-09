package markit.tests.unit

import std.collection.HashSet
import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{Node, NodeCodec, RawSyntaxNode}
import markit.plugins.standard.editing.StandardRenderPayload
import markit.plugins.commonmark.block.html_block.{HTMLBlockPlugin, HtmlBlockConfig, registerHTMLBlockEditingCodecs}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, ParagraphPayload, registerParagraphEditingCodecs}
import markit.plugins.standard.inline.italic.ItalicPlugin
import markit.plugins.standard.inline.link.LinkPlugin
import markit.plugins.standard.inline.reference_link.{ReferenceLinkPlugin, registerReferenceEditingCodecs, referenceSemanticKey}
import markit.plugins.standard.inline.bold.BoldPlugin
import markit.plugins.standard.inline.inline_code.InlineCodePlugin
import markit.plugins.commonmark.inline.html_inline.{HTMLInlinePlugin, HTMLInlineNode, HtmlInlineTagPairingConfig, htmlBlockInlineRenderGroups}

private func htmlInlineEditingCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); return codec
}
private func htmlInlineUniqueIds(node: Node, seen: HashSet<Int64>): Bool {
    if (!seen.add(node.id)) { return false }
    for (child in node.children) { if (!htmlInlineUniqueIds(child, seen)) { return false } }
    return true
}
private func htmlInlineAt(node: Node, startByte: Int64): ?HTMLInlineNode {
    if (let html: HTMLInlineNode <- node) { if (html.sourceSpan.startByte == startByte) { return Some(html) } }
    for (child in node.children) { if (let Some(found) <- htmlInlineAt(child, startByte)) { return Some(found) } }
    return None
}

@Test
@Tag[CommonMarkHTMLInlineEditing, CommonMarkEditing]
class Task08HTMLInlineEditingTests {
    @TestCase
    func actualPairingRetainsQuotedAttributesNestedGrammarAndOldSnapshot() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HTMLInlinePlugin()).use(ItalicPlugin())
        let text = "prefix <span title=\"a>b\">中 *i* 文</span> suffix\n\ntail"
        let editing = app.createEditingSession("html-pair", text, htmlInlineEditingCodec())
        let before = editing.snapshot()
        let old = (task07StandardInlineFind(before.tree.materializeLegacy(), "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow()
        @Expect(old.isContainer(), true); @Expect(old.attributes.get("title").getOrThrow(), "a>b")
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let at = text.indexOf("文").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "文".size), "😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let current = (task07StandardInlineFind(legacy, "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow()
        @Expect(current.isContainer(), true); @Expect(current.tagName, "span")
        @Expect(current.attributes.get("title").getOrThrow(), "a>b")
        @Expect(task07StandardInlineFind(current, "Italic").isSome(), true)
        @Expect(current.rawContent(), "<span title=\"a>b\">中 *i* 😀</span>")
        @Expect(old.rawContent(), "<span title=\"a>b\">中 *i* 文</span>")
        let expected = text[..at] + "😀" + text[at + "文".size..]; let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html()); @Expect(legacy.toMarkdown(), fresh.markdown()); @Expect(legacy.toTypst(), fresh.typst())
        @Expect(refEq(tail, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
        @Expect(htmlInlineUniqueIds(legacy, HashSet<Int64>()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func protectedBodyIsLiteralAndClosingRemovalReversesItsActualChildren() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HTMLInlinePlugin()).use(BoldPlugin())
        let text = "prefix <code>**中文**</code> suffix\n\ntail"
        let editing = app.createEditingSession("html-protected", text, htmlInlineEditingCodec())
        let before = editing.snapshot(); let initial = before.tree.materializeLegacy()
        let original = (task07StandardInlineFind(initial, "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow()
        @Expect(original.isContainer(), true); @Expect(original.isContentProtected, true)
        @Expect(original.children.size, 1); @Expect(original.children[0].kind, "Text"); @Expect(original.children[0].literal, "**中文**")
        @Expect(htmlInlineUniqueIds(initial, HashSet<Int64>()), true)
        let at = text.indexOf("文").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "文".size), "😀")])
        let first = editing.flush(); @Expect(first.reason, ""); @Expect(first.committed, true)
        let middle = editing.snapshot(); let currentText = text[..at] + "😀" + text[at + "文".size..]
        let current = (task07StandardInlineFind(middle.tree.materializeLegacy(), "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow()
        @Expect(current.children[0].literal, "**中😀**"); @Expect(task07StandardInlineFind(current, "Bold").isNone(), true)
        let close = currentText.indexOf("</code>").getOrThrow()
        editing.applyEdits(1, [EditingTextEdit(EditingRange(close, close + 7), "")])
        let second = editing.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy(); let expected = currentText[..close] + currentText[close + 7..]
        @Expect((task07StandardInlineFind(legacy, "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow().isOpeningTag(), true)
        @Expect(task07StandardInlineFind(legacy, "Bold").isSome(), true)
        @Expect(legacy.toHtml(), app.parse(expected).html()); @Expect(htmlInlineUniqueIds(legacy, HashSet<Int64>()), true)
        @Expect(original.children[0].literal, "**中文**")
        before.release(); middle.release(); after.release(); editing.close()
    }
    @TestCase
    func crossedTagsFollowOriginalSiblingPairingOrder() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HTMLInlinePlugin())
        let text = "prefix <a><b>中</a></b> suffix\n\ntail"
        let editing = app.createEditingSession("html-crossed", text, htmlInlineEditingCodec())
        let at = text.indexOf("中").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "中".size), "文")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let outer = (task07StandardInlineFind(legacy, "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow()
        @Expect(outer.tagName, "a"); @Expect(outer.isContainer(), true)
        @Expect((outer.children[0] as HTMLInlineNode).getOrThrow().isOpeningTag(), true)
        @Expect(legacy.toHtml(), app.parse(text[..at] + "文" + text[at + "中".size..]).html())
        @Expect(htmlInlineUniqueIds(legacy, HashSet<Int64>()), true)
        after.release(); editing.close()
    }
    @TestCase
    func exposedOpeningUsesActualCodeParserToIgnoreFakeClosing() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HTMLInlinePlugin()).use(InlineCodePlugin())
        let text = "prefix \\<span>`</span>` 中</span> suffix\n\ntail"
        let editing = app.createEditingSession("html-exposed", text, htmlInlineEditingCodec())
        let before = editing.snapshot()
        let at = text.indexOf("\\").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let paired = (task07StandardInlineFind(legacy, "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow()
        @Expect(paired.isContainer(), true)
        @Expect(task07StandardInlineFind(paired, "InlineCode").isSome(), true)
        @Expect(paired.rawContent(), "<span>`</span>` 中</span>")
        @Expect(legacy.toHtml(), app.parse(text[..at] + text[at + 1..]).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func disabledExistingPairingConfigurationKeepsTagFacts() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HTMLInlinePlugin(config: HtmlInlineTagPairingConfig(enabled: false)))
        let text = "prefix <span>中</span> suffix\n\ntail"
        let editing = app.createEditingSession("html-existing-config", text, htmlInlineEditingCodec())
        let at = text.indexOf("中").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "中".size), "文")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        @Expect((task07StandardInlineFind(legacy, "HTMLInline").getOrThrow() as HTMLInlineNode).getOrThrow().isOpeningTag(), true)
        @Expect(legacy.toHtml(), app.parse(text[..at] + "文" + text[at + "中".size..]).html())
        after.release(); editing.close()
    }
    @TestCase
    func actualPairingProbeRetainsReferenceDefinitionReadDependency() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HTMLInlinePlugin()).use(LinkPlugin()).use(ReferenceLinkPlugin())
        let codec = htmlInlineEditingCodec(); registerReferenceEditingCodecs(codec)
        let text = "[</span>]: /ok\n\nprefix <span>[</span>] tail</span>\n\noutside"
        let editing = app.createEditingSession("html-reference-pair-probe", text, codec)
        let before = editing.snapshot()
        let opening = text.indexOf("<span>[").getOrThrow()
        let old = htmlInlineAt(before.tree.materializeLegacy(), opening).getOrThrow()
        @Expect(old.isContainer(), true)
        @Expect(old.sourceSpan.endByte, text.indexOf(" tail</span>").getOrThrow() + " tail</span>".size)
        let paragraph = before.tree.parentOf(old.id).getOrThrow().syntax
        let inline = (paragraph.payload as ParagraphPayload).getOrThrow().snapshot
        var observedByPairing = false
        for (reader in inline.attempts.readingKey(referenceSemanticKey("</span>"))) {
            if (reader.parserOwner == "HTMLInlinePlugin" && reader.succeeded) { observedByPairing = true }
        }
        @Expect(observedByPairing, true)
        let at = text.indexOf("[</span>]:").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "(")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        // The removed definition now contains an earlier standalone closing
        // tag. Assert the original physical opening, not the first HTML fact.
        let paired = htmlInlineAt(legacy, opening).getOrThrow()
        @Expect(paired.isContainer(), true)
        @Expect(paired.sourceSpan.endByte, text.indexOf("prefix <span>[").getOrThrow() + "prefix <span>[</span>".size)
        let expected = text[..at] + "(" + text[at + 1..]; let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html()); @Expect(legacy.toMarkdown(), fresh.markdown()); @Expect(legacy.toTypst(), fresh.typst())
        @Expect(old.sourceSpan.endByte, text.indexOf(" tail</span>").getOrThrow() + " tail</span>".size)
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(result.semanticOwnersReplayed > 0, true)
        @Expect(htmlInlineUniqueIds(legacy, HashSet<Int64>()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func htmlBlockRenderSelectionMatchesActualExtractionWithoutMovingSyntaxOwners() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HTMLInlinePlugin()).use(HTMLBlockPlugin(config: HtmlBlockConfig(enableInlineMarkdownParsing: true)))
        let codec = htmlInlineEditingCodec(); registerHTMLBlockEditingCodecs(codec)
        let text = "<div>\nbefore <span>中</span> after\n</div>\n\noutside"
        let editing = app.createEditingSession("html-render-selection", text, codec)
        let snapshot = editing.snapshot(); let tree = snapshot.tree
        let block = (tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let paragraph = block.childAt(0); let oldCount = paragraph.childCount
        let groups = htmlBlockInlineRenderGroups(tree, block.identity.nodeId).getOrThrow()
        let shell = (block.payload as StandardRenderPayload).getOrThrow().materializeRenderShallow()
        for (group in groups) {
            if (let Some(selected) <- group.children) {
                let child = (group.node.payload as StandardRenderPayload).getOrThrow().materializeRenderShallow()
                for (member in selected) { child.addChild(tree.materializeLegacy(nodeId: Some(member.identity.nodeId))) }
                shell.addChild(child)
            } else { shell.addChild(tree.materializeLegacy(nodeId: Some(group.node.identity.nodeId))) }
        }
        @Expect(shell.toHtml(), tree.materializeLegacy(nodeId: Some(block.identity.nodeId)).toHtml())
        @Expect(shell.children[0].kind, "HTMLInline")
        @Expect(shell.children[1].kind, "Paragraph")
        @Expect(refEq(paragraph, block.childAt(0)), true)
        @Expect(paragraph.childCount, oldCount)
        @Expect(tree.parentOf(groups[0].node.identity.nodeId).getOrThrow().syntax.identity.nodeId, paragraph.identity.nodeId)
        snapshot.release(); editing.close()
    }

}
