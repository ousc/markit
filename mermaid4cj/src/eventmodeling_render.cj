package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{familySvgDocument,SvgEscaper}
import std.collection.ArrayList
import std.convert.*
import std.math.{ceil,floor,sqrt}

private func emEsc(s:String):String { return SvgEscaper.text(s) }

internal func renderEventModeling(m:EventModelingModel,opts:MermaidRenderOptions):String {
    let t=ChartTools(opts,DiagramKind.Eventmodeling,"eventmodeling")
    let tokens=MermaidSvgTokenTable()
    let size=t.font.size
    let small=floor(size*0.8125+0.5)
    let nameSize=floor(size*0.875+0.5)
    let mono=floor(size*0.75+0.5)
    let pad=8.0
    let laneGap=8.0
    let boxGap=16.0
    let stagger=80.0
    let title=t.text(m.title,size,4000.0,bold:true)
    let top=pad+(if(title.height>0.0){title.height+12.0}else{0.0})
    let laneIndex={s:String=>var i:Int64=0;for(x in m.lanes){if(x==s){return i};i++};0}
    var labelColumn=0.0
    for(lane in m.lanes){let label=t.text(lane,small,4000.0,bold:true);labelColumn=max(labelColumn,label.width)}
    labelColumn+=24.0
    let widths=ArrayList<Float64>();let heights=ArrayList<Float64>()
    for(b in m.boxes){
        let name=t.text(b.name,nameSize,4000.0,bold:true)
        let dataWidth=if(b.data.isEmpty()){0.0}else{t.text(b.data,mono,4000.0).width}
        let measured=max(96.0,max(name.width,dataWidth)+24.0)
        // the renderer’s mono data rows reserve the 48-column data slot even when
        // the host text measurer reports a narrower width.
        widths.add(if(b.data.isEmpty()){measured}else{max(160.8,measured)})
        heights.add(ceil(20.0+name.height+(if(b.data.isEmpty()){0.0}else{6.0+mono*1.4})))
    }
    let xs=ArrayList<Float64>();let ys=ArrayList<Float64>();let laneHeights=ArrayList<Float64>()
    for(lane in m.lanes){laneHeights.add(24.0)}
    var previousX=0.0;var previousW=0.0;var previousLane=""
    for(i in 0..m.boxes.size){
        let b=m.boxes[i]
        let x=if(i==0){0.0}else{if(previousLane==b.lane){previousX+previousW+boxGap}else{previousX+max(previousW/2.0,previousW-stagger)}}
        xs.add(x);ys.add(0.0);previousX=x;previousW=widths[i];previousLane=b.lane
        let li=laneIndex(b.lane);laneHeights[li]=max(laneHeights[li],ceil(heights[i]+24.0))
    }
    var contentRight=0.0
    for(i in 0..xs.size){contentRight=max(contentRight,xs[i]+widths[i])}
    let laneWidth=labelColumn+contentRight+12.0
    let width=max(pad*2.0+laneWidth,pad*2.0+labelColumn+96.0)
    let body=StringBuilder()
    let nodesBody=StringBuilder()
    body.append(title.paint(width/2.0,pad+title.height/2.0,attrs:" class=\""+tokens.familyClass("mermaid4cj","title")+"\" font-weight=\"var(--_tw)\""))
    var y=top
    for(i in 0..m.lanes.size){
        let label=t.text(m.lanes[i],small,4000.0,bold:true);let h=laneHeights[i]
        body.append("<g class=\""+tokens.familyClass("mermaid4cj","lane")+" mermaid4cj-em-lane\" data-id=\""+emEsc(m.lanes[i])+"\"><rect x=\""+chartNum(pad)+"\" y=\""+chartNum(y)+"\" width=\""+chartNum(laneWidth)+"\" height=\""+chartNum(h)+"\" fill=\"var(--_s)\" style=\"rx:var(--_r)\"/>"+label.paint(pad+12.0+label.width/2.0,y+h/2.0,attrs:" class=\"mermaid4cj-cluster-label\" font-size=\"13\" font-weight=\"var(--_hw)\" fill=\"var(--_m)\"")+"</g>")
        y+=h+laneGap
    }
    let bottom=if(m.lanes.size>0){y-laneGap}else{top}
    for(i in 0..m.boxes.size){
        let b=m.boxes[i];let li=laneIndex(b.lane);let x=pad+labelColumn+xs[i]
        var laneY=top;for(j in 0..li){if(j<li){laneY+=laneHeights[j]+laneGap}}
        let y0=laneY+(laneHeights[li]-heights[i])/2.0;ys[i]=y0
        let color=if(b.kind=="command"){tokens.series(1)}else if(b.kind=="event"){tokens.series(2)}else if(b.kind=="readmodel"){tokens.series(3)}else if(b.kind=="processor"){tokens.series(7)}else{""}
        let name=t.text(b.name,nameSize,4000.0,bold:true)
        let dataLabel=t.text(b.data,mono,4000.0)
        let dataLine=if(b.data.isEmpty()){ "" }else{"<text class=\"mermaid4cj-em-data\" font-family=\"var(--_fm)\" font-size=\""+chartNum(mono)+"\" xml:space=\"preserve\"><tspan x=\""+chartNum(x+12.0)+"\" y=\""+chartNum(y0+10.0+name.height+6.0+floor(mono*1.4+0.5)/2.0+mono*0.35)+"\">"+emEsc(b.data)+"</tspan></text>"}
        let shape=if(color.isEmpty()){"<rect x=\""+chartNum(x)+"\" y=\""+chartNum(y0)+"\" width=\""+chartNum(widths[i])+"\" height=\""+chartNum(heights[i])+"\" fill=\"var(--_bg)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\"/>"}else{"<rect x=\""+chartNum(x)+"\" y=\""+chartNum(y0)+"\" width=\""+chartNum(widths[i])+"\" height=\""+chartNum(heights[i])+"\" fill=\"var(--_bg)\" style=\"rx:var(--_r)\"/><rect x=\""+chartNum(x)+"\" y=\""+chartNum(y0)+"\" width=\""+chartNum(widths[i])+"\" height=\""+chartNum(heights[i])+"\" fill=\""+color+"\" fill-opacity=\"0.22\" stroke=\""+color+"\" style=\"rx:var(--_r)\"/>"}
        let label=name.paint(x+widths[i]/2.0,y0+10.0+name.height/2.0,attrs:" class=\"mermaid4cj-label\" font-size=\""+chartNum(nameSize)+"\" font-weight=\"var(--_hw)\"")
        nodesBody.append("<g class=\""+tokens.familyClass("mermaid4cj","node")+" mermaid4cj-em-"+b.kind+(if(b.reset){" mermaid4cj-em-reset"}else{""})+"\" data-id=\""+emEsc(b.id)+"\">"+shape+label+dataLine+"</g>")
    }
    for(r in m.relations){
        var si:Int64=-1;var ti:Int64=-1
        for(i in 0..m.boxes.size){if(m.boxes[i].id==r.source.id){si=i};if(m.boxes[i].id==r.target.id){ti=i}}
        if(si>=0 && ti>=0){
            let sx=pad+labelColumn+xs[si]+widths[si];let tx=pad+labelColumn+xs[ti]
            let sy=ys[si]+heights[si]/2.0;let ty=ys[ti]+heights[ti]/2.0
            let cross=m.boxes[si].lane!=m.boxes[ti].lane
            let dx=tx-sx;let dy=ty-sy;let length=max(1.0,sqrt(dx*dx+dy*dy));let ux=dx/length;let uy=dy/length;let bx=tx-ux*8.0;let by=ty-uy*8.0
            let arrowX=if(cross){(sx+tx)/2.0}else{tx}
            let down=ys[ti]>ys[si]
            let direction=if(down){1.0}else{-1.0}
            let markerY=if(cross){if(down){ys[ti]}else{ys[ti]+heights[ti]}}else{ty}
            let marker="<path class=\"mermaid4cj-marker\" d=\"M"+chartNum(arrowX)+","+chartNum(markerY)+"L"+chartNum(arrowX-direction*3.36)+","+chartNum(markerY-direction*8.0)+"L"+chartNum(arrowX+direction*3.36)+","+chartNum(markerY-direction*8.0)+"Z\" fill=\"var(--_l)\" stroke=\"none\"/>"
            let edgePath=if(cross){"M"+chartNum((sx+tx)/2.0)+","+chartNum(if(down){ys[si]+heights[si]}else{ys[si]})+"V"+chartNum(markerY-direction*7.0)}else{"M"+chartNum(sx)+","+chartNum(sy)+"L"+chartNum(bx)+","+chartNum(by)}
            body.append("<g class=\""+tokens.familyClass("mermaid4cj","edge")+"\" data-id=\""+emEsc(r.source.id+"-"+r.target.id)+"\"><path d=\""+edgePath+"\" fill=\"none\" stroke=\"var(--_l)\"/>"+marker+"</g>")
        }
    }
    body.append(nodesBody.toString())
    var cardY=bottom
    var cardsRight=0.0
    for(card in m.cards){
        var frameName=""
        for(box in m.boxes){if(box.id==card.frame){frameName=box.name}}
        let headBase=if(card.kind=="note"){"Note · "}else if(card.kind=="specification"){"Given / When / Then · "}else{"Data · "}
        let head=headBase+card.frame+(if(frameName.isEmpty()){""}else{" "+frameName})
        let heading=t.text(head,small,4000.0,bold:true)
        let rows=card.text.split("\n",removeEmpty:false)
        var textWidth=0.0
        for(row in rows){textWidth=max(textWidth,t.text(row,small,4000.0).width)}
        let cw=max(heading.width,textWidth)+24.0
        let step=floor(small*1.5+0.5)
        let ch=20.0+heading.height+Float64(rows.size)*step
        cardY+=if(cardY==top && m.lanes.isEmpty()){0.0}else{8.0}
        body.append("<g class=\"mermaid4cj-em-"+card.kind+"\" data-id=\""+emEsc(card.frame)+"\"><rect x=\""+chartNum(pad)+"\" y=\""+chartNum(cardY)+"\" width=\""+chartNum(cw)+"\" height=\""+chartNum(ch)+"\" fill=\"var(--_bg)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\"/>"+heading.paint(pad+12.0+heading.width/2.0,cardY+10.0+heading.height/2.0,attrs:" font-size=\""+chartNum(small)+"\" font-weight=\"var(--_hw)\""))
        let text=StringBuilder()
        for(j in 0..rows.size){if(!rows[j].isEmpty()){text.append("<tspan x=\""+chartNum(pad+12.0)+"\" y=\""+chartNum(cardY+10.0+heading.height+step/2.0+small*0.35+Float64(j)*step)+"\">"+emEsc(rows[j])+"</tspan>")}}
        if(text.size>0){body.append("<text font-size=\""+chartNum(small)+"\" xml:space=\"preserve\">"+text.toString()+"</text>")}
        body.append("</g>")
        cardY+=ch
        cardsRight=max(cardsRight,cw)
    }
    let finalHeight=if(m.cards.isEmpty()){bottom+pad}else{cardY+pad}
    let finalWidth=max(width,cardsRight+pad*2.0)
    let available=opts.availableWidth ?? 0.0
    if(available>0.0 && available<640.0 && finalWidth>available){
        let down=verticalEventModel(m,opts)
        let start=down.indexOf(" width=\"").getOrThrow()+8
        let end=down.indexOf("\"",start).getOrThrow()
        if(Float64.parse(down[start..end])<ceil(finalWidth)){return down}
    }
    return familySvgDocument(opts,DiagramKind.Eventmodeling,"eventmodeling",ceil(finalWidth),ceil(finalHeight),body.toString())
}

internal func prepareEventModeling(context:MermaidSourceContext):MermaidPreparedRender {
    try { let model=parseEventModeling(context); return MermaidPreparedRender(DiagramKind.Eventmodeling,context.body.size,{opts=>MermaidRenderResult(renderEventModeling(model,opts),kind:DiagramKind.Eventmodeling)}) }
    catch(e:Exception) { return chartFailed(context,DiagramKind.Eventmodeling,e.message) }
}
