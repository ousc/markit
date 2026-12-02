package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper, ErrorSvgWriter}
import mermaid4cj.layout.measureFlowchartLabel
import std.math.floor
import std.collection.ArrayList

internal func chartParseMessage(source: String, offset: Int64, expected: String, actual: String, lexical: Bool): String {
    let at = min(offset, source.trimAsciiEnd().size)
    let prefix = source[..at]
    let number = prefix.split("\n", removeEmpty: false).size
    let start = (prefix.lastIndexOf("\n") ?? -1) + 1
    let end = source.indexOf("\n", at) ?? source.size
    let dash = StringBuilder()
    for (r in source[start..at].runes()) {
        dash.append(if (UInt32(r) > 0xFFFF) {
            "--"
        } else {
            "-"
        })
    }
    let snippet = source[start..end] + "\n" + dash.toString() + "^"
    return if (lexical) {
        "Lexical error on line " + number.toString() + ". Unrecognized text.\n" + snippet
    } else {
        "Parse error on line " + number.toString() + ":\n" + snippet + "\nExpecting " + expected + ", got '" + actual +
            "'"
    }
}

internal func chartNum(value: Float64): String {
    let scaled = value * 100.0
    let lower = floor(scaled)
    return mermaidJsNumberString((if (scaled - lower < 0.5) {
        lower
    } else {
        lower + 1.0
    }) / 100.0)
}

internal class ChartText {
    ChartText(let label: MermaidMeasuredLabel, let size: Float64, let bold: Bool) {}
    prop width: Float64 {
        get() {
            return label.width
        }
    }
    prop height: Float64 {
        get() {
            return label.height
        }
    }
    prop step: Float64 {
        get() {
            return if (height > 0.0) {
                height / Float64(label.lines.size)
            } else {
                0.0
            }
        }
    }
    func paint(cx: Float64, cy: Float64, attrs!: String = "", anchor!: String = "middle", block!: Bool = false): String {
        if (height == 0.0) {
            return ""
        }
        let body = StringBuilder()
        var y = cy - height / 2.0 + step / 2.0 + size * 0.35
        var commonStyle = ""
        if (label.parsed.runs.size == 1) {
            let font = label.parsed.runs[0].font
            if (font.weight >= 600 && !bold) { commonStyle += " font-weight=\"var(--_w)\"" }
            if (font.italic) { commonStyle += " font-style=\"italic\"" }
            if (font.monospace) { commonStyle += " font-family=\"var(--_fm)\"" }
        }
        let simple = label.lines.size == 1 && !bold && label.parsed.runs.size == 1 && commonStyle.isEmpty()
        let plainBlock = block && label.lines.iterator().all({
            line => line.runs.iterator().all({
                r => !r.run.font.italic && !r.run.font.monospace && !r.run.underline && (bold || r.run.font.weight < 600)
            })
        })
        for (line in label.lines) {
            let x = if (block || simple) {
                cx
            } else if (anchor == "end") {
                cx - width / 2.0
            } else if (anchor == "start") {
                cx + width / 2.0
            } else {
                cx
            }
            let pos = " x=\"" + chartNum(x) + "\" y=\"" + chartNum(y) + "\""
            let text = StringBuilder()
            for (run in line.runs) {
                text.append(run.run.text)
            }
            if (simple || plainBlock) {
                let a = if (block && anchor == "start") {
                    ""
                } else {
                    " text-anchor=\"" + anchor + "\""
                }
                body.append("<text" + attrs + pos + a + ">" + SvgEscaper.text(text.toString()) + "</text>")
            } else if (label.parsed.runs.size == 1) {
                body.append("<tspan" + pos + ">" + SvgEscaper.text(text.toString()) + "</tspan>")
            } else {
                var previous = ""
                var span = StringBuilder()
                var position = pos
                for (run in line.runs) {
                    var style = ""
                    if (run.run.font.weight >= 600 && !bold) {
                        style += " font-weight=\"var(--_w)\""
                    }
                    if (run.run.font.italic) {
                        style += " font-style=\"italic\""
                    }
                    if (run.run.font.monospace) {
                        style += " font-family=\"var(--_fm)\""
                    }
                    if (style != previous && !span.toString().isEmpty()) {
                        body.append("<tspan" + position + previous + ">" + SvgEscaper.text(span.toString()) + "</tspan>")
                        position = ""
                        span = StringBuilder()
                    }
                    previous = style
                    span.append(run.run.text)
                }
                body.append("<tspan" + position + previous + ">" + SvgEscaper.text(span.toString()) + "</tspan>")
            }
            y += step
        }
        if (simple || plainBlock) {
            return body.toString()
        }
        return "<text" + attrs + commonStyle + " text-anchor=\"middle\" xml:space=\"preserve\">" + body.toString() + "</text>"
    }
}

