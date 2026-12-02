package mermaid4cj.tests

import std.math.abs
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.StateDiagramParser
import mermaid4cj.layout.{StateLayoutPlan,layoutStateDiagram}
import mermaid4cj.svg.StateSvgWriter

private func stateLoopTestPlan(source:String):(StateParseResult,MermaidRenderOptions,StateLayoutPlan){
    let parsed=StateDiagramParser().parse(source)
    if(parsed.hasErrors()){throw IllegalStateException(String.join(parsed.diagnostics,delimiter:"\n"))}
    let options=MermaidRenderOptions().withSourceContext(parsed.context)
    return(parsed,options,layoutStateDiagram(parsed.diagram,options))
}

@Test
@Tag[MermaidStateLayout]
class MermaidStateLoopFontTests {
    @TestCase
    func selfLoopReservesSymmetricSpaceAndKeepsOriginalRoutesAndPhysicalBody(){
        let p=stateLoopTestPlan("stateDiagram-v2\nA --> A: repeat\n")[2]
        let node=p.edges[0].graph.source
        let room=26.0+p.edges[0].label.width+12.0
        @Expect(p.edges.size,1)
        @Expect(p.geometry.routes.size,1)
        @Expect(p.nodes[node].naturalWidth,56.0)
        @Expect(abs(p.origins[node].x-8.0-room)<0.01)
        @Expect(abs(p.origins[node].y-8.0)<0.01)
        @Expect(abs(p.geometry.bounds.width-(56.0+2.0*room+16.0))<0.01)
        @Expect(p.geometry.bounds.height,60.0)
        @Expect(p.geometry.statistics.edgeCount,0)
        @Expect(p.geometry.statistics.adjacencySlots,0)
        @Expect(p.loops[0].isSome())
        if(let Some(loop)<-p.loops[0]){
            @Expect(abs(loop.firstControl.x-loop.source.x-26.0)<0.01)
            @Expect(abs(loop.target.y-loop.source.y-16.0)<0.01)
            @Expect(abs(loop.labelCenter.x-(p.origins[node].x+56.0+26.0+4.0+(p.edges[0].label.width+12.0)/2.0))<0.01)
        }
        let horizontal=stateLoopTestPlan("stateDiagram-v2\ndirection LR\nA --> A: first\nA --> A: second\n")[2]
        @Expect(horizontal.edges.size,2)
        @Expect(horizontal.loops.size,2)
        if(let Some(a)<-horizontal.loops[0]){
            if(let Some(b)<-horizontal.loops[1]){
                @Expect(abs(a.firstControl.y-a.source.y-26.0)<0.01)
                @Expect(abs(b.firstControl.y-b.source.y-34.0)<0.01)
                @Expect(b.labelCenter.y>a.labelCenter.y)
            }
        }
        let compound=stateLoopTestPlan("stateDiagram-v2\nstate Active {\nA --> B\n}\nActive --> Active: again\nnote right of Active: attached\n")[2]
        var loops:Int64=0
        for(i in 0..compound.edges.size){
            if(compound.edges[i].graph.source==compound.edges[i].graph.target){
                loops++
                @Expect(compound.loops[i].isSome())
                let owner=compound.edges[i].graph.source
                for(j in 0..compound.nodes.size){
                    if(compound.nodes[j].parent==Some(owner)){
                        @Expect(compound.geometry.nodes[j].x>=compound.geometry.nodes[owner].x)
                        @Expect(compound.geometry.nodes[j].y>=compound.geometry.nodes[owner].y)
                    }
                }
            }
        }
        @Expect(loops,1)
    }

    @TestCase
    func physicalSvgRootEmitsTheSameComputedFontAsItsFinalFacet(){
        let host=MermaidConfig();host.fontSize=22.5;host.fontFamily="Arial"
        let parsed=StateDiagramParser().parse("stateDiagram-v2\nA --> B\n",options:MermaidParseOptions(config:host))
        @Expect(!parsed.hasErrors())
        let options=MermaidRenderOptions().withSourceContext(parsed.context)
        let plan=layoutStateDiagram(parsed.diagram,options)
        @Expect(plan.rootStyle.font.size,22.5)
        let written=StateSvgWriter().writeResult(parsed.diagram,options)
        @Expect(written.supported)
        let root=written.svg.split(">")[0]
        @Expect(root.contains("font-size:22.5px"))
        @Expect(root.contains("font-family:"))
    }
}
