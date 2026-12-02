package mermaid4cj

import mermaid4cj.core.*
import std.collection.ArrayList
import std.convert.*
import std.sort.sort
import std.math.floor

internal class TreeTile {
    TreeTile(let name:String, let level:Int64, let section:Bool, var value:Float64, let selector:String, let parent:?TreeTile, let series:Int64){}
    let children=ArrayList<TreeTile>()
    var x=0.0
    var y=0.0
    var w=0.0
    var h=0.0
    var header=0.0
    var order:Int64=0
}

internal func tileXmlName(raw:String):String{
    let value=mermaidDecodeEntities(raw)
    let out=StringBuilder()
    for(r in value.runes()){
        let n=UInt32(r)
        if((n>=32 || n==9 || n==10 || n==13) && n!=127 && n!=0xfffe && n!=0xffff){out.append(r)}
    }
    return out.toString()
}
internal class TileModel {
    TileModel(var title:String){}
    let roots=ArrayList<TreeTile>()
    let rows=ArrayList<TreeTile>()
    let styles=BlockModel()
    var leafCount:Int64=0
}

internal func parseTileModel(c:MermaidSourceContext):TileModel{
    let model=TileModel(c.metadata.title ?? "")
    let stack=ArrayList<TreeTile>()
    let src=c.body
    let n=src.size
    var pos:Int64=0
    var started=false
    func token(word:String):Bool{
        if(word.size>n-pos){return false}
        for(i in 0..word.size where src[pos+i]!=word[i]){return false}
        return true
    }
    func spaces():Int64{
        let at=pos
        while(pos<n && (src[pos]==b' ' || src[pos]==b'\t')){pos++}
        return pos-at
    }
    func lineEnd():Int64{return src.indexOf("\n",pos) ?? n}
    func letter(ch:UInt8):Bool{return ch==b'_' || (ch>=b'a' && ch<=b'z') || (ch>=b'A' && ch<=b'Z')}
    func digit(ch:UInt8):Bool{return ch>=b'0' && ch<=b'9'}
    func id():String{
        let at=pos
        if(pos<n && letter(src[pos])){
            pos++
            while(pos<n && (letter(src[pos]) || digit(src[pos]))){pos++}
        }
        return src[at..pos]
    }
    while(pos<n){
        if(src[pos]==b'\n' || src[pos]==b'\r'){pos++;continue}
        let level=spaces()
        if(pos>=n){break}
        if(token("%%")){pos=lineEnd();continue}
        if(!started){
            if(token("treemap-beta")){pos+=12}else if(token("treemap")){pos+=7}else{throw IllegalArgumentException("Expected treemap")}
            started=true;continue
        }
        if(token("title")){
            pos+=5;let end=lineEnd();let text=src[pos..end].split("%%")[0]
            model.title=text.trimAscii();pos=end;continue
        }
        if(token("accTitle") || token("accDescr")){
            pos+=8;spaces()
            if(pos<n && src[pos]==b'{'){
                let end=src.indexOf("}",pos) ?? throw IllegalArgumentException("Expected closing brace")
                pos=end+1
            }else if(pos<n && src[pos]==b':'){pos=lineEnd()}else{throw IllegalArgumentException("Invalid accessibility declaration")}
            continue
        }
        if(token("classDef")){
            pos+=8;spaces()
            let cls=id()
            if(cls.size<2){throw IllegalArgumentException("Expected class identifier")}
            spaces()
            let end=min(lineEnd(),src.indexOf(";",pos) ?? n)
            let css=src[pos..end].trimAscii()
            if(!css.isEmpty()){
                let prev=model.styles.classes.get(cls) ?? ""
                model.styles.classes[cls]=if(prev.isEmpty()){css}else{prev+","+css}
            }
            pos=end
            if(pos<n && src[pos]==b';'){pos++}
            continue
        }
        if(src[pos]!=b'"' && src[pos]!=39){throw IllegalArgumentException("Expected quoted treemap label")}
        let delimiter=src[pos..pos+1]
        let end=src.indexOf(delimiter,pos+1) ?? throw IllegalArgumentException("Unclosed treemap label")
        let name=src[pos+1..end];pos=end+1
        let after=pos;spaces()
        let section=pos>=n || token(":::") || (src[pos]!=b':' && src[pos]!=b',')
        var value=0.0
        if(section){pos=after}else{
            pos++;spaces()
            let at=pos
            while(pos<n && (digit(src[pos]) || src[pos]==b'.' || src[pos]==b'_' || src[pos]==b',')){pos++}
            if(pos==at){throw IllegalArgumentException("Expected number")}
            let number=src[at..pos].replace(",","")
            var stop:Int64=0;var dot=false
            while(stop<number.size){
                if(number[stop]==b'.' && !dot){dot=true}else if(!digit(number[stop])){break}
                stop++
            }
            value=Float64.tryParse(number[..stop]) ?? 0.0
        }
        var selector=""
        if(token(":::")){pos+=3;selector=id();if(selector.isEmpty()){throw IllegalArgumentException("Expected class identifier")}}
        while(!stack.isEmpty() && stack[stack.size-1].level>=level){stack.remove(at:stack.size-1)}
        let parent=if(stack.isEmpty()){None<TreeTile>}else{Some(stack[stack.size-1])}
        let tile=TreeTile(name,level,section,value,selector,parent,if(stack.isEmpty()){model.roots.size}else{stack[stack.size-1].series})
        if(let Some(p)<-parent){p.children.add(tile)}else{model.roots.add(tile)}
        tile.order=model.rows.size
        model.rows.add(tile)
        if(section){stack.add(tile)}else if(value>0.0){model.leafCount++}
    }
    for(i in 0..model.rows.size){let b=model.rows[model.rows.size-i-1];if(let Some(p)<-b.parent){p.value+=b.value}}
    return model
}

