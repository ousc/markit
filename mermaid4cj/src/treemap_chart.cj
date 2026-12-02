package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument}
import std.collection.HashMap
import std.math.{floor,ceil,log10}
import std.convert.*
import std.regex.Regex

private let tileSpec=Regex("^(?:.?[<>=^])?[-+( ]?\\$?0?[0-9]*,?(?:\\.[0-9]+)?~?[a-zA-Z%]?$")

private func tileValue(value:Float64,spec:String):String{
    let candidate=if(spec=="$0,0"){"$,"}else{spec}
    let format=if(tileSpec.find(candidate).isSome()){candidate}else{","}
    let percent=format.endsWith("%")
    let dot=format.indexOf(".") ?? -1
    var precision:Int64 = -1
    if(dot>=0){
        var end=dot+1
        while(end<format.size && format[end]>=b'0' && format[end]<=b'9'){end++}
        precision=min(20,Int64.tryParse(format[dot+1..end]) ?? 0)
    }
    let fixed=if(precision<0){6}else{precision}
    var text=if(percent){(value*100.0).format("."+fixed.toString())}
        else if(format.endsWith("f")){value.format("."+fixed.toString())}
        else if(format.endsWith("e")){
            let parts=value.format("."+fixed.toString()+"e").split("e")
            let exponent=Int64.parse(parts[1])
            parts[0]+"e"+(if(exponent>=0){"+"}else{""})+exponent.toString()
        }else if(format.endsWith("d")){floor(value+0.5).format(".0")}
        else{
            let digits=if(precision<0){12}else{max(1,precision)}
            mermaidJsNumberString(Float64.parse(value.format("."+(digits-1).toString()+"e")))
        }
    if(format.contains("~") && text.contains(".") && !text.contains("e")){
        while(text.endsWith("0")){text=text[..text.size-1]}
        if(text.endsWith(".")){text=text[..text.size-1]}
    }
    if(format.contains(",") && !text.contains("e")){
        var split=text.indexOf(".") ?? text.size
        while(split>3){split-=3;text=text[..split]+","+text[split..]}
    }
    return (if(format.contains("+")){"+"}else{""})+(if(format.contains("$")){"$"}else{""})+text+(if(percent){"%"}else{""})
}

