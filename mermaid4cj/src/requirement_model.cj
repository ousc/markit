// Requirement DB and parser corresponding to diagrams/requirement/{db,parser}.ts.
package mermaid4cj

import mermaid4cj.core.*
import std.collection.{ArrayList,HashMap}
import std.regex.Regex

internal class ReqNode {
    ReqNode(let id:String,let kind:String) {}
    let fields=HashMap<String,String>()
    let classes=ArrayList<String>()
    let styles=ArrayList<String>()
}
internal class ReqEdge {
    ReqEdge(let src:String,let dst:String,let kind:String) {}
}
internal class ReqModel {
    ReqModel(let title:String) {}
    var dir="TB"
    let requirements=ArrayList<ReqNode>()
    let elements=ArrayList<ReqNode>()
    let edges=ArrayList<ReqEdge>()
    let reqById=HashMap<String,ReqNode>()
    let elemById=HashMap<String,ReqNode>()
    let definitions=HashMap<String,ArrayList<String>>()
    var copies:Int64=0
    func findNode(key:String):?ReqNode {
        if (let Some(node) <- reqById.get(key)) {return node}
        return elemById.get(key)
    }
    func declarations(node:ReqNode, values:Array<String>):Unit {
        copies+=values.size
        if(copies>1000000){throw IllegalArgumentException("Requirement diagram applies too many style declarations.")}
        for(value in values){node.styles.add(value.trimAscii())}
    }
    func classify(node:ReqNode,names:String):Unit {
        for(name in names.split(",")){
            let key=name.trimAscii()
            node.classes.add(key)
            if(let Some(values) <- definitions.get(key)){declarations(node,values.toArray())}
        }
    }
}
internal func relUnquote(raw:String):String {
    let value=raw.trimAscii()
    if(value.size>=2 && value[0]==b'"' && value[value.size-1]==b'"'){return value[1..value.size-1]}
    return value
}
private let reqWord = Regex("^[A-Za-z_0-9]+")
private let reqKeywords = ["requirementdiagram","id","text","risk","verifymethod","requirement","functionalrequirement",
    "interfacerequirement","performancerequirement","physicalrequirement","designconstraint","low","medium","high",
    "analysis","demonstration","inspection","test","element","contains","copies","derives","satisfies","verifies",
    "refines","traces","type","docref","style","classdef","class"]
