// Geometry and drawing order from the renderer railroad/render.ts.
package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument}
import std.collection.ArrayList
import std.math.{floor,ceil}

private class RailBox {
    var nodeId=""
    init(kind:String,w:Float64,up:Float64,down:Float64,kids:Array<RailBox>){this(kind,w,up,down,kids,"",0.0)}
    init(kind:String,w:Float64,up:Float64,down:Float64,kids:Array<RailBox>,name:String){this(kind,w,up,down,kids,name,0.0)}
    RailBox(let kind:String,var w:Float64,var up:Float64,var down:Float64,let kids:Array<RailBox>,let name:String,let reach:Float64){}
}
private func railEven(v:Float64):Float64{return ceil(v/2.0)*2.0}
private func railShown(s:String):String{
    let text=if(s.contains("#") || s.contains("¶ß")){mermaidDecodeEntities(s.replace("&","&amp;"))}else{s}
    return text.replace("\n","\\n").replace("\r","\\r").replace("\t","\\t")
}
private class RailDraw{
    let t:ChartTools;let tight:Bool;let size:Float64;let headSize:Float64;let pad:Float64;let h:Float64;let gap:Float64;let sep:Float64;let arc:Float64;let radius:Float64;let stroke:String
    var track=StringBuilder();var arrows=StringBuilder();var nodes=StringBuilder()
    RailDraw(t:ChartTools,tight:Bool){
        this.t=t;this.tight=tight
        func opt(k:String,f:Float64,limit:Float64):Float64{let v=t.num(k,f);return if(v>=0.0){min(v,limit)}else{f}}
        let fs=opt("fontSize",0.0,200.0);let padding=opt("padding",-1.0,200.0)
        size=if(fs>0.0){fs}else{floor(t.font.size*0.875+0.5)};headSize=if(fs>0.0){fs}else{t.font.size}
        pad=if(padding<0.0){12.0}else{padding};h=railEven(floor(size*1.5+0.5)+(if(padding<0.0){9.0}else{2.0*padding}))
        gap=min(opt("horizontalSeparation",16.0,500.0),if(tight){12.0}else{Float64.Max})
        sep=opt("verticalSeparation",10.0,500.0);arc=min(opt("arcRadius",10.0,200.0),if(tight){6.0}else{Float64.Max})
        radius=if(t.flag("showMarkers")){opt("markerRadius",4.0,50.0)}else{0.0}
        let sw=opt("strokeWidth",0.0,20.0);stroke=if(sw>0.0){" stroke-width=\""+chartNum(sw)+"\""}else{""}
    }
    func width(text:String,fs:Float64,kind:String):Float64{
        return t.measurer.measureText(text,MermaidFontStyle(family:t.font.family,size:fs,monospace:kind=="terminal",italic:kind=="special",weight:if(kind=="heading"){700}else{400})).width
    }
    func bypass(k:RailBox):RailBox{let reach=max(k.up+sep,2.0*arc);return RailBox("bypass",k.w+4.0*arc,reach,k.down,[k],"",reach)}
    func below(y:Float64,a:RailBox,b:RailBox):Float64{return max(y+a.down+sep+b.up,2.0*arc)}
    func sequence(kids:Array<RailBox>):RailBox{
        var w=Float64(max(0,kids.size-1))*gap;var up=0.0;var down=0.0
        for(k in kids){w+=k.w;up=max(up,k.up);down=max(down,k.down)}
        return RailBox("sequence",w,up,down,kids)
    }
    func measure(root:RailNode,room:Float64):RailBox{
        let pending=ArrayList<(RailNode,Float64,Bool)>([(root,room,false)])
        let built=ArrayList<RailBox>()
        while(!pending.isEmpty()){
            let (node,budget,ready)=pending.remove(at:pending.size-1)
            if(ready){
                let from=built.size-node.children.size
                let kids=Array<RailBox>(node.children.size,{i=>built[from+i]})
                for(_ in 0..node.children.size){built.remove(at:built.size-1)}
                built.add(measureOne(node,budget,kids))
            }else{
                pending.add((node,budget,true))
                let around=if(node.kind=="sequence"){6.0}else if(node.kind=="repeat"){if(node.low==0.0){6.0}else{2.0}}else{4.0}
                let childRoom=max(40.0,budget-around*arc)
                for(j in 0..node.children.size){pending.add((node.children[node.children.size-1-j],childRoom,false))}
            }
        }
        return built[0]
    }
    private func measureOne(node:RailNode,room:Float64,kids:Array<RailBox>):RailBox{
        let kind=node.kind
        if(["terminal","nonterminal","special"].contains(kind)){
            var value=railShown(node.value)
            if(kind=="terminal" && !value.isEmpty() && value.trimAscii().isEmpty()){value=value.replace(" ","␣")}
            if(kind=="special"){value="? "+value+" ?"}
            let box=RailBox(kind,max(railEven(width(value,size,kind)+2.0*pad),h),h/2.0,h/2.0,Array<RailBox>(),value)
            if(kind=="nonterminal"){box.nodeId=node.value}
            return box
        }
        if(kind=="sequence"){
            let seq=sequence(kids)
            if(seq.w<=room || kids.size<2){return seq}
            let rows=ArrayList<RailBox>();var row=ArrayList<RailBox>();var rowW=0.0
            for(k in kids){
                if(!row.isEmpty() && rowW+gap+k.w>max(40.0,room-6.0*arc)){rows.add(sequence(row.toArray()));row=ArrayList<RailBox>();rowW=0.0}
                if(!row.isEmpty()){rowW+=gap};rowW+=k.w;row.add(k)
            }
            rows.add(sequence(row.toArray()))
            if(rows.size==1){return seq}
            var w=0.0;var dy=0.0
            for(i in 0..rows.size){w=max(w,rows[i].w);if(i>0){dy+=rows[i-1].down+max(sep,2.0*arc)+rows[i].up}}
            return RailBox("folded",w+6.0*arc,rows[0].up,dy+rows[rows.size-1].down,rows.toArray())
        }
        if(kind=="choice"){
            var w=0.0;var off=0.0
            for(i in 0..kids.size){w=max(w,kids[i].w);if(i>0){off=below(off,kids[i-1],kids[i])}}
            return RailBox(kind,w+4.0*arc,kids[0].up,off+kids[kids.size-1].down,kids)
        }
        let k=kids[0]
        if(kind=="optional"){return bypass(k)}
        if(node.low==1.0 && node.high==1.0){return k}
        let unbounded=node.high<0.0 || node.high.isInf()
        let text={v:Float64=>if(v.isInf()){"∞"}else{mermaidJsNumberString(v)}}
        let count=if(unbounded && node.low<=1.0){""}else if(node.low==node.high){text(node.low)+"×"}else if(unbounded){"≥"+text(node.low)+"×"}else if(node.low==0.0){"≤"+text(node.high)+"×"}else{text(node.low)+"–"+text(node.high)+"×"}
        let reach=max(k.down+sep,2.0*arc)
        let loop=RailBox("loop",max(k.w,railEven(width(count,12.0,"")))+2.0*arc,k.up,reach+(if(count.isEmpty()){4.5}else{18.0}),kids,count,reach)
        return if(node.low==0.0){bypass(loop)}else{loop}
    }
    func line(x:Float64,y:Float64,end:Float64):Unit{if(end>x){track.append("M"+archPt(x,y)+"H"+chartNum(end))}}
    func place(root:RailBox,left:Float64,baseline:Float64):Unit{
        let pending=ArrayList<(RailBox,Float64,Float64)>([(root,left,baseline)])
        while(!pending.isEmpty()){
            let (box,x,y)=pending.remove(at:pending.size-1)
            placeOne(box,x,y,pending)
        }
    }
    private func placeOne(box:RailBox,x:Float64,y:Float64,pending:ArrayList<(RailBox,Float64,Float64)>):Unit{
        let right=x+box.w;let kids=box.kids
        let a=chartNum(arc)
        func turn(s:String,dx:String,dy:String):String{return "a"+a+","+a+" 0 0 "+s+" "+dx+a+","+dy+a}
        let es=turn("1","","");let se=turn("0","","");let en=turn("0","","-");let ne=turn("1","","-")
        match(box.kind){
            case "sequence" =>
                var end=right
                let xs=Array<Float64>(kids.size,{_=>0.0})
                for(j in 0..kids.size){let i=kids.size-1-j;end-=kids[i].w;xs[i]=end;if(i>0){line(end-gap,y,end)};end-=gap}
                for(j in 0..kids.size){let i=kids.size-1-j;pending.add((kids[i],xs[i],y))}
            case "choice" | "folded" =>
                let ys=Array<Float64>(kids.size,{_=>0.0});let xs=Array<Float64>(kids.size,{_=>0.0})
                var off=0.0;let left=x+2.0*arc
                if(box.kind=="folded"){line(x,y,left)}
                for(i in 0..kids.size){
                    let k=kids[i];let last=i+1==kids.size
                    if(box.kind=="choice"){
                        if(i>0){off=below(off,kids[i-1],k)}
                        let cy=y+off;let cx=left+(box.w-4.0*arc-k.w)/2.0
                        if(i==0){line(x,y,cx);line(cx+k.w,y,right)}
                        else{
                            track.append((if(last){"M"+archPt(x,y)+es+"V"+chartNum(cy-arc)}else{"M"+archPt(x+arc,cy-arc)})+se+(if(cx>left){"H"+chartNum(cx)}else{""})+"M"+archPt(cx+k.w,cy)+(if(cx>left){"H"+chartNum(right-2.0*arc)}else{""})+en+(if(last){"V"+chartNum(y+arc)+ne}else{""}))
                        }
                        xs[i]=cx;ys[i]=cy
                    }else{
                        let cy=y+off;xs[i]=left;ys[i]=cy
                        if(last){track.append("M"+archPt(left+k.w,cy)+"H"+chartNum(right-arc)+"V"+chartNum(y)+"H"+chartNum(right))}
                        else{
                            let mid=cy+k.down+max(sep,2.0*arc)/2.0;off+=k.down+max(sep,2.0*arc)+kids[i+1].up
                            track.append("M"+archPt(left+k.w,cy)+"H"+chartNum(right-2.0*arc)+"V"+chartNum(mid)+"H"+chartNum(x+arc)+"V"+chartNum(y+off)+"H"+chartNum(left))
                            arrows.append("M"+archPt(left-7.0,y+off-3.5)+"l7,3.5l-7,3.5z")
                        }
                    }
                }
                for(j in 0..kids.size){let i=kids.size-1-j;pending.add((kids[i],xs[i],ys[i]))}
            case "bypass" | "loop" =>
                let k=kids[0];let cx=x+(box.w-k.w)/2.0;line(x,y,cx);line(cx+k.w,y,right)
                if(box.kind=="bypass"){
                    track.append("M"+archPt(x,y)+en+"V"+chartNum(y-box.reach+arc)+ne+"H"+chartNum(right-2.0*arc)+es+"V"+chartNum(y-arc)+se)
                }else{
                    let cy=y+box.reach;let mid=x+box.w/2.0
                    track.append("M"+archPt(x+arc,y)+turn("0","-","")+"V"+chartNum(cy-arc)+se+"H"+chartNum(right-arc)+en+"V"+chartNum(y+arc)+turn("0","-","-"))
                    arrows.append("M"+archPt(mid-3.5,cy)+"l7,-3.5v7z")
                    if(!box.name.isEmpty()){nodes.append("<text class=\"mermaid4cj-edge-label mermaid4cj-count\" x=\""+chartNum(mid)+"\" y=\""+chartNum(cy+15.0)+"\" font-size=\"12\" fill=\"var(--_m)\">"+SvgEscaper.text(box.name)+"</text>")}
                }
                pending.add((k,cx,y))
            case _ =>
                let special=box.kind=="special";let term=box.kind=="terminal"
                let shape=if(term){" rx=\""+chartNum(h/2.0)+"\" fill=\"var(--_s)\" stroke=\"var(--_b)\""+stroke}else{" fill=\"var(--_bg)\" stroke=\"var(--_b)\""+(if(special){" stroke-dasharray=\"4 3\""}else{""})+stroke+" style=\"rx:var(--_r)\""}
                let keep=if(box.name.startsWith(" ") || box.name.endsWith(" ") || box.name.contains("  ")){" xml:space=\"preserve\""}else{""}
                let glyph=if(special){"<tspan fill=\"var(--_m)\">? </tspan>"+SvgEscaper.text(box.name[2..box.name.size-2])+"<tspan fill=\"var(--_m)\"> ?</tspan>"}else{SvgEscaper.text(box.name)}
                nodes.append("<g class=\"mermaid4cj-node mermaid4cj-"+box.kind+"\""+(if(box.kind=="nonterminal"){" data-id=\""+nineEsc(box.nodeId)+"\""}else{""})+">"+nineBox(x,y-h/2.0,box.w,h,shape)+"<text x=\""+chartNum(x+box.w/2.0)+"\" y=\""+chartNum(y+size*0.35)+"\""+keep+(if(term){" font-family=\"var(--_fm)\""}else if(special){" font-style=\"italic\""}else{""})+">"+glyph+"</text></g>")
        }
    }
    func draw(model:RailModel):NineDrawing{
        let available=t.options.availableWidth ?? 320.0
        let title=t.text(model.title,t.font.size,if(tight){max(80.0,available-16.0)}else{4000.0},bold:true)
        var w=title.width;var top=8.0+(if(title.height>0.0){title.height+16.0}else{0.0});var bottom=8.0+title.height
        let hh=floor(headSize*1.5+0.5)
        let rules=StringBuilder()
        for((name,node) in model.rules){
            let box=measure(node,if(tight){max(80.0,available-16.0-4.0*radius-25.0)}else{Float64.Max})
            let y=top+hh+6.0+box.up;let start=8.0+2.0*radius;let left=start+12.0;let end=left+box.w+12.0
            track=StringBuilder();arrows=StringBuilder();nodes=StringBuilder()
            line(start,y,left);line(left+box.w,y,end);place(box,left,y)
            rules.append("<g class=\"mermaid4cj-rule\" data-id=\""+SvgEscaper.attribute(name)+"\"><text class=\"mermaid4cj-rule-name\" x=\"8\" y=\""+chartNum(top+hh/2.0+headSize*0.35)+"\" font-size=\""+chartNum(headSize)+"\" font-weight=\"var(--_hw)\" text-anchor=\"start\">"+SvgEscaper.text(name)+"</text><path class=\"mermaid4cj-edge mermaid4cj-track\" d=\""+track.toString()+"\" fill=\"none\" stroke=\"var(--_l)\""+stroke+"/>")
            if(!arrows.toString().isEmpty()){rules.append("<path class=\"mermaid4cj-marker\" d=\""+arrows.toString()+"\" fill=\"var(--_l)\"/>")}
            if(radius>0.0){
                for((kind,cx) in [("start",8.0+radius),("end",end+radius)]){
                    rules.append("<circle class=\"mermaid4cj-marker mermaid4cj-"+kind+"\" cx=\""+chartNum(cx)+"\" cy=\""+chartNum(y)+"\" r=\""+chartNum(radius)+"\" fill=\"var(--_l)\"/>")
                }
            }
            rules.append(nodes.toString()+"</g>")
            w=max(w,max(end+2.0*radius-8.0,width(name,headSize,"heading")));bottom=y+box.down;top=bottom+sep+18.0
        }
        w=ceil(w+16.0)
        let body=title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+(if(model.rules.isEmpty()){""}else{"<g class=\"mermaid4cj-rules\" transform=\"translate(0.5,0.5)\" font-size=\""+chartNum(size)+"\" text-anchor=\"middle\">"+rules.toString()+"</g>"})
        return NineDrawing(w,ceil(bottom+8.0),body)
    }
}
internal func prepareRailroad(context:MermaidSourceContext):MermaidPreparedRender{
    try{let model=railParse(context)
        return MermaidPreparedRender(DiagramKind.Railroad,context.body.size,{opts=>
            let t=ChartTools(opts,DiagramKind.Railroad,"railroad")
            var d=RailDraw(t,false).draw(model);let available=opts.availableWidth ?? 0.0
            if(available>0.0 && d.width>available){let compact=RailDraw(t,true).draw(model);if(compact.width<d.width){d=compact}}
            let current=(opts.sourceContext ?? context).withMetadata(MermaidMetadata(accTitle:model.accTitle,accTitleSpan:model.accTitleSpan,
                accDescription:model.description,accDescriptionSpan:model.descriptionSpan));let meta=current.metadata
            let clean=current.withMetadata(MermaidMetadata(accTitle:meta.accTitle.map(railSingle),accTitleSpan:meta.accTitleSpan,
                accDescription:meta.accDescription.map(railDescription),accDescriptionSpan:meta.accDescriptionSpan))
            MermaidRenderResult(familySvgDocument(opts.withSourceContext(clean),DiagramKind.Railroad,"railroad",d.width,d.height,d.content),kind:DiagramKind.Railroad)
        })
    }catch(e:Exception){return chartFailed(context,DiagramKind.Railroad,e.message)}
}
