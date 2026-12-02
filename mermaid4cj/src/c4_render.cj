// Shape painting, relation labels and bounds from the renderer c4/render.ts and svg/shapes.ts.
package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.layout.measureFlowchartLabel
import mermaid4cj.svg.{SvgEscaper, familySvgDocument}
import std.collection.ArrayList
import std.math.{abs,ceil,floor}
import std.convert.*

private func c4A(k:String,n:Float64):String{return " "+k+"=\""+chartNum(n)+"\""}
private func c4Rect(x:Float64,y:Float64,w:Float64,h:Float64):String{return "<rect"+c4A("x",x)+c4A("y",y)+c4A("width",w)+c4A("height",h)}
private func c4Link(item:C4Item,body:String):String {
    let url=item.get("link");if (!url.isEmpty()) {if(let Some(safe) <- mermaidSafeHref(url)) {return "<a href=\""+SvgEscaper.attribute(c4Href(safe))+"\" rel=\"noopener\">"+body+"</a>"}}
    return body
}
private func c4Href(safe:String):String {
    let lower=safe.toAsciiLower()
    let head=if(lower.startsWith("https://")){8}else if(lower.startsWith("http://")){7}else{0}
    if(head>0 && safe.size>head){let rest=safe[head..];if(!rest.contains("/") && !rest.contains("?") && !rest.contains("#")){return safe+"/"}}
    return safe
}
private func c4Left(lab:ChartText,x:Float64,top:Float64,attrs:String):String {
    let out=StringBuilder()
    for(i in 0..lab.label.lines.size){
        let text=StringBuilder()
        for(r in lab.label.lines[i].runs){text.append(r.run.text)}
        if(!text.toString().isEmpty()){
            out.append("<text"+attrs+c4A("x",x)+c4A("y",top+(Float64(i)+0.5)*lab.step+lab.size*0.35)+" text-anchor=\"start\" xml:space=\"preserve\">"+SvgEscaper.text(text.toString())+"</text>")
        }
    }
    return out.toString()
}
private func c4Italic(t:ChartTools,raw:String,size:Float64,width:Float64):ChartText {
    let font=MermaidFontStyle(family:t.font.family,size:size,italic:true,lineHeight:1.5)
    return ChartText(measureFlowchartLabel(raw,font,MermaidLabelRole.Node,false,Some(max(1.0,width)),t.measurer,compactOptions:t.options),size,false)
}
private func c4Tech(lab:ChartText,cx:Float64,cy:Float64,style:String):String {
    if(lab.height==0.0){return ""}
    let out=StringBuilder()
    out.append("<text class=\"mermaid4cj-c4-techn\" fill=\"var(--_m)\""+style+" font-style=\"italic\" text-anchor=\"middle\" xml:space=\"preserve\">")
    for(i in 0..lab.label.lines.size){
        let text=StringBuilder();for(r in lab.label.lines[i].runs){text.append(r.run.text)}
        out.append("<tspan"+c4A("x",cx)+c4A("y",cy-lab.height/2.0+(Float64(i)+0.5)*lab.step+lab.size*0.35)+">"+SvgEscaper.text(text.toString())+"</tspan>")
    }
    out.append("</text>");return out.toString()
}
private func c4Color(node:C4Item,key:String):String{return mermaidLabelColor(node.get(key)) ?? ""}
private func c4Css(s:String):String {return if(s.isEmpty()){""}else{" style=\""+SvgEscaper.attribute(s+(if(s=="rx:var(--_r)"){""}else{";"}))+"\""}}
private func c4Shape(b:C4Box):String {
    let external=b.item.kind.startsWith("external");let w=b.w;let h=b.h;let x=w/2.0;let y=h/2.0
    let fill=c4Color(b.item,"bgColor");let stroke=c4Color(b.item,"borderColor")
    let extra=if(external){" stroke-dasharray=\"4 3\""}else{""}
    let bounds=" stroke=\"var(--_b)\""+extra
    var shapeCss=if(fill.isEmpty()){""}else{"fill:"+fill}
    if(!stroke.isEmpty()) {if(!shapeCss.isEmpty()) {shapeCss+=";"};shapeCss+="stroke:"+stroke}
    let a=" fill=\"var("+ (if(external){"--_bg"}else{"--_s"}) +")\""+bounds
    let line=bounds+c4Css(if(stroke.isEmpty()){""}else{"stroke:"+stroke})
    if(b.form=="person") {return c4Rect(-x,-y+26.0,w,h-26.0)+" rx=\"12\""+a+c4Css(shapeCss)+"/><circle"+c4A("cy",-y+14.0)+" r=\"13\""+a+c4Css(shapeCss)+"/>"}
    if(b.form=="cyl") {
        let ry=min(12.0,max(6.0,w/14.0));let t = -y+ry;let bot=y-ry;let rad=archPt(x,ry)
        return "<path d=\"M"+archPt(-x,t)+"A"+rad+" 0 0 1 "+archPt(x,t)+"V"+chartNum(bot)+"A"+rad+" 0 0 1 "+archPt(-x,bot)+"Z\""+a+c4Css(shapeCss)+"/><path d=\"M"+archPt(-x,t)+"A"+rad+" 0 0 0 "+archPt(x,t)+"\" fill=\"none\""+line+"/>"
    }
    if(b.form=="h-cyl") {
        let rx=min(12.0,h/4.0);let l = -x+rx;let r=x-rx;let rad=archPt(rx,y)
        return "<path d=\"M"+archPt(l,-y)+"H"+chartNum(r)+"A"+rad+" 0 0 1 "+archPt(r,y)+"H"+chartNum(l)+"A"+rad+" 0 0 1 "+archPt(l,-y)+"Z\""+a+c4Css(shapeCss)+"/><path d=\"M"+archPt(r,-y)+"A"+rad+" 0 0 0 "+archPt(r,y)+"\" fill=\"none\""+line+"/>"
    }
    return c4Rect(-x,-y,w,h)+a+c4Css("rx:var(--_r)"+(if(shapeCss.isEmpty()){""}else{";"+shapeCss}))+"/>"
}
private func c4Arrow(x:Float64,y:Float64,dx:Float64,dy:Float64,color:String):String {
    let bx=x-dx*8.0;let by=y-dy*8.0
    return "<path class=\"mermaid4cj-marker\" d=\"M"+archPt(x,y)+"L"+archPt(bx-dy*3.36,by+dx*3.36)+"L"+archPt(bx+dy*3.36,by-dx*3.36)+"Z\" fill=\""+color+"\" stroke=\"none\"/>"
}
private func c4Draw(m:C4Model,opts:MermaidRenderOptions,tight:Bool,gap:Float64):(Float64,String,Int64) {
    let t=ChartTools(opts,DiagramKind.C4,"c4");let size=t.font.size;let small=floor(size*0.8125+0.5)
    let available=opts.availableWidth ?? 0.0;let room=if(tight){max(80.0,available-16.0)}else{0.0}
    let layout=C4Layout(m,t,size,small,room,gap);let root=layout.order[0]
    var x0=0.0;var y0=0.0;var x1=root.w;var y1=root.h
    let lanes=C4Lanes();let obstacles=ArrayList<C4Box>();for (i in 1..layout.order.size) {lanes.frame(layout.order[i])}
    let taken=ArrayList<Array<Float64>>();let routes=ArrayList<C4Route>();let edges=StringBuilder();let labels=StringBuilder()
    for(group in layout.order) {for(node in group.nodes) {obstacles.add(node);taken.add([node.x+8.0,node.y+8.0,node.x+node.w-8.0,node.y+node.h-8.0])}}
    let careful=m.edges.size*(taken.size+layout.order.size+3*m.edges.size)<=2000000
    for(edge in m.edges) {
        let from=edge.get("from");let to=edge.get("to")
        if(!layout.boxes.contains(from) || !layout.boxes.contains(to)){throw IllegalArgumentException("C4 edge references an unreachable element")}
        let rev=from!=to && m.edgeIndex.contains(to+"\u{0}"+from)
        let start=edge.kind=="BiRel" || edge.kind=="Rel_Back";let end=edge.kind!="Rel_Back"
        let r=lanes.route(layout.boxes[from],layout.boxes[to],if(rev){7.0}else{0.0},start,end,obstacles,careful);routes.add(r)
        x0=min(x0,min(r.x0,r.x1));y0=min(y0,min(r.y0,r.y1));x1=max(x1,max(r.x0,r.x1));y1=max(y1,max(r.y0,r.y1))
        if(start && careful){taken.add([r.sx-8.0,r.sy-8.0,r.sx+8.0,r.sy+8.0])}
        if(end && careful){taken.add([r.ex-8.0,r.ey-8.0,r.ex+8.0,r.ey+8.0])}
        let color=c4Color(edge,"lineColor");let ink=if(color.isEmpty()){"var(--_l)"}else{color}
        edges.append("<g class=\"mermaid4cj-edge\" data-id=\""+SvgEscaper.attribute(from+"-"+to)+"\""+c4Css(if(color.isEmpty()){""}else{"stroke:"+color})+"><path d=\""+r.d+"\"/>")
        if(start){edges.append(c4Arrow(r.sx,r.sy,r.sdx,r.sdy,ink))};if(end){edges.append(c4Arrow(r.ex,r.ey,r.dx,r.dy,ink))};edges.append("</g>")
    }
    for(group in layout.order where careful && group.headW>0.0) {
        let top=group.y+10.0;let bottom=group.y+group.head-20.0;var fewest=Int64.Max
        for(x in [16.0,(group.w-group.headW)/2.0,group.w-16.0-group.headW]) {
            var count:Int64=0
            for(r in routes){let p=r.points;for (j in 2..p.size:2) {if(c4HitRect(group.x+x-4.0,top,group.x+x+group.headW+4.0,bottom,p[j-2],p[j-1],p[j]-p[j-2],p[j+1]-p[j-1])<=1.0){count++;break}}}
            if(count<fewest){fewest=count;group.headX=x};if(count==0){break}
        };taken.add([group.x+group.headX-4.0,top,group.x+group.headX+group.headW+4.0,bottom])
    }
    for(i in 0..routes.size) {
        let r=routes[i];let e=m.edges[i];let lab=t.text((if(m.header=="C4Dynamic"){(i+1).toString()+": "}else{""})+e.get("label"),small,r.room)
        let tech=e.get("techn");let tl=c4Italic(t,if(tech.isEmpty()){""}else{"["+tech+"]"},small,r.room)
        let w=max(lab.width,tl.width)+8.0;let h=lab.height+tl.height;if(h==0.0){continue}
        let beside=abs(r.nx)*w/2.0+abs(r.ny)*h/2.0+2.0;let aside=if(r.lean>0.0){max(0.0,min(r.lean,beside-14.0))}else{beside}
        var dx=r.nx*aside;var dy=r.ny*aside
        if(!tight){dx+=max(-2000.0,min(2000.0,Float64.tryParse(e.get("offsetX")) ?? 0.0));dy+=max(-2000.0,min(2000.0,Float64.tryParse(e.get("offsetY")) ?? 0.0))}
        var at=0.5;let moved=dx!=r.nx*aside || dy!=r.ny*aside
        if(careful) {var least=Float64.Max;let passes:Int64=if(moved){2}else{1}
            for(pass in 0..passes where least>0.0) {
                let px=if(pass==0){dx}else{r.nx*aside};let py=if(pass==0){dy}else{r.ny*aside}
                for(u in [0.5,0.4,0.6,0.3,0.7,0.2,0.8]) {
                    let cx=r.x0+(r.x1-r.x0)*u+px;let cy=r.y0+(r.y1-r.y0)*u+py;var area=0.0
                    for(rect in taken) {area+=max(0.0,min(cx+w/2.0,rect[2])-max(cx-w/2.0,rect[0]))*max(0.0,min(cy+h/2.0,rect[3])-max(cy-h/2.0,rect[1]))}
                    if(area<least){least=area;at=u;dx=px;dy=py};if(area==0.0){break}
                }
            }
        }
        let cx=r.x0+(r.x1-r.x0)*at+dx;let top=r.y0+(r.y1-r.y0)*at+dy-h/2.0
        if(careful){taken.add([cx-w/2.0,top,cx+w/2.0,top+h])}
        x0=min(x0,cx-w/2.0);x1=max(x1,cx+w/2.0);y0=min(y0,top);y1=max(y1,top+h)
        let color=c4Color(e,"textColor");let style=c4Css(if(color.isEmpty()){""}else{"fill:"+color})
        labels.append("<g class=\"mermaid4cj-edge-label\" data-id=\""+SvgEscaper.attribute(e.get("from")+"-"+e.get("to"))+"\">")
        if(!e.get("descr").isEmpty()){labels.append("<title>"+SvgEscaper.text(e.get("descr"))+"</title>")}
        labels.append(c4Rect(cx-w/2.0,top,w,h)+" rx=\"3\" fill=\"var(--_bg)\"/>"+c4Link(e,lab.paint(cx,top+lab.height/2.0,attrs:style)+c4Tech(tl,cx,top+lab.height+tl.height/2.0,style))+"</g>")
    }
    let clusters=StringBuilder();let nodes=StringBuilder()
    for(i in 0..layout.order.size) {
        let group=layout.order[i]
        if(i>0) {
            let v=group.item;clusters.append("<g class=\"mermaid4cj-cluster mermaid4cj-c4-"+v.kind+"\" data-id=\""+SvgEscaper.attribute(v.alias)+"\">")
            let stroke=c4Color(v,"borderColor");let fill=c4Color(v,"bgColor");let fc=c4Color(v,"fontColor")
            let css="rx:var(--_r)"+(if(fill.isEmpty()){""}else{";fill:"+fill})+(if(stroke.isEmpty()){""}else{";stroke:"+stroke})
            clusters.append(c4Rect(group.x,group.y,group.w,group.h)+" fill=\"none\" stroke=\"var(--_b)\""+(if(v.kind=="node"){""}else{" stroke-dasharray=\"6 4\""})+c4Css(css)+"/>")
            let text=StringBuilder();var yy=group.y+10.0;let attrs=[" class=\"mermaid4cj-cluster-label\" font-weight=\"var(--_hw)\""," class=\"mermaid4cj-c4-type\""+c4A("font-size",small)," class=\"mermaid4cj-c4-descr\""+c4A("font-size",small)]
            for(k in 0..group.labels.size){let lab=group.labels[k];let color=(if(k>0){" fill=\"var(--_m)\""}else{""})+c4Css(if(fc.isEmpty()){""}else{"fill:"+fc})
                text.append(c4Left(lab,group.x+group.headX,yy,attrs[k]+color));yy+=lab.height}
            clusters.append(c4Link(v,text.toString())+"</g>")
        }
        for(b in group.nodes) {
            let item=b.item;let dx=if(b.form=="h-cyl") {-min(12.0,b.h/4.0)/2.0}else{0.0}
            let dy=if(b.form=="person"){13.0}else if(b.form=="cyl"){min(12.0,max(6.0,b.w/14.0))/2.0}else{0.0}
            let color=c4Color(item,"fontColor");let ink=c4Css(if(color.isEmpty()){""}else{"fill:"+color});let muted=" fill=\"var(--_m)\""+ink

            let attrs=[" class=\"mermaid4cj-c4-type\""+c4A("font-size",small-1.0)+muted," class=\"mermaid4cj-label\" font-weight=\"var(--_hw)\""+ink,
                " class=\"mermaid4cj-c4-techn\""+c4A("font-size",small)+muted," class=\"mermaid4cj-c4-descr\""+c4A("font-size",small)+ink]
            var yy=dy-b.textH/2.0;let text=StringBuilder()
            for(k in 0..4){let lab=b.labels[k];text.append(lab.paint(dx,yy+lab.height/2.0,attrs:attrs[k]));yy+=lab.height;if(k==2){yy+=4.0}}
            nodes.append("<g class=\"mermaid4cj-node mermaid4cj-shape-"+b.form+" mermaid4cj-c4-"+item.kind+(if(item.kind.startsWith("external")){" mermaid4cj-c4-external"}else{""})+"\" data-id=\""+SvgEscaper.attribute(item.alias)+"\" transform=\"translate("+archPt(b.x+b.w/2.0,b.y+b.h/2.0)+")\">"+c4Link(item,c4Shape(b)+text.toString())+"</g>")
        }
    }
    let title=t.text(m.title,size,if(tight){room}else{4000.0},bold:true);let th=if(title.height>0.0){title.height+12.0}else{0.0}
    let inner=max(x1-x0,title.width);let width=ceil(inner+16.0);let height=ceil(y1-y0+th+16.0)
    let body=StringBuilder();body.append(title.paint(width/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\""))
    body.append("<g transform=\"translate("+archPt(8.0-x0+(inner-(x1-x0))/2.0,8.0+th-y0)+")\">")
    for((key,props,s) in [("clusters","",clusters.toString()),("edges"," fill=\"none\" stroke=\"var(--_l)\" stroke-linecap=\"round\"",edges.toString()),
        ("nodes","",nodes.toString()),("edge-labels",c4A("font-size",small),labels.toString())] where !s.isEmpty()){body.append("<g class=\"mermaid4cj-"+key+"\""+props+">"+s+"</g>")}
    body.append("</g>");return (width,familySvgDocument(opts,DiagramKind.C4,"c4",width,height,body.toString()),lanes.squeezed)
}
internal func prepareC4(context:MermaidSourceContext):MermaidPreparedRender {
    try{let m=parseC4(context.body,context.metadata.title ?? "")
        return MermaidPreparedRender(DiagramKind.C4,context.body.size,{opts=>
            let loose=c4Draw(m,opts,false,36.0);let available=opts.availableWidth ?? 0.0
            let svg=if(available>0.0 && loose[0]>available){var tight=c4Draw(m,opts,true,36.0);for(gap in [60.0,84.0,108.0] where tight[2]>0){let wider=c4Draw(m,opts,true,gap);if(wider[2]<tight[2]){tight=wider}};if(tight[0]<loose[0]){tight[1]}else{loose[1]}}else{loose[1]}
            MermaidRenderResult(svg,kind:DiagramKind.C4)
        })
    } catch(e:Exception){return chartFailed(context,DiagramKind.C4,e.message)}
}
