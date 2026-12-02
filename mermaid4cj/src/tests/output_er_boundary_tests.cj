package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*

@Test
@Tag[MermaidErOutputBoundary]
class MermaidErOutputBoundaryTests {
    private func count(lines: Array<String>, token: String): Int64 {
        var found: Int64 = 0
        for (line in lines) { if (line.contains(token)) { found++ } }
        return found
    }
    @TestCase
    func skippedErGrammarRepairsButValidZoneChangesKeepTheCallerModel() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "erDiagram\nAlpha ||--o{ Beta : owns\n"
        let bad = renderer.parseErDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
        let good = renderer.parseErDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(bad.bodyParsed, false); @Expect(good.bodyParsed, true)
        let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
        let repaired = renderer.renderErSvg(bad, options: options)
        @Expect(repaired.supported, true); @Expect(repaired.svg.contains("Alpha"), true)
        @Expect(repaired.svg, renderer.renderErSvg(good, options: options).svg)
        @Expect(repaired.diagnostics.isEmpty(), true); @Expect(cache.stats.parseCalls, 1)
        @Expect(bad.rebind(good.context).bodyParsed, false)
        good.diagram.entities.add(ErEntity("MANUAL_KEEP"))
        let retained = renderer.renderErSvg(good, options: MermaidRenderOptions(nowMillis: Some(1), timeZone: Some("Asia/Shanghai")))
        @Expect(retained.supported, true); @Expect(retained.svg.contains("MANUAL_KEEP"), true)
        @Expect(cache.stats.parseCalls, 1)
    }
    @TestCase
    func manualTypedErDiagnosticsKeepSeveritySpanAndFreshHostState() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "erDiagram\nAlpha ||--o{ Beta : owns\n"
        let good = renderer.parseErDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        let bad = renderer.parseErDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
        let span = MermaidSourceSpan(1, 4)
        let warning = MermaidDiagnostic("er.manual", "same body message", span, MermaidDiagnosticSeverity.Warning)
        let error = MermaidDiagnostic("er.manual", "same body message", span, MermaidDiagnosticSeverity.Error)
        let manual = ErParseResult(good.diagram, context: Some(bad.context), bodyDiagnostics: [warning, error])
        @Expect(manual.bodyParsed, true)
        let result = renderer.renderErSvg(manual, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(result.supported, false); @Expect(cache.stats.parseCalls, 0)
        @Expect(count(result.diagnostics, "warning er.manual [bytes 1..4"), 1)
        @Expect(count(result.diagnostics, "error er.manual [bytes 1..4"), 1)
        @Expect(count(result.diagnostics, "source.time-zone"), 0); @Expect(count(result.diagnostics, "syntax.body"), 0)
        let accepted = ErParseResult(good.diagram, context: Some(bad.context), bodyDiagnostics: [warning])
        let visible = renderer.renderErSvg(accepted, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(visible.supported, true); @Expect(visible.svg.contains("Alpha"), true)
        @Expect(count(visible.diagnostics, "warning er.manual [bytes 1..4"), 1)
        @Expect(count(visible.diagnostics, "source.time-zone"), 0)
        @Expect(cache.stats.parseCalls, 0)
    }
    @TestCase
    func rawCachedErAndDirectEdgeLimitUseTheCurrentContext() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "erDiagram\nAlpha ||--o{ Beta : owns\n"
        let badOptions = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone"))
        @Expect(renderer.renderSvg(source, options: badOptions).supported, false)
        let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
        let first = renderer.renderSvg(source, options: options)
        let cached = renderer.renderSvg(source, options: options)
        @Expect(first.supported, true); @Expect(cached.svg, first.svg)
        @Expect(count(first.diagnostics, "source.time-zone"), 0)
        @Expect(count(cached.diagnostics, "source.time-zone"), 0)
        let parsed = renderer.parseErDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        let config = MermaidConfig(); config.maxEdges = Some(0)
        let limited = MermaidRenderOptions(config: config, nowMillis: Some(0), timeZone: Some("UTC"))
        let direct = renderer.renderErSvg(parsed, options: limited)
        let raw = renderer.renderSvg(source, options: limited)
        @Expect(direct.supported, false); @Expect(raw.supported, false)
        @Expect(count(direct.diagnostics, "source.max-edges"), 1)
        @Expect(count(raw.diagnostics, "source.max-edges"), 1)
        @Expect(count(direct.diagnostics, "syntax.body"), 0)
    }
}
