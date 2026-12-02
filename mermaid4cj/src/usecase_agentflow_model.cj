// Shared graph model for usecase endpoints and the agentflow compound graph.
package mermaid4cj

import std.collection.{ArrayList,HashMap,HashSet}
import std.regex.{Regex, RegexFlag}
import std.convert.*
import mermaid4cj.parser.flowMetadataShape

internal class RelEntity {
    RelEntity(let id:String,var kind:String,var title:String) {}
    var parent=""
    var direction=""
    var href=""
    var hrefTarget=""
    var tooltip=""
    var stereotype=""
    var business=false
    var icon=""
    var subtype=""
    var md=false
    let jsonRows=ArrayList<(String,String)>()
    var declared=false
    var collapsed=false
    let classes=ArrayList<String>()
    var styles=""
}
internal class RelLink {
    var minlen:Int64=1
    var animation=""
    var animate=false
    let classes=ArrayList<String>()
    var styles=""
    RelLink(let id:String,let a:String,let b:String,let kind:String,let label:String,let marker:String) {}
}
internal class RelModel {
    RelModel(let agent:Bool) {dir=if(agent){"TB"}else{"LR"}}
    var dir:String
    let generatedIds=HashSet<String>()
    let styledIds=HashSet<String>()
    let usecaseStyles=ArrayList<(String,String,String)>()
    var anonymousEdges:Int64=0
    var noteCount:Int64=0
    var flowCount:Int64=0
    let closedFlows=ArrayList<String>()
    let members=HashMap<String,ArrayList<String>>()
    let globals=HashSet<String>()
    let explicitEdges=HashSet<String>()
    let order=ArrayList<RelEntity>()
    let nodes=HashMap<String,RelEntity>()
    let links=ArrayList<RelLink>()
    let stack=ArrayList<String>()
    let rules=HashMap<String,String>()
    let pairCounts=HashMap<String,Int64>()
    let messages=ArrayList<String>()
    func recordMember(id:String):Unit{
        if(!agent || stack.isEmpty()){return}
        let group=stack[stack.size-1]
        if(group.isEmpty()){globals.add(id);return}
        if(!members.contains(group)){members[group]=ArrayList<String>()}
        members[group].add(id)
    }
    func get(id:String):RelEntity {
        if(let Some(node) <- nodes.get(id)){return node}
        let n=RelEntity(id,if(agent){"task"}else{"ellipse"},id)
        if(!stack.isEmpty()){n.parent=stack[stack.size-1]}
        nodes[id]=n;order.add(n);return n
    }
}
private let relKey=Regex("^[A-Za-z_0-9\\x80-\\x{10ffff}][A-Za-z_0-9.\\-\\x80-\\x{10ffff}]*", [RegexFlag.Unicode])
private let relEdge=Regex("^(?:--\\|>|<\\|--|[<ox]?-{2,}[>ox]?|\\.\\.>|<\\.\\.|-\\.-)")
private let relDigits=Regex("^[0-9]+$")
private func relAtom(s:String,start:Int64):Int64{
    if(start>=s.size){return start}
    if(s[start]==b'"'){return (s.indexOf("\"",start+1) ?? s.size-1)+1}
    if(let Some(m) <- relKey.find(s[start..])){return start+m.matchString().size}
    return start
}
private func relDelimiter(s:String,start:Int64,endChar:UInt8):Int64{
    var quoted=false
    for(i in start+1..s.size){
        if(s[i]==b'"'){quoted = !quoted}
        if(!quoted && s[i]==endChar){return i}
    };throw IllegalArgumentException("Unterminated node label")
}
private func relMeta(s:String,node:RelEntity,m:RelModel):Unit{
    if(m.agent){
        var quoted=false
        for(c in s.toArray()){
            if(c==b'"'){quoted = !quoted}else if(!quoted && c==b'^'){throw IllegalArgumentException("Invalid character in agentflow metadata")}
        }
    }
    for(pair in s.split(",")){
        let at=pair.indexOf(":") ?? -1;if(at<0){continue}
        let key=relUnquote(pair[..at]);let v=relUnquote(pair[at+1..])
        if(!m.agent){usecaseMetadata(node,key,v);continue}
        match(key){
            case "type" => node.subtype=v
            case "business" => node.business=v=="true"
            case "icon" => node.icon=v;node.subtype="icon"
            case "view" => node.collapsed=v=="collapsed"
            case "label" => node.title=v
            case "shape" =>
                if(m.agent){
                    node.kind=match(v){
                        case "task" | "tool" | "input" | "decision" | "refdoc" | "action" | "connector"=>v
                        case "subroutine" | "subprocess" | "subproc" | "framed-rectangle"=>"tool"
                        case "diamond"=>"decision";case "hexagon" | "hex"=>"action"
                        case "lean-right"=>"input";case "lin-doc" | "lined-document"=>"refdoc"
                        case "round"=>"task"
                        case _ =>
                            if(v!=v.toAsciiLower() || v.contains("_") ||
                                (flowMetadataShape(v).isNone() && !["constructor","state","choice","note","composite","icon"].contains(v))){
                                throw IllegalArgumentException("No such shape: "+v)
                            }
                            m.messages.add("Unsupported agentflow shape "+v+", using rounded task"); "task"
                    }
                }
            case _=>()
        }
    }
}
private func relParseNode(s:String,m:RelModel,kind:String): (RelEntity,String){
    let first=if(m.agent && s.startsWith("$")){relAtom(s,1)}else{relAtom(s,0)}
    if(first==0){throw IllegalArgumentException("Expected node id")}
    let bare=relUnquote(s[..first])
    let quotedId=s[0]==b'"'
    let id=if(!m.agent && quotedId){usecaseGeneratedId(bare)}else if(kind=="boundary" || quotedId){bare.replace(" ","_")}else{bare}
    if(!m.agent && quotedId){
        if(m.nodes.contains(id) && (!kind.isEmpty() || (s[first..].trimAscii().isEmpty() && m.nodes[id].title!=bare))){throw IllegalArgumentException("Generated ID collision: "+id)}
        m.generatedIds.add(id)
    }else if(!m.agent && m.generatedIds.contains(id) && (kind!="" || s[first..].trimAsciiStart().startsWith("("))){
        throw IllegalArgumentException("Generated ID collision: "+id)
    }
    m.recordMember(id)
    let n=m.get(id);var tail=s[first..].trimAsciiStart()
    if(!kind.isEmpty()){n.kind=kind;n.declared=true;if(!m.stack.isEmpty()){n.parent=m.stack[m.stack.size-1]}}
    if(s[0]==b'"'){n.title=bare}
    if(m.agent && kind=="flow"){n.title=""}
    if(m.agent){
        for((open,close,shape) in [("(((",")))","doublecircle"),("((", "))","circle"),("([","])","stadium"),("[(",")]","cylinder"),(">","]","odd")]){
            if(!tail.startsWith(open)){continue}
            var quoted=false;var end= -1
            for(i in open.size..tail.size){
                if(tail[i]==b'"'){quoted = !quoted}
                if(!quoted && tail[i..].startsWith(close)){end=i;break}
            }
            if(end<0){throw IllegalArgumentException("Unterminated node label")}
            n.title=relUnquote(tail[open.size..end]);n.kind="task"
            m.messages.add("shape \""+shape+"\" was removed in v0.8.1, using \"roundedRect\"")
            tail=tail[end+close.size..].trimAsciiStart();break
        }
    }
    if(!tail.isEmpty() && (tail[0]==b'(' || tail[0]==b'[' || (m.agent && tail[0]==b'{'))){
        let ch=tail[0];let close=relDelimiter(tail,0,if(ch==b'('){b')'}else if(ch==b'{'){b'}'}else{b']'})
        var rawLabel=tail[1..close]
        if(m.agent && !rawLabel.trimAsciiStart().startsWith("\"") && rawLabel.contains("%")){throw IllegalArgumentException("Invalid percent in unquoted label")}
        if(m.agent && rawLabel.size>=2 && ch==b'[' && rawLabel[0]==b'/' && rawLabel[rawLabel.size-1]==b'/'){
            rawLabel=rawLabel[1..rawLabel.size-1];n.kind="input";n.subtype="bracket-input"
        }else if(m.agent && rawLabel.size>=2 && ch==b'(' && rawLabel[0]==b'-' && rawLabel[rawLabel.size-1]==b'-'){
            rawLabel=rawLabel[1..rawLabel.size-1]
        }
        let label=relUnquote(rawLabel)
        n.md=label.size>=2 && label[0]==96 && label[label.size-1]==96
        n.title=if(n.md){label[1..label.size-1]}else{label}
        if(n.kind=="ellipse" && ch==b'['){n.kind="box"}else if(m.agent && ch==b'{'){n.kind="decision"}
        tail=tail[close+1..].trimAsciiStart()
    }
    while(!tail.isEmpty()){
        if(tail.startsWith("@{")){
            if(!m.agent && !n.classes.isEmpty() && kind=="boundary"){throw IllegalArgumentException("Expected metadata before boundary class")}
            let end=relDelimiter(tail,1,b'}')
            relMeta(tail[2..end],n,m);tail=tail[end+1..].trimAsciiStart()
        }else if(tail.startsWith("<<")){
            let z=tail.indexOf(">>",2) ?? -1;if(z<0){throw IllegalArgumentException("Expected closing stereotype")}
            n.stereotype=tail[2..z];tail=tail[z+2..].trimAsciiStart()
        }else if(tail.startsWith(":::")){
            let stop=relAtom(tail,3)
            if(stop==3){throw IllegalArgumentException("Expected class name")}
            n.classes.add(tail[3..stop]);tail=tail[stop..].trimAsciiStart()
        }else{break}
    };return(n,tail)
}
private func relGroup(s:String,m:RelModel,kind:String):(ArrayList<RelEntity>,String){
    let group=ArrayList<RelEntity>();var tail=s
    while(true){
        let (n,rest)=relParseNode(tail,m,kind);group.add(n);tail=rest
        if(!(m.agent && tail.startsWith("&") || !m.agent && kind=="actor" && tail.startsWith(","))){break}
        tail=tail[1..].trimAsciiStart()
    };return (group,tail)
}
private func relLine(s:String,m:RelModel):Unit{
    if(!m.agent && s.startsWith("json ")){readUsecaseJson(s,m);return}
    if(m.agent && s=="flow"){
        let id="subGraph"+m.flowCount.toString()
        m.recordMember(id)
        let n=m.get(id);n.kind="flow";n.title="";m.stack.add(id)
        return
    }
    if(s=="end"){
        if(m.stack.isEmpty()){throw IllegalArgumentException("Unexpected end")}
        if(m.agent && !m.stack[m.stack.size-1].isEmpty()){m.flowCount++;m.closedFlows.add(m.stack[m.stack.size-1])}
        m.stack.remove(at:m.stack.size-1);return
    }
    if(s=="global" && m.agent){m.stack.add("");return}
    if(m.agent && s.startsWith("linkStyle ")){
        let rest=s[10..].trimAscii()
        let gap=rest.indexOf(" ") ?? throw IllegalArgumentException("Expected link style")
        for(key in rest[..gap].split(",")){
            if(key=="default"){for(link in m.links){link.styles=rest[gap+1..]}}
            else{
                let i=Int64.tryParse(key) ?? throw IllegalArgumentException("Invalid link index")
                if(i<0 || i>=m.links.size){throw IllegalArgumentException("Unknown link index")}
                m.links[i].styles=rest[gap+1..]
            }
        };return
    }
    if(s.startsWith("direction ")){
        let direction=s[10..].trimAscii()
        if(!["TB","TD","LR","RL","BT"].contains(direction)){throw IllegalArgumentException("Invalid direction")}
        if(m.stack.isEmpty()){m.dir=direction}
        else if(m.agent && !m.stack[m.stack.size-1].isEmpty()){m.nodes[m.stack[m.stack.size-1]].direction=direction}
        return
    }
    for(style in ["classDef","class","style"] where s.startsWith(style+" ")){
        let rest=s[style.size+1..].trimAscii();let split=rest.indexOf(" ") ?? -1
        if(split<1){throw IllegalArgumentException("Expected style value")}
        for(id in rest[..split].split(",")){
            let value=rest[split+1..].trimAscii()
            if(!m.agent && style!="classDef"){m.styledIds.add(id)}
            if(style=="classDef"){m.rules[id]=value}
            else if(!m.agent){m.usecaseStyles.add((id,style,value))}
            else if(let Some(n) <- m.nodes.get(id)){if(style=="class"){n.classes.add(value)}else{n.styles=value}}
        };return
    }
    if(m.agent && s.startsWith("click ")){agentClick(s[6..].trimAsciiStart(),m);return}
    if(!m.agent && usecaseEdgeMetadata(s,m)){return}
    if(m.agent){
        let at=s.indexOf("@{") ?? -1
        if(at>0 && m.explicitEdges.contains(s[..at].trimAscii())){return}
    }
    var kind="";var body=s
    for((word,k) in [("actor","actor"),("systemBoundary","boundary"),("flow","flow"),("connector","connector")]){
        if(s.startsWith(word+" ")){kind=k;body=s[word.size+1..].trimAscii();break}
    }
    if(!m.agent && s.startsWith("note for ")){
        let target=s[9..].trimAscii();let end=relAtom(target,0)
        if(end==0){throw IllegalArgumentException("Expected note target")}
        let id="note-"+m.noteCount.toString();m.noteCount++
        let n=m.get(id);n.kind="note";let note=relUnquote(target[end..])
        n.md=note.size>=2 && note[0]==96 && note[note.size-1]==96
        n.title=if(n.md){note[1..note.size-1]}else{note}
        m.links.add(RelLink(id+"-edge",id,target[..end],"note","","none"));return
    }
    let (group,left)=relGroup(body,m,kind)
    if(!m.agent && !m.stack.isEmpty() && !left.isEmpty()){throw IllegalArgumentException("Relationship in system boundary")}
    if(m.agent && !m.stack.isEmpty() && m.stack[m.stack.size-1].isEmpty()){
        for(node in group){node.parent=""}
    }
    if(kind=="boundary" || kind=="flow"){m.stack.add(group[0].id)}
    var from=group;var tail=left
    while(!tail.isEmpty()){
        var explicitId=""
        let idEnd=relAtom(tail,0)
        if(idEnd>0 && idEnd<tail.size && tail[idEnd]==b'@'){explicitId=tail[..idEnd];tail=tail[idEnd+1..]}
        let matchEdge=relEdge.find(tail)
        if(matchEdge.isNone()){throw IllegalArgumentException("Expected relationship at "+tail)}
        var token=matchEdge.getOrThrow().matchString();tail=tail[token.size..].trimAsciiStart()
        var label=""
        if(token=="--"){
            let end=tail.indexOf("--") ?? -1
            if(end>=0){label=relUnquote(tail[..end]);tail=tail[end..];let next=relEdge.find(tail).getOrThrow().matchString();token=next;tail=tail[next.size..].trimAsciiStart()}
        }
        if(tail.startsWith("|")){let end=tail.indexOf("|",1) ?? -1;if(end<0){throw IllegalArgumentException("Expected closing edge label")};label=tail[1..end];tail=tail[end+1..].trimAsciiStart()}
        var semantic=if(m.agent){if(token=="-.-"){"reference"}else if(token.endsWith("x")){"failure"}else{"sequence"}}else{if(token.contains("|")){"generalization"}else{"association"}}
        if(tail.startsWith(":")){tail=tail[1..].trimAsciiStart();let pos=tail.indexOf(" ") ?? -1;if(pos<1){throw IllegalArgumentException("Expected semantic relationship")};semantic=if(m.agent){tail[..pos]}else{tail[..pos].toAsciiLower()};label=semantic;tail=tail[pos+1..].trimAsciiStart()}
        if(m.agent && tail=="call"){throw IllegalArgumentException("Expected node id, got callback name")}
        let (to,rest)=relGroup(tail,m,"")
        if(m.agent && !m.stack.isEmpty() && m.stack[m.stack.size-1].isEmpty()){for(node in to){node.parent=""}}
        for(a in from){for(b in to){
            let key=a.id+"_"+b.id;let index=m.pairCounts.get(key) ?? 0;m.pairCounts[key]=index+1
            let id=if(!explicitId.isEmpty()){explicitId}else if(m.agent){"L_"+key+"_"+index.toString()}else{let id="edge-"+m.anonymousEdges.toString();m.anonymousEdges++;id}
            if(!explicitId.isEmpty()){m.explicitEdges.add(explicitId)}
            let marker=if(!m.agent && semantic=="generalization"){"extension"}else if(token.endsWith(">")){"point"}else if(token.startsWith("<")){"reverse"}else if(token.endsWith("x")){"cross"}else if(token.endsWith("o")){"circle"}else if(!m.agent && token.startsWith("o")){"reverse-circle"}else if(!m.agent && token.startsWith("x")){"reverse-cross"}else{"none"}
            let link=RelLink(id,a.id,b.id,semantic,label,marker)
            if(!m.agent && semantic=="association" && ["none","point","reverse"].contains(marker)){
                link.minlen=max(1,token.replace("<","").replace(">","").size-1)
            }
            m.links.add(link)
        }}
        from=to;tail=rest
    }
}
internal func parseRel(source:String,agent:Bool):RelModel{
    let m=RelModel(agent);var header=false;var desc=false;var pending="";var quoted=false
    var braces:Int64=0;var brackets:Int64=0
    for(raw in source.split("\n",removeEmpty:false)){
        var line=raw.trimAscii()
        if(agent && braces>0 && raw[..raw.size-raw.trimAsciiStart().size].contains("\t")){
            throw IllegalArgumentException("Tabs are not allowed for metadata indentation")
        }
        if(desc){desc = !line.contains("}");continue}
        if(pending.isEmpty() && (line.isEmpty() || line.startsWith("%%") || line.startsWith("accTitle:") || line.startsWith("accDescr:"))){continue}
        if(line.startsWith("accDescr {")){desc = !line.contains("}");continue}
        if(!header){
            header=true
            if(let Some(comment)<-line.indexOf("%%")){line=line[..comment].trimAsciiEnd()}
            let parts=line.split(" ");if(parts.size>1){m.dir=parts[parts.size-1]};continue
        }
        for(i in 0..line.size){
            let c=line[i]
            if(agent && !quoted && braces==0 && c==b'%' && line[i..].startsWith("%%")){
                line=line[..i].trimAsciiEnd();break
            }
            if(c==b'"'){quoted = !quoted}
            else if(!quoted){
                if(c==b'{'){braces++}else if(c==b'}' && braces>0){braces--}
                if(agent && braces==0){
                    if(c==b'[' || c==b'('){brackets++}else if((c==b']' || c==b')') && brackets>0){brackets--}
                }
            }
        }
        pending+=if(pending.isEmpty()){line}else{"\n"+line}
        if(quoted || braces>0 || brackets>0){continue}
        relLine(pending,m);pending=""
    }
    if(!pending.isEmpty() || !m.stack.isEmpty()){throw IllegalArgumentException("Unclosed diagram declaration")}
    if(agent){resolveAgentGroups(m)}else{validateUsecase(m)}
    return m
}

