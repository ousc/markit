package mermaid4cj

import mermaid4cj.layout.*
import std.collection.{ArrayList,HashMap}
import std.math.{abs,sqrt,floor}

internal class RelationEdgeEnd {
    RelationEdgeEnd(let points:Array<GraphPoint>,let at:Int64,let toward:Float64){}
}

internal func relationEdgeEnds(layout:GraphLayoutResult, edges:Array<GraphEdge>, skip:(Int64)->Bool):HashMap<Int64,ArrayList<RelationEdgeEnd>> {
    let sides=HashMap<Int64,ArrayList<RelationEdgeEnd>>()
    for(i in 0..edges.size){
        let points=layout.routes[i].points
        if(points.size<2 || edges[i].source==edges[i].target){continue}
        for((node,at,next) in [(edges[i].source,0,1),(edges[i].target,points.size-1,points.size-2)]){
            if(skip(node)){continue}
            let box=layout.nodes[node]
            let dx=points[at].x-box.x-box.width/2.0
            let dy=points[at].y-box.y-box.height/2.0
            let side=if(abs(abs(dy)-box.height/2.0)<0.5){if(dy<0.0){0}else{2}}
                else if(abs(abs(dx)-box.width/2.0)<0.5){if(dx<0.0){3}else{1}}else{-1}
            if(side<0){continue}
            let key=node*4+side
            if(!sides.contains(key)){sides[key]=ArrayList<RelationEdgeEnd>()}
            let toward=if(side%2==1){points[next].y}else{points[next].x}
            sides[key].add(RelationEdgeEnd(points,at,toward))
        }
    }
    return sides
}

internal func attachUsecasePorts(layout:GraphLayoutResult, edges:Array<GraphEdge>, order:Array<RelEntity>):Unit {
    let sides=relationEdgeEnds(layout,edges,{node=>order[node].kind=="boundary"})
    for((key,ends) in sides){
        let node=key/4;let side=key%4;let vertical=side%2==1
        let box=layout.nodes[node];let actor=order[node].kind=="actor";let oval=order[node].kind=="ellipse"
        let span=if(vertical){box.height}else{box.width}
        let breadth=if(actor){if(vertical){30.0}else{24.0}}else if(oval){span*0.6}else{span-16.0}
        let step=if(ends.size>1){min(14.0,breadth/Float64(ends.size-1))}else{0.0}
        let sorted=ends.toArray()
        for(i in 1..sorted.size){
            let e=sorted[i];var j=i
            while(j>0 && sorted[j-1].toward>e.toward){sorted[j]=sorted[j-1];j--}
            sorted[j]=e
        }
        for(i in 0..sorted.size){
            let along=(Float64(i)-Float64(sorted.size-1)/2.0)*step
            var reach=(if(vertical){box.width}else{box.height})/2.0
            var middle=0.0
            if(actor && vertical){reach=23.0;middle=(60.0-box.height)/2.0}
            else if(actor){reach+=2.0}
            else if(oval){let f=along/(span/2.0);reach*=sqrt(max(1.0-f*f,0.0))}
            let sign=if(side==1 || side==2){1.0}else{-1.0}
            let cx=box.x+box.width/2.0;let cy=box.y+box.height/2.0
            sorted[i].points[sorted[i].at]=if(vertical){GraphPoint(cx+sign*reach,cy+middle+along)}else{GraphPoint(cx+along,cy+sign*reach)}
        }
    }
}

