// upstream C4 parser and ordered model, derived from Mermaid's Jison grammar.
package mermaid4cj

import std.collection.{ArrayList,HashMap}
import std.convert.*
import std.regex.Regex

internal class C4Item {
    let fields=HashMap<String,String>()
    var parent:Int64 = 0
    var kind=""
    C4Item(let alias:String) {}
    func get(key:String):String { return fields.get(key) ?? "" }
}
internal class C4Model {
    let groups=ArrayList<C4Item>(); let nodes=ArrayList<C4Item>(); let edges=ArrayList<C4Item>()
    let groupIndex=HashMap<String,Int64>(); let nodeIndex=HashMap<String,Int64>(); let edgeIndex=HashMap<String,Int64>()
    let stack=ArrayList<Int64>()
    var current:Int64=0; var perRow:Int64=4; var perGroup:Int64=2; var title=""; var header=""
    C4Model() {let root=C4Item("global");root.parent = -1;groups.add(root)}
    func element(id:String):?C4Item {
        if (let Some(i) <- nodeIndex.get(id)) {return nodes[i]}
        if (let Some(i) <- groupIndex.get(id)) {return groups[i]}
        return None
    }
}
private let c4HeaderPattern=Regex("^(C4Context|C4Component|C4Container|C4Dynamic|C4Deployment)$")
private let c4ShapePattern=Regex("^(Person(?:_Ext)?|(?:System|Component|Container)(?:Queue|Db)?(?:_Ext)?)$")
private let c4RelPattern=Regex("^(Rel|BiRel|Rel_(?:Up|U|Down|D|Left|L|Right|R|Back)|RelIndex)$")
private let c4CountPattern=Regex("^[+-]?[0-9]+")
private func c4Number(s:String,fallback:Int64):Int64 {
    if (let Some(h) <- c4CountPattern.find(s.trimAscii())) {return Int64.tryParse(h.matchString()) ?? fallback}
    return fallback
}
private func c4Put(item:C4Item,fields:Array<String>,attrs:Array<(String,String)>,start:Int64):Unit {
    for (i in start..min(attrs.size,start+fields.size)) {
        let (key,value)=attrs[i]; item.fields[if (key.isEmpty()) {fields[i-start]} else {key}]=value
    }
}
private func c4Command(m:C4Model,op:String,attrs:Array<(String,String)>):Bool {
    let alias=if (attrs[0][0].isEmpty()) {attrs[0][1]} else {""}
    let node=c4ShapePattern.find(op).isSome()
    let boundary=op=="Boundary" || op=="Enterprise_Boundary" || op=="System_Boundary" || op=="Container_Boundary"
    let deployment=op=="Deployment_Node" || op=="Node" || op=="Node_L" || op=="Node_R"
    if (node || boundary || deployment) {
        let items=if (node) {m.nodes} else {m.groups};let index=if (node) {m.nodeIndex} else {m.groupIndex}
        let id=if (attrs[0][0].isEmpty()) {index.get(alias) ?? items.size} else {items.size}
        if (id==items.size) {items.add(C4Item(alias));if (attrs[0][0].isEmpty()) {index[alias]=id}}
        let item=items[id];item.parent=m.current;item.fields["label"]=""
        if (!attrs[0][0].isEmpty()) {item.fields[attrs[0][0]]=attrs[0][1]}
        c4Put(item,["label"],attrs,1)
        if (node) {
            item.kind=(if (op.endsWith("_Ext")) {"external_"} else {""})+op.replace("_Ext","").replace("Db","_db").replace("Queue","_queue").toAsciiLower()
            if (op.startsWith("Person") || op.startsWith("System")) {c4Put(item,["descr","sprite","tags","link"],attrs,2)}
            else {c4Put(item,["techn","descr","sprite","tags","link"],attrs,2)}
            return false
        }
        item.kind=if (deployment) {"node"} else {"boundary"}
        if (deployment) {item.fields["type"]="node";c4Put(item,["type","descr","sprite","tags","link"],attrs,2)}
        else if (op=="Boundary") {item.fields["type"]="system";c4Put(item,["type","tags","link"],attrs,2)}
        else {item.fields["type"]=op.split("_")[0].toAsciiUpper();c4Put(item,["tags","link"],attrs,2)}
        m.stack.add(m.current);m.current=id;return true
    }
    if (c4RelPattern.find(op).isSome()) {
        let start:Int64=if (op=="RelIndex") {1} else {0}
        if (attrs.size<start+3) {return false}
        let from=attrs[start];let to=attrs[start+1];let key=from[1]+"\u{0}"+to[1];let known=from[0].isEmpty() && to[0].isEmpty()
        let id=if (known) {m.edgeIndex.get(key) ?? m.edges.size} else {m.edges.size}
        if (id==m.edges.size) {m.edges.add(C4Item(key));if (known) {m.edgeIndex[key]=id}}
        let edge=m.edges[id];edge.kind=op;edge.fields["from"]=from[1];edge.fields["to"]=to[1];edge.fields["valid"]=known.toString()
        edge.fields["label"]="";c4Put(edge,["label","techn","descr","sprite","tags","link"],attrs,start+2)
    } else if (op=="UpdateElementStyle") {
        if (let Some(item) <- m.element(alias)) {c4Put(item,["bgColor","fontColor","borderColor","shadowing","shape","sprite","techn","legendText","legendSprite"],attrs,1)}
    } else if (op=="UpdateRelStyle") {
        if (attrs.size>1) {if (let Some(i) <- m.edgeIndex.get(alias+"\u{0}"+attrs[1][1])) {
            c4Put(m.edges[i],["textColor","lineColor","offsetX","offsetY"],attrs,2)
        }}
    } else if (op=="UpdateLayoutConfig") {
        let shapes=c4Number(attrs[0][1],0);if (shapes>0) {m.perRow=shapes}
        if (attrs.size>1) {let bounds=c4Number(attrs[1][1],0);if (bounds>0) {m.perGroup=bounds}}
    } else {throw IllegalArgumentException("Unknown C4 statement "+op)}
    return false
}
private class C4Reader {
    C4Reader(let s:String) {}
    var p:Int64=0
    func fail():Nothing {throw IllegalArgumentException("Invalid C4 statement at byte "+p.toString())}
    func spaces():Unit {while (p<s.size && (s[p]==b' ' || s[p]==b'\t' || s[p]==b'\r')) {p++}}
    func word():String {
        let at=p
        while(p<s.size && ((s[p]>=b'A' && s[p]<=b'Z') || (s[p]>=b'a' && s[p]<=b'z') || (s[p]>=b'0' && s[p]<=b'9') || s[p]==b'_')) {p++}
        return s[at..p]
    }
    func line():String {let at=p;p=s.indexOf("\n",p) ?? s.size;return s[at..p].trimAscii()}
    func take(c:UInt8):Bool {if (p<s.size && s[p]==c) {p++;return true};return false}
    func attrs():Array<(String,String)> {
        if (!take(b'(')) {fail()}
        let values=ArrayList<(String,String)>()
        var prior=true;var closed=false
        while (p<s.size) {
            if (take(b')')) {closed=true;break}
            if (take(b',')) {if (prior) {values.add(("",""))};prior=true;continue}
            while (p<s.size && s[p]==b' ') {p++}
            var key=""
            if (take(b'$')) {
                let at=p;p=s.indexOf("=",p) ?? s.size;if (p>=s.size) {fail()}
                key=s[at..p].trimAscii();p++;while (p<s.size && s[p]==b' ') {p++}
                if (p>=s.size || s[p]!=b'"') {fail()}
            }
            if (take(b'"')) {
                let at=p;p=s.indexOf("\"",p) ?? s.size
                let v=s[at..p].trimAscii();if (!key.isEmpty() && v.isEmpty()) {fail()}
                values.add((key,v));if (p<s.size) {p++}
            } else {
                let at=p;p=s.indexOf(",",p) ?? s.size;values.add(("",s[at..p].trimAscii()))
            };prior=false
        }
        if (values.isEmpty() || !closed) {fail()}
        return values.toArray()
    }
}
internal func parseC4(src:String,title:String):C4Model {
    let r=C4Reader(src);let m=C4Model();m.title=title;r.spaces();m.header=r.word()
    if (c4HeaderPattern.find(m.header).isNone()) {r.fail()}
    r.spaces();if (!r.take(b'\n')) {r.fail()}
    var needItem=true;var firstInside=false;var after=false
    while (r.p<src.size) {
        r.spaces();if (r.p>=src.size) {break}
        if (r.take(b'\n')) {after=false;continue}
        if (src[r.p..].startsWith("%%")) {r.line();continue}
        if (r.take(b'}')) {
            if (m.stack.isEmpty() || firstInside) {r.fail()}
            m.current=m.stack.remove(at:m.stack.size-1);after=true;continue
        }
        if (after) {r.fail()}
        let op=r.word()
        if (op=="title" || op=="accTitle" || op=="accDescr" || op=="accDescription") {
            if (firstInside) {r.fail()}
            r.spaces()
            if (op=="accDescr" && r.take(b'{')) {r.p=src.indexOf("}",r.p) ?? src.size;if (r.p<src.size) {r.p++}}
            else {if (op=="accTitle" || op=="accDescr") {if (!r.take(b':')) {r.fail()}}
                let t=r.line();if ((op=="title" || op=="accTitle") && !t.isEmpty()) {m.title=t}}
            needItem=false;continue
        }
        let opened=c4Command(m,op,r.attrs());after=true;firstInside=false;needItem=false
        if (opened) {
            r.spaces();if (r.take(b'{')) {r.spaces();if (!r.take(b'\n')) {r.fail()}}
            else {if (!r.take(b'\n')) {r.fail()};r.spaces();if (!r.take(b'{')) {r.fail()}}
            firstInside=true;after=false
        }
    }
    if (needItem || !m.stack.isEmpty()) {r.fail()}
    for (e in m.edges) {
        if (e.get("valid")!="true" || m.element(e.get("from")).isNone() || m.element(e.get("to")).isNone()) {throw IllegalArgumentException("C4 relation references an unknown shape or boundary")}
    }
    return m
}
