// the renderer treeview/{boxDrawing,model,icons,render}.ts
package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper,familySvgDocument}
import std.collection.ArrayList
import std.math.{floor,ceil}
import std.regex.Regex

private class FileTreeEntry {
    FileTreeEntry(let name:String,let directory:Bool,let level:Int64,let depth:Int64,let parent:Int64,let css:String,let icon:String,let description:String){}
    let children=ArrayList<Int64>()
}
private class FileTree {
    FileTree(var title:String){}
    let entries=ArrayList<FileTreeEntry>()
}
private let fileAnnotation=Regex("[ \\t]+(?::::[ \\t]*[A-Za-z_][\\w-]*|icon\\([\\w-]*(?::[\\w-]+)?\\)|##[^\\n]*)")
private func fileIsBranch(r:Rune):Bool{
    return r==r'└' || r==r'┗' || r==r'├' || r==r'┣'
}
private func fileIsBox(r:Rune):Bool{
    return fileIsBranch(r) || r==r'─' || r==r'━' || r==r'│' || r==r'┃'
}
private func fileBranchColumn(chars:Array<Rune>):Int64{
    for(i in 0..chars.size where fileIsBranch(chars[i])){return i}
    return -1
}
private func fileTreeParse(context:MermaidSourceContext):FileTree{
    let model=FileTree(context.metadata.title ?? "")
    let lines=context.body.split("\n",removeEmpty:false)
    var segment:Int64=4
    let boxed=context.body.toRuneArray().iterator().any({r=>fileIsBox(r)})
    if(boxed){
        for(line in lines){
            let column=fileBranchColumn(line.replace("\t","    ").toRuneArray())
            if(column>0){segment=column;break}
        }
    }
    let ancestors=ArrayList<Int64>()
    var header=false
    for(lineIdx in 0..lines.size){
        let raw=lines[lineIdx]
        var s=raw.trimAscii()
        if(header && !boxed && s.isEmpty() && !raw.isEmpty()){throw IllegalArgumentException("Expected a name")}
        if(s.isEmpty() || s.startsWith("%%")){continue}
        if(!header){if(s!="treeView-beta"){throw IllegalArgumentException("Expected treeView-beta")};header=true;continue}
        if(model.entries.isEmpty() && s.startsWith("title ")){model.title=s[6..].trimAscii();continue}
        if(s.startsWith("title ")){throw IllegalArgumentException("Expected a name")}
        if(s.startsWith("accTitle:") || s.startsWith("accDescr:")){continue}
        var level=raw.size-raw.trimAsciiStart().size
        if(boxed){
            let line=raw.replace("\t","    ")
            let chars=line.toRuneArray()
            let col=fileBranchColumn(chars)
            if(col>=0){
                var k=col+1
                while(k<chars.size && (chars[k]==r'─' || chars[k]==r'━')){k++}
                while(k<chars.size && chars[k]==r' '){k++}
                s=String(chars[k..]).trimAsciiEnd()
                if(s.isEmpty()){throw IllegalArgumentException("Line "+(lineIdx+1).toString()+": Empty node")}
                level=(Int64(floor(Float64(col)/Float64(segment)+0.5))+1)*4
            }else if(chars.iterator().all({r=>r==r' ' || r==r'\t' || fileIsBox(r)})){continue}
            else if(level>0 && !chars.iterator().any({r=>fileIsBox(r)})){throw IllegalArgumentException("Line "+(lineIdx+1).toString()+": Unexpected indentation without box-drawing characters")}
        }
        var name=s;var css="";var icon="";var descr=""
        var tail=""
        if(s.startsWith("\"") || s.startsWith("'")){
            let end=s.indexOf(s[..1],1) ?? -1
            if(end<1){throw IllegalArgumentException("Expected a quoted file name")}
            name=s[1..end];tail=s[end+1..]
        }else if(let Some(m)<-fileAnnotation.find(s)){
            let pos=s.indexOf(m.matchString()).getOrThrow()
            name=s[..pos];tail=s[pos..]
        }
        if(name.startsWith(":::") || name.startsWith("##") || name.startsWith("icon(")){throw IllegalArgumentException("Expected a name")}
        while(!tail.trimAscii().isEmpty()){
            let m=fileAnnotation.find(tail).getOrThrow()
            let val=m.matchString()
            if(!tail.startsWith(val)){throw IllegalArgumentException("Invalid tree annotation")}
            let tag=val.trimAscii()
            if(tag.startsWith(":::")){css=tag[3..].trimAscii()}
            else if(tag.startsWith("icon(")){icon=tag[5..tag.size-1];if(icon.isEmpty()){icon="none"}}
            else{descr=tag[2..].trimAscii()}
            tail=tail[val.size..]
        }
        let dir=name.endsWith("/")
        if(dir){name=name[..name.size-1]}
        while(!ancestors.isEmpty() && model.entries[ancestors[ancestors.size-1]].level>=level){ancestors.remove(at:ancestors.size-1)}
        let parent=if(ancestors.isEmpty()){-1}else{ancestors[ancestors.size-1]}
        let idx=model.entries.size
        if(parent>=0){model.entries[parent].children.add(idx)}
        model.entries.add(FileTreeEntry(name,dir,level,ancestors.size,parent,css,icon,descr))
        ancestors.add(idx)
    }
    return model
}
private func fileTreeIcon(n:FileTreeEntry,t:ChartTools):String{
    var icon=n.icon
    if(icon.isEmpty()){
        if(!t.flag("showIcons",fallback:false)){return ""}
        if(!n.directory){
            icon=t.str("filenameIcons."+n.name)
            if(icon.isEmpty()){
                let dot=n.name.lastIndexOf(".") ?? -1
                if(dot>0){let e=n.name[dot..].toAsciiLower();icon=t.str("extensionIcons."+e,fallback:t.str("extensionIcons."+e[1..]))}
            }
        }
        if(icon.isEmpty()){icon=if(n.directory){"folder"}else{"file"}}
    }
    if(icon=="none"){return ""}
    if(icon.contains(":")){return icon}
    let pack=t.str("defaultIconPack")
    return (if(pack.isEmpty() || icon=="file" || icon=="folder"){"mermaid-treeview"}else{pack})+":"+icon
}
private func fileGlyph(icon:String,dir:Bool,x:Float64,y:Float64,size:Float64):String{
    let folder=if(icon=="mermaid-treeview:folder"){true}else if(icon=="mermaid-treeview:file"){false}else{dir}
    let d=if(folder){"M3 6.5A1.5 1.5 0 0 1 4.5 5h4.6l2.4 2.5h8A1.5 1.5 0 0 1 21 9v9a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 18z"}else{"M6.5 3h7L19 8.5v11a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 5 19.5v-15A1.5 1.5 0 0 1 6.5 3zM13.5 3v5.5H19"}
    return "<svg class=\"mermaid4cj-icon\" data-icon=\""+SvgEscaper.attribute(icon)+"\" x=\""+chartNum(x)+"\" y=\""+chartNum(y)+"\" width=\""+chartNum(size)+"\" height=\""+chartNum(size)+"\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\""+d+"\" stroke=\"var(--_m)\" stroke-width=\"1.5\"/></svg>"
}
private class FileText {
    let lines=ArrayList<String>()
    var w=0.0
    var h=0.0
    FileText(raw:String,t:ChartTools,bold:Bool,italic:Bool,room:Float64,monospace!:Bool=false){
        let font=MermaidFontStyle(family:t.font.family,size:t.font.size,weight:if(bold){700}else{400},italic:italic,monospace:monospace)
        let s=mermaidDecodeEntities(raw)
        if(s.isEmpty()){return}
        func width(value:String):Float64{return t.measurer.measureText(value,font).width}
        if(room<=0.0){lines.add(s);w=width(s)}
        else{
            let cs=s.toRuneArray()
            var i:Int64=0
            while(i<cs.size){
                var lo:Int64=1;var hi=cs.size-i
                while(lo<hi){
                    let mid=(lo+hi+1)/2
                    if(width(String(cs[i..i+mid]))<=room){lo=mid}else{hi=mid-1}
                }
                var end=i+lo
                let wraps=end<cs.size
                if(wraps && cs[end]!=r' '){
                    var j=end-1
                    while(j>i && cs[j]!=r' '){j--}
                    if(j>i){end=j+1}
                }
                let line=String(cs[i..end])
                let trimmed=line.trimAsciiEnd()
                let value=if(wraps && !trimmed.isEmpty()){trimmed}else{line}
                lines.add(value);w=max(w,width(value));i=end
                while(wraps && i<cs.size && cs[i]==r' '){i++}
            }
        }
        h=Float64(lines.size)*floor(t.font.size*1.5+0.5)
    }
    func paint(x:Float64,y:Float64,size:Float64,attrs:String,tight:Bool):String{
        let out=StringBuilder()
        var cy=y
        for(line in lines){
            out.append("<text"+attrs+" x=\""+chartNum(x)+"\" y=\""+chartNum(cy+size*0.35)+"\""+(if(tight){" text-anchor=\"start\""}else{""})+" xml:space=\"preserve\">"+SvgEscaper.text(line)+"</text>")
            cy+=floor(size*1.5+0.5)
        }
        return out.toString()
    }
}
private class FileRow {
    FileRow(let x:Float64,let labelX:Float64,let cy:Float64,let top:Float64,let h:Float64,let lab:FileText,let desc:FileText){}
}
private func fileTreeDraw(model:FileTree,t:ChartTools,tight:Bool):NineDrawing{
    let nodes=model.entries
    let mono=t.str("hostMonospace").split(",").contains("files")
    let size=t.font.size
    let available=t.options.availableWidth ?? 320.0
    func setting(k:String,f:Float64,lo:Float64,hi:Float64):Float64{
        let v=t.num(k,f);return if(v>=lo && v<=hi){v}else{f}
    }
    let px=setting("paddingX",5.0,0.0,100.0);let py=setting("paddingY",2.0,0.0,100.0)
    let rowIndent=setting("rowIndent",15.0,0.0,400.0)
    let thickness=setting("lineThickness",1.0,0.25,12.0)
    var maxDepth:Int64=1
    let icons=ArrayList<String>();let slots=Array<Bool>(nodes.size+1,{_=>false})
    for(n in nodes){maxDepth=max(maxDepth,n.depth);let ic=fileTreeIcon(n,t);icons.add(ic);if(!ic.isEmpty()){slots[n.parent+1]=true}}
    let step=if(tight){min(rowIndent+px,max(2.0,(available-120.0)/Float64(maxDepth)))}else{rowIndent+px}
    let title=t.text(model.title,size,if(tight){max(80.0,available-16.0)}else{4000.0},bold:true)
    let top=8.0+(if(title.height>0.0){title.height+12.0}else{0.0})
    let rows=ArrayList<FileRow>()
    var height=0.0;var right=0.0;var hl=false
    let rowH=floor(size*1.5+0.5)+2.0*py
    for(n in nodes){
        let x=Float64(n.depth)*step
        let lx=x+(if(slots[n.parent+1]){size+6.0}else{0.0})
        let room=if(tight){max(40.0,available-24.0-lx)}else{0.0}
        let lab=FileText(n.name,t,n.directory,false,room,monospace:mono)
        let desc=FileText(n.description,t,false,true,room)
        let h=if(tight){max(rowH,lab.h+desc.h+2.0*py)}else{rowH}
        let cy=height+(if(tight){py+max(size,lab.h)/2.0}else{h/2.0})
        rows.add(FileRow(x,lx,cy,height,h,lab,desc))
        height+=h;right=max(right,lx+lab.w);hl=hl || n.css=="highlight"
    }
    let descX=right+16.0
    for(row in rows where !row.desc.lines.isEmpty()){right=max(right,(if(tight){row.labelX}else{descX})+row.desc.w)}
    let inset=if(hl){12.0}else{8.0}
    let w=ceil(max(right,title.width)+2.0*inset)
    let guides=StringBuilder();let items=StringBuilder()
    for(i in 0..nodes.size){
        let n=nodes[i];let row=rows[i]
        if(!n.children.isEmpty()){
            let gx=inset+row.x+7.0;let tick=max(gx,inset+row.x+step-px)
            let last=top+rows[n.children[n.children.size-1]].cy;let r=min(4.0,tick-gx)
            guides.append("<path d=\"M"+archPt(gx,top+row.top+row.h-2.0)+"V"+chartNum(last-r))
            if(r>0.0){guides.append("Q"+archPt(gx,last)+" "+archPt(gx+r,last)+"H"+chartNum(tick))}
            for(j in 0..n.children.size-1 where tick>gx){guides.append("M"+archPt(gx,top+rows[n.children[j]].cy)+"H"+chartNum(tick))}
            guides.append("\"/>")
        }
        let cls=if(n.css.isEmpty()){""}else{" "+SvgEscaper.attribute(n.css)}
        items.append("<g class=\"mermaid4cj-node mermaid4cj-tree-"+(if(n.directory){"dir"}else{"file"})+cls+"\" data-id=\""+nineEsc(n.name)+"\">")
        if(n.css=="highlight"){
            let x=inset+row.x-4.0
            items.append("<rect class=\"mermaid4cj-tree-highlight\" x=\""+chartNum(x)+"\" y=\""+chartNum(top+row.top+1.0)+"\" width=\""+chartNum(w-inset+4.0-x)+"\" height=\""+chartNum(row.h-2.0)+"\" fill=\"var(--_c)\" fill-opacity=\"0.14\" style=\"rx:var(--_r)\"/>")
        }
        let cy=top+row.cy
        if(!icons[i].isEmpty()){items.append(fileGlyph(icons[i],n.directory,inset+row.x,cy-size/2.0,size))}
        let attrs=" class=\"mermaid4cj-label\""+(if(n.directory){" font-weight=\"var(--_hw)\""}else{""})+
            (if(mono){" font-family=\"var(--_fm)\""}else{""})
        let firstY=if(tight){top+row.top+py+floor(size*1.5+0.5)/2.0}else{cy}
        items.append(row.lab.paint(inset+row.labelX,firstY,size,attrs,tight))
        items.append(row.desc.paint(inset+(if(tight){row.labelX}else{descX}),if(tight){firstY+row.lab.h}else{cy},size," class=\"mermaid4cj-tree-description\" font-style=\"italic\" fill=\"var(--_m)\"",tight))
        items.append("</g>")
    }
    let paths=guides.toString()
    let content=title.paint(w/2.0,8.0+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+
        (if(paths.isEmpty()){""}else{"<g class=\"mermaid4cj-tree-guides\" fill=\"none\" stroke=\"var(--_b)\" stroke-width=\""+chartNum(thickness)+"\">"+paths+"</g>"})+items.toString()
    return NineDrawing(w,ceil(top+height+8.0),content)
}
internal func prepareTreeView(context:MermaidSourceContext):MermaidPreparedRender{
    try{
        let model=fileTreeParse(context)
        return MermaidPreparedRender(DiagramKind.TreeView,context.body.size,{opts=>
            let tools=ChartTools(opts,DiagramKind.TreeView,"treeView")
            var drawing=fileTreeDraw(model,tools,false)
            let room=opts.availableWidth ?? 0.0
            if(room>0.0 && drawing.width>room){let narrow=fileTreeDraw(model,tools,true);if(narrow.width<drawing.width){drawing=narrow}}
            MermaidRenderResult(familySvgDocument(opts,DiagramKind.TreeView,"treeView",drawing.width,drawing.height,drawing.content),kind:DiagramKind.TreeView)
        })
    }catch(e:Exception){return chartFailed(context,DiagramKind.TreeView,e.message)}
}