private let reqStyleTokens = Regex("^(?:[A-Za-z_0-9:;%,# -]|\"[^\"]*\")*$")
private func reqField(node:ReqNode,key:String,raw:String):Unit {
    let value=relUnquote(raw)
    if(value.isEmpty()){throw IllegalArgumentException("Expected field value")}
    if(node.kind=="Element"){
        if(!["type","docref"].contains(key)){throw IllegalArgumentException("Expected type or docref")}
    }else if(!["id","text","risk","verifymethod"].contains(key)){throw IllegalArgumentException("Expected requirement field")}
    var finalValue=value
    if(key=="risk" || key=="verifymethod"){
        let kinds=if(key=="risk"){["Low","Medium","High"]}else{["Test","Analysis","Inspection","Demonstration"]}
        finalValue=""
        for(v in kinds where v.toAsciiLower()==value.toAsciiLower()){finalValue=v}
        if(finalValue.isEmpty()){throw IllegalArgumentException("Unknown "+key+": "+value)}
    }else if(raw.trimAscii()[0]!=b'"'){
        let word=reqWord.find(value).map({m=>m.matchString().toAsciiLower()}) ?? ""
        if(reqKeywords.contains(word) || value.toArray().iterator().any({c=>[b':',b',',b'{',b'<',b'>',b'-',b'='].contains(c)})){throw IllegalArgumentException("Expected quoted text")}
        let first=value[0]
        if(!((first>=b'A' && first<=b'Z') || (first>=b'a' && first<=b'z') || (first>=b'0' && first<=b'9') || first==b'_')){throw IllegalArgumentException("Expected quoted text")}
    }
    if(!node.fields.contains(key)){node.fields[key]=finalValue}
}
internal func parseReq(source:String,title:String):ReqModel {
    let m=ReqModel(title)
    let types=["requirement","functionalrequirement","interfacerequirement","performancerequirement","physicalrequirement","designconstraint","element"]
    let names=["Requirement","Functional Requirement","Interface Requirement","Performance Requirement","Physical Requirement","Design Constraint","Element"]
    var curr:?ReqNode=None
    var seen=false
    var multiline=false
    for(line in source.split("\n",removeEmpty:false)){
        let s=line.trimAscii()
        if(multiline){multiline = !s.contains("}");continue}
        if(s.isEmpty() || s.startsWith("%%") || s.startsWith("#")){continue}
        let lower=s.toAsciiLower()
        if(lower.startsWith("accdescr {")){multiline = !s.contains("}");continue}
        if(lower.startsWith("acctitle:") || lower.startsWith("accdescr:")){continue}
        if(!seen){
            if(lower!="requirementdiagram"){throw IllegalArgumentException("Expected requirementDiagram")}
            seen=true;continue
        }
        if(let Some(n) <- curr){
            if(s=="}"){curr=None;continue}
            let colon=s.indexOf(":") ?? -1
            if(colon<0){throw IllegalArgumentException("Expected field separator")}
            reqField(n,s[..colon].trimAscii().toAsciiLower(),s[colon+1..])
            continue
        }
        let gap=s.indexOf(" ") ?? s.size
        let key=lower[..gap];let tail=if(gap<s.size){s[gap+1..].trimAscii()}else{""}
        if(key=="direction"){
            m.dir=tail.toAsciiUpper()
            if(!["TB","BT","RL","LR"].contains(m.dir)){throw IllegalArgumentException("Unknown requirement direction")}
            continue
        }
        if(types.contains(key)){
            if(!tail.endsWith("{") || !line.endsWith("{")){throw IllegalArgumentException("Expected opening brace")}
            let bits=tail[..tail.size-1].trimAscii().split(":::")
            let id=relUnquote(bits[0])
            if(id.isEmpty()){throw IllegalArgumentException("Expected requirement name")}
            if(!bits[0].startsWith("\"")){
                let first=id[0]
                if(!((first>=b'A' && first<=b'Z') || (first>=b'a' && first<=b'z') ||
                    (first>=b'0' && first<=b'9') || first==b'_') ||
                    id.toArray().iterator().any({ch=>[b':',b',',b'{',b'<',b'>',b'-',b'='].contains(ch)})){
                    throw IllegalArgumentException("Expected a quoted requirement name")
                }
            }
            let entry=ReqNode(id,names[types.indexOf(key).getOrThrow()])
            let table=if(key=="element"){m.elemById}else{m.reqById}
            let order=if(key=="element"){m.elements}else{m.requirements}
            if(!table.contains(id)){
                table[id]=entry;order.add(entry)
                if(bits.size>1){m.classify(entry,bits[1])}
            };curr=entry;continue
        }
        if(key=="classdef" || key=="style" || key=="class"){
            let space=tail.indexOf(" ") ?? -1
            if(space<1){throw IllegalArgumentException("Expected style declarations")}
            let value=tail[space+1..].trimAscii()
            if(reqStyleTokens.find(value).isNone()){throw IllegalArgumentException("Invalid style declaration")}
            for(id in tail[..space].split(",")){
                if(key=="classdef"){
                    let tokens=value.split(",")
                    let rules=m.definitions.get(id) ?? ArrayList<String>()
                    for(r in tokens){rules.add(r)}
                    m.definitions[id]=rules
                    for(list in [m.requirements,m.elements]){for(n in list where n.classes.contains(id)){m.declarations(n,tokens)}}
                }else if(let Some(n) <- m.findNode(id)){
                    if(key=="class"){m.classify(n,value)}else{m.declarations(n,value.split(","))}
                }
            };continue
        }
        if(s.contains(":::")){
            let bits=s.split(":::")
            if(let Some(n) <- m.findNode(bits[0])){m.classify(n,bits[1])}
            continue
        }
        let reverse=s.contains("<-")
        let a=s.indexOf(if(reverse){"<-"}else{"-"}) ?? -1
        if(a<=0){throw IllegalArgumentException("Expected relationship")}
        let b=a+(if(reverse){2}else{1})
        let c=s.indexOf(if(reverse){"-"}else{"->"},b) ?? -1
        if(c<=b){throw IllegalArgumentException("Expected relationship arrow")}
        let from=relUnquote(s[..a]);let kind=s[b..c].trimAscii().toAsciiLower()
        let to=relUnquote(s[c+(if(reverse){1}else{2})..])
        if(to.isEmpty() || !["contains","copies","derives","satisfies","verifies","refines","traces"].contains(kind)){throw IllegalArgumentException("Invalid relationship")}
        m.edges.add(if(reverse){ReqEdge(to,from,kind)}else{ReqEdge(from,to,kind)})
    }
    if(curr.isSome() || !seen){throw IllegalArgumentException("Incomplete requirement diagram")}
    return m
}
