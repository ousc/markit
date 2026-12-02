// Adapted from upstream, src/diagrams/journey/render.ts.
package mermaid4cj

import mermaid4cj.core.*
import std.collection.{ArrayList,HashMap}
import std.math.{floor,ceil}

private class JourneyBand {
    JourneyBand(let start: Int64, let end: Int64, let label: NineLabel) {}
}
private class JourneyLegend {
    JourneyLegend(let name: String, let label: NineLabel, let x: Float64, let y: Float64, let h: Float64) {}
}
private func journeyFace(x: Float64,y: Float64,score: Float64): String {
    let mood = if (score > 3.0) { "happy" } else if (score < 3.0) { "sad" } else { "neutral" }
    let mouth = if (score > 3.0) { "M-5,2A6,6 0 0 0 5,2" } else if (score < 3.0) { "M-5,6.5A6,6 0 0 1 5,6.5" } else { "M-4.5,4.5H4.5" }
    return "<g class=\"mermaid4cj-face mermaid4cj-face-${mood}\" transform=\"translate(${nineNum(x)},${nineNum(y)})\"><circle r=\"11\" fill=\"var(--_bg)\" stroke=\"var(--_l)\"/><g fill=\"var(--_l)\"><circle cx=\"-3.6\" cy=\"-2.8\" r=\"1.3\"/><circle cx=\"3.6\" cy=\"-2.8\" r=\"1.3\"/></g><path d=\"${mouth}\" fill=\"none\" stroke=\"var(--_l)\" stroke-linecap=\"round\"/></g>"
}
private class JourneyCanvas {
    let labels: NineText
    let small: Float64
    let tiny: Float64
    let lineH: Float64
    let names: Array<String>
    let actor = HashMap<String,Int64>()
    JourneyCanvas(let model: HistoryChart, let opts: MermaidRenderOptions) {
        labels = NineText(opts); small = floor(labels.size*0.875+0.5); tiny = floor(labels.size*0.75+0.5)
        lineH = floor(small*1.5+0.5); names = model.actors()
        for (i in 0..names.size) { actor[names[i]] = i }
    }
    func vertical(): NineDrawing {
        let room = max(140.0,(opts.availableWidth ?? 320.0)-16.0)
        let title = labels.plain(model.title,labels.size,room,bold: true,cut: true)
        var y = if (title.height > 0.0) { title.height+24.0 } else { 8.0 }
        var section: ?String = None
        let body = StringBuilder(); var width = title.width
        for (index in 0..model.tasks.size) {
            let task = model.tasks[index]
            if (section != Some(task.section)) {
                section = task.section
                let head = labels.plain(task.section,labels.size,room-16.0,bold: true,cut: true)
                if (head.height > 0.0) {
                    body.append(head.svg(16.0+head.width/2.0,y+head.height/2.0," class=\"mermaid4cj-cluster-label\" font-weight=\"var(--_hw)\""))
                    width = max(width,head.width+16.0); y += head.height+8.0
                }
            }
            let label = labels.plain(task.task,small,room-72.0,cut: true)
            let textH = max(label.height,42.0); var h = 16.0+textH
            let people = ArrayList<(String,NineLabel)>()
            for (name in task.people) {
                if (!name.isEmpty()) {
                    let l = labels.plain(name,small,room-44.0,cut: true)
                    people.add((name,l)); h += max(16.0,l.height)+4.0
                }
            }
            let w = max(room,label.width+72.0)
            body.append("<g class=\"mermaid4cj-node mermaid4cj-journey-step\" data-id=\"${index}\">" +
                nineBox(8.0,y,w,h," fill=\"var(--_s)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\""))
            body.append(label.svg(18.0+label.width/2.0,y+8.0+label.height/2.0," class=\"mermaid4cj-label\""))
            let cx = w-20.0
            body.append(journeyFace(cx,y+19.0,task.score))
            if (!task.score.isNaN()) {
                body.append("<text class=\"mermaid4cj-journey-score\" x=\"${nineNum(cx)}\" y=\"${nineNum(y+30.0+small)}\" font-size=\"${nineNum(small)}\" text-anchor=\"middle\">${nineNum(min(5.0,max(1.0,task.score)))}</text>")
            }
            var py = y+12.0+textH
            for ((name,l) in people) {
                let ph = max(16.0,l.height)
                body.append("<circle class=\"mermaid4cj-actor\" cx=\"24\" cy=\"${nineNum(py+ph/2.0)}\" r=\"5\" fill=\"${nineColor(actor[name])}\"/>")
                body.append(l.svg(36.0+l.width/2.0,py+ph/2.0," class=\"mermaid4cj-journey-actor\" font-size=\"${nineNum(small)}\""))
                py += ph+4.0
            }
            body.append("</g>"); y += h
            if (index+1 < model.tasks.size) {
                body.append("<path class=\"mermaid4cj-edge\" d=\"M${nineNum(8.0+w/2.0)},${nineNum(y)}v16\" fill=\"none\" stroke=\"var(--_l)\"/>")
            }
            y += 16.0; width = max(width,w)
        }
        let w = ceil(width+16.0)
        let h = ceil(max(8.0+title.height,y-(if (model.tasks.isEmpty()) { 0.0 } else { 16.0 }))+8.0)
        return NineDrawing(w,h,title.svg(w/2.0,8.0+title.height/2.0," class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+body.toString())
    }
    func horizontal(): NineDrawing {
        let n = model.tasks.size
        var textW = 124.0
        let cardLabels = ArrayList<NineLabel>()
        var widest = 0.0
        for (task in model.tasks) {
            let l = labels.plain(task.task,small,textW)
            widest = max(widest,l.width); cardLabels.add(l)
        }
        if (widest > textW) {
            textW = min(ceil(widest),200.0)
            cardLabels.clear()
            for (task in model.tasks) { cardLabels.add(labels.plain(task.task,small,textW,cut: true)) }
        }
        let cardW = textW+20.0; let pitch = cardW+12.0
        let plotW = if (n > 0) { Float64(n)*pitch-12.0 } else { 0.0 }
        let limit = max(plotW,240.0)
        let legend = ArrayList<JourneyLegend>()
        var legendW = 0.0; var legendH = 0.0; var lx = 0.0
        for (name in names) {
            let l = labels.plain(name,small,limit-16.0,cut: true); let w = 16.0+l.width
            if (lx > 0.0 && lx+w > limit) { lx = 0.0; legendH += 4.0 }
            let y = if (lx > 0.0) { legend[legend.size-1].y } else { legendH }
            let h = max(l.height,lineH)
            legend.add(JourneyLegend(name,l,lx,y,h))
            lx += w; legendW = max(legendW,lx); legendH = max(legendH,y+h); lx += 20.0
        }
        let bodyW = if (n > 0) { 24.0+plotW } else { 0.0 }
        let title = labels.plain(model.title,labels.size,max(bodyW,320.0),bold: true,cut: true)
        let width = max(max(bodyW,title.width),if (n > 0) { 24.0+legendW } else { 0.0 })
        let left = 32.0+(width-bodyW)/2.0
        let top = if (title.height > 0.0) { title.height+24.0 } else { 8.0 }
        let bands = ArrayList<JourneyBand>(); var bandH = 0.0
        var start = 0
        while (start < n) {
            var end = start+1
            while (end < n && model.tasks[end].section == model.tasks[start].section) { end++ }
            let l = labels.plain(model.tasks[start].section,small,Float64(end-start)*pitch-32.0,bold: true,cut: true)
            if (!model.tasks[start].section.isEmpty()) { bandH = max(bandH,max(l.height,lineH)+12.0) }
            bands.add(JourneyBand(start,end,l)); start = end
        }
        var textH = lineH
        for (l in cardLabels) { textH = max(textH,l.height) }
        let cardH = textH+16.0+(if (names.isEmpty()) { 0.0 } else { 16.0 })
        let cardsY = top+(if (bandH > 0.0) { bandH+6.0 } else { 0.0 })
        let chartTop = cardsY+cardH+27.0
        let body = StringBuilder(); var bottom = top
        if (n > 0) {
            let grid = StringBuilder(); let scale = StringBuilder()
            for (k in 0..5) {
                let y = chartTop+Float64(k)*26.0
                grid.append("M${nineNum(left-6.0)},${nineNum(y)}H${nineNum(left+plotW)}")
                scale.append("<text x=\"${nineNum(left-12.0)}\" y=\"${nineNum(y+tiny*0.35)}\">${5-k}</text>")
            }
            body.append("<path class=\"mermaid4cj-grid\" d=\"${grid.toString()}\" fill=\"none\" stroke=\"var(--_a)\"/><g class=\"mermaid4cj-scale\" font-size=\"${nineNum(tiny)}\" text-anchor=\"end\" fill=\"var(--_m)\">${scale.toString()}</g>")
            let line = StringBuilder(); let stems = StringBuilder(); let faces = StringBuilder(); let cards = ArrayList<String>()
            for (i in 0..n) {
                let task = model.tasks[i]; let x = left+Float64(i)*pitch; let cx = x+cardW/2.0
                let level = if (task.score.isNaN()) { 3.0 } else { min(5.0,max(1.0,task.score)) }
                let y = chartTop+(5.0-level)*26.0
                line.append((if (i == 0) { "M" } else { "L" })+"${nineNum(cx)},${nineNum(y)}")
                stems.append("M${nineNum(cx)},${nineNum(cardsY+cardH)}V${nineNum(y-11.0)}")
                faces.append(journeyFace(cx,y,task.score))
                let people = ArrayList<String>()
                for (name in task.people) { if (!name.isEmpty()) { people.add(name) } }
                let step = min(13.0,(cardW-30.0)/Float64(max(people.size-1,1)))
                let card = StringBuilder("<g class=\"mermaid4cj-node mermaid4cj-task\" data-id=\"${nineEsc(task.task.trimAscii())}\">")
                card.append(nineBox(x,cardsY,cardW,cardH," fill=\"var(--_s)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\""))
                card.append(cardLabels[i].svg(cx,cardsY+8.0+textH/2.0," font-size=\"${nineNum(small)}\""))
                for (k in 0..people.size) {
                    let name = people[k]; let dotX = cx+(Float64(k)-Float64(people.size-1)/2.0)*step
                    card.append("<circle class=\"mermaid4cj-actor\" cx=\"${nineNum(dotX)}\" cy=\"${nineNum(cardsY+cardH-13.0)}\" r=\"5\" fill=\"${nineColor(actor[name])}\" stroke=\"var(--_s)\"><title>${nineEsc(name)}</title></circle>")
                }
                card.append("</g>"); cards.add(card.toString())
            }
            body.append("<path class=\"mermaid4cj-stems\" d=\"${stems.toString()}\" fill=\"none\" stroke=\"var(--_b)\" stroke-dasharray=\"2 3\"/>")
            if (n > 1) { body.append("<path class=\"mermaid4cj-edge\" d=\"${line.toString()}\" fill=\"none\" stroke=\"var(--_l)\" stroke-linejoin=\"round\"/>") }
            body.append(faces.toString())
            for (band in bands) {
                let section = model.tasks[band.start].section
                if (!section.isEmpty()) {
                    let x = left+Float64(band.start)*pitch
                    let w = Float64(band.end-band.start)*pitch-12.0
                    body.append("<g class=\"mermaid4cj-cluster mermaid4cj-section\" data-id=\"${nineEsc(section.trimAscii())}\">")
                    body.append(nineBox(x,top,w,bandH," fill=\"var(--_a)\" style=\"rx:var(--_r)\""))
                    body.append(band.label.svg(x+w/2.0,top+bandH/2.0," font-size=\"${nineNum(small)}\" font-weight=\"var(--_hw)\""))
                }
                for (i in band.start..band.end) { body.append(cards[i]) }
                if (!section.isEmpty()) { body.append("</g>") }
            }
            bottom = chartTop+115.0
            if (!legend.isEmpty()) {
                let x0 = left+(plotW-legendW)/2.0; let y0 = bottom+16.0
                body.append("<g class=\"mermaid4cj-legend\" font-size=\"${nineNum(small)}\">")
                for (item in legend) {
                    let cy = y0+item.y+item.h/2.0
                    body.append("<g class=\"mermaid4cj-legend-item\" data-id=\"${nineEsc(item.name)}\"><circle cx=\"${nineNum(x0+item.x+5.0)}\" cy=\"${nineNum(cy)}\" r=\"5\" fill=\"${nineColor(actor[item.name])}\"/>")
                    body.append(item.label.svg(x0+item.x+16.0+item.label.width/2.0,cy,"")+"</g>")
                }
                body.append("</g>"); bottom = y0+legendH
            }
        }
        return NineDrawing(ceil(width+16.0),ceil(max(bottom,8.0)+8.0),
            title.svg(8.0+width/2.0,8.0+title.height/2.0," class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+body.toString())
    }
}

internal func prepareJourney(context: MermaidSourceContext): MermaidPreparedRender {
    let kind = DiagramKind.Journey
    try {
        let model = parseHistory(context,true)
        return MermaidPreparedRender(kind,context.body.size,{ opts =>
            let canvas = JourneyCanvas(model,opts)
            let drawing = nineTurn(opts,{down => if (down) { canvas.vertical() } else { canvas.horizontal() }})
            MermaidRenderResult(nineDoc("journey",drawing,opts),kind: kind)
        })
    } catch (e: Exception) { return nineError(context,kind,e.message) }
}
