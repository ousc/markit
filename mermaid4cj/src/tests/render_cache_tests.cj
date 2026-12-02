package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*

private class CacheRevision { var value: Int64 = 1; var checks: Int64 = 0 }
private class RevisionMeasurer <: MermaidTextMeasurer {
    let tracked: Bool
    var scale: Float64 = 8.0
    var revision: Int64 = 1
    RevisionMeasurer(tracked: Bool) { this.tracked = tracked }
    public func cacheIdentity(): ?String { return if (tracked) { Some("test-measure:${revision}") } else { None } }
    public func measureText(text: String): Float64 { return Float64(text.size) * scale }
    public func countLines(_: String): Int64 { return 1 }
}
@Test
@Tag[IncrementalMermaidRenderCache]
class MermaidRenderCacheTests {
    @TestCase
    func cssFlowchartSharesOneParseAndLayoutAndKeepsSvgPrefixesIsolated() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "---\nconfig: {arrowMarkerAbsolute: true}\n---\nflowchart LR\nA[unit-a stays visible]-->B[中]"
        let options = MermaidHtmlOptions(idPrefix: "unit-a", includeSource: true)
        let first = renderer.renderMarkitHtml(source, options: options)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.layoutCalls, 1); @Expect(cache.stats.writerCalls, 1)
        let old = first.html
        @Expect(renderer.renderMarkitHtml(source, options: options).html, old)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.layoutCalls, 1); @Expect(cache.stats.writerCalls, 1)
        let second = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(idPrefix: "unit-b", includeSource: true))
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.layoutCalls, 1); @Expect(cache.stats.writerCalls, 2)
        @Expect(first.html.contains("id=\"unit-a-css_flowchart-v2-pointEnd\""), true)
        @Expect(first.html.contains("url(#unit-a-css_flowchart-v2-pointEnd)"), true)
        @Expect(second.html.contains("id=\"unit-b-css_flowchart-v2-pointEnd\""), true)
        @Expect(second.html.contains("unit-a-css"), false)
        @Expect(second.html.contains("unit-a stays visible"), true)
        @Expect(second.html.contains("url(#unit-b-css_flowchart-v2-pointEnd)"), true)
        let parsed = renderer.parseFlowchart(source)
        let full = renderer.renderFlowchartSvg(parsed, options: MermaidRenderOptions(idPrefix: "unit-b-css").withCssVariables(true))
        @Expect(second.html.contains(full.svg), true); @Expect(first.html, old)
    }
    @TestCase
    func sequenceHtmlUsesTheActualSingleParsedModelAndClonesDiagnostics() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "sequenceDiagram\nA->>B: hello"
        let first = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions())
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 1)
        @Expect(renderer.renderMarkitHtml(source, options: MermaidHtmlOptions()).html, first.html)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 1)
        renderer.renderMarkitHtml("sequenceDiagram\nA->>B: changed", options: MermaidHtmlOptions())
        @Expect(cache.stats.parseCalls, 2); @Expect(cache.stats.writerCalls, 2)
        let bad = renderer.renderSvg("unrecognizedDiagram\nsection A")
        @Expect(bad.supported, false); bad.diagnostics[0] = "caller mutation"
        @Expect(renderer.renderSvg("unrecognizedDiagram\nsection A").diagnostics[0], "Unsupported Mermaid diagram kind")
        @Expect(cache.stats.parseCalls, 2)
        let errorHtml = renderer.renderMarkitHtml("unrecognizedDiagram\nsection B")
        errorHtml.diagnostics[0] = "caller HTML mutation"
        @Expect(renderer.renderMarkitHtml("unrecognizedDiagram\nsection B").diagnostics[0], "Unsupported Mermaid diagram kind")
    }
    @TestCase
    func unknownMeasurerNeverReusesStaleLayoutAndVersionedMeasurerInvalidatesExactly() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "flowchart LR\nA[long label]-->B[end]"
        let unknown = RevisionMeasurer(false)
        let first = renderer.renderSvg(source, options: MermaidRenderOptions(textMeasurer: unknown))
        unknown.scale = 21.0
        let second = renderer.renderSvg(source, options: MermaidRenderOptions(textMeasurer: unknown))
        @Expect(first.svg == second.svg, false)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.layoutCalls, 2); @Expect(cache.stats.writerCalls, 2)
        let known = RevisionMeasurer(true)
        renderer.renderSvg(source, options: MermaidRenderOptions(textMeasurer: known))
        renderer.renderSvg(source, options: MermaidRenderOptions(textMeasurer: known))
        @Expect(cache.stats.layoutCalls, 3); @Expect(cache.stats.writerCalls, 3)
        known.scale = 25.0; known.revision += 1
        renderer.renderSvg(source, options: MermaidRenderOptions(textMeasurer: known))
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.layoutCalls, 4); @Expect(cache.stats.writerCalls, 4)
    }
    @TestCase
    func lruAndByteQuotaBoundCachedContentAndCallerParseModelsStayIndependent() {
        let cache = MermaidRenderCache(maxEntries: 2); let renderer = MermaidRenderer(cache: cache)
        let a = "sequenceDiagram\nA->>B: A"; let b = "sequenceDiagram\nA->>B: B"
        renderer.renderSvg(a); renderer.renderSvg(b); let first = renderer.renderSvg(a)
        let independent = renderer.parseSequence(a)
        independent.diagram.participants.clear()
        @Expect(renderer.renderSvg(a).svg, first.svg)
        renderer.renderSvg("sequenceDiagram\nA->>B: C")
        @Expect(cache.stats.entries, 2); @Expect(cache.stats.parseCalls, 3)
        renderer.renderSvg(b); @Expect(cache.stats.parseCalls, 4)
        let tiny = MermaidRenderCache(maxBytes: 32)
        MermaidRenderer(cache: tiny).renderSvg(a)
        @Expect(tiny.stats.entries, 0); @Expect(tiny.stats.retainedBytes, 0)
    }
    @TestCase
    func cancelledOrObsoleteDiagramDoesNotPublishButContentCanBeReused() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "flowchart LR\nA-->B"; let options = MermaidHtmlOptions(idPrefix: "unit")
        @Expect(renderer.renderMarkitHtmlIfCurrent(source, options, { => false }).isNone(), true)
        @Expect(cache.stats.parseCalls, 0)
        let revision = CacheRevision()
        let old = renderer.renderMarkitHtmlIfCurrent(source, options, { =>
            revision.checks += 1
            if (revision.checks == 2) { revision.value = 2 }
            revision.value == 1
        })
        @Expect(old.isNone(), true); @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.layoutCalls, 1)
        let current = renderer.renderMarkitHtmlIfCurrent(source, options, { => revision.value == 2 })
        @Expect(current.isSome(), true); @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.writerCalls, 1)
    }
}
