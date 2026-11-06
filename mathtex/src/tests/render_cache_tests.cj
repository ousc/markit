package mathtex.tests

import std.unittest.*
import std.unittest.testmacro.*
import mathtex.core.{MathRenderer, MathRenderCache, MathRenderOptions, MathOutputMode}
import mathtex.parser.MathTex
import mathtex.html.HtmlMathWriter
import mathtex.typst.MathTypstWriter

private class MathRevision { var current: Int64 = 1; var checks: Int64 = 0 }

@Test
@Tag[IncrementalMathRenderCache]
class RenderCacheTests {
    @TestCase
    func htmlAndTypstShareActualParseAndRetainTargetOutputsAcrossRendererInstances() {
        let cache = MathRenderCache(); let renderer = MathRenderer(cache: cache)
        let tex = "\\frac{a}{b}+1"
        let html = renderer.renderHtmlAndMathMl(tex); let typst = MathRenderer(cache: cache).renderTypst(tex)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 2)
        let full = MathTex().parse(tex).expression
        @Expect(html.output, HtmlMathWriter().writeHtmlAndMathMl(full, "katex", "#cc0000"))
        @Expect(typst.output, MathTypstWriter().writeInline(full))
        @Expect(renderer.renderHtmlAndMathMl(tex).output, html.output)
        @Expect(renderer.renderTypst(tex).output, typst.output)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 2)
        let themed = renderer.renderHtmlAndMathMl(tex, options: MathRenderOptions(classPrefix: "custom"))
        @Expect(themed.output.contains("custom"), true)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 3)
        renderer.renderTypst(tex, options: MathRenderOptions(classPrefix: "ignored-by-typst"))
        @Expect(cache.stats.writerCalls, 3)
        renderer.renderTypst(tex, options: MathRenderOptions(displayMode: true))
        @Expect(cache.stats.parseCalls, 2); @Expect(cache.stats.writerCalls, 4)
    }
    @TestCase
    func unsupportedFallbackDiagnosticsAndThrowBehaviorRemainExactAfterCacheHit() {
        let cache = MathRenderCache(); let renderer = MathRenderer(cache: cache)
        let tex = "\\definitelyNotKatex"
        let first = renderer.renderHtml(tex)
        @Expect(first.supported, false); @Expect(first.diagnostics.size, 1)
        first.diagnostics[0] = "caller mutation"
        let again = renderer.renderHtml(tex)
        @Expect(again.diagnostics[0], "Unsupported TeX expression")
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 1)
        var threw = false
        try { renderer.renderHtml(tex, options: MathRenderOptions(throwOnError: true)) }
        catch (e: IllegalArgumentException) { threw = true; @Expect(e.message.contains("Unsupported TeX expression"), true) }
        @Expect(threw, true); @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 1)
        let red = renderer.renderHtml(tex, options: MathRenderOptions(errorColor: "#b00020"))
        @Expect(red.output.contains("#b00020"), true)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 2)
    }
    @TestCase
    func obsoleteOrCancelledResultsNeverPublishAndContentRemainsReusable() {
        let cache = MathRenderCache(); let renderer = MathRenderer(cache: cache)
        let revision = MathRevision()
        let absent = renderer.renderIfCurrent("x+41", MathOutputMode.Html, MathRenderOptions(), { => false })
        @Expect(absent.isNone(), true); @Expect(cache.stats.parseCalls, 0)
        let obsolete = renderer.renderIfCurrent("x+41", MathOutputMode.Html, MathRenderOptions(), { =>
            revision.checks += 1
            if (revision.checks == 2) { revision.current = 2 }
            revision.current == 1
        })
        @Expect(obsolete.isNone(), true); @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 1)
        let current = renderer.renderIfCurrent("x+41", MathOutputMode.Html, MathRenderOptions(), { => revision.current == 2 })
        @Expect(current.isSome(), true); @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 1)
        renderer.renderIfCurrent("x+42", MathOutputMode.Html, MathRenderOptions(), { => true })
        @Expect(cache.stats.parseCalls, 2); @Expect(cache.stats.writerCalls, 2)
    }
    @TestCase
    func quotaEvictsOldContentWithoutRetainingDocumentsOrChangingResults() {
        let cache = MathRenderCache(maxEntries: 2, maxBytes: 1048576); let renderer = MathRenderer(cache: cache)
        let first = renderer.renderTypst("a").output
        renderer.renderTypst("b"); renderer.renderTypst("a"); renderer.renderTypst("c")
        @Expect(cache.stats.entries, 2); @Expect(cache.stats.parseCalls, 3); @Expect(cache.stats.writerCalls, 3)
        @Expect(renderer.renderTypst("a").output, first)
        @Expect(cache.stats.parseCalls, 3)
        renderer.renderTypst("b")
        @Expect(cache.stats.entries, 2); @Expect(cache.stats.parseCalls, 4); @Expect(cache.stats.writerCalls, 4)
    }
}
