package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.parser.mermaidEncodeEntityCodes
import std.collection.{ArrayList,HashMap}
import std.convert.*
import std.regex.Regex

internal class SankeyNode {
    SankeyNode(let id:String) {}
    let incoming=ArrayList<Int64>()
    let outgoing=ArrayList<Int64>()
    var layer:Int64=0
    var flow=0.0
    var value=0.0
    var x=0.0
    var y=0.0
    var height=0.0
    var margin=0.0
    func center():Float64{return y+height/2.0}
}
internal class SankeyLink {
    SankeyLink(let src:Int64,let dst:Int64,let value:Float64){}
    var thickness=0.0
    var sy=0.0
    var ty=0.0
}
internal class SankeyData {
    let nodes=ArrayList<SankeyNode>()
    let links=ArrayList<SankeyLink>()
    let index=HashMap<String,Int64>()
    func workingCopy():SankeyData{
        let copy=SankeyData()
        for(node in nodes){copy.node(node.id)}
        for(link in links){
            let k=copy.links.size
            copy.nodes[link.src].outgoing.add(k)
            copy.nodes[link.dst].incoming.add(k)
            copy.links.add(SankeyLink(link.src,link.dst,link.value))
        }
        return copy
    }
    func node(name:String):Int64 {
        if(let Some(i)<-index.get(name)){return i}
        let i=nodes.size
        nodes.add(SankeyNode(name))
        index[name]=i
        return i
    }
}
private let sankeyNumber=Regex("^[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[Ee][+-]?[0-9]+)?")
internal func sankeyParse(body:String):SankeyData{
    let data=SankeyData()
    let rows=ArrayList<String>()
    var quoted=false
    var row=""
    var header=false
    for(line in body.lines()){
        var s=line
        if(!quoted){
            if(s.trimAscii().isEmpty() || s.trimAscii().startsWith("%%")){continue}
            if(!s.trimAsciiStart().startsWith(",")){s=s.trimAsciiStart()}
            if(!header){
                if(!["sankey","sankey-beta"].contains(s.trimAscii().toAsciiLower())){throw IllegalArgumentException("Expected sankey")}
                header=true
                continue
            }
        }
        for(c in s.toArray() where c==b'"'){quoted = !quoted}
        row+=s
        if(quoted){row+="\n"}else{rows.add(row.trimAsciiEnd());row=""}
    }
    if(quoted || rows.isEmpty()){throw IllegalArgumentException("Expected Sankey CSV row")}
    for(s in rows){
        let fields=ArrayList<String>()
        var i:Int64=0
        while(i<s.size){
            var field=""
            if(s[i]==b'"'){
                i++
                let start=i
                while(i<s.size){
                    if(s[i]==b'"'){
                        if(i+1<s.size && s[i+1]==b'"'){i+=2;continue}
                        break
                    }
                    i++
                }
                if(i==start || i>=s.size){throw IllegalArgumentException("Invalid quoted field")}
                field=s[start..i].replace("\"\"","\"")
                i++
            }else{
                let start=i
                while(i<s.size && s[i]!=b','){
                    if(s[i]<32 || s[i]==b'"'){throw IllegalArgumentException("Invalid CSV field")}
                    i++
                }
                if(i==start){throw IllegalArgumentException("Empty CSV field")}
                field=s[start..i]
            }
            for(r in field.runes()){
                let code=UInt32(r)
                if((code<32 && code!=10 && code!=13) || (code>=127 && code<160) || code==65534 || code==65535){
                    throw IllegalArgumentException("Invalid CSV character")
                }
            }
            let trimmed=if(fields.size<2){mermaidEncodeEntityCodes(field.trimAscii())}else{field.trimAscii()}
            if(fields.size<2){
                for(r in mermaidDecodeEntities(trimmed).runes()){
                    let code=UInt32(r)
                    if((code<32 && code!=9 && code!=10 && code!=13) || code==65534 || code==65535){
                        throw IllegalArgumentException("Invalid XML character in node name")
                    }
                }
            }
            fields.add(trimmed)
            if(i==s.size){break}
            if(s[i]!=b',' || i+1==s.size){throw IllegalArgumentException("Expected CSV field")}
            i++
        }
        if(fields.size!=3){throw IllegalArgumentException("Expected source,target,value")}
        let token=sankeyNumber.find(fields[2]) ?? throw IllegalArgumentException("Expected a number")
        let value=Float64.parse(token.matchString())
        if(value.isInf() || value.isNaN()){throw IllegalArgumentException("Expected finite flow")}
        let a=data.node(fields[0]);let b=data.node(fields[1]);let k=data.links.size
        data.nodes[a].outgoing.add(k);data.nodes[b].incoming.add(k)
        data.links.add(SankeyLink(a,b,max(0.0,value)))
    }
    return data
}
