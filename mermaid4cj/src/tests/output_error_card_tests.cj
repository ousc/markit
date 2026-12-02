package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.MermaidRenderOptions
import mermaid4cj.svg.{ErrorSvgWriter, SvgEscaper}
import std.convert.*

@Test
@Tag[MermaidErrorCard]
class MermaidErrorCardTests {
    @TestCase
    func longLiteralDiagnosticsGrowCardAndRespectUsableWidth() {
        let message = "error flow.syntax: Unexpected token or incomplete flowchart statement. " +
            "The entire diagnostic must remain visible. 不省略诊断文字。 " +
            "A_very_long_unbroken_token_with_all_original_letters_ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        for (width in [320.0, 128.0]) {
            let svg = ErrorSvgWriter().write("Mermaid parse error", message, MermaidRenderOptions(availableWidth: Some(width)))
            @Expect(svg.contains("<desc>" + SvgEscaper.text(message) + "</desc>"), true)
            @Expect(svg.contains("data-width-overflow"), false)
            let at = svg.indexOf("viewBox=\"0 0 ").getOrThrow() + 13
            let end = svg.indexOf("\"", at).getOrThrow()
            let dimensions = svg[at..end].split(" ")
            @Expect(Float64.parse(dimensions[0]) <= width + 0.00001, true)
            @Expect(Float64.parse(dimensions[1]) > 120.0, true)
        }
    }
    @TestCase
    func diagnosticTextKeepsLiteralEntitiesTagsAndAccessibleErrorTitle() {
        let message = "literal &amp; <script>visible text</script> #59; 中文😀"
        let svg = ErrorSvgWriter().write("Mermaid parse error", message, MermaidRenderOptions())
        @Expect(svg.contains("<title>Mermaid parse error</title>"), true)
        @Expect(svg.contains("<desc>" + SvgEscaper.text(message) + "</desc>"), true)
        @Expect(svg.contains("<script>"), false)
        @Expect(svg.contains("foreignObject"), false)
    }
}