internal class ChartTools {
    let font: MermaidFontStyle
    let measurer: MermaidTextMeasurer
    let config: MermaidConfig
    let options: MermaidRenderOptions
    let prefix: String
    let palette: SeriesPalette
    ChartTools(options: MermaidRenderOptions, kind: DiagramKind, prefix: String) {
        this.options = options
        this.prefix = prefix + "."
        config = options.config
        font = mermaidThemeRoot(options, kind).font
        measurer = mermaidArialMetrics(options.textMeasurer)
        palette = SeriesPalette(options, kind)
    }
    func num(key: String, fallback: Float64): Float64 {
        if (let Some(MermaidThemeValue.Number(n)) <- config.familySettings.get(prefix + key)) {
            return n
        }
        return fallback
    }
    func flag(key: String, fallback!: Bool = true): Bool {
        if (let Some(MermaidThemeValue.Flag(v)) <- config.familySettings.get(prefix + key)) {
            return v
        }
        return fallback
    }
    func str(key: String, fallback!: String = ""): String {
        if (let Some(MermaidThemeValue.Text(v)) <- config.familySettings.get(prefix + key)) {
            return v
        }
        return fallback
    }
    func cap(natural: Float64, least: Float64): Float64 {
        let available = options.availableWidth ?? natural
        return if (available > 0.0) {
            max(min(natural, least), min(natural, available))
        } else {
            natural
        }
    }
    func text(raw: String, size: Float64, width: Float64, bold!: Bool = false, md!: Bool = false): ChartText {
        let style = MermaidFontStyle(family: font.family, size: size, weight: if (bold) {
            700
        } else {
            400
        }, lineHeight: 1.5)
        if (!raw.isEmpty() && raw.trimAscii().isEmpty()) {
            let run = MermaidLabelRun("",style)
            let metrics = measurer.measureText("",style)
            let line = MermaidMeasuredLine([MermaidMeasuredRun(run,0.0,metrics)],0.0,0.0,0.0,0.0)
            return ChartText(MermaidMeasuredLabel(MermaidParsedLabel(raw,[run]),[line],0.0,floor(size*1.5+0.5),
                0.0,false,false,None<String>),size,bold)
        }
        let measured = measureFlowchartLabel(raw, style, MermaidLabelRole.Node, md, Some(max(1.0, width)), measurer,
            compactOptions: options)
        return ChartText(mermaidMeasuredLineAdvances(measured,measurer),size,bold)
    }
    // kanban/render.ts fitLabel: keep the original line height when breaking an oversized word.
    func fit(raw: String, size: Float64, width: Float64, bold!: Bool = false, md!: Bool = false): ChartText {
        let natural = text(raw, size, width, bold: bold, md: md)
        if (natural.width <= width || natural.height == 0.0) {
            return natural
        }
        let lines = ArrayList<MermaidMeasuredLine>()
        var widest = 0.0
        for (line in natural.label.lines) {
            if (line.width <= width) {
                lines.add(line);
                widest = max(widest, line.width)
                continue
            }
            var runs = ArrayList<MermaidMeasuredRun>()
            var w = 0.0
            func commit(): Unit {
                widest = max(widest, w)
                lines.add(MermaidMeasuredLine(runs.toArray(), w, 0.0, 0.0, 0.0))
                runs = ArrayList<MermaidMeasuredRun>()
                w = 0.0
            }
            for (piece in line.runs) {
                let run = piece.run
                for (r in run.text.runes()) {
                    let ch = String(r)
                    let metrics = measurer.measureText(ch, run.font)
                    if (w > 0.0 && w + metrics.width > width) {
                        commit()
                    }
                    runs.add(
                        MermaidMeasuredRun(
                            MermaidLabelRun(ch, run.font, underline: run.underline, strike: run.strike, href: run.href,
                                color: run.color), w, metrics))
                    w += metrics.width
                }
            }
            commit()
        }
        let result = MermaidMeasuredLabel(natural.label.parsed, lines.toArray(), widest,
            Float64(lines.size) * natural.step, 0.0, natural.label.approximate, false, None<String>)
        return ChartText(result, size, bold)
    }
}

internal func chartFailed(context: MermaidSourceContext, kind: DiagramKind, message: String): MermaidPreparedRender {
    return MermaidPreparedRender(
        kind,
        context.body.size,
        {
            opts =>
                let svg = if (opts.errorSvg && !(opts.config.suppressErrorRendering ?? false)) {
                    ErrorSvgWriter().write("Mermaid parse error", message, opts)
                } else {
                    ""
                }
                MermaidRenderResult(svg, kind: kind, diagnostics: [message], supported: false)
        }
    )
}
