package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import std.convert.*
import mermaid4cj.*
import mermaid4cj.core.*
import mermaid4cj.svg.MermaidSvgText

private class CssAutoOldHost <: MermaidTextMeasurer {
    public func measureText(text: String): Float64 { return Float64(text.size) * 8.0 }
    public func countLines(_: String): Int64 { return 1 }
}
private class CssAutoCountingHost <: MermaidTextMeasurer {
    public var calls: Int64 = 0
    public func cacheIdentity(): ?String { return Some("css-auto-counting-known-facts-v1") }
    public func shapingPolicy(): MermaidTextShaping { return MermaidTextShaping.Auto }
    public func measureText(text: String): Float64 { return Float64(text.size) * 8.0 }
    public func countLines(_: String): Int64 { return 1 }
    public func measureText(text: String, font: MermaidFontStyle, weight: Float64, shaping: MermaidTextShaping): MermaidTextMetrics {
        calls++;return mermaidRequestedTextMetrics(text,font,weight,shaping)
    }
}
@Test
@Tag[MermaidCssAuto]
class MermaidCssAutoOutputTests {
    private func resolver(css: String, width!: ?Float64 = None): MermaidStyleResolver {
        let config = MermaidConfig(); config.themeCSS = Some(css)
        return MermaidStyleResolver(MermaidRenderOptions(config: config, idPrefix: "sample", availableWidth: width))
    }
    private func text(): MermaidStyleElement {
        let root = MermaidStyleElement("svg", id: "sample")
        return MermaidStyleElement("text", parent: Some(root))
    }
    private func close(actual: Float64, expected: Float64): Bool { return actual >= expected - 0.000001 && actual <= expected + 0.000001 }
    @TestCase
    func realAutoAdvancesAndOldUnkernedEntryRemainSeparate() {
        let style = MermaidFontStyle()
        let old = DefaultMermaidTextMeasurer().measureText("AVATAR", style)
        @Expect(close(old.width, 64.015625), true)
        let auto = mermaidRequestedTextMetrics("AVATAR", style, 400.0, MermaidTextShaping.Auto)
        @Expect(close(auto.width, 59.265625), true); @Expect(auto.approximate, false)
        @Expect(close(mermaidRequestedTextMetrics("To", style, 400.0, MermaidTextShaping.Auto).width, 16.8984375), true)
        @Expect(close(mermaidRequestedTextMetrics("fi", style, 400.0, MermaidTextShaping.Auto).width, 8.0), true)
        let label = MermaidLabelLayout.measureStyled("AVATAR", MermaidLabelProfile(MermaidLabelSyntax.Literal), text(), resolver(""))
        @Expect(close(label.lines[0].width, 59.265625), true)
        @Expect(label.styledPlan.getOrThrow().atoms.size, 6)
        let svg = MermaidSvgText.write(label)
        @Expect(svg.contains("font-kerning:auto"), true)
        @Expect(svg.contains("font-kerning:none"), false)
        @Expect(svg.contains("data-mermaid-atom=\"5\""), true)
        let empty=MermaidLabelLayout.measureStyled("",MermaidLabelProfile(MermaidLabelSyntax.Literal),text(),resolver(""))
        @Expect(empty.width,0.0);@Expect(empty.height,0.0)
        let wrapped=MermaidLabelLayout.measureStyled("extra\u{ad}ordinary soft\u{200b}break",
            MermaidLabelProfile(MermaidLabelSyntax.Literal),text(),resolver(""),availableWidth:Some(55.0))
        @Expect(wrapped.lines.size,4)
        @Expect(close(wrapped.lines[0].width,40.8984375),true)
        @Expect(wrapped.styledPlan.getOrThrow().atoms[4].text,"a-")
        @Expect(MermaidSvgText.write(wrapped).contains(">a-</tspan>"),true)
        let natural=MermaidLabelLayout.measureStyled("extra\u{ad}ordinary",
            MermaidLabelProfile(MermaidLabelSyntax.Literal),text(),resolver(""),availableWidth:Some(200.0))
        @Expect(natural.styledPlan.getOrThrow().atoms[4].text,"a\u{ad}")
        @Expect(wrapped.styledPlan.getOrThrow().atoms.size,23)
    }
    @TestCase
    func sourceInlinePriorityAndPresentationAreResolvedBeforeMetrics() {
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Plain)
        let ordinary = MermaidLabelLayout.measureStyled("<b>ABC xyz</b>", profile, text(), resolver("tspan{font-weight:400}"))
        let important = MermaidLabelLayout.measureStyled("<span style='font-weight:700!important'>ABC xyz</span>", profile, text(), resolver("tspan{font-weight:400}"))
        let external = MermaidLabelLayout.measureStyled("<span style='font-weight:700'>ABC xyz</span>", profile, text(), resolver("tspan{font-weight:400!important}"))
        @Expect(close(ordinary.lines[0].width, 61.34375), true)
        @Expect(close(important.lines[0].width, 64.90625), true)
        @Expect(close(external.lines[0].width, 61.34375), true)
        let nested = MermaidLabelLayout.measureStyled("<span style='font-weight:700!important'><span style='font-weight:400'>A</span></span>", profile, text(), resolver(""))
        @Expect(nested.styledPlan.getOrThrow().atoms[0].style.font.weight, 400)
    }
    @TestCase
    func paintOnlyLeafChangesKeepPhysicalTopologyAndGeometry() {
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Literal)
        let red = MermaidLabelLayout.measureStyled("AVATAR", profile, text(), resolver("tspan:nth-child(2){fill:red}"))
        let blue = MermaidLabelLayout.measureStyled("AVATAR", profile, text(), resolver("tspan:nth-child(2){fill:blue}"))
        @Expect(red.geometryIdentity, blue.geometryIdentity)
        @Expect(close(red.lines[0].width, blue.lines[0].width), true)
        let a = red.styledPlan.getOrThrow().atoms; let b = blue.styledPlan.getOrThrow().atoms
        @Expect(a.size, b.size)
        for (i in 0..a.size) { @Expect(a[i].x, b[i].x); @Expect(a[i].y, b[i].y); @Expect(a[i].index, b[i].index) }
        @Expect(a[1].style.properties["fill"], "red"); @Expect(b[1].style.properties["fill"], "blue")
    }
    @TestCase
    func escapedVariablesComputedGeometryAndExactFloatWeightSurvive() {
        let element = text()
        let first = resolver("text{--a\\ b:20px;--next:var(--a\\ b);font-size:var(--next)}").resolve(element)
        let second = resolver("text{--a\\ b:24px;--next:var(--a\\ b);font-size:var(--next)}").resolve(element)
        @Expect(first.font.size, 20.0); @Expect(second.font.size, 24.0)
        @Expect(first.geometryIdentity == second.geometryIdentity, false)
        let configA = MermaidConfig(); configA.themeCSS = Some("text{--a\\ b:20px;--next:var(--a\\ b);font-size:var(--next);fill:red}")
        let configB = MermaidConfig(); configB.themeCSS = Some("text{--a\\ b:20px;--next:var(--a\\ b);font-size:var(--next);fill:blue}")
        let a = MermaidRenderOptions(config:configA).configGeometryIdentity()
        let b = MermaidRenderOptions(config:configB).configGeometryIdentity()
        @Expect(a,b)
        let fractional = resolver("tspan{font-weight:500.999999999}")
        let label = MermaidLabelLayout.measureStyled("AVATAR", MermaidLabelProfile(MermaidLabelSyntax.Literal), element, fractional)
        @Expect(close(Float64.parse(label.styledPlan.getOrThrow().atoms[0].style.properties["font-weight"]), 500.999999999), true)
        @Expect(label.approximate, true)
        @Expect(MermaidSvgText.write(label).contains("font-weight:500.999999999"), true)
    }
    @TestCase
    func tokenSubstitutionDoesNotInventMathWhitespaceOrDimensions() {
        let variables = HashMap<String,String>(); variables["--x"] = "2px"
        @Expect(mermaidCssLength("calc(10px + var(--x))", variables: variables), Some(12.0))
        @Expect(mermaidCssLength("calc(10px +var(--x))", variables: variables).isNone(), true)
        @Expect(mermaidCssLength("calc(10px/**/+/**/var(--x))", variables: variables).isNone(), true)
        variables["--n"] = "2"
        @Expect(mermaidCssLength("var(--n)px", variables: variables).isNone(), true)
        variables["--x"] = "var(--cycle)"; variables["--cycle"] = "var(--x)"
        @Expect(mermaidCssLength("var(--x, 9px)", variables: variables), Some(9.0))
        let calc = resolver("text{font-size:calc(-1px)}").resolve(text())
        @Expect(calc.font.size, 0.0)
        @Expect(mermaidCssFontWeight(MermaidCssNumber.Text("b\\6f ld")),Some(700))
        @Expect(mermaidCssFontWeight(MermaidCssNumber.Text("bold/**/")),Some(700))
        @Expect(mermaidCssFontWeight(MermaidCssNumber.Text("bo/**/ld")).isNone(),true)
        let escaped=resolver("text{font-size:20px}tspan{font-size:inherit/**/;font-weight:b\\6f ld;font-style:it\\61 lic;font-kerning:n\\6f ne;text-anchor:m\\69 ddle}")
        let label=MermaidLabelLayout.measureStyled("ABC",MermaidLabelProfile(MermaidLabelSyntax.Literal),text(),escaped)
        let actual=label.styledPlan.getOrThrow().atoms[0].style
        @Expect(actual.font.size,20.0);@Expect(actual.font.weight,700);@Expect(actual.font.italic,true)
        @Expect(actual.properties["font-kerning"],"none");@Expect(actual.properties["text-anchor"],"middle")
        @Expect(resolver("text{font-size:sm\\61 ll}").resolve(text()).font.size,13.0)
        let family=resolver("text{font-family:'MiXeD Family'}").resolve(text()).properties["font-family"]
        @Expect(family.contains("MiXeD Family"),true)

    }
    @TestCase
    func pendingAttributesFreezeOnlyPotentialGeometryAndNoFakeSpans() {
        let root = MermaidStyleElement("svg", id:"sample")
        let atom = MermaidStyleElement("tspan", parent: Some(root), pendingAttributes:["x"])
        let style = resolver(".does-not-match[x]{font-size:50px} tspan[x]{font-size:40px}").resolve(atom)
        @Expect(style.font.size, 16.0); @Expect(style.diagnostics.size, 0)
        @Expect(style.unpositionedWarnings.size, 1)
        @Expect(style.unpositionedWarnings[0].contains("style.selector-layout-attribute"), true)
        let attrs = HashMap<String,String>(); attrs["x"]="12"
        let final = MermaidStyleElement("tspan", attributes:attrs, parent:Some(root))
        let paint = resolver("tspan[x]{fill:red}").resolve(final, inherited:Some(style), finalPaint:true)
        @Expect(paint.properties["fill"],"red"); @Expect(paint.geometryIdentity,style.geometryIdentity)
        let declared=MermaidLabelLayout.measureStyled("ABC",MermaidLabelProfile(MermaidLabelSyntax.Literal),text(),
            resolver("tspan[x]{font-size:20px;fill:green}tspan[x='12']{font-size:40px;fill:red}"))
        for (leaf in declared.styledPlan.getOrThrow().atoms) {
            @Expect(leaf.style.font.size,20.0)
            @Expect(leaf.style.properties["fill"],"green")
        }
        @Expect(declared.diagnostics.isEmpty(),false)
    }
    @TestCase
    func sourceScopesAndExplicitStaticMediaFactsSelectBeforeMeasurement() {
        let matched = resolver("@media (min-width:300px){tspan{font-size:20px}}", width:Some(320.0))
        let unmatched = resolver("@media (min-width:300px){tspan{font-size:20px}}", width:Some(200.0))
        let compact = resolver("/*prefix*/@media(min-width:300px){tspan{font-size:20px}}", width:Some(320.0))
        let plain = MermaidLabelProfile(MermaidLabelSyntax.Literal)
        @Expect(MermaidLabelLayout.measureStyled("AB", plain, text(), matched).styledPlan.getOrThrow().atoms[0].style.font.size,20.0)
        @Expect(MermaidLabelLayout.measureStyled("AB", plain, text(), compact).styledPlan.getOrThrow().atoms[0].style.font.size,20.0)
        @Expect(MermaidLabelLayout.measureStyled("AB", plain, text(), unmatched).styledPlan.getOrThrow().atoms[0].style.font.size,16.0)
        let unknown = MermaidLabelLayout.measureStyled("AB", plain, text(), resolver("@media(prefers-color-scheme:dark){tspan{font-size:20px}}"))
        @Expect(unknown.styledPlan.getOrThrow().atoms[0].style.font.size,16.0)
        @Expect(unknown.diagnostics.isEmpty(),false)
        @Expect(resolver("svg{font-size:40px}").resolve(MermaidStyleElement("svg",id:"sample")).font.size,16.0)
    }
    @TestCase
    func oldTwoMethodCustomHostAndNegativeTrackingRemainVisible() {
        let label = MermaidLabelLayout.measureStyled("ABCD", MermaidLabelProfile(MermaidLabelSyntax.Literal), text(),
            resolver("tspan{letter-spacing:-20px}"), measurer:CssAutoOldHost())
        @Expect(label.approximate,true)
        @Expect(label.width>0.0,true)
        @Expect(label.styledPlan.getOrThrow().atoms.size,4)
        let svg = MermaidSvgText.write(label)
        for (letter in ["A","B","C","D"]) { @Expect(svg.contains(">"+letter+"</tspan>"),true) }
        @Expect(svg.contains("letter-spacing:0px"),true)
        @Expect(label.geometryIdentity.isNone(),true)
    }
    @TestCase
    func paintedRebindUsesNoMeasurerButFontChangesMeasureAgain() {
        let host=CssAutoCountingHost();let profile=MermaidLabelProfile(MermaidLabelSyntax.Literal)
        let red=MermaidLabelLayout.measureStyled("AVATAR",profile,text(),resolver("tspan{fill:red}"),measurer:host)
        let calls=host.calls;@Expect(calls>0,true)
        let blue=MermaidLabelLayout.measureStyled("AVATAR",profile,text(),resolver("tspan{fill:blue}"),measurer:host,reuseGeometry:Some(red))
        @Expect(host.calls,calls);@Expect(red.geometryIdentity,blue.geometryIdentity)
        let oldAtoms=red.styledPlan.getOrThrow().atoms
        let newAtoms=blue.styledPlan.getOrThrow().atoms
        for(i in 0..oldAtoms.size){@Expect(oldAtoms[i].x,newAtoms[i].x);@Expect(oldAtoms[i].y,newAtoms[i].y)}
        @Expect(MermaidSvgText.write(blue).split(" x=\"").size,newAtoms.size+1)
        @Expect(MermaidSvgText.write(blue).contains("fill:blue"),true)
        @Expect(MermaidSvgText.write(blue).contains("fill:red"),false)
        MermaidLabelLayout.measureStyled("AVATAR",profile,text(),resolver("tspan{fill:blue;font-size:20px}"),measurer:host,reuseGeometry:Some(blue))
        @Expect(host.calls>calls,true)
    }
    @TestCase
    func transformsShareBoundsAndWriterMatrixAndAnchorsRetainInk() {
        let plain=MermaidLabelProfile(MermaidLabelSyntax.Literal)
        let base=MermaidLabelLayout.measureStyled("ABC",plain,text(),resolver(""))
        let translated=MermaidLabelLayout.measureStyled("ABC",plain,text(),resolver("text{transform:translate(50px,20px)}"))
        @Expect(close(translated.width,base.width+50.0),true)
        @Expect(close(translated.height,base.height+20.0),true)
        @Expect(MermaidSvgText.write(translated).contains("matrix(1,0,0,1,50,20)"),true)
        let middle=MermaidLabelLayout.measureStyled("ABC",plain,text(),resolver("tspan{text-anchor:middle}"))
        @Expect(middle.contentOffsetX>base.contentOffsetX,true)
        @Expect(MermaidSvgText.write(middle).contains("text-anchor:middle"),true)
        let first=middle.styledPlan.getOrThrow().atoms[0]
        let last=middle.styledPlan.getOrThrow().atoms[2]
        @Expect(close(first.x,-16.44921875+middle.lines[0].runs[0].metrics.width/2.0),true)
        @Expect(close(last.x,middle.lines[0].runs[0].metrics.width+middle.lines[0].runs[1].metrics.width-16.44921875+middle.lines[0].runs[2].metrics.width/2.0),true)
        let tracking=MermaidLabelLayout.measureStyled("ABC",plain,text(),resolver("tspan{text-anchor:end;letter-spacing:1.5px}"))
        let tracked=tracking.styledPlan.getOrThrow().atoms
        @Expect(close(tracked[0].x,-32.8984375-4.5+tracking.lines[0].runs[0].metrics.width),true)
        @Expect(MermaidSvgText.write(tracking).contains("font-kerning:auto"),true)
        let linked=MermaidLabelLayout.measureStyled("A<a href='https://example.test/x'><b>VA</b></a>TAR",
            MermaidLabelProfile(MermaidLabelSyntax.Plain),text(),resolver("tspan{text-anchor:middle;font-size:20px}"))
        @Expect(linked.styledPlan.getOrThrow().atoms.size,6)
        @Expect(linked.styledPlan.getOrThrow().atoms[1].href,Some("https://example.test/x"))
        @Expect(MermaidSvgText.write(linked).split(" x=\"").size,7)
        let trimmed=MermaidLabelLayout.measureStyled("Alpha   beta",plain,text(),resolver("tspan{text-anchor:end}"),
            availableWidth:Some(50.0))
        @Expect(trimmed.styledPlan.getOrThrow().atoms.size,12)
        @Expect(MermaidSvgText.write(trimmed).split(" x=\"").size,13)
        @Expect(mermaidCssTransform("translate(10px 20px)").isNone(),true)
        @Expect(mermaidCssTransform("rotate(1)").isNone(),true)
        @Expect(mermaidCssTransform("scale(50%)").getOrThrow().a,0.5)
        let matrix=mermaidCssTransform("rotate(calc(1turn / 4))").getOrThrow()
        @Expect(close(matrix.b,1.0),true);@Expect(close(matrix.c,-1.0),true)
        let shifted=MermaidLabelLayout.measureStyled("Ag",plain,text(),resolver("tspan{alignment-baseline:hanging}"))
        @Expect(shifted.approximate,true)
        @Expect(shifted.height>base.height,true)
        @Expect(MermaidSvgText.write(shifted).contains("alignment-baseline:hanging"),true)
        let before=MermaidLabelLayout.measureStyled("Ag",plain,text(),resolver("tspan{dominant-baseline:text-before-edge}"))
        @Expect(before.height>base.height,true)
        @Expect(before.styledPlan.getOrThrow().atoms[0].style.effectiveBaseline,"text-before-edge")
        let opposite=MermaidLabelLayout.measureStyled("Ag",plain,text(),resolver("tspan{dominant-baseline:hanging;alignment-baseline:alphabetic}"))
        @Expect(opposite.styledPlan.getOrThrow().atoms[0].style.effectiveBaseline,"alphabetic")
        let raised=MermaidLabelLayout.measureStyled("Ag",plain,text(),resolver("tspan{baseline-shift:5px}"))
        @Expect(raised.styledPlan.getOrThrow().atoms[0].style.font.baselineShift,-5.0)
        @Expect(MermaidSvgText.write(raised).contains("baseline-shift:5px"),true)
        let rootAlignment=MermaidLabelLayout.measureStyled("Ag",plain,text(),resolver("text{alignment-baseline:hanging}"))
        @Expect(rootAlignment.styledPlan.getOrThrow().rootStyle.properties["alignment-baseline"],"hanging")
        @Expect(MermaidSvgText.write(rootAlignment).contains("alignment-baseline:hanging"),false)
        @Expect(rootAlignment.width,MermaidLabelLayout.measureStyled("Ag",plain,text(),resolver("")).width)
        @Expect(rootAlignment.height,MermaidLabelLayout.measureStyled("Ag",plain,text(),resolver("")).height)

    }

}
