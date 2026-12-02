package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*
import mermaid4cj.svg.PieSvgWriter
import mermaid4cj.layout.pieRoundedPercent
import std.math.abs

private class PieMetricsCounter <: MermaidTextMeasurer {
    public var calls: Int64 = 0
    public func measureText(value: String): Float64 {
        return DefaultMermaidTextMeasurer().measureText(value)
    }
    public func countLines(value: String): Int64 {
        return DefaultMermaidTextMeasurer().countLines(value)
    }
    public func cacheIdentity(): ?String {
        return "pie20-logical-cells"
    }
    public func shapingPolicy(): MermaidTextShaping {
        return MermaidTextShaping.Auto
    }
    public func measureText(value: String, font: MermaidFontStyle, weight: Float64, policy: MermaidTextShaping): MermaidTextMetrics {
        calls++
        return mermaidRequestedTextMetrics(value, font, weight, policy)
    }
}

@Test
class MermaidPieLayoutTests {
    private func parsed(source: String): PieParseResult {
        let host = MermaidConfig();
        host.fontFamily = "Arial"
        host.fontSize = 16.0
        return MermaidRenderer().parsePie(source, options: MermaidParseOptions(config: host))
    }
    @TestCase
    func fullCircleAndAnnulusHaveTwoRealArcSegmentsAndOneHundredPercentText() {
        let a = parsed("pie\n\"Only\":1\n")
        let writer = PieSvgWriter();
        let options = MermaidRenderOptions().withSourceContext(a.context)
        let plan = writer.plan(a.diagram, options)
        @Expect(plan.radius,120.0)
        @Expect(plan.slices.size,1)
        @Expect(plan.slices[0].percent.source,"100%")
        let full = writer.write(a.diagram, options)
        @Expect(full.contains("A120,120 0 1 1 0,120A120,120 0 1 1 0,-120"),true)
        let b = parsed("---\nconfig: {pie: {donutHole: 0.5}}\n---\npie\n\"Only\":1\n")
        let ring = writer.write(b.diagram, MermaidRenderOptions().withSourceContext(b.context))
        @Expect(ring.contains("A60,60 0 1 0 0,60A60,60 0 1 0 0,-60"),true)
    }
    @TestCase
    func richLegendWritesOneSpanPerContinuousStyleAtBothWidths() {
        let source = "pie showData\ntitle 中文与富标签\n\"中文 &amp; <b>粗体</b>\":60\n\"Label with <i>italic</i>\":40\n"
        let config = MermaidConfig()
        config.fontFamily = "Arial"
        let p = parsed(source)
        for (width in [None<Float64>, Some(360.0)]) {
            let options = MermaidRenderOptions(config: config, availableWidth: width)
                .withCssVariables(true).withSourceContext(p.context)
            let writer = PieSvgWriter()
            writer.plan(p.diagram, options.withCssVariables(false))
            let layout = writer.plan(p.diagram, options)
            let spans = layout.legend[0].label.prepared.geometry.lines[0].semanticRuns.getOrThrow()
            @Expect(spans.size, 3)
            @Expect(spans[1].text, "粗体")
            let svg = writer.write(p.diagram, options)
            @Expect(svg.count("<tspan"), 7)
            @Expect(svg.contains("font-weight=\"var(--_w)\">粗体</tspan>"))
            @Expect(svg.contains("font-style=\"italic\">italic</tspan>"))
        }
    }
    @TestCase
    func seededHandDrawnSlicesCloseAtTheirSharedVerticesAndKeepTheCanvas() {
        let body = "pie showData\n\"Review\":70\n\"Ship\":30\n"
        let p = parsed("---\nconfig: {look: handDrawn, handDrawnSeed: 17}\n---\n" + body)
        let options = MermaidRenderOptions().withSourceContext(p.context)
        let svg = PieSvgWriter().write(p.diagram, options)
        let rootEnd = svg.indexOf(">").getOrThrow()
        let root = svg[..rootEnd]
        @Expect(root.contains(" height=\"256\""), true)
        @Expect(root.contains(" viewBox=\"0 0 "), true)
        @Expect(svg.contains("M0 0L0 -120C"), true)
        @Expect(svg, PieSvgWriter().write(p.diagram, options))

        let ring = parsed("---\nconfig: {look: handDrawn, handDrawnSeed: 17, pie: {donutHole: 0.5}}\n---\npie\n\"Only\":1\n")
        let ringSvg = PieSvgWriter().write(ring.diagram, MermaidRenderOptions().withSourceContext(ring.context))
        @Expect(ringSvg.contains("ZM"), true)
        @Expect(ringSvg.contains("NaN"), false)
    }
    @TestCase
    func hiddenValuesKeepTheirCanonicalPaletteSlotAndVisibleAngleRule() {
        let p = parsed("pie\n\"Zero\":0\n\"Below\":0.5\n\"Visible\":99.5\n")
        let writer = PieSvgWriter();
        let options = MermaidRenderOptions().withSourceContext(p.context)
        let plan = writer.plan(p.diagram, options)
        @Expect(p.diagram.slices.size,3)
        @Expect(plan.legend.size,3)
        @Expect(plan.slices.size,1)
        @Expect(plan.slices[0].index,2)
        @Expect(abs(plan.slices[0].end-0.995*6.283185307179586)<0.000000001,true)
        @Expect(plan.legend[0].label.source,"Zero")
        let visible = writer.write(p.diagram, options).split("data-id=\"Visible\"")[1].split("/>")[0]
        @Expect(visible.contains("#54a24b"))
    }
    @TestCase
    func zerosAndFiniteOverflowFollowTheActualEmptyCircleRuleWithoutMutatingData() {
        let zero = parsed("pie\n\"A\":0\n\"B\":0\n")
        let writer = PieSvgWriter();
        let options = MermaidRenderOptions().withSourceContext(zero.context)
        @Expect(writer.plan(zero.diagram,options).slices.size,0)
        @Expect(writer.write(zero.diagram,options).contains("<circle"),true)
        let huge = "1" + String.fromUtf8(Array<UInt8>(308, repeat: b'0'))
        let overflow = parsed("pie\n\"A\":" + huge + "\n\"B\":" + huge + "\n")
        @Expect(overflow.diagram.slices[0].value.isInf(),false)
        @Expect((overflow.diagram.slices[0].value+overflow.diagram.slices[1].value).isInf(),true)
        @Expect(writer.plan(overflow.diagram,MermaidRenderOptions().withSourceContext(overflow.context)).slices.size,0)
        @Expect(overflow.diagram.slices.size,2)
    }
    @TestCase
    func defaultMeasuredCanvasAndShowDataUseTheFrozenLayout() {
        let p = parsed("pie\ntitle Shares\n\"Alpha\":60\n\"Beta\":40\n")
        let writer = PieSvgWriter();
        let plan = writer.plan(p.diagram, MermaidRenderOptions().withSourceContext(p.context))
        @Expect(plan.width,344.0)
        @Expect(plan.height,296.0)
        @Expect(plan.legend[0].label.source,"Alpha")
        @Expect(plan.legend[0].label.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size,14.0)
        let data = parsed("pie showData\n\"A\":3.14159\n")
        @Expect(writer.plan(data.diagram,MermaidRenderOptions().withSourceContext(data.context)).legend[0].label.source,"A [3.14159]")
    }
    @TestCase
    func allLegendPositionsAndNarrowFitUseRealRadialGeometry() {
        let writer = PieSvgWriter()
        for (position in ["left", "right", "top", "bottom", "center"]) {
            let p = parsed(
                "---\nconfig: {pie: {legendPosition: " + position +
                    ", donutHole: 0.45, textPosition: 0.6}}\n---\npie\n\"A\":65\n\"B\":30\n\"C\":5\n")
            let plan = writer.plan(p.diagram, MermaidRenderOptions().withSourceContext(p.context))
            @Expect(plan.legendPosition,position)
            @Expect(plan.inner,54.0)
            @Expect(abs(plan.slices[0].x*plan.slices[0].x+plan.slices[0].y*plan.slices[0].y-72.0*72.0)<0.000001,true)
        }
        let p = parsed("pie\n\"A\":60\n\"B\":40\n")
        let wide = writer.plan(p.diagram, MermaidRenderOptions().withSourceContext(p.context))
        let narrow = writer.plan(p.diagram, MermaidRenderOptions(availableWidth: 220.0).withSourceContext(p.context))
        @Expect(wide.legendPosition,"right")
        @Expect(narrow.legendPosition,"bottom")
        @Expect(narrow.radius>=70.0&&narrow.radius<=120.0,true)
    }
    @TestCase
    func donutPercentagesStayClearOfTheOuterRim() {
        let p = parsed("---\nconfig: {pie: {legendPosition: top, donutHole: 0.5, textPosition: 1}}\n---\n" +
            "pie showData\ntitle Pie options\n\"A\":65\n\"B\":30\n\"C\":5\n")
        let plan = PieSvgWriter().plan(p.diagram, MermaidRenderOptions().withSourceContext(p.context))
        @Expect(plan.slices.size, 3)
        for (slice in plan.slices) {
            let distanceSquared = slice.x * slice.x + slice.y * slice.y
            @Expect(!slice.outside)
            @Expect(distanceSquared < plan.radius * plan.radius)
            @Expect(distanceSquared > plan.inner * plan.inner)
        }
    }
    @TestCase
    func narrowPercentagesReserveTheOutsideRimBeforeSizingTheLegend() {
        let p = parsed("---\nconfig: {pie: {legendPosition: left, donutHole: 0.45, textPosition: 0.6}}\n---\n" +
            "pie\n\"A\":65\n\"B\":30\n\"C\":5\n")
        let plan = PieSvgWriter().plan(p.diagram, MermaidRenderOptions().withSourceContext(p.context))
        @Expect(plan.slices[2].outside)
        let a = plan.slices[0]
        @Expect(abs(a.x * a.x + a.y * a.y - 72.0 * 72.0) < 0.000001)
        @Expect(plan.cy, 156.0)
        @Expect(plan.height, 312.0)
    }
    @TestCase
    func plainPercentagesRetainTheConfiguredRadiusAtNarrowWidths() {
        let p = parsed("---\nconfig: {fontFamily: serif, fontSize: 20, pie: {legendPosition: left}}\n---\n" +
            "pie\n\"Long label\":30\n\"B\":70\n")
        let plan = PieSvgWriter().plan(p.diagram,
            MermaidRenderOptions(availableWidth: 320.0).withSourceContext(p.context))
        for (slice in plan.slices) {
            @Expect(!slice.outside)
            let radius = plan.radius * 0.75
            @Expect(abs(slice.x * slice.x + slice.y * slice.y - radius * radius) < 0.000001)
        }
    }
    @TestCase
    func configuredDonutRadiusIsPreservedWithinTheRing() {
        let p = parsed("---\nconfig: {pie: {donutHole: 0.4, textPosition: 0.5}}\n---\npie\n\"A\":60\n\"B\":40\n")
        let plan = PieSvgWriter().plan(p.diagram, MermaidRenderOptions().withSourceContext(p.context))
        for (slice in plan.slices) {
            @Expect(!slice.outside)
            @Expect(abs(slice.x * slice.x + slice.y * slice.y - 3600.0) < 0.000001)
        }
    }
    @TestCase
    func longLegendUsesProportionalFallbackWithoutChangingItsFont() {
        let p = parsed("---\nconfig: {fontFamily: serif, fontSize: 20, pie: {legendPosition: left}}\n---\n" +
            "pie showData title Shares\n\"中文、emoji 👩‍💻 与 Very long legend\":30\n\"B\":70\n")
        let writer = PieSvgWriter()
        let natural = writer.plan(p.diagram, MermaidRenderOptions().withSourceContext(p.context))
        @Expect(natural.width < 750.0)
        @Expect(natural.legendPosition, "left")
        let legend = natural.legend[0].label
        @Expect(legend.prepared.geometry.parsed.plainText(), legend.source)
        @Expect(legend.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.family, "serif")
        let percent = natural.slices[0]
        @Expect(abs(percent.x * percent.x + percent.y * percent.y - 8100.0) < 0.000001)
        let narrow = writer.plan(p.diagram, MermaidRenderOptions(availableWidth: 320.0).withSourceContext(p.context))
        @Expect(narrow.width > 320.0)
        @Expect(narrow.radius, 70.0)
        @Expect(narrow.legend[0].label.prepared.geometry.lines.size, 1)
    }
    @TestCase
    func richLegendsRootFontsAndColorOnlyChangesShareTheSameMeasuredCells() {
        let p = parsed(
            "---\nconfig: {fontSize: 24}\n---\npie showData\ntitle Title\n\"Text &amp; <b>bold</b>\":60\n\"<i>Italic</i>\":40\n")
        let meter = PieMetricsCounter();
        let writer = PieSvgWriter()
        let a = MermaidRenderOptions(textMeasurer: meter).withSourceContext(p.context)
        let first = writer.plan(p.diagram, a);
        let calls = meter.calls
        @Expect(calls>0,true)
        @Expect(first.title.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size,24.0)
        @Expect(first.legend[0].label.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size,21.0)
        @Expect(first.legend[0].label.prepared.geometry.parsed.plainText(),"Text & bold [60]")
        let b = MermaidRenderOptions(textMeasurer: meter, tokens: ThemeTokens(foreground: "red")).withSourceContext(
            p.context)
        let second = writer.plan(p.diagram, b)
        @Expect(meter.calls,calls)
        @Expect(first.width,second.width)
        @Expect(first.height,second.height)
    }
    @TestCase
    func minimumWidthOutsidePercentAndPercentRoundingRetainAllData() {
        let source = StringBuilder("pie\n\"Large\":90\n")
        for (i in 0..10) {
            source.append("\"Slice ${i}\":1\n")
        }
        let p = parsed(source.toString());
        let writer = PieSvgWriter()
        let plan = writer.plan(p.diagram, MermaidRenderOptions(availableWidth: 140.0).withSourceContext(p.context))
        @Expect(plan.legend.size,11)
        @Expect(plan.radius,70.0)
        var outside: Int64 = 0
        for (slice in plan.slices) {
            if (slice.outside) {
                outside++
            }
        }
        @Expect(outside,10)
        @Expect(pieRoundedPercent(0.49999999999999994),0)
        @Expect(pieRoundedPercent(0.5),1)
    }
    @TestCase
    func exactHighlightAndHoverStaySeparateFromTheImmutableModelAndDefaultGeometry() {
        let p = parsed("---\nconfig: {pie: {highlightSlice: B, useMaxWidth: false}}\n---\npie\n\"A\":60\n\"B\":40\n")
        let writer = PieSvgWriter();
        let options = MermaidRenderOptions().withSourceContext(p.context)
        let plan = writer.plan(p.diagram, options)
        @Expect(plan.slices[0].highlighted,false)
        @Expect(plan.slices[1].highlighted,true)
        let svg = writer.write(p.diagram, options)
        @Expect(svg.contains("highlighted"),true)
        @Expect(svg.contains("matrix(1.05"),true)
        @Expect(svg.contains("max-width:none"),true)
        @Expect(p.diagram.slices[1].value,40.0)
        let h = parsed("---\nconfig: {pie: {highlightSlice: hover}}\n---\npie\n\"hover\":1\n")
        @Expect(writer.plan(h.diagram,MermaidRenderOptions().withSourceContext(h.context)).slices[0].highlighted,false)
        let hover = writer.write(h.diagram, MermaidRenderOptions().withSourceContext(h.context))
        @Expect(hover.contains("highlightedOnHover:hover"),true)
    }
}
