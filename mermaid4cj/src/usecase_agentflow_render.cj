package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{familySvgDocument,mermaidRelationRoute,SvgEscaper}
import mermaid4cj.layout.*
import std.collection.{ArrayList,HashMap}
import std.convert.*
import std.math.{ceil,floor,sqrt,abs}

private class RelView {
    let n:RelEntity
    let text:ChartText
    var table:?UsecaseTable=None
    let stereo:ChartText
    let style:BlockStyle
    let form:String
    let w:Float64
    let h:Float64
    var dx=0.0
    var dy=0.0
    RelView(n:RelEntity,m:RelModel,t:ChartTools){
        this.n=n
        let item=BlockItem(n.id,"node");item.styles=n.styles;item.classes=n.classes
        let bm=BlockModel();for((key,v) in m.rules){bm.classes[key]=v}
        if(!m.agent && !n.classes.isEmpty()){
            let inherited=ArrayList<String>();inherited.add("default")
            for(cls in n.classes){inherited.add(cls)}
            item.classes=inherited
        }
        style=blockStyles(item,bm)
        if(!m.agent){
            for(rule in style.shape.split(";") where rule.startsWith("opacity:")){style.text+=rule+";"}
        }
        let fs=if(style.size>0.0){style.size}else{t.font.size}
        let size=if(n.kind=="note"){floor(fs*0.875+0.5)}else{fs}
        let raw=if(n.md){n.title}else{n.title.replace("&","&#38;").replace("<","&#60;").replace(">","&#62;").replace("\\",if(m.agent){"\\"}else{"&#92;"})}
        text=t.text(raw,size,if(n.kind=="boundary" || n.kind=="flow"){4000.0}else if(m.agent){t.num("wrappingWidth",120.0)}else if(n.kind=="actor"){140.0}else{180.0},md:n.md,bold:style.bold || n.kind=="json")
        stereo=t.text(if(n.stereotype.isEmpty()){""}else{"«"+n.stereotype+"»"},floor(fs*0.8125+0.5),200.0)
        let tw=max(text.width,stereo.width);let th=text.height+stereo.height
        form=match(n.kind){
            case "tool"=>"fr-rect";case "input"=>if(n.subtype=="bracket-input"){"rounded"}else{"lean-r"};case "action"=>"hex";case "decision"=>"diam"
            case "refdoc"=>"lin-doc";case "task"=>"rounded";case "connector"=>"rounded";case _=>n.kind
        }
        if(n.kind=="flow" || n.kind=="boundary"){w=0.0;h=0.0}
        else if(n.kind=="collapsed"){w=max(text.width,t.num("minNodeWidth",120.0))+36.0;h=text.height+38.0;dy= -7.0}
        else if(n.kind=="json"){let box=UsecaseTable(n,t,text,style.bold);table=Some(box);w=box.width;h=box.height}
        else if(n.kind=="actor"){w=max(40.0,tw);h=66.0+th}
        else if(n.kind=="ellipse"){w=max(88.0,tw+40.0+(if(n.business){16.0}else{4.0}));h=max(48.0,th+28.0)}
        else if(n.kind=="note"){w=tw+26.0;h=th+18.0}
        else if(!m.agent){w=max(80.0,tw+32.0);h=max(44.0,th+24.0)}
        else{
            let shape=blockShapeSize(form,if(form=="diam"){text.width}else{max(text.width,t.num("minNodeWidth",120.0))},text.height,0)
            w=shape[0];h=shape[1];dx=shape[2];dy=shape[3]
        }
    }
    func figure():String{
        let attrs=" fill=\"var(--_s)\" stroke=\"var(--_b)\""+blockDeclaration(style.shape)
        let line=" fill=\"none\" stroke=\"var(--_b)\""+blockDeclaration(style.line)
        var s=match(n.subtype){
            case "hollow"=>"<circle cy=\"-21\" r=\"8\" fill=\"var(--_bg)\" stroke=\"var(--_b)\"/><path d=\"M-20,-9H20V0H5.5L20,15.5L12,25.5L0,12L-12,25.5L-20,15.5L-5.5,0H-20Z\" fill=\"var(--_bg)\" stroke=\"var(--_b)\" stroke-linejoin=\"round\"/>"
            case "awesome"=>"<path d=\"M0,-30A11,11 0 1 1 0,-8A11,11 0 1 1 0,-30ZM-20,25C-20,9 -12,-3 0,-3C12,-3 20,9 20,25C20,28 18,30 15,30H-15C-18,30 -20,28 -20,25Z\" fill=\"var(--_b)\"/>"
            case "icon"=>"<rect x=\"-22\" y=\"-26\" width=\"44\" height=\"44\""+attrs+" style=\"rx:var(--_r)\"/><svg class=\"mermaid4cj-icon\" data-icon=\""+SvgEscaper.attribute(n.icon)+"\" x=\"-14\" y=\"-18\" width=\"28\" height=\"28\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"></svg>"
            case _=>"<circle cy=\"-21\" r=\"9\""+attrs+"/><path d=\"M0,-12V10M-14,-3H14M0,10L-12,30M0,10L12,30\""+line+"/>"
        }
        if(n.business){let r=if(n.subtype=="hollow"){8.0}else if(n.subtype=="icon"){12.0}else{9.0};let cy=if(n.subtype=="icon"){-14.0}else{-21.0}
            s+="<path class=\"mermaid4cj-business\" d=\"M"+relPt(0.12*r,cy+0.99*r)+"L"+relPt(0.92*r,cy-0.39*r)+"\""+line+"/>"}
        return s
    }
    func paint(box:GraphNodeBox,ox:Float64,oy:Float64,agent:Bool,palette:SeriesPalette,crossings:?UsecaseCrossings):String{
        let x=ox+box.x;let y=oy+box.y;let cx=x+box.width/2.0;let cy=y+box.height/2.0
        let id=SvgEscaper.attribute(n.id);let ext=if(n.classes.isEmpty()){""}else{" "+SvgEscaper.attribute(String.join(n.classes.toArray(),delimiter:" "))}
        let ink=blockDeclaration(style.text)
        let contrast=if(style.color.isEmpty()){(mermaidContrastInk(style.fill,true,HashMap<String,String>()) ?? "").replace("--mmd-","--mermaid4cj-")}else{""}
        let colorAttr=if(contrast.isEmpty()){""}else{" fill=\""+contrast+"\""}
        let muted=if(colorAttr.isEmpty()){" fill=\"var(--_m)\""}else{colorAttr}
        if(n.kind=="boundary" || n.kind=="flow"){
            let cl=if(agent){"mermaid4cj-flow"}else{"mermaid4cj-boundary system-boundary system-boundary-"+(if(n.subtype=="package"){"package"}else{"rect"})}
            let attr=if(agent){let color=palette.color(7);" fill=\""+color+"\""+(if(style.fill.isEmpty()){" fill-opacity=\"0.06\""}else{""})+" stroke=\""+color+"\""}else{" fill=\"var(--_a)\""+(if(style.fill.isEmpty()){" fill-opacity=\"0.5\""}else{""})+" stroke=\"var(--_b)\""}
            if(!agent && n.subtype=="package"){
                let tw=min(box.width,text.width+20.0);let th=text.height+12.0
                let boxAttrs=attr+blockDeclaration(style.shape)+"/>"
                let tab="<rect class=\"mermaid4cj-boundary-tab\""+relAttr("x",x)+relAttr("y",y)+relAttr("width",tw)+relAttr("height",th)+boxAttrs
                return "<g class=\"mermaid4cj-cluster "+cl+ext+"\" data-id=\""+id+"\">"+tab+relRect(x,y+th,box.width,box.height-th)+boxAttrs+text.paint(x+tw/2.0,y+th/2.0,attrs:" class=\"mermaid4cj-cluster-label\""+muted+ink)+"</g>"
            }
            return "<g class=\"mermaid4cj-cluster "+cl+ext+"\" data-id=\""+id+"\">"+relRect(x,y,box.width,box.height)+attr+blockDeclaration("rx:var(--_r)"+(if(style.shape.isEmpty()){""}else{";"+style.shape})) +"/>"+text.paint(if(agent){x+14.0+text.width/2.0}else{ox+crossings.getOrThrow().titleX(box,text.width)},y+8.0+text.height/2.0,attrs:" class=\"mermaid4cj-cluster-label\""+muted+ink)+"</g>"
        }
        var cls="";let body=StringBuilder()
        if(agent && n.kind=="collapsed"){
            let color=palette.color(7);let line=h/2.0-16.0
            cls="mermaid4cj-shape-collapsed"
            body.append(relRect(-w/2.0,-h/2.0,w,h)+" fill=\""+color+"\""+(if(style.fill.isEmpty()){" fill-opacity=\"0.06\""}else{""})+" stroke=\""+color+"\""+blockDeclaration("rx:var(--_r)"+(if(style.shape.isEmpty()){""}else{";"+style.shape})) +"/>")
            body.append("<path d=\"M"+relPt(-w/2.0+10.0,line)+"H"+chartNum(w/2.0-10.0)+"\" fill=\"none\" stroke=\""+color+"\" stroke-dasharray=\"3 3\""+blockDeclaration(style.line)+"/>")
            body.append("<path class=\"mermaid4cj-collapsed-mark\" d=\"")
            for(px in [-9.0,0.0,9.0]){body.append("M"+relPt(px-1.75,line+8.0)+"a1.75,1.75 0 1 0 3.5,0a1.75,1.75 0 1 0 -3.5,0Z")}
            body.append("\" fill=\""+color+"\" stroke=\"none\"/>"+text.paint(0.0,dy,attrs:" class=\"mermaid4cj-label\""+colorAttr+ink))
        }else if(agent){
            let slots=["tool","task","decision","input","refdoc","connector","action"]
            let color=palette.color(slots.indexOf(n.kind) ?? 1)
            let attr=" fill=\""+color+"\""+(if(style.fill.isEmpty()){" fill-opacity=\"0.14\""}else{""})+" stroke=\""+color+"\""+blockDeclaration(style.shape)
            body.append(blockShapeSvg(form,w,h,0,attr," stroke=\""+color+"\""+blockDeclaration(style.line)))
            cls="mermaid4cj-shape-"+form+" mermaid4cj-kind-"+n.kind
            body.append(text.paint(dx,dy,attrs:" class=\"mermaid4cj-label\""+colorAttr+ink,
                block:!n.md && text.label.lines.size==1 && !style.bold))
        }else if(n.kind=="json"){
            cls="mermaid4cj-json usecase-json-table";body.append(table.getOrThrow().paint(text,style,colorAttr,muted))
        }else if(n.kind=="actor"){
            cls="mermaid4cj-actor usecase-actor usecase-actor-"+(if(n.subtype.isEmpty()){"normal"}else{n.subtype})+(if(n.business){" usecase-business"}else{""})
            body.append("<g class=\"mermaid4cj-actor-figure\" transform=\"translate(0,"+chartNum(-h/2.0+30.0)+")\">"+figure()+"</g>")
            body.append(stereo.paint(0.0,-h/2.0+66.0+stereo.height/2.0,attrs:" class=\"mermaid4cj-stereotype\""+relAttr("font-size",stereo.size)+" fill=\"var(--_m)\""))
            body.append(text.paint(0.0,h/2.0-text.height/2.0,attrs:" class=\"mermaid4cj-label\""+ink))
        }else{
            let a=" fill=\"var(--_s)\" stroke=\"var(--_b)\""
            if(n.kind=="ellipse"){
                cls="mermaid4cj-usecase usecase-element usecase-ellipse"+(if(n.business){" usecase-business"}else{""})
                body.append("<ellipse"+relAttr("rx",w/2.0)+relAttr("ry",h/2.0)+a+blockDeclaration(style.shape)+"/>")
                if(n.business){let rx=w/2.0;let arc={v:Float64=>h/2.0*sqrt(max(0.0,1.0-v*v/(rx*rx)))}
                    body.append("<path class=\"mermaid4cj-business\" d=\"M"+relPt(rx-15.0,arc(rx-15.0))+"L"+relPt(rx-5.0,-arc(rx-5.0))+"\" fill=\"none\" stroke=\"var(--_b)\"/>")}
            }else{
                cls=if(n.kind=="note"){"mermaid4cj-note usecase-note"}else{"mermaid4cj-usecase usecase-element usecase-rect"}
                if(n.kind=="note"){
                    let r=w/2.0;let b=h/2.0
                    body.append("<path d=\"M"+relPt(-r,-b)+"H"+chartNum(r-9.0)+"L"+relPt(r,9.0-b)+"V"+chartNum(b)+"H"+chartNum(-r)+"Z\" fill=\"var(--_a)\" stroke=\"var(--_b)\" stroke-linejoin=\"round\""+blockDeclaration(style.shape)+"/>")
                    body.append("<path d=\"M"+relPt(r-9.0,-b)+"V"+chartNum(9.0-b)+"H"+chartNum(r)+"\" fill=\"none\" stroke=\"var(--_b)\" stroke-linejoin=\"round\""+blockDeclaration(style.line)+"/>")
                }else{body.append(blockShapeSvg("rect",w,h,0,a+blockDeclaration(style.shape),""))}
            }
            body.append(stereo.paint(0.0,-text.height/2.0,attrs:" class=\"mermaid4cj-stereotype\""+relAttr("font-size",stereo.size)+muted))
            body.append(text.paint(0.0,stereo.height/2.0,attrs:" class=\"mermaid4cj-label\""+(if(n.kind=="note"){relAttr("font-size",text.size)}else{""})+colorAttr+ink))
        }
        var content=body.toString()
        if(agent && !n.tooltip.isEmpty()){content="<title>"+SvgEscaper.text(n.tooltip)+"</title>"+content}
        if(agent && !n.href.isEmpty()){
            if(let Some(url)<-mermaidSafeHref(n.href)){
                let target=if(n.hrefTarget.isEmpty()){""}else{" target=\""+SvgEscaper.attribute(n.hrefTarget)+"\""}
                content="<a href=\""+SvgEscaper.attribute(url)+"\""+target+" rel=\"noopener\">"+content+"</a>"
            }
        }
        return "<g class=\"mermaid4cj-node "+cls+ext+"\" data-id=\""+id+"\" transform=\"translate("+relPt(cx,cy)+")\">"+content+"</g>"
    }
}
private func agentAnchor(point:GraphPoint,box:GraphNodeBox,view:RelView,center!:Bool=false):GraphPoint{
    if(view.n.kind=="flow"){return point}
    let dx=point.x-box.x-box.width/2.0;let dy=point.y-box.y-box.height/2.0
    let side=if(abs(abs(dy)-box.height/2.0)<0.5){if(dy<0.0){0}else{2}}
        else if(abs(abs(dx)-box.width/2.0)<0.5){if(dx<0.0){3}else{1}}else{return point}
    let horizontal=(side & 1)!=0
    let offset=if(center){0.0}else if(horizontal){dy}else{dx}
    let inset=match(view.form){
        case "lin-doc"=>if(side==2){10.0}else{0.0}
        case "diam"=>if(horizontal){abs(offset)*view.w/view.h}else{abs(offset)*view.h/view.w}
        case "hex"=>if(horizontal){abs(offset)/2.0}else{0.0}
        case _=>blockShapeInset(view.form,view.h,side)
    }
    let sign=if(side==0 || side==3){1.0}else{-1.0}
    return if(horizontal){GraphPoint(point.x+sign*(inset+(box.width-view.w)/2.0),box.y+box.height/2.0+offset)}
        else{GraphPoint(box.x+box.width/2.0+offset,point.y+sign*(inset+(box.height-view.h)/2.0))}
}
private func relStroke(e:RelLink,p:Array<GraphPoint>,ox:Float64,oy:Float64,agent:Bool,horizontal:Bool,over!:String="",background!:String="",casings!:?StringBuilder=None):String{
    if(p.size<2){return ""}
    let tip=if(e.marker.startsWith("reverse")){0}else{p.size-1}
    let next=if(tip==0){1}else{tip-1}
    let dx=p[tip].x-p[next].x;let dy=p[tip].y-p[next].y;let norm=max(0.001,sqrt(dx*dx+dy*dy))
    let ux=if(dx==0.0 || dy==0.0){dx/norm}else if(horizontal){if(dx<0.0){-1.0}else{1.0}}else{0.0}
    let uy=if(dx==0.0 || dy==0.0){dy/norm}else if(!horizontal){if(dy<0.0){-1.0}else{1.0}}else{0.0}
    let ex=p[tip].x+ox;let ey=p[tip].y+oy
    let points=Array<GraphPoint>(p.size,{i=>GraphPoint(p[i].x+ox,p[i].y+oy)})
    let trim=match(e.marker){case "extension"=>12.0;case "circle" | "reverse-circle"=>8.0;case "cross" | "reverse-cross"=>4.0;case "none"=>0.0;case _=>7.0}
    let d=mermaidRelationRoute(points,horizontal,if(tip==0){trim}else{0.0},if(tip==0){0.0}else{trim})
    return relEdgePaint(e,agent,d,ex,ey,ux,uy,over:over,background:background,casings:casings)
}
private func relEdgePaint(e:RelLink,agent:Bool,d:String,ex:Float64,ey:Float64,ux:Float64,uy:Float64,over!:String="",background!:String="",casings!:?StringBuilder=None):String{
    var end=""
    if(e.marker=="point" || e.marker=="reverse"){
        end="<path class=\"mermaid4cj-marker\" d=\"M"+relPt(ex,ey)+"L"+relPt(ex-8.0*ux-3.36*uy,ey-8.0*uy+3.36*ux)+"L"+relPt(ex-8.0*ux+3.36*uy,ey-8.0*uy-3.36*ux)+"Z\" fill=\"var(--_l)\" stroke=\"none\"/>"
    }else if(e.marker=="extension"){
        let bx=ex-12.0*ux;let by=ey-12.0*uy
        end="<path class=\"mermaid4cj-marker\" d=\"M"+relPt(ex,ey)+"L"+relPt(bx-uy*6.0,by+ux*6.0)+"L"+relPt(bx+uy*6.0,by-ux*6.0)+"Z\" fill=\"var(--_bg)\" stroke=\"var(--_l)\" stroke-linejoin=\"round\"/>"
    }else if(e.marker=="cross" || e.marker=="reverse-cross"){
        let cx=ex-4.0*ux;let cy=ey-4.0*uy
        let ax=(ux-uy)*3.5;let ay=(uy+ux)*3.5
        let bx=(ux+uy)*3.5;let by=(uy-ux)*3.5
        end="<path class=\"mermaid4cj-marker\" d=\"M"+relPt(cx-ax,cy-ay)+"L"+relPt(cx+ax,cy+ay)+"M"+relPt(cx-bx,cy-by)+"L"+relPt(cx+bx,cy+by)+"\"/>"
    }else if(e.marker=="circle" || e.marker=="reverse-circle"){
        end="<circle class=\"mermaid4cj-marker\""+relAttr("cx",ex-4.0*ux)+relAttr("cy",ey-4.0*uy)+" r=\"3.5\" fill=\"var(--_l)\" stroke=\"none\"/>"
    }
    let underMarker=if(casings.isSome()){end.replace(" class=\"mermaid4cj-marker\"","").replace("var(--_l)","var(--_bg)").replace("stroke=\"none\"","stroke=\"var(--_bg)\"")}else{""}
    var style=""
    if(!e.styles.isEmpty()){
        let item=BlockItem(e.id,"edge");item.styles=e.styles
        let line=blockStyles(item,BlockModel()).line
        style=blockDeclaration(line)
        for(decl in line.split(";") where decl.startsWith("stroke:")){end=end.replace("var(--_l)",SvgEscaper.attribute(decl[7..]))}
    }
    if(!over.isEmpty() && !e.styles.contains("stroke:")){
        style=" stroke=\""+over+"\""+style
        end=end.replace("var(--_l)",over).replace("var(--_bg)",background)
    }
    if(let Some(under)<-casings){
        if(!style.contains("stroke:none;") && !style.contains("stroke:transparent;")){
            var attrs="";var css=""
            let item=BlockItem(e.id,"edge");item.styles=e.styles
            for(rule in blockStyles(item,BlockModel()).line.split(";")){
                if(rule.startsWith("stroke-width:")){
                    let value=rule[13..]
                    if(let Some(width)<-Float64.tryParse(value.replace("px",""))){if(width!=1.0){attrs=relAttr("stroke-width",width+4.0)}}
                    else{css+="stroke-width:calc("+value+" + 4px);"}
                }else if(rule.startsWith("opacity:") || rule.startsWith("stroke-opacity:")){css+=rule+";"}
            }
            let content="<path d=\""+d+"\"/>"+underMarker
            under.append(if(attrs.isEmpty() && css.isEmpty()){content}else{"<g"+attrs+blockDeclaration(css)+">"+content+"</g>"})
        }
    }
    let dash=match(e.kind){case "reference"=>"3 4";case "note"=>"2 3";case "extend" | "include"=>"5 4";case _=>if(e.animate){"9 5"}else{""}}
    return "<g class=\"mermaid4cj-edge mermaid4cj-"+(if(agent){"edge-"}else{""})+SvgEscaper.attribute(e.kind)+(if(e.classes.isEmpty()){""}else{" "+SvgEscaper.attribute(String.join(e.classes.toArray(),delimiter:" "))})+(if(e.animate){" edge-animation-"+(if(e.animation.isEmpty()){"fast"}else{e.animation})}else{""})+"\" data-id=\""+SvgEscaper.attribute(e.id)+"\""+style+"><path d=\""+d.toString()+"\""+(if(dash.isEmpty()){""}else{" stroke-dasharray=\""+dash+"\""})+"/>"+end+"</g>"
}
private func relDraw(m:RelModel,o:MermaidRenderOptions,titleText:String,turn:Bool):(Float64,String){
    let kind=if(m.agent){DiagramKind.Agentflow}else{DiagramKind.Usecase};let typeName=if(m.agent){"agentflow"}else{"usecase"}
    let t=ChartTools(o,kind,typeName);let small=floor(t.font.size*0.875+0.5)
    let palette=SeriesPalette(o,kind)
    let order=ArrayList<RelEntity>()
    if(m.agent){
        let visible=HashMap<String,RelEntity>()
        for(node in m.order where node.kind=="flow" || node.kind=="collapsed"){visible[node.id]=node}
        for(i in 0..m.closedFlows.size){
            let id=m.closedFlows[m.closedFlows.size-1-i]
            if(let Some(group)<-visible.get(id)){order.add(group);visible.remove(id)}
        }
        for(node in m.order where node.kind!="flow" && node.kind!="collapsed" && (node.id!="connectors" || node.kind=="connector")){order.add(node)}
    }else{
        for(phase in ["actor","usecase","note","json","boundary"]){for(n in m.order where (if(n.kind=="ellipse" || n.kind=="box"){"usecase"}else{n.kind})==phase){order.add(n)}}
    }
    let views=Array<RelView>(order.size,{i=>RelView(order[i],m,t)});let index=HashMap<String,Int64>()
    for(i in 0..order.size){index[order[i].id]=i}
    let nodes=Array<GraphNode>(views.size,{ i =>
        let v=views[i];let n=v.n;let group=n.kind=="flow" || n.kind=="boundary"
        GraphNode(if(group && !m.agent){v.text.width+40.0}else{v.w},v.h,parent:index.get(n.parent),container:group,padding:20.0,
            headerWidth:if(group){v.text.width}else{0.0},headerHeight:if(group){max(0.0,v.text.height-4.0)+(if(n.subtype=="package"){12.0}else{0.0})}else{0.0},
            localDirection:if(n.direction.isEmpty()){None}else{Some(relDir(n.direction))},outline:GraphOutline.Rectangle)
    })
    let edges=ArrayList<GraphEdge>();let drawn=ArrayList<RelLink>();let labs=ArrayList<ChartText>()
    let orderedLinks=ArrayList<RelLink>()
    for(link in m.links where m.agent || link.kind!="note"){orderedLinks.add(link)}
    if(!m.agent){for(link in m.links where link.kind=="note"){orderedLinks.add(link)}}
    for(source in orderedLinks where index.contains(source.a) && index.contains(source.b)){
        let link=if(m.agent){source}else{
            let copy=RelLink(source.id,source.a,source.b,source.kind,source.label,source.marker)
            copy.styles=source.styles;copy.animation=source.animation;copy.animate=source.animate;copy.minlen=source.minlen
            for(cls in source.classes){copy.classes.add(cls)}
            copy
        }
        let label=if(!m.agent && ["include","extend"].contains(link.kind)){"«"+link.label+"»"}else{link.label}
        let lab=t.text(label,small,if(m.agent){120.0}else{200.0})
        drawn.add(link);labs.add(lab);edges.add(GraphEdge(index[link.a],index[link.b],minRankLength:link.minlen,labelWidth:if(lab.width>0.0){lab.width+12.0}else{0.0},labelHeight:if(lab.height>0.0){lab.height+4.0}else{0.0}))
    }
    let rules=BlockModel();for((k,v) in m.rules){rules.classes[k]=v}
    let labelAttrs=Array<String>(drawn.size,{i=>
        let link=drawn[i]
        if(m.agent){""}else{
            let item=BlockItem(link.id,"edge");item.classes.add("default")
            for(cls in link.classes){item.classes.add(cls)}
            item.styles=link.styles
            let resolved=blockStyles(item,rules)
            link.styles=resolved.line
            (if(["include","extend"].contains(link.kind)){" fill=\"var(--_m)\""}else{""})+blockDeclaration(resolved.text)
        }
    })
    let sideways= !turn && ["LR","RL"].contains(m.dir)
    let routed=ArrayList<GraphEdge>();let held=HashMap<Int64,Bool>()
    let inside={group:Int64,leaf:Int64=>
        var p=nodes[leaf].parent;var hops=0
        while(p.isSome() && hops<nodes.size){
            let owner=p.getOrThrow();if(owner==group){return true}
            p=nodes[owner].parent;hops++
        };return false
    }
    for(ei in 0..edges.size){
        let edge=edges[ei]
        if(m.agent && (inside(edge.source,edge.target) || inside(edge.target,edge.source))){
            held[ei]=inside(edge.target,edge.source);continue
        }
        if(edge.source==edge.target){
            let i=edge.source;let node=nodes[i]
            let w=if(sideways){node.width}else{node.width+2.0*(26.0+edge.labelWidth)}
            let h=if(sideways){node.height+2.0*(26.0+if(edge.labelHeight>0.0){edge.labelHeight+4.0}else{0.0})}else{node.height}
            nodes[i]=GraphNode(w,h,parent:node.parent,container:node.container,headerWidth:node.headerWidth,headerHeight:node.headerHeight,padding:node.padding)
        }else{routed.add(edge)}
    }
    var boundaryPorts= !m.agent && nodes.iterator().any({n=>n.container})
    let incoming=HashMap<Int64,Int64>()
    let transfers=HashMap<Int64,Int64>()
    var orderPorts=false
    for(e in routed where m.agent && nodes[e.target].parent.isSome() && nodes[e.source].parent!=nodes[e.target].parent){
        incoming[e.target]=(incoming.get(e.target) ?? 0)+1
        if(incoming[e.target]>1){boundaryPorts=true}
        if(let Some(from)<-nodes[e.source].parent){
            let pair=from*nodes.size+nodes[e.target].parent.getOrThrow()
            transfers[pair]=(transfers.get(pair) ?? 0)+1
            if(transfers[pair]>1){boundaryPorts=true;orderPorts=true}
        }
    }
    var layout=layoutGraph(nodes,routed.toArray(),options:GraphLayoutOptions(direction:relDir(if(turn){"TB"}else{m.dir}),nodeSpacing:t.num("nodeSpacing",if(m.agent){40.0}else{32.0}),edgeSpacing:16.0,rankSpacing:t.num("rankSpacing",if(m.agent){48.0}else{72.0}),padding:0.0,compoundPortSpacing:20.0,orderedRelationPorts:true,orderContainersByMembers:true,spreadSidePortsFirst:boundaryPorts,minimizeFlatCrossings:orderPorts || !m.agent,alignRankToEdges:false))
    if(layout.nodes.size!=nodes.size || layout.routes.size!=routed.size){throw IllegalArgumentException("Invalid compound graph")}
    if(m.agent && boundaryPorts && (turn || m.dir=="TB" || m.dir=="TD")){layout=agentEntryPorts(layout,nodes,routed.toArray())}
    if(m.agent && !nodes.iterator().any({n=>n.container}) && !layout.routes.iterator().any({r=>r.feedback})){
        let list=routed.toArray();let spacing=t.num("rankSpacing",48.0)
        let fan:?GraphLayoutResult=if(turn || m.dir=="TB" || m.dir=="TD"){agentLabeledFan(layout,list,spacing)}else{None}
        layout=fan ?? agentLabelGaps(layout,list,sideways,spacing)
    }
    if(!m.agent){usecasePairedGroupBands(nodes,routed.toArray(),layout,sideways)}
    if(!m.agent){usecaseAlignOuterPort(nodes,routed.toArray(),layout,sideways);usecaseAlignOuterFork(nodes,routed.toArray(),layout,sideways)}
    let crossings=if(m.agent){None<UsecaseCrossings>}else{Some(UsecaseCrossings(layout.routes))}
    if(!m.agent){attachUsecasePorts(layout,routed.toArray(),order.toArray())}
    let directRanks=if(m.agent){None<UsecaseDirectRanks>}else{Some(UsecaseDirectRanks(nodes,routed.toArray()))}
    let labelBands=if(m.agent){None<UsecaseLabelBands>}else{Some(UsecaseLabelBands(routed.toArray(),layout,sideways))}
    let tracks=if(m.agent){None<UsecaseParallelTracks>}else{Some(UsecaseParallelTracks(routed.toArray(),layout,sideways))}
    let title=t.text(titleText,t.font.size,4000.0,bold:true);let th=if(title.height>0.0){title.height+12.0}else{0.0}
    let inner=max(title.width,layout.bounds.width);let ox=8.0+(inner-layout.bounds.width)/2.0;let oy=8.0+th
    let w=ceil(inner+16.0);let h=ceil(layout.bounds.height+th+16.0)
    let groups=StringBuilder();let out=StringBuilder();let strokes=StringBuilder();let labels=StringBuilder();let casings=StringBuilder()
    let filled=ArrayList<Int64>()
    for(i in 0..nodes.size where nodes[i].container && !["","none","transparent"].contains(views[i].style.fill)){filled.add(i)}
    for(i in 0..nodes.size){let str=views[i].paint(layout.nodes[i],ox,oy,m.agent,palette,crossings);if(nodes[i].container){groups.append(str)}else{out.append(str)}}
    let rootSideways=sideways
    let loops=HashMap<Int64,Int64>();var routeIndex:Int64=0
    for(i in 0..edges.size){
        let edge=edges[i];let idx=edge.source
        var sideways=rootSideways
        if(m.agent){
            var parent=nodes[idx].parent
            while(let Some(p)<-parent){
                if(!order[p].direction.isEmpty()){sideways=["LR","RL"].contains(order[p].direction);break}
                parent=nodes[p].parent
            }
        }
        if(held.contains(i)){continue}
        if(idx==edge.target){
            let k=loops.get(idx) ?? 0;loops[idx]=k+1
            let box=layout.nodes[idx];let view=views[idx]
            let cx=ox+box.x+box.width/2.0;let cy=oy+box.y+box.height/2.0
            let reach=26.0+Float64(k)*8.0
            let span=if(sideways){view.w}else{view.h}
            let allowed=if(m.agent){span-8.0}else if(view.n.kind=="actor"){if(sideways){24.0}else{30.0}}else if(view.n.kind=="ellipse"){span*0.6}else{span-16.0}
            let spread=min(allowed/2.0,8.0+Float64(k)*6.0)
            let length=max(0.001,sqrt(reach*reach+spread*spread))
            let trim=match(drawn[i].marker){case "extension"=>12.0;case "circle" | "reverse-circle"=>8.0;case "cross" | "reverse-cross"=>4.0;case "none"=>0.0;case _=>7.0}
            let base=(if(sideways){view.h}else{view.w})/2.0
            let inset=if(!m.agent && view.n.kind=="ellipse"){let f=spread/(span/2.0);base*sqrt(max(0.0,1.0-f*f))}else if(!m.agent && view.n.kind=="actor"){if(sideways){base+2.0}else{23.0}}else{base}
            let middle=if(!m.agent && view.n.kind=="actor" && !sideways){(60.0-view.h)/2.0}else{0.0}
            let horizontalLoop=sideways
            let at={outward:Float64,along:Float64=>if(horizontalLoop){relPt(cx+along,cy+inset+outward)}else{relPt(cx+inset+outward,cy+middle+along)}}
            let path="M"+at(0.0,-spread)+"C"+at(reach,-spread*2.0)+" "+at(reach,spread*2.0)+" "+at(reach/length*trim,spread+spread/length*trim)
            let ex=if(sideways){cx+spread}else{cx+inset};let ey=if(sideways){cy+inset}else{cy+middle+spread}
            strokes.append(relEdgePaint(drawn[i],m.agent,path,ex,ey,-(if(sideways){spread}else{reach})/length,-(if(sideways){reach}else{spread})/length))
            if(labs[i].width>0.0){labels.append(relTextLabel(drawn[i].id,labs[i],if(sideways){cx}else if(m.agent){ex+reach+4.0+edge.labelWidth/2.0}else{ex+reach*0.75+8.0+labs[i].width/2.0},if(sideways && !m.agent){ey+reach*0.75+6.0+labs[i].height/2.0}else if(sideways){ey+reach+4.0+edge.labelHeight/2.0}else{cy},attrs:labelAttrs[i]))}
            continue
        }
        let r=layout.routes[routeIndex];routeIndex++
        var direct=false
        if(m.agent && r.points.size>=2){
            let last=r.points.size-1
            let a=layout.nodes[idx];let b=layout.nodes[edge.target]
            let same=nodes[idx].parent==nodes[edge.target].parent && !nodes[idx].container && !nodes[edge.target].container
            let start=agentAnchor(r.points[0],a,views[idx],center:true)
            let finish=agentAnchor(r.points[last],b,views[edge.target],center:true)
            let gap=if(sideways){abs(b.x+b.width/2.0-a.x-a.width/2.0)-(a.width+b.width)/2.0}
                else{abs(b.y+b.height/2.0-a.y-a.height/2.0)-(a.height+b.height)/2.0}
            let along=if(sideways){finish.x-start.x}else{finish.y-start.y}
            direct=same && edge.labelWidth==0.0 && gap>=0.0 && (if(m.dir=="BT" || m.dir=="RL"){-along}else{along})>0.0 &&
                gap<t.num("rankSpacing",48.0)*1.5
            r.points[0]=start;r.points[last]=finish
        }
        var path=if(direct){[r.points[0],r.points[r.points.size-1]]}else if(m.agent){r.points}else{tracks.getOrThrow().paths.get(routeIndex-1) ?? usecaseBorderRoute(usecaseLabelRoute(r,edge,sideways),edge,nodes,layout,sideways)}
        if(m.agent && r.feedback && edge.labelWidth==0.0){
            for(j in 0..routed.size where routed[j].source==edge.target && routed[j].target==edge.source){
                if(let Some(c)<-layout.routes[j].labelCenter && routed[j].labelHeight>0.0){
                    path=agentFeedbackPath(path,c,if(sideways){routed[j].labelWidth}else{routed[j].labelHeight},sideways);break
                }
            }
        }
        if(!m.agent){
            path=directRanks.getOrThrow().route(path,edge,nodes,layout)
            path=labelBands.getOrThrow().route(path,edge,layout,r,sideways,nodes[edge.source].parent==nodes[edge.target].parent,t.num("rankSpacing",72.0))
        }
        var fill="";var area=Float64.Inf;var crossed=false
        if(!filled.isEmpty()){
            for(j in filled){
                let box=layout.nodes[j]
                if(box.width*box.height>=area){continue}
                if(path.iterator().all({p=>p.x>=box.x && p.x<=box.x+box.width && p.y>=box.y && p.y<=box.y+box.height})){
                    fill=views[j].style.fill;area=box.width*box.height
                }else if(agentTouchesFill(path,box)){crossed=true;break}
            }
        }
        let over=if(crossed || fill.isEmpty()){""}else{(mermaidContrastInk(fill,true,HashMap<String,String>()) ?? "").replace("--mmd-","--mermaid4cj-")}
        strokes.append(relStroke(drawn[i],path,ox,oy,m.agent,sideways,over:over,background:fill,casings:if(crossed || !fill.isEmpty() && (over.isEmpty() || drawn[i].styles.contains("stroke:"))){Some(casings)}else{None}))
        if(labs[i].width>0.0){let c=r.labelCenter ?? GraphPoint(0.0,0.0);labels.append(relTextLabel(drawn[i].id,labs[i],c.x+ox,c.y+oy,attrs:labelAttrs[i]))}}
    for(i in 0..edges.size where held.contains(i)){
        let outward=held[i];let edge=edges[i]
        let child=if(outward){edge.source}else{edge.target}
        let group=if(outward){edge.target}else{edge.source}
        let box=layout.nodes[child];let frame=layout.nodes[group]
        let cx=box.x+box.width/2.0;let cy=box.y+box.height/2.0
        let last=match(if(turn){"TB"}else{m.dir}){case "LR"=>1;case "RL"=>3;case "BT"=>0;case _=>2}
        let first=if(outward){last}else{(last+2)%4}
        var start=GraphPoint(cx,cy);var finish=start
        for(side in [first,(first+1)%4,(first+3)%4,(first+2)%4,first]){
            let sign=if(side==0 || side==3){-1.0}else{1.0}
            let across=(side & 1)!=0
            start=if(across){GraphPoint(cx+sign*box.width/2.0,cy)}else{GraphPoint(cx,cy+sign*box.height/2.0)}
            finish=if(across){GraphPoint(frame.x+(if(side==3){0.0}else{frame.width}),cy)}
                else{GraphPoint(cx,frame.y+(if(side==0){0.0}else{frame.height}))}
            var blocked=false
            if(held.size*nodes.size<2000000){
                for(k in 0..nodes.size where k!=child && !nodes[k].container){
                    let b=layout.nodes[k]
                    if(b.x+b.width>min(start.x,finish.x)-1.0 && b.x<max(start.x,finish.x)+1.0 &&
                        b.y+b.height>min(start.y,finish.y)-1.0 && b.y<max(start.y,finish.y)+1.0){blocked=true;break}
                }
            }
            if(!blocked){break}
        }
        let labelPoint=GraphPoint((start.x+finish.x)/2.0,(start.y+finish.y)/2.0)
        start=agentAnchor(start,box,views[child])
        let fill=views[group].style.fill
        let over=(mermaidContrastInk(fill,true,HashMap<String,String>()) ?? "").replace("--mmd-","--mermaid4cj-")
        strokes.append(relStroke(drawn[i],if(outward){[start,finish]}else{[finish,start]},ox,oy,true,sideways,over:over,background:fill))
        if(labs[i].width>0.0){labels.append(relTextLabel(drawn[i].id,labs[i],labelPoint.x+ox,labelPoint.y+oy))}
    }
    let body=StringBuilder(title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\""))
    for((cls,attrs,content) in [("clusters","",groups.toString()),("casings"," fill=\"none\" stroke=\"var(--_bg)\" stroke-width=\"5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" pointer-events=\"none\"",casings.toString()),("edges"," fill=\"none\" stroke=\"var(--_l)\" stroke-linecap=\"round\"",strokes.toString()),("edge-labels",relAttr("font-size",small),labels.toString()),("nodes","",out.toString())] where cls=="nodes" || !content.isEmpty()){
        body.append("<g class=\"mermaid4cj-"+cls+"\""+attrs+">"+content+"</g>")
    }
    return (w,familySvgDocument(o,kind,typeName,w,h,body.toString()))
}
private func relPrepare(c:MermaidSourceContext,agent:Bool):MermaidPreparedRender {
    let kind=if(agent){DiagramKind.Agentflow}else{DiagramKind.Usecase}
    try{
        let m=parseRel(c.body,agent)
        return MermaidPreparedRender(kind,c.body.size,{o=>
            try{
                let standard=relDraw(m,o,c.metadata.title ?? "",false);let width=o.availableWidth ?? 0.0
                let svg=if(width>0.0 && (agent || width<640.0) && standard[0]>width && ["LR","RL"].contains(m.dir)){
                    let narrow=relDraw(m,o,c.metadata.title ?? "",true);if(narrow[0]<standard[0]){narrow[1]}else{standard[1]}
                }else{standard[1]}
                MermaidRenderResult(svg,kind:kind,diagnostics:m.messages.toArray())
            }catch(e:Exception){MermaidRenderResult("",kind:kind,diagnostics:[e.message],supported:false)}
        })
    }catch(e:Exception){return chartFailed(c,kind,e.message)}
}
internal func prepareUsecase(c:MermaidSourceContext):MermaidPreparedRender{return relPrepare(c,false)}
internal func prepareAgentflow(c:MermaidSourceContext):MermaidPreparedRender{return relPrepare(c,true)}
