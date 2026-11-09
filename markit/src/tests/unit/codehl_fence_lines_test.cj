package markit.tests.unit

import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*
import codehl.grammar.{Grammar, GrammarPattern}
import codehl.languages.GrammarTokenizer
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.fenced_code_block.*

@Test
@Tag[Task13FenceCodeLines]
class Task13FenceCodeLinesTests {
    @TestCase
    func actualFenceMappedCrLfIndentAndUnicodeEditRetainLineSourceAndOldCache() {
        let config = FencedCodeBlockConfig(enableCodehl: false, enableMermaid: false)
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: config))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec)
        let source = "  ~~~ toy {2} [1:en,2:zh]\r\n  first 中文\r\n  second\r\n  ~~~\r\n\ntail"
        let editing = app.createEditingSession("codehl-line-source", source, codec)
        let before = editing.snapshot(); let raw = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let old = (raw.payload as FencePayload).getOrThrow()
        @Expect(old.language, "toy"); @Expect(old.highlightLines, "2"); @Expect(old.i18nLines, "1:en,2:zh")
        let tokenizer = GrammarTokenizer(Grammar("Toy", "source.toy", [GrammarPattern(name: "keyword.toy", matchPattern: "first|second")],
            HashMap<String, GrammarPattern>()), ["toy"])
        let cache = fencedCodeInitialTokenLines(old.view, tokenizer, "toy-v1")
        @Expect(cache.count, 2); @Expect(cache.line(0).text, "first 中文"); @Expect(cache.line(1).text, "second")
        let (a, b) = fencedCodeLineAnchors(old.view, cache, 0).getOrThrow()
        let first = source.indexOf("first 中文").getOrThrow()
        @Expect(editing.source.resolve(a, 0).getOrThrow(), first)
        @Expect(editing.source.resolve(b, 0).getOrThrow(), first + "first 中文".size)
        let tail = cache.line(1); let at = source.indexOf("中文").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "中文".size), "😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let current = ((after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).payload as FencePayload).getOrThrow()
        let change = after.patches[0].textSplices[0]
        let update = cache.spliceText(change.startByte, change.endByte, change.inserted)
        @Expect(update.tokenizeCalls, 1); @Expect(update.cache.line(0).text, "first 😀")
        @Expect(refEq(tail, update.cache.line(1)), true)
        let (nextStart, nextEnd) = fencedCodeLineAnchors(current.view, update.cache, 0).getOrThrow()
        @Expect(editing.source.resolve(nextStart, 1).getOrThrow(), first)
        @Expect(editing.source.resolve(nextEnd, 1).getOrThrow(), first + "first 😀".size)
        @Expect(cache.line(0).text, "first 中文")
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(source).html())
        let expected = source[..at] + "😀" + source[at + "中文".size..]
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func groupViewsAndLocalRulesUseOriginalHeaderGrammarWithoutJoiningContent() {
        let config = FencedCodeBlockConfig(enableGroup: true, enableCodehl: false, enableMermaid: false)
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: config))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec)
        let text = "```toy {2,5} [2:en,5:zh]\r\n///// a.toy [toy]\r\nfirst\r\n///// literal\\\r\n///// b.txt [text]\r\nsecond\r\n```"
        let editing = app.createEditingSession("codehl-group-source", text, codec)
        let snapshot = editing.snapshot(); let payload = ((snapshot.tree.root as RawSyntaxNode).getOrThrow().childAt(0).payload as FencePayload).getOrThrow()
        let groups = fencedCodeInitialLineGroups(payload).getOrThrow()
        let actual = (snapshot.tree.materializeLegacy().children[0] as FencedCodeBlockNode).getOrThrow().fileGroups
        @Expect(groups.size, 2); @Expect(groups.size, actual.size)
        for (i in 0..groups.size) {
            @Expect(groups[i].filename, actual[i].filename); @Expect(groups[i].language, actual[i].language)
            @Expect(groups[i].highlightLines, actual[i].highlightLines); @Expect(groups[i].i18nLines, actual[i].i18nLines)
            @Expect(groups[i].view.sliceBytes(0, groups[i].view.byteLength), actual[i].content)
        }
        @Expect(groups[0].lineCount, 2); @Expect(groups[0].view.sliceBytes(0, groups[0].view.byteLength), "first\n///// literal\\")
        @Expect(groups[0].highlightLines, "1"); @Expect(groups[1].highlightLines, "1")
        @Expect(groups[0].i18nLines, "1:en"); @Expect(groups[1].i18nLines, "1:zh")
        @Expect(FencedCodeBlockParsingUtils.fileGroupHeader("///// a [toy]", "markdown").isNone(), true)
        @Expect(FencedCodeBlockParsingUtils.fileGroupHeader("///// literal\\", "toy").isNone(), true)
        snapshot.release(); editing.close()
    }

}
