package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.{MermaidHtmlOptions, MermaidRenderer}

@Test
class MermaidSwimlaneTests {
    @TestCase
    func renderSwimlaneWithAnImplicitBand() {
        let result = MermaidRenderer().renderMarkitHtml("swimlane-beta LR;A-->B;",
            options: MermaidHtmlOptions(idPrefix: "lane"))
        @Expect(result.supported, true)
        @Expect(result.html.contains("aria-roledescription=\"swimlane\""), true)
        @Expect(result.html.contains("viewBox=\"0 0 242 112\""), true)
        @Expect(result.html.contains("data-id=\"__swimlane_default__\""), true)
        @Expect(result.html.contains("width=\"34\" height=\"96\""), true)
    }
}
