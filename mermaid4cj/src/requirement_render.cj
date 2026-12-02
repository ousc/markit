package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.layout.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument,mermaidRelationRoute}
import std.collection.{ArrayList,HashMap}
import std.math.{floor,ceil,sqrt,abs}

internal func relDir(s:String):GraphDirection {
    return match(s){case "LR"=>GraphDirection.LR;case "RL"=>GraphDirection.RL;case "BT"=>GraphDirection.BT;case _=>GraphDirection.TB}
}
internal func relPt(x:Float64,y:Float64):String{return chartNum(x)+","+chartNum(y)}
internal func relAttr(k:String,v:Float64):String{return " "+k+"=\""+chartNum(v)+"\""}
internal func relRect(x:Float64,y:Float64,w:Float64,h:Float64):String {
    return "<rect"+relAttr("x",x)+relAttr("y",y)+relAttr("width",w)+relAttr("height",h)
}
internal func relTextLabel(id:String,label:ChartText,x:Float64,y:Float64,attrs!:String=""):String {
    return "<g class=\"mermaid4cj-edge-label\" data-id=\""+SvgEscaper.attribute(id)+"\">"+relRect(x-label.width/2.0-4.0,y-label.height/2.0,label.width+8.0,label.height)+" rx=\"3\" fill=\"var(--_bg)\"/>"+label.paint(x,y,attrs:attrs)+"</g>"
}
private class RequirementView {
    let kind:ChartText
    let name:ChartText
    let node:ReqNode
    let style:BlockStyle
    let rows=ArrayList<(ChartText,ChartText)>()
    var keyW=0.0
    let headH:Float64
    let w:Float64
    let h:Float64
    RequirementView(node:ReqNode,t:ChartTools) {
        this.node=node
        let raw=BlockItem(node.id,"node")
        raw.styles=String.join(node.styles.toArray(),delimiter:";")
        style=blockStyles(raw,BlockModel())
        let size=if(style.size>0.0){style.size}else{t.font.size}
        let small=if(style.size>0.0){style.size}else{floor(t.font.size*0.875+0.5)}
        kind=t.text("«"+node.kind+"»",small,4000.0,bold:style.bold)
        name=t.text(node.id,size,280.0,bold:true,md:true)
        let keys=if(node.kind=="Element"){[("Type","type"),("Doc Ref","docref")]}else{[("ID","id"),("Text","text"),("Risk","risk"),("Verification","verifymethod")]}
        var valueW=0.0;var body=0.0
        for((label,field) in keys){
            let rawValue=node.fields.get(field) ?? ""
            if(rawValue.isEmpty()){continue}
            let a=t.text(label,small,4000.0,bold:style.bold)
            let b=t.text(rawValue,small,240.0,bold:style.bold,md:true)
            rows.add((a,b));keyW=max(keyW,a.width);valueW=max(valueW,b.width);body+=max(a.height,b.height)+2.0
        }
        if(!rows.isEmpty()){body+=18.0}
        headH=20.0+kind.height+name.height;h=headH+body
        w=max(120.0,max(max(kind.width,name.width)+28.0,if(rows.isEmpty()){0.0}else{keyW+valueW+40.0}))
    }
    private func fieldText(label:ChartText,x:Float64,y:Float64,attrs:String):String {
        let out=StringBuilder()
        for(i in 0..label.label.lines.size){
            var position=relAttr("x",x)+relAttr("y",y+(Float64(i)+0.5)*label.step+label.size*0.35)
            var span=StringBuilder()
            var previous=""
            for(measured in label.label.lines[i].runs){
                let run=measured.run
                if(run.text.isEmpty()){continue}
                let weight=if(run.font.weight>=600 && !label.bold){" font-weight=\"var(--_w)\""}else{""}
                let italic=if(run.font.italic){" font-style=\"italic\""}else{""}
                let current=weight+italic
                if(current!=previous && span.size>0){
                    out.append("<tspan"+position+previous+">"+SvgEscaper.text(span.toString())+"</tspan>")
                    position=""
                    span=StringBuilder()
                }
                previous=current
                span.append(run.text)
            }
            if(span.size>0){out.append("<tspan"+position+previous+">"+SvgEscaper.text(span.toString())+"</tspan>")}
        }
        let body=out.toString()
        let weight=if(label.bold){" font-weight=\"var(--_w)\""}else{""}
        return if(body.isEmpty()){""}else{"<text"+attrs+weight+" text-anchor=\"start\" xml:space=\"preserve\">"+body+"</text>"}
    }
    func paint(x:Float64,y:Float64):String{
        let text=blockDeclaration(style.text)
        let ink=if(style.color.isEmpty()){(mermaidContrastInk(style.fill,true,HashMap<String,String>()) ?? "").replace("--mmd-","--mermaid4cj-")}else{""}
        let color=if(ink.isEmpty()){""}else{" fill=\""+ink+"\""}
        let muted=if(color.isEmpty()){" fill=\"var(--_m)\""}else{color}
        let rowTop= -h/2.0+headH
        let out=StringBuilder()
        let cls=if(node.classes.isEmpty()){""}else{" "+SvgEscaper.attribute(String.join(node.classes.toArray(),delimiter:" "))}
        out.append("<g class=\"mermaid4cj-node "+(if(node.kind=="Element"){"mermaid4cj-element"}else{"mermaid4cj-requirement"})+cls+"\" data-id=\""+SvgEscaper.attribute(node.id)+"\" transform=\"translate("+relPt(x,y)+")\">")
        out.append(relRect(-w/2.0,-h/2.0,w,h)+" fill=\"var(--_s)\" stroke=\"var(--_b)\""+blockDeclaration("rx:var(--_r)"+(if(style.shape.isEmpty()){""}else{";"+style.shape}))+"/>")
        let kindWeight=if(style.bold){" font-weight=\"var(--_w)\""}else{""}
        out.append(kind.paint(0.0,-h/2.0+10.0+kind.height/2.0,attrs:" class=\"mermaid4cj-stereotype\""+relAttr("font-size",kind.size)+muted+text+kindWeight))
        out.append(name.paint(0.0,-h/2.0+10.0+kind.height+name.height/2.0,attrs:" class=\"mermaid4cj-label\""+relAttr("font-size",name.size)+" font-weight=\"var(--_hw)\""+color+text))
        if(!rows.isEmpty()){
            out.append("<path class=\"mermaid4cj-divider\" d=\"M"+relPt(-w/2.0,rowTop)+"H"+chartNum(w/2.0)+"\" stroke=\"var(--_b)\""+blockDeclaration(style.line)+"/><g class=\"mermaid4cj-fields\""+relAttr("font-size",rows[0][0].size)+">")
            var rowY=rowTop+10.0
            for((key,value) in rows){
                out.append(fieldText(key,-w/2.0+14.0,rowY," class=\"mermaid4cj-field\""+muted+text))
                out.append(fieldText(value,-w/2.0+26.0+keyW,rowY," class=\"mermaid4cj-value\""+color+text))
                rowY+=max(key.height,value.height)+2.0
            };out.append("</g>")
        };out.append("</g>");return out.toString()
    }
}
private func requirementMarker(x:Float64,y:Float64,dx:Float64,dy:Float64,contains:Bool):String {
    if(contains){
        let cx=x-dx*6.0;let cy=y-dy*6.0
        return "<circle class=\"mermaid4cj-marker\""+relAttr("cx",cx)+relAttr("cy",cy)+" r=\"6\"/><path class=\"mermaid4cj-marker\" d=\"M"+relPt(cx-dx*6.0,cy-dy*6.0)+"L"+relPt(cx+dx*6.0,cy+dy*6.0)+"M"+relPt(cx+dy*6.0,cy-dx*6.0)+"L"+relPt(cx-dy*6.0,cy+dx*6.0)+"\"/>"
    }
    let bx=x-dx*9.0;let by=y-dy*9.0
    return "<path class=\"mermaid4cj-marker\" d=\"M"+relPt(bx-dy*4.5,by+dx*4.5)+"L"+relPt(x,y)+"L"+relPt(bx+dy*4.5,by-dx*4.5)+"\" stroke-linejoin=\"round\"/>"
}
private func spreadRequirementEnds(layout:GraphLayoutResult, edges:Array<GraphEdge>, views:ArrayList<RequirementView>):Unit {
    for((key,ends) in relationEdgeEnds(layout,edges,{_=>false})){
        if(ends.size<2){continue}
        let node=key/4
        let vertical=key%2==1
        let box=layout.nodes[node]
        let span=(if(vertical){views[node].h}else{views[node].w})-28.0
        let step=max(0.0,min(28.0,span/Float64(ends.size-1)))
        let sorted=ends.toArray()
        for(i in 1..sorted.size){
            let end=sorted[i]
            var j=i
            while(j>0 && sorted[j-1].toward>end.toward){sorted[j]=sorted[j-1];j--}
            sorted[j]=end
        }
        for(i in 0..sorted.size){
            let end=sorted[i]
            let p=end.points[end.at]
            let delta=(Float64(i)-Float64(sorted.size-1)/2.0)*step
            end.points[end.at]=if(vertical){GraphPoint(p.x,box.y+box.height/2.0+delta)}else{GraphPoint(box.x+box.width/2.0+delta,p.y)}
        }
    }
}