private func agentClick(s:String,m:RelModel):Unit{
    let gap=s.indexOf(" ") ?? throw IllegalArgumentException("Missing click target")
    let ids=s[..gap].split(",");var rest=s[gap..].trimAsciiStart()
    if(rest.startsWith("href ")){rest=rest[5..].trimAsciiStart()}
    var href="";var title="";var target=""
    if(rest.startsWith("\"")){
        let end=relAtom(rest,0);href=relUnquote(rest[..end]);rest=rest[end..].trimAsciiStart()
    }else{
        if(rest.startsWith("call ")){rest=rest[5..].trimAsciiStart()}
        let next=rest.indexOf("\"") ?? rest.size
        if(rest[..next].trimAscii().isEmpty()){throw IllegalArgumentException("Missing callback name")}
        rest=rest[next..]
    }
    if(rest.startsWith("\"")){let end=relAtom(rest,0);title=relUnquote(rest[..end]);rest=rest[end..].trimAsciiStart()}
    if(!rest.isEmpty()){
        if(!["_self","_blank","_parent","_top"].contains(rest)){throw IllegalArgumentException("Invalid click target")}
        target=rest
    }
    for(id in ids){
        if(let Some(n)<-m.nodes.get(id)){
            n.href=href;n.hrefTarget=target;n.tooltip=title
            if(!n.classes.contains("clickable")){n.classes.add("clickable")}
        }
    }
}

