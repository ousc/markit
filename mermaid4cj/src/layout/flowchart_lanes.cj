package mermaid4cj.layout

import std.collection.{ArrayList,HashMap,HashSet}
import std.math.{ceil,floor,abs}
import std.sort.sort
import mermaid4cj.core.MermaidThemeValue
import mermaid4cj.core.{MermaidMeasuredLabel,FlowDirection,FlowchartDiagram,MermaidRenderOptions,TextRange}

private class LaneItem {
    LaneItem(let lane:Int64, let breadth:Float64, let depth:Float64, let dummy:Bool){}
    var rank:Int64=0
    var center=0.0
    var order=0.0
    var key=0.0
    let before=ArrayList<Int64>()
    let after=ArrayList<Int64>()
}
private class LaneLink {
    LaneLink(let src:Int64,let dst:Int64,let length:Int64,let width:Float64,let height:Float64){}
    var reversed=false
    var label:Int64 = -1
    let stops=ArrayList<Int64>()
}

private func rankLaneItems(items:ArrayList<LaneItem>,links:ArrayList<LaneLink>,step:Int64):Unit{
    let n=items.size
    let incoming=Array<ArrayList<Int64>>(n,{_=>ArrayList<Int64>()})
    let outgoing=Array<ArrayList<Int64>>(n,{_=>ArrayList<Int64>()})
    for(i in 0..links.size where links[i].src>=0 && links[i].dst>=0 && links[i].src!=links[i].dst){outgoing[links[i].src].add(i)}
    let seen=Array<Int64>(n,{_=>0});let next=Array<Int64>(n,{_=>0})
    for(i in 0..n where seen[i]==0){
        let stack=ArrayList<Int64>();stack.add(i);seen[i]=1
        while(!stack.isEmpty()){
            let u=stack[stack.size-1]
            if(next[u]==outgoing[u].size){seen[u]=2;stack.remove(at:stack.size-1);continue}
            let e=links[outgoing[u][next[u]]];next[u]++
            if(seen[e.dst]==1){e.reversed=true}else if(seen[e.dst]==0){seen[e.dst]=1;stack.add(e.dst)}
        }
    }
    for(a in outgoing){a.clear()}
    for(i in 0..links.size){let e=links[i]
        if(e.src<0 || e.dst<0 || e.src==e.dst){continue}
        let a=if(e.reversed){e.dst}else{e.src};let b=if(e.reversed){e.src}else{e.dst}
        outgoing[a].add(i);incoming[b].add(i)
    }
    let indegree=Array<Int64>(n,{i=>incoming[i].size});let order=ArrayList<Int64>()
    for(i in 0..n where indegree[i]==0){order.add(i)}
    var q:Int64=0
    while(q<order.size){let a=order[q];q++
        for(i in outgoing[a]){let e=links[i];let b=if(e.reversed){e.src}else{e.dst}
            items[b].rank=max(items[b].rank,items[a].rank+e.length*step);indegree[b]--
            if(indegree[b]==0){order.add(b)}
        }
    }
    for(_ in 0..8){
        var changed=false
        for(j in 0..order.size){let a=order[order.size-1-j];let old=items[a].rank
            if(incoming[a].size>outgoing[a].size){var low=Int64.Min
                for(i in incoming[a]){let e=links[i];low=max(low,items[if(e.reversed){e.dst}else{e.src}].rank+e.length*step)}
                items[a].rank=low
            }else if(outgoing[a].size>incoming[a].size){var high=Int64.Max
                for(i in outgoing[a]){let e=links[i];high=min(high,items[if(e.reversed){e.src}else{e.dst}].rank-e.length*step)}
                items[a].rank=high
            }
            if(old!=items[a].rank){changed=true}
        }
        if(!changed){break}
    }
    var low:Int64=0
    for(i in items){low=min(low,i.rank)}
    for(i in items){i.rank-=low}
}

