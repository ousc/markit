// Four upstream notations share a rule tree once their operator precedence is resolved.
package mermaid4cj
import mermaid4cj.core.*
import std.collection.ArrayList
import std.convert.*
import std.regex.Regex

internal class RailNode {
    init(kind:String,value:String){this(kind,value,Array<RailNode>(),1.0,1.0)}
    init(kind:String,value:String,children:Array<RailNode>){this(kind,value,children,1.0,1.0)}
    RailNode(let kind:String,let value:String,let children:Array<RailNode>,let low:Float64,let high:Float64){}
}
internal class RailModel {
    RailModel(var title:String){}
    let rules=ArrayList<(String,RailNode)>()
    var accTitle:?String=None
    var accTitleSpan:?MermaidSourceSpan=None
    var description:?String=None
    var descriptionSpan:?MermaidSourceSpan=None
}
private let railIdent=Regex("^[A-Za-z_][A-Za-z0-9_-]*")
private let railAbnfIdent=Regex("^[A-Za-z][A-Za-z0-9-]*")
private let railRepeat=Regex("^(?:[0-9]*\\*[0-9]*|[0-9]+)")
private let railNumVal=Regex("^%[xXdDbB][0-9A-Fa-f]+(?:[-.][0-9A-Fa-f]+)*")
private let railSpaces=Regex("[\\t ]{2,}")
internal func railSingle(s:String):String{return railSpaces.replaceAll(s.trimAscii()," ")}
internal func railDescription(s:String):String{
    let lines=ArrayList<String>()
    for(line in s.split("\n")){let clean=railSingle(line);if(!clean.isEmpty()){lines.add(clean)}}
    return String.join(lines.toArray(),delimiter:"\n")
}
private func railList(kind:String,nodes:ArrayList<RailNode>):RailNode{
    if(nodes.isEmpty()){throw IllegalArgumentException("Expected grammar expression")}
    return if(nodes.size==1){nodes[0]}else{RailNode(kind,"",nodes.toArray())}
}
private class RailFrame {
    RailFrame(let open:String,let close:String,let prefix:String){}
    let choices=ArrayList<RailNode>()
    var terms=ArrayList<RailNode>()
    var except=false
    func endSequence():Unit {
        choices.add(railList("sequence",terms))
        terms=ArrayList<RailNode>()
    }
}
private class RailParser{
    RailParser(let form:String,let src:String){}
    var pos:Int64=0
    var token=""
    var value=""
    func advance():Unit{
        token="";value=""
        while(pos<src.size){
            let b=src[pos]
            if(b==b' ' || b==b'\t' || b==b'\r' || b==b'\n'){pos++;continue}
            let p=pos
            if(b==b'%' && p+1<src.size && src[p+1]==b'%'){pos=src.indexOf("\n",p) ?? src.size;continue}
            if(form=="peg" && b==b'#'){pos=src.indexOf("\n",p) ?? src.size;continue}
            if((form=="ir" || form=="ebnf") && b==b'/' && p+1<src.size && src[p+1]==b'*'){
                pos=(src.indexOf("*/",p+2) ?? throw IllegalArgumentException("Unclosed comment"))+2;continue
            }
            if(form=="ebnf" && b==b'(' && p+1<src.size && src[p+1]==b'*'){
                pos=(src.indexOf("*)",p+2) ?? throw IllegalArgumentException("Unclosed comment"))+2;continue
            }
            if(form=="abnf" && b==b';'){
                let e=src.indexOf("\n",p) ?? src.size
                if(e>p+1){pos=e;continue}
            }
            if(b==b'"' || b==b'\''){
                let out=StringBuilder();pos++
                var start=pos
                while(pos<src.size && src[pos]!=b){
                    if(form!="abnf" && src[pos]==b'\\' && pos+1<src.size){
                        out.append(src[start..pos]);pos++
                        match(src[pos]){case b'n'=>out.append("\n");case b'r'=>out.append("\r");case b't'=>out.append("\t");case _=>out.append(src[pos..pos+1])}
                        pos++;start=pos
                    }else{pos++}
                }
                if(pos==src.size || (form=="abnf" && b!=b'"')){throw IllegalArgumentException("Expected a quoted terminal")}
                out.append(src[start..pos]);pos++;token="string";value=out.toString();return
            }
            if(form=="ebnf" && b==b'?'){
                let e=src.indexOf("?",p+1) ?? -1
                if(e>p+1 && !src[p+1..e].contains(";") && !src[p+1..e].trimAscii().isEmpty()){
                    token="special";value=src[p+1..e].trimAscii();pos=e+1;return
                }
            }
            for(op in ["::=","<-"] where src[p..].startsWith(op)){token=op;pos+=op.size;return}
            if(form=="abnf" && (b==b'*' || b>=b'0' && b<=b'9')){
                let s=railRepeat.find(src[p..]).getOrThrow().matchString();pos+=s.size;token="count";value=s;return
            }
            if(form=="abnf" && b==b'%'){let s=railNumVal.find(src[p..]).getOrThrow().matchString();pos+=s.size;token="numval";value=s;return}
            let ident=if(form=="abnf"){railAbnfIdent}else{railIdent}
            if(let Some(m)<-ident.find(src[p..])){
                value=m.matchString();pos+=value.size;token="id";return
            }
            if(b>127){throw IllegalArgumentException("Unexpected grammar character")}
            token=src[pos..pos+1];pos++;return
        }
        token="eof"
    }
    func expect(k:String):String{if(token!=k){throw IllegalArgumentException("Expected "+k+", got "+token)};let v=value;advance();return v}
    func ir():RailNode{
        let stack=ArrayList<RailFrame>()
        while(true){
            let kw=expect("id");expect("(")
            if(!["terminal","nonterminal","special"].contains(kw)){
                if(!["sequence","choice","optional","oneOrMore","zeroOrMore"].contains(kw)){throw IllegalArgumentException("Invalid constructor "+kw)}
                stack.add(RailFrame(kw,")",""));continue
            }
            var node=RailNode(kw,expect("string"));expect(")")
            while(true){
                if(stack.isEmpty()){return node}
                let frame=stack[stack.size-1]
                frame.terms.add(node)
                let list=frame.open=="sequence" || frame.open=="choice"
                if(list && token==","){advance();break}
                expect(")");stack.remove(at:stack.size-1)
                node=if(list){railList(frame.open,frame.terms)}else{
                    RailNode(if(frame.open=="optional"){"optional"}else{"repeat"},"",[node],if(frame.open=="oneOrMore"){1.0}else{0.0},-1.0)
                }
            }
        }
        throw IllegalArgumentException("Expected grammar expression")
    }
    private func applyPrefix(node:RailNode,prefix:String):RailNode{
        if(prefix.isEmpty()){return node}
        if(form=="abnf"){
            let star=prefix.indexOf("*") ?? -1
            let number={s:String=>Float64.tryParse(s) ?? Float64.Inf}
            let lo=if(star<0){number(prefix)}else if(star==0){0.0}else{number(prefix[..star])}
            let hi=if(star<0){lo}else if(star+1==prefix.size){Float64.Inf}else{number(prefix[star+1..])}
            return RailNode(if(lo==0.0 && hi==1.0){"optional"}else{"repeat"},"",[node],lo,hi)
        }
        let label=if(node.kind=="terminal"){"\""+node.value+"\""}else if(node.kind=="nonterminal" || node.kind=="special"){node.value}else{"(...)"}
        return RailNode("special",prefix+label)
    }
    func expr():RailNode{
        let stack=ArrayList<RailFrame>([RailFrame("",";","")])
        let alt=if(form=="ebnf"){"|"}else{"/"}
        while(true){
            var prefix=""
            if(form=="abnf" && token=="count"){prefix=value;advance()}
            if(form=="peg" && (token=="!" || token=="&")){prefix=token;advance()}
            let k=token;let v=value;advance()
            if(k=="(" || k=="[" && form!="peg" || k=="{" && form=="ebnf"){
                stack.add(RailFrame(k,if(k=="("){")"}else if(k=="["){"]"}else{"}"},prefix));continue
            }
            var node=match(k){
                case "string" | "numval"=>RailNode("terminal",v)
                case "id"=>RailNode("nonterminal",v)
                case "special"=>RailNode("special",v)
                case "."=>if(form=="peg"){RailNode("special",".")}else{throw IllegalArgumentException("Unexpected '.'")}
                case _=>throw IllegalArgumentException("Expected grammar term, got "+k)
            }
            while(true){
                let frame=stack[stack.size-1]
                if(frame.except){
                    frame.except=false
                    node=RailNode("sequence","",[frame.terms.remove(at:frame.terms.size-1),RailNode("terminal","-"),node])
                }
                while(form!="abnf" && ["?","+","*"].contains(token)){
                    let op=token;advance()
                    node=RailNode(if(op=="?"){"optional"}else{"repeat"},"",[node],if(op=="+"){1.0}else{0.0},-1.0)
                    if(form=="peg"){break}
                }
                frame.terms.add(applyPrefix(node,prefix))
                if(token==frame.close){
                    frame.endSequence()
                    node=railList("choice",frame.choices)
                    if(stack.size==1){return node}
                    advance();stack.remove(at:stack.size-1)
                    if(frame.open!="("){node=RailNode(if(frame.open=="["){"optional"}else{"repeat"},"",[node],0.0,-1.0)}
                    prefix=frame.prefix;continue
                }
                if(token==alt){advance();frame.endSequence()}
                else if(token=="," && form=="ebnf"){advance()}
                else if(token=="-" && form=="ebnf"){advance();frame.except=true}
                break
            }
        }
        throw IllegalArgumentException("Expected grammar expression")
    }
}
internal func railParse(ctx:MermaidSourceContext):RailModel {
    let model=RailModel(ctx.metadata.title ?? "")
    let body=StringBuilder();var form="";var started=false
    var at:Int64=0;var descriptionStart:Int64= -1;var description=StringBuilder()
    for(line in ctx.body.split("\n",removeEmpty:false)){
        let lineStart=at;at+=line.size+1
        var s=line.trimAscii()
        if(s.isEmpty() || s.startsWith("%%")){continue}
        if(form.isEmpty()){
            let header=railIdent.find(s).getOrThrow().matchString()
            form=match(header){case "railroad-beta"=>"ir";case "railroad-abnf-beta"=>"abnf";case "railroad-peg-beta"=>"peg";case "railroad-ebnf-beta"=>"ebnf";case _=>throw IllegalArgumentException("Unknown railroad notation")}
            s=s[header.size..].trimAsciiStart()
            if(s.isEmpty()){continue}
        }
        if(!started && (descriptionStart>=0 || s.startsWith("accDescr") && s[8..].trimAsciiStart().startsWith("{"))){
            if(descriptionStart<0){descriptionStart=lineStart+(line.indexOf("accDescr") ?? 0);s=s[(s.indexOf("{") ?? 0)+1..]}
            let close=s.indexOf("}") ?? -1
            if(close<0){description.append(s+"\n");continue}
            description.append(s[..close]);model.description=railDescription(description.toString())
            model.descriptionSpan=ctx.originalSpan(descriptionStart,lineStart+line.size)
            descriptionStart= -1;description=StringBuilder();s=s[close+1..].trimAsciiStart()
            if(s.isEmpty()){continue}
        }
        if(!started && (s.startsWith("title ") || s=="title")){
            let end=s.indexOf("%%") ?? s.size
            var title=railSingle(s[min(end,5)..end])
            if(title.size>=2 && (title.startsWith("\"") && title.endsWith("\"") || title.startsWith("'") && title.endsWith("'"))){
                if(form=="abnf"){title=title[1..title.size-1]}
                else{let parser=RailParser(form,title);parser.advance();title=parser.value}
            }
            model.title=title
        }else if(!started && (s.startsWith("accTitle:") || s.startsWith("accDescr:"))){
            let end=s.indexOf("%%") ?? s.size
            let span=ctx.originalSpan(lineStart+(line.indexOf(s) ?? 0),lineStart+line.size)
            if(s.startsWith("accTitle:")){model.accTitle=railSingle(s[9..end]);model.accTitleSpan=span}
            else{model.description=railSingle(s[9..end]);model.descriptionSpan=span}
        }
        else{body.append(s+"\n");started=true}
    }
    if(descriptionStart>=0){throw IllegalArgumentException("Unclosed accessibility description")}
    let p=RailParser(form,body.toString());p.advance()
    while(p.token!="eof"){
        let name=p.expect("id")
        if(form=="peg"){p.expect("<-")}else if(form=="ebnf" && p.token=="::="){p.advance()}else{p.expect("=")}
        let node=if(form=="ir"){p.ir()}else{p.expr()}
        p.expect(";");model.rules.add((name,node))
    }
    return model
}
