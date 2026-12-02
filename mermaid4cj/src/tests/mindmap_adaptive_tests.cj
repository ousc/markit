package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*
import mermaid4cj.layout.*
import mermaid4cj.svg.MindmapSvgWriter

private class MindmapCountingMeter <: MermaidTextMeasurer {
    public var calls:Int64=0
    public func measureText(text:String):Float64{return DefaultMermaidTextMeasurer().measureText(text)}
    public func countLines(text:String):Int64{return DefaultMermaidTextMeasurer().countLines(text)}
    public func cacheIdentity():?String{return Some("mindmap-adaptive-Arial-facts")}
    public func shapingPolicy():MermaidTextShaping{return MermaidTextShaping.Auto}
    public func measureText(text:String,font:MermaidFontStyle,weight:Float64,policy:MermaidTextShaping):MermaidTextMetrics {
        calls++;return mermaidRequestedTextMetrics(text,font,weight,policy)
    }
}
@Test
class MindmapAdaptiveLayoutTests {
    private func parse(source:String):MindmapParseResult{return MermaidRenderer().parseMindmap(source)}
    @TestCase
    func explicitLayoutAliasesSelectTheExistingOutlineGeometry() {
        let body = "mindmap\n  root((Roadmap))\n    First branch\n      Child\n    Second branch\n"
        var expected: ?MindmapLayoutResult = None
        for (config in ["{mindmap: {layoutAlgorithm: tidy-tree}}", "{layout: tidy-tree}",
            "{mindmap: {layout: tidy-tree}}", "{layout: cose-bilkent, mindmap: {layout: tidy-tree}}"] ) {
            let parsed = parse("---\nconfig: " + config + "\n---\n" + body)
            let layout = MindmapLayout().layout(parsed.diagram,
                MermaidRenderOptions().withSourceContext(parsed.context))
            @Expect(layout.down)
            if (let Some(before) <- expected) {
                @Expect(layout.width, before.width)
                @Expect(layout.height, before.height)
                for (i in 0..layout.nodes.size) {
                    @Expect(layout.nodes[i].x, before.nodes[i].x)
                    @Expect(layout.nodes[i].y, before.nodes[i].y)
                }
            }
            expected = layout
        }
    }
    @TestCase
    func authoredShapeCssUsesTheActualGroupAndPrimitiveSelectors() {
        let parsed = parse("---\nconfig: {themeCSS: '.nodes > .urgent > .label-container { fill: #2a9d8f; stroke: #d1495b; stroke-width: 3px }'}\n---\n" +
            "mindmap\n  root((Decisions))\n    review[Review]\n    :::urgent\n    audit[Audit]\n")
        let options = MermaidRenderOptions().withSourceContext(parsed.context)
        let layout = MindmapLayout().layout(parsed.diagram, options)
        let painted = layout.nodes[1].shapeStyle.getOrThrow()
        @Expect(painted.properties["fill"], "#2a9d8f")
        @Expect(painted.properties["stroke"], "#d1495b")
        @Expect(painted.properties["stroke-width"], "3px")
        @Expect(layout.nodes[2].shapeStyle.getOrThrow().properties["fill"] != "#2a9d8f")
        let svg = MindmapSvgWriter().write(parsed.diagram, layout, options)
        @Expect(svg.contains("fill=\"#2a9d8f\""))
        @Expect(svg.contains("stroke=\"#d1495b\""))
    }
    @TestCase
    func narrowHostReflowsTheRealTreeInsteadOfScalingTheBilateralCanvas(){
        let parsed=parse("mindmap\n  root((Root))\n    Long first branch with words\n      First deep child\n    Second branch\n      Another child\n")
        let engine=MindmapLayout()
        let natural=engine.layout(parsed.diagram,MermaidRenderOptions().withSourceContext(parsed.context))
        let narrow=engine.layout(parsed.diagram,MermaidRenderOptions(availableWidth:240.0).withSourceContext(parsed.context))
        @Expect(narrow.down,true);@Expect(narrow.width<natural.width,true);@Expect(narrow.height>natural.height,true)
        for(node in narrow.nodes){@Expect(node.x-node.width/2.0>=0.0,true);@Expect(node.y+node.height/2.0<=narrow.height,true)}
        for(edge in narrow.edges){@Expect(edge.path.isSome(),true)}
    }
    @TestCase
    func mixedShapesUseVerticalOutlineStems() {
        let parsed = parse("mindmap\n  root((Root))\n    circle((Circle))\n      bang))Bang((\n    cloud)Cloud(\n      hex{{Hexagon}}\n")
        let options = MermaidRenderOptions(availableWidth: 240.0).withSourceContext(parsed.context)
        let layout = MindmapLayout().layout(parsed.diagram, options)
        @Expect(layout.down)
        for (edge in layout.edges) {
            @Expect(edge.outlineRoute.isSome())
            @Expect(!edge.path.getOrThrow().contains("L"))
        }
    }
    @TestCase
    func handDrawnMindmapUsesSeededContoursAndEdges() {
        let body = "mindmap\n  root((Roadmap))\n    research[Research]\n    release{{Release}}\n"
        let first = "---\nconfig: {look: handDrawn, handDrawnSeed: 17}\n---\n" + body
        let second = first.replace("Seed: 17", "Seed: 18")
        let a = MermaidRenderer().renderSvg(first)
        let b = MermaidRenderer().renderSvg(first)
        let c = MermaidRenderer().renderSvg(second)
        @Expect(a.supported)
        @Expect(b.supported)
        @Expect(c.supported)
        @Expect(a.svg.contains("data-look=\"handDrawn\""))
        @Expect(a.svg.contains("mindmap-rough-outline"))
        @Expect(a.svg, b.svg)
        let edge = "data-et=\"edge\" data-id=\"edge_0_1\" d=\""
        @Expect(a.svg.split(edge)[1].split("\"")[0] != c.svg.split(edge)[1].split("\"")[0])
    }
    @TestCase
    func neoMindmapUsesSolidBranchShapesAndKeepsTextLeaves() {
        let body = "mindmap\n  root((Roadmap))\n    research[Research]\n      Notes\n"
        let result = MermaidRenderer().renderSvg("---\nconfig: {mindmap: {look: neo}}\n---\n" + body)
        @Expect(result.supported)
        let branch = result.svg.split("data-id=\"research\"")[1].split("</g>")[0]
        let leaf = result.svg.split("data-id=\"Notes\"")[1].split("</g>")[0]
        @Expect(branch.contains("data-look=\"neo\""))
        @Expect(branch.contains("fill-opacity=\"1\""))
        @Expect(branch.contains("filter:drop-shadow"))
        @Expect(!leaf.contains("<rect"))
    }
    @TestCase
    func effectiveWidthsPaddingAndRootFontsAffectMeasuredBoxes(){
        let parsed=parse("---\nconfig: {fontSize: 24, mindmap: {maxNodeWidth: 90, padding: 20}}\n---\nmindmap\n  Root\n    Long first branch that wraps\n")
        let layout=MindmapLayout().layout(parsed.diagram,MermaidRenderOptions().withSourceContext(parsed.context))
        @Expect(layout.nodes[1].labelLines.size>1,true)
        @Expect(layout.nodes[1].prepared.getOrThrow().geometry.styledPlan.getOrThrow().rootStyle.font.size,24.0)
        @Expect(layout.nodes[0].x-layout.nodes[0].width/2.0>=20.0,true)
        let svg=MindmapSvgWriter().write(parsed.diagram,layout,MermaidRenderOptions().withSourceContext(parsed.context))
        @Expect(svg.contains("font-size:24px"),true)
    }
    @TestCase
    func titleBaselineUsesLogicalTopWithoutAddingInkPadding(){
        let rendered = MermaidRenderer().renderSvg(
            "---\ntitle: Delivery outline\nconfig: {fontFamily: 'Courier New', fontSize: 22}\n---\n" +
            "mindmap\n  root((Release plan))\n    Review\n    Ship\n")
        @Expect(rendered.supported, true)
        let title = rendered.svg.split("class=\"mindmap-title\"")[1].split("</text>")[0]
        @Expect(title.contains("y=\"32.2\""), true)
    }
    @TestCase
    func multilineLabelsCenterAcrossAndShareALeftEdgeInTheOutline(){
        let parsed = parse("mindmap\n  Root\n    W<br/>WW\n")
        let options = MermaidRenderOptions().withSourceContext(parsed.context)
        let narrowOptions = MermaidRenderOptions(availableWidth: 120.0).withSourceContext(parsed.context)
        let engine = MindmapLayout()
        let across = engine.layout(parsed.diagram, options)
        let outline = engine.layout(parsed.diagram, narrowOptions)
        @Expect(across.down, false)
        @Expect(outline.down, true)
        @Expect(across.nodes[1].labelLines.size, 2)
        @Expect(outline.nodes[1].labelLines.size, 2)
        let writer = MindmapSvgWriter()
        @Expect(across.nodes[1].prepared.getOrThrow().geometry.styledPlan.getOrThrow().rootStyle.properties["text-anchor"], "middle")
        @Expect(outline.nodes[1].prepared.getOrThrow().geometry.styledPlan.getOrThrow().rootStyle.properties["text-anchor"], "start")
        @Expect(writer.write(parsed.diagram, across, options).contains("text-anchor=\"middle\""))
        @Expect(writer.write(parsed.diagram, outline, narrowOptions).contains("text-anchor=\"start\""))
        let narrowHtml = narrowOptions.withCssVariables(true)
        let inline = writer.write(parsed.diagram, engine.layout(parsed.diagram, narrowHtml), narrowHtml)
        let labels = inline.split("class=\"mindmap-node-label nodeLabel\"")
        let firstLine = labels[1].split("</text>")[0]
        let secondLine = labels[2].split("</text>")[0]
        @Expect(firstLine.contains("text-anchor=\"middle\">W"), true)
        @Expect(secondLine.contains("text-anchor=\"middle\">WW"), true)
        @Expect(firstLine.split(" y=")[0] != secondLine.split(" y=")[0], true)
    }
    @TestCase
    func wrappedMindmapLabelsKeepSemanticLinksAcrossGeometryReuse() {
        let parsed = parse("mindmap\n  Root\n    docs[\"Open <a href='https://example.com/guide'>Guide</a>\"]")
        let options = MermaidRenderOptions().withCssVariables(true).withSourceContext(parsed.context)
        let engine = MindmapLayout()
        let writer = MindmapSvgWriter()
        let first = engine.layout(parsed.diagram, options)
        let spans = first.nodes[1].prepared.getOrThrow().geometry.lines[0].semanticRuns.getOrThrow()
        @Expect(spans.size, 2)
        @Expect(spans[1].text, "Guide")
        let svg = writer.write(parsed.diagram, first, options)
        @Expect(svg.split("<a href=\"https://example.com/guide\"").size, 2)
        @Expect(writer.write(parsed.diagram, engine.layout(parsed.diagram, options), options), svg)
    }

