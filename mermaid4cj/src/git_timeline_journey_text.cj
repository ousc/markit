// the renderer’s plainLabel, fitLabel, labelSvg and turnToFit for git, timeline and journey.
package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper, familySvgDocument, ErrorSvgWriter}
import std.collection.ArrayList
import std.math.floor
import std.regex.{Regex, RegexFlag}

internal func nineNum(v: Float64): String {
    let scaled = v*100.0
    let low = floor(scaled)
    return mermaidJsNumberString((if (scaled-low < 0.5) { low } else { low+1.0 })/100.0)
}
internal func nineEsc(v: String): String { return SvgEscaper.attribute(mermaidDecodeEntities(v)) }
internal func nineBox(x: Float64, y: Float64, w: Float64, h: Float64, attrs: String): String {
    return "<rect x=\"${nineNum(x)}\" y=\"${nineNum(y)}\" width=\"${nineNum(w)}\" height=\"${nineNum(h)}\"${attrs}/>"
}
internal func nineColor(i: Int64): String {
    return MermaidSvgTokenTable().series((i % 8) + 1)
}
internal func nineInk(options: MermaidRenderOptions, family: String, slot: Int64): String {
    let i = slot%8
    let field = (if (family == "gitGraph") { "git" } else { "cScale" })+i.toString()
    let colors = options.seriesColors
    let value = if (i < colors.size) { Some(colors[i]) }
        else { options.config.themeVariables.flatMap({v => v.get(field)}).flatMap({ v =>
            if (let MermaidThemeValue.Text(t) <- v) { Some(t) } else { None<String> }
        }) }
    let ink = value.flatMap({v => mermaidContrastInk(v,true,options.resolvedVariables)})
    return " fill=\""+(ink ?? "var(--_bg)").replace("--mmd-","--mermaid4cj-")+"\""
}
internal func nineConfig(context: MermaidSourceContext, family: String, key: String): ?String {
    match (context.config.familySettings.get(family+"."+key)) {
        case Some(MermaidThemeValue.Text(v)) => return v
        case Some(MermaidThemeValue.Number(v)) => return mermaidJsNumberString(v)
        case _ => return None
    }
}
internal func nineFlag(options: MermaidRenderOptions, family: String, key: String, fallback: Bool): Bool {
    if (let Some(MermaidThemeValue.Flag(value)) <- options.config.familySettings.get(family+"."+key)) {
        return value
    }
    return fallback
}

internal class NineDrawing {
    NineDrawing(let width: Float64, let height: Float64, let content: String) {}
}
internal func nineDoc(name: String, d: NineDrawing, opts: MermaidRenderOptions): String {
    let kind = match (name) {
        case "gitGraph" => DiagramKind.GitGraph
        case "timeline" => DiagramKind.Timeline
        case _ => DiagramKind.Journey
    }
    return familySvgDocument(opts,kind,name,d.width,d.height,d.content)
}
internal func nineTurn(opts: MermaidRenderOptions, draw: (Bool)->NineDrawing): NineDrawing {
    let across = draw(false)
    let available = opts.availableWidth ?? 0.0
    if (available <= 0.0 || across.width <= available || available >= 640.0) { return across }
    let down = draw(true)
    return if (down.width < across.width) { down } else { across }
}
internal func nineError(context: MermaidSourceContext, kind: DiagramKind, msg: String): MermaidPreparedRender {
    return MermaidPreparedRender(kind,context.body.size,{ opts =>
        let svg = if (opts.errorSvg && !(opts.config.suppressErrorRendering ?? false)) { ErrorSvgWriter().write("Mermaid parse error",msg,opts) } else { "" }
        MermaidRenderResult(svg,kind: kind,diagnostics: [msg],supported: false)
    })
}
internal class NineLabel {
    let height: Float64
    let step: Float64
    NineLabel(let lines: Array<String>, let width: Float64, let size: Float64, let bold: Bool) {
        step = floor(size*(if (lines.size > 1) { 1.3 } else { 1.5 })+0.5)
        height = step*Float64(lines.size)
    }
    func svg(cx: Float64, cy: Float64, attrs: String): String {
        if (lines.isEmpty()) { return "" }
        let x = nineNum(cx)
        let y = cy-height/2.0+step/2.0+size*0.35
        if (lines.size == 1 && !bold && !lines[0].isEmpty()) {
            return "<text${attrs} x=\"${x}\" y=\"${nineNum(y)}\" text-anchor=\"middle\">${SvgEscaper.attribute(lines[0])}</text>"
        }
        let weight = if (bold && !attrs.contains(" font-weight=")) { " font-weight=\"var(--_w)\"" } else { "" }
        let out = StringBuilder("<text${attrs}${weight} text-anchor=\"middle\" xml:space=\"preserve\">")
        for (i in 0..lines.size) {
            let value = if (lines[i].isEmpty()) { " " } else { SvgEscaper.attribute(lines[i]) }
            out.append("<tspan x=\"${x}\" y=\"${nineNum(y+Float64(i)*step)}\">${value}</tspan>")
        }
        out.append("</text>")
        return out.toString()
    }
}

