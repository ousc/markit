package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.svg.MermaidSvgText

@Test
class MermaidOutputLinkTests {
    @TestCase
    func semanticUrisPreserveValidTargetsWithoutAnotherEntityDecode() {
        for (value in ["", "#section", "../chapter.html#label", "docs/中文.html", "HTTPS://example.org/a?b=1&amp;c=2", "mailto:user@example.org"]) {
            @Expect(mermaidSafeHref(value), Some(value))
        }
    }
    @TestCase
    func activeSchemesControlsAndProtocolRelativeVariantsAreRejected() {
        for (value in ["javascript:alert(1)", "data:text/html,test", "file:///tmp/a", "custom:run", "//example.org", "\\\\example.org", "/\\example.org", " https://example.org", "java\tscript:run", "https://example.org/a\n"]) {
            @Expect(mermaidSafeHref(value).isNone(), true)
        }
    }
    @TestCase
    func parserAndSvgDelegateToTheSamePolicyAfterTheirOwnSemanticProjection() {
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Plain)
        let parsed = MermaidLabelParser.parse("<a href='https://example.org/?a=1&amp;b=2'>link</a>", profile)
        @Expect(parsed.runs[0].href, Some("https://example.org/?a=1&b=2"))
        let blocked = MermaidLabelParser.parse("<a href='javascript:run()'>visible label</a>", profile)
        @Expect(blocked.plainText(), "visible label")
        @Expect(blocked.runs[0].href.isNone(), true)
        let manual = MermaidParsedLabel("visible label", [MermaidLabelRun("visible label", MermaidFontStyle(), href: Some("/\\example.org"))])
        let svg = MermaidSvgText.standalone(MermaidLabelLayout.measure(manual))
        @Expect(svg.contains("<a href"), false)
        @Expect(svg.contains("visible"), true)
    }
}
