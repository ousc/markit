// Hierarchy and deferred declarations follow upstream diagrams/block/db.ts.
package mermaid4cj

import std.collection.{ArrayList,HashMap,HashSet}

internal class BlockItem {
    BlockItem(var id:String,var kind:String) {}
    var label=""
    var columns:Int64 = -1
    var span:Int64 = 1
    var mask:Int64 = 0
    var start=""
    var end=""
    var arrowStart=""
    var arrowEnd=""
    var thick=false
    var dotted=false
    var children=ArrayList<BlockItem>()
    var classes=ArrayList<String>()
    var styles=""
}

internal class BlockModel {
    let root=BlockItem("root","composite")
    let edges=ArrayList<BlockItem>()
    let classes=HashMap<String,String>()
    private let ids=HashMap<String,BlockItem>()
    private let pending=HashSet<String>()
    private let edgeCount=HashMap<String,Int64>()
    private var generated:Int64=0
    private var spaces:Int64=0

    func newId():String {
        generated++
        return "id-"+generated.toString()
    }
    private func named(id:String):BlockItem {
        if (let Some(item) <- ids.get(id)) { return item }
        let item=BlockItem(id,"na")
        ids[id]=item
        pending.add(id)
        return item
    }
    private func append(parent:BlockItem,item:BlockItem):Unit {
        match (item.kind) {
            case "classDef" =>
                let old=classes.get(item.id) ?? ""
                classes[item.id]=if(old.isEmpty()){item.styles}else{old+","+item.styles}
                return
            case "class" =>
                for(id in item.id.split(",")){named(id.trimAscii()).classes.add(item.styles)}
                return
            case "style" =>
                if(!item.styles.isEmpty()){named(item.id).styles=item.styles}
                return
            case "columns" => parent.columns=item.columns;return
            case "edge" =>
                let n=(edgeCount.get(item.id) ?? 0)+1
                edgeCount[item.id]=n
                item.id=n.toString()+"-"+item.id
                edges.add(item)
                return
            case _ => ()
        }
        if(item.id.isEmpty()){item.id=newId()}
        if(item.label.isEmpty() && item.kind!="composite"){item.label=item.id}
        let known=ids.get(item.id)
        let fresh=known.isNone() || pending.remove(item.id)
        if(let Some(prev) <- known){
            if(fresh){
                item.classes=prev.classes
                item.styles=prev.styles
            }else{
                if(item.kind!="na"){prev.kind=item.kind}
                if(item.label!=item.id){prev.label=item.label}
            }
        }
        if(fresh){ids[item.id]=item}
        if(item.kind=="space"){
            if(item.span>100000-spaces){throw IllegalArgumentException("A block diagram can hold at most 100000 space blocks.")}
            spaces+=item.span
            for(j in 0..item.span){
                let copy=BlockItem(item.id+"-"+j.toString(),"space")
                ids[copy.id]=copy
                parent.children.add(copy)
            }
        } else if(fresh){parent.children.add(item)}
    }
    func populate(statements:ArrayList<BlockItem>):Unit {
        let parents=ArrayList<BlockItem>([root])
        let lists=ArrayList<ArrayList<BlockItem>>([statements])
        let indices=ArrayList<Int64>([0])
        while(!parents.isEmpty()){
            let last=parents.size-1
            let at=indices[last]
            if(at==lists[last].size){
                parents.remove(at:last)
                lists.remove(at:last)
                indices.remove(at:last)
                continue
            }
            indices[last]=at+1
            let item=lists[last][at]
            let inner=item.children
            item.children=ArrayList<BlockItem>()
            append(parents[last],item)
            if(!inner.isEmpty()){
                parents.add(item)
                lists.add(inner)
                indices.add(0)
            }
        }
    }
}
