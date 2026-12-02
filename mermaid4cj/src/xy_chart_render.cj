package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper, familySvgDocument}
import std.math.{abs, floor, ceil, log10, pow}
import std.collection.ArrayList

// xyChart/ticks.ts: inverse integer steps avoid decimal rounding noise.
private func xyTickStep(span: Float64, count: Float64): Float64 {
    let raw = span / max(1.0, count)
    let power = floor(log10(raw))
    let unit = raw / pow(10.0, power)
    let factor = if (unit >= 7.07) {
        10.0
    } else if (unit >= 3.16) {
        5.0
    } else if (unit >= 1.41) {
        2.0
    } else {
        1.0
    }
    return if (power < 0.0) {
        -pow(10.0, -power) / factor
    } else {
        factor * pow(10.0, power)
    }
}

private func xyIndex(step: Float64, v: Float64): Float64 {
    return if (step > 0.0) {
        v / step
    } else {
        v * -step
    }
}

private func xyValue(step: Float64, i: Float64): Float64 {
    return if (step > 0.0) {
        i * step
    } else {
        i / -step
    }
}

private func xyTicks(lo: Float64, hi: Float64, step: Float64): Array<Float64> {
    var first = floor(xyIndex(step, lo) + 0.5)
    if (xyValue(step, first) < lo) {
        first += 1.0
    }
    var last = floor(xyIndex(step, hi) + 0.5)
    if (xyValue(step, last) > hi) {
        last -= 1.0
    }
    let result = ArrayList<Float64>()
    while (first <= last && result.size < 100) {
        result.add(xyValue(step, first));
        first += 1.0
    }
    return result.toArray()
}

private class XyMark {
    XyMark(let at: Float64, let label: ChartText) {}
}

private func xyGroup(name: String, attrs: String, body: String): String {
    return if (body.isEmpty()) {
        ""
    } else {
        "<g class=\"mermaid4cj-" + name + "\"" + attrs + ">" + body + "</g>"
    }
}

private func xyDimension(n: Float64, fallback: Float64): Float64 {
    return if (n > 0.0) {
        floor(min(4000.0, max(100.0, n)) + 0.5)
    } else {
        fallback
    }
}

