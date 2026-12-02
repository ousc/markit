package mermaid4cj

internal func usecaseGeneratedId(label:String):String {
    let out=StringBuilder()
    for(c in label.toRuneArray()){
        if((c>=r'A' && c<=r'Z') || (c>=r'a' && c<=r'z') || (c>=r'0' && c<=r'9') || c==r'_'){
            out.append(c)
        }else{out.append(if(UInt32(c)>0xffff){"__"}else{"_"})}
    }
    return out.toString()
}
internal func usecaseMetadata(node:RelEntity,key:String,value:String):Unit{
    if(key=="business" && ["actor","ellipse","box"].contains(node.kind) && ["true","false"].contains(value)){
        node.business=value=="true";return
    }
    if(node.kind=="boundary" && key=="type" && ["rect","package"].contains(value)){node.subtype=value;return}
    if(node.kind=="actor"){
        if(key=="icon" && ["","normal","icon"].contains(node.subtype)){node.icon=value;node.subtype="icon";return}
        if(key=="type" && ["normal","hollow","awesome"].contains(value) && (value=="normal" || node.icon.isEmpty())){
            node.subtype=if(node.icon.isEmpty()){value}else{"icon"};return
        }
    }
    throw IllegalArgumentException("Invalid "+key+" metadata for "+node.id)
}
internal func usecaseEdgeMetadata(source:String,model:RelModel):Bool{
    let at=source.indexOf("@{") ?? -1
    if(at<1){return false}
    let id=source[..at].trimAscii()
    if(!model.explicitEdges.contains(id)){return false}
    var found:?RelLink=None
    for(link in model.links where link.id==id){found=link;break}
    let edge=found.getOrThrow()
    let close=source.lastIndexOf("}").getOrThrow()
    for(pair in source[at+2..close].split(",")){
        let colon=pair.indexOf(":").getOrThrow()
        let name=pair[..colon].trimAscii();let value=relUnquote(pair[colon+1..])
        if(name=="animate" && ["true","false"].contains(value)){edge.animate=value=="true"}
        else if(name=="animation" && ["fast","slow"].contains(value)){edge.animation=value;edge.animate=true}
        else{throw IllegalArgumentException("Invalid edge metadata "+name)}
    }
    return true
}
