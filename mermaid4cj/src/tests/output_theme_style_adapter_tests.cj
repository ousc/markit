package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.*
import mermaid4cj.core.*
private class ThemeAdapterMeter <: MermaidTextMeasurer {
    var calls: Int64=0
    public func measureText(value: String): Float64 {return DefaultMermaidTextMeasurer().measureText(value)}
    public func countLines(value: String): Int64 {return DefaultMermaidTextMeasurer().countLines(value)}
    public func cacheIdentity(): ?String {return Some("theme-adapter-meter-v1")}
    public func shapingPolicy(): MermaidTextShaping {return MermaidTextShaping.Auto}
    public func measureText(value: String,font: MermaidFontStyle,weight: Float64,policy: MermaidTextShaping): MermaidTextMetrics {
        calls++;return DefaultMermaidTextMeasurer().measureText(value,font,weight,policy)
    }
}
@Test
@Tag[MermaidThemeStyleAdapter]
class MermaidThemeStyleAdapterTests {
    @TestCase
    func relativeTextPresentationIsResolvedOnceFromThePhysicalRoot() {
        let options=MermaidRenderOptions(idPrefix:"theme-adapter")
        let text=MermaidSvgText.standaloneElement(options,width:300.0,height:120.0)
        let resolver=MermaidStyleResolver(options)
        let root=HashMap<String,String>();root["font-family"]="Arial";root["font-size"]="20px"
        let inherited=resolver.resolveThemePresentation(text.parent.getOrThrow(),properties:root,
            declarations:HashMap<String,Array<MermaidConfigDeclaration>>())
        let values=HashMap<String,String>();values["font-size"]="150%";values["fill"]="red"
        let element=MermaidStyleElement(text.tag,id:text.id,classes:text.classes,attributes:values,
            parent:text.parent,previousSibling:text.previousSibling,index:text.index,count:text.count)
        let work=MermaidLabelLayout.prepareStyled("AVATAR",MermaidLabelProfile(MermaidLabelSyntax.Literal),element,resolver,
            inherited:Some(inherited),presentationDeclarations:Some(HashMap<String,Array<MermaidConfigDeclaration>>()))
        let placed=MermaidLabelLayout.placeStyled(work,text,x:10.0)
        @Expect(inherited.font.size,20.0)
        @Expect(work.geometry.styledPlan.getOrThrow().rootStyle.font.size,30.0)
        @Expect(placed.styledPlan.getOrThrow().atoms[0].style.font.size,30.0)
        @Expect(placed.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"red")
        @Expect(MermaidSvgText.standalone(placed,options,width:300.0,height:120.0,x:10.0).contains("font-size:30px"),true)
    }
    @TestCase
    func presentationWarningsUseOnlyOneActualPropertyOrigin() {
        let source="fontFamily: Arial;display:none\nfontSize: 16\n"
        let familyAt=source.indexOf("Arial").getOrThrow();let familyEnd=source.indexOf("\n").getOrThrow()
        let family=MermaidConfigDeclaration(MermaidConfigOrigin.Frontmatter,"fontFamily",span:Some(MermaidSourceSpan(familyAt,familyEnd)))
        let size=MermaidConfigDeclaration(MermaidConfigOrigin.Frontmatter,"fontSize",span:Some(MermaidSourceSpan(familyEnd+11,source.size-1)))
        let properties=HashMap<String,String>();properties["font-family"]="Arial;display:none"
        let facts=HashMap<String,Array<MermaidConfigDeclaration>>();facts["font-family"]=[family]
        let resolver=MermaidStyleResolver(MermaidRenderOptions())
        let single=resolver.resolveThemePresentation(MermaidStyleElement("text"),properties:properties,declarations:facts)
        @Expect(single.diagnostics.size,1);@Expect(single.diagnostics[0].span.startByte,familyAt)
        @Expect(single.diagnostics[0].span.endByte,familyEnd);@Expect(single.font.family,"Arial")
        facts["font-family"]=[family,size]
        let multiple=resolver.resolveThemePresentation(MermaidStyleElement("text"),properties:properties,declarations:facts)
        @Expect(multiple.diagnostics.isEmpty(),true);@Expect(multiple.unpositionedWarnings.size,1)
        facts.clear()
        let host=resolver.resolveThemePresentation(MermaidStyleElement("text"),properties:properties,declarations:facts)
        @Expect(host.diagnostics.isEmpty(),true);@Expect(host.unpositionedWarnings.size,1)
        let paint=HashMap<String,String>();paint["fill"]="color(display-p3 1 0 0)"
        let converted=resolver.resolveThemePresentation(MermaidStyleElement("text"),properties:paint,declarations:facts)
        @Expect(converted.properties["fill"],"rgba(255,0,0,1)")
        let raw="lineColor: light-dark(red,blue)\n"
        let start=raw.indexOf("light-dark").getOrThrow()
        let paintOrigins=HashMap<String,Array<MermaidConfigDeclaration>>()
        paintOrigins["fill"]=[MermaidConfigDeclaration(MermaidConfigOrigin.Frontmatter,"themeVariables.lineColor",
            span:Some(MermaidSourceSpan(start,raw.size-1)))]
        paint["fill"]="light-dark(red,blue)";var rejected=false
        try{resolver.resolveThemePresentation(MermaidStyleElement("text"),properties:paint,declarations:paintOrigins)}
        catch(failure:IllegalArgumentException){rejected=failure.message.contains("style.paint [bytes "+start.toString()+".."+(raw.size-1).toString()+"]")}
        @Expect(rejected,true)
    }
    @TestCase
    func requestDeclarationArraysAreClonedAndPaintOnlyReuseDoesNotMeasure() {
        let options=MermaidRenderOptions(idPrefix:"theme-adapter")
        let text=MermaidSvgText.standaloneElement(options,width:300.0,height:120.0)
        let source="Arial;display:none\nA\n";let span=MermaidSourceSpan(0,18)
        let declaration=MermaidConfigDeclaration(MermaidConfigOrigin.Frontmatter,"fontFamily",span:Some(span))
        let origins=HashMap<String,Array<MermaidConfigDeclaration>>();origins["font-family"]=[declaration]
        let bad=HashMap<String,String>();bad["font-family"]="Arial;display:none";bad["fill"]="red"
        let actual=MermaidStyleElement(text.tag,id:text.id,classes:text.classes,attributes:bad,parent:text.parent,
            previousSibling:text.previousSibling,index:text.index,count:text.count)
        let resolver=MermaidStyleResolver(options);let meter=ThemeAdapterMeter()
        let work=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),actual,resolver,
            measurer:meter,span:Some(MermaidSourceSpan(source.size-2,source.size-1)),presentationDeclarations:Some(origins))
        origins["font-family"][0]=MermaidConfigDeclaration(MermaidConfigOrigin.Host,"fontFamily")
        let placed=MermaidLabelLayout.placeStyled(work,text,x:10.0)
        @Expect(placed.diagnostics.size,2)
        @Expect(placed.diagnostics[1].contains("Text geometry is approximate"),true)
        @Expect(placed.diagnostics[0].contains("bytes 0..18"),true)
        let count=meter.calls
        let changed=bad.clone();changed["fill"]="blue"
        let secondElement=MermaidStyleElement(text.tag,id:text.id,classes:text.classes,attributes:changed,parent:text.parent,
            previousSibling:text.previousSibling,index:text.index,count:text.count)
        let second=MermaidLabelLayout.prepareStyled("A",MermaidLabelProfile(MermaidLabelSyntax.Literal),secondElement,resolver,
            measurer:meter,reuseGeometry:Some(work.geometry),presentationDeclarations:Some(origins))
        @Expect(meter.calls,count)
        let next=MermaidLabelLayout.placeStyled(second,text,x:40.0)
        @Expect(next.diagnostics.size,2);@Expect(next.diagnostics[0].contains("[bytes"),false)
        @Expect(next.diagnostics[1].contains("Text geometry is approximate"),true)
        @Expect(placed.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"red")
        @Expect(next.styledPlan.getOrThrow().atoms[0].style.properties["fill"],"blue")
        @Expect(MermaidSvgText.write(placed,x:10.0).contains("font-family:Arial"),true)
    }
}
