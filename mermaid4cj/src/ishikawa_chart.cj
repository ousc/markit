// the renderer ishikawa/db.ts and render.ts. Indices keep deep outlines off the call stack.
package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper, familySvgDocument}
import std.collection.ArrayList
import std.math.{ceil, floor, sqrt}

private class FishNode {
    FishNode(let text: String, let depth: Int64, let parent: Int64, let level: Int64) {}
    let kids = ArrayList<Int64>()
}
private func fishRead(source: String): ArrayList<FishNode> {
    let nodes = ArrayList<FishNode>()
    let chain = ArrayList<Int64>()
    // the renderer’s scanner consumes whitespace through its last newline before it
    // classifies the following indentation. A comment is a blank-line token.
    let input=source+"\n"
    let tokens=ArrayList<String>()
    let texts=ArrayList<String>()
    let text=input.toArray()
    var at:Int64=0
    while(at<input.size){
        var end=at
        var lastBreak:Int64 = -1
        while(end<input.size && [b' ',b'\t',b'\r',b'\n'].contains(input[end])){
            if(input[end]==b'\n'){lastBreak=end}
            end++
        }
        var kind=""
        if(input[end..].startsWith("%%")){
            kind="blank"
            end=input.indexOf("\n",end) ?? input.size
        }else if(end==at){

            let start=at
            for(word in ["ishikawa-beta","ishikawa"]){
                if(text.size-at<word.size || !(0..word.size).iterator().all({j=>text[start+j]==word[j] || (text[start+j]>=65 && text[start+j]<=90 && text[start+j]+32==word[j])})){continue}
                let k=at+word.size
                if(k==input.size || !(input[k]>=b'0' && input[k]<=b'9' || input[k]>=b'A' && input[k]<=b'Z' ||
                    input[k]>=b'a' && input[k]<=b'z' || input[k]==b'_')){
                    kind="header";end=k;break
                }
            }
            if(kind.isEmpty()){kind="text";end=input.indexOf("\n",at) ?? input.size}
        }else if(lastBreak>at){kind="blank";end=lastBreak+1}
        else if(lastBreak==at){kind="newline";end=at+1}
        else{kind="indent"}
        tokens.add(kind);texts.add(input[at..end]);at=end
    }
    tokens.add("eof");tokens.add("end")
    var idx:Int64=0
    if(tokens[idx]=="blank"){while(tokens[idx]=="blank" || tokens[idx]=="newline"){idx++}}
    if(tokens[idx]!="header"){throw IllegalArgumentException("Expected ishikawa diagram header")}
    idx++
    if(tokens[idx]=="newline"){idx++}
    var base:Int64=0
    while(true){
        let kind=tokens[idx]
        var raw:Int64=0
        if(kind=="indent" && tokens[idx+1]=="text"){raw=texts[idx].size;idx++}
        let hasText=tokens[idx]=="text"
        let s=if(hasText){texts[idx].trimAscii()}else{""}
        if(!hasText && kind!="blank" && kind!="indent"){throw IllegalArgumentException("Expected fishbone statement")}
        idx++
        if(!["blank","newline","eof"].contains(tokens[idx])){throw IllegalArgumentException("Expected end of statement")}
        idx++
        while(tokens[idx]=="newline" || tokens[idx]=="eof"){idx++}
        if(!hasText){if(tokens[idx]=="end"){break};continue}
        if (nodes.size==1) { base=raw }
        let level=if(nodes.isEmpty()){0}else{max(1,raw-base+1)}
        while(chain.size>1 && nodes[chain[chain.size-1]].level>=level){chain.remove(at:chain.size-1)}
        let parent=if(chain.isEmpty()){-1}else{chain[chain.size-1]}
        let at=nodes.size
        nodes.add(FishNode(s,chain.size,parent,level))
        if(parent>=0){nodes[parent].kids.add(at)}
        chain.add(at)
        if(tokens[idx]=="end"){break}
    }
    return nodes
}
private class FishBone {
    FishBone(let label:ChartText,let depth:Int64,let parent:Int64,let slot:Int64,let kids:Int64){}
    var rise=0.0
    var at=0.0
    var textEnd=0.0
}
private class FishCategory {
    FishCategory(let node:FishNode,let label:ChartText,let bones:ArrayList<FishBone>,var rise:Float64,let reach:Float64){}
    prop w:Float64 {get(){return label.width+20.0}}
    prop h:Float64 {get(){return label.height+10.0}}
}
private func fishArrange(nodes:ArrayList<FishNode>,idx:Int64,up:Bool,t:ChartTools,small:Float64):FishCategory {
    let node=nodes[idx]
    let label=t.text(node.text,t.font.size,180.0)
    let bones=ArrayList<FishBone>()
    let rows=ArrayList<Int64>()
    let stack=ArrayList<(Int64,Int64,Int64,Int64)>()
    func push(kids:ArrayList<Int64>,parent:Int64):Unit {
        for (j in 0..kids.size) {
            let slot=kids.size-1-j
            stack.add((kids[if(up){j}else{slot}],parent,slot,-1))
        }
    }
    push(node.kids,-1)
    while(!stack.isEmpty()){
        let (who,parent,slot,repeatRow)=stack.remove(at:stack.size-1)
        if(repeatRow>=0){rows.add(repeatRow);continue}
        let n=nodes[who]
        let at=bones.size
        bones.add(FishBone(t.text(n.text,small,200.0),n.depth,parent,slot,n.kids.size))
        if(n.depth%2==0){rows.add(at)}else{stack.add((who,parent,slot,at))}
        push(n.kids,at)
    }
    var rise=14.0
    for(idx in rows){
        let bone=bones[idx]
        let h=max(bone.label.height,floor(small*1.5+0.5))+6.0
        bone.rise=rise+h/2.0
        rise+=h
    }
    var reach=(label.width+20.0)/2.0
    for(bone in bones){
        if(bone.depth%2==0){
            bone.at=if(bone.parent<0){0.0}else{bones[bone.parent].at}
            bone.textEnd=bone.at-(if(bone.kids>0){Float64(bone.kids+1)*22.0}else{18.0})-5.0
        }else{
            let parent=bones[bone.parent]
            bone.at=parent.at-Float64(parent.kids-bone.slot)*22.0
            bone.textEnd=bone.at-5.0
        }
        reach=max(reach,bone.label.width-bone.textEnd)
    }
    return FishCategory(node,label,bones,rise+8.0,reach)
}
private func fishTitle(lab:ChartText,w:Float64):String{
    return lab.paint(w/2.0,8.0+lab.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")
}
private func fishHorizontal(nodes:ArrayList<FishNode>,title:String,t:ChartTools):NineDrawing {
    let size=t.font.size
    let small=floor(size*0.875+0.5)
    let titleLab=t.text(title,size,4000.0,bold:true)
    let titleH=if(titleLab.height>0.0){titleLab.height+12.0}else{0.0}
    if(nodes.isEmpty()){
        let w=ceil(titleLab.width+16.0)
        return NineDrawing(w,ceil(titleH+16.0),fishTitle(titleLab,w))
    }
    let head=t.text(nodes[0].text,size,200.0,bold:true)
    let r=max(head.height+24.0,48.0)/2.0
    let hw=head.width+24.0+r
    let cats=ArrayList<FishCategory>()
    for(idx in nodes[0].kids){
        let cat=fishArrange(nodes,idx,cats.size%2==0,t,small)
        cat.rise=max(cat.rise,r+14.0)
        cats.add(cat)
    }
    var x = -34.0
    var lowX=x
    var highX=hw
    var lowY = -r
    var highY=r
    let groups=StringBuilder()
    let len=sqrt(1.25)
    for(i in 0..cats.size){
        let c=cats[i]
        if(i>0 && i%2==0){
            var reach=0.0
            for(j in 0..2){
                reach=max(reach,cats[i-2+j].reach+(if(i+j<cats.size){cats[i+j].w/2.0}else{0.0}))
            }
            x-=reach+26.0
        }
        let sign=if(i%2==0){-1.0}else{1.0}
        func px(a:Float64,h:Float64):Float64{return x+a-h*0.5}
        let ex=px(0.0,c.rise)
        let ey=sign*c.rise
        let path=StringBuilder("M"+archPt(x-0.5/len*7.0,sign*7.0/len)+"L"+archPt(ex,ey))
        let texts=StringBuilder()
        for(b in c.bones){
            let y=sign*b.rise
            if(b.depth%2==0){
                path.append("M"+archPt(px(b.at,b.rise),y)+"H"+chartNum(px(b.textEnd+5.0,b.rise)))
            }else{
                let from=c.bones[b.parent].rise
                path.append("M"+archPt(px(b.at,from),sign*from)+"L"+archPt(px(b.at,b.rise),y))
            }
            let right=px(b.textEnd,b.rise)
            texts.append(b.label.paint(right-b.label.width/2.0,y,attrs:if(b.depth>2){" fill=\"var(--_m)\""}else{""}))
            lowX=min(lowX,right-b.label.width)
        }
        let by=ey+sign*c.h/2.0
        lowX=min(lowX,ex-c.w/2.0);highX=max(highX,ex+c.w/2.0)
        lowY=min(lowY,by-c.h/2.0);highY=max(highY,by+c.h/2.0)
        groups.append("<g class=\"mermaid4cj-ishikawa-category\" data-id=\""+SvgEscaper.attribute(c.node.text)+"\"><path class=\"mermaid4cj-ishikawa-bones\" d=\""+path.toString()+"\" fill=\"none\" stroke=\"var(--_l)\"/>")
        groups.append(blockMarker("arrow_point",x,0.0,0.5/len,-sign/len,"var(--_l)"))
        groups.append(nineBox(ex-c.w/2.0,by-c.h/2.0,c.w,c.h," fill=\"var(--_s)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\""))
        groups.append(c.label.paint(ex,by,attrs:" class=\"mermaid4cj-label\""))
        if(!c.bones.isEmpty()){groups.append("<g class=\"mermaid4cj-ishikawa-causes\" font-size=\""+chartNum(small)+"\">"+texts.toString()+"</g>")}
        groups.append("</g>")
    }
    let tail=if(cats.isEmpty()){-34.0}else{x-28.0}
    lowX=min(lowX,tail)
    let inner=max(highX-lowX,titleLab.width)
    let w=ceil(inner+16.0)
    let body=StringBuilder(fishTitle(titleLab,w))
    body.append("<g transform=\"translate("+archPt(8.0+(inner-(highX-lowX))/2.0-lowX,8.0+titleH-lowY)+")\">")
    body.append("<path class=\"mermaid4cj-ishikawa-spine\" d=\"M"+chartNum(tail)+",0H-7\" fill=\"none\" stroke=\"var(--_l)\"/>"+blockMarker("arrow_point",0.0,0.0,1.0,0.0,"var(--_l)"))
    body.append(groups.toString()+"<g class=\"mermaid4cj-ishikawa-head\" data-id=\""+SvgEscaper.attribute(nodes[0].text)+"\"><path d=\"M0,"+chartNum(-r)+"H"+chartNum(hw-r)+"A"+archPt(r,r)+" 0 0 1 "+archPt(hw-r,r)+"H0Z\" fill=\"var(--_s)\" stroke=\"var(--_b)\" stroke-linejoin=\"round\"/>")
    body.append(head.paint(12.0+head.width/2.0,0.0,attrs:" class=\"mermaid4cj-label\" font-weight=\"var(--_hw)\"")+"</g></g>")
    return NineDrawing(w,ceil(highY-lowY+titleH+16.0),body.toString())
}
private func fishVertical(nodes:ArrayList<FishNode>,title:String,t:ChartTools):NineDrawing {
    let size=t.font.size
    let small=floor(size*0.875+0.5)
    let room=max(140.0,(t.options.availableWidth ?? 320.0)-16.0)
    let titleLab=t.text(title,size,max(80.0,(t.options.availableWidth ?? 4016.0)-16.0),bold:true)
    var maxDepth:Int64=1
    for(n in nodes){maxDepth=max(maxDepth,n.depth)}
    let indent=min(20.0,max(2.0,(room-120.0)/Float64(maxDepth)))
    var y=8.0+(if(titleLab.height>0.0){titleLab.height+12.0}else{0.0})
    var w=titleLab.width
    let bottom=ArrayList<Float64>()
    let boxes=StringBuilder()
    let edges=StringBuilder()
    for(n in nodes){
        let dep=Float64(n.depth)
        let x=8.0+dep*indent
        let framed=n.depth<2
        let lab=t.fit(n.text,if(framed){size}else{small},max(60.0,room-dep*indent-20.0),bold:framed)
        let bw=lab.width+20.0;let h=lab.height+12.0
        let role=if(n.depth==0){"head"}else if(framed){"category"}else{"cause"}
        boxes.append("<g class=\"mermaid4cj-node mermaid4cj-ishikawa-"+role+"\" data-id=\""+SvgEscaper.attribute(n.text)+"\">")
        if(framed){boxes.append(nineBox(x,y,bw,h," rx=\""+(if(n.depth==0){"12"}else{"4"})+"\" fill=\"var(--_s)\" stroke=\"var(--_b)\""))}
        boxes.append(lab.paint(x+bw/2.0,y+h/2.0,attrs:" class=\"mermaid4cj-label\""+(if(framed){" font-weight=\"var(--_hw)\""}else{" font-size=\""+chartNum(small)+"\""}))+"</g>")
        if(n.parent>=0){
            edges.append("<path class=\"mermaid4cj-edge\" d=\"M"+archPt(x-indent/2.0,bottom[n.parent])+"V"+chartNum(y+h/2.0)+"H"+chartNum(x)+"\" fill=\"none\" stroke=\"var(--_b)\"/>")
        }
        bottom.add(y+h);y+=h+12.0;w=max(w,x-8.0+bw)
    }
    w=ceil(w+16.0)
    return NineDrawing(w,ceil(max(8.0+titleLab.height,y-12.0)+8.0),fishTitle(titleLab,w)+edges.toString()+boxes.toString())
}
internal func prepareIshikawa(context:MermaidSourceContext):MermaidPreparedRender{
    try {
        let nodes=fishRead(context.body)
        let title=context.metadata.title ?? ""
        return MermaidPreparedRender(DiagramKind.Ishikawa,context.body.size,{opts =>
            let tools=ChartTools(opts,DiagramKind.Ishikawa,"ishikawa")
            let drawing=nineTurn(opts,{down=>if(down){fishVertical(nodes,title,tools)}else{fishHorizontal(nodes,title,tools)}})
            MermaidRenderResult(familySvgDocument(opts,DiagramKind.Ishikawa,"ishikawa",drawing.width,drawing.height,drawing.content),kind:DiagramKind.Ishikawa)
        })
    }catch(e:Exception){return chartFailed(context,DiagramKind.Ishikawa,e.message)}
}