// Keep the straight section through an edge label when moving an endpoint to its actor figure.
internal func usecaseLabelRoute(route:GraphRoute,edge:GraphEdge,horizontal:Bool):Array<GraphPoint>{
    let points=route.points
    if(points.size!=2 || edge.labelWidth<=0.0 || route.labelCenter.isNone()){return points}
    let c=route.labelCenter.getOrThrow()
    let sign=if((if(horizontal){points[1].x-points[0].x}else{points[1].y-points[0].y})<0.0){-1.0}else{1.0}
    let a=if(horizontal){GraphPoint(c.x-sign*edge.labelWidth/2.0,c.y)}else{GraphPoint(c.x,c.y-sign*edge.labelHeight/2.0)}
    let b=if(horizontal){GraphPoint(c.x+sign*edge.labelWidth/2.0,c.y)}else{GraphPoint(c.x,c.y+sign*edge.labelHeight/2.0)}
    let out=ArrayList<GraphPoint>();out.add(points[0])
    if(points[0].x!=a.x && points[0].y!=a.y){out.add(a)}
    if(points[1].x!=b.x && points[1].y!=b.y){out.add(b)}
    out.add(points[1]);return out.toArray()
}
internal class UsecaseCrossings{
    let rows=HashMap<Int64,ArrayList<Float64>>()
    UsecaseCrossings(let routes:Array<GraphRoute>){
        for(route in routes){for(p in route.points){
            let row=Int64(floor(p.y+0.5))
            if(!rows.contains(row)){rows[row]=ArrayList<Float64>()}
            rows[row].add(p.x)
        }}
    }
    func titleX(box:GraphNodeBox,width:Float64):Float64{
        let center=box.x+box.width/2.0
        let hits=rows.get(Int64(floor(box.y+0.5)))
        if(width==0.0){return center}
        let left=box.x+6.0;let right=box.x+box.width-6.0
        let cuts=ArrayList<Float64>()
        if(let Some(points) <- hits){for(x in points where x>left && x<right){cuts.add(x)}}
        // The native router can collapse a straight section across a compound border.
        // Recover its explicit port so that the title sees the same crossing.
        for(route in routes){for(i in 1..route.points.size){
            let a=route.points[i-1];let b=route.points[i]
            if(a.x==b.x && a.x>left && a.x<right && box.y>min(a.y,b.y) && box.y<max(a.y,b.y)){cuts.add(a.x)}
        }}
        if(cuts.isEmpty()){return center}
        let sorted=cuts.toArray()
        for(i in 1..sorted.size){var j=i;let x=sorted[i];while(j>0 && sorted[j-1]>x){sorted[j]=sorted[j-1];j--};sorted[j]=x}
        let half=width/2.0+6.0
        var from=left;var best=center;var offset=Float64.Inf;var widest=0.0
        for(i in 0..=sorted.size){
            let cut=if(i==sorted.size){right}else{sorted[i]}
            if(cut-from>=2.0*half){
                let x=min(max(center,from+half),cut-half)
                if(abs(x-center)<offset){offset=abs(x-center);best=x}
            }else if(offset==Float64.Inf && cut-from>widest){widest=cut-from;best=(cut+from)/2.0}
            from=cut
        }
        return best
    }
}


// Parallel edges carry distinct half-rank dummies even when both ends attach to the same side.
internal class UsecaseParallelTracks {
    let groups=HashMap<Int64,ArrayList<Int64>>()
    let paths=HashMap<Int64,Array<GraphPoint>>()
    UsecaseParallelTracks(edges:Array<GraphEdge>,layout:GraphLayoutResult,horizontal:Bool){
        for(i in 0..edges.size){
            let e=edges[i];let key=e.source*layout.nodes.size+e.target
            if(!groups.contains(key)){groups[key]=ArrayList<Int64>()}
            groups[key].add(i)
        }
        for((_,items) in groups where items.size>1){
            let edge=edges[items[0]]
            let a=layout.nodes[edge.source];let b=layout.nodes[edge.target]
            let ax=a.x+a.width/2.0;let ay=a.y+a.height/2.0
            let bx=b.x+b.width/2.0;let by=b.y+b.height/2.0
            if(items.iterator().any({i=>edges[i].labelWidth>0.0 || layout.routes[i].points.size!=2})){continue}
            let across=if(horizontal){(ay+by)/2.0}else{(ax+bx)/2.0}
            let sign=if((if(horizontal){bx-ax}else{by-ay})<0.0){-1.0}else{1.0}
            let along=if(horizontal){(ax+sign*a.width/2.0+bx-sign*b.width/2.0)/2.0}else{(ay+sign*a.height/2.0+by-sign*b.height/2.0)/2.0}
            for(j in 0..items.size){
                let cross=across+(Float64(j)-Float64(items.size-1)/2.0)*16.0
                let original=layout.routes[items[j]].points
                let mid=if(horizontal){GraphPoint(along,cross)}else{GraphPoint(cross,along)}
                paths[items[j]]=[original[0],mid,original[1]]
            }
        }
    }
}