private func xyRender(m: XyModel, opts: MermaidRenderOptions): String {
    let tools = ChartTools(opts, DiagramKind.XyChart, "xyChart")
    let size = tools.font.size
    let small = floor(size * 0.875 + 0.5)
    let tiny = floor(size * 0.75 + 0.5)
    let natural = xyDimension(tools.num("width", 700.0), 700.0)
    let width = tools.cap(natural, 240.0)
    let height = floor(xyDimension(tools.num("height", 500.0), 500.0) * max(0.6, width / natural) + 0.5)
    let horiz = (if (m.orientation.isEmpty()) {
        tools.str("chartOrientation")
    } else {
        m.orientation
    }) == "horizontal"
    let values = tools.flag("showDataLabel", fallback: false)
    let title = tools.text(if (tools.flag("showTitle")) {
        m.title
    } else {
        ""
    }, size, width - 16.0, bold: true)
    let legend = ArrayList<(Int64, ChartText)>()
    var legendWidth = 0.0
    var bars: Int64 = 0
    var count = max(1, if (m.band) {
        m.categories.size
    } else {
        1
    })
    var low = 1.0e300
    var high = -1.0e300
    var pointWidth = 0.0
    var valueWidth = 0.0
    for (i in 0..m.plots.size) {
        let p = m.plots[i]
        if (!m.band) {
            count = max(count, p.count)
        }
        if (p.bars) {
            bars++
        }
        if (!p.title.isEmpty() && tools.flag("showLegend")) {
            let text = tools.text(p.title, small, width * 0.3)
            legend.add((i, text));
            legendWidth = max(legendWidth, text.width + 20.0)
        }
        for (raw in p.values where !raw.isInf() && !raw.isNaN()) {
            let v = min(1.0e300, max(-1.0e300, raw))
            low = min(low, v)
            high = max(high, v)
            if (horiz && p.bars && values) {
                valueWidth = max(valueWidth, tools.text(mermaidJsNumberString(v), tiny, 4000.0).width)
            }
        }
        if (!p.bars) {
            for (label in p.labels where !label.isEmpty()) {
                pointWidth = max(pointWidth, tools.text(label, tiny, 4000.0).width)
            }
        }
    }
    let exact = m.ySet && m.y0 != m.y1 && !m.y0.isInf() && !m.y1.isInf()
    if (exact) {
        low = max(-1.0e300, min(m.y0, 1.0e300))
        high = max(-1.0e300, min(m.y1, 1.0e300))
    } else {
        if (low > high) {
            low = 0.0
            high = 0.0
        }
        if (bars > 0) {
            low = min(low, 0.0)
            high = max(high, 0.0)
        }
        if (low == high) {
            if (low == 0.0) {
                high = 1.0
            } else {
                low -= abs(low) / 2.0
                high += abs(high) / 2.0
            }
        }
    }
    let slot = 1.0 / Float64(count)
    let inset = if (m.band || bars > 0) {
        slot / 2.0
    } else {
        0.0
    }
    let ranged = !m.band && m.x0 != m.x1
    let legendSpace = if (legend.isEmpty()) {
        0.0
    } else {
        legendWidth + 24.0
    }
    let leftKey = if (horiz) {
        "xAxis."
    } else {
        "yAxis."
    }
    let bottomKey = if (horiz) {
        "yAxis."
    } else {
        "xAxis."
    }
    let leftTitle = tools.text(if (!tools.flag(leftKey + "showTitle")) {
        ""
    } else if (horiz) {
        m.xTitle
    } else {
        m.yTitle
    }, small, height * 0.8)
    let bottomTitle = tools.text(if (!tools.flag(bottomKey + "showTitle")) {
        ""
    } else if (horiz) {
        m.yTitle
    } else {
        m.xTitle
    }, small, width * 0.8)
    let leftTick = if (tools.flag(leftKey + "showTick")) {
        4.0
    } else {
        0.0
    }
    let bottomTick = if (tools.flag(bottomKey + "showTick")) {
        4.0
    } else {
        0.0
    }
    let leftLabels = tools.flag(leftKey + "showLabel")
    let bottomLabels = tools.flag(bottomKey + "showLabel")
    let categories = ArrayList<ChartText>()
    var categoryHeight = 0.0
    var categoryWidth = 0.0
    if (m.band && tools.flag("xAxis.showLabel")) {
        let wrap = if (horiz) {
            width * 0.3
        } else {
            max(48.0, (width - 80.0 - legendSpace) * slot - 8.0)
        }
        for (c in m.categories) {
            let text = tools.text(c, small, wrap)
            categories.add(text);
            categoryWidth = max(categoryWidth, text.width)
            categoryHeight = max(categoryHeight, text.height)
        }
    }
    func catMarks(length: Float64): Array<XyMark> {
        let marks = ArrayList<XyMark>()
        if (m.band) {
            let need = if (categories.isEmpty()) {
                8.0
            } else if (horiz) {
                categoryHeight
            } else {
                categoryWidth + 12.0
            }
            let every = max(1, Int64(ceil(need / (length * slot))))
            var i: Int64 = 0
            while (i < m.categories.size) {
                marks.add(XyMark((Float64(i) + 0.5) * slot, if (i < categories.size) {
                    categories[i]
                } else {
                    tools.text("", small, 1.0)
                }))
                i += every
            }
        } else if (ranged) {
            let step = xyTickStep(abs(m.x1 - m.x0), max(2.0, min(10.0, floor(length / (if (horiz) {
                32.0
            } else {
                80.0
            })))))
            for (v in xyTicks(min(m.x0, m.x1), max(m.x0, m.x1), step)) {
                marks.add(
                    XyMark(inset + (v - m.x0) / (m.x1 - m.x0) * (1.0 - 2.0 * inset),
                        tools.text(mermaidJsNumberString(v), small, 4000.0)))
            }
        } else {
            marks.add(XyMark(0.5, tools.text(mermaidJsNumberString(m.x0), small, 4000.0)))
        }
        return marks.toArray()
    }
    func valMarks(length: Float64, spacing: Float64): Array<XyMark> {
        let step = xyTickStep(abs(high - low), max(2.0, min(10.0, floor(length / spacing))))
        if (!exact) {
            low = xyValue(step, floor(xyIndex(step, low) + 1e-9))
            high = xyValue(step, ceil(xyIndex(step, high) - 1e-9))
        }
        let marks = ArrayList<XyMark>()
        for (v in xyTicks(min(low, high), max(low, high), step)) {
            marks.add(XyMark((v - low) / (high - low), tools.text(mermaidJsNumberString(v), small, 4000.0)))
        }
        return marks.toArray()
    }
    let lineHeight = floor(small * 1.5 + 0.5)
    let tinyHeight = floor(tiny * 1.5 + 0.5)
    let bh = if (!bottomLabels) {
        0.0
    } else if (horiz || !m.band) {
        lineHeight
    } else {
        categoryHeight
    }
    let bottomSpace = bottomTick + (if (bh > 0.0) {
        bh + 4.0
    } else {
        0.0
    }) + (if (bottomTitle.height > 0.0) {
        bottomTitle.height + 4.0
    } else {
        0.0
    })
    let head = if (horiz) {
        0.0
    } else if (pointWidth > 0.0 || values) {
        tinyHeight + 4.0
    } else if (leftLabels) {
        lineHeight / 2.0
    } else {
        0.0
    }
    let top = 8.0 + head + (if (title.height > 0.0) {
        title.height + 12.0
    } else {
        0.0
    })
    let ph = max(1.0, height - 8.0 - bottomSpace - top)
    let bottom = top + ph
    let lm = if (horiz) {
        catMarks(ph)
    } else {
        valMarks(ph, 56.0)
    }
    var lw = 0.0
    if (leftLabels) {
        for (mark in lm) {
            lw = max(lw, mark.label.width)
        }
    }
    let left = 8.0 + (if (leftTitle.height > 0.0) {
        leftTitle.height + 6.0
    } else {
        0.0
    }) + (if (lw > 0.0) {
        lw + 6.0
    } else {
        0.0
    }) + leftTick
    let reach = if (horiz) {
        min(width * 0.25, max(if (pointWidth > 0.0) {
            pointWidth + 12.0
        } else {
            0.0
        }, if (valueWidth > 0.0) {
            valueWidth + 8.0
        } else {
            0.0
        }))
    } else {
        0.0
    }
    var pw = max(1.0, width - 8.0 - left - legendSpace - reach)
    let bm = if (horiz) {
        valMarks(pw, 80.0)
    } else {
        catMarks(pw)
    }
    if (bottomLabels && legendSpace + reach == 0.0) {
        var over = 0.0
        for (mark in bm) {
            over = max(over, mark.at * pw + mark.label.width / 2.0 - pw)
        }
        pw = max(1.0, pw - over)
    }
    let right = left + pw
    func px(c: Float64, v: Float64): Float64 {
        return left + (if (horiz) {
            v
        } else {
            c
        }) * pw
    }
    func py(c: Float64, v: Float64): Float64 {
        return if (horiz) {
            top + c * ph
        } else {
            bottom - v * ph
        }
    }
    func rule(v: Float64): String {
        return if (horiz) {
            "M" + chartNum(px(0.0, v)) + "," + chartNum(top) + "V" + chartNum(bottom)
        } else {
            "M" + chartNum(left) + "," + chartNum(py(0.0, v)) + "H" + chartNum(right)
        }
    }
    let grid = StringBuilder()
    for (mark in (if (horiz) {
        bm
    } else {
        lm
    })) {
        grid.append(rule(mark.at))
    }
    let axis = StringBuilder()
    let labels = StringBuilder()
    if (tools.flag(leftKey + "showAxisLine")) {
        axis.append("M" + chartNum(left) + "," + chartNum(top) + "V" + chartNum(bottom))
    }
    if (tools.flag(bottomKey + "showAxisLine")) {
        axis.append("M" + chartNum(left) + "," + chartNum(bottom) + "H" + chartNum(right))
    }
    for (mark in lm) {
        let y = if (horiz) {
            top + mark.at * ph
        } else {
            bottom - mark.at * ph
        }
        if (leftTick > 0.0) {
            axis.append("M" + chartNum(left) + "," + chartNum(y) + "h-4")
        }
        if (leftLabels) {
            labels.append(mark.label.paint(left - leftTick - 6.0, y, anchor: "end"))
        }
    }
    for (mark in bm) {
        let x = left + mark.at * pw
        if (bottomTick > 0.0) {
            axis.append("M" + chartNum(x) + "," + chartNum(bottom) + "v4")
        }
        if (bottomLabels) {
            labels.append(mark.label.paint(x, bottom + bottomTick + 4.0 + mark.label.height / 2.0))
        }
    }
    let span = (if (horiz) {
        ph
    } else {
        pw
    }) * slot
    let thick = span * 0.7 / Float64(max(1, bars))
    let gap = if (bars > 1) {
        min(2.0, thick * 0.2)
    } else {
        0.0
    }
    let base = min(1.0, max(0.0, -low / (high - low)))
    if (bars > 0 && base > 0.0 && base < 1.0) {
        axis.append(rule(base))
    }
    let barOut = StringBuilder()
    let lineOut = StringBuilder()
    let outside = StringBuilder()
    let pointLabels = StringBuilder()
    var barIndex = 0.0
    for (idx in 0..m.plots.size) {
        let plot = m.plots[idx]
        let color = if (opts.cssVariables) { nineColor(idx).replace("--mermaid4cj-", "--mmd-") } else { tools.palette.color(idx) }
        let id = if (plot.title.isEmpty()) {
            ""
        } else {
            " data-id=\"" + SvgEscaper.attribute(plot.title) + "\""
        }
        let n = if (m.band) {
            min(plot.count, count)
        } else {
            plot.count
        }
        let offset = (barIndex - Float64(bars - 1) / 2.0) * thick - (thick - gap) / 2.0
        let shapes = StringBuilder();
        let path = StringBuilder()
        var pen = false;
        var lastValid = false;
        var pc = 0.0;
        var pv = 0.0
        for (i in 0..min(n, plot.values.size)) {
            let raw = plot.values[i]
            if (raw.isInf() || raw.isNaN()) {
                lastValid = false
                continue
            }
            let val = min(1.0e300, max(-1.0e300, raw))
            let c = if (m.band) {
                (Float64(i) + 0.5) * slot
            } else {
                inset + (if (n > 1) {
                    Float64(i) / Float64(n - 1)
                } else if (ranged) {
                    0.0
                } else {
                    0.5
                }) * (1.0 - 2.0 * inset)
            }
            let v = (val - low) / (high - low)
            if (plot.bars) {
                let toV = max(0.0, min(1.0, v));
                let from = min(base, toV);
                let end = max(base, toV)
                let bx = if (horiz) {
                    px(c, from)
                } else {
                    px(c, 0.0) + offset
                }
                let by = if (horiz) {
                    py(c, 0.0) + offset
                } else {
                    py(c, end)
                }
                let bw = if (horiz) {
                    (end - from) * pw
                } else {
                    thick - gap
                }
                let barHeight = if (horiz) {
                    thick - gap
                } else {
                    (end - from) * ph
                }
                shapes.append(
                    "<rect x=\"" + chartNum(bx) + "\" y=\"" + chartNum(by) + "\" width=\"" + chartNum(bw) +
                        "\" height=\"" + chartNum(barHeight) + "\"/>")
                if (values) {
                    let text = tools.text(mermaidJsNumberString(val), tiny, 4000.0)
                    let pos = toV >= base
                    if (horiz && barHeight >= tiny) {
                        outside.append(text.paint(if (pos) {
                            bx + bw + 6.0
                        } else {
                            bx - 6.0
                        }, by + barHeight / 2.0, anchor: if (pos) {
                            "start"
                        } else {
                            "end"
                        }))
                    } else if (!horiz && text.width + 2.0 <= span / Float64(bars)) {
                        outside.append(text.paint(bx + bw / 2.0, if (pos) {
                            by - tinyHeight / 2.0 - 2.0
                        } else {
                            by + barHeight + tinyHeight / 2.0 + 2.0
                        }))
                    }
                }
            } else {
                let visible = v >= 0.0 && v <= 1.0
                if (!lastValid) {
                    if (visible) {
                        path.append("M" + chartNum(px(c, v)) + "," + chartNum(py(c, v)))
                    }
                } else {
                    let dv = v - pv
                    var t0 = 0.0;
                    var t1 = 1.0
                    if (dv != 0.0) {
                        let a = -pv / dv;
                        let b = (1.0 - pv) / dv;
                        t0 = max(0.0, min(a, b))
                        t1 = min(1.0, max(a, b))
                    } else if (!visible) {
                        t0 = 2.0
                    }
                    if (t0 <= t1) {
                        if (!pen || t0 > 0.0) {
                            path.append(
                                "M" + chartNum(px(pc + (c - pc) * t0, pv + dv * t0)) + "," + chartNum(
                                    py(pc + (c - pc) * t0, pv + dv * t0)))
                        }
                        path.append(
                            "L" + chartNum(px(pc + (c - pc) * t1, pv + dv * t1)) + "," + chartNum(
                                py(pc + (c - pc) * t1, pv + dv * t1)))
                    }
                }
                pc = c
                pv = v
                pen = visible
                lastValid = true
                if (!visible) {
                    continue
                }
                let cx = px(c, v);
                let cy = py(c, v)
                if (span >= 12.0) {
                    shapes.append("<circle cx=\"" + chartNum(cx) + "\" cy=\"" + chartNum(cy) + "\" r=\"3\"/>")
                }
                if (i < plot.labels.size && !plot.labels[i].isEmpty()) {
                    let text = tools.text(plot.labels[i], tiny, 4000.0)
                    pointLabels.append(if (horiz) {
                        text.paint(cx + 10.0, cy, anchor: "start")
                    } else {
                        text.paint(max(min(cx, right - text.width / 2.0), left + text.width / 2.0),
                            cy - 6.0 - text.height / 2.0)
                    })
                }
            }
        }
        if (plot.bars) {
            barOut.append("<g class=\"mermaid4cj-series mermaid4cj-bars\"" + id + " fill=\"" + color + "\">" + shapes.toString() +
                "</g>");
            barIndex += 1.0
        } else {
            lineOut.append("<g class=\"mermaid4cj-series mermaid4cj-line\"" + id + " fill=\"" + color + "\">")
            if (!path.toString().isEmpty()) {
                lineOut.append(
                    "<path d=\"" + path.toString() + "\" fill=\"none\" stroke=\"" + color +
                        "\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/>")
            }
            lineOut.append(shapes.toString() + "</g>")
        }
    }
    let titles = StringBuilder()
    if (leftTitle.height > 0.0) {
        titles.append(
            "<g transform=\"translate(" + chartNum(8.0 + leftTitle.height / 2.0) + "," + chartNum(top + ph / 2.0) +
                ") rotate(-90)\">" + leftTitle.paint(0.0, 0.0) + "</g>")
    }
    titles.append(bottomTitle.paint(left + pw / 2.0, height - 8.0 - bottomTitle.height / 2.0))
    var legendHeight = 0.0
    for ((_, lab) in legend) {
        legendHeight += max(26.0, lab.height + 6.0)
    }
    var ly = top + max(0.0, (ph - legendHeight) / 2.0)
    let lx = right + reach + 24.0;
    let legendOut = StringBuilder()
    for ((i, lab) in legend) {
        let row = max(26.0, lab.height + 6.0)
        if (ly + row > height) {
            break
        }
        let y = ly + row / 2.0
        let color = if (opts.cssVariables) { nineColor(i).replace("--mermaid4cj-", "--mmd-") } else { tools.palette.color(i) }
        legendOut.append("<g class=\"mermaid4cj-legend-item\" data-id=\"" + SvgEscaper.attribute(m.plots[i].title) + "\">")
        legendOut.append(if (m.plots[i].bars) {
            "<rect x=\"" + chartNum(lx) + "\" y=\"" + chartNum(y - 6.0) +
                "\" width=\"12\" height=\"12\" rx=\"2\" fill=\"" + color + "\"/>"
        } else {
            "<path d=\"M" + chartNum(lx) + "," + chartNum(y) + "h12\" stroke=\"" + color +
                "\" stroke-width=\"2\" stroke-linecap=\"round\"/>"
        })
        legendOut.append(lab.paint(lx + 20.0 + lab.width / 2.0, y) + "</g>");
        ly += row
    }
    let smallAttr = " font-size=\"" + chartNum(small) + "\""
    let tinyAttr = " font-size=\"" + chartNum(tiny) + "\""
    let content = title.paint(width / 2.0, 8.0 + title.height / 2.0,
        attrs: " class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"") + (if (grid.toString().isEmpty()) {
        ""
    } else {
        "<path class=\"mermaid4cj-grid\" d=\"" + grid.toString() + "\" stroke=\"var(--_a)\"/>"
    }) + "<g class=\"mermaid4cj-plot\">" + barOut.toString() + lineOut.toString() + "</g>" + (if (axis.toString().isEmpty()) {
        ""
    } else {
        "<path class=\"mermaid4cj-axis\" d=\"" + axis.toString() + "\" fill=\"none\" stroke=\"var(--_b)\"/>"
    }) + xyGroup("axis-labels", smallAttr + " fill=\"var(--_m)\"", labels.toString()) + xyGroup("axis-titles", smallAttr,
        titles.toString()) + xyGroup("data-labels", tinyAttr, outside.toString()) + xyGroup("point-labels", tinyAttr,
        pointLabels.toString()) + xyGroup("legend", smallAttr, legendOut.toString())
    return familySvgDocument(opts, DiagramKind.XyChart, "xychart", width, height, content)
}

internal func prepareXyChart(context: MermaidSourceContext): MermaidPreparedRender {
    try {
        let model = XyParser(context.body).parse(context.metadata.title ?? "")
        return MermaidPreparedRender(DiagramKind.XyChart, context.body.size, {
            opts => MermaidRenderResult(xyRender(model, opts), kind: DiagramKind.XyChart)
        })
    } catch (e: Exception) {
        return chartFailed(context, DiagramKind.XyChart, e.message)
    }
}