private func agentFlowDirections(m:RelModel):Unit{
    if(!m.order.iterator().any({n=>!n.direction.isEmpty()})){return}
    let ancestors={id:String=>
        let set=HashSet<String>();var p=m.nodes[id].parent
        while(!p.isEmpty() && !set.contains(p)){set.add(p);p=m.nodes[p].parent};set
    }
    for(e in m.links where e.a!=e.b && m.nodes.contains(e.a) && m.nodes.contains(e.b)){
        let a=ancestors(e.a);let b=ancestors(e.b)
        for(g in a where !b.contains(g)){m.nodes[g].direction=""}
        for(g in b where !a.contains(g)){m.nodes[g].direction=""}
    }
}

private func resolveAgentGroups(m:RelModel):Unit{
    for(n in m.order){n.parent=""}
    let assigned=HashSet<String>()
    let pairs=ArrayList<(String,String)>()
    let childrenOf=HashMap<String,ArrayList<String>>()
    for(group in m.closedFlows){
        if(!childrenOf.contains(group)){childrenOf[group]=ArrayList<String>()}
        if(let Some(children)<-m.members.get(group)){
            for(id in children where id!=group && !m.globals.contains(id) && !assigned.contains(id)){
                assigned.add(id);pairs.add((id,group));childrenOf[group].add(id)
            }
        }
    }
    let hidden=HashMap<String,String>()
    for(group in m.closedFlows where m.nodes[group].collapsed && !hidden.contains(group)){
        let pending=ArrayList<String>();pending.add(group)
        while(!pending.isEmpty()){
            let key=pending.remove(at:pending.size-1)
            if(let Some(children)<-childrenOf.get(key)){
                for(id in children where id!=group && !hidden.contains(id)){
                    hidden[id]=group;pending.add(id)
                }
            }
        }
    }
    for(i in 0..pairs.size){
        let (id,group)=pairs[pairs.size-i-1]
        if(hidden.contains(group) || hidden.contains(id)){continue}
        var p=group
        while(!p.isEmpty() && p!=id){p=m.nodes[p].parent}
        if(p!=id){m.nodes[id].parent=group}
    }
    if(!m.order.iterator().any({node=>node.kind=="flow" && node.collapsed})){agentFlowDirections(m);return}
    let visible=HashMap<String,String>()
    let retained=ArrayList<RelEntity>()
    for(node in m.order){
        var owner=node.id
        while(let Some(up)<-hidden.get(owner)){owner=up}
        visible[node.id]=owner
        if(node.id==owner){retained.add(node)}
    }
    for(node in retained where node.kind=="flow" && node.collapsed){node.kind="collapsed"}
    let links=ArrayList<RelLink>()
    for(edge in m.links){
        let a=visible.get(edge.a) ?? edge.a
        let b=visible.get(edge.b) ?? edge.b
        if(a!=b || edge.a==edge.b){links.add(RelLink(edge.id,a,b,edge.kind,edge.label,edge.marker))}
    }
    m.order.clear();for(n in retained){m.order.add(n)}
    m.links.clear();for(link in links){m.links.add(link)}
    agentFlowDirections(m)
}

