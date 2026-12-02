package mermaid4cj
import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument}
import std.collection.{ArrayList,HashMap}
import std.math.{abs,sqrt,ceil}

private let cyNames=["complex","complicated","chaotic","clear","confusion"]
private class CyItem { let text:String; CyItem(text:String){this.text=text} }
private class CyDomain { let name:String; let items=ArrayList<CyItem>(); CyDomain(name:String){this.name=name} }
private class CyTransition { let from:String; let to:String; let label:String; CyTransition(from:String,to:String,label:String){this.from=from;this.to=to;this.label=label} }
private class CyModel { var title:String; let domains=HashMap<String,CyDomain>(); let transitions=ArrayList<CyTransition>(); CyModel(title:String){this.title=title} }
private func cyUnquote(s:String):String{let v=s.trimAscii();if(v.size>=2 && ((v[0]==b'"'&&v[v.size-1]==b'"')||(v[0]==b'\''&&v[v.size-1]==b'\''))){return v[1..v.size-1]};return v}
private func cyParse(c:MermaidSourceContext):CyModel{
    let m=CyModel(c.metadata.title ?? "");for(n in cyNames){m.domains[n]=CyDomain(n)}
    var current:?CyDomain=None;var seen=false
    for(raw in c.body.split("\n",removeEmpty:false)){var s=raw.trimAscii();if(let Some(comment)<-s.indexOf("%%")){s=s[..comment].trimAscii()};if(s.isEmpty()){continue}
        if(!seen){if(s.startsWith("cynefin-beta")){seen=true;continue};throw IllegalArgumentException("Expected cynefin-beta")}
        if(s.startsWith("title ")){m.title=s[6..].trimAscii();continue};if(s.startsWith("accTitle")||s.startsWith("accDescr")){continue}
        if(let Some(k)<-s.indexOf("-->") && k>0){let a=s[..k].trimAscii();var r=s[k+3..].trimAscii();var label="";if(let Some(colon)<-r.indexOf(":")){label=cyUnquote(r[colon+1..]);r=r[..colon].trimAscii()};if(!m.domains.contains(a)||!m.domains.contains(r)){throw IllegalArgumentException("Unknown Cynefin domain")};m.transitions.add(CyTransition(a,r,label));current=None;continue}
        if(m.domains.contains(s)){m.domains[s].items.clear();current=Some(m.domains[s]);continue};if(let Some(d)<-current){d.items.add(CyItem(cyUnquote(s)));continue};throw IllegalArgumentException("Expected domain or item")
    };if(!seen){throw IllegalArgumentException("Expected cynefin-beta")};return m
}
private func cySubtitle(name:String):String {
    if(name=="complex"){return "Probe → Sense → Respond"}
    if(name=="complicated"){return "Sense → Analyse → Respond"}
    if(name=="chaotic"){return "Act → Sense → Respond"}
    if(name=="clear"){return "Sense → Categorise → Respond"}
    return "Disorder"
}
private func cyDraw(m:CyModel,o:MermaidRenderOptions):String{
    let t=ChartTools(o,DiagramKind.Cynefin,"cynefin");let size=t.font.size;let small=size*0.875;var qW=320.0;var qH=220.0;let pad=8.0;let title=t.text(m.title,size,4000.0,bold:true);let titleHeight=if(title.height>0.0){title.height+12.0}else{0.0};let blockWidths=HashMap<String,Float64>();let blockHeights=HashMap<String,Float64>()
    for((n,label,practice) in [("complex","Complex","Emergent Practices"),("complicated","Complicated","Good Practices"),("chaotic","Chaotic","Novel Practices"),("clear","Clear","Best Practices"),("confusion","Confusion","Disorder")]){
        let heading=t.text(label,size,4000.0,bold:true)
        var bw=max(heading.width,t.text(practice,13.0,4000.0).width)
        if(n!="confusion"){bw=max(bw,t.text(cySubtitle(n),13.0,4000.0).width)}
        var bh=heading.height+if(n=="confusion"){20.0}else{40.0}
        if(!m.domains[n].items.isEmpty()){bh+=4.0}
        for(item in m.domains[n].items){let z=t.text(item.text,14.0,200.0);bw=max(bw,z.width+20.0);bh+=6.0+max(z.height,21.0)+8.0}
        blockWidths[n]=bw;blockHeights[n]=bh
        if(n!="confusion"){qW=max(qW,bw+40.0);qH=max(qH,bh+40.0)}
    }
    let ellipseRx=max(88.0,blockWidths["confusion"]*0.71+8.0)
    let ellipseRy=max(64.0,blockHeights["confusion"]*0.71+6.0)
    for(n in ["complex","complicated","chaotic","clear"]){
        let bw=blockWidths[n];let bh=blockHeights[n]
        let dx=(qW-bw)/2.0;let dy=(qH-bh)/2.0
        if((dx/(ellipseRx+10.0))**2.0+(dy/(ellipseRy+10.0))**2.0<1.0){
            let wider=bw+2.0*(ellipseRx+10.0);let taller=bh+2.0*(ellipseRy+10.0)
            if(wider*qH<=qW*taller){qW=max(qW,wider)}else{qH=max(qH,taller)}
        }
    }
    let ox=pad;let oy=pad+titleHeight;let cx=ox+qW;let cy=oy+qH;let right=ox+qW*2.0;let bottom=oy+qH*2.0;let pal=SeriesPalette(o,DiagramKind.Cynefin);let fills=StringBuilder();let overlays=StringBuilder();let nodes=StringBuilder();let regions=HashMap<String,(Float64,Float64)>()
    let seedId=if(o.idPrefix.endsWith("-css")){o.idPrefix[..o.idPrefix.size-4]}else{o.idPrefix}
    let seed=cySeed(seedId)
    let fold=cyWave(oy,cy,cx,seed,true,false,true)
    let west=cyWave(ox,cx,cy,seed+100,false,false,true)
    let east=cyWave(cx,right,cy,seed+200,false,true,false)
    let dropHeight=bottom-cy;let amp=qW*2.0*0.03
    let drop=[cx,cy,cx+amp,cy+dropHeight*0.2,cx-amp*1.5,cy+dropHeight*0.55,cx+amp*0.5,cy+dropHeight*0.75,cx-amp,cy+dropHeight*0.85,cx+amp*0.3,cy+dropHeight*0.95,cx,bottom]
    let paths=HashMap<String,String>()
    paths["complex"]="M"+relPt(ox,oy)+"L"+relPt(fold[0],fold[1])+cyForward(fold)+cyBackward(west)+"Z"
    paths["complicated"]="M"+relPt(fold[0],fold[1])+"L"+relPt(right,oy)+"L"+relPt(east[east.size-2],east[east.size-1])+cyBackward(east)+cyBackward(fold)+"Z"
    paths["chaotic"]=cyPath(west)+cyForward(drop)+"L"+relPt(ox,bottom)+"Z"
    paths["clear"]=cyPath(east)+"L"+relPt(right,bottom)+"L"+relPt(cx,bottom)+cyBackward(drop)+"Z"
    for((name,col,row,color,titleText) in [("complex",0,0,0,"Complex"),("complicated",1,0,1,"Complicated"),("chaotic",0,1,3,"Chaotic"),("clear",1,1,2,"Clear")]){let d=m.domains[name];let x=ox+qW*(Float64(col)+0.5);let y=oy+qH*(Float64(row)+0.5);regions[name]=(x,y);let title=t.text(titleText,size,4000.0,bold:true);let sub1=if(name=="complex"){"Probe → Sense → Respond"}else if(name=="complicated"){"Sense → Analyse → Respond"}else if(name=="chaotic"){"Act → Sense → Respond"}else{"Sense → Categorise → Respond"};let sub2=if(name=="complex"){"Emergent Practices"}else if(name=="complicated"){"Good Practices"}else if(name=="chaotic"){"Novel Practices"}else{"Best Practices"};var h=title.height;var w=title.width;h+=40.0;if(!d.items.isEmpty()){h+=4.0};for(i in d.items){let z=t.text(i.text,size*0.875,200.0);let bh=max(z.height,size*0.875*1.5)+8.0;w=max(w,z.width+20.0);h+=6.0+bh};fills.append("<path class=\"mermaid4cj-cynefin-region\" data-id=\""+name+"\" d=\""+paths[name]+"\" fill=\""+pal.color(color)+"\" fill-opacity=\"0.14\"/>");nodes.append("<g class=\"mermaid4cj-cynefin-domain\" data-id=\""+name+"\">"+title.paint(x,y-h/2.0+title.height/2.0,attrs:" class=\"mermaid4cj-label\" font-weight=\"var(--_hw)\"")+"<text class=\"mermaid4cj-cynefin-subtitle\" font-size=\"13\" font-style=\"italic\" fill=\"var(--_m)\" text-anchor=\"middle\" xml:space=\"preserve\"><tspan x=\""+chartNum(x)+"\" y=\""+chartNum(y-h/2.0+title.height/2.0+26.55)+"\">"+cySubtitle(name)+"</tspan></text><text class=\"mermaid4cj-cynefin-subtitle\" font-size=\"13\" font-style=\"italic\" fill=\"var(--_m)\" text-anchor=\"middle\" xml:space=\"preserve\"><tspan x=\""+chartNum(x)+"\" y=\""+chartNum(y-h/2.0+title.height/2.0+46.55)+"\">"+sub2+"</tspan></text>");var yy=y-h/2.0+title.height+50.0;for(i in d.items){let z=t.text(i.text,size*0.875,200.0);nodes.append("<g class=\"mermaid4cj-node\" data-id=\""+SvgEscaper.attribute(i.text)+"\"><rect x=\""+chartNum(x-(z.width+20.0)/2.0)+"\" y=\""+chartNum(yy)+"\" width=\""+chartNum(z.width+20.0)+"\" height=\""+chartNum(max(z.height,21.0)+8.0)+"\" fill=\"var(--_bg)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\"/>"+z.paint(x,yy+(max(z.height,21.0)+8.0)/2.0,attrs:" class=\"mermaid4cj-label\" font-size=\""+chartNum(size*0.875)+"\"")+"</g>");yy+=max(z.height,21.0)+14.0};nodes.append("</g>")}
    let conf=m.domains["confusion"];regions["confusion"]=(cx,cy);let confRy=if(conf.items.isEmpty()){64.0}else{64.93};let oval="M"+relPt(cx-88.0,cy)+"A88,"+chartNum(confRy)+" 0 1,1 "+relPt(cx+88.0,cy)+"A88,"+chartNum(confRy)+" 0 1,1 "+relPt(cx-88.0,cy)+"Z";overlays.append("<path d=\""+oval+"\" fill=\"var(--_bg)\"/><path class=\"mermaid4cj-cynefin-region\" data-id=\"confusion\" d=\""+oval+"\" fill=\""+pal.color(4)+"\" fill-opacity=\"0.18\" stroke=\"var(--_b)\" stroke-dasharray=\"4 2\"/>");let confTitle=t.text("Confusion",size,4000.0,bold:true)
    let confSub=t.text("Disorder",13.0,4000.0)
    var confHeight=confTitle.height+confSub.height
    if(!conf.items.isEmpty()){confHeight+=4.0}
    for(item in conf.items){let z=t.text(item.text,14.0,200.0);confHeight+=6.0+max(z.height,21.0)+8.0}
    var confY=cy-confHeight/2.0
    nodes.append("<g class=\"mermaid4cj-cynefin-domain\" data-id=\"confusion\">"+confTitle.paint(cx,confY+confTitle.height/2.0,attrs:" class=\"mermaid4cj-label\" font-weight=\"var(--_hw)\""))
    confY+=confTitle.height
    nodes.append("<text class=\"mermaid4cj-cynefin-subtitle\" font-size=\"13\" font-style=\"italic\" fill=\"var(--_m)\" text-anchor=\"middle\" xml:space=\"preserve\"><tspan x=\""+chartNum(cx)+"\" y=\""+chartNum(confY+confSub.height/2.0+4.55)+"\">Disorder</tspan></text>")
    confY+=confSub.height+4.0
    for(item in conf.items){
        let z=t.text(item.text,14.0,200.0);let badgeH=max(z.height,21.0)+8.0
        confY+=6.0
        nodes.append("<g class=\"mermaid4cj-node\" data-id=\""+SvgEscaper.attribute(item.text)+"\"><rect x=\""+chartNum(cx-(z.width+20.0)/2.0)+"\" y=\""+chartNum(confY)+"\" width=\""+chartNum(z.width+20.0)+"\" height=\""+chartNum(badgeH)+"\" fill=\"var(--_bg)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\"/>"+z.paint(cx,confY+badgeH/2.0,attrs:" class=\"mermaid4cj-label\" font-size=\"14\"")+"</g>")
        confY+=badgeH
    }
    nodes.append("</g>")
    let boundaries="<path d=\""+cyPath(fold)+"\"/><path d=\""+cyPath(west)+"\"/><path d=\""+cyPath(east)+"\"/><path class=\"mermaid4cj-cynefin-cliff\" d=\""+cyPath(drop)+"\" stroke=\"var(--_l)\" stroke-width=\"2\" stroke-dasharray=\"none\" stroke-linecap=\"round\"/>"
    let edges=StringBuilder()
    let seen=HashMap<String,Int64>()
    let inside={name:String,x:Float64,y:Float64=>
        let center=regions[name]
        if(name=="confusion"){
            let dx=(x-cx)/(ellipseRx+4.0);let dy=(y-cy)/(ellipseRy+4.0)
            dx*dx+dy*dy<=1.0
        }else{abs(x-center[0])<=blockWidths[name]/2.0+8.0 && abs(y-center[1])<=blockHeights[name]/2.0+8.0}
    }
    for(e in m.transitions){
        if(e.from==e.to){continue}
        let a=regions[e.from];let b=regions[e.to]
        let key=if(e.from<e.to){e.from+" "+e.to}else{e.to+" "+e.from}
        let repeat=seen.get(key) ?? 0;seen[key]=repeat+1
        let dx=b[0]-a[0];let dy=b[1]-a[1];let len=max(1.0,sqrt(dx*dx+dy*dy))
        let mx=(a[0]+b[0])/2.0;let my=(a[1]+b[1])/2.0
        let outward=if(-dy*(mx-cx)+dx*(my-cy)>=0.0){1.0}else{-1.0}
        let nx=-dy/len*outward;let ny=dx/len*outward
        let diagonal=e.from!="confusion" && e.to!="confusion" && abs(dx)>1.0 && abs(dy)>1.0
        let bow=(if(diagonal){2.0*(sqrt(ellipseRx*nx*ellipseRx*nx+ellipseRy*ny*ellipseRy*ny)+16.0)}else{len*0.15})+Float64(repeat)*56.0
        let px=mx+nx*bow;let py=my+ny*bow
        let point={v:Float64=>let u=1.0-v;(u*u*a[0]+2.0*u*v*px+v*v*b[0],u*u*a[1]+2.0*u*v*py+v*v*b[1])}
        let crossing={name:String,low:Float64,high:Float64,leaving:Bool=>
            var lo=low;var hi=high
            for(_ in 0..16){let mid=(lo+hi)/2.0;let p=point(mid);if(inside(name,p[0],p[1])==leaving){lo=mid}else{hi=mid}}
            (lo+hi)/2.0
        }
        var i:Int64=1
        while(i<=48){let p=point(Float64(i)/48.0);if(!inside(e.from,p[0],p[1])){break};i++}
        if(i>48){continue}
        let t0=crossing(e.from,Float64(i-1)/48.0,Float64(i)/48.0,true)
        while(i<=48){let p=point(Float64(i)/48.0);if(inside(e.to,p[0],p[1])){break};i++}
        let t1=if(i>48){1.0}else{crossing(e.to,Float64(i-1)/48.0,Float64(i)/48.0,false)}
        let start=point(t0);let end=point(t1)
        let blossom={x:Float64,y:Float64,z:Float64=>(1.0-t0)*(1.0-t1)*x+((1.0-t0)*t1+t0*(1.0-t1))*y+t0*t1*z}
        let qx=blossom(a[0],px,b[0]);let qy=blossom(a[1],py,b[1])
        let el=max(1.0,sqrt((end[0]-qx)*(end[0]-qx)+(end[1]-qy)*(end[1]-qy)))
        let ux=(end[0]-qx)/el;let uy=(end[1]-qy)/el
        let marker="<path class=\"mermaid4cj-marker\" d=\"M"+relPt(end[0],end[1])+"L"+relPt(end[0]-ux*8.0-uy*3.36,end[1]-uy*8.0+ux*3.36)+"L"+relPt(end[0]-ux*8.0+uy*3.36,end[1]-uy*8.0-ux*3.36)+"Z\" fill=\"var(--_l)\" stroke=\"none\"/>"
        var label=""
        if(!e.label.isEmpty()){
            let text=t.text(e.label,13.0,200.0);let mid=point((t0+t1)/2.0)
            let away=abs(nx)*text.width/2.0+abs(ny)*text.height/2.0+6.0
            let half=text.width/2.0+4.0;let x=min(max(mid[0]+nx*away,ox+half),max(right-half,ox+half))
            label=text.paint(x,mid[1]+ny*away,attrs:" class=\"mermaid4cj-edge-label\" font-size=\"13\"")
        }
        edges.append("<g class=\"mermaid4cj-edge\" data-id=\""+e.from+"-"+e.to+"\"><path d=\"M"+relPt(start[0],start[1])+"Q"+relPt(qx,qy)+" "+relPt(end[0]-ux*7.0,end[1]-uy*7.0)+"\" fill=\"none\" stroke=\"var(--_l)\"/>"+marker+label+"</g>")
    }
    let content=title.paint(ox+qW,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+"<g class=\"mermaid4cj-cynefin-regions\">"+fills.toString()+"</g><g class=\"mermaid4cj-cynefin-boundaries\" fill=\"none\" stroke=\"var(--_b)\" stroke-dasharray=\"6 3\">"+boundaries+"</g>"+overlays.toString()+nodes.toString()+(if(m.transitions.isEmpty()){""}else{"<g class=\"mermaid4cj-edges\">"+edges.toString()+"</g>"});return familySvgDocument(o,DiagramKind.Cynefin,"cynefin",ceil(max(right+pad,title.width+pad*2.0)),ceil(bottom+pad),content)
}
internal func prepareCynefin(context:MermaidSourceContext):MermaidPreparedRender{try{let m=cyParse(context);return MermaidPreparedRender(DiagramKind.Cynefin,context.body.size,{o=>MermaidRenderResult(cyDraw(m,o),kind:DiagramKind.Cynefin)})}catch(e:Exception){return chartFailed(context,DiagramKind.Cynefin,e.message)}}