internal func layoutFlowchartLanes(diagram:FlowchartDiagram,layout:FlowchartLayoutResult,options:MermaidRenderOptions,tight:Bool,turned:Bool):FlowchartLayoutResult{
    let none = Array<Bool>(layout.edges.size, repeat: false)
    var plain = none
    let noMargins=Array<Bool>(layout.clusters.size+1,repeat:false)
    var margins=noMargins
    var result = layout
    var invalid = false
    for (round in 0..4) {
        let routed = Array<Bool>(layout.edges.size, repeat: false)
        let used=Array<Bool>(noMargins.size,repeat:false)
        result = placeFlowchartLanes(diagram, layout, options, plain, routed,tight,turned,margins,used)
        let previous = plain
        let next = Array<Bool>(routed.size, {i => routed[i] && (round == 0 || previous[i])})
        invalid = false
        var changed = false
        for (i in 0..next.size) {
            if (plain[i] && !routed[i]) { invalid = true }
            if (plain[i] != next[i]) { changed = true }
        }
        for(i in 0..used.size where used[i]!=margins[i]){changed=true}
        margins=used
        if (!changed || layout.edges.size * (layout.edges.size + layout.nodes.size) > 250000) { break }
        plain = next
    }
    return if (invalid) { placeFlowchartLanes(diagram, layout, options, none, Array<Bool>(none.size,repeat:false),tight,turned,noMargins,Array<Bool>(noMargins.size,repeat:false)) } else { result }
}

