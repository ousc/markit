package mermaid4cj

import mermaid4cj.layout.*
import std.collection.{ArrayList,HashMap}
import std.math.abs
import std.sort.sort

// In a fan with a single label, the label occupies its target's column. The
// unlabeled branches pass through that rank on-line and need no bend points.
internal func agentLabeledFan(layout:GraphLayoutResult,edges:Array<GraphEdge>,spacing:Float64):?GraphLayoutResult{
    if(edges.size<2 || layout.nodes.size!=edges.size+1){return None}
    let source=edges[0].source;var label= -1;let seen=HashMap<Int64,Bool>()
    let root=layout.nodes[source];let bottom=root.y+root.height
    var tallest=0.0
    for(i in 0..edges.size){
        let e=edges[i]
        if(e.source!=source || e.target==source || seen.contains(e.target) || layout.nodes[e.target].y<bottom){return None}
        seen[e.target]=true;tallest=max(tallest,layout.nodes[e.target].height)
        if(e.labelHeight>0.0){if(label>=0){return None};label=i}
    }
    if(label<0){return None}
    let nodes=Array<GraphNodeBox>(layout.nodes.size,{i=>layout.nodes[i]})
    let routes=Array<GraphRoute>(edges.size,{i=>layout.routes[i]})
    let lab=edges[label];let target=nodes[lab.target];let lx=target.x+target.width/2.0
    let start=GraphPoint(root.x+root.width/2.0,bottom)
    let top=bottom+max(spacing/2.0,min(spacing*1.5,abs(lx-start.x)*0.125))
    let next=top+lab.labelHeight+spacing/2.0
    for(i in 0..edges.size){
        let t=edges[i].target;let b=nodes[t];let y=next+(tallest-b.height)/2.0
        nodes[t]=GraphNodeBox(b.x,y,b.width,b.height)
        let tip=GraphPoint(b.x+b.width/2.0,y)
        routes[i]=if(i==label){
            GraphRoute([start,GraphPoint(lx,top),tip],labelCenter:GraphPoint(lx,top+lab.labelHeight/2.0))
        }else{GraphRoute([start,tip])}
    }
    return Some(GraphLayoutResult(nodes,routes,GraphNodeBox(0.0,0.0,layout.bounds.width,next+tallest)))
}

internal func agentTouchesFill(points:Array<GraphPoint>,box:GraphNodeBox):Bool{
    for(i in 1..points.size){
        let a=points[i-1];let b=points[i];var lo=0.0;var hi=1.0
        for((v,d,start,end) in [(a.x,b.x-a.x,box.x+0.5,box.x+box.width-0.5),(a.y,b.y-a.y,box.y+0.5,box.y+box.height-0.5)]){
            if(d==0.0){if(v<start || v>end){hi= -1.0;break}}
            else{let p=(start-v)/d;let q=(end-v)/d;lo=max(lo,min(p,q));hi=min(hi,max(p,q))}
        }
        if(lo<=hi){return true}
    }
    return false
}

// A group with several incoming edges lays out its virtual entry ports in
// outside-peer order. Each route crosses the header before bending to its leaf.
internal func agentEntryPorts(layout:GraphLayoutResult,nodes:Array<GraphNode>,edges:Array<GraphEdge>):GraphLayoutResult{
    let banks=HashMap<Int64,ArrayList<Int64>>()
    for(i in 0..edges.size){
        let e=edges[i]
        if(nodes[e.source].parent.isSome() || nodes[e.target].parent.isNone() || e.labelWidth>0.0){continue}
        let g=nodes[e.target].parent.getOrThrow()
        if(nodes[g].parent.isSome() || layout.nodes[e.source].y+layout.nodes[e.source].height>layout.nodes[g].y){continue}
        if(!banks.contains(e.target)){banks[e.target]=ArrayList<Int64>()}
        banks[e.target].add(i)
    }
    let routes=Array<GraphRoute>(layout.routes.size,{i=>layout.routes[i]})
    var changed=false
    for((child,bank) in banks where bank.size>1){
        let frameIndex=nodes[child].parent.getOrThrow();let frame=layout.nodes[frameIndex]
        let target=layout.nodes[child];let tx=target.x+target.width/2.0
        let header=nodes[frameIndex].padding+nodes[frameIndex].headerHeight
        sort(bank,lessThan:{i,j=>let a=layout.nodes[edges[i].source];let b=layout.nodes[edges[j].source];a.x+a.width/2.0<b.x+b.width/2.0},stable:true)
        for(k in 0..bank.size){
            let i=bank[k];let e=edges[i];let source=layout.nodes[e.source];let old=routes[i].points
            if(old.size<2){continue}
            let start=GraphPoint(source.x+source.width/2.0,source.y+source.height)
            let points=ArrayList<GraphPoint>();points.add(start)
            for(j in 0..nodes.size where j!=e.source && nodes[j].parent.isNone() && !nodes[j].container){
                let b=layout.nodes[j]
                if(b.y<start.y || b.y+b.height>frame.y){continue}
                for(p in 1..old.size){
                    let a=old[p-1];let z=old[p]
                    if(abs(a.x-z.x)<0.01 && a.y<=b.y && z.y>=b.y+b.height && (a.x<b.x || a.x>b.x+b.width)){
                        points.add(GraphPoint(a.x,b.y));points.add(GraphPoint(a.x,b.y+b.height));break
                    }
                }
            }
            let port=tx+(Float64(k)-Float64(bank.size-1)/2.0)*16.0
            points.add(GraphPoint(port,frame.y));points.add(GraphPoint(port,frame.y+header));points.add(GraphPoint(tx,target.y))
            routes[i]=GraphRoute(points.toArray());changed=true
        }
    }
    if(!changed){return layout}
    var width=0.0;var height=0.0
    for(b in layout.nodes){width=max(width,b.x+b.width);height=max(height,b.y+b.height)}
    for(i in 0..routes.size){
        for(p in routes[i].points){width=max(width,p.x);height=max(height,p.y)}
        if(let Some(c)<-routes[i].labelCenter){width=max(width,c.x+edges[i].labelWidth/2.0);height=max(height,c.y+edges[i].labelHeight/2.0)}
    }
    return GraphLayoutResult(layout.nodes,routes,GraphNodeBox(0.0,0.0,width,height))
}

