package mermaid4cj

import seajson.{JsonValue,parseJson,jsonValueToString}
import std.collection.{ArrayList,HashMap}
import std.math.floor
import mermaid4cj.svg.SvgEscaper
import mermaid4cj.core.mermaidJsNumberString

private func usecaseScalar(v:JsonValue):String{
    match(v){case JsonStrVal(s)=>s;case JsonFloatVal(n)=>mermaidJsNumberString(n);case JsonIntVal(n)=>mermaidJsNumberString(Float64(n));case _=>jsonValueToString(v)}
}
internal func readUsecaseJson(s:String,m:RelModel):Unit{
    let at=s.indexOf("@{").getOrThrow()
    let id=s[5..at].trimAscii()
    if(!m.stack.isEmpty() || id.contains("{") || id.contains("}") || id.isEmpty() || m.nodes.contains(id)){throw IllegalArgumentException("Invalid JSON declaration "+id)}
    let end=s.lastIndexOf("}").getOrThrow()
    let root=parseJson(s[at+1..end+1])
    let n=m.get(id);n.kind="json"
    let tail=s[end+1..].trimAscii()
    if(tail.startsWith(":::")){n.classes.add(tail[3..])}else if(!tail.isEmpty()){throw IllegalArgumentException("Invalid JSON declaration suffix")}
    let todo=ArrayList<(JsonValue,String)>()
    todo.add((root,""))
    while(!todo.isEmpty()){
        let (v,path)=todo[todo.size-1];todo.remove(at:todo.size-1)
        match(v){
            case JsonObjVal(entries)=>
                if(entries.isEmpty()){n.jsonRows.add((path,"{}"))}
                let keys=ArrayList<String>();let values=HashMap<String,JsonValue>()
                for((key,child) in entries){if(!values.contains(key)){keys.add(key)};values[key]=child}
                var i=keys.size
                while(i>0){i--;let key=keys[i];todo.add((values[key],if(path.isEmpty()){key}else{path+"."+key}))}
            case JsonArrVal(items)=>
                let nested=items.iterator().any({v=>match(v){case JsonArrVal(_) | JsonObjVal(_)=>true;case _=>false}})
                if(items.isEmpty()){n.jsonRows.add((path,"[]"))}
                else if(!nested){for(i in 0..items.size){n.jsonRows.add((if(i==0){path}else{""},usecaseScalar(items[i])))}}
                else{var i=items.size;while(i>0){i--;todo.add((items[i],path+"["+i.toString()+"]"))}}
            case _=>n.jsonRows.add((path,usecaseScalar(v)))
        }
    }
}

internal class UsecaseTable {
    let rows=ArrayList<(ChartText,ChartText,Float64)>()
    var keyWidth=0.0
    let width:Float64
    let height:Float64
    let head:Float64
    let small:Float64
    UsecaseTable(node:RelEntity,t:ChartTools,title:ChartText,bold:Bool){
        small=floor(t.font.size*0.875+0.5)
        var values=0.0;var body=0.0
        for((key,value) in node.jsonRows){
            let a=t.text(key,small,4000.0,bold:bold);let b=t.text(value,small,260.0,bold:bold)
            let h=max(max(a.height,b.height),floor(small*1.5+0.5))+8.0
            keyWidth=max(keyWidth,a.width);values=max(values,b.width);body+=h;rows.add((a,b,h))
        }
        if(keyWidth>0.0){keyWidth+=20.0}
        width=max(72.0,max(title.width+20.0,keyWidth+values+20.0))
        head=max(title.height,floor(title.size*1.5+0.5))+8.0;height=head+body
    }
    func paint(title:ChartText,style:BlockStyle,color:String,muted:String):String{
        let x= -width/2.0;var y= -height/2.0+head
        var d="M"+relPt(x,y)+"H"+chartNum(-x)
        if(keyWidth>0.0){d+="M"+relPt(x+keyWidth,y)+"V"+chartNum(height/2.0)}
        let cells=StringBuilder()
        for((key,value,h) in rows){
            cells.append(key.paint(x+10.0+key.width/2.0,y+h/2.0,attrs:" class=\"mermaid4cj-json-key\""+muted))
            cells.append(value.paint(x+keyWidth+10.0+value.width/2.0,y+h/2.0,attrs:" class=\"mermaid4cj-json-value\""+color+blockDeclaration(style.text)))
            y+=h
        }
        return relRect(x,-height/2.0,width,height)+" fill=\"var(--_s)\" stroke=\"var(--_b)\""+blockDeclaration("rx:var(--_r)"+(if(style.shape.isEmpty()){""}else{";"+style.shape}))+"/><path class=\"mermaid4cj-json-lines\" d=\""+d+"\" fill=\"none\" stroke=\"var(--_b)\""+blockDeclaration(style.line)+"/>"+title.paint(0.0,-height/2.0+head/2.0,attrs:" class=\"mermaid4cj-label\" font-weight=\"var(--_hw)\""+color+blockDeclaration(style.text))+"<g"+relAttr("font-size",small)+">"+cells.toString()+"</g>"
    }
}