// In a two-item outer rank, the group's fixed port determines its neighbour's
// cross-axis position. A centred compound rectangle can have an off-centre port.
internal func usecaseAlignOuterPort(nodes:Array<GraphNode>,edges:Array<GraphEdge>,layout:GraphLayoutResult,horizontal:Bool):Unit{
    let roots=ArrayList<Int64>()
    for(i in 0..nodes.size where nodes[i].parent.isNone()){roots.add(i)}
    if(roots.size<2 || edges.size!=1){return}
    let chosen:Int64=0;let source=edges[0].source;let target=edges[0].target
    if(nodes[source].parent.isNone()==nodes[target].parent.isNone()){return}
    let outside=if(nodes[source].parent.isNone()){source}else{target}
    let leaf=if(outside==source){target}else{source}
    let shell=nodes[leaf].parent.getOrThrow()
    if(roots.iterator().any({i=>nodes[i].container && i!=shell})){return}
    let peers=ArrayList<Int64>()
    for(i in 0..nodes.size where nodes[i].parent==Some(shell)){peers.add(i)}
    let original=layout.nodes[leaf]
    // The entry dummy visits its child before isolated nodes on the first
    // occupied rank. Keep the old measured gaps when moving it ahead of them.
    let axis={b:GraphNodeBox=>if(horizontal){b.y}else{b.x}}
    let along={b:GraphNodeBox=>if(horizontal){b.x+b.width/2.0}else{b.y+b.height/2.0}}
    let shift={b:GraphNodeBox,d:Float64=>GraphNodeBox(if(horizontal){b.x}else{b.x+d},if(horizontal){b.y+d}else{b.y},b.width,b.height)}
    if(peers.size>1 && outside==source && peers.iterator().all({i=>abs(along(layout.nodes[i])-along(original))<0.01})){
        var first=axis(original);var precedingEnd= -Float64.Inf
        for(i in peers){
            let box=layout.nodes[i];let pos=axis(box)
            first=min(first,pos)
            if(pos<axis(original)){precedingEnd=max(precedingEnd,pos+(if(horizontal){box.height}else{box.width}))}
        }
        if(first<axis(original)){
            let delta=first-axis(original)
            let distance=(if(horizontal){original.height}else{original.width})+axis(original)-precedingEnd
            for(i in peers where axis(layout.nodes[i])<axis(original)){layout.nodes[i]=shift(layout.nodes[i],distance)}
            layout.nodes[leaf]=shift(original,delta)
            let pts=layout.routes[0].points
            for(i in 1..pts.size){
                let p=pts[i];pts[i]=if(horizontal){GraphPoint(p.x,p.y+delta)}else{GraphPoint(p.x+delta,p.y)}
            }
        }
    }
    let edge=edges[chosen]
    let start=edge.source==outside
    let pts=layout.routes[chosen].points
    if(pts.size<2){return}
    let frame=layout.nodes[shell]
    let near=if(horizontal){frame.x}else{frame.y}
    let far=near+(if(horizontal){frame.width}else{frame.height})
    var cross:?Float64=None
    for(p in pts){
        let along=if(horizontal){p.x}else{p.y}
        if(abs(along-near)<0.01 || abs(along-far)<0.01){cross=if(horizontal){p.y}else{p.x};break}
    }
    let peer=layout.nodes[if(start){edge.target}else{edge.source}]
    let pos=cross ?? (if(horizontal){peer.y+peer.height/2.0}else{peer.x+peer.width/2.0})
    let box=layout.nodes[outside]
    let old=if(horizontal){box.y+box.height/2.0}else{box.x+box.width/2.0}
    let delta=pos-old
    let x=if(horizontal){box.x}else{box.x+delta}
    let y=if(horizontal){box.y+delta}else{box.y}
    if(x<0.0 || y<0.0 || x+box.width>layout.bounds.width+0.01 || y+box.height>layout.bounds.height+0.01){return}
    for(i in roots where i!=shell){layout.nodes[i]=shift(layout.nodes[i],delta)}
    let at=if(start){0}else{pts.size-1}
    let point=pts[at]
    pts[at]=if(horizontal){GraphPoint(point.x,point.y+delta)}else{GraphPoint(point.x+delta,point.y)}
}

