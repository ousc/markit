package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.MermaidRenderer
import mermaid4cj.core.*

@Test
@Tag[MermaidOutputFlowDiagnostics]
class MermaidFlowRenderDiagnosticTests {
    @TestCase
    func mixedBodySeveritiesRetainOriginalCodeAndSpanOnce() {
        let source = "flowchart LR\nA[hello]-->B"
        let renderer = MermaidRenderer()
        let original = renderer.parseFlowchart(source)
        let at = source.indexOf("hello").getOrThrow()
        let span = MermaidSourceSpan(at, at + 5)
        let body = [MermaidDiagnostic("flow.body-control", "same body message", span, MermaidDiagnosticSeverity.Warning),
            MermaidDiagnostic("flow.body-control", "same body message", span, MermaidDiagnosticSeverity.Error)]
        let parsed = FlowParseResult(original.diagram, context: Some(original.context), bodyDiagnostics: body)
        let result = renderer.renderFlowchartSvg(parsed)
        @Expect(result.supported, false)
        @Expect(result.diagnostics.size, 2)
        var warnings: Int64 = 0; var errors: Int64 = 0
        for (message in result.diagnostics) {
            if (message.startsWith("warning flow.body-control")) { warnings++ }
            if (message.startsWith("error flow.body-control")) { errors++ }
            @Expect(message.contains("[bytes ${at}..${at + 5};"), true)
            @Expect(message.contains("syntax.body"), false)
        }
        @Expect(warnings, 1); @Expect(errors, 1)
    }
    @TestCase
    func successfulParsedRenderingKeepsTypedBodyWarningWithoutTurningItIntoAnError() {
        let source = "flowchart LR\nA[hello]-->B"
        let renderer = MermaidRenderer()
        let original = renderer.parseFlowchart(source)
        let at = source.indexOf("hello").getOrThrow()
        let warning = MermaidDiagnostic("flow.body-warning", "body warning", MermaidSourceSpan(at, at + 5), MermaidDiagnosticSeverity.Warning)
        let parsed = FlowParseResult(original.diagram, context: Some(original.context), bodyDiagnostics: [warning])
        let result = renderer.renderFlowchartSvg(parsed)
        @Expect(result.supported, true)
        @Expect(result.diagnostics.size, 1)
        @Expect(result.diagnostics[0].startsWith("warning flow.body-warning"), true)
        @Expect(result.diagnostics[0].contains("[bytes ${at}..${at + 5};"), true)
        @Expect(result.svg.contains("hello"), true)
    }
}
