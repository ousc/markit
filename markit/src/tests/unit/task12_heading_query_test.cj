package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingTextEdit, EditingRange}
import markit.core.nodes.{Node, NodeCodec}
import markit.core.document.PersistentDocumentVersion
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.heading.{HeadingPlugin, HeadingClosableConfig, registerHeadingEditingCodecs}
import markit.plugins.standard.block.list.{ListPlugin, registerListEditingCodecs}
import markit.plugins.standard.block.blockquote.{BlockquotePlugin, registerBlockquoteEditingCodecs}
import markit.plugins.standard.inline.italic.ItalicPlugin
import markit.plugins.standard.inline.link.LinkPlugin
import markit.plugins.standard.inline.reference_link.{ReferenceLinkPlugin, registerReferenceEditingCodecs}
import markit.plugins.i18n.{I18nPlugin, setI18nTargetLanguage}
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.block.registerI18nEditingCodecs
import markit.plugins.toc.{Toc, HeadingQuerySnapshot}

private func queryTestApp(closable!: Bool = false): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin(closableConfig: HeadingClosableConfig(enabled: closable)))
        .use(BlockquotePlugin()).use(ListPlugin()).use(ItalicPlugin())
}
private func queryTestCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    registerBlockquoteEditingCodecs(codec); registerListEditingCodecs(codec); registerI18nEditingCodecs(codec)
    return codec
}
private func expectQueryToc(query: HeadingQuerySnapshot, root: Node, title!: String = "Table of Contents",
    minLevel!: Int64 = 1, maxLevel!: Int64 = 6): Unit {
    let actual = Toc.parse(query, title: title, minLevel: minLevel, maxLevel: maxLevel)
    let expected = Toc.parse(root, title: title, minLevel: minLevel, maxLevel: maxLevel)
    @Expect(actual.toHtml(), expected.toHtml()); @Expect(actual.toMarkdown(), expected.toMarkdown())
    @Expect(actual.toTypst(), expected.toTypst()); @Expect(actual.toJson(), expected.toJson())
    @Expect(actual.toString(), expected.toString())
}
private func expectQueryApis(document: PersistentDocumentVersion, root: Node): Unit {
    @Expect(Toc.generateTextToc(document), Toc.generateTextToc(root))
    let actual = Toc.extractDetailedHeadingList(document); let expected = Toc.extractDetailedHeadingList(root)
    @Expect(actual.size, expected.size)
    for (at in 0..actual.size) {
        @Expect(actual[at][0], expected[at][0]); @Expect(actual[at][1], expected[at][1])
        @Expect(actual[at][2], expected[at][2]); @Expect(actual[at][3], expected[at][3])
    }
    let simple = Toc.extractHeadingList(document); let full = Toc.extractHeadingList(root)
    @Expect(simple.size, full.size)
    for (at in 0..simple.size) { @Expect(simple[at][0], full[at][0]); @Expect(simple[at][1], full[at][1]) }
}

