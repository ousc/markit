package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*

@Test
@Tag[MermaidGanttBoundary]
class MermaidGanttOutputBoundaryTests {
    private func count(lines: Array<String>, token: String): Int64 {
        var result: Int64 = 0
        for (line in lines) { if (line.contains(token)) { result++ } }
        return result
    }
    @TestCase
    func irrelevantClockRefreshKeepsCallerTasksWithExplicitUtc() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nA:a,2024-01-01,1d\n"
        let parsed = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.usesRequestClock, false)
        parsed.diagram.tasks.add(GanttTask("MANUAL_KEEP", "", "manual", 0, 60, 99))
        let fresh = renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(timeZone: Some("UTC")))
        @Expect(fresh.supported, true); @Expect(mermaidTestSvgLabelText(fresh.svg).contains("MANUAL_KEEP"), true)
        @Expect(cache.stats.parseCalls, 0)
        let changed = renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(nowMillis: Some(86400000), timeZone: Some("UTC")))
        @Expect(changed.supported, true); @Expect(mermaidTestSvgLabelText(changed.svg).contains("MANUAL_KEEP"), true)
        @Expect(cache.stats.parseCalls, 0)
    }
    @TestCase
    func clockDependentScheduleRefreshesFromTheFreshRequestContext() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nClock:a,after missing,1d\n"
        let parsed = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(parsed.hasErrors(), false); @Expect(parsed.diagram.usesRequestClock, true)
        let fixed = renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(fixed.supported, true); @Expect(cache.stats.parseCalls, 0)
        renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(nowMillis: Some(86400000), timeZone: Some("UTC")))
        @Expect(cache.stats.parseCalls, 1)
        let current = renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(timeZone: Some("UTC")))
        @Expect(current.supported, true); @Expect(current.svg != fixed.svg, true)
        @Expect(cache.stats.parseCalls, 2)
        renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(timeZone: Some("UTC")))
        @Expect(cache.stats.parseCalls, 3)
    }
    @TestCase
    func aRealZoneDependencyReparsesIndependentlyOfClock() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nA:a,2024-01-01,1d\n"
        let parsed = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(parsed.diagram.usesRequestTimeZone, true)
        let utc = renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("Asia/Shanghai"))
        let shifted = renderer.renderGanttSvg(parsed, options: options)
        @Expect(shifted.supported, true); @Expect(cache.stats.parseCalls, 1)
        @Expect(shifted.svg != utc.svg, true)
        let control = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("Asia/Shanghai")))
        @Expect(shifted.svg, renderer.renderGanttSvg(control, options: options).svg)
        @Expect(cache.stats.parseCalls, 1)
    }
    @TestCase
    func typedBodyWarningsAndErrorsKeepCodeSeverityAndSpanWhenHostIsRepaired() {
        let renderer = MermaidRenderer()
        let invalid = MermaidConfig(); invalid.look = Some("invalid-look")
        let source = "gantt\nA:a,2024-01-01,1d\n"
        let parsed = renderer.parseGantt(source, options: MermaidParseOptions(config: invalid, nowMillis: Some(0), timeZone: Some("UTC")))
        let span = MermaidSourceSpan(1, 4)
        let warning = MermaidDiagnostic("gantt.test.body", "body message", span, MermaidDiagnosticSeverity.Warning)
        let error = MermaidDiagnostic("gantt.test.body", "body message", span, MermaidDiagnosticSeverity.Error)
        let repaired = MermaidConfig(); repaired.look = Some("classic")
        let options = MermaidRenderOptions(config: repaired, nowMillis: Some(0), timeZone: Some("UTC"))
        let valid = renderer.renderGanttSvg(GanttParseResult(parsed.diagram, context: Some(parsed.context), bodyDiagnostics: [warning]), options: options)
        @Expect(valid.supported, true); @Expect(valid.diagnostics.size, 1)
        @Expect(valid.diagnostics[0].startsWith("warning gantt.test.body"), true)
        @Expect(valid.diagnostics[0].contains("[bytes 1..4;"), true)
        let mixed = renderer.renderGanttSvg(GanttParseResult(parsed.diagram, context: Some(parsed.context), bodyDiagnostics: [warning, error]), options: options)
        @Expect(mixed.supported, false); @Expect(mixed.diagnostics.size, 2)
        @Expect(count(mixed.diagnostics, "syntax.body"), 0)
        @Expect(mixed.diagnostics[0].contains("[bytes 1..4;"), true)
        @Expect(mixed.diagnostics[1].contains("[bytes 1..4;"), true)
    }
    @TestCase
    func successfulInvalidDateAndDbMaterializationErrorKeepTheirDifferentLayers() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let unsigned = "gantt\ndateFormat x\nA : a,8640000000000001,1d\n"
        let signed = "gantt\ndateFormat x\nA : a,-8640000000000001,1d\n"
        let parseOptions = MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC"))
        let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
        let accepted = renderer.parseGantt(unsigned, options: parseOptions)
        @Expect(accepted.hasErrors(), false); @Expect(accepted.diagram.tasks[0].legacyStart.isNone(), true)
        let direct = renderer.renderGanttSvg(accepted, options: options)
        @Expect(direct.supported, false); @Expect(count(direct.diagnostics, "gantt.date.unrepresentable"), 1)
        @Expect(direct.diagnostics[0].startsWith("warning "), true)
        @Expect(count(direct.diagnostics, "syntax.body"), 0)
        let raw = renderer.renderSvg(unsigned, options: options); let writes = cache.stats.writerCalls
        let cached = renderer.renderSvg(unsigned, options: options)
        @Expect(raw.supported, false); @Expect(raw.svg, cached.svg)
        @Expect(cache.stats.writerCalls, writes)
        @Expect(count(cached.diagnostics, "gantt.date.unrepresentable"), 1)
        let rejected = renderer.parseGantt(signed, options: parseOptions)
        @Expect(rejected.hasErrors(), true)
        let failure = renderer.renderGanttSvg(rejected, options: options)
        @Expect(failure.supported, false); @Expect(count(failure.diagnostics, "gantt.date.invalid"), 1)
        @Expect(count(failure.diagnostics, "syntax.body"), 0)
    }
    @TestCase
    func bodyMetadataRemainsWireUntilTheExistingRootEnvelopeProjection() {
        let renderer = MermaidRenderer()
        let source = "gantt\ntitle #amp; &amp;amp; #35;\naccTitle: #amp; &amp;amp; #35;\naccDescr: #amp; &amp;amp; #35;\nA:a,2024-01-01,1d\n"
        let parsed = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.context.metadata.title.getOrThrow().contains("ﬂ°"), true)
        let result = renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(result.supported, true)
        // Root metadata only; visual title/label wire consumption belongs to18.
        @Expect(result.svg.contains("id=\"mmd-a11y-6d6d64-title\">&amp; &amp;amp;amp; #</title>"), true)
        @Expect(result.svg.contains("id=\"mmd-a11y-6d6d64-description\">&amp; &amp;amp;amp; #</desc>"), true)
    }
}