private let nineBreak = Regex("(?i)<br\\s*/?>|\\\\n|\\n")
private let nineCjk = "\u{2e80}-\u{9fff}\u{f900}-\u{faff}\u{ff00}-\u{ff60}"
private let nineOpen = "（［｛「『【〔〈《〘〖(\\[{"
private let nineClose = "、。，．：；！？）］｝」』】〕〉》〙〗ー…‥・ゝゞぁぃぅぇぉっゃゅょゎァィゥェォッャュョヮ,.:;!?)\\]}"
private let ninePiece = Regex("\\s*(?:["+nineOpen+"]*["+nineCjk+"]["+nineClose+"]*|[^\\s"+nineCjk+"\u{200b}\u{ad}]+[\u{200b}\u{ad}]*["+nineClose+"]*|[\u{200b}\u{ad}]+)\\s*|\\s+")
private let nineUnit = Regex("(?i)<br\\s*/?>|ﬂ°°?\\w+¶ß|&#?\\w+;|(?s:.)")
internal class NineText {
    let size: Float64
    let family: String
    let measurer: MermaidTextMeasurer
    NineText(opts: MermaidRenderOptions) {
        size = opts.config.fontSize ?? 16.0
        family = if (opts.isConfigExplicit("fontFamily")) { opts.config.fontFamily ?? "Arial" } else { "Arial" }
        measurer = opts.textMeasurer
    }
    // the renderer’s headless measurer sums Arial advances rounded to thousandths of an em.
    // Rendering hosts may provide independently measured canvas widths instead.
    func widthOf(text: String, font: MermaidFontStyle): Float64 {
        if (!(measurer is DefaultMermaidTextMeasurer)) { return measurer.measureText(text,font).width }
        let (widths,em,_,_) = mermaidFontFacts(if (font.weight >= 600) { 1 } else { 0 })
        var units: Int64 = 0
        for (r in text.runes()) {
            let c = UInt32(r)
            if (c < 32) { continue }
            if (c < 127) { units += Int64(floor(Float64(widths[Int64(c)-32])*1000.0/em+0.5)) }
            else if (c == 173 || (c >= 0x300 && c <= 0x36f) || (c >= 0x200b && c <= 0x200f) ||
                (c >= 0xfe00 && c <= 0xfe0f) || c == 0xfeff) { continue }
            else if (mermaidWide(c)) { units += 1000 }
            else { units += 580 }
        }
        return Float64(units)*font.size/1000.0
    }
    func plain(raw: String, sz: Float64, limit: Float64, bold!: Bool = false, cut!: Bool = false): NineLabel {
        if (raw.isEmpty()) { return NineLabel([],0.0,sz,bold) }
        let font = MermaidFontStyle(family: family,size: sz,weight: if (bold) { 700 } else { 400 })
        let measure = { text: String => widthOf(text,font) }
        let result = ArrayList<String>()
        var widest = 0.0

        if (cut) {
            let natural = plain(raw,sz,limit,bold: bold)
            if (natural.width <= limit) { return natural }
            let out = StringBuilder()
            var width = 0.0
            for (unit in nineUnit.lazyFindAll(raw)) {
                let pos = unit.matchPosition()
                let token = raw[pos.start..pos.end]
                if (token.trimAscii().isEmpty() || (token.size > 2 && token.startsWith("<"))) { width = 0.0 }
                else {
                    let advance = measure(if (token.startsWith("&") || token.startsWith("ﬂ°")) { "x" } else { token })
                    if (width > 0.0 && width+advance > limit) { out.append("\n"); width = 0.0 }
                    width += advance
                }
                out.append(token)
            }
            return plain(out.toString(),sz,limit,bold: bold)
        }
        let text = nineBreak.replaceAll(raw.trimAscii(),"\n")
        for (part in text.split("\n",removeEmpty: false)) {
            let line = mermaidDecodeEntities(part.trimAscii())
            if (measure(line) <= limit) { result.add(line); continue }
            var current = ""
            let pieces = ArrayList<String>()
            for (found in ninePiece.lazyFindAll(line)) {
                let pos = found.matchPosition()
                pieces.add(line[pos.start..pos.end])
            }
            let rest = Array<Float64>(pieces.size+1,repeat: 0.0)
            for (idx in 0..pieces.size) {
                let i = pieces.size-idx-1; let part = pieces[i]
                rest[i] = measure(part.trimAsciiEnd())+(if (part.endsWith("\u{ad}")) { rest[i+1] } else { 0.0 })
            }
            for (i in 0..pieces.size) {
                var part = pieces[i]
                let cw = measure(current)
                let pw = measure(part.trimAsciiEnd())
                let fits = if (part.endsWith("\u{ad}")) {
                    cw+measure(part[0..part.size-2]+"-") <= limit || cw+rest[i] <= limit
                } else { cw+pw <= limit }
                if (cw > 0.0 && !fits) {
                    if (current.endsWith("\u{ad}") && part.trimAsciiStart() == part) { current = current[0..current.size-2]+"-" }
                    result.add(current.trimAsciiEnd()); current = ""; part = part.trimAsciiStart()
                }
                current += part
            }
            if (!current.isEmpty() || line.isEmpty()) { result.add(current.trimAsciiEnd()) }
        }
        for (line in result) { widest = max(widest,measure(line)) }
        return NineLabel(result.toArray(),widest,sz,bold)
    }
}
