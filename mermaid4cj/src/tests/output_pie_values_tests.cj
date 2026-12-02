package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*

@Test
@Tag[MermaidOutputPieValues]
class MermaidOutputPieValueTests {
    @TestCase
    func nonFiniteDbValueKeepsItsWarningAndUsesTheStaticFallbackCircle() {
        let huge = "1000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
        let source = "pie\n\"Huge\":" + huge + "\n"
        let renderer = MermaidRenderer()
        let parsed = renderer.parsePie(source)
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.slices[0].value.isInf(), true)
        @Expect(parsed.diagram.slices[0].valueSpan.isSome(), true)
        let config = MermaidConfig();
        config.suppressErrorRendering = true
        let result = renderer.renderSvg(source, options: MermaidRenderOptions(config: config, errorSvg: false))
        @Expect(match (result.kind) { case DiagramKind.Pie => true; case _ => false }, true)
        @Expect(result.supported, true)
        @Expect(result.svg.contains("Unsupported Mermaid value"), false)
        @Expect(result.svg.contains("<circle"), true)
        var count: Int64 = 0
        for (message in result.diagnostics) {
            if (message.startsWith("warning pie.value.non-finite")) {
                count++
            }
            @Expect(message.contains("syntax.body"), false)
            @Expect(message.contains("render.exception"), false)
        }
        @Expect(count, 1)
        let repaired = renderer.renderSvg("pie\n\"Huge\":1\n")
        @Expect(repaired.supported, true)
        for (message in repaired.diagnostics) {
            @Expect(message.contains("pie.value.non-finite"), false)
        }
    }
    @TestCase
    func finiteValuesAreNotRejectedBecauseTheirTotalOverflows() {
        let finite = "100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000"
        let renderer = MermaidRenderer()
        let parsed = renderer.parsePie("pie\n\"A\":" + finite + "\n\"B\":" + finite + "\n")
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.slices[0].value.isInf(), false)
        @Expect(parsed.diagram.slices[1].value.isInf(), false)
        @Expect((parsed.diagram.slices[0].value + parsed.diagram.slices[1].value).isInf(), true)
        let result = renderer.renderPieSvg(parsed)
        for (message in result.diagnostics) {
            @Expect(message.contains("pie.value.non-finite"), false)
        }
        @Expect(result.svg.contains("Unsupported Mermaid value"), false)
        // Preserve the actual reference sum-overflow rule: no visible shares,
        // with a nondegenerate empty circle and the original legend entries.
        @Expect(result.supported, true)
        @Expect(result.svg.contains("<circle"), true)
    }
}