// A group dummy lies on the inner edge of its padding. Preserve this waypoint
// when fan-out on the node outline moves the end away from the dummy's level.
internal func usecaseBorderRoute(points:Array<GraphPoint>,edge:GraphEdge,nodes:Array<GraphNode>,layout:GraphLayoutResult,horizontal:Bool):Array<GraphPoint>{
    if(points.size<3 || nodes[edge.source].parent==nodes[edge.target].parent){return points}
    let out=ArrayList<GraphPoint>()
    for(i in 0..points.size){
        let p=points[i]
        let first=i==0;let last=i==points.size-2
        out.add(p)
        if(!first && !last){continue}
        let parent=nodes[if(first){edge.source}else{edge.target}].parent
        if(parent.isNone()){continue}
        let near=if(first){points[1]}else{points[i]}
        let end=if(first){points[0]}else{points[i+1]}
        let frame=layout.nodes[parent.getOrThrow()]
        if(horizontal && near.y!=end.y){
            if(abs(near.x-frame.x)<0.01 && end.x>near.x+20.0){out.add(GraphPoint(near.x+20.0,near.y))}
            else if(abs(near.x-frame.x-frame.width)<0.01 && end.x<near.x-20.0){out.add(GraphPoint(near.x-20.0,near.y))}
        }else if(!horizontal && near.x!=end.x){
            let top=nodes[parent.getOrThrow()].padding+nodes[parent.getOrThrow()].headerHeight
            if(abs(near.y-frame.y)<0.01 && end.y>near.y+top){out.add(GraphPoint(near.x,near.y+top))}
            else if(abs(near.y-frame.y-frame.height)<0.01 && end.y<near.y-20.0){out.add(GraphPoint(near.x,near.y-20.0))}
        }
    }
    return out.toArray()
}


// A dummy adjacent to a label runs through the middle half of the label band.
// The labelled edge itself uses both faces of that band.
internal class UsecaseLabelBands{
    let bands=ArrayList<(Float64,Float64)>()
    UsecaseLabelBands(edges:Array<GraphEdge>,layout:GraphLayoutResult,horizontal:Bool){
        for(i in 0..edges.size where edges[i].labelWidth>0.0){
            if(let Some(c) <- layout.routes[i].labelCenter){
                bands.add((if(horizontal){c.x}else{c.y},if(horizontal){edges[i].labelWidth}else{edges[i].labelHeight}))
            }
        }
    }
    func route(points:Array<GraphPoint>,edge:GraphEdge,layout:GraphLayoutResult,route:GraphRoute,horizontal:Bool,same:Bool,spacing:Float64):Array<GraphPoint>{
        if(points.size<2){return points}
        let a=points[0];let b=points[points.size-1]
        let first=if(horizontal){a.x}else{a.y};let last=if(horizontal){b.x}else{b.y}
        let sign=if(last>=first){1.0}else{-1.0}
        if(edge.labelWidth>0.0 && same && route.labelCenter.isSome()){
            let ab=layout.nodes[edge.source];let bb=layout.nodes[edge.target]
            let gap=if(horizontal){max(ab.x,bb.x)-min(ab.x+ab.width,bb.x+bb.width)}else{max(ab.y,bb.y)-min(ab.y+ab.height,bb.y+bb.height)}
            let width=if(horizontal){edge.labelWidth}else{edge.labelHeight}
            if(abs(gap-width-spacing)<0.01){
                let c=route.labelCenter.getOrThrow()
                let p=if(horizontal){GraphPoint(c.x-sign*width/2.0,c.y)}else{GraphPoint(c.x,c.y-sign*width/2.0)}
                let q=if(horizontal){GraphPoint(c.x+sign*width/2.0,c.y)}else{GraphPoint(c.x,c.y+sign*width/2.0)}
                return [a,p,q,b]
            }
        }
        if(edge.labelWidth>0.0 || points.size<3){return points}
        return Array<GraphPoint>(points.size,{i=>
            let p=points[i];var v=if(horizontal){p.x}else{p.y}
            if(i>0 && i<points.size-1){
                for((center,width) in bands where abs(abs(v-center)-width/2.0)<0.01){
                    v=center+(v-center)/2.0;break
                }
            }
            if(horizontal){GraphPoint(v,p.y)}else{GraphPoint(p.x,v)}
        })
    }
}