    @TestCase
    func richLabelsKeepTheirMeasuredStylesAndPaintChangesReuseOnlyNumericGeometry(){
        let parsed=parse("mindmap\n  Root\n    **Bold** and *italic*<br/>Second line\n")
        let meter=MindmapCountingMeter();let engine=MindmapLayout()
        let a=engine.layout(parsed.diagram,MermaidRenderOptions(textMeasurer:meter).withSourceContext(parsed.context))
        @Expect(meter.calls>0,true);let count=meter.calls
        let b=engine.layout(parsed.diagram,MermaidRenderOptions(textMeasurer:meter,tokens:ThemeTokens(foreground:"red")).withSourceContext(parsed.context))
        @Expect(meter.calls,count);@Expect(a.width,b.width);@Expect(a.height,b.height)
        let svg=MindmapSvgWriter().write(parsed.diagram,b,MermaidRenderOptions(textMeasurer:meter,tokens:ThemeTokens(foreground:"red")).withSourceContext(parsed.context))
        @Expect(svg.contains("font-weight=\"var(--_w)\""),true)
        @Expect(svg.contains("font-style=\"italic\""),true)
    }
    @TestCase
    func naturalBangLinksMeetTheRealTwentyEightVertexNotchOnBothSides(){
        let parsed=parse("mindmap\n  root((Circle))\n    first))Bang((\n    second))Bang((\n")
        let layout=MindmapLayout().layout(parsed.diagram,MermaidRenderOptions().withSourceContext(parsed.context))
        let root=layout.nodes[0]
        for(edge in layout.edges){
            let node=if(edge.target==layout.nodes[1].id){layout.nodes[1]}else{layout.nodes[2]}
            let direction=if(node.x>root.x){1.0}else{-1.0}
            let actual=edge.points[edge.points.size-1]
            let expected=node.x-direction*node.width*0.41
            @Expect(actual.x>=expected-0.0000001&&actual.x<=expected+0.0000001,true)
            @Expect(edge.points[0].x,root.x+direction*root.width/2.0)
        }
    }

}
