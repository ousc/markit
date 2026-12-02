package mermaid4cj.tests

import std.collection.HashMap
import std.time.DateTime
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*
import mermaid4cj.parser.{MermaidSourcePreprocessor, FlowchartParser}

@Test
@Tag[MermaidConfigEntries]
class MermaidConfigProvenanceTests {
    @TestCase
    func defaultAndExplicitEqualValuesHaveDifferentVisualDeclarationIdentity() {
        let preprocessor = MermaidSourcePreprocessor();
        let source = "flowchart LR\nA-->B"
        let implicit = preprocessor.prepare(source)
        let site = MermaidConfig();
        site.fontFamily = implicit.config.fontFamily
        site.flowchart.minNodeWidth = implicit.config.flowchart.minNodeWidth
        let declared = preprocessor.prepare(source, options: MermaidParseOptions(config: site))
        @Expect(implicit.config.fingerprint(), declared.config.fingerprint())
        @Expect(implicit.isExplicit("fontFamily"), false)
        @Expect(declared.isExplicit("fontFamily"), true)
        @Expect(declared.isExplicit("flowchart.minNodeWidth"), true)
        @Expect(implicit.geometryIdentity() == declared.geometryIdentity(), false)
        let options = MermaidRenderOptions().withSourceContext(declared)
        @Expect(options.isConfigExplicit("flowchart.minNodeWidth"), true)
        @Expect(options.configGeometryIdentity(), declared.geometryIdentity())
    }
    @TestCase
    func deepThemeVariablesKeepEachAcceptedOriginAndRejectedValuesDoNotWin() {
        let host = MermaidConfig();
        host.fontFamily = Some("Arial")
        let variables = HashMap<String, MermaidThemeValue>();
        variables["fontFamily"] = MermaidThemeValue.Text("Arial")
        variables["primaryColor"] = MermaidThemeValue.Text("red")
        host.themeVariables = Some(variables)
        let source = "---\nconfig: {fontFamily: 42, themeVariables: {primaryColor: blue}, maxEdges: 999}\n---\n%%{init:{\"themeVariables\":{\"fontSize\":20}}}%%\nflowchart LR\nA-->B"
        let context = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: host))
        @Expect(context.hasErrors(), false)
        @Expect(context.config.fontFamily, Some("Arial"))
        @Expect((match (context.declaration("fontFamily").getOrThrow().origin) { case MermaidConfigOrigin.Host => true; case _ => false }), true)
        @Expect((match (context.declaration("themeVariables.fontFamily").getOrThrow().origin) { case MermaidConfigOrigin.Host => true; case _ => false }), true)
        @Expect((match (context.declaration("themeVariables.primaryColor").getOrThrow().origin) { case MermaidConfigOrigin.Frontmatter => true; case _ => false }), true)
        @Expect((match (context.declaration("themeVariables.fontSize").getOrThrow().origin) { case MermaidConfigOrigin.Init(index) => index == 1; case _ => false }), true)
        @Expect(context.isExplicit("maxEdges"), false)
        @Expect(context.declaration("themeVariables.fontFamily").getOrThrow().span.isNone(), true)
    }
    @TestCase
    func higherRootAppearanceOverwritesLowerKindOriginAndRetainsExactSpan() {
        let host = MermaidConfig();
        host.flowchart.theme = Some("dark")
        let source = "---\nconfig: {theme: forest, flowchart: {theme: neutral}}\n---\n%%{init:{\"theme\":\"base\"}}%%\nflowchart LR\nA-->B"
        let context = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: host))
        @Expect(context.config.flowchart.theme, Some("base"))
        let declaration = context.declaration("flowchart.theme").getOrThrow()
        @Expect(declaration.declaredPath, "theme")
        @Expect((match (declaration.origin) { case MermaidConfigOrigin.Init(index) => index == 1; case _ => false }), true)
        @Expect(declaration.span.getOrThrow().startByte, source.indexOf("\"base\"").getOrThrow())
        @Expect(declaration.span.getOrThrow().endByte, source.indexOf("\"base\"").getOrThrow() + 6)
    }
    @TestCase
    func paintOnlyDeclarationsDoNotInvalidateGeometry() {
        let preprocessor = MermaidSourcePreprocessor();
        let source = "flowchart LR\nA-->B"
        let base = preprocessor.prepare(source)
        let color = MermaidConfig();
        let variables = HashMap<String, MermaidThemeValue>();
        variables["primaryColor"] = MermaidThemeValue.Text("red")
        color.themeVariables = Some(variables)
        let colored = preprocessor.prepare(source, options: MermaidParseOptions(config: color))
        @Expect(base.geometryIdentity(), colored.geometryIdentity())
        @Expect(base.paintIdentity() == colored.paintIdentity(), false)
        let css = MermaidConfig();
        css.themeCSS = Some(".node { fill:red }")
        @Expect(preprocessor.prepare(source, options: MermaidParseOptions(config: css)).geometryIdentity(), base.geometryIdentity())
    }
    @TestCase
    func declarationsAndOriginalSparseSiteAreImmutableSnapshots() {
        let host = MermaidConfig();
        host.fontFamily = Some("Arial")
        let options = MermaidParseOptions(config: host);
        host.fontFamily = Some("changed")
        let context = MermaidSourcePreprocessor().prepare("flowchart LR\nA-->B", options: options)
        let leaked = context.siteConfig;
        leaked.fontFamily = Some("also changed")
        @Expect(context.siteConfig.fontFamily, Some("Arial"))
        @Expect(context.siteConfig.flowchart.minNodeWidth.isNone(), true)
        @Expect(context.config.flowchart.minNodeWidth.isSome(), true)
        @Expect(context.isExplicit("flowchart.minNodeWidth"), false)
        let fields = HashMap<String, MermaidConfigDeclaration>();
        fields["fontFamily"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "fontFamily")
        let direct = MermaidSourceContext("x", "x", [MermaidSourceSegment(0, 1, 0, 1)], MermaidConfig.defaults(),
            MermaidMetadata(), [], 1, "UTC", configDeclarations: fields)
        fields.clear();
        @Expect(direct.isExplicit("fontFamily"), true)
    }
    @TestCase
    func parsedGanttClockOverridesReparseAndManualConstructorSamplesActualClock() {
        let cache = MermaidRenderCache();
        let renderer = MermaidRenderer(cache: cache)
        let source = "gantt\nTask:a,after missing,1d\n"
        let initial: Int64 = 1704110400000
        let nextDay: Int64 = 1704196800000
        let parsed = renderer.parseGantt(source,
            options: MermaidParseOptions(nowMillis: Some(initial), timeZone: Some("UTC")))
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.tasks.size, 1)
        @Expect(parsed.diagram.tasks[0].scheduledStart.getOrThrow(), 1704067200000)
        @Expect(parsed.diagram.tasks[0].scheduledEnd.getOrThrow(), 1704153600000)
        @Expect(parsed.diagram.usesRequestClock, true)
        @Expect(parsed.diagram.usesRequestTimeZone, true)
        renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(nowMillis: Some(initial), timeZone: Some("UTC")))
        @Expect(cache.stats.parseCalls, 0)
        renderer.renderGanttSvg(parsed, options: MermaidRenderOptions(nowMillis: Some(nextDay), timeZone: Some("UTC")))
        @Expect(cache.stats.parseCalls, 1)
        renderer.renderGanttSvg(parsed,
            options: MermaidRenderOptions(nowMillis: Some(initial), timeZone: Some("America/Los_Angeles")))
        @Expect(cache.stats.parseCalls, 2)
        // Preserve the original explicit-date input as the complementary no-op
        // clock control. Rendering must keep caller modifications to its model.
        let explicitSource = "gantt\ndateFormat YYYY-MM-DD\nTask :a,2024-01-01,1d"
        let explicit = renderer.parseGantt(explicitSource,
            options: MermaidParseOptions(nowMillis: Some(initial), timeZone: Some("UTC")))
        @Expect(explicit.hasErrors(), false)
        @Expect(explicit.diagram.usesRequestClock, false)
        explicit.diagram.tasks[0].scheduledStart = Some(1704067260000)
        renderer.renderGanttSvg(explicit, options: MermaidRenderOptions(nowMillis: Some(nextDay), timeZone: Some("UTC")))
        @Expect(cache.stats.parseCalls, 2)
        @Expect(explicit.diagram.tasks[0].scheduledStart.getOrThrow(), 1704067260000)
        let before = DateTime.now().toUnixTimeStamp().toMilliseconds()
        let manual = GanttParseResult(GanttDiagram("gantt"))
        let after = DateTime.now().toUnixTimeStamp().toMilliseconds()
        @Expect(manual.context.nowMillis >= before && manual.context.nowMillis <= after, true)
        @Expect(manual.context.timeZone.isEmpty(), false)
    }
    @TestCase
    func commentsAndDirectiveJsonDoNotLeakLexicalProtectionState() {
        let source = "flowchart TD\n%% \"unfinished [ {\naccTitle: real\n%%{init:{\"fontSize\":18}}%%\nA-->B"
        let parsed = FlowchartParser().parse(source)
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.nodes.size,2)
        let context = parsed.context
        @Expect(context.hasErrors(), false)
        @Expect(context.metadata.accTitle, Some("real"))
        @Expect(context.config.fontSize, Some(18.0))
        @Expect(context.original.contains("accTitle: real"), true)
        let nested = FlowchartParser()
            .parse("flowchart TD\n%% plain comment %%{init:{\"fontSize\":99}}%%\nA-->B")
            .context
        @Expect(nested.config.fontSize, Some(16.0))
        @Expect(nested.isExplicit("fontSize"), false)
    }
    @TestCase
    func directParsedRenderReusesOriginalSparseSiteWhenNewSecureRejectsSource() {
        let host = MermaidConfig();
        host.fontFamily = Some("Arial")
        let source = "---\nconfig: {fontFamily: Courier}\n---\nflowchart LR\nA-->B"
        let parsed = MermaidRenderer().parseFlowchart(source, options: MermaidParseOptions(config: host))
        @Expect(parsed.context.config.fontFamily, Some("Courier"))
        @Expect(parsed.context.siteConfig.fontFamily, Some("Arial"))
        let fresh = MermaidConfig();
        fresh.secure = Some(["fontFamily"])
        let inherited = mergeMermaidConfig(parsed.context.siteConfig, fresh)
        let rebound = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: inherited))
        @Expect(rebound.config.fontFamily, Some("Arial"))
        @Expect((match (rebound.declaration("fontFamily").getOrThrow().origin) { case MermaidConfigOrigin.Host => true; case _ => false }), true)
    }
}
