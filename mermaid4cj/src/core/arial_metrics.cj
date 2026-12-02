package mermaid4cj.core

// Source: upstream src/text/{metrics,measurer}.ts (MIT).
// Without a host canvas, the renderer uses Arial advance units and the JS UTF-16 width rules.
private let arialRegularUnits: Array<Int64> = [278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278,
    278, 556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556, 1015, 667, 667, 722, 722, 667,
    611, 778, 722, 278, 500, 667, 556, 833, 722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278,
    278, 469, 556, 333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556, 556, 556, 333, 500,
    278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584]
private let arialBoldUnits: Array<Int64> = [278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278,
    278, 556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 333, 333, 584, 584, 584, 611, 975, 722, 722, 722, 722, 667,
    611, 778, 722, 278, 556, 722, 611, 833, 722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 333, 278,
    333, 584, 556, 333, 556, 611, 556, 611, 556, 333, 611, 611, 278, 278, 556, 278, 889, 611, 611, 611, 611, 389, 556,
    333, 611, 556, 778, 556, 556, 500, 389, 280, 389, 584]

protected func mermaidArialMetrics(host: MermaidTextMeasurer): MermaidTextMeasurer {
    return if (host is DefaultMermaidTextMeasurer) {
        ArialTableMeasurer()
    } else {
        host
    }
}

private class ArialTableMeasurer <: MermaidTextMeasurer {
    public func cacheIdentity(): ?String {
        return Some("mermaid4cj-1.13.0-table-metrics")
    }
    public func countLines(s: String): Int64 {
        return DefaultMermaidTextMeasurer().countLines(s)
    }
    public func measureText(s: String): Float64 {
        return measureText(s, MermaidFontStyle()).width
    }
    public func measureText(s: String, font: MermaidFontStyle): MermaidTextMetrics {
        let widths = if (font.weight >= 600) {
            arialBoldUnits
        } else {
            arialRegularUnits
        }
        var units: Int64 = 0
        for (r in s.runes()) {
            let c = UInt32(r)
            if (c < 32) {
                continue
            }
            if (c < 127) {
                units += if (font.monospace) {
                    600
                } else {
                    widths[Int64(c) - 32]
                };
                continue
            }
            if (c == 0xAD || (c >= 0x300 && c <= 0x36F) || (c >= 0x200B && c <= 0x200F) || (c >= 0xFE00 && c <= 0xFE0F) ||
                c == 0xFEFF) {
                continue
            }
            let wide = c >= 0x10000 || (c >= 0x1100 && c <= 0x115F) || (c >= 0x2E80 && c <= 0xA4CF) || (c >= 0xAC00 &&
                c <= 0xD7A3) || (c >= 0xF900 && c <= 0xFAFF) || (c >= 0xFE30 && c <= 0xFE4F) || (c >= 0xFF00 && c <=
                0xFF60) || (c >= 0xFFE0 && c <= 0xFFE6)
            units += if (wide) {
                if (font.monospace) {
                    1200
                } else {
                    1000
                }
            } else if (font.monospace) {
                600
            } else {
                580
            }
        }
        return MermaidTextMetrics(Float64(units) * font.size / 1000.0, font.size * 0.8, font.size * 0.2,
            font.size * font.lineHeight)
    }
}

protected func mermaidMeasuredLineAdvances(label:MermaidMeasuredLabel,measurer:MermaidTextMeasurer):MermaidMeasuredLabel{
    if(label.parsed.runs.size!=1 || label.lines.isEmpty()){return label}
    let font=label.parsed.runs[0].font
    let lines=Array<MermaidMeasuredLine>(label.lines.size,{i=>
        let line=label.lines[i]
        let value=StringBuilder()
        for(run in line.runs){value.append(run.run.text)}
        let advance=measurer.measureText(value.toString(),font).width
        MermaidMeasuredLine(line.runs,advance,line.baseline,line.ascent,line.descent)
    })
    var width=0.0
    for(line in lines){width=max(width,line.width)}
    return MermaidMeasuredLabel(label.parsed,lines,width,label.height,label.inkPadding,label.approximate,
        label.overflow,label.geometryIdentity,contentOffsetX:label.contentOffsetX,diagnostics:label.diagnostics)
}
