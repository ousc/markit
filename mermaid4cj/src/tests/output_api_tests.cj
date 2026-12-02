package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor
import mermaid4cj.MermaidRenderer

@Test
class MermaidOutputApiTests {
    @TestCase
    func styleFactsRetainOriginalOrderSpanAndDefensiveFacetValues() {
        let rule = MermaidStyleRule(".author", "fill:#123456", MermaidSourceSpan(8, 20), 3)
        @Expect(rule.order, 3)
        @Expect(rule.span.startByte, 8)
        let attributes = HashMap<String, String>(); attributes["role"] = "img"
        let names = ["author"]
        let element = MermaidStyleElement("rect", id: "n1", classes: names, attributes: attributes)
        attributes["role"] = "link"; names[0] = "changed"
        let exposed = element.attributes; exposed["role"] = "other"
        @Expect(element.tag, "rect")
        @Expect(element.attributes["role"], "img")
        @Expect(element.classes[0], "author")
    }





    @TestCase
    func labelMeasurementMessagesRemainTypedWarningsAtOriginalSpan() {
        let parsed = MermaidLabelParser.parse("longtext", MermaidLabelProfile(MermaidLabelSyntax.Plain), font: MermaidFontStyle(family: "UnknownExample"))
        let measured = MermaidLabelLayout.measure(parsed)
        let warnings = mermaidLabelWarnings(parsed, measured, MermaidSourceSpan(24, 32))
        @Expect(warnings.size, 1)
        @Expect(warnings[0].code, "label.measure")
        @Expect(warnings[0].span.startByte, 24)
        @Expect(match (warnings[0].severity) { case MermaidDiagnosticSeverity.Warning => true; case _ => false }, true)
    }
    @TestCase
    func computedStyleLengthsUseSharedFactsAndKeepFontBeforeMeasure() {
        let properties = HashMap<String, String>(); properties["padding"] = "calc(1em + 2px)"
        let style = MermaidComputedStyle(MermaidFontStyle(size: 20.0), properties)
        @Expect(style.length("padding", parentFontSize: style.font.size), Some(22.0))
        properties["padding"] = "0px"
        @Expect(style.length("padding", parentFontSize: style.font.size), Some(22.0))
    }
}
