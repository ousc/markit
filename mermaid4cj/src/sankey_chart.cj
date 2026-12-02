package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{familySvgDocument,SvgEscaper}
import std.collection.{ArrayList,HashMap}
import std.math.{abs,ceil,floor}
import std.regex.Regex

private class SankeyLabel {
    SankeyLabel(let value:String,let width:Float64,var left:Float64,var y:Float64,var after:Bool){}
}
private func sankeyGradientId(value:String):String{
    var a:UInt64=2166136261
    var b:UInt64=5381
    func add(c:UInt64):Unit{
        a=((a ^ c)*16777619) & 0xffffffff
        b=(b*33+c) & 0xffffffff
    }
    for(r in value.runes()){
        let c=UInt64(UInt32(r))
        if(c<65536){add(c)}else{add(55296+(c-65536)/1024);add(56320+(c-65536)%1024)}
    }
    func base36(v:UInt64):String{
        let alphabet="0123456789abcdefghijklmnopqrstuvwxyz"
        var x=v;var result=""
        while(true){
            let i=Int64(x%36);result=alphabet[i..i+1]+result;x/=36
            if(x==0){return result}
        }
        return result
    }
    return base36(a)+base36(b)
}
private let sankeyPrefix=Regex("^[A-Za-z0-9_-]+$")
private func sankeyDraw(data:SankeyData,titleText:String,t:ChartTools,width:Float64,natural:Float64):NineDrawing{
    let size=t.font.size
    let least=floor(size*0.625+0.5)
    var small=max(least,floor(size*0.875*min(1.0,width/natural)+0.5))
    func opt(key:String,defaultValue:Float64,low:Float64,high:Float64):Float64{
        let v=t.num(key,defaultValue);return if(v<low){defaultValue}else{min(high,v)}
    }
    let height=opt("height",400.0,1.0,10000.0)
    let bar=min(width,opt("nodeWidth",10.0,1.0,200.0))
    let values=t.flag("showValues")
    let gap=opt("nodePadding",12.0,0.0,200.0)+(if(values){15.0}else{0.0})
    let align=t.str("nodeAlignment");let outlined=t.str("labelStyle")=="outlined"
    let tallest=sankeyLayout(data,width,height,bar,gap,small*1.15,align)
    let crowded=max(least,floor(height/Float64(tallest)/1.8+0.5))
    if(crowded<small){small=crowded;sankeyLayout(data,width,height,bar,gap,small*1.15,align)}
    let nodes=data.nodes
    var central:Int64=0;var most=0.0
    for(node in nodes where node.value>most){most=node.value;central=node.layer}
    func valueAffix(key:String):String{
        if(let Some(MermaidThemeValue.Number(v))<-t.config.familySettings.get(t.prefix+key)){
            return mermaidJsNumberString(v)
        }
        return mermaidDecodeEntities(t.str(key))
    }
    let prefix=valueAffix("prefix");let suffix=valueAffix("suffix")
    let number={v:Float64=>if(abs(v)<1e15){chartNum(floor(v*100.0+0.5)/100.0)}else{mermaidJsNumberString(v)}}
    let name={i:Int64=>mermaidDecodeEntities(nodes[i].id)}
    let labels=ArrayList<SankeyLabel>()
    let style=MermaidFontStyle(family:t.font.family,size:small)
    var x0=0.0;var x1=width;var y0=0.0;var y1=height
    let smallMargin=small*0.75;let lineHeight=small*1.5
    for(i in 0..nodes.size){
        let node=nodes[i];let v=if(values){prefix+number(node.value)+suffix}else{""}
        let text=name(i)+(if(values){" "+v}else{""});let w=t.measurer.measureText(text,style).width
        let after=if(outlined){node.layer>=central}else{node.x<width/2.0}
        let left=if(after){node.x+bar+6.0}else{node.x-6.0-w};let y=node.center()
        labels.add(SankeyLabel(v,w,left,y,after));x0=min(x0,left);x1=max(x1,left+w)
        y0=min(y0,y-smallMargin);y1=max(y1,y+smallMargin)
    }
    func overlaps(i:Int64,left:Float64,y:Float64):Bool{
        for(j in 0..labels.size where i!=j){
            let a=labels[j]
            if(abs(a.y-y)<lineHeight && left<a.left+a.width+6.0 && left+labels[i].width>a.left-6.0){return true}
        }
        return false
    }
    func place(i:Int64):Unit{
        let l=labels[i];let n=nodes[i]
        if(nodes.size>300 || !overlaps(i,l.left,l.y)){return}
        for(dy in [0.0,-lineHeight,lineHeight]){
            for(after in [l.after,!l.after]){
                let left=if(after){n.x+bar+6.0}else{n.x-6.0-l.width};let y=l.y+dy
                if(left<x0 || left+l.width>x1 || y-smallMargin<y0 || y+smallMargin>y1 || overlaps(i,left,y)){continue}
                let own=max(0.0,max(n.y-y,y-n.y-n.height));var ok=true
                for(j in 0..nodes.size where i!=j){
                    let peer=nodes[j]
                    if((left<peer.x+bar+6.0 && left+l.width>peer.x-6.0 && y-smallMargin<peer.y+peer.height && y+smallMargin>peer.y) ||
                        (peer.x==n.x && max(0.0,max(peer.y-y,y-peer.y-peer.height))<=own)){ok=false;break}
                }
                if(ok){l.after=after;l.left=left;l.y=y;return}
            }
        }
    }
    let rects=StringBuilder();let texts=StringBuilder();let paths=StringBuilder();let defs=StringBuilder()
    let colors=Array<String>(nodes.size,{i=>t.palette.color(i)})
    let custom=Array<String>(nodes.size,{i=>let v=t.str("nodeColors."+nodes[i].id);if(chartSafeStyleValue(v)){SvgEscaper.attribute(v)}else{""}})
    let color={i:Int64=>if(custom[i].isEmpty()){colors[i]}else{custom[i]}}
    let fill={v:String=>if(v.isEmpty()){""}else{" style=\"fill:"+v+";\""}}
    for(i in 0..nodes.size){
        let n=nodes[i];let h=max(1.0,n.height);let id=nineEsc(n.id)
        rects.append("<rect class=\"mermaid4cj-sankey-node\" data-id=\""+id+"\""+relAttr("x",n.x)+relAttr("y",n.y)+relAttr("width",bar)+relAttr("height",h)+relAttr("rx",min(2.0,h/2.0))+" fill=\""+colors[i]+"\""+fill(custom[i])+"/>")
        place(i)
        let l=labels[i];let position=relAttr("x",if(l.after){n.x+bar+6.0}else{n.x-6.0})+relAttr("y",l.y+small*0.35)+" text-anchor=\""+(if(l.after){"start"}else{"end"})+"\""
        let escaped=SvgEscaper.text(name(i));let v=SvgEscaper.text(l.value)
        texts.append("<g class=\"mermaid4cj-label\" data-id=\""+id+"\">")
        if(outlined){texts.append("<text"+position+" fill=\"none\" stroke=\"var(--_bg)\" stroke-width=\"3\" stroke-linejoin=\"round\">"+escaped+(if(values){" "+v}else{""})+"</text>")}
        texts.append("<text"+position+">"+escaped+(if(values){" <tspan class=\"mermaid4cj-sankey-value\" fill=\"var(--_m)\">"+v+"</tspan>"}else{""})+"</text></g>")
    }
    let gradients=HashMap<String,String>()
    let mode=t.str("linkColor",fallback:"gradient")
    for(link in data.links){
        let a=nodes[link.src];let b=nodes[link.dst];let x=a.x+bar;let z=b.x;let mid=(x+z)/2.0
        let half=max(1.0,link.thickness)/2.0;let sy=link.sy;let ty=link.ty
        let end=if(mode=="target"){link.dst}else{link.src}
        var paint="fill=\""+colors[end]+"\""+fill(if(!["gradient","source","target"].contains(mode) && chartSafeStyleValue(mode)){SvgEscaper.attribute(mode)}else{custom[end]})
        if(mode=="gradient" && sankeyPrefix.find(t.options.idPrefix).isSome()){
            let stops=relAttr("x1",x)+relAttr("x2",z)+"><stop offset=\"0\" stop-color=\""+color(link.src)+"\"/><stop offset=\"1\" stop-color=\""+color(link.dst)+"\"/>"
            if(!gradients.contains(stops)){
                let id=SvgEscaper.attribute(t.options.idPrefix)+"-sankey-"+sankeyGradientId(stops.trimAsciiStart().replace("--mmd-series-","--mermaid4cj-series-"))
                gradients[stops]=id;defs.append("<linearGradient id=\""+id+"\" gradientUnits=\"userSpaceOnUse\""+stops+"</linearGradient>")
            }
            paint="fill=\"url(#"+gradients[stops]+") "+color(link.src)+"\""
        }
        let path="M"+relPt(x,sy-half)+"C"+relPt(mid,sy-half)+" "+relPt(mid,ty-half)+" "+relPt(z,ty-half)+"L"+relPt(z,ty+half)+"C"+relPt(mid,ty+half)+" "+relPt(mid,sy+half)+" "+relPt(x,sy+half)+"Z"
        paths.append("<path class=\"mermaid4cj-sankey-link\" data-id=\""+nineEsc(a.id)+"-&gt;"+nineEsc(b.id)+"\" d=\""+path+"\" "+paint+"><title>"+SvgEscaper.text(name(link.src))+" → "+SvgEscaper.text(name(link.dst))+": "+SvgEscaper.text(prefix+number(link.value)+suffix)+"</title></path>")
    }
    let room=t.options.availableWidth ?? 0.0
    let title=t.text(titleText,size,if(room>0.0){max(80.0,room-16.0)}else{4000.0},bold:true)
    let th=if(title.height>0.0){title.height+12.0}else{0.0};let inner=max(x1-x0,title.width)
    let w=ceil(inner+16.0);let h=ceil(y1-y0+th+16.0)
    let content=title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+"<g transform=\"translate("+relPt(8.0-x0+(inner-(x1-x0))/2.0,8.0+th-y0)+")\">"+
        (if(gradients.isEmpty()){""}else{"<defs>"+defs.toString()+"</defs>"})+"<g class=\"mermaid4cj-sankey-links\" fill-opacity=\"0.4\">"+paths.toString()+"</g><g class=\"mermaid4cj-sankey-nodes\">"+rects.toString()+"</g><g class=\"mermaid4cj-labels\""+relAttr("font-size",small)+">"+texts.toString()+"</g></g>"
    return NineDrawing(w,h,content)
}
internal func prepareSankey(context:MermaidSourceContext):MermaidPreparedRender{
    let kind=DiagramKind.Sankey
    let parsed=try{sankeyParse(context.body)}catch(e:Exception){return chartFailed(context,kind,e.message)}
    return MermaidPreparedRender(kind,context.body.size,{opts=>
        try{
            let model=parsed.workingCopy();let t=ChartTools(opts,kind,"sankey")
            let conf=t.num("width",600.0);let natural=if(conf>=1.0){min(10000.0,conf)}else{600.0}
            let room=opts.availableWidth ?? 0.0;var plot=natural;let least=min(160.0,natural)
            var d=sankeyDraw(model,context.metadata.title ?? "",t,plot,natural)
            for(_ in 0..3 where room>0.0 && d.width>room && plot>least){
                plot=max(least,plot-(d.width-room));d=sankeyDraw(model,context.metadata.title ?? "",t,plot,natural)
            }
            MermaidRenderResult(familySvgDocument(opts,kind,"sankey",d.width,d.height,d.content),kind:kind)
        }catch(e:Exception){MermaidRenderResult("",kind:kind,diagnostics:[e.message],supported:false)}
    })
}