private func reqDraw(m:ReqModel,o:MermaidRenderOptions,turned:Bool):(Float64,String) {
    let t=ChartTools(o,DiagramKind.Requirement,"requirement")
    let small=floor(t.font.size*0.875+0.5);let labels=ArrayList<ChartText>()
    let views=ArrayList<RequirementView>();let index=HashMap<String,Int64>()
    for(list in [m.requirements,m.elements]){for(n in list){if(!index.contains(n.id)){index[n.id]=views.size};views.add(RequirementView(n,t))}}
    let nodes=Array<GraphNode>(views.size,{i=>GraphNode(views[i].w,views[i].h)})
    let edges=ArrayList<GraphEdge>();let drawn=ArrayList<Int64>()
    let dir=if(turned){"TB"}else{m.dir};let side=dir=="LR" || dir=="RL"
    for(i in 0..m.edges.size){
        let e=m.edges[i]
        if(!index.contains(e.src) || !index.contains(e.dst)){continue}
        let src=index[e.src];let dst=index[e.dst];let lab=t.text("«"+e.kind+"»",small,4000.0)
        labels.add(lab);drawn.add(i);edges.add(GraphEdge(src,dst,labelWidth:lab.width+12.0,labelHeight:lab.height+4.0))
        if(src==dst){let old=nodes[src];nodes[src]=if(side){GraphNode(old.width,old.height+2.0*(34.0+lab.height))}else{GraphNode(old.width+2.0*(38.0+lab.width),old.height)}}
    }
    let routed=ArrayList<GraphEdge>()
    for(edge in edges where edge.source!=edge.target){routed.add(edge)}
    var routeIndex:Int64=0
    let graph=layoutGraph(nodes,routed.toArray(),options:GraphLayoutOptions(direction:relDir(dir),nodeSpacing:40.0,rankSpacing:56.0,edgeSpacing:16.0,padding:0.0,compoundPortSpacing:20.0,orderedRelationPorts:true,minimizeFlatCrossings:true,alignRankToEdges:false))
    spreadRequirementEnds(graph,routed.toArray(),views)
    let title=t.text(m.title,t.font.size,4000.0,bold:true)
    let th=if(title.height>0.0){title.height+12.0}else{0.0}
    let inner=max(title.width,graph.bounds.width);let ox=8.0+(inner-graph.bounds.width)/2.0;let oy=8.0+th
    let w=ceil(inner+16.0);let h=ceil(graph.bounds.height+th+16.0)
    let body=StringBuilder();let strokes=StringBuilder();let texts=StringBuilder()
    body.append(title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\""))
    let loops=HashMap<Int64,Int64>()
    for(i in 0..edges.size){
        let ge=edges[i];let ri=drawn[i];let e=m.edges[ri];let label=labels[i];let id=e.src+"-"+e.dst+"-"+ri.toString();let contains=e.kind=="contains"
        let r=if(ge.source==ge.target){GraphRoute([])}else{let route=graph.routes[routeIndex];routeIndex++;route};let lc=r.labelCenter ?? GraphPoint(0.0,0.0)
        var lx=lc.x+ox;var ly=lc.y+oy;var d="";var mark=""
        if(ge.source==ge.target){
            let vi=views[ge.source];let box=graph.nodes[ge.source];let cx=ox+box.x+box.width/2.0;let cy=oy+box.y+box.height/2.0
            let k=loops.get(ge.source) ?? 0;loops[ge.source]=k+1
            let half=(if(side){vi.w}else{vi.h})/2.0;let spread=min(half-4.0,12.0+Float64(k)*6.0);let reach=26.0+Float64(k)*8.0
            let at={p:Float64,s:Float64=>if(side){relPt(cx+s,cy+vi.h/2.0+p)}else{relPt(cx+vi.w/2.0+p,cy+s)}}
            d="M"+at(if(contains){12.0}else{0.0},-spread)+"C"+at(reach/0.75,-spread)+" "+at(reach/0.75,spread)+" "+at(0.0,spread)
            let loc=if(contains){-spread}else{spread}
            mark=if(side){requirementMarker(cx+loc,cy+vi.h/2.0,0.0,-1.0,contains)}else{requirementMarker(cx+vi.w/2.0,cy+loc,-1.0,0.0,contains)}
            lx=if(side){cx}else{cx+vi.w/2.0+reach+4.0+(label.width+12.0)/2.0};ly=if(side){cy+vi.h/2.0+reach+4.0+(label.height+4.0)/2.0}else{cy}
        }else if(r.points.size>=2){
            let p=r.points;let last=p.size-1;let a=if(contains){0}else{last};let b=if(contains){1}else{last-1}
            let diagonal=p[a].x!=p[b].x && p[a].y!=p[b].y
            let dx=if(diagonal && !side){0.0}else{p[a].x-p[b].x}
            let dy=if(diagonal && side){0.0}else{p[a].y-p[b].y}
            let len=max(0.001,sqrt(dx*dx+dy*dy))
            mark=requirementMarker(ox+p[a].x,oy+p[a].y,dx/len,dy/len,contains)
            let points=Array<GraphPoint>(p.size,{j=>GraphPoint(ox+p[j].x,oy+p[j].y)})
            // A straight connection has no bends at intermediate rank boundaries.
            let straight=points.iterator().all({v=>abs(v.x-points[0].x)<0.000001}) ||
                points.iterator().all({v=>abs(v.y-points[0].y)<0.000001})
            let route=if(straight){[points[0],points[last]]}else{points}
            d=mermaidRelationRoute(route,side,if(contains){12.0}else{0.0},0.0)
        }
        strokes.append("<g class=\"mermaid4cj-edge mermaid4cj-relationship-"+(if(contains){"contains"}else{"arrow"})+"\" data-id=\""+SvgEscaper.attribute(id)+"\"><path d=\""+d+"\""+(if(contains){""}else{" stroke-dasharray=\"5 4\""})+"/>"+mark+"</g>")
        texts.append(relTextLabel(id,label,lx,ly))
    }
    if(!edges.isEmpty()){body.append("<g class=\"mermaid4cj-edges\" fill=\"none\" stroke=\"var(--_l)\" stroke-linecap=\"round\">"+strokes.toString()+"</g><g class=\"mermaid4cj-edge-labels\""+relAttr("font-size",small)+" fill=\"var(--_m)\">"+texts.toString()+"</g>")}
    body.append("<g class=\"mermaid4cj-nodes\">")
    for(i in 0..views.size){let b=graph.nodes[i];body.append(views[i].paint(ox+b.x+b.width/2.0,oy+b.y+b.height/2.0))}
    body.append("</g>")
    return (w,familySvgDocument(o,DiagramKind.Requirement,"requirement",w,h,body.toString()))
}
internal func prepareRequirement(context:MermaidSourceContext):MermaidPreparedRender {
    try{
        let model=parseReq(context.body,context.metadata.title ?? "")
        return MermaidPreparedRender(DiagramKind.Requirement,context.body.size,{o=>
            let natural=reqDraw(model,o,false)
            let available=o.availableWidth ?? 0.0
            let result=if(available>0.0 && natural[0]>available && (model.dir=="LR" || model.dir=="RL")){
                let compact=reqDraw(model,o,true);if(compact[0]<natural[0]){compact[1]}else{natural[1]}
            }else{natural[1]}
            MermaidRenderResult(result,kind:DiagramKind.Requirement)
        })
    }catch(e:Exception){return chartFailed(context,DiagramKind.Requirement,e.message)}
}