private class TilePainter {
    TilePainter(let tools:ChartTools,let model:TileModel){}
    func measure(s:String,size:Float64,bold:Bool,italic:Bool):Float64{
        return tools.measurer.measureText(s,MermaidFontStyle(family:tools.font.family,size:size,weight:if(bold){700}else{400},italic:italic)).width
    }
    func fit(name:String,room:Float64,size:Float64,least:Float64,bold:Bool,italic:Bool):(String,Float64){
        if(room<=0.0 || name.isEmpty() || size<least){return ("",least)}
        let full=measure(name,size,bold,italic)
        if(full<=room){return (name,size)}
        var trial=max(least,floor(size*room/full))
        while(trial>=least){
            if(measure(name,trial,bold,italic)<=room){return(name,trial)}
            trial-=1.0
        }
        let chars=name.toRuneArray();var lo:Int64=0;var hi=chars.size-1
        while(lo<hi){
            let mid=(lo+hi+1)/2
            if(measure(String(chars[..mid]).trimAsciiEnd()+"…",least,bold,italic)<=room){lo=mid}else{hi=mid-1}
        }
        return (if(lo>0){String(chars[..lo]).trimAsciiEnd()+"…"}else{""},least)
    }
    func draw():NineDrawing{
        let pad=tools.num("hostPadding",option("diagramPadding",8.0,0.0,2000.0))
        let natural=option("nodeWidth",64.0,1.0,400.0)*10.0
        let available=tools.options.availableWidth ?? 0.0
        let width=floor(0.5+(if(available>0.0){max(min(natural,200.0),min(natural,available-2.0*pad))}else{natural}))
        let height=floor(0.5+option("nodeHeight",40.0,1.0,400.0)*10.0)
        let crowd=max(0.0,min(1.0,log10(width*height/Float64(max(1,model.leafCount))/800.0)))
        let boxes=tileLayout(model,width,height,option("padding",floor(2.5+2.0*crowd),0.0,200.0),floor(3.5+3.0*crowd))
        let size=tools.font.size;let small=floor(0.5+size*0.875);let tiny=floor(0.5+size*0.75)
        let title=tools.text(model.title,size,if(available>0.0){max(80.0,available-16.0)}else{4000.0},bold:true)
        let top=pad+(if(title.height>0.0){title.height+8.0}else{0.0})
        let left=pad+max(0.0,(title.width-width)/2.0)
        let sections=StringBuilder();let leaves=StringBuilder()
        for(b in boxes){
            let item=BlockItem(b.name,"node");item.classes.add(b.selector)
            let style=blockStyles(item,model.styles)
            let x=left+b.x;let y=top+b.y
            let rawName=tileXmlName(b.name)
            let name=rawName.trimAscii()
            let value=if(tools.flag("showValues")){tileValue(b.value,tools.str("valueFormat",fallback:","))}else{""}
            let color=tools.palette.color(b.series)
            let inkColor=if(!style.fill.isEmpty()){if(style.color.isEmpty()){mermaidContrastInk(style.fill,true,HashMap<String,String>()) ?? ""}else{""}}else{tools.palette.ink(b.series) ?? ""}
            let ink=if(inkColor.isEmpty()){""}else{" fill=\""+inkColor+"\""}
            let attrs=blockDeclaration(style.text)
            let cap=min(b.w,b.h)/4.0
            let radius=if(cap<4.0){"rx:min(var(--_r),"+chartNum(cap)+"px)"}else{"rx:var(--_r)"}
            let corners=blockDeclaration(radius+(if(style.shape.isEmpty()){""}else{";"+style.shape}))
            var rect=relRect(x,y,b.w,b.h)+" fill=\""+color+"\""
            let body=StringBuilder()
            var drawn=""
            if(b.section){
                if(b.header>0.0){
                    let short=b.header<28.0
                    let fs=if(style.size>0.0){style.size}else if(short){tiny}else{small}
                    let vs=if(style.size>0.0){style.size}else{tiny}
                    let room=b.w-16.0;let vw=measure(value,vs,style.bold,style.italic)
                    let show = !short && vw>0.0 && room-vw-12.0>=3.0*fs
                    let baseline=y+b.header/2.0+1.0
                    if(fs*1.25<b.header){drawn=fit(name,if(show){room-vw-12.0}else{room},fs,fs,true,style.italic)[0]}
                    if(!drawn.isEmpty()){body.append("<text"+relAttr("x",x+8.0)+relAttr("y",baseline+fs*0.35)+" font-weight=\"var(--_hw)\""+(if(short){relAttr("font-size",fs)}else{""})+ink+attrs+">"+SvgEscaper.text(drawn)+"</text>")}
                    if(show && vs*1.25<=28.0){body.append("<text class=\"mermaid4cj-value\""+relAttr("x",x+b.w-8.0)+relAttr("y",baseline+vs*0.35)+relAttr("font-size",tiny)+" text-anchor=\"end\""+(if(ink.isEmpty()){" fill=\"var(--_m)\""}else{ink})+attrs+">"+SvgEscaper.text(value)+"</text>")}
                    rect+=(if(style.fill.isEmpty()){" fill-opacity=\"0.12\""}else{""})+" stroke=\""+color+"\""+corners+"/>"
                }else{rect=relRect(x,y,b.w,b.h)+" fill=\"none\"/>"}
            }else{
                rect+=corners+"/>"
                let room=b.w-8.0;let least=if(style.size>0.0){style.size}else{floor(size*0.5625+0.5)}
                let tallest=if(style.size>0.0){if(style.size*1.25<=b.h-4.0){style.size}else{0.0}}else{min(size,floor((b.h-4.0)/1.25))}
                let (lab,fs)=fit(name,room,tallest,least,style.bold,style.italic)
                drawn=lab
                if(!lab.isEmpty()){
                    let vs=if(style.size>0.0){style.size}else{max(least,floor(fs*0.8+0.5))}
                    let cy=y+b.h/2.0;let cx=relAttr("x",x+b.w/2.0)
                    let lines=(fs+vs)*1.25
                    let show = !value.isEmpty() && lines<=b.h-4.0 && measure(value,vs,style.bold,style.italic)<=room
                    body.append("<text"+cx+relAttr("y",cy+(if(show){-vs*0.625}else{0.0})+fs*0.35)+relAttr("font-size",fs)+ink+attrs+">"+SvgEscaper.text(lab)+"</text>")
                    if(show){body.append("<text class=\"mermaid4cj-value\""+cx+relAttr("y",cy+fs*0.625+vs*0.35)+relAttr("font-size",vs)+ink+attrs+">"+SvgEscaper.text(value)+"</text>")}
                }
            }
            var path=name;var parent=b.parent
            while(let Some(p)<-parent){
                if(p.header>0.0){break}
                let titlePart=tileXmlName(p.name).trimAscii()
                if(!titlePart.isEmpty()){path=titlePart+(if(path.isEmpty()){""}else{" › "+path})}
                parent=p.parent
            }
            let tip=if(path.isEmpty() || (drawn==name && path==name)){""}else{"<title>"+SvgEscaper.text(path)+"</title>"}
            let target=if(b.section){sections}else{leaves}
            target.append("<g class=\"mermaid4cj-node mermaid4cj-"+(if(b.section){"section"}else{"leaf"})+(if(b.selector.isEmpty()){""}else{" "+SvgEscaper.attribute(b.selector)})+"\" data-id=\""+SvgEscaper.attribute(rawName)+"\">"+tip+rect+body.toString()+"</g>")
        }
        let w=ceil(max(width,title.width)+2.0*pad)
        let content=title.paint(w/2.0,pad+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+
            (if(sections.size==0){""}else{"<g class=\"mermaid4cj-sections\""+relAttr("font-size",small)+">"+sections.toString()+"</g>"})+
            (if(leaves.size==0){""}else{"<g class=\"mermaid4cj-leaves\" text-anchor=\"middle\" fill=\"var(--_bg)\">"+leaves.toString()+"</g>"})
        return NineDrawing(w,ceil(height+top+pad),content)
    }
    func option(key:String,fallback:Float64,lo:Float64,hi:Float64):Float64{
        let v=tools.num(key,fallback)
        return if(v>=lo){min(v,hi)}else{fallback}
    }
}

internal func prepareTreemap(context:MermaidSourceContext):MermaidPreparedRender{
    let kind=DiagramKind.Treemap
    try{
        let model=parseTileModel(context)
        return MermaidPreparedRender(kind,context.body.size,{o=>
            let drawing=TilePainter(ChartTools(o,kind,"treemap"),model).draw()
            MermaidRenderResult(familySvgDocument(o,kind,"treemap",drawing.width,drawing.height,drawing.content),kind:kind)
        })
    }catch(e:Exception){return chartFailed(context,kind,e.message)}
}
