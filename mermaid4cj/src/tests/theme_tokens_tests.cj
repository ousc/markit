package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.core.*
import mermaid4cj.{MermaidRenderer, MermaidRenderCache}
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
class DefaultThemeTokensTests {
    @TestCase
    func theNineRolesUseRootDefaultsWithoutPaintingTheCanvas() {
        let paints = ThemeTokens().resolve(false)
        @Expect(paints.background, "#fff"); @Expect(paints.foreground, "#1f1f1f")
        @Expect(paints.muted, "#6e6e6e"); @Expect(paints.line, "#1f1f1f")
        @Expect(paints.surface, "#f3f3f3"); @Expect(paints.surfaceAlt, "#e6e6e6")
        @Expect(paints.border, "#8a8a8a"); @Expect(paints.accent, "#5b7bd5"); @Expect(paints.critical, "#e45756")
        @Expect(paints.rootStyle.contains("background:"), false)
        let currentOptions=MermaidRenderOptions(tokens:ThemeTokens(foreground:"red",surface:"currentColor"))
        @Expect(mermaidThemePaints(currentOptions,DiagramKind.Flowchart).surface,"rgba(255,0,0,1)")
        let root=mermaidThemeRoot(currentOptions,DiagramKind.Pie)
        let result=ThemeTokens(foreground:"red",surface:"currentColor").resolve(false,variables:root.properties)
        @Expect(result.foreground,"red")
        let series=SeriesPalette(MermaidRenderOptions(seriesColors:["currentColor"]),DiagramKind.Pie,currentColor:root.properties.get("color"))
        @Expect(series.color(0),"rgba(255,0,0,1)")

        let css = ThemeTokens().resolve(true)
        @Expect(css.surface, "var(--_s)"); @Expect(css.rootStyle.contains("--_s:var(--mmd-surface,#f3f3f3)"), true)
    }
    @TestCase
    func explicitTokenInputsAndHostFactsAreDistinctAndDefensivelyCopied() {
        let variables = HashMap<String,String>(); variables["--mmd-surface"] = "#123456"
        let series = ["red"]
        let options = MermaidRenderOptions(tokens:ThemeTokens(surface:"blue"), resolvedVariables:variables, seriesColors:series)
        variables["--mmd-surface"] = "green"; series[0] = "blue"
        @Expect(mermaidThemePaints(options,DiagramKind.Flowchart).surface,"#123456")
        @Expect(options.seriesColors[0],"red")
        let exposed=options.resolvedVariables;exposed["--mmd-surface"]="black"
        @Expect(options.resolvedVariables["--mmd-surface"],"#123456")
        @Expect(mermaidThemePaints(MermaidRenderOptions(tokens:ThemeTokens(surface:"blue")),DiagramKind.Flowchart).surface,"blue")
    }
    @TestCase
    func seriesDefaultsHaveExactlyEightSlotsAndDoNotInventContrastOverrides() {
        let palette=SeriesPalette(MermaidRenderOptions(),DiagramKind.Pie)
        let expected=["#4c78a8","#f58518","#54a24b","#e45756","#72b7b2","#eeca3b","#b279a2","#9d755d"]
        for(i in 0..8){@Expect(palette.color(i),expected[i]);@Expect(palette.ink(i).isNone(),true)}
        @Expect(palette.color(8),expected[0]);@Expect(palette.color(-1),expected[7])
        @Expect(palette.rootProperties.size,0)
    }
    @TestCase
    func customSeriesUsePieOneAndMindmapScaleOneWithoutCrossFamilyDerivation() {
        let config=MermaidConfig();let variables=HashMap<String,MermaidThemeValue>()
        variables["pie1"]=MermaidThemeValue.Text("red");variables["cScale0"]=MermaidThemeValue.Text("green")
        variables["cScale1"]=MermaidThemeValue.Text("blue");config.themeVariables=variables
        let options=MermaidRenderOptions(config:config)
        @Expect(SeriesPalette(options,DiagramKind.Pie).color(0),"red")
        @Expect(SeriesPalette(options,DiagramKind.Mindmap).color(0),"blue")
        @Expect(SeriesPalette(options,DiagramKind.Flowchart).color(0),"#4c78a8")
        @Expect(SeriesPalette(options,DiagramKind.Pie).color(1),"#f58518")
    }
    @TestCase
    func paletteSafeColorMatchesTheFunctionAndVariableBoundary() {
        for(value in ["red","\u{a0}red\u{a0}","rgb\u{a0}(1,2,3)","#abc","rgb(1,2,3)","rgb (1,2,3)","var(--mmd-accent)","color-mix(in srgb,red,blue)"]){@Expect(mermaidSeriesColorValid(value),true)}
        for(value in ["none","var(foo)","var()","var(--author)","url(x)","url (x)","red;display:none","red/*x*/","red}"]){@Expect(mermaidSeriesColorValid(value),false)}
        let palette=SeriesPalette(MermaidRenderOptions(seriesColors:["none","var(foo)","red"]),DiagramKind.Pie)
        @Expect(palette.color(0),"#4c78a8");@Expect(palette.color(1),"#f58518");@Expect(palette.color(2),"red")
    }
    @TestCase
    func customSeriesContrastUsesLuminanceAndTheWholeFactsEnvironment() {
        let variables=HashMap<String,String>();variables["--mmd-fg-on-dark"]="var(--ink)";variables["--ink"]="#abcdef"
        let palette=SeriesPalette(MermaidRenderOptions(seriesColors:["black","white","rgba(0,0,0,.4)"],resolvedVariables:variables),DiagramKind.Pie)
        @Expect(palette.ink(0),Some("#abcdef"));@Expect(palette.ink(1),Some("#1f1f1f"));@Expect(palette.ink(2).isNone(),true)
    }
    @TestCase
    func namedPresetsAndNonSeriesThemeVariablesRemainMetadataOnly() {
        let source="---\nconfig: {theme: forest, themeVariables: {mainBkg: red}}\n---\nflowchart LR\nA-->B"
        let ctx=MermaidSourcePreprocessor().prepare(source)
        let options=MermaidRenderOptions().withSourceContext(ctx)
        @Expect(mermaidThemePaints(options,DiagramKind.Flowchart).surface,"#f3f3f3")
        @Expect(ctx.config.theme.getOrThrow(),"forest")
        let host=MermaidConfig();host.theme="forest"
        let h=mermaidThemeInputDiagnostics(MermaidRenderOptions(config:host,seriesColors:["none"]),DiagramKind.Pie)
        @Expect(h[0].size,0);@Expect(h[1].size,2)
        for(message in h[1]){@Expect(message.contains("[bytes"),false)}
        let pie=MermaidSourcePreprocessor().prepare("---\nconfig: {themeVariables: {pie1: none}}\n---\npie\n\"A\":1")
        let p=mermaidThemeInputDiagnostics(MermaidRenderOptions().withSourceContext(pie),DiagramKind.Pie)
        @Expect(p[0].size,1);@Expect(p[1].size,0)
        @Expect(p[0][0].code,"theme.series-ignored")
        @Expect(pie.original[p[0][0].span.startByte..p[0][0].span.endByte],"none")

        @Expect(mermaidThemeInputDiagnostics(options,DiagramKind.Flowchart)[0].size,2)
    }
    @TestCase
    func rootCustomPropertiesParticipateInLiteralAndHtmlOutputFromOneCascade() {
        let config=MermaidConfig();config.themeCSS="& {--mmd-surface:blue;--source:red}"
        let literal=MermaidRenderOptions(config:config,idPrefix:"tokens")
        let root=mermaidThemeRoot(literal,DiagramKind.Flowchart)
        @Expect(mermaidThemePaints(literal,DiagramKind.Flowchart).surface,"blue")
        @Expect(root.specifiedCustomProperties["--mmd-surface"],"blue")
        let css=mermaidThemePaints(literal.withCssVariables(true),DiagramKind.Flowchart)
        @Expect(css.rootStyle.contains("--mmd-surface:blue"),true)
        @Expect(css.rootStyle.contains("--source:red"),true)
    }
    @TestCase
    func physicalTextDefaultsAndExplicitFontOriginsDoNotRequirePresetTables() {
        let options=MermaidRenderOptions()
        @Expect(mermaidTextPresentation(options,DiagramKind.Gantt,MermaidTextRole.Axis,options.tokens).properties["font-size"],"12px")
        @Expect(mermaidTextPresentation(options,DiagramKind.Gantt,MermaidTextRole.Task,options.tokens).properties["font-size"],"13px")
        @Expect(mermaidTextPresentation(options,DiagramKind.Gantt,MermaidTextRole.Title,options.tokens).properties["font-weight"],"bold")
        let config=MermaidConfig();config.fontFamily="Courier New";config.fontSize=20.0
        let input=mermaidTextPresentation(MermaidRenderOptions(config:config),DiagramKind.Flowchart,MermaidTextRole.Node,ThemeTokens())
        @Expect(input.rootProperties["font-family"],"Courier New");@Expect(input.rootProperties["font-size"],"20px")
        @Expect(input.rootDeclarationFacts["font-family"][0].span.isNone(),true)
        let gantt=MermaidConfig();gantt.fontSize=42.0
        let scaled=MermaidRenderOptions(config:gantt)
        @Expect(mermaidTextPresentation(scaled,DiagramKind.Gantt,MermaidTextRole.Title,scaled.tokens).properties["font-size"],"42px")
        @Expect(mermaidTextPresentation(scaled,DiagramKind.Gantt,MermaidTextRole.Task,scaled.tokens).properties["font-size"],"34px")
        @Expect(mermaidTextPresentation(scaled,DiagramKind.Gantt,MermaidTextRole.Axis,scaled.tokens).properties["font-size"],"32px")
        @Expect(mermaidTextPresentation(scaled,DiagramKind.Gantt,MermaidTextRole.Task,scaled.tokens).declarationFacts["font-size"][0].declaredPath,"fontSize")
        gantt.gantt.fontSize=20
        let taskSize=MermaidRenderOptions(config:gantt)
        let section=mermaidTextPresentation(taskSize,DiagramKind.Gantt,MermaidTextRole.Section,taskSize.tokens)
        @Expect(section.properties["font-size"],"20px")
        @Expect(section.declarationFacts["font-size"][0].declaredPath,"gantt.fontSize")
        gantt.gantt.sectionFontSize=MermaidCssNumber.Number(22.0)
        let sectionSize=MermaidRenderOptions(config:gantt)
        let overridden=mermaidTextPresentation(sectionSize,DiagramKind.Gantt,MermaidTextRole.Section,sectionSize.tokens)
        @Expect(overridden.properties["font-size"],"22px")
        @Expect(overridden.declarationFacts["font-size"][0].declaredPath,"gantt.sectionFontSize")


    }
    @TestCase
    func invalidTokensAreRejectedEvenWhenAnOverrideHidesTheirFallback() {
        let variables=HashMap<String,String>();variables["--mmd-surface"]="red"
        var failed=false
        try { ThemeTokens(surface:"red;display:none").resolve(true,variables:variables) }
        catch(_:IllegalArgumentException){failed=true}
        @Expect(failed,true)
        failed=false
        try { ThemeTokens(surface:"var(--missing)").resolve(false) }
        catch(_:IllegalArgumentException){failed=true}
        @Expect(failed,true)
    }
    @TestCase
    func newAppearanceInputsHaveDistinctCacheKeysAndReuseTheParsedBody() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let source="flowchart LR\nA-->B"
        let a=renderer.renderSvg(source,options:MermaidRenderOptions(tokens:ThemeTokens(surface:"red")))
        let b=renderer.renderSvg(source,options:MermaidRenderOptions(tokens:ThemeTokens(surface:"blue")))
        @Expect(a.supported,true);@Expect(b.supported,true);@Expect(a.svg==b.svg,false)
        @Expect(cache.stats.parseCalls,1)
        @Expect(renderer.renderSvg(source,options:MermaidRenderOptions(tokens:ThemeTokens(surface:"blue"))).svg,b.svg)
    }
    @TestCase
    func staticColorPrimitivesStillResolveModernColorsWithoutAThemeProgram() {
        for(value in ["oklch(50% .2 120)","lab(50% 10 20)","color(display-p3 1 0 0)","color-mix(in srgb,red 40%,blue)"]){
            let result=mermaidResolveOutputPaint(value)
            @Expect(result.valid,true);@Expect(result.requiresFacts,false);@Expect(result.rgba.isSome(),true)
            @Expect(ThemeTokens(surface:value).resolve(false).surface.startsWith("rgba("),true)
        }
    }
}
