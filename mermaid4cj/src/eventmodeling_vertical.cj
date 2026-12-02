package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{familySvgDocument, SvgEscaper}
import std.collection.{ArrayList, HashMap, HashSet}
import std.math.{abs, ceil, floor}

private class EmVerticalRun {
    EmVerticalRun(let target: Int64, var first: Int64, var last: Int64) {}
}

private class EmVerticalPosition {
    EmVerticalPosition(let y: Float64, let w: Float64, let h: Float64, let laneWidth: Float64) {}
}

private class EmLiteralRows {
    let rows = ArrayList<String>()
    var width = 0.0
    let step: Float64
    EmLiteralRows(raw: String, t: ChartTools, size: Float64, room: Float64, mono: Bool) {
        step = floor(size * 1.5 + 0.5)
        let font = MermaidFontStyle(family: t.font.family, size: size, monospace: mono)
        func measure(s: String): Float64 { return t.measurer.measureText(s, font).width }
        if (raw.isEmpty()) { return }
        for (line in mermaidDecodeEntities(raw).split("\n", removeEmpty: false)) {
            let chars = line.toRuneArray()
            if (chars.isEmpty()) { rows.add("") }
            var start: Int64 = 0
            while (start < chars.size) {
                var hi: Int64 = 1
                while (hi < chars.size - start && measure(String(chars[start..start+hi])) <= room) {
                    hi = min(chars.size - start, hi * 2)
                }
                var lo: Int64 = 1
                while (lo < hi) {
                    let mid = (lo + hi + 1) / 2
                    if (measure(String(chars[start..start+mid])) <= room) { lo = mid } else { hi = mid - 1 }
                }
                var end = start + lo
                let wraps = end < chars.size
                if (wraps && !classMemberTrimJs(String(chars[end])).isEmpty()) {
                    var at = end - 1
                    while (at > start && !classMemberTrimJs(String(chars[at])).isEmpty()) { at-- }
                    if (at > start) { end = at + 1 }
                }
                let part = String(chars[start..end])
                var trim = end
                while (wraps && trim > start && classMemberTrimJs(String(chars[trim-1])).isEmpty()) { trim-- }
                let value = if (wraps && trim > start) { String(chars[start..trim]) } else { part }
                rows.add(value)
                width = max(width, measure(value))
                start = end
                while (wraps && start < chars.size && classMemberTrimJs(String(chars[start])).isEmpty()) { start++ }
            }
        }
    }
    prop height: Float64 { get() { return Float64(rows.size) * step } }
    func paint(x: Float64, baseline: Float64, attrs: String): String {
        let spans = StringBuilder()
        for (i in 0..rows.size where !rows[i].isEmpty()) {
            spans.append("<tspan x=\"" + chartNum(x) + "\" y=\"" + chartNum(baseline + Float64(i)*step) + "\">" +
                SvgEscaper.text(rows[i]) + "</tspan>")
        }
        let text = spans.toString()
        return if (text.isEmpty()) { "" } else { "<text" + attrs + " xml:space=\"preserve\">" + text + "</text>" }
    }
}