// The two directions crossing between independent groups share one half-rank.
// Its labelled dummy occupies the measured width and the bare dummy has zero width.
internal func usecasePairedGroupBands(nodes:Array<GraphNode>,edges:Array<GraphEdge>,layout:GraphLayoutResult,horizontal:Bool):Unit{
    let bundles=HashMap<Int64,ArrayList<Int64>>()
    for(i in 0..edges.size){
        let e=edges[i];let a=nodes[e.source].parent;let b=nodes[e.target].parent
        if(a.isNone() || b.isNone() || a==b){continue}
        let key=min(e.source,e.target)*nodes.size+max(e.source,e.target)
        if(!bundles.contains(key)){bundles[key]=ArrayList<Int64>()}
        bundles[key].add(i)
    }
    for((_,items) in bundles where items.size==2){
        let i=items[0];let j=items[1]
        if(edges[i].source!=edges[j].target || (edges[i].labelWidth>0.0)==(edges[j].labelWidth>0.0)){continue}
        let lab=if(edges[i].labelWidth>0.0){i}else{j}
        if(layout.routes[lab].labelCenter.isNone()){continue}
        let center=layout.routes[lab].labelCenter.getOrThrow()
        let level={p:GraphPoint=>if(horizontal){p.x}else{p.y}}
        let cross={p:GraphPoint=>if(horizontal){p.y}else{p.x}}
        let mark={along:Float64,across:Float64=>if(horizontal){GraphPoint(along,across)}else{GraphPoint(across,along)}}
        let gates=ArrayList<(Int64,Int64)>()
        var middle=0.0
        for(k in items){
            let r=layout.routes[k].points
            let e=edges[k];let src=layout.nodes[nodes[e.source].parent.getOrThrow()]
            let dst=layout.nodes[nodes[e.target].parent.getOrThrow()]
            let sign=if(level(r[r.size-1])>=level(r[0])){1.0}else{-1.0}
            let exit=if(horizontal){if(sign>0.0){src.x+src.width}else{src.x}}else{if(sign>0.0){src.y+src.height}else{src.y}}
            let enter=if(horizontal){if(sign>0.0){dst.x}else{dst.x+dst.width}}else{if(sign>0.0){dst.y}else{dst.y+dst.height}}
            var first:Int64 = -1;var last:Int64 = -1
            for(t in 0..r.size){if(abs(level(r[t])-exit)<0.01){first=t};if(abs(level(r[t])-enter)<0.01){last=t}}
            if(first<0 || last<=first){break}
            gates.add((first,last));middle+=(cross(r[first])+cross(r[last]))/4.0
        }
        if(gates.size!=2){continue}
        let width=if(horizontal){edges[lab].labelWidth}else{edges[lab].labelHeight}
        let pitch=16.0+(if(horizontal){edges[lab].labelHeight}else{edges[lab].labelWidth})/2.0
        let labelOffset=if(cross(center)>=middle){pitch/2.0}else{-pitch/2.0}
        for(t in 0..2){
            let k=items[t];let (first,last)=gates[t];let route=layout.routes[k];let r=route.points
            let span=if(k==lab){width/2.0}else{width/4.0}
            let sign=if(level(r[last])>=level(r[first])){1.0}else{-1.0}
            let lane=middle+(if(k==lab){labelOffset}else{-labelOffset})
            let out=ArrayList<GraphPoint>()
            for(v in 0..=first){out.add(r[v])}
            out.add(mark(level(center)-sign*span,lane));out.add(mark(level(center)+sign*span,lane))
            for(v in last..r.size){out.add(r[v])}
            layout.routes[k]=GraphRoute(out.toArray(),labelCenter:if(k==lab){Some(mark(level(center),lane))}else{None},feedback:route.feedback)
        }
    }
}