private func validateUsecase(model:RelModel):Unit{
    for(id in model.styledIds where !model.nodes.contains(id) && !model.explicitEdges.contains(id)){throw IllegalArgumentException("Unresolved style target "+id)}
    for((id,kind,value) in model.usecaseStyles){
        if(let Some(n) <- model.nodes.get(id)){
            if(kind=="style"){n.styles+=";"+value}else{for(cls in value.split(",") where !n.classes.contains(cls)){n.classes.add(cls)}}
        }else{
            for(link in model.links where link.id==id){
                if(kind=="style"){link.styles+=";"+value}else{for(cls in value.split(",") where !link.classes.contains(cls)){link.classes.add(cls)}}
            }
        }
    }
    for(node in model.order){
        if(node.business && node.kind=="actor" && (!node.icon.isEmpty() || node.subtype=="awesome")){
            throw IllegalArgumentException("Business actor '"+node.id+"' must use normal or hollow geometry")
        }
        if(node.kind=="box" && node.business){
            throw IllegalArgumentException("Rectangular use case '"+node.id+"' cannot be a business use case")
        }
    }
    let ids=HashMap<String,Bool>()
    for(link in model.links){
        if(ids.contains(link.id)){throw IllegalArgumentException("Duplicate relationship id '"+link.id+"'")}
        ids[link.id]=true
        let target=model.nodes.get(link.b)
        if(target.isNone()){throw IllegalArgumentException("Unresolved target '"+link.b+"'")}
        let dst=target.getOrThrow().kind
        let src=model.nodes[link.a].kind
        if((src=="json" || dst=="json") && (link.kind!="association" || !["point","reverse","none"].contains(link.marker))){
            throw IllegalArgumentException("Invalid JSON relationship")
        }
        if(dst=="boundary" || src=="boundary"){throw IllegalArgumentException("Invalid boundary endpoint")}
        let actor=src=="actor" || dst=="actor"
        if(actor && (link.kind=="include" || link.kind=="extend")){
            throw IllegalArgumentException(link.kind+" relationship requires use-case endpoints")
        }
        if(link.kind=="generalization" && ((src=="actor")!=(dst=="actor"))){
            throw IllegalArgumentException("Generalization requires endpoints of the same kind")
        }
    }
}
