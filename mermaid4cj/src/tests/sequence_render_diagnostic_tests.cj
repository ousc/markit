package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.MermaidRenderer
import mermaid4cj.core.*

@Test
class MermaidSequenceRenderDiagnosticTests {
    @TestCase
    func mixedBodySeveritiesRetainOriginalCodeAndSpanOnce() {
        let source = "sequenceDiagram\nA->>B: hello"
        let renderer = MermaidRenderer()
        let original = renderer.parseSequence(source)
        let at = source.indexOf("hello").getOrThrow()
        let span = MermaidSourceSpan(at, at + 5)
        let body = [MermaidDiagnostic("sequence.body-control", "same body message", span, MermaidDiagnosticSeverity.Warning),
            MermaidDiagnostic("sequence.body-control", "same body message", span, MermaidDiagnosticSeverity.Error)]
        let parsed = SequenceParseResult(original.diagram, context: Some(original.context), bodyDiagnostics: body)
        let result = renderer.renderSequenceSvg(parsed)
        @Expect(result.supported, false)
        @Expect(result.diagnostics.size, 2)
        var warnings: Int64 = 0; var errors: Int64 = 0
        for (message in result.diagnostics) {
            if (message.startsWith("warning sequence.body-control")) { warnings++ }
            if (message.startsWith("error sequence.body-control")) { errors++ }
            @Expect(message.contains("[bytes ${at}..${at + 5};"), true)
            @Expect(message.contains("syntax.body"), false)
        }
        @Expect(warnings, 1); @Expect(errors, 1)
    }
    @TestCase
    func successfulParsedRenderingKeepsTypedBodyWarningWithoutTurningItIntoAnError() {
        let source = "sequenceDiagram\nA->>B: hello"
        let renderer = MermaidRenderer()
        let original = renderer.parseSequence(source)
        let at = source.indexOf("hello").getOrThrow()
        let warning = MermaidDiagnostic("sequence.body-warning", "body warning", MermaidSourceSpan(at, at + 5), MermaidDiagnosticSeverity.Warning)
        let parsed = SequenceParseResult(original.diagram, context: Some(original.context), bodyDiagnostics: [warning])
        let result = renderer.renderSequenceSvg(parsed)
        @Expect(result.supported, true)
        @Expect(result.diagnostics.size, 1)
        @Expect(result.diagnostics[0].startsWith("warning sequence.body-warning"), true)
        @Expect(result.diagnostics[0].contains("[bytes ${at}..${at + 5};"), true)
        @Expect(result.svg.contains("hello"), true)
    }
}
