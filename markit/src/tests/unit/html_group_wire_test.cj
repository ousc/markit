package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import seajson.*
import markit.Markit
import markit.bundles.GFMBundle
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.commonmark.block.html_block.{HtmlBlockConfig, registerHTMLBlockEditingCodecs}
import markit.plugins.commonmark.inline.html_inline.htmlBlockInlineRenderGroups
import markit.plugins.standard.block.paragraph.registerParagraphEditingCodecs
import markit.plugins.standard.block.heading.registerHeadingEditingCodecs
import markit.plugins.standard.pilot.StandardEditingPilot
import markit.plugins.i18n.I18nPlugin
import markit.plugins.i18n.config.I18nConfig

private func task17ExpectGroupRecord(value: JsonValue, id: Int64, expected: Array<Int64>): Int64 {
    var found: Int64 = 0
    match (value) {
        case JsonObjVal(fields) =>
            if (jsonFieldInt(value, "nodeId") == Some(id) && jsonFieldString(value, "type").isSome()) {
                if (let Some(JsonArrVal(ids)) <- jsonField(value, "childIds")) {
                    @Expect(ids.size, expected.size)
                    for (i in 0..min(ids.size, expected.size)) {
                        @Expect(match (ids[i]) { case JsonIntVal(n) => n; case _ => -1 }, expected[i])
                    }
                    found += 1
                }
            }
            for ((_, child) in fields) { found += task17ExpectGroupRecord(child, id, expected) }
        case JsonArrVal(items) =>
            for (child in items) { found += task17ExpectGroupRecord(child, id, expected) }
        case _ => ()
    }
    return found
}

@Test
@Tag[Task17HTMLGroupWire, CommonMarkHTMLInlineEditing]
class Task17HTMLGroupWireTests {
    @TestCase
    func independentlyUpdatedParagraphUsesTheSameHTMLExtractionAsItsOwner() {
        let app = Markit(GFMBundle(htmlBlockConfig: HtmlBlockConfig(enableInlineMarkdownParsing: true)))
            .use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: "en")))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        registerHTMLBlockEditingCodecs(codec); registerHeadingEditingCodecs(codec)
        var source = "<div>\nbefore <span>中</span> after\n</div>\n\noutside"
        let editing = app.createEditingSession("task17-html-group-wire", source, codec)
        let original = editing.snapshot()
        var previous = editing.snapshot()
        let first = StandardEditingPilot.renderChanges(previous)
        @Expect(first.contains("\"childIds\""), true)
        let ordinary = source.indexOf("after").getOrThrow()
        let closing = source.indexOf("</span>").getOrThrow()
        let changes = [(ordinary, ordinary + 1, "A"), (closing, closing + 7, ""), (closing, closing, "</span>")]
        for (i in 0..changes.size) {
            let (start, end, inserted) = changes[i]
            editing.applyEdits(i, [EditingTextEdit(EditingRange(start, end), inserted)])
            let result = editing.flush(); @Expect(result.committed, true)
            source = source[..start] + inserted + source[end..]
            let current = editing.snapshot()
            let full = current.tree.materializeLegacy()
            let fresh = app.parse(source)
            @Expect(full.toHtml(), fresh.html()); @Expect(full.toMarkdown(), fresh.markdown()); @Expect(full.toTypst(), fresh.typst())
            let block = (current.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
            let groups = htmlBlockInlineRenderGroups(current.tree, block.identity.nodeId).getOrThrow()
            let wire = parseJson(StandardEditingPilot.renderChanges(current, previous: Some(previous)))
            var checked: Int64 = 0
            for (group in groups) {
                if (let Some(children) <- group.children) {
                    checked += task17ExpectGroupRecord(wire, group.node.identity.nodeId,
                        Array<Int64>(children.size, { at => children[at].identity.nodeId }))
                }
            }
            @Expect(checked > 0, true)
            @Expect(original.tree.materializeLegacy().toHtml(), app.parse("<div>\nbefore <span>中</span> after\n</div>\n\noutside").html())
            previous.release(); previous = current
        }
        original.release(); previous.release(); editing.close()
    }
}
