package mermaid4cj.tests

import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
@Tag[MermaidSourceConfig]
class MermaidColorLayerValidationTests {
    @TestCase
    func invalidFrontColorKeepsHostValueOriginAndRawScalarSpan() {
        let variables = HashMap<String, MermaidThemeValue>()
        variables["pie1"] = MermaidThemeValue.Text("red")
        let host = MermaidConfig(); host.themeVariables = Some(variables)
        for (raw in ["not-a-color", "url(javascript:bad)", "false", "99", "null"]) {
            let source = "---\nconfig: {themeVariables: {pie1: " + raw + "}}\n---\nflowchart LR\nA-->B"
            let context = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: host))
            @Expect(context.hasErrors(), false)
            let color = context.config.themeVariables.getOrThrow()["pie1"]
            @Expect((match (color) { case MermaidThemeValue.Text(text) => text == "red"; case _ => false }), true)
            let origin = context.declaration("themeVariables.pie1").getOrThrow()
            @Expect((match (origin.origin) { case MermaidConfigOrigin.Host => true; case _ => false }), true)
            @Expect(origin.span.isNone(), true)
            var warnings: Int64 = 0
            for (diagnostic in context.diagnostics) {
                if (diagnostic.code == "config.color") {
                    warnings++
                    @Expect((match (diagnostic.severity) { case MermaidDiagnosticSeverity.Warning => true; case _ => false }), true)
                    @Expect(source[diagnostic.span.startByte..diagnostic.span.endByte], raw)
                }
            }
            @Expect(warnings, 1)
        }
    }
    @TestCase
    func invalidHigherInitKeepsFrontAndEarlierInitPerKeyWithoutNewAuthorship() {
        let source = "---\nconfig: {themeVariables: {pie1: blue, pie2: green}}\n---\n%%{init:{\"themeVariables\":{\"pie2\":\"purple\"}}}%%\n%%{init:{\"themeVariables\":{\"pie1\":\"not-a-color\",\"pie2\":false}}}%%\nflowchart LR\nA-->B"
        let context = MermaidSourcePreprocessor().prepare(source)
        @Expect(context.hasErrors(), false)
        let variables = context.config.themeVariables.getOrThrow()
        @Expect((match (variables["pie1"]) { case MermaidThemeValue.Text(text) => text == "blue"; case _ => false }), true)
        @Expect((match (variables["pie2"]) { case MermaidThemeValue.Text(text) => text == "purple"; case _ => false }), true)
        let text = context.declaration("themeVariables.pie1").getOrThrow()
        let line = context.declaration("themeVariables.pie2").getOrThrow()
        @Expect((match (text.origin) { case MermaidConfigOrigin.Frontmatter => true; case _ => false }), true)
        @Expect((match (line.origin) { case MermaidConfigOrigin.Init(index) => index == 1; case _ => false }), true)
        @Expect(source[text.span.getOrThrow().startByte..text.span.getOrThrow().endByte], "blue")
        @Expect(source[line.span.getOrThrow().startByte..line.span.getOrThrow().endByte], "\"purple\"")
        var warnings: Int64 = 0
        for (diagnostic in context.diagnostics) {
            if (diagnostic.code == "config.color") {
                warnings++
                let raw = source[diagnostic.span.startByte..diagnostic.span.endByte]
                @Expect(raw == "\"not-a-color\"" || raw == "false", true)
            }
        }
        @Expect(warnings, 2)
    }
    @TestCase
    func deferredColorAndNonColorTypedFactsKeepOwnOriginsAndAliasWarningPointsToUse() {
        let variables = HashMap<String, MermaidThemeValue>()
        variables["pie1"] = MermaidThemeValue.Text("red")
        let host = MermaidConfig(); host.themeVariables = Some(variables)
        let source = "---\ninvalid: &bad not-a-color\nconfig: {themeVariables: {pie1: *bad, pie2: 'var(--ink)', fontSize: 19, darkMode: true, customFact: 7}}\n---\nflowchart LR\nA-->B"
        let context = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: host))
        @Expect(context.hasErrors(), false)
        let values = context.config.themeVariables.getOrThrow()
        @Expect((match (values["pie1"]) { case MermaidThemeValue.Text(text) => text == "red"; case _ => false }), true)
        @Expect((match (values["pie2"]) { case MermaidThemeValue.Text(text) => text == "var(--ink)"; case _ => false }), true)
        @Expect((match (values["fontSize"]) { case MermaidThemeValue.Number(number) => number == 19.0; case _ => false }), true)
        @Expect((match (values["darkMode"]) { case MermaidThemeValue.Flag(flag) => flag; case _ => false }), true)
        @Expect((match (values["customFact"]) { case MermaidThemeValue.Number(number) => number == 7.0; case _ => false }), true)
        @Expect((match (context.declaration("themeVariables.pie2").getOrThrow().origin) { case MermaidConfigOrigin.Frontmatter => true; case _ => false }), true)
        var warnings: Int64 = 0
        for (diagnostic in context.diagnostics) {
            if (diagnostic.code == "config.color") {
                warnings++
                @Expect(source[diagnostic.span.startByte..diagnostic.span.endByte], "*bad")
            }
        }
        @Expect(warnings, 1)
    }
}
