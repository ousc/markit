// Stack-based statements and nested documents from upstream block/parser.ts.
package mermaid4cj

import std.collection.ArrayList
import std.convert.*

private let blockStatementStart="'NODE_ID', 'COLUMNS', 'SPACE_BLOCK', 'BLOCK_DIAGRAM_KEY', 'id-block', 'classDef', 'class', 'style'"

private func blockNodeKind(shape:String):String {
    return match(shape){
        case "[]"=>"square";case "()"=>"round";case "(())"=>"circle";case ">]"=>"rect_left_inv_arrow"
        case "{}"=>"diamond";case "{{}}"=>"hexagon";case "([])"=>"stadium";case "[[]]"=>"subroutine"
        case "[()]"=>"cylinder";case "((()))"=>"doublecircle";case "[//]"=>"lean_right"
        case "[\\\\]"=>"lean_left";case "[/\\]"=>"trapezoid";case "[\\/]"=>"inv_trapezoid"
        case "<[]>"=>"block_arrow";case _=>"na"
    }
}
private func blockReadNode(r:BlockReader):BlockItem {
    let result=BlockItem(r.expect("NODE_ID"),"na")
    if(r.token=="NODE_DSTART"){
        let open=r.expect("NODE_DSTART")
        result.label=r.expect("STR")
        result.kind=blockNodeKind(open+r.expect("NODE_DEND"))
    }else if(r.token=="BLOCK_ARROW_START"){
        let open=r.expect("BLOCK_ARROW_START")
        result.label=r.expect("STR")
        let directions=ArrayList<String>([r.expect("DIR")])
        while(r.token=="DIR"){directions.add(r.expect("DIR"))}
        result.kind=blockNodeKind(open+r.expect("BLOCK_ARROW_END"))
        result.mask=blockArrowMask(directions.toArray())
    }
    return result
}
private func blockMarkerType(c:UInt8):String {
    return match(c){
        case b'o'=>"arrow_circle";case b'x'=>"arrow_cross"
        case b'<' | b'>'=>"arrow_point";case _=>""
    }
}
private func blockInt(s:String):Int64 {return Int64.tryParse(s) ?? Int64.Max}
private func blockReadChain(r:BlockReader):ArrayList<BlockItem> {
    var from=blockReadNode(r)
    let list=ArrayList<BlockItem>([from])
    if(r.token=="SIZE"){from.span=blockInt(r.expect("SIZE"))}
    while(r.token=="LINK" || r.token=="START_LINK"){
        var label=""
        if(r.token=="START_LINK"){r.next();r.expect("LINK_LABEL");label=r.expect("STR")}
        let link=r.expect("LINK").trimAscii()
        let to=blockReadNode(r)
        let edge=BlockItem(from.id+"-"+to.id,"edge")
        edge.label=label
        edge.start=from.id
        edge.end=to.id
        edge.arrowStart=blockMarkerType(link[0])
        edge.arrowEnd=blockMarkerType(link[link.size-1])
        edge.thick=link.contains("==")
        edge.dotted=link.contains(".-")
        from.span=1
        list.add(edge)
        list.add(to)
        from=to
    }
    return list
}
internal func parseBlockModel(source:String):BlockModel {
    let model=BlockModel()
    let reader=BlockReader(source)
    reader.expect("BLOCK_DIAGRAM_KEY")
    let parents=ArrayList<ArrayList<BlockItem>>()
    let headers=ArrayList<BlockItem>()
    var list=ArrayList<BlockItem>()
    while(true){
        match(reader.token){
            case "NODE_ID" => for(item in blockReadChain(reader)){list.add(item)}
            case "COLUMNS" =>
                let item=BlockItem("","columns")
                item.columns=blockInt(reader.expect("COLUMNS"))
                list.add(item)
            case "SPACE_BLOCK" =>
                let item=BlockItem(model.newId(),"space")
                item.span=blockInt(reader.expect("SPACE_BLOCK"))
                list.add(item)
            case "id-block" | "BLOCK_DIAGRAM_KEY" =>
                let named=reader.token=="id-block"
                reader.next()
                let header=BlockItem("","composite")
                if(named){
                    let chain=blockReadChain(reader)
                    if(chain.size==1){
                        header.id=chain[0].id
                        header.label=chain[0].label
                        header.span=chain[0].span
                    }
                }
                parents.add(list)
                headers.add(header)
                list=ArrayList<BlockItem>()
            case "end" =>
                if(headers.isEmpty() || list.isEmpty()){reader.fail(blockStatementStart)}
                reader.next()
                let last=headers.size-1
                let id=model.newId()
                let header=headers[last]
                if(header.id.isEmpty()){header.id=id}
                header.children=list
                list=parents[last]
                list.add(header)
                parents.remove(at:last)
                headers.remove(at:last)
            case "classDef" | "class" | "style" =>
                let kind=reader.token
                reader.next()
                let id=reader.expect(match(kind){case "classDef"=>"CLASSDEF_ID";case "class"=>"CLASSENTITY_IDS";case _=>"STYLE_ENTITY_IDS"}).trimAscii()
                let item=BlockItem(id,kind)
                item.styles=reader.expect(match(kind){case "classDef"=>"CLASSDEF_STYLEOPTS";case "class"=>"STYLECLASS";case _=>"STYLE_DEFINITION_DATA"}).trimAscii()
                list.add(item)
            case "EOF" =>
                if(!headers.isEmpty()){reader.fail(blockStatementStart+", 'end'")}
                if(list.isEmpty()){reader.fail(blockStatementStart)}
                model.populate(list)
                return model
            case _ =>
                reader.fail(blockStatementStart+(if(list.isEmpty()){""}else if(headers.isEmpty()){", 'EOF'"}else{", 'end'"}))
        }
    }
    return model
}
