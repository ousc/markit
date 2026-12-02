// Bottom-up measurement and top-down placement from upstream block/layout.ts.
package mermaid4cj

import std.collection.{ArrayList,HashMap}
import mermaid4cj.core.*
import std.convert.*

internal class BlockStyle {
    var shape="";var text="";var line="";var fill="";var color="";var bold=false;var italic=false;var size=0.0
}
internal func blockForm(kind:String):String {
    return match(kind){
        case "round"=>"rounded";case "circle"=>"circle";case "doublecircle"=>"dbl-circ";case "diamond"=>"diam"
        case "hexagon"=>"hex";case "stadium"=>"stadium";case "subroutine"=>"fr-rect";case "cylinder"=>"cyl"
        case "rect_left_inv_arrow"=>"odd";case "lean_right"=>"lean-r";case "lean_left"=>"lean-l"
        case "trapezoid"=>"trap-b";case "inv_trapezoid"=>"trap-t";case "block_arrow"=>"block_arrow";case _=>"rect"
    }
}
internal func blockFixed(shape:String):Bool {return shape=="circle" || shape=="dbl-circ" || shape=="diam"}
internal func blockWide(shape:String):Bool {return ["stadium","hex","odd","lean-r","lean-l","trap-b","trap-t"].iterator().any({v=>v==shape})}
internal class BlockView {
    BlockView(let item:BlockItem,let label:ChartText,let style:BlockStyle,let shape:String,let index:Int64) {}
    let children=ArrayList<BlockView>()
    var parent:Int64 = -1
    var span:Int64=1;var col:Int64=0;var row:Int64=0;var cols:Int64=0
    var heights=Array<Float64>();let rowGaps=HashMap<Int64,Float64>();let colGaps=HashMap<Int64,Float64>()
    var x=0.0;var y=0.0;var w=0.0;var h=0.0;var nw=0.0;var nh=0.0;var bw=0.0;var bh=0.0
    var head=0.0;var dx=0.0;var dy=0.0;var originalWidth=0.0
    func composite():Bool {return item.kind=="composite"}
    func space():Bool {return item.kind=="space"}
}
internal func blockDeclaration(attrs:String):String {return if(attrs.isEmpty()){""}else{" style=\""+attrs+"\""}}
internal func blockStyles(item:BlockItem,m:BlockModel):BlockStyle {
    let style=BlockStyle();let declarations=ArrayList<String>()
    if(item.classes.isEmpty()){if(let Some(css) <- m.classes.get("default")){declarations.add(css)}}
    else{for(cls in item.classes){if(let Some(css) <- m.classes.get(cls)){declarations.add(css)}}}
    declarations.add(item.styles)
    let shape=HashMap<String,String>();let text=HashMap<String,String>();let order=ArrayList<String>();let textOrder=ArrayList<String>()
    for(css in declarations){for(decl in css.replace(",",";").split(";")){
        let at=decl.indexOf(":") ?? -1;if(at<1){continue};let key=decl[..at].trimAscii().toAsciiLower();let value=decl[at+1..].trimAscii()
        if(key=="color" || key=="fill" || key=="stroke"){
            if(mermaidLabelColor(value).isNone()){continue}
            if(key=="color"){if(!text.contains("fill")){textOrder.add("fill")};text["fill"]=value;style.color=value}
            else{if(!shape.contains(key)){order.add(key)};shape[key]=value;if(key=="fill"){style.fill=value}}
        }else if(key=="font-size" || key=="font-weight" || key=="font-style"){
            if(key=="font-style" && value!="normal" && value!="italic"){continue}
            if(key=="font-weight" && value!="bold" && value!="normal" && Int64.tryParse(value).isNone()){continue}
            if(key=="font-size"){let v=Float64.tryParse(value.replace("px","")) ?? 0.0;if(v<=0.0 || v>200.0){continue};style.size=v}
            if(!text.contains(key)){textOrder.add(key)};text[key]=value
            if(key=="font-weight"){style.bold=value=="bold" || (Int64.tryParse(value) ?? 0)>=600};if(key=="font-style"){style.italic=value=="italic"}
        }else if(key=="stroke-width" || key=="stroke-dasharray" || key=="opacity" || key=="fill-opacity"){
            if(value.isEmpty() || value.toArray().iterator().any({b=> !(b>=b'0' && b<=b'9' || b==b'.' || b==b' ' || b==b'p' || b==b'x')})){continue}
            if(!shape.contains(key)){order.add(key)};shape[key]=value
        }
    }}
    for(key in order){let d=key+":"+shape[key]+";";style.shape+=d;if(key!="fill" && key!="fill-opacity"){style.line+=d}}
    for(key in textOrder){style.text+=key+":"+text[key]+";"}
    return style
}
internal class BlockGrid {
    let order=ArrayList<BlockView>();let obstacles=ArrayList<BlockView>();let ids=HashMap<String,BlockView>()
    let gap:Float64
    BlockGrid(m:BlockModel,t:ChartTools,tight:Bool,room:Float64){
        let configured=t.num("padding",12.0);gap=min(if(configured>=0.0){min(configured,200.0)}else{12.0},if(tight){6.0}else{200.0})
        let make={item:BlockItem,index:Int64=>
            let style=blockStyles(item,m);let form=blockForm(item.kind);let size=if(style.size>0.0){style.size}else{t.font.size}
            let lab=t.text(if(item.kind=="space"){""}else{item.label},size,if(item.kind=="composite"){room}else if(tight){80.0}else{200.0},bold:style.bold)
            let v=BlockView(item,lab,style,form,index);v.span=if(item.kind=="space"){1}else{item.span}
            if(v.composite()){v.head=if(lab.height>0.0){lab.height+4.0}else{0.0};v.nw=lab.width+2.0*gap;v.nh=v.head+2.0*gap}
            else if(!v.space()){
                let blank=form=="block_arrow" && lab.label.parsed.plainText().replace("\u{00A0}"," ").trimAscii().isEmpty()
                let (w,h,dx,dy)=blockShapeSize(form,if(blank){0.0}else{lab.width},if(blank){0.0}else{lab.height},item.mask)
                v.nw=w;v.nh=if(form=="cyl"){max(h,lab.height+40.0)}else{h};v.dx=dx;v.dy=dy
            }
            v.originalWidth=v.nw;v
        }
        let root=make(m.root,0);root.nw=0.0;root.nh=0.0;root.originalWidth=0.0;order.add(root)
        var i:Int64=0
        while(i<order.size){let parent=order[i];i++;if(parent.composite()){for(it in parent.item.children){let v=make(it,order.size);v.parent=parent.index;parent.children.add(v);order.add(v);if(!v.space()){ids[it.id]=v}}}}
    }
    func place():Unit {
        for(v in order){v.nw=v.originalWidth};var i=order.size
        while(i>0){
            i--;let b=order[i];if(b.children.isEmpty()){continue}
            let inset=if(i==0){0.0}else{gap};let columns=b.item.columns
            if(columns==0){throw IllegalArgumentException("Columns must be an integer !== 0.")}
            var pos:Int64=0;var cols:Int64=0;var cw=0.0;var tallest=0.0;let heights=ArrayList<Float64>()
            for(v in b.children){
                v.col=if(columns<0){pos}else{pos%columns};v.row=if(columns<0){0}else{pos/columns};v.span=max(1,min(v.span,1000))
                if(columns>0){v.span=min(v.span,columns-v.col)};pos+=v.span;cols=max(cols,v.col+v.span)
                if(v.row==heights.size){heights.add(0.0)}
                if(v.children.isEmpty()){heights[v.row] = -1.0}else if(heights[v.row]>=0.0){heights[v.row]=max(heights[v.row],v.nh)}
                if(v.space()){continue};cw=max(cw,(v.nw-gap*Float64(v.span-1))/Float64(v.span));tallest=max(tallest,v.nh)
            }
            var h=Float64(heights.size-1)*gap;for((_,extra) in b.rowGaps){h+=extra};var extraW=0.0;for((_,extra) in b.colGaps){extraW+=extra}
            for(row in 0..heights.size){if(heights[row]<0.0){heights[row]=tallest};h+=heights[row]}
            b.cols=cols;b.heights=heights.toArray();b.nw=max(b.nw,Float64(cols)*cw+Float64(cols-1)*gap+extraW+2.0*inset);b.nh=h+2.0*inset+b.head
        }
        let root=order[0];root.w=root.nw;root.h=root.nh;root.x=root.w/2.0;root.y=root.h/2.0;obstacles.clear()
        for(b in order){
            if(!b.children.isEmpty()){
                let inset=if(b.index==0){0.0}else{gap};let offsets=Array<Float64>(b.cols+1,repeat:0.0)
                for(c in 0..b.cols){offsets[c+1]=offsets[c]+(b.colGaps.get(c) ?? 0.0)}
                let cw=(b.w-2.0*inset-Float64(b.cols-1)*gap-offsets[b.cols])/Float64(b.cols)
                var extraH=0.0;for((_,extra) in b.rowGaps){extraH+=extra}
                let room=b.h-2.0*inset-b.head-Float64(b.heights.size-1)*gap-extraH;var needed=0.0;for(h in b.heights){needed+=h}
                let scale=if(needed>0.0){room/needed}else{0.0};let share=if(needed>0.0){0.0}else{room/Float64(b.heights.size)}
                let left=b.x-b.w/2.0+inset;var top=b.y-b.h/2.0+inset+b.head;var row:Int64=0
                for(v in b.children){while(row<v.row){top+=b.heights[row]*scale+share+gap+(b.rowGaps.get(row) ?? 0.0);row++}
                    v.w=cw*Float64(v.span)+gap*Float64(v.span-1)+offsets[v.col+v.span-1]-offsets[v.col];v.h=b.heights[row]*scale+share
                    v.x=left+Float64(v.col)*(cw+gap)+offsets[v.col]+v.w/2.0;v.y=top+v.h/2.0}
            }
            b.bw=b.w;b.bh=b.h
            if(!b.composite() && !b.space()){obstacles.add(b)
                if(blockFixed(b.shape)){b.bw=b.nw;b.bh=b.nh}else if(b.shape=="block_arrow"){if(b.span==1){b.bw=b.nw};b.bh=b.nh}
                else if(blockWide(b.shape)){b.bh=b.nh};if(b.shape=="cyl"){b.dy=min(12.0,max(6.0,b.bw/14.0))/2.0}
            }
        }
    }
}
