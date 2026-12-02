package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.*
import mermaid4cj.core.*
import mermaid4cj.svg.MermaidSvgText

private class PlacementCountingHost <: MermaidTextMeasurer {
    public var calls: Int64=0
    public func measureText(text: String): Float64 {return Float64(text.size)*8.0}
    public func countLines(_: String): Int64 {return 1}
    public func cacheIdentity(): ?String {return Some("styled-placement-canonical-facts-v1")}
    public func shapingPolicy(): MermaidTextShaping {return MermaidTextShaping.Auto}
    public func measureText(text: String,font: MermaidFontStyle,weight: Float64,shaping: MermaidTextShaping): MermaidTextMetrics {
        calls++;return mermaidRequestedTextMetrics(text,font,weight,shaping)
    }
}
@Test
@Tag[MermaidStyledPlacement]
class MermaidStyledPlacementTests {
    private func resolver(css: String): MermaidStyleResolver {
        let config=MermaidConfig();config.themeCSS=Some(css)
        return MermaidStyleResolver(MermaidRenderOptions(config:config,idPrefix:"placement"))
    }
    private func element(classes!: Array<String>=[]): MermaidStyleElement {
        let root=MermaidStyleElement("svg",id:"placement")
        let parent=if(classes.isEmpty()){root}else{MermaidStyleElement("g",classes:classes,parent:Some(root))}
        return MermaidStyleElement("text",parent:Some(parent))
    }
    private func close(a: Float64,b: Float64): Bool {return a>=b-0.000001&&a<=b+0.000001}
    @TestCase
    func finalNumericLeafSelectorsUseTheActualNonzeroWriteOrigin() {
        let work=MermaidLabelLayout.prepareStyled("AB",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan{fill:blue}tspan[x='11']{fill:red}"))
        let zero=MermaidLabelLayout.placeStyled(work,element())
        let placed=MermaidLabelLayout.placeStyled(work,element(),x:10.0,y:20.0)
        @Expect(zero.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"blue")
        @Expect(placed.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"red")
        @Expect(placed.styledPlan.getOrThrow().atoms[1].style.properties["fill"],"blue")
        let svg=MermaidSvgText.write(placed,x:10.0,y:20.0)
        @Expect(svg.contains("data-mermaid-atom=\"0\" x=\"11\""),true)
        @Expect(zero.geometryIdentity,placed.geometryIdentity)
        @Expect(zero.lines[0].width,placed.lines[0].width)
        var rejected=false
        try{MermaidSvgText.write(placed,x:11.0,y:20.0)}catch(_: IllegalArgumentException){rejected=true}
        @Expect(rejected,true)
    }
    @TestCase
    func rootSelectorsUseOnlyActuallySerializedAttributesAndRealAncestors() {
        let source="---\nconfig:\n  themeCSS: |\n    svg{fill:blue}text[width='100']{fill:red}svg[width='100']{fill:green}\n---\nflowchart LR\nA-->B\n"
        let context=MermaidSourcePreprocessor().prepare(source)
        let span=context.declaration("themeCSS").getOrThrow().span.getOrThrow()
        // Typed consumer rules are already scoped to the actual supplied facets;
        // themeCSS's automatic namespace is not an unscoped root-SVG selector.
        let config=MermaidStyleResolver(MermaidRenderOptions(idPrefix:"placement").withSourceContext(context),rules:[
            MermaidStyleRule("svg","fill:blue",span,0),
            MermaidStyleRule("text[width='100']","fill:red",span,1),
            MermaidStyleRule("svg[width='100']","fill:green",span,2)])
        let phantom=HashMap<String,String>();phantom["width"]="100"
        let oldParentAttributes=HashMap<String,String>();oldParentAttributes["width"]="200"
        let oldParent=MermaidStyleElement("svg",id:"placement",attributes:oldParentAttributes)
        let parentBefore=config.resolve(oldParent)
        let fake=MermaidStyleElement("text",attributes:phantom,parent:Some(oldParent))
        let work=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),fake,config,inherited:Some(parentBefore))
        let lateAttributes=phantom.clone();lateAttributes["transform"]="translate(999px)"
        let lateFake=MermaidStyleElement("text",attributes:lateAttributes,parent:fake.parent)
        let rootOnly=MermaidLabelLayout.placeStyled(work,lateFake)
        @Expect(MermaidSvgText.write(rootOnly).contains(" transform="),false)
        @Expect(rootOnly.styledPlan.getOrThrow().rootStyle.properties["fill"],"blue")
        let parentAttributes=HashMap<String,String>();parentAttributes["width"]="100"
        let finalParent=MermaidStyleElement("svg",id:"placement",attributes:parentAttributes)
        let parentAfter=config.resolve(finalParent)
        let actual=MermaidStyleElement("text",parent:Some(finalParent))
        let placed=MermaidLabelLayout.placeStyled(work,actual,inherited:Some(parentAfter))
        @Expect(placed.styledPlan.getOrThrow().rootStyle.properties["fill"],"green")
        @Expect(MermaidSvgText.write(placed).contains("width=\"100\""),false)
        @Expect(MermaidSvgText.write(placed).contains("translate(999px)"),false)
    }
    @TestCase
    func preparationDoesNotRetainPaintWarningsFromAnOriginThatWillNotBeWritten() {
        let atZero=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan[x='1']{fill:not-a-color}"))
        @Expect(paintWarnings(atZero.geometry),0)
        @Expect(paintWarnings(MermaidLabelLayout.placeStyled(atZero,element(),x:10.0)),0)
        @Expect(paintWarnings(MermaidLabelLayout.placeStyled(atZero,element())),1)
        let atOffset=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan[x='11']{fill:not-a-color}"))
        @Expect(paintWarnings(atOffset.geometry),0)
        @Expect(paintWarnings(MermaidLabelLayout.placeStyled(atOffset,element())),0)
        @Expect(paintWarnings(MermaidLabelLayout.placeStyled(atOffset,element(),x:10.0)),1)
        let dependent=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan{font-size:var(--size,16px)}tspan[x='11']{--size:20px}"))
        @Expect(variableWarnings(dependent.geometry),1)
        @Expect(dependent.geometry.styledPlan.getOrThrow().atoms[0].style.font.size,16.0)
        let blocked=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan{--size:16px!important;font-size:var(--size)}tspan[x='11']{--size:20px}"))
        @Expect(variableWarnings(blocked.geometry),0)
        let unused=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan{--size:16px;font-size:var(--size,var(--unused,20px))}tspan[x='11']{--unused:24px}"))
        @Expect(variableWarnings(unused.geometry),0)
        let impossible=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan{font-size:var(--size,16px)}.absent tspan[x='11']{--size:20px}"))
        @Expect(variableWarnings(impossible.geometry),0)
    }
    private func variableWarnings(label: MermaidMeasuredLabel): Int64 {
        var result: Int64=0
        for(message in label.diagnostics){if(message.contains("style.selector-layout-variable")){result++}}
        return result
    }
    private func paintWarnings(label: MermaidMeasuredLabel): Int64 {
        var result: Int64=0
        for(message in label.diagnostics){if(message.contains("Invalid declaration retained lower cascade value: fill")){result++}}
        return result
    }
    @TestCase
    func transformedLeafAttributesStayLocalWhileTheRootCarriesTheFinalTranslation() {
        let work=MermaidLabelLayout.prepareStyled("AB",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("text{transform:translate(3px,4px)}tspan[x='1']{fill:red}tspan[x='11']{fill:blue}"))
        let placed=MermaidLabelLayout.placeStyled(work,element(),x:10.0,y:20.0)
        @Expect(placed.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"red")
        let matrix=placed.styledPlan.getOrThrow().transform.getOrThrow()
        let svg=MermaidSvgText.write(placed,x:10.0,y:20.0)
        @Expect(svg.contains("data-mermaid-atom=\"0\" x=\"1\""),true)
        @Expect(svg.contains(MermaidAffineTransform(a:matrix.a,b:matrix.b,c:matrix.c,d:matrix.d,e:matrix.e+10.0,f:matrix.f+20.0).css()),true)
    }
    @TestCase
    func freshRootPaintVariablesReachNestedInlineDeclarationsWithoutInheritingImportantPriority() {
        let css=".cold text{--root-tone:blue}.hot text{--root-tone:red}tspan{fill:var(--tone,black)}"
        let source="<span style='--tone:var(--root-tone)'><b>A</b><span style='fill:green!important'>B</span></span>"
        let work=MermaidLabelLayout.prepareStyled(source,MermaidLabelProfile(MermaidLabelSyntax.Plain),element(classes:["cold"]),resolver(css))
        let cold=MermaidLabelLayout.placeStyled(work,element(classes:["cold"]))
        let hot=MermaidLabelLayout.placeStyled(work,element(classes:["hot"]),x:30.0)
        @Expect(cold.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"blue")
        @Expect(hot.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"red")
        @Expect(hot.styledPlan.getOrThrow().atoms[1].style.properties["fill"],"green")
        @Expect(hot.geometryIdentity,cold.geometryIdentity)
        @Expect(hot.styledPlan.getOrThrow().atoms[0].style.font.weight,700)
    }
    @TestCase
    func customPropertiesAreComputedAtTheirDeclaringElementBeforeInheritance() {
        let css=resolver("")
        let parent=css.resolve(MermaidStyleElement("g"),inlineStyle:"--b:red;--a:var(--b)")
        let child=css.resolve(MermaidStyleElement("text"),inherited:Some(parent),inlineStyle:"--b:blue;fill:var(--a)")
        @Expect(parent.properties["--a"],"red");@Expect(child.properties["fill"],"red")
        let parentFont=css.resolve(MermaidStyleElement("g"),inlineStyle:"--size:16px;--alias:var(--size)")
        let childFont=css.resolve(MermaidStyleElement("text"),inherited:Some(parentFont),inlineStyle:"--size:24px;font-size:var(--alias)")
        @Expect(childFont.font.size,16.0)
        for(parentStyle in ["--a:var(--missing)","--a:var(--b);--b:var(--a)"]){
            let invalid=css.resolve(MermaidStyleElement("g"),inlineStyle:parentStyle)
            let fallback=css.resolve(MermaidStyleElement("text"),inherited:Some(invalid),inlineStyle:"--missing:blue;--b:blue;fill:var(--a,green)")
            @Expect(fallback.properties["fill"],"green")
        }
        for(parentStyle in ["--a:var(--missing,red)","--a:var(--b);--b:red"]){
            let computed=css.resolve(MermaidStyleElement("g"),inlineStyle:parentStyle)
            let inherited=css.resolve(MermaidStyleElement("text"),inherited:Some(computed),inlineStyle:"--missing:blue;--b:blue;fill:var(--a)")
            @Expect(inherited.properties["fill"],"red")
        }
        let local=css.resolve(MermaidStyleElement("text"),inherited:Some(parent),inlineStyle:"--b:blue;--a:var(--b);fill:var(--a)")
        @Expect(local.properties["fill"],"blue")
        let explicitInherit=css.resolve(MermaidStyleElement("text"),inherited:Some(parent),inlineStyle:"--b:blue;--a:inherit;fill:var(--a)")
        @Expect(explicitInherit.properties["fill"],"red")
        let paintedParent=css.resolve(MermaidStyleElement("g"),inlineStyle:"fill:red;--a:var(--missing,inherit);font-size:20px")
        let fallbackInherit=css.resolve(MermaidStyleElement("text"),inherited:Some(paintedParent),inlineStyle:"fill:var(--missing,inherit);font-size:var(--missing,inherit)")
        let inheritedAlias=css.resolve(MermaidStyleElement("text"),inherited:Some(paintedParent),inlineStyle:"fill:var(--a)")
        @Expect(fallbackInherit.properties["fill"],"red");@Expect(inheritedAlias.properties["fill"],"red")
        @Expect(fallbackInherit.font.size,20.0)
        let markup="<span style='--b:red;--a:var(--b)'><span style='--b:blue;color:var(--a)'>A</span></span>"
        let work=MermaidLabelLayout.prepareStyled(markup,MermaidLabelProfile(MermaidLabelSyntax.Plain),element(),css)
        let placed=MermaidLabelLayout.placeStyled(work,element(),x:10.0)
        @Expect(placed.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"red")
        @Expect(work.geometry.styledPlan.getOrThrow().rootStyle.customReadFacts().isEmpty(),true)
        @Expect(work.geometry.styledPlan.getOrThrow().atoms[0].style.customReadFacts().isEmpty(),true)
        @Expect(placed.styledPlan.getOrThrow().atoms[0].style.customReadFacts().isEmpty(),true)
        let aliasPending=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("text{--size:16px;--alias:var(--size);transform:translate(3px)}text[transform]{--size:24px}tspan{font-size:var(--alias)}"))
        @Expect(aliasPending.geometry.styledPlan.getOrThrow().atoms[0].style.font.size,16.0)
        @Expect(variableWarnings(aliasPending.geometry),1)
        let cyclePending=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan{--a:var(--b);--b:var(--a);font-size:var(--a,16px)}tspan[x='11']{--b:20px}"))
        @Expect(cyclePending.geometry.styledPlan.getOrThrow().atoms[0].style.font.size,16.0)
        @Expect(variableWarnings(cyclePending.geometry),1)
        let unrelatedCycle=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("tspan{--a:var(--b);--b:var(--a);font-size:16px}tspan[x='11']{--b:20px}"))
        @Expect(variableWarnings(unrelatedCycle.geometry),0)
        let dynamic=MermaidStyleResolver(MermaidRenderOptions().withCssVariables(true))
        let unknownParent=dynamic.resolve(MermaidStyleElement("g"),inlineStyle:"--a:var(--mmd-accent)")
        @Expect(unknownParent.properties.contains("--a"),false)
        let cannotRescue=dynamic.resolve(MermaidStyleElement("text"),inherited:Some(unknownParent),inlineStyle:"--mmd-accent:blue;fill:var(--a,green)")
        @Expect(cannotRescue.properties["fill"],"green")
        var hostWarning=false
        for(message in cannotRescue.unpositionedWarnings){if(message.contains("style.custom-property-host")){hostWarning=true}}
        @Expect(hostWarning,true)
        let host=HashMap<String,String>();host["--mmd-accent"]="red"
        let resolved=MermaidStyleResolver(MermaidRenderOptions(resolvedVariables:host).withCssVariables(true))
        let knownParent=resolved.resolve(MermaidStyleElement("g"),inlineStyle:"--a:var(--mmd-accent)")
        let knownChild=resolved.resolve(MermaidStyleElement("text"),inherited:Some(knownParent),inlineStyle:"--mmd-accent:blue;fill:var(--a)")
        @Expect(knownChild.properties["fill"],"red")
    }
    @TestCase
    func geometryReuseRebuildsRequestWorkAndTwoPlacementsNeverMutateEarlierOutput() {
        let host=PlacementCountingHost();let profile=MermaidLabelProfile(MermaidLabelSyntax.Literal)
        let first=MermaidLabelLayout.prepareStyled("AVATAR",profile,element(),resolver("tspan{fill:red}"),measurer:host)
        let measuredCalls=host.calls;@Expect(measuredCalls>0,true)
        let red=MermaidLabelLayout.placeStyled(first,element(),x:10.0)
        let redBytes=MermaidSvgText.write(red,x:10.0)
        let second=MermaidLabelLayout.prepareStyled("AVATAR",profile,element(),resolver("tspan{fill:blue}"),measurer:host,reuseGeometry:Some(first.geometry))
        @Expect(host.calls,measuredCalls)
        let blue=MermaidLabelLayout.placeStyled(second,element(),x:40.0,y:10.0)
        @Expect(host.calls,measuredCalls)
        @Expect(blue.geometryIdentity,red.geometryIdentity)
        @Expect(blue.styledPlan.getOrThrow().atoms[0].x,red.styledPlan.getOrThrow().atoms[0].x)
        @Expect(blue.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"blue")
        @Expect(MermaidSvgText.write(red,x:10.0),redBytes)
        @Expect(red.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"red")
    }
    @TestCase
    func baseAndDerivedFontFamiliesAreValidatedBeforeMetricsAndRetainTheirRealOrigin() {
        for(family in ["Arial;display:none","Arial;transform:translate(12px)"]){
            let invalid=MermaidStyleResolver(MermaidRenderOptions(),baseFont:MermaidFontStyle(family:family,lineHeight:1.5))
            let label=MermaidLabelLayout.measureStyled("AVATAR",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),invalid)
            @Expect(close(label.lines[0].width,59.265625),true)
            @Expect(label.styledPlan.getOrThrow().atoms[0].style.font.family,"Arial")
            @Expect(MermaidSvgText.write(label).contains(family),false)
            var count: Int64=0
            for(message in label.diagnostics){if(message.contains("style.font-family")){count++;@Expect(message.contains("[bytes"),false)}}
            @Expect(count,1)
        }
        for(family in ["\"Arial;display:none\", Arial","Arial\\;display\\:none, Arial","Arial, \"Courier New\", monospace","\"A,B\", Arial"]){
            let literal=MermaidStyleResolver(MermaidRenderOptions(),baseFont:MermaidFontStyle(family:family,lineHeight:1.5))
            let label=MermaidLabelLayout.measureStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),literal)
            for(message in label.diagnostics){@Expect(message.contains("style.font-family"),false)}
            @Expect(label.styledPlan.getOrThrow().rootStyle.properties.get("display")!=Some("none"),true)
        }
        let escaped=MermaidStyleResolver(MermaidRenderOptions(),baseFont:MermaidFontStyle(family:"\\41 rial, sans-serif",lineHeight:1.5))
        let known=MermaidLabelLayout.measureStyled("AVATAR",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),escaped)
        @Expect(close(known.lines[0].width,59.265625),true);@Expect(known.approximate,false)
        let source="---\nconfig:\n  fontFamily: 'Arial;display:none'\n---\nflowchart LR\nA-->B\n"
        let context=MermaidSourcePreprocessor().prepare(source)
        // Config keeps schema-accepted source bytes; the physical font consumer
        // rejects unsafe CSS without inventing a different configuration value.
        let declaration=context.declaration("fontFamily").getOrThrow()
        @Expect(context.config.fontFamily.getOrThrow(),"Arial;display:none")
        @Expect(context.diagnostics.size,0)
        let physical=mermaidThemeRoot(MermaidRenderOptions().withSourceContext(context),DiagramKind.Flowchart)
        @Expect(physical.font.family,"Arial")
        @Expect(physical.properties["font-family"].contains("display"),false)
        @Expect(physical.diagnostics.size,1)
        @Expect(physical.diagnostics[0].code,"style.font-family")
        @Expect(physical.diagnostics[0].span.startByte,declaration.span.getOrThrow().startByte)
        @Expect(physical.diagnostics[0].span.endByte,declaration.span.getOrThrow().endByte)
        let span=physical.diagnostics[0].span
        @Expect(source[span.startByte..span.endByte].contains("Arial;display:none"),true)
    }
    @TestCase
    func sameConfigStandaloneAdapterPlansExactlyTheMetadataChildrenItWrites() {
        let source="---\ntitle: Front caption\nconfig:\n  themeCSS: \"text:nth-child(3){fill:red}\"\n---\nflowchart LR\naccTitle: Accessible caption\naccDescr: Description\nA-->B\n"
        let parsed=MermaidRenderer().parseFlowchart(source)
        @Expect(parsed.hasErrors(),false)
        let options=MermaidRenderOptions(idPrefix:"placement").withSourceContext(parsed.context)
        let physical=MermaidSvgText.standaloneElement(options,width:200.0,height:120.0)
        @Expect(physical.index,3);@Expect(physical.count,3)
        @Expect(physical.previousSibling.getOrThrow().tag,"desc")
        let work=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),physical,MermaidStyleResolver(options))
        let placed=MermaidLabelLayout.placeStyled(work,physical,x:10.0,y:20.0)
        @Expect(placed.styledPlan.getOrThrow().rootStyle.properties["fill"],"red")
        let svg=MermaidSvgText.standalone(placed,options,width:200.0,height:120.0,x:10.0,y:20.0)
        @Expect(occurrences(svg,"<title"),1);@Expect(occurrences(svg,"<desc"),1)
        @Expect(svg.contains("Accessible caption</title>"),true);@Expect(svg.contains("Description</desc>"),true)
        @Expect(svg.contains("Front caption"),false);@Expect(svg.contains("aria-labelledby="),true)
        let plainOptions=MermaidRenderOptions(idPrefix:"placement")
        for(label in ["","   ","<b></b>"]){
            let root=MermaidSvgText.standaloneElement(plainOptions,width:200.0,height:120.0)
            let prepared=MermaidLabelLayout.prepareStyled(label,MermaidLabelProfile(MermaidLabelSyntax.Plain),root,MermaidStyleResolver(plainOptions))
            let output=MermaidSvgText.standalone(MermaidLabelLayout.placeStyled(prepared,root),plainOptions,width:200.0,height:120.0)
            @Expect(root.index,2);@Expect(root.count,2)
            @Expect(occurrences(output,"<title"),1);@Expect(occurrences(output,"<desc"),0)
            @Expect(output.contains("Mermaid label</title>"),true)
        }
        let emptyCaller=MermaidRenderOptions(idPrefix:"placement",title:Some(""))
        let emptyRoot=MermaidSvgText.standaloneElement(emptyCaller,width:200.0,height:120.0)
        let emptyWork=MermaidLabelLayout.prepareStyled("Visible",MermaidLabelProfile(MermaidLabelSyntax.Literal),emptyRoot,MermaidStyleResolver(emptyCaller))
        let cleared=MermaidSvgText.standalone(MermaidLabelLayout.placeStyled(emptyWork,emptyRoot),emptyCaller,width:200.0,height:120.0)
        @Expect(cleared.contains("-title\"></title>"),true)
        @Expect(cleared.contains("Mermaid label</title>"),false);@Expect(cleared.contains(">Visible</title>"),false)
        let emptySource=MermaidRenderer().parseFlowchart("flowchart LR\nA-->B\naccTitle:")
        @Expect(emptySource.context.metadata.accTitle,Some(""))
        let sourceEmptyOptions=MermaidRenderOptions(idPrefix:"placement",title:Some("Caller")).withSourceContext(emptySource.context)
        let sourceEmptyRoot=MermaidSvgText.standaloneElement(sourceEmptyOptions,width:200.0,height:120.0)
        let sourceEmptyWork=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),sourceEmptyRoot,MermaidStyleResolver(sourceEmptyOptions))
        let sourceCleared=MermaidSvgText.standalone(MermaidLabelLayout.placeStyled(sourceEmptyWork,sourceEmptyRoot),sourceEmptyOptions,width:200.0,height:120.0)
        @Expect(sourceCleared.contains("-title\"></title>"),true);@Expect(sourceCleared.contains(">Caller</title>"),false)
    }
    private func occurrences(text: String,token: String): Int64 {
        var count: Int64=0;var at: Int64=0
        while(let Some(found)<-text.indexOf(token,at)){count++;at=found+token.size}
        return count
    }
    @TestCase
    func logicalCellFactsAndRootUsedStyleProjectionShareTheMeasuredPass() {
        let work=MermaidLabelLayout.prepareStyled("AVATAR",MermaidLabelProfile(MermaidLabelSyntax.Literal),element(),
            resolver("text{text-anchor:middle;alignment-baseline:hanging}"))
        @Expect(close(work.logicalCellWidth,59.265625),true)
        @Expect(close(work.logicalCellHeight,24.0),true)
        @Expect(work.geometry.width>work.logicalCellWidth,true)
        let placed=MermaidLabelLayout.placeStyled(work,element(),x:100.0,y:30.0)
        let plan=placed.styledPlan.getOrThrow()
        @Expect(plan.rootStyle.properties["alignment-baseline"],"hanging")
        @Expect(mermaidStyledSvgCss(plan.rootStyle,"black",root:true).contains("alignment-baseline"),false)
        @Expect(mermaidStyledSvgCss(plan.atoms[0].style,"black").contains("alignment-baseline"),false)
        @Expect(close(plan.logicalCellWidth,work.logicalCellWidth),true)
        @Expect(plan.logicalInkBounds,work.logicalInkBounds)
    }
    @TestCase
    func approximateTextWarningsKeepLocalFreshOriginsAndNeverBecomeSyntaxErrors() {
        let unknown = MermaidStyleResolver(MermaidRenderOptions(),
            baseFont: MermaidFontStyle(family: "Unknown Source Warning Font"))
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Literal)
        let source = "0123456789 A0123A"
        let context = MermaidSourceContext(source, source, [MermaidSourceSegment(0, source.size, 0, source.size)],
            MermaidConfig(), MermaidMetadata(), [], 0, "UTC")
        let first = MermaidLabelLayout.prepareStyled("A", profile, element(), unknown,
            span: MermaidSourceSpan(11, 12))
        let reused = MermaidLabelLayout.prepareStyled("A", profile, element(), unknown,
            span: MermaidSourceSpan(16, 17), reuseGeometry: first.geometry)
        @Expect(first.geometry.approximate, true)
        @Expect(reused.geometry.approximate, true)
        @Expect(first.geometry.width, reused.geometry.width)
        @Expect(first.geometry.height, reused.geometry.height)
        var firstCount = 0
        for (message in context.formattedDiagnostics(first.geometry.diagnostics)) {
            @Expect(message.startsWith("error "), false)
            if (message.contains("text.geometry-approximate")) {
                firstCount++
                @Expect(message.startsWith("warning text.geometry-approximate [bytes 11..12]:"), true)
            }
        }
        var reuseCount = 0
        for (message in context.formattedDiagnostics(reused.geometry.diagnostics)) {
            @Expect(message.startsWith("error "), false)
            if (message.contains("text.geometry-approximate")) {
                reuseCount++
                @Expect(message.startsWith("warning text.geometry-approximate [bytes 16..17]:"), true)
                @Expect(message.contains("11..12"), false)
            }
        }
        @Expect(firstCount, 1)
        @Expect(reuseCount, 1)
        let unpositioned = MermaidLabelLayout.measureStyled("A", profile, element(), unknown)
        let legacy = MermaidLabelLayout.measure(MermaidLabelParser.parse("A", profile,
            font: MermaidFontStyle(family: "Unknown Source Warning Font")))
        for (measured in [unpositioned, legacy]) {
            var count = 0
            for (message in context.formattedDiagnostics(measured.diagnostics)) {
                @Expect(message.startsWith("error "), false)
                if (message.contains("text.geometry-approximate")) {
                    count++
                    @Expect(message.startsWith("warning text.geometry-approximate:"), true)
                    @Expect(message.contains("[bytes"), false)
                }
            }
            @Expect(count, 1)
        }
    }
}
