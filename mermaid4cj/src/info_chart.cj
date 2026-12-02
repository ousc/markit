package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.familySvgDocument
import std.collection.ArrayList
import std.math.ceil

private class InfoModelLite {
    var title:String
    var accTitle:String
    var accDescr:String
    InfoModelLite(title:String,accTitle:String,accDescr:String){this.title=title;this.accTitle=accTitle;this.accDescr=accDescr}
}

private func infoParse(context:MermaidSourceContext):InfoModelLite {
    let model=InfoModelLite(context.metadata.title ?? "","","")
    var seen=false
    var inDescr=false
    for(raw in context.body.split("\n",removeEmpty:false)){
        var line=raw.trimAscii()
        if(let Some(comment)<-line.indexOf("%%")){line=line[..comment].trimAscii()}
        if(line.isEmpty() || line.startsWith("%%")){continue}
        if(!seen){
            if(line!="info"){throw IllegalArgumentException("Expected info")}
            seen=true
            continue
        }
        if(line=="showInfo"){continue}
        if(line.startsWith("title ")){model.title=line[6..].trimAscii();continue}
        if(line.startsWith("accTitle:")){model.accTitle=line[9..].trimAscii();continue}
        if(line.startsWith("accDescr")){model.accDescr=line[9..].trimAscii();inDescr=model.accDescr.startsWith("{");continue}
        if(inDescr){if(line=="}"){inDescr=false}else{model.accDescr+="\n"+line};continue}
        throw IllegalArgumentException("Expected a title or the end of input")
    }
    if(!seen){throw IllegalArgumentException("Expected info")}
    return model
}

private func infoDraw(model:InfoModelLite,options:MermaidRenderOptions):String {
    let tools=ChartTools(options,DiagramKind.Info,"info")
    let size=tools.font.size
    let title=tools.text(model.title,size,4000.0,bold:true)
    let version=tools.text("Mermaid4CJ",size,4000.0)
    let pad=8.0
    let titleHeight=if(title.height>0.0){title.height+8.0}else{0.0}
    let width=ceil(max(title.width,version.width)+2.0*pad)
    let height=ceil(titleHeight+version.height+2.0*pad)
    let body=title.paint(width/2.0,pad+title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"")+version.paint(width/2.0,pad+titleHeight+version.height/2.0,attrs:" class=\"mermaid4cj-version\" fill=\"var(--_m)\"")
    return familySvgDocument(options,DiagramKind.Info,"info",width,height,body).replace("\n  ","\n")
}

internal func prepareInfo(context:MermaidSourceContext):MermaidPreparedRender {
    try{let model=infoParse(context);return MermaidPreparedRender(DiagramKind.Info,context.body.size,{options=>MermaidRenderResult(infoDraw(model,options),kind:DiagramKind.Info)})}
    catch(e:Exception){return chartFailed(context,DiagramKind.Info,e.message)}
}
