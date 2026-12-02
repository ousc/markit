package mermaid4cj
import mermaid4cj.core.*
import mermaid4cj.svg.{familySvgDocument,SvgEscaper}
import std.collection.{ArrayList,HashMap,HashSet}

internal class EmBox {
    EmBox(let id:String,let kind:String,let entity:String,let name:String,let lane:String,let reset:Bool,var data:String,let dataType:String) {}
}
internal class EmRelation { EmRelation(let source:EmBox,let target:EmBox) {} }
internal class EmCard { EmCard(let kind:String,let frame:String,let text:String) {} }
internal class EventModelingModel { EventModelingModel(var title:String) {}
    let boxes=ArrayList<EmBox>(); let relations=ArrayList<EmRelation>(); let cards=ArrayList<EmCard>(); let lanes=ArrayList<String>()
    var accTitle="";var accDescr=""
}
private func emBlock(raw:String):String {
    let a=raw.indexOf("{") ?? -1;let b=raw.lastIndexOf("}") ?? -1
    if(a<0 || b<=a){return ""};let source=raw[a+1..b].replace("\r","").split("\n",removeEmpty:false);var first:Int64=0;var last=source.size
    while(first<last && source[first].trimAscii().isEmpty()){first++};while(last>first && source[last-1].trimAscii().isEmpty()){last--}
    var indent=Int64.Max
    for(k in first..last where !source[k].trimAscii().isEmpty()){indent=min(indent,source[k].size-source[k].trimAsciiStart().size)}
    let out=ArrayList<String>();for(k in first..last){let line=source[k];out.add(if(indent==Int64.Max){line}else{line[min(indent,line.size)..].trimAsciiEnd()})}
    return String.join(out.toArray(),delimiter:"\n")
}
private func emLane(kind:String,entity:String):String {
    let dot=entity.lastIndexOf(".")
    if(kind=="ui" || kind=="pcr" || kind=="processor"){return if(let Some(d)<-dot){"UI/A: "+entity[..d]}else{"UI/Automation"}}
    if(kind=="evt" || kind=="event"){return if(let Some(d)<-dot){"Stream: "+entity[..d]}else{"Events"}}
    return if(let Some(d)<-dot){"C/RM: "+entity[..d]}else{"Command/Read Model"}
}
private func emParts(s:String):Array<String>{
    let out=ArrayList<String>()
    for(v in s.trimAscii().split(" ") where !v.isEmpty()){out.add(v)}
    return out.toArray()
}
internal func parseEventModeling(c:MermaidSourceContext):EventModelingModel {
    if(let Some(title)<-c.metadata.title){for(r in title.runes()){if(UInt32(r)>127){throw IllegalArgumentException("Invalid event modeling title")}}}
    if(c.metadata.accDescription.isSome()){throw IllegalArgumentException("Unsupported accessibility description form")}
    let lines=c.body.replace("\r","").split("\n",removeEmpty:false);var header=false;let m=EventModelingModel(c.metadata.title ?? "")
    let by=HashMap<String,EmBox>();let dataBy=HashMap<String,String>();let references=HashMap<String,String>();let last=ArrayList<EmBox>();var i=0
    while(i<lines.size){var line=lines[i].trimAscii();i++
        if(line.isEmpty() || line.startsWith("%%") || line.startsWith("/*") || line.startsWith("//")){continue}
        if(!header){header=true;if(line.startsWith("eventmodeling")){line=line[13..].trimAscii();if(line.isEmpty()){continue}}}
        if(line.startsWith("title ")){m.title=line[6..].trimAscii();for(r in m.title.runes()){if(UInt32(r)>127){throw IllegalArgumentException("Invalid event modeling title")}};continue}
        if(line.startsWith("accTitle:")){m.accTitle=line[9..].trimAscii();continue}
        if(line.startsWith("accDescr:")){m.accDescr=line[9..].trimAscii();continue}
        if(line.startsWith("accDescr")){throw IllegalArgumentException("Unsupported accessibility description form")}
        if(line.startsWith("entity ")){continue}
        if(line.startsWith("data ") || line.startsWith("note ")){
            let parts=emParts(line)
            if(parts.size<2){throw IllegalArgumentException("Expected event modeling block identifier")}
            var raw=line
            var closed=line.endsWith("}")
            while(!closed && i<lines.size){
                let next=lines[i]
                raw+="\n"+next
                closed=next.trimAsciiEnd()=="}"
                i++
            }
            if(!closed){throw IllegalArgumentException("Expected end of event modeling block")}
            if(parts[0]=="note"){m.cards.add(EmCard("note",parts[1],emBlock(raw)))}
            else if(!dataBy.contains(parts[1])){dataBy[parts[1]]=emBlock(raw)}
            continue
        }
        if(line.startsWith("gwt ")){
            let parts=emParts(line)
            let rows=ArrayList<String>()
            var pos:Int64=2
            for(section in ["given","when","then"]){
                if(pos>=parts.size || parts[pos]!=section){
                    if(section=="when"){continue}
                    throw IllegalArgumentException("Expected "+section+" in event modeling specification")
                }
                pos++
                let names=ArrayList<String>()
                while(pos+1<parts.size && ["rmo","readmodel","ui","cmd","command","evt","event","pcr","processor"].contains(parts[pos])){
                    names.add(parts[pos+1])
                    pos+=2
                }
                if(names.isEmpty()){throw IllegalArgumentException("Expected event modeling specification entity")}
                let heading=if(section=="given"){"Given"}else if(section=="when"){"When"}else{"Then"}
                rows.add(heading+"  "+String.join(names.toArray(),delimiter:", "))
            }
            m.cards.add(EmCard("specification",parts[1],String.join(rows.toArray(),delimiter:"\n")))
            continue
        }
        let p=emParts(line);if(p.size<4){throw IllegalArgumentException("Expected event modeling frame")}
        let kindToken=if(p[0]=="tf" || p[0]=="timeframe"){p[2]}else if(p[0]=="rf" || p[0]=="resetframe"){p[2]}else{""};if(kindToken.isEmpty()){throw IllegalArgumentException("Expected event modeling frame")}
        let kind=if(kindToken=="ui"){"ui"}else if(kindToken=="pcr" || kindToken=="processor"){"processor"}else if(kindToken=="rmo" || kindToken=="readmodel"){"readmodel"}else if(kindToken=="cmd" || kindToken=="command"){"command"}else if(kindToken=="evt" || kindToken=="event"){"event"}else{""};if(kind.isEmpty()){throw IllegalArgumentException("Expected event modeling entity type")}
        let id=p[1];if(id.size>3){throw IllegalArgumentException("Invalid event modeling frame ID")};let entity=p[3];for(r in entity.runes()){if(UInt32(r)>127){throw IllegalArgumentException("Invalid event modeling identifier")}};let name=if(let Some(dot)<-entity.lastIndexOf(".")){entity[dot+1..]}else{entity};let lane=emLane(kind,entity)
        if(by.contains(id)){throw IllegalArgumentException("Duplicate event modeling frame ID "+id)}
        var data="";if(line.contains("{") && line.indexOf("}").isNone()){var raw=line;while(i<lines.size && lines[i].indexOf("}").isNone()){raw+="\n"+lines[i];i++};if(i<lines.size){raw+="\n"+lines[i];i++};data=emBlock(raw)}else if(line.contains("{")){data=emBlock(line)}
        if(line.contains("[[")){let a=line.indexOf("[[").getOrThrow()+2;let b=line.indexOf("]]",a) ?? a;references[id]=line[a..b]}
        let box=EmBox(id,kind,entity,name,lane,p[0]=="rf" || p[0]=="resetframe",data,"");m.boxes.add(box);by[id]=box;if(!m.lanes.contains(lane)){m.lanes.add(lane)}
        let wanted=HashSet<String>()
        var j:Int64=4
        while(j+1<p.size && p[j]=="->>"){wanted.add(p[j+1]);j+=2}
        if(!wanted.isEmpty()){
            for(source in m.boxes where wanted.contains(source.id)){m.relations.add(EmRelation(source,box))}
        }else if(!box.reset){
            var previous=last.size
            while(previous>0){previous--;if(last[previous].lane!=box.lane){m.relations.add(EmRelation(last[previous],box));break}}
        }
        last.add(box)
    }
    for(box in m.boxes){
        if(let Some(key)<-references.get(box.id) && let Some(value)<-dataBy.get(key)){box.data=value}
    }
    let original=m.lanes.toArray()
    m.lanes.clear()
    for((base,prefix) in [("UI/Automation","UI/A: "),("Command/Read Model","C/RM: "),("Events","Stream: ")]){
        if(original.contains(base)){m.lanes.add(base)}
        for(label in original where label.startsWith(prefix)){m.lanes.add(label)}
    }
    return m
}
