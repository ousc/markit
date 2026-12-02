package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.{MermaidRenderOptions,MindmapNodeShape}
import mermaid4cj.layout.{MindmapLayout,mindmapCloudBoundary,mindmapCloudPath}
@Test
@Tag[MindmapCloudBoundary]
class MindmapCloudBoundaryTests {
    private func close(a:Float64,b:Float64):Bool{return a>=b-0.000001&&a<=b+0.000001}
    @TestCase
    func cloudRayAnchorsMeetTheBrowserCheckedArcContourInEveryDirectionAndScale(){
        let cases:Array<(Float64,Float64,Float64,Float64,Float64,Float64)>=[
            (109.792,72.0,1.0,0.0,57.90245116343617,0.0),
            (109.792,72.0,-1.0,0.0,-51.10928144658539,0.0),
            (109.792,72.0,0.0,1.0,0.0,36.0),
            (109.792,72.0,0.0,-1.0,0.0,-31.258467529044246),
            (109.792,72.0,1.0,1.0,35.96706595141943,35.96706595141943),
            (109.792,72.0,-1.0,1.0,-36.18729994754945,36.18729994754945),
            (109.792,72.0,1.0,-1.0,28.102485999167893,-28.102485999167893),
            (109.792,72.0,-1.0,-1.0,-29.462145851385053,-29.462145851385053),
            (54.896,36.0,1.0,0.0,28.951225581718084,0.0),
            (54.896,36.0,-1.0,0.0,-25.554640723292696,0.0),
            (54.896,36.0,0.0,1.0,0.0,18.0),
            (54.896,36.0,0.0,-1.0,0.0,-15.629233764522123),
            (219.584,144.0,1.0,0.0,115.80490232687234,0.0),
            (219.584,144.0,-1.0,0.0,-102.21856289317078,0.0),
            (219.584,144.0,0.0,1.0,0.0,72.0),
            (219.584,144.0,0.0,-1.0,0.0,-62.51693505808849)]
        @Expect(mindmapCloudPath(109.792,72.0),"M -35.096000,36.000000 A 19.800000,19.800000 0 0 1 -43.016000,-3.600000 A 23.056320,25.200000 0 0 1 -5.489600,-25.920000 A 21.958400,22.320000 0 0 1 34.035520,-15.120000 A 20.790000,20.790000 0 0 1 35.096000,36.000000 Z")
        for((width,height,dx,dy,x,y)in cases){
            let point=mindmapCloudBoundary(width,height,dx,dy)
            @Expect(close(point.x,x),true);@Expect(close(point.y,y),true)
        }
    }
    @TestCase
    func actualShapesMindmapUsesTheContourAtBothCloudConnections(){
        let source="mindmap\n  root((Root))\n    square[Square]\n      round(Round)\n    circle((Circle))\n      bang))Bang((\n    cloud)Cloud(\n      hex{{Hexagon}}\n"
        let renderer=MermaidRenderer()
        for((input,expectedEdges)in [(source,2),("mindmap\n  root((Root))\n    cloud)Cloud(\n      hex{{Hexagon}}\n",2),
            ("mindmap\n  root)Cloud(\n    child[Square]\n",1)]){
        let parsed=renderer.parseMindmap(input)
        @Expect(parsed.hasErrors(),false)
        let layout=MindmapLayout().layout(parsed.diagram,MermaidRenderOptions())
        var checked:Int64=0
        for(edge in layout.edges){
            for(node in layout.nodes){
                if(node.label!="Cloud"){continue}
                if(edge.source==node.id){
                    let point=edge.points[0];let expected=mindmapCloudBoundary(node.width,node.height,
                        if(edge.points[edge.points.size-1].x<node.x){-1.0}else{1.0},0.0)
                    @Expect(close(point.x-node.x,expected.x),true);@Expect(close(point.y-node.y,expected.y),true);checked++
                }
                if(edge.target==node.id){
                    let point=edge.points[edge.points.size-1];let expected=mindmapCloudBoundary(node.width,node.height,
                        if(edge.points[0].x<node.x){-1.0}else{1.0},0.0)
                    @Expect(close(point.x-node.x,expected.x),true);@Expect(close(point.y-node.y,expected.y),true);checked++
                }
            }
        }
        @Expect(checked,expectedEdges)
        let result=renderer.renderSvg(input,options:MermaidRenderOptions(idPrefix:"cloud-boundary",nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(result.supported,true)
        @Expect(result.svg.contains("node-bkg"),true)
        }
    }
}
