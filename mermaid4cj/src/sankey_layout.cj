package mermaid4cj

import std.collection.ArrayList
import std.sort.*

private func sankeySort(list:ArrayList<Int64>, key:(Int64)->Float64):Unit {
    let sorted=list.toArray()
    sort(sorted,lessThan:{a:Int64,b:Int64=> key(a)<key(b) || (key(a)==key(b) && a<b)})
    for(i in 0..sorted.size){list[i]=sorted[i]}
}
internal func sankeyLayout(data:SankeyData,width:Float64,height:Float64,bar:Float64,padding:Float64,labelHeight:Float64,alignment:String):Int64{
    let nodes=data.nodes;let links=data.links;let n=nodes.size
    let pending=Array<Int64>(n,{i=>nodes[i].incoming.size})
    let order=ArrayList<Int64>();let depth=Array<Int64>(n,{_=>0});let reach=Array<Int64>(n,{_=>0})
    for(i in 0..n where pending[i]==0){order.add(i)}
    var cursor:Int64=0
    var layers:Int64=1
    while(cursor<order.size){
        let i=order[cursor];cursor++
        for(k in nodes[i].outgoing){
            let j=links[k].dst
            depth[j]=max(depth[j],depth[i]+1);layers=max(layers,depth[j]+1)
            pending[j]--
            if(pending[j]==0){order.add(j)}
        }
    }
    if(order.size<n){throw IllegalArgumentException("Sankey diagrams cannot have circular links")}
    for(q in 0..n){
        let i=order[n-1-q]
        for(k in nodes[i].outgoing){reach[i]=max(reach[i],reach[links[k].dst]+1)}
    }
    var largest=0.0
    for(link in links){largest=max(largest,link.value)}
    let unit=if(largest>0.0){1.0/largest}else{0.0}
    let columns=Array<ArrayList<Int64>>(layers,{_=>ArrayList<Int64>()})
    var tallest:Int64=1
    for(i in 0..n){
        let node=nodes[i];var layer=depth[i]
        if(alignment=="right"){layer=layers-1-reach[i]}
        else if(alignment=="center" && node.incoming.isEmpty() && !node.outgoing.isEmpty()){
            layer=layers
            for(k in node.outgoing){layer=min(layer,depth[links[k].dst]-1)}
        }else if(!["center","left"].contains(alignment) && node.outgoing.isEmpty()){layer=layers-1}
        node.layer=layer;columns[layer].add(i);tallest=max(tallest,columns[layer].size)
        node.x=Float64(layer)*(width-bar)/Float64(max(1,layers-1))
        var a=0.0;var b=0.0;var incoming=0.0;var outgoing=0.0
        for(k in node.incoming){a+=links[k].value*unit;incoming+=links[k].value}
        for(k in node.outgoing){b+=links[k].value*unit;outgoing+=links[k].value}
        node.flow=max(a,b);node.value=max(incoming,outgoing)
    }
    let gap=if(tallest>1){min(padding,height/Float64(tallest-1))}else{padding}
    var scale=Float64.Inf
    for(col in columns){
        var sum=0.0
        for(i in col){sum+=nodes[i].flow}
        if(sum>0.0){scale=min(scale,(height-Float64(col.size-1)*gap)/sum)}
    }
    if(scale.isInf() || scale<0.0){scale=0.0}
    var claim=max(0.0,labelHeight-gap)
    func fits(s:Float64):Bool{
        for(col in columns){
            var extent=Float64(col.size-1)*gap
            for(i in col){extent+=max(nodes[i].flow*s,claim)}
            if(extent>height+1e-6){return false}
        }
        return true
    }
    if(claim>0.0 && !fits(scale)){
        if(fits(0.0)){
            var low=0.0
            for(_ in 0..40){let mid=(low+scale)/2.0;if(fits(mid)){low=mid}else{scale=mid}}
            scale=low
        }else{claim=0.0}
    }
    for(link in links){link.thickness=link.value*unit*scale}
    for(col in columns){
        var y=0.0
        for(i in col){
            let node=nodes[i];node.height=node.flow*scale;node.margin=max(0.0,claim-node.height)/2.0
            node.y=y+node.margin;y+=node.height+2.0*node.margin+gap
        }
        let spare=(height-y+gap)/Float64(col.size+1)
        for(k in 0..col.size){nodes[col[k]].y+=spare*Float64(k+1)}
    }
    func stack(i:Int64,forward:Bool):Unit{
        let list=if(forward){nodes[i].incoming}else{nodes[i].outgoing}
        sankeySort(list,{k=>nodes[if(forward){links[k].src}else{links[k].dst}].center()})
        var y=0.0
        for(k in list){
            let middle=y+links[k].thickness/2.0
            if(forward){links[k].ty=middle}else{links[k].sy=middle}
            y+=links[k].thickness
        }
    }
    func stackAll():Unit{for(i in 0..n){stack(i,false);stack(i,true)}}
    func settle(col:ArrayList<Int64>,pull:Float64,forward:Bool):Unit{
        for(i in col){
            let node=nodes[i];let list=if(forward){node.incoming}else{node.outgoing}
            if(list.isEmpty()){continue}
            stack(i,forward)
            var weighted=0.0;var weight=0.0;var plain=0.0
            for(k in list){
                let link=links[k];let peer=nodes[if(forward){link.src}else{link.dst}]
                let level=if(forward){peer.y+link.sy-link.ty}else{peer.y+link.ty-link.sy}
                weighted+=level*link.thickness;weight+=link.thickness;plain+=peer.center()-node.height/2.0
            }
            let wanted=if(weight>0.0){weighted/weight}else{plain/Float64(list.size)}
            node.y+=(wanted-node.y)*pull
        }
        sankeySort(col,{i=>nodes[i].center()})
        var y=0.0
        for(i in col){let node=nodes[i];node.y=max(node.y,y+node.margin);y=node.y+node.height+node.margin+gap}
        y=height
        for(k in 0..col.size){let node=nodes[col[col.size-1-k]];node.y=min(node.y,y-node.height-node.margin);y=node.y-node.margin-gap}
    }
    stackAll()
    var pull=1.0
    for(_ in 0..6){
        for(k in 1..layers){settle(columns[layers-1-k],pull,false)}
        stackAll()
        for(k in 1..layers){settle(columns[k],pull,true)}
        stackAll();pull*=0.99
    }
    for(link in links){link.sy+=nodes[link.src].y;link.ty+=nodes[link.dst].y}
    return tallest
}
