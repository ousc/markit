package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument}
import std.collection.{ArrayList,HashMap}
import std.convert.*
import std.math.{ceil,sqrt}
import std.regex.Regex

// Wardley map parser and renderer. The data model deliberately keeps source coordinates
// as percentages, matching the renderer’s builder contract.
internal class WardleyNode {
    WardleyNode(let id:String, let label:String, let x:Float64, let y:Float64, let kind:String) {}
    var strategy=""
    var inertia=false
    var evolveTo: ?Float64=None
    var hasOffset=false
    var labelDx=0.0
    var labelDy=0.0
}
internal class WardleyLink {
    WardleyLink(let source:String, let target:String, let label:String, let flow:String, let dashed:Bool) {}
}
internal class WardleyMap {
    let nodes=ArrayList<WardleyNode>()
    let links=ArrayList<WardleyLink>()
    let stages=ArrayList<String>()
    let bounds=ArrayList<Float64>()
    let notes=ArrayList<(String,Float64,Float64)>()
    let annotations=ArrayList<(Int64,String,Float64,Float64)>()
    let forces=ArrayList<(String,Float64,Float64,Bool)>()
    var annotationsBox: ?(Float64,Float64)=None
    var hasSize=false
    var width=900.0
    var height=600.0
    var title=""
}
private func wardNum(s:String):Float64 {
    let v=Float64.parse(s.trimAscii())
    return if(v<=1.0){v*100.0}else{v}
}
private func wardName(s:String):String { let v=s.trimAscii(); return if(v.size>=2 && v[0]==b'"' && v[v.size-1]==b'"'){v[1..v.size-1]}else{v} }
private func wardNode(m:WardleyMap,name:String,x:String,y:String,kind:String):Unit {
    let id=wardName(name); if(id.isEmpty()){return}; m.nodes.add(WardleyNode(id,id,wardNum(x),wardNum(y),kind))
}
internal func wardleyRead(source:String):WardleyMap {
    let m=WardleyMap(); var section=""; var pipelineParent=""
    let coord=Regex("^\\s*(anchor|component)\\s+(.+?)\\s+\\[([^,]+),\\s*([^\\]]+)\\]")
    let link=Regex("^\\s*([^ -][^ ]*)\\s*(?:-([^-]*?)->|-->|-\\.->)\\s*([^;]+?)(?:;\\s*(.*))?$")
    for(raw in source.split("\n",removeEmpty:false)){
        let line=raw.trimAscii(); if(line.isEmpty() || line.startsWith("%%")){continue}
        // the renderer’s WARDLEY_NUMBER token requires a decimal point for coordinates.
        if((line.toAsciiLower().startsWith("anchor ") || line.toAsciiLower().startsWith("component ")) && line.contains("[") && !line[line.indexOf("[").getOrThrow()..].contains(".")){throw IllegalArgumentException("Expected decimal Wardley coordinate")}
        if(line.runes().iterator().any({r=>UInt32(r)>127}) && (line.toAsciiLower().startsWith("anchor ") || line.toAsciiLower().startsWith("component ") || line.contains("->"))){throw IllegalArgumentException("Wardley identifiers must use ASCII names")}
        let low=line.toAsciiLower()
        if(low=="wardley-beta"){continue}
        if(low.startsWith("pipeline ")){var p=line[9..].trimAscii();if(p.endsWith("{")){p=p[..p.size-1].trimAscii()};if(wardFind(m.nodes,p).isNone()){throw IllegalArgumentException("Pipeline parent must reference a component")};pipelineParent=wardName(p);continue}
        if(line=="}"){pipelineParent="";continue}
        if(low.startsWith("title:")){m.title=wardName(line[6..]);continue}
        if(low.startsWith("title ")){m.title=wardName(line[6..]);continue}
        if(low.startsWith("evolution")){
            section="evolution"
            let stages=line[9..].trimAscii().split("->",removeEmpty:true)
            for(stage in stages){
                let parts=stage.trimAscii().split("@",removeEmpty:false)
                if(!parts[0].trimAscii().isEmpty()){m.stages.add(parts[0].trimAscii());if(parts.size>1){m.bounds.add(wardNum(parts[1])/100.0)}}
            }
            continue
        }
        if(low.startsWith("size")){let q=Regex("^size\\s*\\[([^,]+),\\s*([^\\]]+)\\]").find(line);if(let Some(v)<-q){let p=v.matchString();let b=p.indexOf("[").getOrThrow();let c=p.indexOf(",").getOrThrow();let e=p.indexOf("]").getOrThrow();m.hasSize=true;m.width=Float64.parse(p[b+1..c]);m.height=Float64.parse(p[c+1..e])};continue}
        if(low.startsWith("evolve ")){let p=line.split(" ",removeEmpty:true);if(p.size>=3){wardFind(m.nodes,wardName(p[1])).map({n=>n.evolveTo=Some(wardNum(p[2]))})};continue}
        if(low.startsWith("note ")){let q=Regex("^note\\s+(.+?)\\s+\\[([^,]+),\\s*([^\\]]+)\\]").find(line);if(let Some(v)<-q){let z=v.matchString();let b=z.indexOf("[").getOrThrow();let xy=z[b+1..z.size-1].split(",",removeEmpty:true);m.notes.add((wardName(z[5..b].trimAscii()),wardNum(xy[1]),wardNum(xy[0])))};continue}
        if(low.startsWith("annotation ")){let q=Regex("^annotation\\s+([0-9]+),\\s*\\[([^,]+),\\s*([^\\]]+)\\]\\s+(.+)$").find(line);if(let Some(v)<-q){let z=v.matchString();let b=z.indexOf("[").getOrThrow();let close=z.indexOf("]").getOrThrow();let comma=z.indexOf(",").getOrThrow();let xy=z[b+1..close].split(",",removeEmpty:true);m.annotations.add((Int64.parse(z[11..comma]),wardName(z[close+1..].trimAscii()),wardNum(xy[1]),wardNum(xy[0])))};continue}
        if(low.startsWith("annotations ")){
            if(m.annotationsBox.isNone() && let Some(start)<-line.indexOf("[") && let Some(end)<-line.indexOf("]")){
                let pair=line[start+1..end].split(",")
                if(pair.size==2){m.annotationsBox=Some((wardNum(pair[1]),wardNum(pair[0])))}
            }
            continue
        }
        if(low.startsWith("accelerator ") || low.startsWith("deaccelerator ")){let slow=low.startsWith("deaccelerator");let q=Regex("^[a-z]+\\s+(.+?)\\s+\\[([^,]+),\\s*([^\\]]+)\\]").find(line);if(let Some(v)<-q){let z=v.matchString();let b=z.indexOf("[").getOrThrow();let xy=z[b+1..z.size-1].split(",",removeEmpty:true);m.forces.add((wardName(z[z.indexOf(" ").getOrThrow()+1..b].trimAscii()),wardNum(xy[1]),wardNum(xy[0]),slow))};continue}
        if(low.startsWith("anchor") || low.startsWith("component")){
            if(let Some(q)<-coord.find(line)){let z=q.matchString();let b=z.indexOf("[").getOrThrow();let head=z[..b].trimAscii();let xy=z[b+1..z.size-1].split(",",removeEmpty:true);let kind=if(low.startsWith("anchor")){"anchor"}else{"component"};let name=head[kind.size..].trimAscii();wardNode(m,name,xy[1],xy[0],kind)
            if(let Some(offset)<-low.indexOf("label [")){
                let tail=line[offset+7..]
                if(let Some(end)<-tail.indexOf("]")){
                    let off=tail[..end].split(",")
                    if(off.size==2){let n=m.nodes[m.nodes.size-1];n.hasOffset=true;n.labelDx=Float64.parse(off[0].trimAscii());n.labelDy=Float64.parse(off[1].trimAscii())}
                }
            }
            if(kind=="component"){if(low.contains("inertia")){let n=wardFind(m.nodes,wardName(name));n.map({v=>v.inertia=true});};for(s in ["build","buy","outsource","market"]){if(low.contains("("+s+")")){wardFind(m.nodes,wardName(name)).map({v=>v.strategy=s})}}};continue}
        }
        if(!pipelineParent.isEmpty() && low.startsWith("component ")){let q=Regex("^component\\s+(.+?)\\s*\\[([^\\]]+)\\]").find(line);if(let Some(v)<-q){let z=v.matchString();let b=z.indexOf("[").getOrThrow();let p=z[b+1..z.size-1];let parent=wardFind(m.nodes,pipelineParent);let y=parent.map({n=>n.y}).getOrDefault({=>50.0});m.nodes.add(WardleyNode(pipelineParent+"_"+z[10..b].trimAscii(),z[10..b].trimAscii(),wardNum(p),y,"pipeline"))};continue}
        if(section=="evolution" && line.contains("@")){for(v in line.split(" ",removeEmpty:true)){if(v.contains("@")){let q=v.split("@");m.stages.add(q[0]);m.bounds.add(wardNum(q[1])/100.0)}};continue}
        if(line.contains("->") || line.contains("+>") || line.contains("+<") || line.contains("+'")){let dashed=false;let quoted=Regex("\\+'[^']*'<>|\\+'[^']*'<|\\+'[^']*'>");let clean=quoted.replaceAll(line,"->").replace("-.->","->").replace("-->","->").replace("+<>","->").replace("+<","->").replace("+>","->");let sides=clean.split("->",removeEmpty:true);if(sides.size>=2){let from=wardName(sides[0]);let right=sides[1];let semi=right.indexOf(";");let to=if(let Some(at)<-semi){wardName(right[..at])}else{wardName(right)};let label=if(let Some(q)<-quoted.find(line)){let raw=q.matchString();let stop=raw.lastIndexOf("'").getOrThrow();raw[2..stop]}else if(let Some(at)<-semi){wardName(right[at+1..])}else{""};let flow=if(line.contains("<>")||line.contains("+<>")||line.contains("'<>")){"bidirectional"}else if(line.contains("+<")||line.contains("'<")){"backward"}else if(line.contains("+")){"forward"}else{""};m.links.add(WardleyLink(from,to,label,flow,dashed))}}else{throw IllegalArgumentException("Unexpected Wardley statement")}
    }
    return m
}
private func wardFind(nodes:ArrayList<WardleyNode>,id:String):?WardleyNode {
    for(n in nodes){if(n.id==id){return Some(n)}}
    return None
}
internal func prepareWardley(context:MermaidSourceContext):MermaidPreparedRender {
    let kind=DiagramKind.Wardley
    try {
        let m=wardleyRead(context.body)
        if(m.title.isEmpty()){m.title=context.metadata.title ?? ""}
        return MermaidPreparedRender(kind,context.body.size,{opts=>MermaidRenderResult(wardRender(m,opts),kind:kind)})
    } catch(err:Exception) { return chartFailed(context,kind,err.message) }
}
