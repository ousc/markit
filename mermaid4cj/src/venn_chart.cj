package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument}
import std.collection.{ArrayList,HashMap}
import std.math.{ceil,floor}
import std.convert.*
import std.sort.sort
import std.regex.Regex

internal class VennSubset {
    VennSubset(let ids:Array<String>,let size:Float64,let label:String){}
}
internal class VennData {
    VennData(var title:String){}
    let indices=HashMap<String,Int64>()
    let sizes=HashMap<String,Float64>()
    let ids=ArrayList<String>()
    let entries=ArrayList<VennSubset>()
    let texts=ArrayList<(String,String,String)>()
    let styles=HashMap<String,String>()
}
private func vennKey(ids:Array<String>):String{return String.join(ids,delimiter:"\u{0}")}
private let vennId=Regex("^(?:\"[^\"]*\"|[A-Za-z_][\\w-]*)")
private let vennNumber=Regex("^[+-]?(?:[0-9]+(?:\\.[0-9]+)?|\\.[0-9]+)")
private let chartUnsafeStyle=Regex("(?i)url\\s*\\(|expression\\s*\\(|javascript:|[<>{};\\\\]|@import|image-set|/\\*")
internal func chartSafeStyleValue(value:String):Bool {
    if(value.isEmpty() || chartUnsafeStyle.find(value).isSome()){return false}
    return !value.runes().iterator().any({r=>
        let n=UInt32(r)
        (n<32 && n!=9 && n!=10 && n!=13) || n==127 || n==65534 || n==65535
    })
}
private let vennShapeKeys=["fill","fill-opacity","stroke","stroke-width","stroke-dasharray","stroke-dashoffset","stroke-linecap","stroke-linejoin","stroke-opacity","opacity","rx","ry"]
private let vennTextKeys=["color","font-size","font-family","font-weight","font-style","text-decoration","letter-spacing","word-spacing","opacity"]
private func vennQuoted(s:String):String{
    let v=s.trimAscii()
    return if(v.size>=2 && v.startsWith("\"") && v.endsWith("\"")){v[1..v.size-1]}else{v}
}
private class VennReader {
    VennReader(var rest:String){}
    func trim():Unit{rest=rest.trimAsciiStart()}
    func id(numeric!:Bool=false):String{
        trim()
        var m=vennId.find(rest)
        if(m.isNone() && numeric){m=vennNumber.find(rest)}
        if(m.isNone()){throw IllegalArgumentException("Expected a set identifier")}
        let word=m.getOrThrow().matchString()
        if(["set","union","venn-beta","text","style"].contains(word.toAsciiLower())){throw IllegalArgumentException("Unexpected keyword "+word)}
        rest=rest[word.size..];trim()
        return vennQuoted(word)
    }
    func ids():Array<String>{
        let list=ArrayList<String>([id()])
        while(rest.startsWith(",")){rest=rest[1..];list.add(id())}
        let ordered=list.toArray();sort(ordered);return ordered
    }
    func label():String{
        trim()
        if(!rest.startsWith("[")){return ""}
        let quoted=rest.startsWith("[\"")
        let at=if(quoted){rest.indexOf("\"]",2)}else{rest.indexOf("]",1)}
        let end=at ?? throw IllegalArgumentException("Unclosed bracket label")
        if(!quoted && (end==1 || rest[1..end].contains("\""))){throw IllegalArgumentException("Invalid bracket label")}
        let label=rest[(if(quoted){2}else{1})..end].trimAscii()
        rest=rest[end+(if(quoted){2}else{1})..];trim();return label
    }
}
private func vennRead(context:MermaidSourceContext):VennData {
    let m=VennData(context.metadata.title ?? "")
    var header=false;var current="";var indented=false
    for(raw in context.body.split("\n",removeEmpty:false)){
        let line=raw.trimAscii()
        if(line.isEmpty() || line.startsWith("%%")){continue}
        if(!header){if(line.toAsciiLower()!="venn-beta"){throw IllegalArgumentException("Expected venn-beta")};header=true;continue}
        let gap=Regex("\\s").find(line)
        let end=if(let Some(ws)<-gap){line.indexOf(ws.matchString()).getOrThrow()}else{line.size}
        let kw=line[..end].toAsciiLower()
        let r=VennReader(line[end..].trimAscii())
        if(kw=="title"){if(!r.rest.isEmpty()){m.title=vennQuoted(r.rest)};continue}
        if(kw=="text"){
            let key=if(indented && raw.size>raw.trimAsciiStart().size){current}else{vennKey(r.ids())}
            let id=r.id(numeric:true);let label=r.label()
            m.texts.add((key,id,if(label.isEmpty()){id}else{label}))
        }else if(kw=="style"){
            indented=false
            let key=vennKey(r.ids())
            if(!r.rest.contains(":")){throw IllegalArgumentException("Expected style declaration")}
            m.styles[key]=(m.styles.get(key) ?? "")+","+r.rest
            r.rest=""
        }else if(kw=="set" || kw=="union"){
            let ids=if(kw=="set"){[r.id()]}else{r.ids()}
            if(kw=="union"){
                if(ids.size<2){throw IllegalArgumentException("union requires multiple identifiers")}
                for(id in ids where !m.indices.contains(id)){throw IllegalArgumentException("unknown set identifier: "+id)}
            }
            let label=r.label()
            var size=10.0/Float64(ids.size*ids.size)
            if(r.rest.startsWith(":")){
                r.rest=r.rest[1..].trimAscii()
                let number=vennNumber.find(r.rest).getOrThrow().matchString()
                size=Float64.parse(number);r.rest=r.rest[number.size..].trimAscii()
            }
            if(kw=="set"){
                let id=ids[0]
                if(!m.indices.contains(id)){m.indices[id]=m.ids.size;m.ids.add(id)}
                m.sizes[id]=size
            }
            m.entries.add(VennSubset(ids,size,label));current=vennKey(ids);indented=true
        }else{throw IllegalArgumentException("Unexpected statement "+kw)}
        if(!r.rest.isEmpty() && !r.rest.startsWith("%%")){throw IllegalArgumentException("Unexpected input "+r.rest)}
    }
    return m
}
private class VennLine {
    VennLine(let id:String,let raw:String,let size:Float64,var label:ChartText){}
}
private class VennRegion {
    VennRegion(let ids:Array<String>,let inside:Array<Int64>,let x:Float64,let y:Float64,let margin:Float64,let across:Bool,let style:BlockStyle){}
    let lines=ArrayList<VennLine>()
    func bounds():(Float64,Float64){var w=0.0;var h=0.0;for(l in lines){w=max(w,l.label.width);h+=l.label.height};return (w,h)}
}
private func vennInk(surface:BlockStyle,own:BlockStyle):String{
    if(!own.color.isEmpty() || surface.fill.isEmpty()){return ""}
    var opacity=1.0
    for(part in surface.shape.split(";")){
        if(!part.startsWith("fill-opacity:") && !part.startsWith("opacity:")){continue}
        let raw=part[(part.indexOf(":").getOrThrow()+1)..].trimAscii()
        let percent=raw.endsWith("%")
        let value=Float64.tryParse(if(percent){raw[..raw.size-1]}else{raw}) ?? -1.0
        if(value<0.0){return ""}
        opacity*=min(1.0,if(percent){value/100.0}else{value})
    }
    return (mermaidContrastInk(surface.fill,true,HashMap<String,String>(),opacity:opacity) ?? "").replace("--mmd-","--mermaid4cj-")
}
private func vennDraw(m:VennData,t:ChartTools):String{
    let circles=vennCircles(m);let size=t.font.size;let small=floor(size*0.875+0.5);let tiny=floor(size*0.8125+0.5)
    let regions=HashMap<String,VennRegion>();let order=ArrayList<String>()
    func style(k:String):BlockStyle{
        let raw=m.styles.get(k) ?? ""
        let result=BlockStyle()
        let keys=ArrayList<String>()
        let values=HashMap<String,String>()
        var start:Int64=0;var depth:Int64=0
        for(i in 0..=raw.size){
            if(i<raw.size && raw[i]==b'('){depth++;continue}
            if(i<raw.size && raw[i]==b')'){depth--;continue}
            if(i<raw.size && (raw[i]!=b',' || depth!=0)){continue}
            let decl=raw[start..i].trimAscii();start=i+1
            let colon=decl.indexOf(":") ?? -1
            if(colon<=0){continue}
            let key=decl[..colon].trimAscii().toAsciiLower()
            let value=vennQuoted(decl[colon+1..]).replace("!important","").trimAscii()
            if(!vennShapeKeys.contains(key) && !vennTextKeys.contains(key)){continue}
            if(!chartSafeStyleValue(value) || value.toRuneArray().iterator().any({r=>r<r' ' && r!=r'\t'})){continue}
            if(!values.contains(key)){keys.add(key)};values[key]=value
        }
        for(key in keys){
            let value=values[key]
            if(key=="color"){result.text+="fill:"+SvgEscaper.attribute(value)+";";result.color=value}
            else if(vennTextKeys.contains(key)){result.text+=key+":"+SvgEscaper.attribute(value)+";"}
            if(vennShapeKeys.contains(key)){result.shape+=key+":"+SvgEscaper.attribute(value)+";"}
            if(key=="fill"){result.fill=value}
            if(key=="font-weight"){result.bold=value=="bold" || value=="bolder" || (Int64.tryParse(value) ?? 0)>=600}
            if(key=="font-style"){result.italic=value=="italic"}
        }
        return result
    }
    for(e in m.entries){
        let key=vennKey(e.ids);let indices=ArrayList<Int64>();let names=ArrayList<String>()
        for(id in e.ids where !names.contains(id)){names.add(id);indices.add(m.indices[id])}
        let inside=indices.toArray();var smallest=circles[inside[0]]
        for(i in inside where circles[i].r<smallest.r){smallest=circles[i]}
        let out=ArrayList<Int64>()
        for(i in 0..circles.size where !inside.contains(i)){
            let c=circles[i];if(vennLength(c.x-smallest.x,c.y-smallest.y)<c.r+smallest.r){out.add(i)}
        }
        var spot=vennSpot(circles,inside,out.toArray())
        let (_,_,margin)=spot
        let across=out.size>0 && margin<smallest.r*0.2
        if(across){spot=vennSpot(circles,inside,Array<Int64>())}
        let (x,y,gap)=spot
        let region=VennRegion(names.toArray(),inside,x,y,gap,across,style(key))
        let value=if(e.label.isEmpty() && e.ids.size==1){e.ids[0]}else{e.label}
        if(!value.isEmpty()){let font=if(names.size==1){size}else{small};region.lines.add(VennLine("",value,font,t.text(value,font,4000.0,bold:region.style.bold)))}
        if(!regions.contains(key)){order.add(key)}
        regions[key]=region
    }
    for((key,id,raw) in m.texts){if(let Some(reg)<-regions.get(key)){reg.lines.add(VennLine(id,raw,tiny,t.text(raw,tiny,4000.0)))}}
    var largest=0.0;for(c in circles){largest=max(largest,c.r)}
    var scale=if(largest>0.0){100.0/largest}else{1.0};var growth=1.0
    for(k in order){let r=regions[k];if(r.margin>0.0){let(w,h)=r.bounds();growth=max(growth,min((vennLength(w,h)/2.0+4.0)/(r.margin*scale),1.6))}}
    scale*=growth
    var minX=Float64.Max;var minY=Float64.Max;var maxX = -Float64.Max;var maxY = -Float64.Max
    for(c in circles){minX=min(minX,(c.x-c.r)*scale);minY=min(minY,(c.y-c.r)*scale);maxX=max(maxX,(c.x+c.r)*scale);maxY=max(maxY,(c.y+c.r)*scale)}
    for(k in order){
        let r=regions[k];let room=max(72.0,r.margin*scale*1.8)
        for(l in r.lines where l.label.width>room){l.label=t.text(l.raw,l.size,room,bold:r.style.bold && l.id.isEmpty())}
        let(w,h)=r.bounds()
        minX=min(minX,r.x*scale-w/2.0);maxX=max(maxX,r.x*scale+w/2.0);minY=min(minY,r.y*scale-h/2.0);maxY=max(maxY,r.y*scale+h/2.0)
    }
    if(circles.isEmpty()){minX=0.0;maxX=0.0;minY=0.0;maxY=0.0}
    let title=t.text(m.title,size,4000.0,bold:true);let titleH=if(title.height>0.0){title.height+12.0}else{0.0}
    let inner=max(title.width,maxX-minX);let ox=8.0+(inner-(maxX-minX))/2.0-minX;let oy=8.0+titleH-minY
    let w=ceil(inner+16.0);let h=ceil(maxY-minY+titleH+16.0)
    let sets=StringBuilder();let overlaps=StringBuilder();let labels=StringBuilder()
    for(i in 0..circles.size){
        let c=circles[i];c.x=c.x*scale+ox;c.y=c.y*scale+oy;c.r*=scale
        let color=t.palette.color(i)
        sets.append("<circle class=\"mermaid4cj-venn-set\" data-id=\""+SvgEscaper.attribute(c.id)+"\" cx=\""+chartNum(c.x)+"\" cy=\""+chartNum(c.y)+"\" r=\""+chartNum(c.r)+"\" fill=\""+color+"\" fill-opacity=\"0.2\" stroke=\""+color+"\""+blockDeclaration(regions[c.id].style.shape)+"/>")
    }
    for(k in order){
        let r=regions[k];let id=SvgEscaper.attribute(String.join(r.ids,delimiter:"|"))
        if(r.ids.size>1 && !r.style.shape.isEmpty()){
            let path=vennBoundary(Array<VennDisc>(r.inside.size,{i=>circles[r.inside[i]]}))
            if(!path.isEmpty()){overlaps.append("<path class=\"mermaid4cj-venn-overlap\" data-id=\""+id+"\" d=\""+path+"\" fill=\"none\""+blockDeclaration(r.style.shape)+"/>")}
        }
        let(_,height)=r.bounds();if(height==0.0){continue}
        var y=r.y*scale+oy-height/2.0
        let x=r.x*scale+ox
        var surface=BlockStyle()
        if(!r.across){
            if(r.ids.size==1 && r.style.shape.contains("fill-opacity:")){surface=r.style}
            for(key in order){
                let other=regions[key]
                if(other.ids.size>1 && !other.style.shape.isEmpty() && other.inside.iterator().all({i=>r.inside.contains(i)})){surface=other.style}
            }
        }
        labels.append("<g class=\"mermaid4cj-venn-region\" data-id=\""+id+"\">")
        for(l in r.lines){
            let st=if(l.id.isEmpty()){r.style}else{style(l.id)}
            let ink=vennInk(surface,st)
            let attrs=if(l.id.isEmpty()){" class=\"mermaid4cj-label\""+(if(l.size==size){""}else{" font-size=\""+chartNum(l.size)+"\""})+(if(ink.isEmpty()){""}else{" fill=\""+ink+"\""})}else{" class=\"mermaid4cj-venn-text\" data-id=\""+SvgEscaper.attribute(l.id)+"\" font-size=\""+chartNum(tiny)+"\" fill=\""+(if(ink.isEmpty()){"var(--_m)"}else{ink})+"\""}
            labels.append(l.label.paint(x,y+l.label.height/2.0,attrs:attrs+blockDeclaration(st.text)));y+=l.label.height
        };labels.append("</g>")
    }
    let ov=overlaps.toString();let ls=labels.toString()
    let body=title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+"<g class=\"mermaid4cj-venn-sets\">"+sets.toString()+"</g>"+
        (if(ov.isEmpty()){""}else{"<g class=\"mermaid4cj-venn-overlaps\">"+ov+"</g>"})+(if(ls.isEmpty()){""}else{"<g class=\"mermaid4cj-venn-labels\">"+ls+"</g>"})
    return familySvgDocument(t.options,DiagramKind.Venn,"venn",w,h,body)
}
internal func prepareVenn(context:MermaidSourceContext):MermaidPreparedRender{
    try{let model=vennRead(context)
        return MermaidPreparedRender(DiagramKind.Venn,context.body.size,{opts=>MermaidRenderResult(vennDraw(model,ChartTools(opts,DiagramKind.Venn,"venn")),kind:DiagramKind.Venn)})
    }catch(e:Exception){return chartFailed(context,DiagramKind.Venn,e.message)}
}
