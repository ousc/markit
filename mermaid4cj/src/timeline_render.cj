// Adapted from upstream, src/diagrams/timeline/render.ts.
package mermaid4cj

import mermaid4cj.core.*
import std.collection.ArrayList
import std.math.{ceil,floor}

private class TimelineGroup {
    let periods = ArrayList<Int64>()
    TimelineGroup(let section: Int64) {}
}
private class TimelineCanvas {
    let groups = ArrayList<TimelineGroup>()
    let labels: NineText
    let small: Float64
    let periodLabels = ArrayList<NineLabel>()
    let eventLabels = ArrayList<Array<NineLabel>>()
    var colW = 0.0
    var eventW = 0.0
    var hasEvents = false
    let multicolor: Bool
    TimelineCanvas(let model: HistoryChart, let opts: MermaidRenderOptions, let down: Bool) {
        labels = NineText(opts)
        small = floor(labels.size*0.875+0.5)
        multicolor = !nineFlag(opts,"timeline","disableMulticolor",false)
        for (i in 0..model.sections.size) { groups.add(TimelineGroup(i)) }
        let leading = TimelineGroup(-1)
        for (i in 0..model.periods.size) {
            let g = model.periods[i].section
            if (g < 0) { leading.periods.add(i) } else { groups[g].periods.add(i) }
        }
        if (!leading.periods.isEmpty()) { groups.add(leading,at: 0) }
        let room = if (down && (opts.availableWidth ?? 0.0) > 0.0) { (opts.availableWidth ?? 0.0)-16.0 } else { Float64.Inf }
        let pWidth = min(152.0,max(80.0,floor((room-96.0)*0.38+0.5)))
        let eWidth = min(264.0,max(110.0,room-96.0-pWidth))
        colW = pWidth+24.0; eventW = (if (down) { eWidth } else { pWidth })+24.0
        let (widest,over) = measure(false)
        if (over) {
            let next = min(max(ceil(widest),pWidth),if (room.isInf()) { 216.0 } else { pWidth })
            colW = next+24.0
            if (!down) { eventW = colW }
            measure(true)
        }
    }
    func measure(cut: Bool): (Float64,Bool) {
        periodLabels.clear(); eventLabels.clear()
        var widest = 0.0; var over = false
        for (p in model.periods) {
            let label = labels.plain(p.text,labels.size,colW-24.0,cut: cut)
            periodLabels.add(label)
            widest = max(widest,label.width)
            let events = ArrayList<NineLabel>()
            for (e in p.events) {
                let l = labels.plain(e,small,eventW-24.0,cut: cut)
                events.add(l)
                if (!down) { widest = max(widest,l.width) }
                if (l.width > eventW-24.0) { over = true }
            }
            if (!events.isEmpty()) { hasEvents = true }
            eventLabels.add(events.toArray())
        }
        return (widest,over || widest > colW-24.0)
    }
    func chipHeight(l: NineLabel): Float64 { return max(l.height,floor(labels.size*1.5+0.5))+16.0 }
    func eventHeight(l: NineLabel): Float64 { return max(l.height,floor(small*1.5+0.5))+16.0 }
    func open(g: TimelineGroup): String {
        if (g.section < 0) { return "" }
        return "<g class=\"mermaid4cj-cluster mermaid4cj-section\" data-id=\"${nineEsc(model.sections[g.section].trimAscii())}\">"
    }
    func sectionLabel(g: TimelineGroup,w: Float64): NineLabel {
        return labels.plain(if (g.section < 0) { "" } else { model.sections[g.section] },labels.size,w-24.0,bold: true,cut: true)
    }
    func header(g: TimelineGroup,l: NineLabel,x: Float64,y: Float64,w: Float64,h: Float64): String {
        return nineBox(x,y,w,h," fill=\"${nineColor(g.section)}\" style=\"rx:var(--_r)\"") +
            l.svg(x+w/2.0,y+h/2.0," font-weight=\"var(--_hw)\""+nineInk(opts,"timeline",g.section))
    }
    func series(g: TimelineGroup,i: Int64): Int64 {
        return if (g.section >= 0) { g.section } else if (!model.sections.isEmpty()) { -1 } else if (multicolor) { i } else { 0 }
    }
    func color(g: TimelineGroup,i: Int64): String {
        let s = series(g,i)
        return if (s < 0) { "var(--_m)" } else { nineColor(s) }
    }
    func period(i: Int64,g: TimelineGroup,clr: String,x: Float64,y: Float64,h: Float64): String {
        let s = series(g,i)
        let ink = if (s >= 0) { nineInk(opts,"timeline",s) } else { " fill=\"var(--_bg)\"" }
        return "<g class=\"mermaid4cj-node mermaid4cj-period\" data-id=\"${nineEsc(model.periods[i].text.trimAscii())}\">" +
            nineBox(x,y,colW,h," fill=\"${clr}\" style=\"rx:var(--_r)\"")+
            periodLabels[i].svg(x+colW/2.0,y+h/2.0,ink)
    }
    func event(l: NineLabel,clr: String,x: Float64,y: Float64,h: Float64): String {
        return "<g class=\"mermaid4cj-node mermaid4cj-event\">"+nineBox(x,y,eventW,h," fill=\"${clr}\" fill-opacity=\"0.16\" style=\"rx:var(--_r)\"")+
            l.svg(x+eventW/2.0,y+h/2.0," font-size=\"${nineNum(small)}\"")+"</g>"
    }
    func edge(d: String,x: Float64,y: Float64,clr: String): String {
        return "<path class=\"mermaid4cj-edge\" d=\"${d}\" fill=\"none\" stroke=\"var(--_b)\"/><circle class=\"mermaid4cj-dot\" cx=\"${nineNum(x)}\" cy=\"${nineNum(y)}\" r=\"4\" fill=\"${clr}\" stroke=\"var(--_bg)\" stroke-width=\"2\"/>"
    }
    func axis(d: String,x: Float64,y: Float64,dx: Float64,dy: Float64): String {
        let bx = x-dx*8.0; let by = y-dy*8.0
        let path = "M${nineNum(x)},${nineNum(y)}L${nineNum(bx-dy*3.36)},${nineNum(by+dx*3.36)}L${nineNum(bx+dy*3.36)},${nineNum(by-dx*3.36)}Z"
        return "<path class=\"mermaid4cj-axis\" d=\"${d}\" fill=\"none\" stroke=\"var(--_l)\"/><path class=\"mermaid4cj-marker\" d=\"${path}\" fill=\"var(--_l)\" stroke=\"none\"/>"
    }
    func vertical(left: Float64,top: Float64,w: Float64): (String,Float64) {
        let axisX = left+colW+20.0; let spine = axisX+14.0; let ex = spine+14.0
        let body = StringBuilder()
        var y = top
        for (g in groups) {
            body.append(open(g))
            if (g.section >= 0) {
                let l = sectionLabel(g,w); let h = chipHeight(l)
                body.append(header(g,l,left,y,w,h)); y += h+12.0
            }
            for (i in g.periods) {
                let clr = color(g,i); let h = chipHeight(periodLabels[i])
                let first = if (eventLabels[i].isEmpty()) { h } else { eventHeight(eventLabels[i][0]) }
                let cy = y+max(h,first)/2.0
                let d = StringBuilder("M${nineNum(left+colW)},${nineNum(cy)}H${nineNum(axisX)}")
                let cards = StringBuilder(); var ey = cy-first/2.0; var last = cy
                for (l in eventLabels[i]) {
                    let eh = eventHeight(l); last = ey+eh/2.0
                    d.append("M${nineNum(spine)},${nineNum(last)}H${nineNum(ex)}")
                    cards.append(event(l,clr,ex,ey,eh)); ey += eh+8.0
                }
                if (!eventLabels[i].isEmpty()) { d.append("M${nineNum(axisX)},${nineNum(cy)}H${nineNum(spine)}V${nineNum(last)}") }
                body.append(period(i,g,clr,left,cy-h/2.0,h)+edge(d.toString(),axisX,cy,clr)+cards.toString()+"</g>")
                y = max(cy+h/2.0,ey-8.0)+20.0
            }
            if (g.periods.isEmpty()) { y += 8.0 }
            if (g.section >= 0) { body.append("</g>") }
        }
        if (!groups.isEmpty()) { y -= 20.0 }
        if (!model.periods.isEmpty()) {
            let tip = y+20.0
            return (axis("M${nineNum(axisX)},${nineNum(top)}V${nineNum(tip-7.0)}",axisX,tip,0.0,1.0)+body.toString(),tip+8.0)
        }
        return (body.toString(),y+8.0)
    }
    func horizontal(left: Float64,top: Float64,w: Float64): (String,Float64) {
        let pitch = colW+20.0
        let headers = ArrayList<NineLabel>()
        var headerH = 0.0; var chipH = 0.0
        for (g in groups) {
            let l = sectionLabel(g,Float64(max(g.periods.size,1))*pitch-20.0)
            if (g.section >= 0) { headerH = max(headerH,chipHeight(l)) }
            headers.add(l)
        }
        for (l in periodLabels) { chipH = max(chipH,chipHeight(l)) }
        let py = top + (if (model.sections.isEmpty()) { 0.0 } else { headerH+8.0 })
        let ay = py+chipH+(if (chipH > 0.0) { 20.0 } else { 0.0 })
        let eventsY = ay+20.0
        var bottom = if (model.periods.isEmpty()) { top+headerH } else { ay+12.0 }
        var slot = 0
        let body = StringBuilder()
        for (index in 0..groups.size) {
            let g = groups[index]; let span = max(1,g.periods.size); let gx = left+Float64(slot)*pitch
            body.append(open(g))
            if (g.section >= 0) { body.append(header(g,headers[index],gx,top,Float64(span)*pitch-20.0,headerH)) }
            for (k in 0..g.periods.size) {
                let i = g.periods[k]; let clr = color(g,i); let x = gx+Float64(k)*pitch; let cx = x+colW/2.0
                let to = if (eventLabels[i].isEmpty()) { ay } else { eventsY }
                let d = StringBuilder("M${nineNum(cx)},${nineNum(py+chipH)}V${nineNum(to)}")
                let cards = StringBuilder(); var ey = eventsY
                for (l in eventLabels[i]) {
                    let eh = eventHeight(l)
                    if (ey > eventsY) { d.append("M${nineNum(cx)},${nineNum(ey-8.0)}V${nineNum(ey)}") }
                    cards.append(event(l,clr,x,ey,eh)); ey += eh+8.0
                }
                bottom = max(bottom,ey-8.0)
                body.append(period(i,g,clr,x,py,chipH)+edge(d.toString(),cx,ay,clr)+cards.toString()+"</g>")
            }
            if (g.section >= 0) { body.append("</g>") }
            slot += span
        }
        if (!model.periods.isEmpty()) {
            let tip = left+w
            return (axis("M${nineNum(left)},${nineNum(ay)}H${nineNum(tip-7.0)}",tip,ay,1.0,0.0)+body.toString(),bottom+8.0)
        }
        return (body.toString(),bottom+8.0)
    }
    func draw(): NineDrawing {
        var slots = 0
        for (g in groups) { slots += max(g.periods.size,1) }
        let drawn = !model.periods.isEmpty()
        let w = if (down) { colW+(if (hasEvents) { 48.0+eventW } else if (drawn) { 32.0 } else { 0.0 }) }
            else if (slots > 0) { Float64(slots)*(colW+20.0)-20.0+(if (drawn) { 20.0 } else { 0.0 }) } else { 0.0 }
        let title = labels.plain(model.title,labels.size,max(w,320.0),bold: true,cut: true)
        let width = max(w,title.width)
        let left = 8.0+(width-w)/2.0; let top = if (title.height > 0.0) { 24.0+title.height } else { 8.0 }
        let (body,height) = if (down) { vertical(left,top,w) } else { horizontal(left,top,w) }
        let tw = ceil(width+16.0)
        return NineDrawing(tw,ceil(max(height,16.0)),title.svg(tw/2.0,8.0+title.height/2.0," class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+body)
    }
}

internal func prepareTimeline(context: MermaidSourceContext): MermaidPreparedRender {
    let kind = DiagramKind.Timeline
    try {
        let model = parseHistory(context,false)
        return MermaidPreparedRender(kind,context.body.size,{ opts =>
            let drawing = if (model.down) { TimelineCanvas(model,opts,true).draw() }
                else { nineTurn(opts,{down => TimelineCanvas(model,opts,down).draw()}) }
            MermaidRenderResult(nineDoc("timeline",drawing,opts),kind: kind)
        })
    } catch (e: Exception) { return nineError(context,kind,e.message) }
}
