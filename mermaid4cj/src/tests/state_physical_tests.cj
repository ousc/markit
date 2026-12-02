package mermaid4cj.tests

import std.math.abs
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.layout.{GraphPoint,StateLayoutKind,StateShapeBody,layoutStateDiagram,stateShapePort}
import mermaid4cj.parser.StateDiagramParser
import mermaid4cj.svg.StateSvgWriter

private class StatePhysicalCountingMeasurer <: MermaidTextMeasurer {
    var calls:Int64=0
    let base=DefaultMermaidTextMeasurer()
    public func cacheIdentity():?String{return Some("state-physical-font-v1")}
    public func measureText(text:String):Float64{calls++;return base.measureText(text)}
    public func countLines(text:String):Int64{return base.countLines(text)}
    public func measureText(text:String,style:MermaidFontStyle):MermaidTextMetrics{
        calls++;return base.measureText(text,style)
    }
}
private func statePhysicalMessage(messages:Array<String>,part:String):Bool {
    for(message in messages){if(message.contains(part)){return true}}
    return false
}

@Test
@Tag[Mermaid4cj]
class MermaidStatePhysicalOutputTests {
    @TestCase
    func svgShapeDimensionsAndTranslationAreRealGraphInputs() {
        let parsed=StateDiagramParser().parse("stateDiagram-v2\nA --> B\nstyle A width:180px,height:60px,transform:translate(32px)\n")
        @Expect(!parsed.hasErrors())
        let options=MermaidRenderOptions(idPrefix:"state-physical-size").withSourceContext(parsed.context)
        let plan=layoutStateDiagram(parsed.diagram,options)
        var author:Int64= -1
        for(i in 0..plan.nodes.size){if(let Some(node)<-plan.nodes[i].source.sourceNode){if(node.id=="A"){author=i}}}
        @Expect(author>=0)
        if(author>=0){
            let shape=plan.physical[author].spec
            match(shape.parts[0].body){
                case StateShapeBody.Rectangle(rect)=>@Expect(rect.width,180.0);@Expect(rect.height,60.0)
                case _=>@Expect(false)
            }
            @Expect(shape.parts[0].matrix.e,32.0)
            @Expect(shape.labelAnchor.x,122.0)
            @Expect(shape.labelAnchor.y,30.0)
            @Expect(plan.nodes[author].graph.width>=180.0)
            let port=plan.geometry.routes[0].points[0]
            let origin=plan.origins[author]
            @Expect(port.x>=origin.x+32.0&&port.x<=origin.x+212.0)
            @Expect(port.y>=origin.y&&port.y<=origin.y+60.0)
            let corner=stateShapePort(shape,origin,GraphPoint(origin.x+32.0,origin.y+60.0))
            let dx=(corner.x-origin.x-42.0)/10.0
            let dy=(corner.y-origin.y-50.0)/10.0
            @Expect(dx<0.0&&dy>0.0)
            @Expect(abs(dx*dx+dy*dy-1.0)<0.000001)
        }
        let result=StateSvgWriter().writeResult(parsed.diagram,options)
        @Expect(result.supported)
        @Expect(result.svg.contains("width=\"180\""))
        @Expect(result.svg.contains("matrix(1,0,0,1,32,0)"))
    }
    @TestCase
    func rotatedNonuniformCircleAttachmentUsesItsTrueEllipse() {
        let config=MermaidConfig()
        config.themeCSS=Some("#state-physical-ellipse-state-node-0 circle {transform:rotate(30deg) scale(2,1);transform-origin:center;transform-box:fill-box}")
        let parsed=StateDiagramParser().parse("stateDiagram-v2\n[*] --> A\n",options:MermaidParseOptions(config:config))
        @Expect(!parsed.hasErrors())
        let plan=layoutStateDiagram(parsed.diagram,MermaidRenderOptions(idPrefix:"state-physical-ellipse").withSourceContext(parsed.context))
        @Expect(plan.nodes[0].kind,StateLayoutKind.Start)
        let point=plan.geometry.routes[0].points[0]
        let origin=plan.origins[0]
        match(plan.physical[0].spec.parts[0].body){
            case StateShapeBody.Circle(circle)=>
                let dx=point.x-origin.x-circle.cx;let dy=point.y-origin.y-circle.cy
                let localX=0.8660254037844386*dx+0.5*dy
                let localY= -0.5*dx+0.8660254037844386*dy
                let equation=(localX/(2.0*circle.radius))*(localX/(2.0*circle.radius))+
                    (localY/circle.radius)*(localY/circle.radius)
                @Expect(abs(equation-1.0)<0.000001)
            case _=>@Expect(false)
        }
    }
    @TestCase
    func singularShapeTransformKeepsCollapsedInkAndHonestWarning() {
        let config=MermaidConfig()
        config.themeCSS=Some("circle {transform:scale(0,1);transform-origin:center;transform-box:fill-box}")
        let parsed=StateDiagramParser().parse("stateDiagram-v2\n[*] --> A\n",options:MermaidParseOptions(config:config))
        @Expect(!parsed.hasErrors())
        let options=MermaidRenderOptions(idPrefix:"state-physical-singular").withSourceContext(parsed.context)
        let plan=layoutStateDiagram(parsed.diagram,options)
        let part=plan.physical[0].spec.parts[0]
        @Expect(part.matrix.a,0.0)
        let result=StateSvgWriter().writeResult(parsed.diagram,options)
        @Expect(result.supported)
        @Expect(statePhysicalMessage(result.diagnostics,"Singular2D transform"))
        @Expect(!statePhysicalMessage(result.diagnostics,"bytes0..0"))
    }
    @TestCase
    func unseededRoughGeometryIsStableAcrossFreshPaintOnlyRequests() {
        let config=MermaidConfig();config.look=Some("handDrawn");config.handDrawnSeed=Some(0.0)
        let parsed=StateDiagramParser().parse("stateDiagram-v2\nA --> B: Edge\n",options:MermaidParseOptions(config:config))
        @Expect(!parsed.hasErrors())
        let measurer=StatePhysicalCountingMeasurer();let writer=StateSvgWriter()
        let red=writer.writeResult(parsed.diagram,MermaidRenderOptions(idPrefix:"state-rough-reuse",textMeasurer:measurer,
            tokens:ThemeTokens(surface:"#ff0000")).withSourceContext(parsed.context))
        @Expect(red.supported);@Expect(measurer.calls>0)
        @Expect(red.svg.contains("state-rough-outline"));@Expect(red.svg.contains("state-rough-fill"))
        measurer.calls=0
        let blue=writer.writeResult(parsed.diagram,MermaidRenderOptions(idPrefix:"state-rough-reuse",textMeasurer:measurer,
            tokens:ThemeTokens(surface:"#0000ff")).withSourceContext(parsed.context))
        @Expect(blue.supported);@Expect(measurer.calls,0)
        @Expect(red.svg.replace("#ff0000","#0000ff"),blue.svg)
    }
    @TestCase
    func defaultChoiceUsesBalancedBranchesInEveryDirection() {
        for(direction in ["TB","BT","LR","RL"]){
            let parsed=StateDiagramParser().parse("stateDiagram-v2\ndirection "+direction+"\nstate choose <<choice>>\n[*] --> choose\nchoose --> A: yes\nchoose --> B: no\n")
            @Expect(!parsed.hasErrors())
            let plan=layoutStateDiagram(parsed.diagram,MermaidRenderOptions(idPrefix:"state-choice-balanced").withSourceContext(parsed.context))
            var choose:Int64= -1;var a:Int64= -1;var b:Int64= -1
            for(i in 0..plan.nodes.size){if(let Some(node)<-plan.nodes[i].source.sourceNode){
                if(node.id=="choose"){choose=i}else if(node.id=="A"){a=i}else if(node.id=="B"){b=i}
            }}
            @Expect(choose>=0&&a>=0&&b>=0)
            if(choose>=0&&a>=0&&b>=0){
                let horizontal=direction=="LR"||direction=="RL"
                let cross={i:Int64=>let box=plan.geometry.nodes[i];if(horizontal){box.y+box.height/2.0}else{box.x+box.width/2.0}}
                @Expect(abs(cross(choose)-(cross(a)+cross(b))/2.0)<0.01)
                @Expect(abs(cross(a)-cross(b))>40.0)
                @Expect(plan.geometry.routes[1].labelCenter.isSome())
                @Expect(plan.geometry.routes[2].labelCenter.isSome())
            }
        }
    }

}
