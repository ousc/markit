package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument}
import std.collection.{ArrayList,HashMap}
import std.math.{abs,sqrt,ceil,floor}

private class WardPlot {
    WardPlot(let t:ChartTools,let w:Float64,let h:Float64,let tight:Bool) {}
    var minX=0.0
    var minY=0.0
    var maxX=0.0
    var maxY=0.0
    func bounds(a:Float64,b:Float64,c:Float64,d:Float64):Unit {
        minX=min(minX,a);minY=min(minY,b);maxX=max(maxX,c);maxY=max(maxY,d)
    }
    func px(v:Float64):Float64{return v/100.0*w}
    func py(v:Float64):Float64{return h-v/100.0*h}
    func text(s:String,size:Float64,bold!:Bool=false):ChartText {
        return t.text(s,size,if(tight){max(64.0,min(120.0,w/2.0))}else{4000.0},bold:bold)
    }
    func center(l:ChartText,x:Float64,y:Float64,attrs:String):String {
        bounds(x-l.width/2.0,y-l.height/2.0,x+l.width/2.0,y+l.height/2.0)
        if(!l.bold && l.label.lines.size==1){
            let plain=StringBuilder()
            var styled=false
            for(r in l.label.lines[0].runs){
                let f=r.run.font
                if(f.weight>=600 || f.italic || f.monospace || r.run.underline){styled=true}
                plain.append(r.run.text)
            }
            if(!styled){
                return "<text"+attrs+wa("x",x)+wa("y",y+l.size*0.35)+" text-anchor=\"middle\">"+SvgEscaper.text(plain.toString())+"</text>"
            }
        }
        return l.paint(x,y,attrs:attrs)
    }
    func start(l:ChartText,x:Float64,y:Float64,attrs:String):String {
        bounds(x,y-l.size,x+l.width,y-l.size+l.height+4.0)
        let spans=StringBuilder()
        for(i in 0..l.label.lines.size){
            var at=wa("x",x)+wa("y",y+Float64(i)*l.step)
            var style=""
            var fragment=StringBuilder()
            for(r in l.label.lines[i].runs){
                let f=r.run.font
                let next=(if(f.weight>=600 && !l.bold){" font-weight=\"var(--_w)\""}else{""})+
                    (if(f.italic){" font-style=\"italic\""}else{""})+
                    (if(f.monospace){" font-family=\"var(--_fm)\""}else{""})
                if(next!=style && !fragment.toString().isEmpty()){
                    spans.append("<tspan"+at+style+">"+SvgEscaper.text(fragment.toString())+"</tspan>")
                    at="";fragment=StringBuilder()
                }
                style=next;fragment.append(r.run.text)
            }
            if(!fragment.toString().isEmpty()){spans.append("<tspan"+at+style+">"+SvgEscaper.text(fragment.toString())+"</tspan>")}
        }
        let s=spans.toString()
        return if(s.isEmpty()){""}else{"<text"+attrs+" xml:space=\"preserve\">"+s+"</text>"}
    }
}
private func wa(k:String,v:Float64):String{return " "+k+"=\""+chartNum(v)+"\""}
private func wf(size:Float64):String{return wa("font-size",size)}
private func wclip(v:Float64,lo:Float64,hi:Float64):Float64{return max(lo,min(hi,v))}
private func wCircle(x:Float64,y:Float64,r:Float64,attrs:String):String{
    return "<circle"+wa("cx",x)+wa("cy",y)+wa("r",r)+attrs+"/>"
}
private class WardPos {
    WardPos(let n:WardleyNode,var x:Float64,var y:Float64) {}
    var busy:Int64=0
    var parent=false
    func occupy(dx:Float64,dy:Float64):Unit {
        if(abs(dx)>=0.25 && abs(dy)>=0.25){
            busy=busy | (if(dx>0.0){if(dy<0.0){1}else{2}}else{if(dy<0.0){4}else{8}})
        }
    }
    func reach(p:WardPlot,small:Float64,dx:Float64,dy:Float64):Float64 {
        if(n.kind=="anchor"){
            let label=p.t.text(n.label,small,if(p.tight){max(64.0,p.w/2.0)}else{4000.0},bold:true)
            let u=dx/(label.width/2.0+5.0);let v=dy/(small*0.8)
            return 1.0/sqrt(u*u+v*v)
        }
        return if(parent){10.0/sqrt(2.0)}else if(!n.strategy.isEmpty()){12.0}else{6.0}
    }
}
private let wardStroke=" stroke=\"var(--_l)\""
private let wardBg=" fill=\"var(--_bg)\""
private let wardBold=" font-weight=\"var(--_hw)\""
private func wardDimension(t:ChartTools,key:String,fallback:Float64):Float64 {
    let value=t.num(key,fallback)
    return if(value>=1.0 && value<=1.0e6){value}else{fallback}
}
private func wardDraw(m:WardleyMap,t:ChartTools,w:Float64,natural:Float64,tight:Bool):(Float64,String){
    let h=(wclip(if(m.hasSize){m.height}else{wardDimension(t,"height",600.0)},200.0,10000.0)-96.0)*max(0.75,w/natural)
    let p=WardPlot(t,w,h,tight);p.bounds(0.0,0.0,w,h)
    let small=floor(t.font.size*0.8125+0.5);let tiny=floor(t.font.size*0.6875+0.5)
    let frame=StringBuilder();let labels=StringBuilder()
    let stages=if(m.stages.isEmpty()){["Genesis","Custom Built","Product","Commodity"]}else{m.stages.toArray()}
    var stageBottom=h;var prev=0.0
    for(i in 0..stages.size){
        let end=if(m.bounds.size==stages.size){wclip(m.bounds[i],0.0,1.0)}else{Float64(i+1)/Float64(stages.size)}
        if(i>0){frame.append("<path class=\"mermaid4cj-wardley-stage\" d=\"M"+chartNum(prev*w)+",0V"+chartNum(h)+"\" stroke=\"var(--_b)\" stroke-dasharray=\"4 4\"/>")}
        let l=t.text(stages[i],small,max(48.0,abs(end-prev)*w-12.0))
        labels.append(p.center(l,(prev+end)*w/2.0,h+8.0+l.height/2.0," class=\"mermaid4cj-wardley-stage-label\""+wf(small)+" fill=\"var(--_m)\""))
        stageBottom=max(stageBottom,h+8.0+l.height);prev=end
    }
    if(t.flag("showGrid",fallback:false)){
        for(i in 1..4){
            frame.append("<path class=\"mermaid4cj-wardley-grid\" d=\"M"+chartNum(w*Float64(i)/4.0)+",0V"+chartNum(h)+"M0,"+chartNum(h*Float64(i)/4.0)+"H"+chartNum(w)+"\" stroke=\"var(--_b)\" stroke-dasharray=\"2 6\"/>")
        }
    }
    frame.append("<path class=\"mermaid4cj-wardley-axis\" d=\"M0,0V"+chartNum(h)+"H"+chartNum(w)+"\""+wardStroke+"/>")
    let xl=p.text("Evolution",small);let yl=p.text("Visibility",small)
    let axis=" class=\"mermaid4cj-wardley-axis-label\""+wf(small)+wardBold
    labels.append(p.center(xl,w/2.0,stageBottom+6.0+xl.height/2.0,axis))
    labels.append(yl.paint(-16.0,h/2.0,attrs:axis+" transform=\"rotate(-90 -16 "+chartNum(h/2.0)+")\""))
    p.bounds(-16.0-yl.height/2.0,0.0,0.0,0.0)
    let legendTop=stageBottom+6.0+xl.height+10.0
    let pos=HashMap<String,WardPos>();let order=ArrayList<WardPos>();let aliases=HashMap<String,String>()
    for(k in ["anchor","component","pipeline"]){
        for(n in m.nodes where n.kind==k){
            let at=WardPos(n,p.px(n.x),p.py(n.y));pos[n.id]=at;order.add(at)
            if(!aliases.contains(n.label)){aliases[n.label]=n.id}
        }
    }
    let layer=StringBuilder()
    let members=HashMap<String,ArrayList<WardPos>>()
    for(child in order where child.n.kind=="pipeline"){
        let parent=child.n.id[..child.n.id.size-child.n.label.size-1]
        if(!members.contains(parent)){members[parent]=ArrayList<WardPos>()}
        members[parent].add(child)
    }
    for(a in order where members.contains(a.n.id)){
        var lo=0.0;var hi=0.0;var cy=0.0;var count=0
        for(child in members[a.n.id]){
            if(count==0){lo=child.x;hi=child.x;cy=child.y}else{lo=min(lo,child.x);hi=max(hi,child.x)};count++
        }
        if(count>0){
            a.parent=true;a.x=(lo+hi)/2.0;a.y=cy-12.0-10.0/6.0
            p.bounds(lo-15.0,cy-12.0,hi+15.0,cy+12.0)
            layer.append("<g class=\"mermaid4cj-wardley-pipeline\"><rect"+wa("x",lo-15.0)+wa("y",cy-12.0)+wa("width",hi-lo+30.0)+" height=\"24\" fill=\"var(--_s)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\"/>")
            if(count>1){layer.append("<path d=\"M"+archPt(lo,cy)+"H"+chartNum(hi)+"\""+wardStroke+" stroke-dasharray=\"4 4\"/>")}
            layer.append("</g>")
        }
    }
    let links=StringBuilder()
    for(e in m.links){
        let sid=if(pos.contains(e.source)){e.source}else{aliases.get(e.source) ?? e.source}
        let tid=if(pos.contains(e.target)){e.target}else{aliases.get(e.target) ?? e.target}
        if(!pos.contains(sid) || !pos.contains(tid)){continue}
        let a=pos[sid];let b=pos[tid]
        if(a.n.kind=="pipeline" && a.n.id==b.n.id+"_"+a.n.label){continue}
        let dx=b.x-a.x;let dy=b.y-a.y;let dist=sqrt(dx*dx+dy*dy)
        if(dist<0.01){continue}
        let ux=dx/dist;let uy=dy/dist;let ar=a.reach(p,small,ux,uy);let br=b.reach(p,small,ux,uy)
        if(ar+br>=dist){continue}
        a.occupy(ux,uy);b.occupy(-ux,-uy)
        var x1=a.x+ux*ar;var y1=a.y+uy*ar;var x2=b.x-ux*br;var y2=b.y-uy*br
        var heads=""
        if(e.flow=="forward" || e.flow=="bidirectional"){
            heads+=blockMarker("arrow_point",x2,y2,ux,uy,"var(--_l)");x2-=ux*7.0;y2-=uy*7.0
        }
        if(e.flow=="backward" || e.flow=="bidirectional"){
            heads+=blockMarker("arrow_point",x1,y1,-ux,-uy,"var(--_l)");x1+=ux*7.0;y1+=uy*7.0
        }
        links.append("<g class=\"mermaid4cj-edge\" data-id=\""+SvgEscaper.attribute(sid+"-"+tid)+"\"><path d=\"M"+archPt(x1,y1)+"L"+archPt(x2,y2)+"\""+wardStroke+(if(e.dashed){" stroke-dasharray=\"6 6\""}else{""})+"/>"+heads)
        if(!e.label.isEmpty()){
            let l=t.text(e.label,tiny+1.0,200.0);let side=if(ux>=0.0){1.0}else{-1.0}
            let nx=uy*side;let ny= -ux*side;let away=5.0+abs(nx)*l.width/2.0+abs(ny)*l.height/2.0
            links.append(p.center(l,(a.x+b.x)/2.0+nx*away,(a.y+b.y)/2.0+ny*away," class=\"mermaid4cj-edge-label\""+wf(tiny+1.0)+" fill=\"var(--_m)\""))
        }
        links.append("</g>")
    }
    let edgeText=links.toString()
    if(!edgeText.isEmpty()){layer.append("<g class=\"mermaid4cj-edges\" fill=\"none\">"+edgeText+"</g>")}
    let trends=StringBuilder()
    for(a in order){
        if(let Some(v)<-a.n.evolveTo){
            let x=p.px(v);let y=p.py(a.n.y);let dx=x-a.x;let dy=y-a.y;let d=sqrt(dx*dx+dy*dy)
            trends.append("<g class=\"mermaid4cj-wardley-trend\">")
            if(d>0.0){
                let ux=dx/d;let uy=dy/d;let r=a.reach(p,small,ux,uy)
                if(d>r+10.0){
                    let ex=x-ux*8.0;let ey=y-uy*8.0
                    trends.append("<path d=\"M"+archPt(a.x+ux*r,a.y+uy*r)+"L"+archPt(ex-ux*7.0,ey-uy*7.0)+"\" stroke=\"var(--_c)\" stroke-dasharray=\"4 4\"/>"+blockMarker("arrow_point",ex,ey,ux,uy,"var(--_c)"))
                }
            }
            p.bounds(x-6.0,y-6.0,x+6.0,y+6.0)
            trends.append(wCircle(x,y,6.0,wardBg+" stroke=\"var(--_c)\"")+"</g>")
        }
    }
    let trendText=trends.toString()
    if(!trendText.isEmpty()){layer.append("<g class=\"mermaid4cj-wardley-trends\" fill=\"none\">"+trendText+"</g>")}
    for(a in order){
        let n=a.n;let x=a.x;let y=a.y;let strategy=n.strategy
        layer.append("<g class=\"mermaid4cj-node\" data-id=\""+SvgEscaper.attribute(n.id)+"\">")
        if(!strategy.isEmpty()){
            let fill=match(strategy){case "outsource"=>"var(--_m)";case "buy"=>"var(--_a)";case "build"=>"var(--_s)";case _=>"var(--_bg)"}
            layer.append(wCircle(x,y,12.0," fill=\""+fill+"\""+wardStroke))
        }
        if(strategy=="market"){
            let bx=7.2*sqrt(3.0)/2.0;let by=y+3.6
            layer.append("<path d=\"M"+archPt(x,y-7.2)+"L"+archPt(x-bx,by)+"H"+chartNum(x+bx)+"Z\" fill=\"none\""+wardStroke+"/>")
            for((cx,cy) in [(x,y-7.2),(x-bx,by),(x+bx,by)]){layer.append(wCircle(cx,cy,4.2,wardBg+wardStroke))}
        }else if(a.parent){layer.append("<rect"+wa("x",x-5.0)+wa("y",y-5.0)+" width=\"10\" height=\"10\""+wardBg+wardStroke+"/>")}
        else if(n.kind!="anchor"){layer.append(wCircle(x,y,6.0,wardBg+wardStroke))}
        if(n.inertia){
            let offset=(if(a.parent){5.0}else{6.0})+10.0+(if(strategy.isEmpty()){0.0}else{10.0})
            layer.append("<rect"+wa("x",x+offset)+wa("y",y-6.0)+" width=\"4\" height=\"12\" fill=\"var(--_l)\"/>")
        }
        let attrs=" class=\"mermaid4cj-label\""+wf(small)
        if(n.kind=="anchor"){
            let l=t.text(n.label,small,if(tight){max(64.0,w/2.0)}else{4000.0},bold:true)
            layer.append(p.center(l,x+(if(n.hasOffset){n.labelDx}else{0.0}),y+(if(n.hasOffset){n.labelDy}else{-3.0}),attrs+wardBold))
        }else{
            let l=p.text(n.label,small);let lift=if(strategy.isEmpty()){8.0}else{18.0}
            if(n.hasOffset){layer.append(p.start(l,x+wclip(n.labelDx,-5000.0,5000.0),y+wclip(n.labelDy,-5000.0,5000.0),attrs))}
            else if(n.kind=="pipeline"){layer.append(p.center(l,x,y+16.0+l.height/2.0,attrs))}
            else{
                let corner=if((a.busy & 1)==0){1}else if((a.busy & 2)==0){2}else if((a.busy & 4)==0){4}else if((a.busy & 8)==0){8}else{1}
                layer.append(p.start(l,if(corner==1 || corner==2){x+lift}else{x-lift-l.width},if(corner==1 || corner==4){y-lift}else{y+lift+small*0.75},attrs))
            }
        }
        p.bounds(x-12.0,y-12.0,x+32.0,y+12.0);layer.append("</g>")
    }
    let listed=ArrayList<(Int64,ChartText)>()
    for((idx,caption,ex,vis) in m.annotations){
        let num=t.text(idx.toString(),tiny,4000.0,bold:true);let x=p.px(ex);let y=p.py(vis);let r=max(10.0,num.width/2.0+4.0)
        p.bounds(x-r,y-r,x+r,y+r)
        layer.append("<g class=\"mermaid4cj-wardley-annotation\">"+wCircle(x,y,r,wardBg+wardStroke)+num.paint(x,y,attrs:wf(tiny)+wardBold)+"</g>")
        if(!caption.isEmpty()){
            let l=t.text(idx.toString()+". "+caption,small,if(tight){max(80.0,w-20.0)}else{320.0})
            var at=listed.size
            listed.add((idx,l))
            while(at>0 && listed[at-1][0]>idx){listed[at]=listed[at-1];at--}
            listed[at]=(idx,l)
        }
    }
    if(!listed.isEmpty()){
        var cw=0.0;var ch=14.0
        for((_,l) in listed){cw=max(cw,l.width);ch+=l.height}
        cw+=20.0
        var bx=0.0;var by=legendTop
        if(let Some((ex,vis))<-m.annotationsBox){bx=wclip(p.px(ex),0.0,max(0.0,w-cw));by=wclip(p.py(vis),0.0,max(0.0,h-ch))}
        p.bounds(bx,by,bx+cw,by+ch)
        layer.append("<g class=\"mermaid4cj-wardley-annotations\"><rect"+wa("x",bx)+wa("y",by)+wa("width",cw)+wa("height",ch)+wardBg+" stroke=\"var(--_b)\" style=\"rx:var(--_r)\"/>")
        var y=by+7.0
        for((_,l) in listed){layer.append(p.start(l,bx+10.0,y+l.step/2.0+small*0.35,wf(small)));y+=l.height}
        layer.append("</g>")
    }
    for((name,ex,vis) in m.notes){
        layer.append(p.start(t.text(name,small,min(360.0,w*0.6),bold:true),p.px(ex),p.py(vis)," class=\"mermaid4cj-wardley-note\""+wf(small)+wardBold))
    }
    for(slow in [false,true]){
        for((name,ex,vis,backward) in m.forces where slow==backward){
            let x=p.px(ex);let y=p.py(vis);let tip=if(slow){x}else{x+60.0};let tail=if(slow){x+60.0}else{x};let neck=if(slow){x+20.0}else{x+40.0}
            let path="M"+archPt(tail,y-15.0)+"H"+chartNum(neck)+"V"+chartNum(y-23.0)+"L"+archPt(tip,y)+"L"+archPt(neck,y+23.0)+"V"+chartNum(y+15.0)+"H"+chartNum(tail)+"Z"
            p.bounds(x,y-23.0,x+60.0,y+23.0)
            layer.append("<g class=\"mermaid4cj-wardley-force\"><path d=\""+path+"\" fill=\"var(--_s)\""+wardStroke+"/>"+p.center(t.text(name,tiny+1.0,160.0,bold:true),x+30.0,y+35.0,wf(tiny+1.0)+wardBold)+"</g>")
        }
    }
    let title=t.text(m.title,t.font.size,if(tight){max(80.0,w)}else{4000.0},bold:true)
    let titleH=if(title.height>0.0){title.height+12.0}else{0.0}
    let left=min(p.minX,w/2.0-title.width/2.0);let right=max(p.maxX,w/2.0+title.width/2.0)
    let tx=8.0-left;let ty=8.0+titleH-p.minY
    let width=ceil(right-left+16.0);let height=ceil(p.maxY-p.minY+titleH+16.0)
    let content=title.paint(tx+w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+
        "<g transform=\"translate("+archPt(tx,ty)+")\"><g class=\"mermaid4cj-wardley-frame\" fill=\"none\">"+frame.toString()+"</g>"+labels.toString()+layer.toString()+"</g>"
    return (width,familySvgDocument(t.options,DiagramKind.Wardley,"wardley",width,height,content))
}
internal func wardRender(m:WardleyMap,o:MermaidRenderOptions):String {
    let t=ChartTools(o,DiagramKind.Wardley,"wardley-beta")
    let natural=wclip(if(m.hasSize){m.width}else{wardDimension(t,"width",900.0)},200.0,10000.0)-96.0
    var plot=natural
    var result=wardDraw(m,t,plot,natural,false)
    let available=o.availableWidth ?? 0.0
    if(available>0.0 && result[0]>available){
        result=wardDraw(m,t,plot,natural,true)
        for(_ in 0..3){
            if(result[0]<=available || plot<=min(natural,160.0)){break}
            plot=max(min(natural,160.0),plot-(result[0]-available))
            result=wardDraw(m,t,plot,natural,true)
        }
    }
    return result[1]
}
