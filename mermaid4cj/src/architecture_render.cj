// Adapted from upstream architecture/render.ts and icons.ts (MIT).
package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper, familySvgDocument}
import std.collection.{ArrayList,HashMap}
import std.math.{ceil,floor,abs}
import std.sort.*

private func archRank(values: ArrayList<Int64>): HashMap<Int64,Int64> {
    let sorted=values.toArray(); sort(sorted); let ranks=HashMap<Int64,Int64>()
    for (v in sorted where !ranks.contains(v)) {ranks[v]=ranks.size}
    return ranks
}
private func archAttr(key: String,value: Float64): String {return " "+key+"=\""+chartNum(value)+"\""}
private func archRect(x: Float64,y: Float64,w: Float64,h: Float64): String {
    return "<rect"+archAttr("x",x)+archAttr("y",y)+archAttr("width",w)+archAttr("height",h)
}
private func archIconSlot(name: String,x: Float64,y: Float64,side: Float64): String {
    let path=match (name) {
        case "database" => "M4 6a8 3 0 1 0 16 0a8 3 0 1 0-16 0M4 6v12a8 3 0 0 0 16 0V6M4 12a8 3 0 0 0 16 0"
        case "server" => "M3 4h18v7H3zM3 13h18v7H3zM7 7.5h.01M7 16.5h.01M11 7.5h6M11 16.5h6"
        case "disk" => "M5 3h14v18H5zM12 6.5a4 4 0 1 0 0 8a4 4 0 1 0 0-8M12 10.5h.01M8 18h3"
        case "internet" => "M3 12a9 9 0 1 0 18 0a9 9 0 1 0-18 0M3 12h18M12 3a13 13 0 0 0 0 18M12 3a13 13 0 0 1 0 18"
        case "cloud" => "M7 18a4 4 0 0 1-.5-7.97A6 6 0 0 1 18 9.5a4.25 4.25 0 0 1-.5 8.5z"
        case _ => ""
    }
    let inner=if (path.isEmpty()) {""} else {"<path d=\""+path+"\" stroke=\"var(--_fg)\" stroke-width=\"1.5\"/>"}
    return "<svg class=\"mermaid4cj-icon\" data-icon=\""+SvgEscaper.attribute(name)+"\""+archAttr("x",x)+archAttr("y",y)+archAttr("width",side)+archAttr("height",side)+" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\">"+inner+"</svg>"
}
private func archZeros(n: Int64): Array<Float64> { return Array<Float64>(n, repeat: 0.0) }
// Truncate icon text at the last visible line, preserving styled spans and whole code points.
private func archFitIcon(label: ChartText, tools: ChartTools, box: Float64): ChartText {
    if (label.height == 0.0) { return label }
    let width = box - 8.0
    let count = max(1, Int64(floor((box - 4.0) / label.step)))
    let cut = label.label.lines.size > count
    if (!cut && label.width <= width) { return label }
    let font = MermaidFontStyle(family:tools.font.family, size:label.size)
    let dots = tools.measurer.measureText("…",font)
    let lines = ArrayList<MermaidMeasuredLine>()
    var widest = 0.0
    for (i in 0..min(count,label.label.lines.size)) {
        let line = label.label.lines[i]
        var advance = line.width
        let pieces = ArrayList<MermaidMeasuredRun>()
        // Adjacent parts of the same parsed span share the ellipsis.
        for (part in line.runs) {
            let run = part.run
            if (pieces.size > 0 && pieces[pieces.size-1].run.font.weight == run.font.weight &&
                pieces[pieces.size-1].run.font.italic == run.font.italic &&
                pieces[pieces.size-1].run.font.monospace == run.font.monospace) {
                let last = pieces[pieces.size-1]
                let merged = MermaidLabelRun(last.run.text + run.text,run.font)
                pieces[pieces.size-1] = MermaidMeasuredRun(merged,last.x,tools.measurer.measureText(merged.text,run.font))
            } else { pieces.add(part) }
        }
        if (advance > width || (cut && i == count-1)) {
            var trimmed = false
            while (pieces.size > 0) {
                let part = pieces[pieces.size-1]
                let rest = advance - part.metrics.width
                pieces.remove(at:pieces.size-1)
                if (rest + dots.width < width) {
                    let chars = part.run.text.toRuneArray()
                    var lo:Int64 = 0
                    var hi = chars.size
                    while (lo < hi) {
                        let mid = (hi+lo+1)/2
                        let probe = String(chars[..mid])
                        if (rest + tools.measurer.measureText(probe,part.run.font).width + dots.width <= width) {
                            lo = mid
                        } else { hi = mid-1 }
                    }
                    let kept = String(chars[..lo]).trimAsciiEnd() + "…"
                    let metrics = tools.measurer.measureText(kept,part.run.font)
                    pieces.add(MermaidMeasuredRun(MermaidLabelRun(kept,part.run.font),rest,metrics))
                    advance = rest + metrics.width
                    trimmed = true
                    break
                }
                advance = rest
            }
            if (!trimmed) {
                pieces.add(MermaidMeasuredRun(MermaidLabelRun("…",font),0.0,dots))
                advance = dots.width
            }
        }
        widest = max(widest,advance)
        lines.add(MermaidMeasuredLine(pieces.toArray(),advance,line.baseline,line.ascent,line.descent))
    }
    return ChartText(MermaidMeasuredLabel(label.label.parsed,lines.toArray(),widest,Float64(lines.size)*label.step,
        0.0,label.label.approximate,false,None<String>),label.size,false)
}
private func archDraw(m: ArchModel,grid: ArchGrid,options: MermaidRenderOptions,tight: Bool): (Float64,String) {
    let tools=ChartTools(options,DiagramKind.Architecture,"architecture")
    let iconSize=max(8.0,min(512.0,tools.num("iconSize",48.0)))
    let size=max(4.0,min(128.0,tools.num("fontSize",tools.font.size)))
    let groupPad=min(if (tight) {12.0} else {256.0},max(0.0,tools.num("padding",20.0)))
    let small=floor(size*0.875+0.5); let half=iconSize/2.0
    let n=grid.n; let g=grid.g
    let wrap=if (tight) {max(iconSize,64.0)} else {max(iconSize*2.25,96.0)}
    let labels=Array<ChartText>(n,{i => tools.text(m.nodes[i].title,size,wrap,md: true)})
    let bw=Array<Float64>(n,{i => max(iconSize,2.0*ceil(labels[i].width/2.0))})
    let bh=Array<Float64>(n,{i => iconSize+(if (labels[i].height>0.0) {4.0+labels[i].height} else {0.0})})
    let cols=ArrayList<Int64>(); let rows=ArrayList<Int64>()
    for (i in 0..n) {cols.add(grid.x[i]); rows.add(grid.y[i])}
    for (i in 0..g where grid.kids[i].isEmpty()) {cols.add(grid.x[n+i]); rows.add(grid.y[n+i])}
    let cr=archRank(cols); let rr=archRank(rows); let nc=cr.size; let nr=rr.size
    let colW=archZeros(nc); let rowH=archZeros(nr)
    let gap=if (tight) {24.0} else {max(40.0,floor(iconSize*0.75+0.5))}
    let gapX=Array<Float64>(nc,repeat: gap); let gapY=Array<Float64>(nr,repeat: gap)
    let col=Array<Int64>(n,{i=>cr[grid.x[i]]}); let row=Array<Int64>(n,{i=>rr[grid.y[i]]})
    for (i in 0..n) {colW[col[i]]=max(colW[col[i]],bw[i]); rowH[row[i]]=max(rowH[row[i]],bh[i])}
    for (i in 0..g where grid.kids[i].isEmpty()) {
        let c=cr[grid.x[n+i]]; let r=rr[grid.y[n+i]]; colW[c]=max(colW[c],iconSize); rowH[r]=max(rowH[r],half)
    }
    let edgeLabels=Array<ChartText>(m.edges.size,{i=>tools.text(m.edges[i].title,small,160.0,md: true)})
    for (k in 0..m.edges.size where edgeLabels[k].width>0.0) {
        let e=m.edges[k]; let a=m.nodeIndex[e.lhs]; let b=m.nodeIndex[e.rhs]; let lab=edgeLabels[k]
        if (col[a]!=col[b]) {let c=min(col[a],col[b]); gapX[c]=max(gapX[c],ceil(lab.width)+28.0)}
        else {let c=col[a]; colW[c]=max(colW[c],2.0*ceil(lab.width/2.0)+8.0)
            if (row[a]!=row[b]) {let r=min(row[a],row[b]); gapY[r]=max(gapY[r],ceil(lab.height)+24.0)}
        }
    }
    let available=options.availableWidth ?? 0.0
    let titleRoom=if (available>0.0) {max(80.0,available-16.0)} else {4000.0}
    let groupLabels=Array<ChartText>(g,{i=>tools.text(m.groups[i].title,size,if (tight) {max(80.0,titleRoom/2.0)} else {320.0},md:true)})
    let c0=Array<Int64>(g,{i=>cr[grid.x[n+i]]}); let c1=Array<Int64>(g,{i=>cr[grid.x[n+i]+grid.w[n+i]-1]})
    let r0=Array<Int64>(g,{i=>rr[grid.y[n+i]]}); let r1=Array<Int64>(g,{i=>rr[grid.y[n+i]+grid.h[n+i]-1]})
    let il=archZeros(g);let ir=archZeros(g);let it=archZeros(g);let ib=archZeros(g)
    let cl=archZeros(nc);let ct=archZeros(nr);let cb=archZeros(nr);let cw=archZeros(nc)
    let badge=floor(size*1.25+0.5);let headW=archZeros(g);let headH=archZeros(g)
    var gi=g
    while (gi>0) {
        gi--; let i=gi; let lab=groupLabels[i]
        let icon=if (m.groups[i].icon.isEmpty()) {0.0} else {badge}
        headW[i]=lab.width+icon+(if (lab.width>0.0 && icon>0.0) {6.0} else {0.0}); headH[i]=max(lab.height,icon)
        il[i]+=groupPad; ir[i]+=groupPad; it[i]+=if (headH[i]>0.0) {max(groupPad,headH[i]+12.0)} else {groupPad}; ib[i]+=groupPad
        if (headW[i]>0.0) {
            var inner=il[i]+ir[i]
            for (c in c0[i]..c1[i]+1) {inner+=colW[c]; if (c<c1[i]) {inner+=cw[c]+gapX[c]+cl[c+1]}}
            ir[i]+=max(0.0,ceil(headW[i]+20.0-inner))
        }
        cl[c0[i]]=max(cl[c0[i]],il[i]); cw[c1[i]]=max(cw[c1[i]],ir[i])
        ct[r0[i]]=max(ct[r0[i]],it[i]); cb[r1[i]]=max(cb[r1[i]],ib[i])
        let p=grid.parent[n+i]
        if (p<g) {if (c0[p]==c0[i]) {il[p]=max(il[p],il[i])}; if (c1[p]==c1[i]) {ir[p]=max(ir[p],ir[i])}
            if (r0[p]==r0[i]) {it[p]=max(it[p],it[i])}; if (r1[p]==r1[i]) {ib[p]=max(ib[p],ib[i])}}
    }
    let x=archZeros(nc); let y=archZeros(nr); var maxX=0.0; var maxY=0.0; var minX=0.0; var minY=0.0
    for (i in 0..nc) {x[i]=maxX+cl[i]; maxX=x[i]+colW[i]+cw[i]+(if (i<nc-1) {gapX[i]} else {0.0})}
    for (i in 0..nr) {y[i]=maxY+ct[i]; maxY=y[i]+rowH[i]+cb[i]+(if (i<nr-1) {gapY[i]} else {0.0})}
    let left={i:Int64=>x[c0[i]]-il[i]}; let right={i:Int64=>x[c1[i]]+colW[c1[i]]+ir[i]}
    let top={i:Int64=>y[r0[i]]-it[i]}; let bottom={i:Int64=>y[r1[i]]+rowH[r1[i]]+ib[i]}
    let cx={i:Int64=>x[col[i]]+colW[col[i]]/2.0}
    let port={i:Int64,side:Int64,via:Bool=>
        let dx=Float64(archDX[side]); let dy=Float64(archDY[side]);let center=cx(i);let yy=y[row[i]]
        let p=ArchPort(center,yy+half,dx,dy,center-bw[i]/2.0,yy,center+bw[i]/2.0,yy+bh[i],0.0,false)
        let j=m.nodes[i].kind=="junction"
        if (j) {p.x0=center;p.x1=center;p.y0=p.y;p.y1=p.y;p.gap=3.0}
        else if (dx!=0.0) {p.x=center+dx*half} else {p.y=if (dy<0.0) {yy} else {yy+bh[i]+(if (labels[i].height>0.0) {2.0} else {0.0})}}
        let group=grid.parent[i]
        if (via && group<g) {p.x0=left(group);p.x1=right(group);p.y0=top(group);p.y1=bottom(group);p.gap=0.0;p.wire=j
            if (dx!=0.0) {p.x=if (dx<0.0) {p.x0} else {p.x1}} else {p.y=if (dy<0.0) {p.y0} else {p.y1}}}
        p
    }
    let edgeOut=StringBuilder();let labelOut=StringBuilder();let runs=ArrayList<(Float64,Float64,Float64)>()
    for (k in 0..m.edges.size) {
        let ed=m.edges[k];let a=m.nodeIndex[ed.lhs];let b=m.nodeIndex[ed.rhs];let s=port(a,ed.a,ed.leftGroup);let e=port(b,ed.b,ed.rightGroup)
        if (s.x==e.x && s.y==e.y && s.dx==e.dx) {s.x-=8.0*abs(s.dy);s.y-=8.0*abs(s.dx);e.x+=8.0*abs(s.dy);e.y+=8.0*abs(s.dx)}
        let route=ArrayList<Float64>(); if (s.wire) {route.add(cx(a));route.add(y[row[a]]+half)}
        for (v in archRoute(s,e)) {route.add(v)}
        if (e.wire) {route.add(cx(b));route.add(y[row[b]]+half)}
        let p=archSimplify(route); if (p.size<4) {continue}
        let id=SvgEscaper.attribute(ed.lhs+"-"+ed.rhs)
        edgeOut.append("<g class=\"mermaid4cj-edge\" data-id=\""+id+"\"><path d=\""+archPath(p,if (ed.leftArrow && !s.wire) {7.0+s.gap} else {0.0},if (ed.rightArrow && !e.wire) {7.0+e.gap} else {0.0})+"\"/>")
        if (ed.leftArrow) {edgeOut.append(archMarker(s))}; if (ed.rightArrow) {edgeOut.append(archMarker(e))};edgeOut.append("</g>")
        var i:Int64=0;var best:Int64=0;var flat:Int64=0;var bestLen = -1.0;var flatLen = -1.0
        while (i<p.size) {
            minX=min(minX,p[i]-4.0);maxX=max(maxX,p[i]+4.0);minY=min(minY,p[i+1]-4.0);maxY=max(maxY,p[i+1]+4.0)
            if (i+3<p.size) {
                let horizontal=abs(p[i+1]-p[i+3])<0.01;let length=abs(p[i]-p[i+2])+abs(p[i+1]-p[i+3])
                if (!horizontal) {runs.add((p[i],min(p[i+1],p[i+3]),max(p[i+1],p[i+3])))}
                if (length>bestLen) {best=i;bestLen=length};if (horizontal && length>flatLen) {flat=i;flatLen=length}
            };i+=2
        }
        let lab=edgeLabels[k]
        if (lab.width>0.0) {
            let w=lab.width+8.0; let at=if (flatLen>=w) {flat} else {best};var lx=(p[at]+p[at+2])/2.0;var ly=(p[at+1]+p[at+3])/2.0
            for (pt in [s,e]) {
                if (lx+w/2.0<=pt.x0 || lx-w/2.0>=pt.x1 || ly+lab.height/2.0<=pt.y0 || ly-lab.height/2.0>=pt.y1) {continue}
                if (abs(p[at]-p[at+2])<0.01) {lx=if (lx>=(pt.x0+pt.x1)/2.0) {pt.x1+w/2.0+4.0} else {pt.x0-w/2.0-4.0}}
                else {ly=if (ly>=(pt.y0+pt.y1)/2.0) {pt.y1+lab.height/2.0+4.0} else {pt.y0-lab.height/2.0-4.0}}
            }
            minX=min(minX,lx-w/2.0);maxX=max(maxX,lx+w/2.0);minY=min(minY,ly-lab.height/2.0);maxY=max(maxY,ly+lab.height/2.0)
            labelOut.append("<g class=\"mermaid4cj-edge-label\" data-id=\""+id+"\">"+archRect(lx-w/2.0,ly-lab.height/2.0,w,lab.height)+" rx=\"3\" fill=\"var(--_bg)\"/>"+lab.paint(lx,ly)+"</g>")
        }
    }
    let clusters=StringBuilder(); let nodes=StringBuilder()
    for (i in 0..g) {
        let group=m.groups[i];let x0=left(i);let y0=top(i);let w=right(i)-x0
        clusters.append("<g class=\"mermaid4cj-cluster\" data-id=\""+SvgEscaper.attribute(group.id)+"\">"+archRect(x0,y0,w,bottom(i)-y0)+" fill=\"var(--_a)\" fill-opacity=\"0.5\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\"/>")
        if (headW[i]>0.0) {
            let crossings=ArrayList<Float64>()
            for ((xx,y1,y2) in runs where y1<y0+headH[i]+12.0 && y2>y0 && xx>x0 && xx<x0+w) {crossings.add(xx)}
            let sorted=crossings.toArray();sort(sorted);var start=x0+10.0
            for (xx in sorted where start+headW[i]>xx-6.0) {start=max(start,xx+6.0)}
            if (start+headW[i]>x0+w-4.0) {start=x0+10.0}
            let cy=y0+6.0+headH[i]/2.0
            if (!group.icon.isEmpty()) {clusters.append(archIconSlot(group.icon,start,cy-badge/2.0,badge));start+=badge+6.0}
            clusters.append(groupLabels[i].paint(start+groupLabels[i].width/2.0,cy,attrs:" class=\"mermaid4cj-cluster-label\" fill=\"var(--_m)\""))
        }
        clusters.append("</g>")
    }
    for (i in 0..n) {
        let entry=m.nodes[i];let at=" data-id=\""+SvgEscaper.attribute(entry.id)+"\" transform=\"translate("+archPt(cx(i),y[row[i]])+")\""
        if (entry.kind=="junction") {nodes.append("<g class=\"mermaid4cj-node mermaid4cj-junction\""+at+"><circle"+archAttr("cy",half)+" r=\"3\" fill=\"var(--_l)\"/></g>");continue}
        nodes.append("<g class=\"mermaid4cj-node mermaid4cj-service\""+at+"><rect"+archAttr("x",-half)+archAttr("width",iconSize)+archAttr("height",iconSize)+" fill=\"var(--_s)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\"/>")
        if (!entry.icon.isEmpty()) {nodes.append(archIconSlot(entry.icon,-half/2.0,half/2.0,half))}
        else if (!entry.iconText.isEmpty()) {
            let fs=max(6.0,floor(size*0.75+0.5));let lab=tools.text(entry.iconText,fs,iconSize-8.0)
            nodes.append(archFitIcon(lab,tools,iconSize).paint(0.0,half,attrs:" class=\"mermaid4cj-icon-text\""+archAttr("font-size",fs)))
        }
        nodes.append(labels[i].paint(0.0,iconSize+4.0+labels[i].height/2.0,attrs:" class=\"mermaid4cj-label\"")+"</g>")
    }
    let title=tools.text(m.title,size,if (tight) {titleRoom} else {4000.0},bold:true)
    let th=if (title.height>0.0) {title.height+12.0} else {0.0}
    let w=ceil(max(maxX-minX,title.width)+16.0);let h=ceil(maxY-minY+th+16.0)
    let ox=floor((w-(maxX-minX))/2.0-minX+0.5);let oy=floor(8.0+th-minY+0.5)
    let body=StringBuilder()
    for ((key,attrs,content) in [("clusters","",clusters.toString()),("edges"," fill=\"none\" stroke=\"var(--_l)\" stroke-linecap=\"round\" stroke-linejoin=\"round\"",edgeOut.toString()),
        ("edge-labels",archAttr("font-size",small),labelOut.toString()),("nodes","",nodes.toString())] where !content.isEmpty()) {
        body.append("<g class=\"mermaid4cj-"+key+"\""+attrs+">"+content+"</g>")
    }
    let group=body.toString();let svg=title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+
        (if (group.isEmpty()) {""} else {"<g transform=\"translate("+archPt(ox,oy)+")\">"+group+"</g>"})
    return (w,familySvgDocument(options,DiagramKind.Architecture,"architecture",w,h,svg))
}
internal func prepareArchitecture(context: MermaidSourceContext): MermaidPreparedRender {
    try {
        let model=parseArch(context.body,context.metadata.title ?? "")
        let grid=ArchGrid(model)
        return MermaidPreparedRender(DiagramKind.Architecture,context.body.size,{opts =>
            let loose=archDraw(model,grid,opts,false);let available=opts.availableWidth ?? 0.0
            let svg=if (available>0.0 && loose[0]>available) {let tight=archDraw(model,grid,opts,true);if (tight[0]<loose[0]) {tight[1]} else {loose[1]}} else {loose[1]}
            MermaidRenderResult(svg,kind:DiagramKind.Architecture)
        })
    } catch (e: Exception) { return chartFailed(context,DiagramKind.Architecture,e.message) }
}