// A labeled edge inserts a half-rank on either side of its label. the renderer’s
// layered layout widens each gap when the curve across it would be too flat.
internal func agentLabelGaps(layout:GraphLayoutResult,edges:Array<GraphEdge>,horizontal:Bool,spacing:Float64):GraphLayoutResult{
    let cuts=HashMap<Float64,Float64>()
    let along={p:GraphPoint=>if(horizontal){p.x}else{p.y}}
    let across={p:GraphPoint=>if(horizontal){p.y}else{p.x}}
    for(i in 0..edges.size where edges[i].labelHeight>0.0){
        let e=edges[i]
        if(let Some(c)<-layout.routes[i].labelCenter){
            let labelHalf=(if(horizontal){e.labelWidth}else{e.labelHeight})/2.0
            for(j in [e.source,e.target]){
                let b=layout.nodes[j]
                let n=GraphPoint(b.x+b.width/2.0,b.y+b.height/2.0)
                let nodeHalf=(if(horizontal){b.width}else{b.height})/2.0
                let gap=abs(along(n)-along(c))-nodeHalf-labelHalf
                if(abs(gap-spacing/2.0)>0.001){continue}
                let desired=min(spacing*1.5,abs(across(n)-across(c))*0.125)
                if(desired>gap){
                    let cut=along(c)+(if(along(n)<along(c)){-1.0}else{1.0})*(labelHalf+gap/2.0)
                    cuts[cut]=max(cuts.get(cut) ?? 0.0,desired-gap)
                }
            }
        }
    }
    if(cuts.isEmpty()){return layout}
    let rows=ArrayList<Float64>();for((cut,_) in cuts){rows.add(cut)};sort(rows)
    let total=Array<Float64>(rows.size+1,repeat:0.0)
    for(i in 0..rows.size){total[i+1]=total[i]+cuts[rows[i]]}
    let offset={v:Float64=>
        var low=0;var high=rows.size
        while(low<high){let middle=(low+high)/2;if(rows[middle]<v){low=middle+1}else{high=middle}}
        total[low]
    }
    let move={p:GraphPoint=>let d=offset(along(p));if(horizontal){GraphPoint(p.x+d,p.y)}else{GraphPoint(p.x,p.y+d)}}
    let nodes=Array<GraphNodeBox>(layout.nodes.size,{i=>let b=layout.nodes[i];let p=move(GraphPoint(b.x,b.y));GraphNodeBox(p.x,p.y,b.width,b.height)})
    let routes=Array<GraphRoute>(edges.size,{i=>let r=layout.routes[i];GraphRoute(Array<GraphPoint>(r.points.size,{j=>move(r.points[j])}),labelCenter:r.labelCenter.map(move),feedback:r.feedback)})
    let b=layout.bounds;let end=move(GraphPoint(b.width,b.height))
    return GraphLayoutResult(nodes,routes,GraphNodeBox(b.x,b.y,end.x,end.y))
}

// The part of a dummy beside a label occupies the middle half of the label
// band. Retain its rank coordinates when restoring centered feedback ports.
internal func agentFeedbackPath(path:Array<GraphPoint>,c:GraphPoint,span:Float64,horizontal:Bool):Array<GraphPoint>{
    if(path.size<3){return path}
    let first=path[0];let last=path[path.size-1]
    let mid=if(horizontal){c.x}else{c.y}
    let level={p:GraphPoint=>if(horizontal){p.x}else{p.y}}
    let lane={p:GraphPoint=>if(horizontal){p.y}else{p.x}}
    let sign=if(level(last)>level(first)){1.0}else{-1.0}
    var distance=Float64.Inf;var across=0.0
    for(i in 1..path.size-1){
        let d=abs(level(path[i])-mid)
        if(d<distance){distance=d;across=lane(path[i])}
    }
    let a=mid-sign*span/4.0;let b=mid+sign*span/4.0
    return if(horizontal){[first,GraphPoint(a,across),GraphPoint(b,across),last]}
        else{[first,GraphPoint(across,a),GraphPoint(across,b),last]}
}
