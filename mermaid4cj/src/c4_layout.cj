// Nested C4 row packing and label measurement, ported from the renderer c4/layout.ts.
package mermaid4cj

import std.collection.{ArrayList,HashMap}
import std.math.floor

internal class C4Box {
    C4Box(let item:C4Item) {}
    var x=0.0;var y=0.0;var w=0.0;var h=0.0;var form="rect";var head=0.0;var headW=0.0;var headX=16.0
    var textH=0.0;var kidsTop=0.0;var depth:Int64=0
    let labels=ArrayList<ChartText>();let kids=ArrayList<C4Box>();let nodes=ArrayList<C4Box>()
}
private func c4Form(node:C4Item):String {
    let forms=ArrayList<String>();forms.add(node.get("shape"));forms.add(node.get("sprite"))
    for (s in node.get("tags").split(",")) {forms.add(s.trimAscii())}
    for (s in forms) {
        match (s.toAsciiLower()) {
            case "person" => return "person"
            case "box" | "rounded" | "component" => return "rect"
            case "cylinder" | "database" | "db" => return "cyl"
            case "queue" | "pipe" => return "h-cyl"
            case _ => ()
        }
    }
    return if (node.kind.endsWith("person")) {"person"} else if (node.kind.endsWith("_db")) {"cyl"}
        else if (node.kind.endsWith("_queue")) {"h-cyl"} else {"rect"}
}
private func c4RowLayout(boxes:ArrayList<C4Box>,perRow:Int64,gapX:Float64,gapY:Float64,stretch:Bool): (Float64,Float64) {
    var width=0.0;var y=0.0;var i:Int64=0
    while (i<boxes.size) {
        let to=i+min(perRow,boxes.size-i);var x=0.0;var rowH=0.0
        for (j in i..to) {rowH=max(rowH,boxes[j].h)}
        for (j in i..to) {let b=boxes[j];b.x=x;b.y=y;if (stretch) {b.h=rowH};x+=b.w+gapX}
        width=max(width,x-gapX);y+=rowH+gapY;i=to
    }
    return (width,if (boxes.isEmpty()) {0.0} else {y-gapY})
}
internal class C4Layout {
    let order=ArrayList<C4Box>()
    let boxes=HashMap<String,C4Box>()
    C4Layout(m:C4Model,t:ChartTools,size:Float64,small:Float64,room:Float64,gap:Float64) {
        let tight=room>0.0;let pad=if (tight) {12.0} else {28.0}
        let groups=Array<C4Box>(m.groups.size,{i=> C4Box(m.groups[i])})
        for (i in 0..groups.size) {
            let b=groups[i];let it=b.item
            if (it.parent>=0) {
                let wrap=if (tight) {max(80.0,room-144.0)} else {4000.0}
                b.labels.add(t.text(it.get("label"),size,wrap,bold:true))
                let kind=it.get("type");b.labels.add(t.text(if (kind.isEmpty()) {""} else {"["+kind+"]"},small,wrap))
                b.labels.add(t.text(it.get("descr"),small,wrap))
                groups[it.parent].kids.add(b)
            }
            for (v in b.labels) {b.head+=v.height;b.headW=max(b.headW,v.width)}
            b.head=if (b.head>0.0) {b.head+36.0} else {pad}
        }
        order.add(groups[0]);var k:Int64=0
        while (k<order.size) {let b=order[k];k++;for (v in b.kids) {v.depth=b.depth+1;order.add(v)}}
        for (node in m.nodes) {
            let group=groups[node.parent];let width=if (tight) {max(100.0,min(216.0,room-2.0*Float64(group.depth)*pad-32.0))} else {216.0}
            let b=C4Box(node);group.nodes.add(b);b.form=c4Form(node)
            let capW=if (b.form=="h-cyl") {36.0} else {0.0};let capH=if (b.form=="person") {26.0} else if (b.form=="cyl") {24.0} else {0.0}
            let inner=width-28.0-capW
            b.labels.add(t.text("«"+node.kind.replace("_"," ")+"»",small-1.0,inner))
            b.labels.add(t.text(node.get("label"),size,inner,bold:true))
            let tech=node.get("techn");b.labels.add(t.text(if (tech.isEmpty()) {""} else {"["+tech+"]"},small,inner))
            b.labels.add(t.text(node.get("descr"),small,inner)); b.w=width
            for (v in b.labels) {b.textH+=v.height;b.w=max(b.w,v.width+28.0+capW)}
            if (b.labels[3].height>0.0) {b.textH+=4.0};b.h=max(64.0,b.textH+24.0+capH)
        }
        let count={items:ArrayList<C4Box>,limit:Int64,spacing:Float64 =>
            var widest=1.0;for (b in items) {widest=max(widest,b.w)}
            if (tight) {max(1,min(limit,Int64(floor((room+spacing-2.0*pad)/(widest+spacing)))))} else {limit}
        }
        k=order.size
        while (k>0) {
            k--;let b=order[k];let gx=if (tight) {gap} else {120.0}
            let (nw,nh)=c4RowLayout(b.nodes,count(b.nodes,m.perRow,gx),gx,88.0,true)
            let (gw,gh)=c4RowLayout(b.kids,count(b.kids,m.perGroup,48.0),48.0,48.0,false)
            let between=if (nh>0.0 && gh>0.0) {48.0} else {0.0};let frame=if (k==0) {0.0} else {pad}
            b.kidsTop=nh+between;b.w=max(max(nw,gw),b.headW+32.0-2.0*frame)+2.0*frame
            b.h=(if (frame>0.0) {b.head} else {0.0})+nh+between+gh+frame
        }
        for (i in 0..order.size) {
            let g=order[i];let left=g.x+(if (i==0) {0.0} else {pad});let top=g.y+(if (i==0) {0.0} else {g.head})
            for (b in g.nodes) {b.x+=left;b.y+=top;boxes[b.item.alias]=b}
            for (b in g.kids) {b.x+=left;b.y+=top+g.kidsTop}
            if (i!=0 && !m.nodeIndex.contains(g.item.alias)) {boxes[g.item.alias]=g}
        }
    }
}
