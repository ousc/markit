package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*

@Test
@Tag[MermaidBodyParsed]
class MermaidBodyParsedOutputTests {
    private func count(lines: Array<String>, token: String): Int64 {
        var result: Int64 = 0
        for (line in lines) { if (line.contains(token)) { result++ } }
        return result
    }
    @TestCase
    func onlySkippedGrammarReparsesWhenHostPreparationIsRepaired() {
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "flowchart LR\nAlpha-->Beta\n"
            let bad = renderer.parseFlowchart(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
            @Expect(bad.hasErrors(), true); @Expect(bad.bodyParsed, false)
            let good = renderer.parseFlowchart(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            @Expect(good.bodyParsed, true)
            let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
            let actual = renderer.renderFlowchartSvg(bad, options: options)
            @Expect(actual.supported, true); @Expect(actual.svg.contains("Alpha"), true)
            @Expect(actual.svg, renderer.renderFlowchartSvg(good, options: options).svg)
            @Expect(actual.diagnostics.isEmpty(), true); @Expect(cache.stats.parseCalls, 1)
            // Rebinding a skipped result does not fabricate a successful grammar attempt.
            let rebound = bad.rebind(good.context)
            @Expect(rebound.bodyParsed, false); @Expect(rebound.context.hasErrors(), false)
            @Expect(renderer.renderFlowchartSvg(rebound, options: options).svg, actual.svg)
            @Expect(cache.stats.parseCalls, 2)
        }
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "sequenceDiagram\nAlpha->>Beta: Hello\n"
            let bad = renderer.parseSequence(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
            @Expect(bad.hasErrors(), true); @Expect(bad.bodyParsed, false)
            let good = renderer.parseSequence(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            @Expect(good.bodyParsed, true)
            let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
            let actual = renderer.renderSequenceSvg(bad, options: options)
            @Expect(actual.supported, true); @Expect(actual.svg.contains("Alpha"), true)
            @Expect(actual.svg, renderer.renderSequenceSvg(good, options: options).svg)
            @Expect(actual.diagnostics.isEmpty(), true); @Expect(cache.stats.parseCalls, 1)
            // Rebinding a skipped result does not fabricate a successful grammar attempt.
            let rebound = bad.rebind(good.context)
            @Expect(rebound.bodyParsed, false); @Expect(rebound.context.hasErrors(), false)
            @Expect(renderer.renderSequenceSvg(rebound, options: options).svg, actual.svg)
            @Expect(cache.stats.parseCalls, 2)
        }
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nAlpha:a,2024-01-01,1d\n"
            let bad = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
            @Expect(bad.hasErrors(), true); @Expect(bad.bodyParsed, false)
            let good = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            @Expect(good.bodyParsed, true)
            let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
            let actual = renderer.renderGanttSvg(bad, options: options)
            @Expect(actual.supported, true); @Expect(mermaidTestSvgLabelText(actual.svg).contains("Alpha"), true)
            @Expect(actual.svg, renderer.renderGanttSvg(good, options: options).svg)
            @Expect(actual.diagnostics.isEmpty(), true); @Expect(cache.stats.parseCalls, 1)
            // Rebinding a skipped result does not fabricate a successful grammar attempt.
            let rebound = bad.rebind(good.context)
            @Expect(rebound.bodyParsed, false); @Expect(rebound.context.hasErrors(), false)
            @Expect(renderer.renderGanttSvg(rebound, options: options).svg, actual.svg)
            @Expect(cache.stats.parseCalls, 2)
        }
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "pie\n\"Alpha\": 1\n\"Beta\": 2\n"
            let bad = renderer.parsePie(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
            @Expect(bad.hasErrors(), true); @Expect(bad.bodyParsed, false)
            let good = renderer.parsePie(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            @Expect(good.bodyParsed, true)
            let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
            let actual = renderer.renderPieSvg(bad, options: options)
            @Expect(actual.supported, true); @Expect(actual.svg.contains("Alpha"), true)
            @Expect(actual.svg, renderer.renderPieSvg(good, options: options).svg)
            @Expect(actual.diagnostics.isEmpty(), true); @Expect(cache.stats.parseCalls, 1)
            // Rebinding a skipped result does not fabricate a successful grammar attempt.
            let rebound = bad.rebind(good.context)
            @Expect(rebound.bodyParsed, false); @Expect(rebound.context.hasErrors(), false)
            @Expect(renderer.renderPieSvg(rebound, options: options).svg, actual.svg)
            @Expect(cache.stats.parseCalls, 2)
        }
    }
    @TestCase
    func manualBodyErrorsAndModelsAreNotReparsedFromOldHostDiagnostics() {
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "flowchart LR\nAlpha-->Beta\n"
            let bad = renderer.parseFlowchart(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
            let good = renderer.parseFlowchart(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            let body = MermaidDiagnostic("body.manual", "manual body failure", MermaidSourceSpan(1, 4), MermaidDiagnosticSeverity.Error)
            let warning = MermaidDiagnostic("body.manual.warning", "manual body warning", MermaidSourceSpan(4, 7), MermaidDiagnosticSeverity.Warning)
            let manual = FlowParseResult(good.diagram, context: Some(bad.context), bodyDiagnostics: [body, warning])
            @Expect(manual.bodyParsed, true)
            let actual = renderer.renderFlowchartSvg(manual, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            @Expect(actual.supported, false); @Expect(cache.stats.parseCalls, 0)
            @Expect(count(actual.diagnostics, "body.manual [bytes 1..4"), 1)
            @Expect(count(actual.diagnostics, "body.manual.warning [bytes 4..7"), 1)
            @Expect(count(actual.diagnostics, "source.time-zone"), 0)
            @Expect(count(actual.diagnostics, "syntax.body"), 0)
            @Expect(manual.diagram.nodes.size, good.diagram.nodes.size)
        }
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "sequenceDiagram\nAlpha->>Beta: Hello\n"
            let bad = renderer.parseSequence(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
            let good = renderer.parseSequence(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            let body = MermaidDiagnostic("body.manual", "manual body failure", MermaidSourceSpan(1, 4), MermaidDiagnosticSeverity.Error)
            let warning = MermaidDiagnostic("body.manual.warning", "manual body warning", MermaidSourceSpan(4, 7), MermaidDiagnosticSeverity.Warning)
            let manual = SequenceParseResult(good.diagram, context: Some(bad.context), bodyDiagnostics: [body, warning])
            @Expect(manual.bodyParsed, true)
            let actual = renderer.renderSequenceSvg(manual, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            @Expect(actual.supported, false); @Expect(cache.stats.parseCalls, 0)
            @Expect(count(actual.diagnostics, "body.manual [bytes 1..4"), 1)
            @Expect(count(actual.diagnostics, "body.manual.warning [bytes 4..7"), 1)
            @Expect(count(actual.diagnostics, "source.time-zone"), 0)
            @Expect(count(actual.diagnostics, "syntax.body"), 0)
            @Expect(manual.diagram.participants.size, good.diagram.participants.size)
        }
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nAlpha:a,2024-01-01,1d\n"
            let bad = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
            let good = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            let body = MermaidDiagnostic("body.manual", "manual body failure", MermaidSourceSpan(1, 4), MermaidDiagnosticSeverity.Error)
            let warning = MermaidDiagnostic("body.manual.warning", "manual body warning", MermaidSourceSpan(4, 7), MermaidDiagnosticSeverity.Warning)
            let manual = GanttParseResult(GanttDiagram(source, tasks: good.diagram.tasks), context: Some(bad.context), bodyDiagnostics: [body, warning])
            @Expect(manual.bodyParsed, true)
            let actual = renderer.renderGanttSvg(manual, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            @Expect(actual.supported, false); @Expect(cache.stats.parseCalls, 0)
            @Expect(count(actual.diagnostics, "body.manual [bytes 1..4"), 1)
            @Expect(count(actual.diagnostics, "body.manual.warning [bytes 4..7"), 1)
            @Expect(count(actual.diagnostics, "source.time-zone"), 0)
            @Expect(count(actual.diagnostics, "syntax.body"), 0)
            @Expect(manual.diagram.tasks.size, good.diagram.tasks.size)
        }
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "pie\n\"Alpha\": 1\n\"Beta\": 2\n"
            let bad = renderer.parsePie(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
            let good = renderer.parsePie(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            let body = MermaidDiagnostic("body.manual", "manual body failure", MermaidSourceSpan(1, 4), MermaidDiagnosticSeverity.Error)
            let warning = MermaidDiagnostic("body.manual.warning", "manual body warning", MermaidSourceSpan(4, 7), MermaidDiagnosticSeverity.Warning)
            let manual = PieParseResult(good.diagram, context: Some(bad.context), bodyDiagnostics: [body, warning])
            @Expect(manual.bodyParsed, true)
            let actual = renderer.renderPieSvg(manual, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            @Expect(actual.supported, false); @Expect(cache.stats.parseCalls, 0)
            @Expect(count(actual.diagnostics, "body.manual [bytes 1..4"), 1)
            @Expect(count(actual.diagnostics, "body.manual.warning [bytes 4..7"), 1)
            @Expect(count(actual.diagnostics, "source.time-zone"), 0)
            @Expect(count(actual.diagnostics, "syntax.body"), 0)
            @Expect(manual.diagram.slices.size, good.diagram.slices.size)
        }
    }
    @TestCase
    func validStaticNonGanttModelsKeepLegalZoneChangesWithoutGrammarWork() {
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "flowchart LR\nAlpha-->Beta\n"
            let good = renderer.parseFlowchart(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            let actual = renderer.renderFlowchartSvg(good, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("Asia/Shanghai")))
            @Expect(actual.supported, true); @Expect(actual.svg.contains("Alpha"), true)
            @Expect(cache.stats.parseCalls, 0); @Expect(good.bodyParsed, true)
        }
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "sequenceDiagram\nAlpha->>Beta: Hello\n"
            let good = renderer.parseSequence(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            let actual = renderer.renderSequenceSvg(good, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("Asia/Shanghai")))
            @Expect(actual.supported, true); @Expect(actual.svg.contains("Alpha"), true)
            @Expect(cache.stats.parseCalls, 0); @Expect(good.bodyParsed, true)
        }
        if (true) {
            let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
            let source = "pie\n\"Alpha\": 1\n\"Beta\": 2\n"
            let good = renderer.parsePie(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
            let actual = renderer.renderPieSvg(good, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("Asia/Shanghai")))
            @Expect(actual.supported, true); @Expect(actual.svg.contains("Alpha"), true)
            @Expect(cache.stats.parseCalls, 0); @Expect(good.bodyParsed, true)
        }
    }
    @TestCase
    func validGanttManualAppendAndIrrelevantClockKeepCallerOwnership() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nAlpha:a,2024-01-01,1d\n"
        let good = renderer.parseGantt(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        good.diagram.tasks.add(GanttTask("MANUAL_KEEP", "", "manual", 0, 60, 99))
        let actual = renderer.renderGanttSvg(good, options: MermaidRenderOptions(nowMillis: Some(86400000), timeZone: Some("UTC")))
        @Expect(actual.supported, true); @Expect(mermaidTestSvgLabelText(actual.svg).contains("MANUAL_KEEP"), true)
        @Expect(cache.stats.parseCalls, 0); @Expect(good.bodyParsed, true)
    }
    @TestCase
    func classSkippedGrammarRepairsAndUnrelatedZoneDoesNotReparse() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "classDiagram\nclass Alpha\nclass Beta\nAlpha-->Beta\n"
        let bad = renderer.parseClassDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
        @Expect(bad.bodyParsed, false)
        let good = renderer.parseClassDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
        let actual = renderer.renderClassSvg(bad, options: options)
        @Expect(actual.supported, true); @Expect(actual.svg.contains("Alpha"), true)
        @Expect(actual.svg, renderer.renderClassSvg(good, options: options).svg)
        @Expect(actual.diagnostics.isEmpty(), true); @Expect(cache.stats.parseCalls, 1)
        renderer.renderClassSvg(good, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("Asia/Shanghai")))
        @Expect(cache.stats.parseCalls, 1)
    }
    @TestCase
    func classManualTypedSeverityAndSourceSpanSurviveFreshHostRepair() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "classDiagram\nclass Alpha\n"
        let good = renderer.parseClassDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        let bad = renderer.parseClassDiagram(source, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("NoSuch/Zone")))
        let span = MermaidSourceSpan(1, 4)
        let error = MermaidDiagnostic("class.manual", "same body message", span, MermaidDiagnosticSeverity.Error)
        let warning = MermaidDiagnostic("class.manual", "same body message", span, MermaidDiagnosticSeverity.Warning)
        let manual = ClassParseResult(good.diagram, context: Some(bad.context), bodyDiagnostics: [error, warning])
        @Expect(manual.bodyParsed, true)
        let result = renderer.renderClassSvg(manual, options: MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(result.supported, false); @Expect(cache.stats.parseCalls, 0)
        @Expect(count(result.diagnostics, "error class.manual [bytes 1..4"), 1)
        @Expect(count(result.diagnostics, "warning class.manual [bytes 1..4"), 1)
        @Expect(count(result.diagnostics, "source.time-zone"), 0); @Expect(count(result.diagnostics, "syntax.body"), 0)
    }
    @TestCase
    func classCachedBodyWarningAndAttachedNoteEdgeLimitUseFreshRebind() {
        let renderer = MermaidRenderer(cache: MermaidRenderCache())
        let source = "classDiagram\nclass Alpha\nlink Alpha \"javascript:alert(1)\"\n"
        let options = MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
        let first = renderer.renderSvg(source, options: options)
        let cached = renderer.renderSvg(source, options: options)
        @Expect(first.supported, true); @Expect(cached.svg, first.svg)
        @Expect(count(first.diagnostics, "class.link.unsafe"), 1)
        @Expect(count(cached.diagnostics, "class.link.unsafe"), 1)
        let safe = renderer.renderSvg("classDiagram\nclass Alpha\nlink Alpha \"https://example.test\"\n", options: options)
        @Expect(count(safe.diagnostics, "class.link.unsafe"), 0)
        let noteSource = "classDiagram\nclass Alpha\nnote for Alpha \"attached\"\n"
        let parsed = renderer.parseClassDiagram(noteSource, options: MermaidParseOptions(nowMillis: Some(0), timeZone: Some("UTC")))
        @Expect(parsed.diagram.edgeCount, 1)
        let config = MermaidConfig(); config.maxEdges = Some(0)
        let limited = MermaidRenderOptions(config: config, nowMillis: Some(0), timeZone: Some("UTC"))
        let direct = renderer.renderClassSvg(parsed, options: limited)
        let raw = renderer.renderSvg(noteSource, options: limited)
        @Expect(direct.supported, false); @Expect(raw.supported, false)
        @Expect(count(direct.diagnostics, "source.max-edges"), 1)
        @Expect(count(raw.diagnostics, "source.max-edges"), 1)
    }
}
