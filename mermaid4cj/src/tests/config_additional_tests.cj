package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.{MermaidSourcePreprocessor, ClassDiagramParser}

@Test
@Tag[MermaidSourceConfig]
class MermaidAdditionalSourceConfigTests {
    @TestCase
    func appearanceDeepMapUnionAndProtectedSecure() {
        let host = MermaidConfig(); host.secure = Some([])
        let source = "---\nconfig:\n  themeVariables: {primaryColor: red, fontSize: 19}\n---\n%%{init:{\"themeVariables\":{\"primaryTextColor\":\"blue\"},\"secure\":[]}}%%\npie\n\"A\":1"
        let value = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: host))
        @Expect(value.hasErrors(), false)
        @Expect(value.config.themeVariables.getOrThrow().size, 3)
        @Expect(value.config.secure.getOrThrow().size, 6)
        @Expect(value.diagnostics[0].code, "config.secure")
    }
    @TestCase
    func wrapsAndLegacyInitConfigMatchOfficialOrdering() {
        let preprocessor = MermaidSourcePreprocessor()
        @Expect(preprocessor.prepare("%%{wrap}%%\n%%{init:{\"wrap\":false}}%%\nflowchart LR\nA-->B").config.wrap, Some(true))
        @Expect(preprocessor.prepare("%%{init:{\"wrap\":true}}%%\n%%{nowrap}%%\nflowchart LR\nA-->B").config.wrap, Some(true))
        @Expect(preprocessor.prepare("%%{init:{\"wrap\":true}}%%\n%%{nowrap}%%\n%%{nowrap}%%\nflowchart LR\nA-->B").config.wrap, Some(false))
        @Expect(preprocessor.prepare("%%{init:{\"config\":{\"nodeSpacing\":111}}}%%\nflowchart LR\nA-->B").config.flowchart.nodeSpacing, Some(111))
        @Expect(preprocessor.prepare("---\ndisplayMode: compact\nconfig: {gantt: {displayMode: \"\"}}\n---\ngantt\nTask :a,2024-01-01,1d").config.gantt.displayMode, Some("compact"))
    }
    @TestCase
    func mindmapAccessibilityLookingTextRemainsAnAuthorNode() {
        let preprocessor = MermaidSourcePreprocessor()
        let mindmap = preprocessor.prepare("mindmap\n root\n  accTitle: Caption")
        @Expect(mindmap.body, "mindmap\n root\n  accTitle: Caption")
        @Expect((mindmap.metadata.accTitle).isNone(), true)
        let classSource = "classDiagram\naccTitle : Caption\nclass A"
        let classes = ClassDiagramParser().parse(classSource)
        @Expect(classes.hasErrors(), false)
        @Expect(classes.context.metadata.accTitle, Some("Caption"))
        @Expect(classes.context.original, classSource)
        @Expect(classes.context.body.contains("accTitle : Caption"), true)
        @Expect(classes.diagram.classes.size, 1)
        @Expect(classes.diagram.classes[0].id, "A")
        let flow = preprocessor.prepare("flowchart LR\naccDescriptor[\"{\"]-->B")
        @Expect(flow.body.contains("accDescriptor"), true)
    }
    @TestCase
    func tabIndentedFenceAndScalarFenceDoNotCorruptSourceSpans() {
        let source = "\t---\n\tconfig:\n\t  fontFamily: Arial\n\t  themeCSS: |-\n\t    .node {\n\t    ---\n\t    }\n\t---\npie\n\"A\":1"
        let value = MermaidSourcePreprocessor().prepare(source)
        @Expect(value.hasErrors(), false)
        @Expect(value.config.fontFamily, Some("Arial"))
        @Expect(value.config.themeCSS, Some(".node {\n---\n}"))
        @Expect(value.body, "pie\n\"A\":1")
        @Expect(value.originalPoint(0), source.indexOf("pie").getOrThrow())
    }
    @TestCase
    func hostInvalidValuesWarnAndRetainDefaults() {
        let host = MermaidConfig(); host.look = Some("invalid"); host.flowchart.nodeSpacing = Some(-1)
        let value = MermaidSourcePreprocessor().prepare("flowchart LR\nA-->B", options: MermaidParseOptions(config: host))
        @Expect(value.hasErrors(), false)
        @Expect((value.config.look).isNone(), true)
        @Expect(value.config.flowchart.nodeSpacing, Some(50))
        @Expect(value.diagnostics.size, 2)
    }
    @TestCase
    func sequenceFontGettersDeriveTypedStylesWithoutSourceFunctions() {
        let config = MermaidConfig.defaults()
        config.sequence.actorFontFamily = Some("Arial"); config.sequence.actorFontSize = Some(MermaidCssNumber.Text("1.5em")); config.sequence.actorFontWeight = Some(MermaidCssNumber.Text("bold"))
        config.sequence.noteFontSize = Some(MermaidCssNumber.Text("125%")); config.sequence.messageFontSize = Some(MermaidCssNumber.Number(12.5))
        @Expect(mermaidSequenceActorFont(config).getOrThrow().family, "Arial")
        @Expect(mermaidSequenceActorFont(config).getOrThrow().size, 24.0)
        @Expect(mermaidSequenceActorFont(config).getOrThrow().weight, 700)
        @Expect(mermaidSequenceNoteFont(config).getOrThrow().size, 20.0)
        @Expect(mermaidSequenceMessageFont(config).getOrThrow().size, 12.5)
        @Expect((mermaidCssLength("20%")).isNone(), true)
        @Expect(mermaidCssFontWeight(MermaidCssNumber.Text("lighter"), parentWeight: 700), Some(400))
    }
}
