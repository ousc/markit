// Token states and precedence mirror the renderer diagrams/block/lexer.ts.
package mermaid4cj

import std.collection.ArrayList
import std.regex.Regex

private let blockInitialRules:Array<(String,Regex)> = [
    ("ws",Regex("^\\s+")), ("BLOCK_DIAGRAM_KEY",Regex("^block-beta\\b")),
    ("id-block",Regex("^block:")), ("BLOCK_DIAGRAM_KEY",Regex("^block\\b")),
    ("COLUMNS",Regex("^columns\\s+(?:auto\\b|[0-9]+)")),
    ("SPACE_BLOCK",Regex("^space(?::[0-9]+|\\b)")), ("classDef",Regex("^classDef\\s+")),
    ("class",Regex("^class\\s+")), ("style",Regex("^style\\s+")),
    ("DEFAULT",Regex("^default\\b")), ("LINKSTYLE",Regex("^linkStyle\\b")),
    ("INTERPOLATE",Regex("^interpolate\\b")), ("acc_title",Regex("^accTitle\\s*:\\s*")),
    ("acc_descr",Regex("^accDescr\\s*:\\s*")), ("acc-multi",Regex("^accDescr\\s*\\{\\s*")),
    ("end",Regex("^end\\b\\s*")), ("BLOCK_ARROW_START",Regex("^<\\[")),
    ("NODE_DSTART",Regex("^(?:\\(\\(\\(|\\(\\(|\\(\\[|\\(-|-\\)|\\)\\)|\\{\\{|\\[[\\[|(/\\\\]|[>()\\[{])")),
    ("SIZE",Regex("^:[0-9]+"))
]
private let blockLinkEnd=Regex("^[xo<]?(?:-?\\.+-[xo>]?|-{2,}[xo>]|={2,}[xo>]|-{3,}|={3,})\\s*")
private let blockStartLink=Regex("^<?(?:--|-\\.|==)\\s*")
private let blockId=Regex("^[^\\s()\\[{}<>:=\\-]+")
private let blockIdList=Regex("^\\w+(?:,\\s*\\w+)*")
private let blockDefId=Regex("^\\w+\\s+")
private let blockNodeEnd=Regex("^(?:\\(\\(\\(|\\(\\(|\\(-|\\)\\)\\)|\\)\\)|\\)\\]|\\}\\}|-\\)|\\]\\]|\\]\\)|\\]>|[/\\\\]\\]|[()}\\]])")
private let blockDir=Regex("^(?:,\\s*|\\s*)(?:right|left|up|down|x|y)\\s*")
private let blockArrowOpen=Regex("^\\]>\\s*\\(")
private let blockWhitespace=Regex("^\\s+")
private let blockLine=Regex("^[^\\n]*")

internal class BlockReader {
    BlockReader(let source:String) { next() }
    var token=""
    var value=""
    private var at:Int64=0
    private var from:Int64=0
    private var state="initial"
    private var quoteParent="initial"