private func placeFlowchartLanes(diagram:FlowchartDiagram,layout:FlowchartLayoutResult,options:MermaidRenderOptions,
    plain:Array<Bool>,routed:Array<Bool>,tight:Bool,turned:Bool,margins:Array<Bool>,used:Array<Bool>):FlowchartLayoutResult {
    let sideways= !turned && (if(let FlowDirection.LR | FlowDirection.RL <- diagram.direction){true}else{false})
    let reversed= !turned && (if(let FlowDirection.BT | FlowDirection.RL <- diagram.direction){true}else{false})
    let pad=Float64(options.config.flowchart.diagramPadding ?? 8)
    let pair={c:Float64,a:Float64=>if(sideways){AnchorPoint(a,c)}else{AnchorPoint(c,a)}}
    let laneNames=ArrayList<String>();let groups=HashMap<String,LayoutCluster>()
    let loose=layout.nodes.iterator().any({v=>!diagram.nodeParents.contains(v.id)})
    if(loose){laneNames.add("__swimlane_default__")}
    for(g in layout.clusters){groups[g.id]=g;if(g.parentId.isNone()){laneNames.add(g.id)}}
    if(laneNames.isEmpty()){return layout}
    let items=ArrayList<LaneItem>();let ids=HashMap<String,Int64>()
    let laneInset=if(tight){12.0}else{24.0}
    let groupInset=if(tight){12.0}else{20.0}
    let lanePad=Array<Float64>(laneNames.size,{_=>laneInset})
    let laneIndex=HashMap<String,Int64>()
    for(i in 0..laneNames.size){laneIndex[laneNames[i]]=i}
    var head=34.0
    for(name in laneNames){if(let Some(g)<-groups.get(name)){if(let Some(l)<-g.label){head=max(head,l.height+16.0)}}}
    let loopSpace=HashMap<String,Float64>()
    for(e in layout.edges where e.source==e.target){
        let extra=e.label.map({l=>if(sideways){l.height+8.0}else{l.width+12.0}}) ?? 0.0
        loopSpace[e.source]=(loopSpace.get(e.source) ?? 0.0)+2.0*(26.0+extra)
    }
    for(v in layout.nodes){
        var owner=diagram.nodeParents.get(v.id) ?? "__swimlane_default__";var room=laneInset
        while(let Some(g)<-groups.get(owner)){if(let Some(p)<-g.parentId){owner=p;room+=max(groupInset,(g.label.map({l=>l.height}) ?? 0.0)+16.0)}else{break}}
        let lane=laneIndex.get(owner) ?? 0;lanePad[lane]=max(lanePad[lane],room)
        ids[v.id]=items.size
        items.add(LaneItem(lane,(if(sideways){v.height}else{v.width})+(loopSpace.get(v.id) ?? 0.0),if(sideways){v.width}else{v.height},false))
    }
    let links=ArrayList<LaneLink>();var step:Int64=1;let pairs=HashSet<Int64>()
    for(e in layout.edges){
        let a=ids.get(e.source) ?? -1;let b=ids.get(e.target) ?? -1
        let w=e.label.map({l=>l.width}) ?? 0.0;let h=e.label.map({l=>l.height}) ?? 0.0
        let bw=if(w>0.0){w+12.0}else{0.0};let bh=if(h>0.0){h+4.0}else{0.0}
        if(a>=0 && b>=0 && a!=b){let k=min(a,b)*items.size+max(a,b);if(w>0.0 || pairs.contains(k)){step=2};pairs.add(k)}
        links.add(LaneLink(a,b,if(e.sourceIndex>=0){max(1,diagram.edges[e.sourceIndex].length)}else{1},if(sideways){bh}else{bw},if(sideways){bw}else{bh}))
    }
    rankLaneItems(items,links,step)
    var topRank:Int64=0;var count:Int64=0
    for(v in items){topRank=max(topRank,v.rank)}
    for(i in 0..links.size){let e=links[i];if(!plain[i] && e.src>=0 && e.dst>=0 && e.src!=e.dst){count+=abs(items[e.src].rank-items[e.dst].rank)-1}}
    for(i in 0..links.size){let e=links[i];if(e.src<0 || e.dst<0 || e.src==e.dst){continue}
        let a=if(e.reversed){e.dst}else{e.src};let b=if(e.reversed){e.src}else{e.dst}
        let first=items[a];let last=items[b];var mid=first.rank+(last.rank-first.rank)/2
        if(step==2 && mid%2==0){mid--}
        var previous=a
        if(!plain[i] && count<=20000){for(r in first.rank+1..last.rank){
            let lane=first.lane+Int64(floor(Float64((last.lane-first.lane)*(r-first.rank))/Float64(last.rank-first.rank)+0.5))
            let lab=e.width>0.0 && r==mid;let v=LaneItem(lane,if(lab){e.width}else{0.0},if(lab){e.height}else{0.0},true)
            v.rank=r;let id=items.size;items.add(v);e.stops.add(id);if(lab){e.label=id}
            items[previous].after.add(id);v.before.add(previous);previous=id
        }}
        items[previous].after.add(b);last.before.add(previous)
    }
    let rows=Array<ArrayList<Int64>>(topRank+1,{_=>ArrayList<Int64>()})
    for(i in 0..items.size){rows[items[i].rank].add(i)}
    func settle(row:ArrayList<Int64>):Unit{
        sort(row,lessThan:{a,b=>let x=items[a];let y=items[b]
            if(x.lane!=y.lane){x.lane<y.lane}else if(x.key!=y.key){x.key<y.key}else{a<b}})
        for(j in 0..row.size){items[row[j]].order=Float64(j)}
    }
    for(row in rows){settle(row)}
    for(pass in 0..8){let down=pass%2==0
        for(s in 1..rows.size){let row=rows[if(down){s}else{topRank-s}]
            for(i in row){let v=items[i];let neighbors=if(down){v.before}else{v.after};var sum=0.0
                for(j in neighbors){sum+=items[j].order};v.key=if(neighbors.isEmpty()){v.order}else{sum/Float64(neighbors.size)}}
            settle(row)
        }
    }
    var endPad=laneInset;for(p in lanePad){endPad=max(endPad,p)}
    for(i in 0..lanePad.size where margins[i]){lanePad[i]=max(20.0,lanePad[i])}
    let breadth=Array<Float64>(laneNames.size,{i=>
        if(let Some(g)<-groups.get(laneNames[i])){max(0.0,(g.label.map({l=>l.width}) ?? 0.0)+2.0*groupInset-12.0-2.0*lanePad[i])}else{0.0}})
    func spacing(key:String,flow:Float64,fallback:Float64):Float64{
        let value=if(let Some(MermaidThemeValue.Number(n))<-options.config.familySettings.get("swimlane."+key)){n}
            else if(options.isConfigExplicit("flowchart."+key)){flow}else{fallback}
        return if(value>0.0){min(value,2000.0)}else{fallback}
    }
    let nodeSep=spacing("nodeSpacing",Float64(options.config.flowchart.nodeSpacing ?? 40),40.0)*(if(tight){0.5}else{1.0})
    let gap={a:Int64,b:Int64=>if(items[a].dummy || items[b].dummy){16.0}else{nodeSep}}
    let starts=Array<Float64>(laneNames.size+1,{_=>0.0})
    for(pass in 0..6){let down=pass%2==0
        for(r in 0..rows.size){let row=rows[if(down){r}else{topRank-r}];var j:Int64=0
            while(j<row.size){let lane=items[row[j]].lane;let begin=j;var width=0.0
                while(j<row.size && items[row[j]].lane==lane){width+=items[row[j]].breadth;if(j>begin){width+=gap(row[j-1],row[j])};j++}
                if(pass==0){breadth[lane]=max(breadth[lane],width);continue}
                var left=starts[lane]+lanePad[lane]
                if(pass==1){left+=(breadth[lane]-width)/2.0}
                for(k in begin..j){let v=items[row[k]];var target=left+v.breadth/2.0
                    if(pass>1){var sum=0.0;var num:Int64=0
                        for(neighbor in (if(down){v.before}else{v.after}) where items[neighbor].lane==lane){sum+=items[neighbor].center;num++}
                        target=max(target,if(num>0){sum/Float64(num)}else{v.center})
                    }
                    v.center=target;left=target+v.breadth/2.0
                    if(k+1<j){left+=gap(row[k],row[k+1])}
                }
                var right=starts[lane+1]-lanePad[lane]
                for(k in begin..j){let n=j-1-(k-begin);let v=items[row[n]];v.center=min(v.center,right-v.breadth/2.0)
                    right=v.center-v.breadth/2.0;if(n>begin){right-=gap(row[n-1],row[n])}}
            }
        }
        if(pass==0){for(i in 0..laneNames.size){starts[i+1]=starts[i]+breadth[i]+2.0*lanePad[i]}}
    }
    let full=spacing("rankSpacing",Float64(options.config.flowchart.rankSpacing ?? 48),48.0)*(if(tight){0.75}else{1.0})/Float64(step)
    let compact=plain.iterator().any({on=>on})
    let separation=Array<Float64>(rows.size,repeat:if(compact){full/3.0}else{full})
    if(compact){
        for(i in 0..links.size){let e=links[i];if(e.src<0 || e.dst<0 || e.src==e.dst){continue}
            let a=items[if(e.reversed){e.dst}else{e.src}]
            let b=items[if(e.reversed){e.src}else{e.dst}]
            let span=b.rank-a.rank
            if(plain[i]){
                if(e.height>0.0 && span<=step && span>0){
                    let room=min(full,(e.height+40.0-min(a.depth,b.depth)/2.0)/Float64(span))
                    for(r in a.rank..b.rank){separation[r]=max(separation[r],room)}
                }
            }else if(e.stops.isEmpty() || span<=step*e.length){
                for(r in a.rank..b.rank){separation[r]=full}
            }else{
                var previous=a
                for(j in 0..e.stops.size+1){
                    let v=if(j==e.stops.size){b}else{items[e.stops[j]]}
                    if(v.lane!=previous.lane || abs(v.center-previous.center)>=0.5){separation[previous.rank]=full}
                    previous=v
                }
            }
        }
    }
    var cursor=head+endPad;let axes=Array<Float64>(rows.size,{_=>0.0})
    let bandStart=Array<Float64>(rows.size,repeat:0.0);let bandEnd=Array<Float64>(rows.size,repeat:0.0)
    for(r in 0..rows.size){var depth=0.0;for(i in rows[r]){depth=max(depth,items[i].depth)}
        bandStart[r]=cursor;bandEnd[r]=cursor+depth;axes[r]=(bandStart[r]+bandEnd[r])/2.0
        cursor+=depth+(if(r<topRank){separation[r]}else{0.0})
    }
    let header=head;let length=cursor+endPad
    let point={c:Float64,a:Float64=>let v=pair(c,if(reversed){header+length-a}else{a});AnchorPoint(v.x+pad,v.y+pad)}
    let nodes=Array<LayoutNode>(layout.nodes.size,{i=>
        let n=layout.nodes[i];let v=items[i];let p=point(v.center,axes[v.rank])
        LayoutNode(n.id,p.x-n.width/2.0,p.y-n.height/2.0,n.width,n.height,label:n.label,labelFont:n.labelFont,sourceIndex:n.sourceIndex)})
    let clusters=ArrayList<LayoutCluster>()
    for(i in 0..laneNames.size){let id=laneNames[i];let g=groups.get(id);let p=pair(starts[i],0.0);let size=pair(starts[i+1]-starts[i],length)
        clusters.add(LayoutCluster(id,g.map({v=>v.title}) ?? TextRange(0,0),None<String>,p.x+pad,p.y+pad,size.x,size.y,
            label:g.flatMap({v=>v.label}),labelFont:g.flatMap({v=>v.labelFont})))}
    let nested=ArrayList<LayoutCluster>()
    for(g in layout.clusters where g.parentId.isSome()){nested.add(g)}
    let childBounds=HashMap<String,Array<Float64>>()
    func grow(id:String,x:Float64,y:Float64,w:Float64,h:Float64):Unit{
        if(let Some(box)<-childBounds.get(id)){
            box[0]=min(box[0],x);box[1]=min(box[1],y);box[2]=max(box[2],x+w);box[3]=max(box[3],y+h)
        }else{childBounds[id]=[x,y,x+w,y+h]}
    }
    for(n in nodes){if(let Some(owner)<-diagram.nodeParents.get(n.id)){grow(owner,n.x,n.y,n.width,n.height)}}
    func depth(g:LayoutCluster):Int64{
        var hops:Int64=0;var owner=g.parentId
        while(let Some(id)<-owner){let parent=groups.get(id);owner=parent.flatMap({v=>v.parentId});hops++;if(hops>=10000){break}}
        return hops
    }
    sort(nested,lessThan:{a,b=>depth(a)>depth(b)},stable:true)
    let innerGroups=ArrayList<LayoutCluster>()
    for(g in nested){
        let box=childBounds.get(g.id) ?? [g.x,g.y,g.x+g.width,g.y+g.height]
        let top=if(let Some(l)<-g.label){l.height+16.0}else{20.0}
        let w=max((g.label.map({l=>l.width}) ?? 0.0)+2.0*groupInset-12.0,box[2]-box[0]+2.0*groupInset)
        let x=(box[0]+box[2]-w)/2.0;let y=box[1]-top;let h=box[3]-y+groupInset
        innerGroups.add(LayoutCluster(g.id,g.title,g.parentId,x,y,w,h,titleTop:g.titleTop,label:g.label,labelFont:g.labelFont))
        if(let Some(owner)<-g.parentId){grow(owner,x,y,w,h)}
    }
    for(g in clusters){innerGroups.add(g)}
    let loopIndex=HashMap<String,Int64>()
    let loopBoxes=HashMap<String,GraphNodeBox>()
    for(n in nodes){loopBoxes[n.id]=GraphNodeBox(n.x,n.y,n.width,n.height)}
    for(g in innerGroups){loopBoxes[g.id]=GraphNodeBox(g.x+g.width/2.0,g.y+g.height/2.0,0.0,0.0)}
    let edges=Array<LayoutEdge>(links.size,{i=>
        let e=links[i];let old=layout.edges[i]
        if(old.source==old.target && let Some(box)<-loopBoxes.get(old.source)){
            let k=loopIndex.get(old.source) ?? 0;loopIndex[old.source]=k+1
            let (anchors,mid)=FlowchartLayout.flowLoopAnchors(box,k,sideways,if(sideways){e.height}else{e.width})
            return LayoutEdge(old.source,old.target,anchors[0].x,anchors[0].y,anchors[3].x,anchors[3].y,
                points:[anchors[0],anchors[3]],labelX:Some(mid.x),labelY:Some(mid.y),label:old.label,labelFont:old.labelFont,
                sourceIndex:old.sourceIndex,loopControls:[anchors[1],anchors[2]],sideways:Some(sideways))
        }
        if(e.src<0 || e.dst<0 || e.src==e.dst){return old}
        let a=items[if(e.reversed){e.dst}else{e.src}];let b=items[if(e.reversed){e.src}else{e.dst}]
        let route=ArrayList<AnchorPoint>();route.add(point(a.center,bandEnd[a.rank]-(bandEnd[a.rank]-bandStart[a.rank]-a.depth)/2.0))
        for(s in e.stops){let v=items[s];route.add(point(v.center,bandStart[v.rank]))
            if(bandEnd[v.rank]>bandStart[v.rank]){route.add(point(v.center,bandEnd[v.rank]))}}
        route.add(point(b.center,bandStart[b.rank]+(bandEnd[b.rank]-bandStart[b.rank]-b.depth)/2.0))
        let pts=Array<AnchorPoint>(route.size,{j=>route[if(e.reversed){route.size-1-j}else{j}]})
        let first=pts[0];let last=pts[pts.size-1]
        let lab=if(e.label>=0){let v=items[e.label];point(v.center,axes[v.rank])}else{AnchorPoint((first.x+last.x)/2.0,(first.y+last.y)/2.0)}
        LayoutEdge(old.source,old.target,first.x,first.y,last.x,last.y,points:pts,labelX:Some(lab.x),labelY:Some(lab.y),label:old.label,
            labelFont:old.labelFont,sourceIndex:old.sourceIndex,sideways:Some(sideways))})
    // Try the two single-corner paths in the renderer order. The label may use the longest clear leg.
    let work=edges.size*(nodes.size+edges.size)
    if(work<=2000000){
        func clear(x0:Float64,y0:Float64,x1:Float64,y1:Float64,src:Int64,dst:Int64,edge:Int64):Bool{
            for(j in 0..nodes.size where j!=src && j!=dst){let n=nodes[j]
                if(x1>n.x-4.0 && x0<n.x+n.width+4.0 && y1>n.y-4.0 && y0<n.y+n.height+4.0){return false}}
            for(j in 0..edges.size where j!=edge && links[j].src!=links[j].dst){
                let other=edges[j]
                if(let Some(l)<-other.label){
                    let cx=other.labelX ?? 0.0;let cy=other.labelY ?? 0.0
                    if(x1>cx-l.width/2.0-6.0 && x0<cx+l.width/2.0+6.0 && y1>cy-l.height/2.0-2.0 && y0<cy+l.height/2.0+2.0){return false}
                }
            }
            return true
        }
        func crosses(x0:Float64,y0:Float64,x1:Float64,y1:Float64,id:Int64):Int64{
            var num:Int64=0
            for(j in 0..edges.size where j!=id){let route=edges[j].points
                for(t in 1..route.size){let a=route[t-1];let b=route[t]
                    if(max(a.x,b.x)>x0 && min(a.x,b.x)<x1 && max(a.y,b.y)>y0 && min(a.y,b.y)<y1){num++;break}
                }
            }
            return num
        }
        func sharedEnd(p:AnchorPoint,id:Int64):Int64{
            var num:Int64=0
            for(j in 0..edges.size where j!=id && !edges[j].points.isEmpty()){
                let r=edges[j].points
                if([r[0],r[r.size-1]].iterator().any({v=>abs(v.x-p.x)<1.0 && abs(v.y-p.y)<1.0})){num++}
            }
            return num
        }
        func retraces(a:AnchorPoint,b:AnchorPoint,id:Int64):Bool{
            let up=abs(a.x-b.x)<0.5
            let c={p:AnchorPoint=>if(up){p.x}else{p.y}};let depth={p:AnchorPoint=>if(up){p.y}else{p.x}}
            let lo=min(depth(a),depth(b));let hi=max(depth(a),depth(b));let line=c(a)
            for(j in 0..edges.size where j!=id && edges[j].source!=edges[id].source && edges[j].target!=edges[id].target){
                let r=edges[j].points
                for(k in 1..r.size){
                    let p=r[k-1];let q=r[k]
                    if(abs(c(p)-line)<4.0 && abs(c(q)-line)<4.0 && min(hi,max(depth(p),depth(q)))-max(lo,min(depth(p),depth(q)))>1.0){return true}
                }
            }
            return false
        }
        for(i in 0..edges.size){
            let link=links[i];if(link.src<0 || link.dst<0){continue}
            let a=items[link.src];let b=items[link.dst];let ac=a.center;let bc=b.center
            if(a.lane==b.lane || abs(ac-bc)<1.0){continue}
            let aa=axes[a.rank];let ba=axes[b.rank];let dc=if(bc>ac){1.0}else{-1.0};let da=if(ba>aa){1.0}else{-1.0}
            let variants=ArrayList<Array<AnchorPoint>>()
            let channels=ArrayList<Int64>();channels.add(-1);channels.add(-1)
            variants.add([AnchorPoint(ac+dc*a.breadth/2.0,aa),AnchorPoint(bc,aa),AnchorPoint(bc,ba-da*b.depth/2.0)])
            variants.add([AnchorPoint(ac,aa+da*a.depth/2.0),AnchorPoint(ac,ba),AnchorPoint(bc-dc*b.breadth/2.0,ba)])
            if(work<=250000){
                let around=ArrayList<(Float64,Array<AnchorPoint>,Int64)>()
                for(lane in [max(a.lane,b.lane),min(a.lane,b.lane)]){
                    let inset=max(lanePad[lane]-14.0,min(lanePad[lane]/2.0,6.0))
                    for(ch in [starts[lane]+inset,starts[lane+1]-inset]){
                        if(abs(ch-ac)<a.breadth/2.0+4.0 || abs(ch-bc)<b.breadth/2.0+4.0){continue}
                        let raw=[AnchorPoint(ac+(if(ch>ac){1.0}else{-1.0})*a.breadth/2.0,aa),AnchorPoint(ch,aa),AnchorPoint(ch,ba),AnchorPoint(bc+(if(ch>bc){1.0}else{-1.0})*b.breadth/2.0,ba)]
                        let way=Array<AnchorPoint>(raw.size,{j=>point(raw[j].x,raw[j].y)})
                        var cost=Float64(sharedEnd(way[0],i)+sharedEnd(way[3],i))*1000000.0
                        for(k in 1..way.size){let p=way[k-1];let q=way[k]
                            cost+=Float64(crosses(min(p.x,q.x),min(p.y,q.y),max(p.x,q.x),max(p.y,q.y),i))*1000000.0+abs(q.x-p.x)+abs(q.y-p.y)}
                        around.add((cost,raw,lane))
                    }
                }
                sort(around,lessThan:{x,y=>x[0]<y[0]},stable:true)
                for((_,way,lane) in around){variants.add(way);channels.add(lane)}
            }
            for(v in 0..variants.size){
                let raw=variants[v]
                let way=Array<AnchorPoint>(raw.size,{j=>point(raw[j].x,raw[j].y)})
                let margin=if(way.size==3){2.0}else{1.0}
                let old=edges[i];var ok=true;var longest= -1.0;var lx=0.0;var ly=0.0
                let route=ArrayList<AnchorPoint>();route.add(way[0])
                for(k in 1..way.size){
                    let p=way[k-1];let q=way[k];let dx=q.x-p.x;let dy=q.y-p.y;let run=abs(dx)+abs(dy)
                    if(!clear(min(p.x,q.x)-margin,min(p.y,q.y)-margin,max(p.x,q.x)+margin,max(p.y,q.y)+margin,link.src,link.dst,i) || retraces(p,q,i)){ok=false;break}
                    if(let Some(l)<-old.label){
                        let cc=(raw[k-1].x+raw[k].x)/2.0;let ca=(raw[k-1].y+raw[k].y)/2.0
                        let mid=point(cc,ca);let cx=mid.x;let cy=mid.y;let w=l.width+12.0;let h=l.height+4.0
                        if(run>longest && run>=(if(abs(dx)>0.0){w}else{h})+8.0 &&
                            cc-link.width/2.0>=0.0 && cc+link.width/2.0<=starts[laneNames.size] &&
                            ca-link.height/2.0>=0.0 && ca+link.height/2.0<=length &&
                            clear(cx-w/2.0,cy-h/2.0,cx+w/2.0,cy+h/2.0,-1,-1,i) && crosses(cx-w/2.0,cy-h/2.0,cx+w/2.0,cy+h/2.0,i)==0){longest=run;lx=cx;ly=cy}
                    }
                    if(run>(if(k>1 && k+1<way.size){41.0}else{21.0})){
                        if(k>1){route.add(AnchorPoint(p.x+dx/run*20.0,p.y+dy/run*20.0))}
                        if(k+1<way.size){route.add(AnchorPoint(q.x-dx/run*20.0,q.y-dy/run*20.0))}
                    }
                    route.add(q)
                }
                if(ok && (old.label.isNone() || longest>=0.0)){
                    if(channels[v]>=0){used[channels[v]]=true}
                    routed[i]=true;let first=way[0];let last=way[way.size-1]
                    edges[i]=LayoutEdge(old.source,old.target,first.x,first.y,last.x,last.y,points:route.toArray(),
                        labelX:Some(lx),labelY:Some(ly),label:old.label,labelFont:old.labelFont,sourceIndex:old.sourceIndex,sideways:Some(sideways))
                    break
                }
            }
        }
    }
    for(i in 0..edges.size where links[i].src>=0 && links[i].dst>=0 && edges[i].points.size>=2){
        let e=edges[i];let src=nodes[links[i].src];let dst=nodes[links[i].dst]
        func side(n:LayoutNode,x:Float64,y:Float64):Int64{
            if(abs(x-n.x)<0.01){return 3}
            if(abs(x-n.x-n.width)<0.01){return 1}
            if(abs(y-n.y)<0.01){return 0}
            if(abs(y-n.y-n.height)<0.01){return 2}
            return -1
        }
        edges[i]=LayoutEdge(e.source,e.target,e.x1,e.y1,e.x2,e.y2,points:e.points,labelX:e.labelX,labelY:e.labelY,
            label:e.label,labelFont:e.labelFont,sourceIndex:e.sourceIndex,startSide:side(src,e.x1,e.y1),
            endSide:side(dst,e.x2,e.y2),sideways:e.sideways,loopControls:e.loopControls)
    }
    let size=pair(starts[laneNames.size],length)
    let title:?MermaidMeasuredLabel=layout.titleLabel.flatMap({label:MermaidMeasuredLabel=>if(label.height>0.0){Some(label)}else{None}})
    let titleHeight=title.map({label=>label.height+12.0}) ?? 0.0
    let inner=max(size.x,title.map({label=>label.width}) ?? 0.0)
    return FlowchartLayoutResult(ceil(inner+2.0*pad),ceil(size.y+2.0*pad+titleHeight),nodes,edges,
        clusters:innerGroups.toArray(),xOffset:(inner-size.x)/2.0,yOffset:titleHeight,titleTop:layout.titleTop,titleLabel:title,laneHeader:head,laneHorizontal:Some(sideways))
}
