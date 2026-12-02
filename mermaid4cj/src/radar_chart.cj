package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.familySvgDocument
import mermaid4cj.layout.GraphPoint
import std.math.{floor,ceil,sin,cos}

private func radarOption(t:ChartTools,key:String,defaultValue:Float64,low:Float64,high:Float64):Float64 {
    let value=t.num(key,defaultValue)
    return if(value>=low){min(high,value)}else{defaultValue}
}
private func radarPath(points:Array<GraphPoint>,polygon:Bool,tension:Float64):String {
    if(polygon){return String.join(Array<String>(points.size,{i=>archPt(points[i].x,points[i].y)}),delimiter:" ")}
    let out=StringBuilder()
    let n=points.size
    out.append("M"+archPt(points[0].x,points[0].y))
    for(i in 0..n){
        let a=points[(i+n-1)%n];let b=points[i];let c=points[(i+1)%n];let d=points[(i+2)%n]
        out.append(" C"+archPt(b.x+(c.x-a.x)*tension,b.y+(c.y-a.y)*tension)+" "+
            archPt(c.x-(d.x-b.x)*tension,c.y-(d.y-b.y)*tension)+" "+archPt(c.x,c.y))
    }
    out.append(" Z")
    return out.toString()
}
private func radarOffset(d:Float64,width:Float64):Float64{
    return if(d>0.01){width/2.0}else if(d < -0.01){-width/2.0}else{0.0}
}
private func radarDraw(m:RadarModel,t:ChartTools,width:Float64,height:Float64,tight:Bool):NineDrawing {
    let size=t.font.size;let small=floor(size*0.875+0.5)
    let radius=min(width,height)/2.0
    let reach=radius*radarOption(t,"axisScaleFactor",1.0,0.0,10.0)
    let at=radius*radarOption(t,"axisLabelFactor",1.05,0.0,10.0)+6.0
    let tension=radarOption(t,"curveTension",0.17,0.0,1.0)
    var left= -width/2.0-radarOption(t,"marginLeft",16.0,0.0,2000.0)
    var right=width/2.0+radarOption(t,"marginRight",16.0,0.0,2000.0)
    var top= -height/2.0-radarOption(t,"marginTop",16.0,0.0,2000.0)
    var bottom=height/2.0+radarOption(t,"marginBottom",16.0,0.0,2000.0)
    let units=Array<GraphPoint>(m.axes.size,{i=>
        let a=2.0*3.141592653589793*Float64(i)/Float64(m.axes.size)-3.141592653589793/2.0
        GraphPoint(cos(a),sin(a))
    })
    let grid=StringBuilder()
    for(i in 0..Int64(ceil(m.ticks))){
        let r=min(radius,radius*Float64(i+1)/m.ticks)
        if(m.polygon){

        let points=Array<GraphPoint>(units.size,{k=>GraphPoint(units[k].x*r,units[k].y*r)})
            grid.append("<polygon points=\""+radarPath(points,true,tension)+"\"/>")
        }else{grid.append("<circle r=\""+chartNum(r)+"\"/>")}
    }
    let axes=StringBuilder();let labels=StringBuilder()
    for(i in 0..units.size){
        let u=units[i];let a=m.axes[i];let label=t.text(a.label,small,4000.0)
        let x=u.x*at+radarOffset(u.x,label.width);let y=u.y*at+radarOffset(u.y,label.height)
        axes.append("M0,0L"+archPt(u.x*reach,u.y*reach))
        labels.append("<g class=\"mermaid4cj-axis-label\" data-id=\""+nineEsc(a.name)+"\">"+label.paint(x,y)+"</g>")
        left=min(left,x-label.width/2.0);right=max(right,x+label.width/2.0)
        top=min(top,y-label.height/2.0);bottom=max(bottom,y+label.height/2.0)
    }
    var maximum= -Float64.Inf
    for(curve in m.curves){for(v in curve.values){maximum=max(maximum,v)}}
    maximum=m.maximum ?? maximum
    let shapes=StringBuilder()
    for(i in 0..m.curves.size){
        let c=m.curves[i]
        if(c.values.size!=units.size){continue}
        let upper=maximum
        let points=Array<GraphPoint>(units.size,{k=>
            let delta=min(max(c.values[k],m.minimum),upper)-m.minimum
            let scaled=radius*delta;let range=upper-m.minimum
            let r=if(scaled.isInf()){radius*(delta/range)}else{scaled/range}
            let v=if(r.isNaN() || r.isInf()){0.0}else{r}
            GraphPoint(units[k].x*v,units[k].y*v)
        })
        let color=nineColor(i)
        let attrs=" class=\"mermaid4cj-curve\" data-id=\""+nineEsc(c.name)+"\" fill=\""+color+"\" stroke=\""+color+"\""
        shapes.append((if(m.polygon){"<polygon"+attrs+" points=\""}else{"<path"+attrs+" d=\""})+radarPath(points,m.polygon,tension)+"\"/>")
    }
    let legends=Array<ChartText>(if(m.legend){m.curves.size}else{0},{i=>t.text(m.curves[i].label,small,4000.0)})
    var legendWidth=0.0;for(label in legends){legendWidth=max(legendWidth,label.width)}
    let legendHeight=Float64(legends.size)*26.0
    let lx=if(tight){-(20.0+legendWidth)/2.0}else{right+24.0}
    let ly=if(tight){bottom+12.0}else{-legendHeight/2.0}
    if(!legends.isEmpty()){
        if(tight){left=min(left,lx);right=max(right,-lx);bottom=ly+legendHeight}
        else{right=lx+20.0+legendWidth;top=min(top,ly);bottom=max(bottom,legendHeight/2.0)}
    }
    let legend=StringBuilder()
    for(i in 0..legends.size){
        let y=ly+Float64(i)*26.0+13.0;let label=legends[i];let color=nineColor(i)
        legend.append("<g class=\"mermaid4cj-legend-item\" data-id=\""+nineEsc(m.curves[i].name)+"\">"+
            nineBox(lx,y-6.0,12.0,12.0," rx=\"2\" fill=\""+color+"\" fill-opacity=\"0.4\" stroke=\""+color+"\"")+
            label.paint(lx+20.0+label.width/2.0,y)+"</g>")
    }
    let available=t.options.availableWidth ?? 0.0
    let title=t.text(m.title,size,if(available>0.0){max(80.0,available-16.0)}else{4000.0},bold:true)
    let th=if(title.height>0.0){title.height+8.0}else{0.0}
    let bw=max(right-left,title.width);let w=ceil(bw+16.0);let h=ceil(bottom-top+th+16.0)
    let content=StringBuilder()
    content.append(title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+
        "<g transform=\"translate("+archPt(8.0+(bw-(right-left))/2.0-left,8.0+th-top)+")\">")
    if(grid.size > 0){content.append("<g class=\"mermaid4cj-graticule\" fill=\"none\" stroke=\"var(--_a)\">"+grid.toString()+"</g>")}
    if(axes.size > 0){content.append("<path class=\"mermaid4cj-axes\" d=\""+axes.toString()+"\" fill=\"none\" stroke=\"var(--_b)\"/>")}
    if(shapes.size > 0){content.append("<g class=\"mermaid4cj-curves\" fill-opacity=\"0.2\" stroke-width=\"1.5\" stroke-linejoin=\"round\">"+shapes.toString()+"</g>")}
    for((name,body) in [("axis-labels",labels),("legend",legend)] where body.size > 0){
        content.append("<g class=\"mermaid4cj-"+name+"\" font-size=\""+chartNum(small)+"\">"+body.toString()+"</g>")
    }
    content.append("</g>")
    return NineDrawing(w,h,content.toString())
}
internal func prepareRadar(c:MermaidSourceContext):MermaidPreparedRender {
    let kind=DiagramKind.Radar
    try{
        let m=radarModel(c)
        return MermaidPreparedRender(kind,c.body.size,{o=>
            let t=ChartTools(o,kind,"radar")
            let natural=radarOption(t,"width",320.0,1.0,4000.0)
            let height=radarOption(t,"height",320.0,1.0,4000.0)
            let available=o.availableWidth ?? 0.0
            var width=natural
            var d=radarDraw(m,t,width,height,false)
            if(available>0.0 && d.width>available){
                d=radarDraw(m,t,width,height,true)
                for(_ in 0..3){
                    if(d.width<=available || width<=min(160.0,natural)){break}
                    width=max(min(160.0,natural),width-(d.width-available))
                    d=radarDraw(m,t,width,height*width/natural,true)
                }
            }
            MermaidRenderResult(familySvgDocument(o,kind,"radar",d.width,d.height,d.content),kind:kind)
        })
    }catch(e:Exception){return chartFailed(c,kind,e.message)}
}