@Test
@Tag[DerivedQueries]
class Task12HeadingQueryTests {
    @TestCase
    func finalSlugBucketsRetainPositiveNegativeReadsAndBodyVersionSharing() {
        let text = "# A\n\n# A\n\n# A-2\n\nbody"
        let app = queryTestApp(); let editing = app.createEditingSession("query-a", text, queryTestCodec())
        let old = editing.snapshot(); let query = HeadingQuerySnapshot(old.tree)
        let present = query.findSlug("a-2"); let absent = query.findSlug("a-3")
        @Expect(present.values.size, 2); @Expect(absent.found, false)
        expectQueryToc(query, app.parse(text).root())
        let bodyAt = text.indexOf("body").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(bodyAt, bodyAt + 1), "B")])
        @Expect(editing.flush().committed, true)
        let body = editing.snapshot(); let shared = query.advance(body.tree)
        @Expect(refEq(query.values[0], shared.values[0]), true)
        @Expect(present.isCurrent(shared), true); @Expect(absent.isCurrent(body.tree), true)
        let prefix = "# A\n\n"
        editing.applyEdits(1, [EditingTextEdit(EditingRange(0, 0), prefix)])
        @Expect(editing.flush().committed, true)
        let inserted = editing.snapshot(); let next = shared.advance(inserted.tree)
        @Expect(absent.isCurrent(next), false); @Expect(next.findSlug("a-3").found, true)
        expectQueryToc(next, app.parse(prefix + text[..bodyAt] + "Body").root())
        editing.applyEdits(2, [EditingTextEdit(EditingRange(0, prefix.size), "")])
        @Expect(editing.flush().committed, true)
        let restored = editing.snapshot(); expectQueryToc(next.advance(restored.tree), app.parse(text[..bodyAt] + "Body").root())
        expectQueryToc(query, app.parse(text).root())
        let other = app.createEditingSession("query-b", text, queryTestCodec()); let otherView = other.snapshot()
        @Expect(present.isCurrent(otherView.tree), false)
        old.release(); body.release(); inserted.release(); restored.release(); otherView.release(); other.close(); editing.close()
    }
    @TestCase
    func tocHierarchyOptionsAndStableDerivedIdentityKeepLegacyOutputs() {
        let text = "# A\n\n### *C*\n\n## B\n\nbody"
        let app = queryTestApp(); let editing = app.createEditingSession("query-options", text, queryTestCodec())
        let old = editing.snapshot(); let query = HeadingQuerySnapshot(old.tree); let fresh = app.parse(text).root()
        expectQueryToc(query, fresh); expectQueryToc(query, fresh, title: "Custom", minLevel: 2, maxLevel: 3)
        expectQueryToc(query, fresh, title: "", minLevel: 4, maxLevel: 6); expectQueryApis(old.tree, fresh)
        let toc = Toc.parse(query); @Expect(toc.items[0].id, query.values[0].nodeId)
        @Expect(Toc.parse(fresh).items[0].id, 0)
        let bodyAt = text.indexOf("body").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(bodyAt, bodyAt + 1), "B")])
        @Expect(editing.flush().committed, true)
        let current = editing.snapshot(); @Expect(Toc.parse(query.advance(current.tree)).items[0].id, toc.items[0].id)
        old.release(); current.release(); editing.close()
    }
    @TestCase
    func languageQueriesUseSelectedHeadingTextSlugsAndActualDisplayOrder() {
        let text = "## :zh{欢迎使用 Markit}: :en{Welcome to Markit}:\n\n:::zh\n# 中文\n:::\n\n:::en\n# English\n:::\n\n:{# Universal}:"
        let make = { target: String => queryTestApp().use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: target))) }
        let editing = make("zh").createEditingSession("query-language", text, queryTestCodec())
        let old = editing.snapshot(); let initial = HeadingQuerySnapshot(old.tree)
        var query = initial
        for (target in ["zh", "en", "zh"]) {
            let current = setI18nTargetLanguage(editing, target); query = query.advance(current.tree)
            let fresh = make(target).parse(text).root()
            expectQueryToc(query, fresh); expectQueryApis(current.tree, fresh)
            for (item in Toc.extractDetailedHeadingList(fresh)) {
                let found = query.findSlug(item[3]); @Expect(found.found, true)
                var matched = false
                for (value in found.values) { if (value.text == item[0]) { matched = true } }
                @Expect(matched, true)
            }
            @Expect(query.findSlug("never-present").found, false)
            current.release()
        }
        expectQueryToc(initial, make("zh").parse(text).root())
        old.release(); editing.close()
    }
    @TestCase
    func aQueryCanSkipAChangedHeadingViewAndThenAnOrdinaryBodyVersion() {
        let text = "# :{[go][r]}:\n\n[r]: /one\n\n:{outside}:"
        let app = queryTestApp().use(LinkPlugin()).use(ReferenceLinkPlugin())
            .use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: "zh")))
        let codec = queryTestCodec(); registerReferenceEditingCodecs(codec)
        let editing = app.createEditingSession("query-skipped-versions", text, codec)
        let old = editing.snapshot(); let query = HeadingQuerySnapshot(old.tree)
        let present = query.findSlug(query.values[0].anchorId)
        expectQueryToc(query, app.parse(text).root())
        let definition = "[r]: /one\n\n"; let begin = text.indexOf(definition).getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(begin, begin + definition.size), "")])
        @Expect(editing.flush().committed, true)
        let middleText = text[..begin] + text[begin + definition.size..]; let middle = editing.snapshot()
        let freshMiddle = app.parse(middleText).root(); let details = Toc.extractDetailedHeadingList(freshMiddle)
        @Expect(query.values[0].text == details[0][0], false)
        let absent = query.findSlug(details[0][3]); @Expect(absent.found, false)
        expectQueryToc(HeadingQuerySnapshot(middle.tree), freshMiddle)
        let at = middleText.indexOf("outside").getOrThrow()
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at + 1), "O")])
        @Expect(editing.flush().committed, true)
        let current = editing.snapshot(); let next = query.advance(current.tree)
        expectQueryToc(next, app.parse(middleText[..at] + "Outside" + middleText[at + "outside".size..]).root())
        @Expect(next.findSlug(details[0][3]).found, true)
        @Expect(absent.isCurrent(next), false); @Expect(present.isCurrent(next), false)
        expectQueryToc(query, app.parse(text).root())
        old.release(); middle.release(); current.release(); editing.close()
    }
    @TestCase
    func closableScopesExcludeHiddenDescendantsUntilTheirRealClosingEdit() {
        let text = "# secret #\n\n## inner\n\nbody\n\n# shown\n\n> # hidden #\n>\n> ## nested\n"
        let app = queryTestApp(closable: true); let editing = app.createEditingSession("query-closable", text, queryTestCodec())
        let old = editing.snapshot(); let query = HeadingQuerySnapshot(old.tree)
        expectQueryToc(query, app.parse(text).root())
        @Expect(query.findSlug("inner").found, false); @Expect(query.findSlug("nested").found, false)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(8, 10), "")])
        @Expect(editing.flush().committed, true)
        let current = editing.snapshot(); let opened = query.advance(current.tree)
        expectQueryToc(opened, app.parse(text[..8] + text[10..]).root())
        @Expect(opened.findSlug("inner").found, true); @Expect(query.findSlug("inner").found, false)
        old.release(); current.release(); editing.close()
    }
}
