// Diagram composition, edge label spacing, and width fitting from the renderer block/render.ts.
package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument}
import std.collection.{ArrayList,HashMap,HashSet}
import std.math.{abs,ceil,floor}
import std.regex.Regex

private class BlockLine {
    BlockLine(let item:BlockItem,let a:BlockView,let b:BlockView,let label:ChartText) {}
    var p=Array<Float64>();var at:Int64=0;var loop:Int64=0;var lx=0.0;var ly=0.0
    func key():String{return min(a.index,b.index).toString()+"/"+max(a.index,b.index).toString()}
}
private func blockBounds(grid:BlockGrid,lines:ArrayList<BlockLine>):Array<Float64>{
    var x0=0.0;var y0=0.0;var x1=grid.order[0].w;var y1=grid.order[0].h
    for(e in lines){
        if(e.loop>0){let a=blockArc(e.a,e.loop);let r=a[2]+1.0;x0=min(x0,a[0]-r);x1=max(x1,a[0]+r);y0=min(y0,a[1]-r);y1=max(y1,a[1]+r)}
        if(e.label.width>0.0){let w=e.label.width/2.0+4.0;let h=e.label.height/2.0;x0=min(x0,e.lx-w);x1=max(x1,e.lx+w);y0=min(y0,e.ly-h);y1=max(y1,e.ly+h)}
    };return [x0,y0,x1,y1]
}
private func blockOverlap(lines:ArrayList<BlockLine>):Float64{
    var area=0.0
    for(i in 0..lines.size where lines[i].label.width>0.0){let p=lines[i]
        for(j in i+1..lines.size where lines[j].label.width>0.0){let q=lines[j];let pw=p.label.width/2.0+4.0;let qw=q.label.width/2.0+4.0
            area+=max(0.0,min(p.lx+pw,q.lx+qw)-max(p.lx-pw,q.lx-qw))*max(0.0,min(p.ly+p.label.height/2.0,q.ly+q.label.height/2.0)-max(p.ly-p.label.height/2.0,q.ly-q.label.height/2.0))}}
    return area
}
private class BlockRoutes {
    let lines=ArrayList<BlockLine>();let totals=HashMap<String,Int64>();let labelled=HashSet<String>()
    let grid:BlockGrid; let size:Float64; let tight:Bool
    BlockRoutes(grid:BlockGrid,size:Float64,tight:Bool,m:BlockModel,tools:ChartTools){
        this.grid=grid;this.size=size;this.tight=tight
        for(e in m.edges){if(!grid.ids.contains(e.start) || !grid.ids.contains(e.end)){continue}
            let l=BlockLine(e,grid.ids[e.start],grid.ids[e.end],tools.text(e.label,size,200.0));lines.add(l)
            let key=l.key();totals[key]=(totals.get(key) ?? 0)+1;if(!e.label.isEmpty()){labelled.add(key)}}
    }
    private func covers(e:BlockLine,x:Float64,y:Float64,heads:Bool):Bool{
        if(lines.size*grid.obstacles.size>2000000){return false}
        let w=e.label.width+8.0;let h=e.label.height
        for(b in grid.obstacles where b.index!=e.a.index && b.index!=e.b.index && abs(x-b.x)<(w+b.bw)/2.0 && abs(y-b.y)<(h+b.bh)/2.0){return true}
        if(heads){for(b in grid.order where b.head>0.0){let cy=b.y-b.h/2.0+(b.head+grid.gap)/2.0+2.0
            if(abs(x-b.x)<(w+b.label.width)/2.0 && abs(y-cy)<(h+b.label.height)/2.0){return true}}};return false
    }
    private func widen(e:BlockLine,vertical:Bool,short:Float64,base:HashMap<String,Float64>):Bool{
        let ancestors=HashSet<Int64>();var i=e.a.index
        while(i>=0){ancestors.add(i);i=grid.order[i].parent}
        var b=e.b.index;var tb:Int64 = -1
        while(b>=0 && !ancestors.contains(b)){tb=b;b=grid.order[b].parent};if(b<0 || tb<0 || b==e.a.index){return false}
        var sb=e.a.index;while(grid.order[sb].parent!=b){sb=grid.order[sb].parent}
        let source=grid.order[sb];let target=grid.order[tb]
        var at:Int64=0
        if(vertical){if(source.row==target.row){return false};at=max(source.row,target.row)-1}
        else{let l=if(source.col<target.col){source}else{target};let r=if(source.col<target.col){target}else{source}
            if(r.col<l.col+l.span){return false};at=r.col-1}
        let gaps=if(vertical){grid.order[b].rowGaps}else{grid.order[b].colGaps};let k=b.toString()+"/"+vertical.toString()+"/"+at.toString()
        let old=gaps.get(at) ?? 0.0;if(!base.contains(k)){base[k]=old};gaps[at]=max(old,base[k]+short);return true
    }
    func settle(grow:Bool):Bool{
        let seen=HashMap<String,Int64>();let stacks=HashMap<String,ArrayList<BlockLine>>();let keys=ArrayList<String>()
        for(e in lines){
            let key=e.key();let k=seen.get(key) ?? 0;seen[key]=k+1;let total=totals[key]
            if(e.a.index==e.b.index){e.loop=k+1;let arc=blockArc(e.a,k+1);e.lx=arc[0]+arc[2]+6.0+e.label.width/2.0;e.ly=arc[1]-arc[2]/2.0;continue}
            let shift=(Float64(k)-Float64(total-1)/2.0)*(if(labelled.contains(key)){floor(size*1.5+0.5)+2.0}else{14.0})
            let p=blockEdgePoints(e.a,e.b,shift,grid.obstacles,lines.size*grid.obstacles.size<=2000000);e.p=p
            let n=p.size;e.at=if(n==6 && abs(p[4]-p[2])+abs(p[5]-p[3])>abs(p[2]-p[0])+abs(p[3]-p[1])){2}else{0};let at=e.at
            var spot=0.5;if(e.label.width>0.0){for(t in [0.5,0.3,0.7,0.15,0.85]){if(!covers(e,p[at]+(p[at+2]-p[at])*t,p[at+1]+(p[at+3]-p[at+1])*t,false)){spot=t;break}}}
            e.lx=p[at]+(p[at+2]-p[at])*spot;e.ly=p[at+1]+(p[at+3]-p[at+1])*spot
            if(e.label.width>0.0 && total>1){if(!stacks.contains(key)){stacks[key]=ArrayList<BlockLine>();keys.add(key)};stacks[key].add(e)}
        }
        var grown=false;let base=HashMap<String,Float64>()
        for(key in keys where stacks[key].size>1){
            let stack=stacks[key];let first=stack[0];let vertical=first.p[first.at]==first.p[first.at+2]
            var lo = -Float64.Max;var hi=Float64.Max;var need = -4.0;var valid=true;var crowded=false
            for(i in 0..stack.size){let e=stack[i];let p=e.p;let at=e.at
                if((vertical && p[at]!=p[at+2]) || (!vertical && p[at+1]!=p[at+3])){valid=false;break}
                let a=if(vertical){p[at+1]}else{p[at]};let b=if(vertical){p[at+3]}else{p[at+2]}
                lo=max(lo,min(a,b));hi=min(hi,max(a,b));need+=(if(vertical){e.label.height}else{e.label.width+8.0})+4.0
                for(j in 0..i){let v=stack[j];if(abs(e.lx-v.lx)<(e.label.width+v.label.width)/2.0+8.0 && abs(e.ly-v.ly)<(e.label.height+v.label.height)/2.0){crowded=true}}
            }
            if(!valid || !crowded){continue};let short=need-(hi-lo-16.0)
            if(short>0.0){if(grow && (vertical || !tight) && widen(first,vertical,ceil(short),base)){grown=true};continue}
            let along=ArrayList<Float64>();var next=(lo+hi-need)/2.0
            for(e in stack){let extent=if(vertical){e.label.height}else{e.label.width+8.0};let at=next+extent/2.0
                if(covers(e,if(vertical){e.lx}else{at},if(vertical){at}else{e.ly},true)){valid=false;break};along.add(at);next+=extent+4.0}
            if(valid){for(i in 0..stack.size){if(vertical){stack[i].ly=along[i]}else{stack[i].lx=along[i]}}}
        };return grown
    }
}
private func blockInk(color:String):String {
    return (mermaidContrastInk(color,true,HashMap<String,String>()) ?? "").replace("--mmd-","--mermaid4cj-")
}
private func blockColor(color:String):String {return if(color.isEmpty()){""}else{" fill=\""+color+"\""}}
private let blockClassChars=Regex("[^a-zA-Z0-9_-]+")
private func blockDraw(m:BlockModel,titleText:String,opts:MermaidRenderOptions,tight:Bool):(Float64,String){
    let tools=ChartTools(opts,DiagramKind.Block,"block");let size=tools.font.size;let small=floor(size*0.875+0.5);let avail=opts.availableWidth ?? 0.0
    let room=if(tight && avail>0.0){max(80.0,avail-16.0)}else{4000.0}
    let grid=BlockGrid(m,tools,tight,room);grid.place();let routes=BlockRoutes(grid,small,tight,m,tools);let lines=routes.lines
    if(routes.settle(lines.size*lines.size<=2000000)){
        let before=blockOverlap(lines);let initial=blockBounds(grid,lines);let narrow=initial[2]-initial[0];var grown=true
        for(i in 0..3 where grown){grid.place();grown=routes.settle(i<2)}
        let after=blockBounds(grid,lines);let wide=after[2]-after[0]
        if(blockOverlap(lines)>before-1.0 || (wide>narrow && avail>0.0 && ceil(wide+16.0)>avail)){
            for(v in grid.order){v.rowGaps.clear();v.colGaps.clear()};grid.place();routes.settle(false)}
    }
    let bounds=blockBounds(grid,lines);let title=tools.text(titleText,size,room,bold:true);let th=if(title.height>0.0){title.height+12.0}else{0.0}
    let inner=max(bounds[2]-bounds[0],title.width);let ox=8.0-bounds[0]+(inner-(bounds[2]-bounds[0]))/2.0;let oy=8.0+th-bounds[1]
    let w=ceil(inner+16.0);let h=ceil(bounds[3]-bounds[1]+th+16.0);let clusters=StringBuilder();let nodes=StringBuilder();let fills=ArrayList<BlockView>()
    for(v in grid.order){v.x+=ox;v.y+=oy;if(v.index==0 || v.space()){continue}
        let names=blockClassChars.replaceAll(String.join(v.item.classes.toArray(),delimiter:" ")," ").trimAscii();let cls=if(names.isEmpty()){""}else{" "+names}
        let id=SvgEscaper.attribute(v.item.id);let style=v.style;let ink=if(style.color.isEmpty()){blockInk(style.fill)}else{""};let text=blockDeclaration(style.text)
        if(v.composite()){
            let top=v.y-v.h/2.0;if(!style.fill.isEmpty() && style.fill!="none" && style.fill!="transparent"){fills.add(v)}
            clusters.append("<g class=\"mermaid4cj-cluster"+cls+"\" data-id=\""+id+"\"><rect x=\""+chartNum(v.x-v.w/2.0)+"\" y=\""+chartNum(top)+"\" width=\""+chartNum(v.w)+"\" height=\""+chartNum(v.h)+"\" fill=\"var(--_a)\""+(if(style.fill.isEmpty()){" fill-opacity=\"0.5\""}else{""})+" stroke=\"var(--_b)\""+blockDeclaration("rx:var(--_r)"+(if(style.shape.isEmpty()){""}else{";"+style.shape})) +"/>")
            clusters.append(v.label.paint(v.x,top+(v.head+grid.gap)/2.0+2.0,attrs:" class=\"mermaid4cj-cluster-label\""+blockColor(if(ink.isEmpty()){"var(--_m)"}else{ink})+text)+"</g>");continue
        }
        let lab=if(v.span>1 && v.label.width>0.0 && v.label.label.lines.size>1 && v.bw>v.nw && !blockFixed(v.shape)){
            tools.text(v.item.label,v.label.size,v.label.width+v.bw-v.nw,bold:style.bold)
        }else{v.label}
        nodes.append("<g class=\"mermaid4cj-node mermaid4cj-shape-"+(if(v.shape=="block_arrow"){"block-arrow"}else{v.shape})+cls+"\" data-id=\""+id+"\" transform=\"translate("+archPt(v.x,v.y)+")\">")
        nodes.append(blockShapeSvg(v.shape,v.bw,v.bh,v.item.mask," fill=\"var(--_s)\" stroke=\"var(--_b)\""+blockDeclaration(style.shape)," stroke=\"var(--_b)\""+blockDeclaration(style.line)))
        nodes.append(lab.paint(v.dx,v.dy,attrs:" class=\"mermaid4cj-label\""+blockColor(ink)+text)+"</g>")
    }
    let edges=StringBuilder();let labels=StringBuilder();let casings=StringBuilder()
    for(e in lines){
        let start=e.item.arrowStart;let end=e.item.arrowEnd;let st=blockTrim(start);let et=blockTrim(end)
        let path=if(e.loop>0){blockLoop(e.a,e.loop,st,et)}else{for(i in 0..e.p.size:2){e.p[i]+=ox;e.p[i+1]+=oy};blockTrace(e.p,st,et)}
        let id=SvgEscaper.attribute(e.item.id);var color="";var crossed=false;var least=Float64.Max
        for(v in fills){let l=v.x-v.w/2.0;let r=v.x+v.w/2.0;let top=v.y-v.h/2.0;let bot=v.y+v.h/2.0
            if(c4HitRect(l+0.5,top+0.5,r-0.5,bot-0.5,path.sx,path.sy,path.ex-path.sx,path.ey-path.sy)>1.0){continue}
            if(min(path.sx,path.ex)<l || max(path.sx,path.ex)>r || min(path.sy,path.ey)<top || max(path.sy,path.ey)>bot){crossed=true;break}
            if(v.w*v.h<least){least=v.w*v.h;color=blockInk(v.style.fill)}}
        if(crossed){color="";let bg="var(--_bg)";let dark=" stroke=\"none\"";let attr=" stroke=\"var(--_bg)\""
            var cover="<path d=\""+path.d+"\"/>"+(blockMarker(start,path.sx,path.sy,path.sdx,path.sdy,bg)+blockMarker(end,path.ex,path.ey,path.edx,path.edy,bg)).replace(" class=\"mermaid4cj-marker\"","").replace(dark,attr)
            if(e.item.thick){cover="<g stroke-width=\"6.5\">"+cover+"</g>"};casings.append(cover)}
        edges.append("<g class=\"mermaid4cj-edge\" data-id=\""+id+"\""+(if(color.isEmpty()){""}else{" stroke=\""+color+"\""})+"><path d=\""+path.d+"\""+(if(e.item.thick){" stroke-width=\"2.5\""}else{""})+(if(e.item.dotted){" stroke-dasharray=\"3 4\""}else{""})+"/>")
        let markerInk=if(color.isEmpty()){"var(--_l)"}else{color}
        edges.append(blockMarker(start,path.sx,path.sy,path.sdx,path.sdy,markerInk)+blockMarker(end,path.ex,path.ey,path.edx,path.edy,markerInk)+"</g>")
        if(e.label.width>0.0){let x=e.lx+ox;let y=e.ly+oy;let lw=e.label.width+8.0;let lh=e.label.height
            labels.append("<g class=\"mermaid4cj-edge-label\" data-id=\""+id+"\"><rect x=\""+chartNum(x-lw/2.0)+"\" y=\""+chartNum(y-lh/2.0)+"\" width=\""+chartNum(lw)+"\" height=\""+chartNum(lh)+"\" rx=\"3\" fill=\"var(--_bg)\"/>"+e.label.paint(x,y)+"</g>")}
    }
    let content=StringBuilder();content.append(title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\""))
    for((cls,attrs,s) in [("clusters","",clusters.toString()),("casings"," fill=\"none\" stroke=\"var(--_bg)\" stroke-width=\"5\" stroke-linecap=\"round\" stroke-linejoin=\"round\" pointer-events=\"none\"",casings.toString()),
        ("edges"," fill=\"none\" stroke=\"var(--_l)\" stroke-linecap=\"round\"",edges.toString()),("nodes","",nodes.toString()),("edge-labels"," font-size=\""+chartNum(small)+"\"",labels.toString())]
        where !s.isEmpty() || cls=="nodes"){content.append("<g class=\"mermaid4cj-"+cls+"\""+attrs+">"+s+"</g>")}
    return (w,familySvgDocument(opts,DiagramKind.Block,"block",w,h,content.toString()))
}
internal func prepareBlock(context:MermaidSourceContext):MermaidPreparedRender{
    try{let m=parseBlockModel(context.body)
        return MermaidPreparedRender(DiagramKind.Block,context.body.size,{opts=>
            try{
                let title=opts.title ?? "";let loose=blockDraw(m,title,opts,false);let width=opts.availableWidth ?? 0.0
                let svg=if(width>0.0 && loose[0]>width){let tight=blockDraw(m,title,opts,true);if(tight[0]<loose[0]){tight[1]}else{loose[1]}}else{loose[1]}
                MermaidRenderResult(svg,kind:DiagramKind.Block)
            }catch(e:Exception){chartFailed(context,DiagramKind.Block,e.message).writer(opts)}
        })
    }catch(e:Exception){return chartFailed(context,DiagramKind.Block,e.message)}
}