internal func verticalEventModel(m: EventModelingModel, opts: MermaidRenderOptions): String {
    let t = ChartTools(opts, DiagramKind.Eventmodeling, "eventmodeling")
    let pad = 8.0
    let size = t.font.size
    let small = floor(size * 0.875 + 0.5)
    let mono = floor(size * 0.75 + 0.5)
    let room = max(160.0, (opts.availableWidth ?? 320.0) - 2.0 * pad)
    let order = HashMap<String,Int64>()
    for (i in 0..m.boxes.size) { order[m.boxes[i].id] = i }
    let passed = HashSet<Int64>()
    let runs = ArrayList<EmVerticalRun>()
    let runOf = HashMap<Int64,EmVerticalRun>()
    for (rel in m.relations) {
        let s = order[rel.source.id]
        let dest = order[rel.target.id]
        if (s == dest) { continue }
        if (abs(s - dest) == 1) { passed.add(max(s,dest)); continue }
        if (let Some(run) <- runOf.get(dest)) {
            run.first = min(run.first,s)
            run.last = max(run.last,s)
        } else {
            let run = EmVerticalRun(dest,min(s,dest),max(s,dest))
            runOf[dest] = run
            runs.add(run)
        }
    }
    // Bucket by first frame, retaining insertion order among equal starts.
    let starts = HashMap<Int64,ArrayList<EmVerticalRun>>()
    for (run in runs) {
        if (!starts.contains(run.first)) { starts[run.first] = ArrayList<EmVerticalRun>() }
        starts[run.first].add(run)
    }
    let ends = ArrayList<Int64>()
    let railOf = HashMap<Int64,Int64>()
    for (i in 0..m.boxes.size) {
        if (let Some(group) <- starts.get(i)) {
            for (run in group) {
                var rail: Int64 = 0
                while (rail < ends.size && ends[rail] >= i) { rail++ }
                if (rail == ends.size) { ends.add(run.last) } else { ends[rail] = run.last }
                railOf[run.target] = rail
            }
        }
    }
    let gutter = 24.0 + 8.0 * Float64(max(0, ends.size - 1))
    let cardWidth = max(120.0, room - gutter)
    let textRoom = cardWidth - 24.0
    let title = t.text(m.title,size,room,bold:true)
    var y = pad + (if (title.height > 0.0) { title.height + 12.0 } else { 0.0 })
    var bottom = pad + title.height
    var width = max(title.width,cardWidth + gutter)
    let placed = ArrayList<EmVerticalPosition>()
    let nodes = StringBuilder()
    let edges = StringBuilder()
    let cards = StringBuilder()
    let rounded = " style=\"rx:var(--_r)\"/>"
    let font = " font-size=\"" + chartNum(small) + "\""
    let bold = font + " font-weight=\"var(--_hw)\""
    let tokens = MermaidSvgTokenTable()
    for (i in 0..m.boxes.size) {
        let box = m.boxes[i]
        let laneRoom = textRoom - (if (passed.contains(i)) { 20.0 } else { 0.0 })
        let lane = t.fit(box.lane,small,laneRoom,bold:true)
        let name = t.text(box.name,small,textRoom - 36.0,bold:true)
        let data = EmLiteralRows(box.data,t,mono,textRoom,true)
        let w = max(max(cardWidth,lane.width+24.0),max(name.width+60.0,data.width+24.0))
        let h = 20.0 + name.height + (if (data.height > 0.0) { data.height + 6.0 } else { 0.0 })
        let cy = y + lane.height + 12.0
        let frame = " x=\"" + chartNum(pad) + "\" y=\"" + chartNum(cy) + "\" width=\"" + chartNum(w) + "\" height=\"" + chartNum(h) + "\""
        nodes.append("<g class=\"mermaid4cj-cluster mermaid4cj-em-lane\" data-id=\"" + SvgEscaper.attribute(box.lane) + "\">")
        for (j in 0..lane.label.lines.size) {
            let words = StringBuilder()
            for (r in lane.label.lines[j].runs) { words.append(r.run.text) }
            let line = words.toString()
            if (!line.isEmpty()) {
                let baseline = y + (Float64(j)+0.5)*lane.step + small*0.35
                nodes.append("<text class=\"mermaid4cj-cluster-label\"" + bold + " fill=\"var(--_m)\" x=\"" + chartNum(pad+12.0) + "\" y=\"" + chartNum(baseline) + "\" text-anchor=\"start\" xml:space=\"preserve\">" + SvgEscaper.text(line) + "</text>")
            }
        }
        let reset = if (box.reset) { " mermaid4cj-em-reset" } else { "" }
        nodes.append("<g class=\"mermaid4cj-node mermaid4cj-em-" + box.kind + reset + "\" data-id=\"" + SvgEscaper.attribute(box.id) + "\"><rect" + frame + " fill=\"var(--_bg)\" stroke=\"var(--_b)\"" + rounded)
        let slot = match (box.kind) { case "command" => 1; case "event" => 2; case "readmodel" => 3; case "processor" => 7; case _ => 0 }
        if (slot > 0) {
            let color = tokens.series(slot)
            nodes.append("<rect" + frame + " fill=\"" + color + "\" fill-opacity=\"0.22\" stroke=\"" + color + "\"" + rounded)
        }
        nodes.append(name.paint(pad+12.0+name.width/2.0,cy+10.0+name.height/2.0,attrs:" class=\"mermaid4cj-label\""+bold))
        nodes.append("<text class=\"mermaid4cj-em-frame\" x=\"" + chartNum(pad+w-12.0) + "\" y=\"" + chartNum(cy+10.0+small) + "\" text-anchor=\"end\" font-size=\"" + chartNum(mono) + "\" fill=\"var(--_m)\">" + SvgEscaper.text(box.id) + "</text>")
        nodes.append(data.paint(pad+12.0,cy+10.0+name.height+6.0+data.step/2.0+mono*0.35," class=\"mermaid4cj-em-data\" font-family=\"var(--_fm)\" font-size=\""+chartNum(mono)+"\""))
        nodes.append("</g></g>")
        placed.add(EmVerticalPosition(cy,w,h,lane.width))
        width = max(width,w+gutter)
        bottom = cy+h
        y = bottom+28.0
    }
    let trim = blockTrim("arrow_point")
    for (rel in m.relations) {
        let si = order[rel.source.id]
        let ti = order[rel.target.id]
        if (si == ti) { continue }
        let s = placed[si]
        let dest = placed[ti]
        var path = ""
        var marker = ""
        if (abs(si-ti)==1) {
            let down = dest.y>s.y
            let dir = if (down) {1.0} else {-1.0}
            let sy = if (down) {s.y+s.h} else {s.y}
            let ty = if (down) {dest.y} else {dest.y+dest.h}
            let lower = if (down) {dest} else {s}
            let cx = pad+max(min(s.w,dest.w)/2.0,lower.laneWidth+28.0)
            path = "M"+archPt(cx,sy)+"V"+chartNum(ty-dir*trim)
            marker = blockMarker("arrow_point",cx,ty,0.0,dir,"var(--_l)")
        } else {
            let rail = pad+width-gutter+12.0+8.0*Float64(railOf[ti])
            let fromY = s.y+s.h/2.0-5.0
            let toY = dest.y+dest.h/2.0+5.0
            path = "M"+archPt(pad+s.w,fromY)+"H"+chartNum(rail)+"V"+chartNum(toY)+"H"+chartNum(pad+dest.w+trim)
            marker = blockMarker("arrow_point",pad+dest.w,toY,-1.0,0.0,"var(--_l)")
        }
        edges.append("<g class=\"mermaid4cj-edge\" data-id=\""+SvgEscaper.attribute(rel.source.id+"-"+rel.target.id)+"\"><path d=\""+path+"\" fill=\"none\" stroke=\"var(--_l)\"/>"+marker+"</g>")
    }
    for (kind in ["note","specification"]) {
        for (card in m.cards where card.kind==kind) {
            let heading = if (kind=="note") {"Note"} else {"Given / When / Then"}
            let suffix = if (let Some(i)<-order.get(card.frame)) {" "+m.boxes[i].name} else {""}
            let head = t.text(heading+" · "+card.frame+suffix,small,textRoom,bold:true)
            let body = EmLiteralRows(card.text,t,small,textRoom,false)
            let w = max(cardWidth,max(head.width,body.width)+24.0)
            let h = 20.0+head.height+body.height
            cards.append("<g class=\"mermaid4cj-em-"+kind+"\" data-id=\""+SvgEscaper.attribute(card.frame)+"\"><rect x=\""+chartNum(pad)+"\" y=\""+chartNum(y)+"\" width=\""+chartNum(w)+"\" height=\""+chartNum(h)+"\" fill=\"var(--_bg)\" stroke=\"var(--_b)\""+rounded)
            cards.append(head.paint(pad+12.0+head.width/2.0,y+10.0+head.height/2.0,attrs:bold))
            cards.append(body.paint(pad+12.0,y+10.0+head.height+body.step/2.0+small*0.35,font)+"</g>")
            bottom = y+h
            y = bottom+8.0
            width = max(width,w)
        }
    }
    let total = ceil(width+2.0*pad)
    let contents = title.paint(total/2.0,pad+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+
        edges.toString()+nodes.toString()+cards.toString()
    return familySvgDocument(opts,DiagramKind.Eventmodeling,"eventmodeling",total,ceil(bottom+pad),contents)
}
