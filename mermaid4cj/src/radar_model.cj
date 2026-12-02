package mermaid4cj

import mermaid4cj.core.*
import std.collection.{ArrayList,HashMap}
import std.convert.*
import std.regex.Regex

internal class RadarSeries {
    RadarSeries(let name:String,let label:String){}
    let values=ArrayList<Float64>()
    let named=HashMap<String,Float64>()
}
internal class RadarModel {
    RadarModel(var title:String){}
    let axes=ArrayList<RadarSeries>()
    let curves=ArrayList<RadarSeries>()
    var ticks=5.0
    var minimum=0.0
    var maximum:?Float64=None
    var polygon=false
    var legend=true
}
private let radarWord=Regex("^[a-zA-Z_](?:[a-zA-Z0-9_-]*[a-zA-Z0-9_])?$")
private let radarNumber=Regex("^(?:0|[1-9][0-9]*|[0-9]+\\.[0-9]+)$")
private class RadarReader {
    let tokens=ArrayList<String>()
    var at:Int64=0
    RadarReader(body:String){
        var description=false
        for(raw in body.split("\n",removeEmpty:false)){
            let line=raw.trimAscii()
            if(description){description = !line.contains("}");continue}
            if(line.startsWith("accDescr {")){description = !line.contains("}");continue}
            if(line.startsWith("accTitle:") || line.startsWith("accDescr:")){continue}
            if(line=="title" || line.startsWith("title ") || line.startsWith("title\t")){
                let end=line.indexOf("%%") ?? line.size
                tokens.add("title");tokens.add(line[5..end].trimAscii());tokens.add("\n");continue
            }
            var i:Int64=0
            while(i<line.size){
                let b=line[i]
                if(b==b' ' || b==b'\t'){i++;continue}
                if(b==b'%' && i+1<line.size && line[i+1]==b'%'){break}
                let start=i
                if(b==34 || b==39){
                    i++
                    while(i<line.size && line[i]!=b){if(line[i]==92){i++};i++}
                    if(i>=line.size){throw IllegalArgumentException("Unclosed radar label")}
                    i++
                }else if([b'[',b']',b'{',b'}',b':',b','].contains(b)){i++}
                else{
                    while(i<line.size && ![b' ',b'\t',b'[',b']',b'{',b'}',b':',b',',b'%',34u8,39u8].contains(line[i])){i++}
                    if(i==start){throw IllegalArgumentException("Unexpected radar token")}
                }
                tokens.add(line[start..i])
            }
            tokens.add("\n")
        }
    }
    func peek():String{return if(at<tokens.size){tokens[at]}else{""}}
    func take():String{if(at>=tokens.size){throw IllegalArgumentException("Unexpected end of radar input")};at++;return tokens[at-1]}
    func accept(s:String):Bool{if(peek()!=s){return false};at++;return true}
    func expect(s:String):Unit{if(!accept(s)){throw IllegalArgumentException("Expected "+s)}}
    func lines():Unit{while(accept("\n")){}}
    func ident():String{
        let id=take()
        if(!radarWord.find(id).isSome() || ["axis","curve","max","min","ticks","graticule","polygon","circle","showLegend","true","false"].contains(id)){throw IllegalArgumentException("Expected radar identifier")}
        return id
    }
    func number():Float64{let s=take();if(!radarNumber.find(s).isSome()){throw IllegalArgumentException("Expected radar number")};return Float64.parse(s)}
    func series():RadarSeries{
        let id=ident()
        if(!accept("[")){return RadarSeries(id,id)}
        let s=take()
        if(s.size<2 || (s[0]!=34 && s[0]!=39)){throw IllegalArgumentException("Expected quoted radar label")}
        expect("]")
        let chars=s[1..s.size-1].toRuneArray()
        let label=StringBuilder()
        var escaped=false
        for(ch in chars){
            if(escaped){
                label.append(match(ch){
                    case r'n'=>r'\n';case r'r'=>r'\r';case r't'=>r'\t'
                    case r'b'=>r'\u{0008}';case r'f'=>r'\u{000c}';case r'v'=>r'\u{000b}';case r'0'=>r'\u{0000}'
                    case _=>ch
                })
                escaped=false
            }else if(ch==r'\\'){escaped=true}else{label.append(ch)}
        }
        return RadarSeries(id,label.toString())
    }
    func read(title:String):RadarModel{
        let m=RadarModel(title)
        lines();expect("radar-beta");accept(":");lines()
        while(at<tokens.size){
            let kind=take()
            match(kind){
                case "title"=>
                    let value=take()
                    m.title=if(value.isEmpty()){title}else{value}
                case "axis" | "curve"=>
                    while(true){
                        let entry=series()
                        if(kind=="axis"){m.axes.add(entry)}else{
                            expect("{");lines()
                            let named = !radarNumber.find(peek()).isSome()
                            while(true){
                                if(named){let key=ident();accept(":");let v=number();if(!entry.named.contains(key)){entry.named[key]=v}}
                                else{entry.values.add(number())}
                                if(!accept(",")){break};lines()
                            }
                            lines();expect("}");m.curves.add(entry)
                        }
                        if(!accept(",")){break}
                    }
                case "min"=>m.minimum=number()
                case "max"=>m.maximum=Some(number())
                case "ticks"=>m.ticks=min(32.0,number())
                case "graticule"=>if(accept("circle")){m.polygon=false}else{expect("polygon");m.polygon=true}
                case "showLegend"=>if(accept("true")){m.legend=true}else{expect("false");m.legend=false}
                case _=>throw IllegalArgumentException("Unexpected radar statement "+kind)
            }
            if(["min","max","ticks","graticule","showLegend"].contains(kind) && accept(",") &&
                !["min","max","ticks","graticule","showLegend"].contains(peek())){throw IllegalArgumentException("Expected radar option")}
            lines()
        }
        for(c in m.curves where !c.named.isEmpty()){
            if(m.axes.isEmpty()){throw IllegalArgumentException("Expected radar axes")}
            for(axis in m.axes){if(let Some(v)<-c.named.get(axis.name)){c.values.add(v)}else{throw IllegalArgumentException("Missing entry for axis "+axis.label)}}
        }
        return m
    }
}
internal func radarModel(c:MermaidSourceContext):RadarModel{return RadarReader(c.body).read(c.metadata.title ?? "")}