private func tileRound(n:Float64):Float64{return floor(n+0.5)}
private func tilePlace(children:ArrayList<TreeTile>,left:Float64,top:Float64,width:Float64,height:Float64,gap:Float64,out:ArrayList<TreeTile>):Unit{
    let shown=ArrayList<TreeTile>()
    var rest=0.0
    for(b in children where b.value>0.0){shown.add(b);rest+=b.value}
    if(rest.isInf()){return}
    let boxes=shown.toArray()
    sort(boxes,lessThan:{a,b=>a.value>b.value},stable:true)
    var w=width+gap;var h=height+gap;var x=left-gap/2.0;var y=top-gap/2.0
    var start:Int64=0
    while(start<boxes.size && width>0.0 && height>0.0){
        let scale=w*h/rest;let side=min(w,h);let largest=boxes[start].value*scale
        var sum=largest
        var worst=max(side*side*largest/(sum*sum),sum*sum/(side*side*largest))
        var end=start+1
        while(end<boxes.size){
            let small=boxes[end].value*scale;let next=sum+small
            let ratio=max(side*side*largest/(next*next),next*next/(side*side*small))
            if(ratio>worst){break}
            worst=ratio;sum=next;end++
        }
        let thickness=sum/side
        var offset=0.0
        for(i in start..end){
            let b=boxes[i]
            let len=if(i+1==end){side-offset}else{b.value*scale/thickness}
            let (bx,by,bw,bh)=if(w>=h){(x,y+offset,thickness,len)}else{(x+offset,y,len,thickness)}
            let gx=if(tileRound(bx+bw-gap/2.0)>tileRound(bx+gap/2.0)){gap/2.0}else{0.0}
            let gy=if(tileRound(by+bh-gap/2.0)>tileRound(by+gap/2.0)){gap/2.0}else{0.0}
            b.x=max(left,min(left+width,tileRound(bx+gx)));b.y=max(top,min(top+height,tileRound(by+gy)))
            b.w=max(0.0,min(left+width,tileRound(bx+bw-gx))-b.x);b.h=max(0.0,min(top+height,tileRound(by+bh-gy))-b.y)
            offset+=len;rest-=b.value
        }
        if(w>=h){x+=thickness;w-=thickness}else{y+=thickness;h-=thickness}
        start=end
    }
    for(b in boxes){if(width<=0.0 || height<=0.0){b.x=left;b.y=top;b.w=0.0;b.h=0.0};out.add(b)}
}
internal func tileLayout(model:TileModel,width:Float64,height:Float64,gap:Float64,side:Float64):ArrayList<TreeTile>{
    let out=ArrayList<TreeTile>()
    // Prepared diagrams can be drawn concurrently at different widths.
    let roots=ArrayList<TreeTile>()
    let copies=ArrayList<TreeTile>()
    for(node in model.rows){
        let parent=if(node.parent.isSome()){Some(copies[node.parent.getOrThrow().order])}else{None<TreeTile>}
        let b=TreeTile(node.name,node.level,node.section,node.value,node.selector,parent,node.series)
        if(let Some(p)<-parent){p.children.add(b)}else{roots.add(b)}
        copies.add(b)
    }
    tilePlace(roots,0.0,0.0,width,height,gap,out)
    var i:Int64=0
    while(i<out.size){
        let b=out[i];i++
        if(b.children.isEmpty()){continue}
        let head=if(b.h-28.0-side>=12.0){28.0}else{18.0}
        b.header=if(b.w>max(24.0,2.0*side) && b.h-head-side>=8.0){head}else{0.0}
        if(b.header>0.0){tilePlace(b.children,b.x+side,b.y+head,b.w-2.0*side,b.h-head-side,gap,out)}
        else{tilePlace(b.children,b.x,b.y,b.w,b.h,gap,out)}
    }
    return out
}