    func fail(expected:String):Nothing {
        throw IllegalArgumentException(chartParseMessage(source,from,expected,token,token=="INVALID"))
    }
    func expect(kind:String):String {
        if(token!=kind){fail("'"+kind+"'")}
        let result=value
        next()
        return result
    }
    private func emit(kind:String,text:String):Unit {
        token=kind
        value=text
        at+=text.size
    }
    private func take(kind:String,pattern:Regex):Bool {
        if(let Some(m) <- pattern.find(source[at..])){
            emit(kind,m.matchString())
            return true
        }
        return false
    }
    private func openString():Unit {
        quoteParent=state
        at++
        if(at<source.size && source[at]==96){
            state="markdown"
            at++
        }else{state="quote"}
    }
    private func initial():Bool {
        if(source[at..].startsWith("%%")){
            let line=(source[..at].lastIndexOf("\n") ?? -1)+1
            if(source[line..at].trimAscii().isEmpty()){
                at=source.indexOf("\n",at) ?? source.size
                return false
            }
        }
        if(source[at]==b'"'){openString();return false}
        for((kind,pattern) in blockInitialRules where take(kind,pattern)){
            match(kind){
                case "ws" => return false
                case "COLUMNS" => value=value[7..].trimAscii();if(value=="auto"){value="-1"}
                case "SPACE_BLOCK" => value=if(value.size>5){value[6..]}else{"1"}
                case "SIZE" => value=value[1..]
                case "classDef" | "class" | "style" | "BLOCK_ARROW_START" | "NODE_DSTART" | "acc_title" | "acc_descr" =>
                    state=kind
                case "acc-multi" => state=kind;return false
                case _ => ()
            }
            return true
        }
        // An initial x/o is consumed as an id before the following connector.
        let c=source[at]
        if(c==b'<' || c==b'-' || c==b'='){
            if(take("LINK",blockLinkEnd)){return true}
            if(take("START_LINK",blockStartLink)){state="link-label";return true}
        }else if(take("NODE_ID",blockId)){return true}
        token="INVALID"
        return true
    }
    func next():Unit {
        while(true){
            from=at
            if(at>=source.size){
                token=match(state){
                    case "initial"=>"EOF";case "quote"=>"STR";case "def-line"=>"CLASSDEF_STYLEOPTS"
                    case "class-line"=>"STYLECLASS";case "style-line"=>"STYLE_DEFINITION_DATA";case _=>"$end"
                }
                value=""
                state="done"
                return
            }
            let c=source[at]
            match(state){
                case "initial" => if(initial()){return}
                case "quote" | "markdown" =>
                    let md=state=="markdown"
                    if(!md && c==b'"'){at++;state=quoteParent;continue}
                    if(md && c==96 && at+1<source.size && source[at+1]==b'"'){at+=2;state=quoteParent;continue}
                    let end=source.indexOf("\"",at) ?? source.size
                    let stop=if(md){min(end,source.indexOf(String(r'\u{0060}'),at) ?? source.size)}else{end}
                    if(stop==at){token="INVALID";return}
                    emit(if(md){"MD_STR"}else{"STR"},source[at..stop])
                    return
                case "NODE_DSTART" | "BLOCK_ARROW_START" =>
                    if(c==b'"'){openString();continue}
                    if(state=="NODE_DSTART" && take("NODE_DEND",blockNodeEnd)){state="initial";return}
                    if(state=="BLOCK_ARROW_START" && take("",blockArrowOpen)){state="directions";continue}
                    token="INVALID";return
                case "directions" =>
                    if(c==b')'){at++;state="initial";token="BLOCK_ARROW_END";value="]>";return}
                    if(take("DIR",blockDir)){if(value.startsWith(",")){value=value[1..]};return}
                    token="INVALID";return
                case "link-label" =>
                    if(c==b'"'){
                        openString()
                        if(state=="markdown"){continue}
                        token="LINK_LABEL";value="\"";return
                    }
                    if(take("",blockWhitespace)){continue}
                    if(take("LINK",blockLinkEnd)){state="initial";return}
                    token="INVALID";return
                case "classDef" =>
                    if(take("CLASSDEF_ID",blockDefId)){
                        if(value.trimAscii()=="DEFAULT"){token="DEFAULT_CLASSDEF_ID"}
                        state="def-line";return
                    }
                    token="INVALID";return
                case "class" | "style" =>
                    let css=state=="class"
                    if(take(if(css){"CLASSENTITY_IDS"}else{"STYLE_ENTITY_IDS"},blockIdList)){
                        state=if(css){"class-line"}else{"style-line"}
                        return
                    }
                    token="INVALID";return
                case "acc-multi" =>
                    if(c==b'}'){state="initial";at++;continue}
                    let end=source.indexOf("}",at) ?? source.size
                    emit("acc_descr_multiline_value",source[at..end]);return
                case _ =>
                    let kind=match(state){
                        case "def-line"=>"CLASSDEF_STYLEOPTS";case "class-line"=>"STYLECLASS"
                        case "style-line"=>"STYLE_DEFINITION_DATA";case _=>state+"_value"
                    }
                    take(kind,blockLine)
                    state="initial";return
            }
        }
    }
}
