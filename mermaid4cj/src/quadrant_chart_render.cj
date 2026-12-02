package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper, familySvgDocument}
import std.collection.{ArrayList, HashMap}
import std.math.floor
import std.convert.*

private class QuadrantBox {
    QuadrantBox(let x0: Float64, let y0: Float64, let x1: Float64, let y1: Float64) {}
    func intersects(b: QuadrantBox): Bool {
        return x0 < x1 && y0 < y1 && b.x0 < x1 && b.x1 > x0 && b.y0 < y1 && b.y1 > y0
    }
}

private class QuadrantDot {
    QuadrantDot(let x: Float64, let y: Float64, let reach: Float64, let label: ChartText) {}
}

private func quadSizeAttr(own: Float64, inherited: Float64): String {
    return if (own == inherited) {
        ""
    } else {
        " font-size=\"" + chartNum(own) + "\""
    }
}

private func quadHexStyle(raw: String): String {
    return if (raw.startsWith("#")) {
        raw
    } else {
        "#" + raw
    }
}

private func quadRender(m: QuadrantModel, opts: MermaidRenderOptions): String {
    let tools = ChartTools(opts, DiagramKind.QuadrantChart, "quadrantChart")
    let size = tools.font.size
    func length(key: String, fallback: Float64, limit: Float64): Float64 {
        let v = tools.num(key, fallback)
        return if (v >= 0.0) {
            min(v, limit)
        } else {
            fallback
        }
    }
    func fontSize(key: String, fallback: Float64): Float64 {
        return max(4.0, min(72.0, tools.num(key, fallback)))
    }
    func label(word: QuadrantWord, font: Float64, width: Float64): ChartText {
        return tools.text(word.text, font, max(width, 40.0), md: word.markdown)
    }
    let titleSize = fontSize("titleFontSize", size)
    let quadrantSize = fontSize("quadrantLabelFontSize", size)
    let xSize = fontSize("xAxisLabelFontSize", floor(size * 0.875 + 0.5))
    let ySize = fontSize("yAxisLabelFontSize", floor(size * 0.875 + 0.5))
    let pointSize = fontSize("pointLabelFontSize", floor(size * 0.75 + 0.5))
    let natural = floor(max(100.0, length("chartWidth", 500.0, 4000.0)) + 0.5)
    let width = floor(tools.cap(natural, 280.0) + 0.5)
    let height = floor(max(100.0, length("chartHeight", 500.0, 4000.0)) * width / natural + 0.5)
    let outer = length("quadrantPadding", 8.0, 200.0)
    let xp = length("xAxisLabelPadding", 5.0, 200.0);
    let yp = length("yAxisLabelPadding", 5.0, 200.0)
    let hasPoints = !m.points.isEmpty()
    let title = tools.text(m.title, titleSize, max(width - 2.0 * outer, 40.0), bold: true)
    let titlePad = length("titlePadding", 10.0, 200.0)
    let titleSpace = if (title.height > 0.0) {
        title.height + titlePad
    } else {
        0.0
    }
    let hasX = !m.axes[0].text.isEmpty() || !m.axes[1].text.isEmpty()
    let hasY = !m.axes[2].text.isEmpty() || !m.axes[3].text.isEmpty()
    let below = hasPoints || tools.str("xAxisPosition") == "bottom"
    let right = tools.str("yAxisPosition") == "right"
    let side = width - 2.0 * outer
    let xl = label(m.axes[0], xSize, if (!m.axes[1].text.isEmpty()) {
        side / 2.0 - 16.0
    } else {
        side
    })
    let xr = label(m.axes[1], xSize, side / 2.0 - 16.0)
    let xHeight = max(xl.height, xr.height)
    let xs = if (hasX) {
        xHeight + xp
    } else {
        0.0
    }
    let tall = height - 2.0 * outer - titleSpace - xs
    let yb = label(m.axes[2], ySize, if (!m.axes[3].text.isEmpty()) {
        tall / 2.0 - 16.0
    } else {
        tall
    })
    let yt = label(m.axes[3], ySize, tall / 2.0 - 16.0)
    let yHeight = max(yb.height, yt.height)
    let ys = if (hasY) {
        yHeight + yp
    } else {
        0.0
    }
    let left = outer + (if (right) {
        0.0
    } else {
        ys
    });
    let top = outer + titleSpace + (if (below) {
        0.0
    } else {
        xs
    })
    let w = max(0.0, side - ys);
    let h = max(0.0, tall)
    let tw = max(0.0, (w - 4.0) / 2.0);
    let th = max(0.0, (h - 4.0) / 2.0)
    let taken = ArrayList<QuadrantBox>()
    taken.add(QuadrantBox(left + tw, top, left + w - tw, top + h))
    taken.add(QuadrantBox(left, top + th, left + w, top + h - th))
    let textTop = length("quadrantTextTopPadding", 5.0, 200.0)
    let out = StringBuilder(
        title.paint(width / 2.0, titlePad / 2.0 + title.height / 2.0,
            attrs: " class=\"mermaid4cj-title\"" + quadSizeAttr(titleSize, size) + " font-weight=\"var(--_tw)\""))
    out.append("<g class=\"mermaid4cj-quadrants\" fill=\"var(--_s)\" stroke=\"var(--_b)\">")
    for (k in 0..4) {
        let x = if (k == 0 || k == 3) {
            left + w - tw
        } else {
            left
        }
        let y = if (k < 2) {
            top
        } else {
            top + h - th
        }
        let text = label(m.labels[k], quadrantSize, tw - 16.0)
        let cx = x + tw / 2.0;
        let cy = if (hasPoints) {
            y + textTop + text.height / 2.0
        } else {
            y + th / 2.0
        }
        taken.add(QuadrantBox(cx - text.width / 2.0, cy - text.height / 2.0, cx + text.width / 2.0, cy + text.height /
            2.0))
        out.append(
            "<g class=\"mermaid4cj-quadrant\" data-id=\"" + (k + 1).toString() + "\"><rect x=\"" + chartNum(x) + "\" y=\"" +
                chartNum(y) + "\" width=\"" + chartNum(tw) + "\" height=\"" + chartNum(th) +
                "\" style=\"rx:var(--_r)\"/>" + text.paint(cx, cy,
                attrs: " class=\"mermaid4cj-label\"" + quadSizeAttr(quadrantSize, size) +
                    " fill=\"var(--_fg)\" stroke=\"none\"") + "</g>")
    }
    out.append("</g>")
    if (hasX || hasY) {
        out.append("<g class=\"mermaid4cj-axis-labels\" font-size=\"" + chartNum(xSize) + "\" fill=\"var(--_m)\">")
        if (hasX) {
            let y = if (below) {
                top + h + xp + xHeight / 2.0
            } else {
                top - xp - xHeight / 2.0
            }
            out.append(xl.paint(if (xr.height > 0.0) {
                left + w / 4.0
            } else {
                left + xl.width / 2.0
            }, y) + xr.paint(left + w * 0.75, y))
        }
        if (hasY) {
            let x = if (right) {
                left + w + yp + yHeight / 2.0
            } else {
                left - yp - yHeight / 2.0
            }
            for ((text, y) in [(yb, if (yt.height > 0.0) {
                    top + h * 0.75
                } else {
                    top + h - yb.width / 2.0
                }), (yt, top + h / 4.0)]) {
                if (text.height > 0.0) {
                    out.append(
                        "<g transform=\"translate(" + chartNum(x) + "," + chartNum(y) + ") rotate(-90)\"" +
                            quadSizeAttr(ySize, xSize) + ">" + text.paint(0.0, 0.0) + "</g>")
                }
            }
        }
        out.append("</g>")
    }
    let radius = length("pointRadius", 5.0, 200.0);
    let pad = length("pointTextPadding", 5.0, 200.0)
    let fill = tools.palette.color(0)
    let circles = ArrayList<String>();
    let dots = ArrayList<QuadrantDot>()
    for (p in m.points where p.x >= 0.0 && p.x <= 1.0 && p.y >= 0.0 && p.y <= 1.0) {
        let shared = m.classes.get(p.cls)
        func style(key: String): ?String {
            return p.styles.get(key) ?? shared.flatMap({s => s.get(key)})
        }
        let r = min(style("radius").map({v => Float64.parse(v)}) ?? radius, 2000.0)
        let color = style("color");
        let stroke = style("stroke-color");
        let thick = style("stroke-width")
        let cx = left + p.x * w;
        let cy = top + (1.0 - p.y) * h
        let thickNum = thick.map({v => Float64.parse(v[..v.size - 2])}) ?? 0.0
        dots.add(QuadrantDot(cx, cy, r + min(thickNum, 400.0) / 2.0, label(p.text, pointSize, w)))
        var css = ""
        if (let Some(v) <- color) {
            css += "fill:" + quadHexStyle(v) + ";"
        }
        if (let Some(v) <- thick) {
            if (let Some(s) <- stroke) {
                css += "stroke:" + quadHexStyle(s) + ";"
            }
            css += "stroke-width:" + v + ";"
        }
        let cls = if (p.cls.isEmpty()) {
            ""
        } else {
            " " + p.cls
        }
        circles.add(
            "<circle class=\"mermaid4cj-point" + cls + "\" data-id=\"" + SvgEscaper.attribute(p.text.text) + "\" cx=\"" +
                chartNum(cx) + "\" cy=\"" + chartNum(cy) + "\" r=\"" + chartNum(r) + "\"" + (if (thick.isSome() &&
                stroke.isNone()) {
                " stroke=\"" + fill + "\""
            } else {
                ""
            }) + (if (css.isEmpty()) {
                ""
            } else {
                " style=\"" + css + "\""
            }) + "/>")
    }
    if (!dots.isEmpty()) {
        out.append("<g class=\"mermaid4cj-points\" fill=\"" + fill + "\">")
        for (k in 0..circles.size) {
            out.append(circles[circles.size - 1 - k])
        }
        out.append("</g><g class=\"mermaid4cj-point-labels\" font-size=\"" + chartNum(pointSize) + "\">")
        let careful = dots.size <= 300
        if (careful) {
            for (dot in dots) {
                taken.add(QuadrantBox(dot.x - dot.reach, dot.y - dot.reach, dot.x + dot.reach, dot.y + dot.reach))
            }
        }
        for (d in dots) {
            let text = d.label;
            let halfW = text.width / 2.0;
            let halfH = text.size * 0.6 + (text.height - text.step) / 2.0
            let away = d.reach + pad;
            let inset = min(away, max(0.0, (tw - text.width) / 2.0))
            let heading = 2 + (if (d.x < left + w / 2.0) {
                if (d.y < top + h / 2.0) {
                    1
                } else {
                    2
                }
            } else if (d.y < top + h / 2.0) {
                0
            } else {
                3
            })
            let spots = [(d.x, d.y + away + halfH), (d.x, d.y - away - halfH), (d.x + away + halfW, d.y),
                (d.x - away - halfW, d.y), (d.x, max(d.y + away, taken[heading].y1 + pad) + halfH)]
            var tx = d.x;
            var ty = spots[0][1];
            var found = false
            for (k in 0..10) {
                let spot = k % 5;
                let margin = if (spot == 4) {
                    inset
                } else {
                    0.0
                }
                let x = if ((spot < 2 || spot == 4) && text.width < w) {
                    min(max(spots[spot][0], left + halfW + margin), left + w - halfW - margin)
                } else {
                    spots[spot][0]
                }
                let y = spots[spot][1]
                let b = QuadrantBox(x - halfW, y - halfH, x + halfW, y + halfH)
                if (b.x0 < left || b.x1 > left + w || b.y0 < top || b.y1 > top + h) {
                    continue
                }
                var free = true
                if (careful) {
                    for (idx in (if (k < 5) {
                        0
                    } else {
                        2
                    })..taken.size) {
                        if (taken[idx].intersects(b)) {
                            free = false
                            break
                        }
                    }
                }
                if (!found || free) {
                    found = true
                    tx = x
                    ty = y
                }
                if (free) {
                    break
                }
            }
            if (careful) {
                taken.add(QuadrantBox(tx - halfW, ty - halfH, tx + halfW, ty + halfH))
            }
            out.append(text.paint(tx, ty, attrs: " class=\"mermaid4cj-label\""))
        }
        out.append("</g>")
    }
    return familySvgDocument(opts, DiagramKind.QuadrantChart, "quadrantChart", width, height, out.toString())
}

internal func prepareQuadrantChart(context: MermaidSourceContext): MermaidPreparedRender {
    try {
        let model = quadParse(context.body, context.metadata.title ?? "")
        return MermaidPreparedRender(DiagramKind.QuadrantChart, context.body.size, {
            opts => MermaidRenderResult(quadRender(model, opts), kind: DiagramKind.QuadrantChart)
        })
    } catch (e: Exception) {
        return chartFailed(context, DiagramKind.QuadrantChart, e.message)
    }
}