// With no half-ranks, the layered solver emits a direct segment between two
// neighbouring ranks. Compound-border routes continue to use their port points.
internal class UsecaseDirectRanks{
    let split=HashMap<Int64,Bool>()
    UsecaseDirectRanks(nodes:Array<GraphNode>,edges:Array<GraphEdge>){
        let pairs=HashMap<Int64,Bool>()
        for(e in edges){
            let a=nodes[e.source].parent;let b=nodes[e.target].parent
            let scope=if(a==b){a ?? nodes.size}else{nodes.size}
            let u=if(a==b){e.source}else{a ?? e.source}
            let v=if(a==b){e.target}else{b ?? e.target}
            let key=min(u,v)*nodes.size+max(u,v)
            if(e.labelWidth>0.0 || pairs.contains(key)){split[scope]=true}
            pairs[key]=true
        }
    }
    func route(p:Array<GraphPoint>,e:GraphEdge,nodes:Array<GraphNode>,g:GraphLayoutResult):Array<GraphPoint>{
        if(p.size<=2 || nodes[e.source].parent!=nodes[e.target].parent || split.contains(nodes[e.source].parent ?? nodes.size)){return p}
        if(g.ranks.size!=nodes.size || abs(g.ranks[e.source]-g.ranks[e.target])!=1){return p}
        return [p[0],p[p.size-1]]
    }
}

// For an outside fork, fixed ports move the two sinks away from their shell
// centres. The single source is centred between the two actual sink ports.
internal func usecaseAlignOuterFork(nodes:Array<GraphNode>,edges:Array<GraphEdge>,layout:GraphLayoutResult,horizontal:Bool):Unit{
    let ends=HashMap<Int64,ArrayList<Int64>>()
    let incoming=HashMap<Int64,Bool>()
    for(i in 0..edges.size){
        let e=edges[i]
        if(nodes[e.source].parent.isSome() || nodes[e.source].container){continue}
        if(!ends.contains(e.source)){ends[e.source]=ArrayList<Int64>()};ends[e.source].add(i)
        incoming[e.target]=true
    }
    for((source,items) in ends where items.size==2 && !incoming.contains(source)){
        let a=edges[items[0]].target;let b=edges[items[1]].target
        if(nodes[a].parent.isNone()==nodes[b].parent.isNone()){continue}
        let box=layout.nodes[source]
        if(nodes.size!=layout.ranks.size){continue}
        var alone=true
        for(i in 0..nodes.size where i!=source && nodes[i].parent.isNone() && layout.ranks[i]==layout.ranks[source]){alone=false;break}
        if(!alone){continue}
        var sum=0.0
        for(i in items){
            let target=edges[i].target;let dest=layout.nodes[target]
            sum+=if(horizontal){dest.y+dest.height/2.0}else{dest.x+dest.width/2.0}
        }
        let delta=sum/2.0-(if(horizontal){box.y+box.height/2.0}else{box.x+box.width/2.0})
        let x=if(horizontal){box.x}else{box.x+delta};let y=if(horizontal){box.y+delta}else{box.y}
        if(x<0.0 || y<0.0 || x+box.width>layout.bounds.width+0.01 || y+box.height>layout.bounds.height+0.01){continue}
        layout.nodes[source]=GraphNodeBox(x,y,box.width,box.height)
        for(i in items){let pts=layout.routes[i].points;let p=pts[0];pts[0]=if(horizontal){GraphPoint(p.x,p.y+delta)}else{GraphPoint(p.x+delta,p.y)}}
    }
}
