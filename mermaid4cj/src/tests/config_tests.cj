package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
@Tag[MermaidSourceConfig]
class MermaidSourceConfigTests {
    @TestCase
    func blockFlowAnchorsAndLiteralMergeKey() {
        let source = "---\nbase: &palette {primaryColor: '#123456', fontSize: 20}\nconfig:\n  themeVariables: *palette\n  flowchart: {nodeSpacing: 80, rankSpacing: 90}\n  <<: *palette\n---\nflowchart LR\nA-->B"
        let value = MermaidSourcePreprocessor().prepare(source)
        @Expect(value.hasErrors(), false)
        @Expect(value.config.flowchart.nodeSpacing, Some(80))
        @Expect(value.config.flowchart.rankSpacing, Some(90))
        @Expect(value.config.themeVariables.getOrThrow().size, 2)
        @Expect(value.body.startsWith("flowchart LR"), true)
        @Expect(value.diagnostics.size, 1)
        @Expect(value.diagnostics[0].code, "config.unknown")
        @Expect(value.original, source)
    }
    @TestCase
    func literalFoldedAndQuotedScalars() {
        let source = "---\ntitle: >-\n  two\n  lines\nconfig:\n  fontFamily: 'A''rial'\n  themeCSS: |\n    .node { fill: red; }\n    .edge { stroke: blue; }\n---\npie\n\"A\": 1"
        let value = MermaidSourcePreprocessor().prepare(source)
        @Expect(value.hasErrors(), false)
        @Expect(value.metadata.title, Some("two lines"))
        @Expect(value.config.fontFamily, Some("A'rial"))
        @Expect(value.config.themeCSS, Some(".node { fill: red; }\n.edge { stroke: blue; }\n"))
    }
    @TestCase
    func sourcePrecedenceSecureAndSameLayerAppearance() {
        let host = MermaidConfig(); host.flowchart.nodeSpacing = Some(70); host.maxEdges = Some(20); host.theme = Some("dark")
        let source = "---\nconfig:\n  theme: forest\n  flowchart: {theme: neutral, nodeSpacing: 80}\n---\n%%{init: {\"theme\":\"base\",\"flowchart\":{\"nodeSpacing\":90},\"maxEdges\":999}}%%\n%%{wrap}%%\nflowchart LR\nA-->B"
        let value = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: host, nowMillis: Some(1234), timeZone: Some("UTC")))
        @Expect(value.hasErrors(), false)
        @Expect(value.config.flowchart.nodeSpacing, Some(90))
        @Expect(value.config.flowchart.theme, Some("base"))
        @Expect(value.config.maxEdges, Some(20))
        @Expect(value.config.wrap, Some(true))
        @Expect(value.nowMillis, 1234)
        @Expect(value.timeZone, "UTC")
        @Expect(value.diagnostics[0].code, "config.secure")
    }
    @TestCase
    func bomCrlfAndDeletedDirectiveMapping() {
        let source = "\u{FEFF}%%{wrap}%%\r\npie\r\n\"A\":1\r\n"
        let value = MermaidSourcePreprocessor().prepare(source)
        @Expect(value.body, "\npie\n\"A\":1\n")
        let newline = value.originalSpan(0, 1)
        @Expect(newline.startByte, 13); @Expect(newline.endByte, 15)
        let name = value.originalSpan(1, 4)
        @Expect(name.startByte, 15); @Expect(name.endByte, 18)
        @Expect(value.originalPoint(value.body.size), source.size)
        let finalNewline = value.originalSpan(value.body.size - 1, value.body.size)
        @Expect(finalNewline.endByte - finalNewline.startByte, 2)
    }
    @TestCase
    func jsonSchemaBooleansDatesAndScalarBoundaries() {
        let value = MermaidSourcePreprocessor().prepare("---\nconfig:\n  fontFamily: yes\n  deterministicIDSeed: 2024-01-01\n  flowchart: {nodeSpacing: 0x10}\n  pie: {donutHole: 0.91}\n---\npie\n\"A\":1")
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("yes"))
        @Expect(value.config.deterministicIDSeed, Some("2024-01-01"))
        @Expect(value.config.flowchart.nodeSpacing, Some(16))
        @Expect(value.config.pie.donutHole, Some(0.0))
        @Expect(value.diagnostics[0].code, "config.value")
    }
    @TestCase
    func invalidYamlAndAliasCycleAreBounded() {
        let duplicate = MermaidSourcePreprocessor().prepare("---\nconfig: {fontSize: 12, fontSize: 13}\n---\npie\n\"A\":1")
        @Expect(duplicate.hasErrors(), true)
        @Expect(duplicate.diagnostics[0].code, "source.yaml")
        let unknownTag = MermaidSourcePreprocessor().prepare("---\nconfig: !custom {fontSize: 12}\n---\npie\n\"A\":1")
        @Expect(unknownTag.hasErrors(), true)
        let cycle = MermaidSourcePreprocessor().prepare("---\nconfig: &self {flowchart: *self}\n---\nflowchart LR\nA-->B")
        @Expect(cycle.hasErrors(), false)
        @Expect(cycle.diagnostics[0].code, "config.alias-cycle")
    }
    @TestCase
    func snapshotsDoNotExposeCachedMutableCollections() {
        let variables = HashMap<String, MermaidThemeValue>(); variables["primaryColor"] = MermaidThemeValue.Text("red")
        let config = MermaidConfig(); config.themeVariables = Some(variables)
        let options = MermaidParseOptions(config: config)
        variables["primaryColor"] = MermaidThemeValue.Text("blue"); config.flowchart.nodeSpacing = Some(999)
        let context = MermaidSourcePreprocessor().prepare("pie\n\"A\":1", options: options)
        let first = context.config; first.flowchart.nodeSpacing = Some(888); first.themeVariables.getOrThrow()["x"] = MermaidThemeValue.Flag(true)
        @Expect(context.config.themeVariables.getOrThrow().size, 1)
        @Expect(context.config.flowchart.nodeSpacing, Some(50))
    }
    @TestCase
    func cssVariableClosureMediaScopesAndColorIdentity() {
        let a = MermaidConfig(); let b = MermaidConfig()
        a.themeCSS = Some(".node { --scale:20px; font-size:var(--scale); fill:red }")
        b.themeCSS = Some(".node { --scale:30px; font-size:var(--scale); fill:red }")
        @Expect(a.geometryIdentity() == b.geometryIdentity(), false)
        b.themeCSS = Some(".node { --scale:20px; font-size:var(--scale); fill:blue }")
        @Expect(a.geometryIdentity(), b.geometryIdentity())
        @Expect(a.paintIdentity() == b.paintIdentity(), false)
        a.themeCSS = Some("@media(min-width:400px){.a{fill:red}.b{font-size:20px}}")
        b.themeCSS = Some("@media(min-width:500px){.a{fill:red}.b{font-size:20px}}")
        @Expect(a.geometryIdentity() == b.geometryIdentity(), false)
        a.themeCSS = Some(".node { --a:var(--b); --b:20px; font-size:var(--a) }")
        b.themeCSS = Some(".node { --a:var(--b); --b:30px; font-size:var(--a) }")
        @Expect(a.geometryIdentity() == b.geometryIdentity(), false)
    }
}
