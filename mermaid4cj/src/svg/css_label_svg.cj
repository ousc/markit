package mermaid4cj.svg

import mermaid4cj.core.{MermaidLabelRun, MermaidMeasuredLabel, MermaidMeasuredLine, mermaidSafeHref}
import mermaid4cj.svg.xml.XmlWriter
import std.collection.ArrayList
import std.convert.*
import std.regex.Regex

private let cssSvgNumber = Regex("[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?")

internal func svgPlainCssLabel(label: MermaidMeasuredLabel): Bool {
    if (let Some(plan) <- label.styledPlan && plan.transform.isNone() && !label.parsed.source.contains("<")) {
        let font = plan.rootStyle.font
        for (run in label.parsed.runs) {
            let actual = run.font
            if (run.href.isSome() || run.color.isSome() || run.underline || run.strike ||
                actual.family != font.family || actual.size != font.size || actual.weight != font.weight ||
                actual.italic != font.italic || actual.monospace != font.monospace ||
                actual.letterSpacing != font.letterSpacing || actual.baselineShift != font.baselineShift) {
                return false
            }
        }
        return true
    }
    return false
}

// Path command syntax is supplied by the geometry planner. Round only its
// numeric tokens, with the same precision as individually emitted coordinates.
internal func svgCssPath(value: String): String {
    let result = StringBuilder()
    var from: Int64 = 0
    for (matchValue in cssSvgNumber.lazyFindAll(value)) {
        let span = matchValue.matchPosition()
        result.append(value[from..span.start])
        result.append(svgRouteCoordinate(Float64.parse(value[span.start..span.end])))
        from = span.end
    }
    result.append(value[from..])
    return result.toString()
}

internal func appendCssLabel(out: XmlWriter, label: MermaidMeasuredLabel, classes: String, x: Float64,
    top: Float64, anchor!: ?String = Some("middle"), fill!: ?String = None, dataId!: ?String = None,
    title!: Bool = false, heading!: Bool = false, fillAfterPosition!: Bool = false, semanticSpans!: Bool = false,
    leftLines!: Bool = false, inlineStyle!: ?String = None, centeredBaseline!: Bool = false, fontSize!: ?Float64 = None, preserveSpace!: Bool = false, stroke!: ?String = None, strokeAfterFill!: Bool = false, outlineWidth!: ?String = None, outlineJoin!: ?String = None,
    continuousSpans!: Bool = false, escapeQuotes!: Bool = false): Unit {
    if (label.lines.isEmpty() || label.parsed.plainText().isEmpty()) {
        return
    }
    if (leftLines) {
        for (line in label.lines) {
            let single = MermaidMeasuredLabel(label.parsed, [line], label.width, label.height,
                label.inkPadding, label.approximate, label.overflow, label.geometryIdentity)
            appendCssLabel(out, single, classes, x + line.width / 2.0, top, fill: fill,
                semanticSpans: semanticSpans, inlineStyle: inlineStyle, continuousSpans: continuousSpans,
                escapeQuotes: escapeQuotes)
        }
        return
    }
    // the renderer sharedStyle: lift emphasis common to every nonempty span onto text.
    var anyRun = false
    var sharedBold = true
    var sharedItalic = true
    var sharedMono = true
    for (line in label.lines) {
        for (measured in line.runs) {
            if (!measured.run.text.isEmpty()) {
                anyRun = true
                sharedBold = sharedBold && measured.run.font.weight >= 700
                sharedItalic = sharedItalic && measured.run.font.italic
                sharedMono = sharedMono && measured.run.font.monospace
            }
        }
    }
    sharedBold = sharedBold && anyRun
    sharedItalic = sharedItalic && anyRun
    sharedMono = sharedMono && anyRun
    out.start("text")
    if (!classes.isEmpty()) {
        out.attribute("class", classes)
    }
    if (let Some(size) <- fontSize) {
        out.attribute("font-size", svgRouteCoordinate(size))
    }
    if (let Some(id) <- dataId) {
        out.attribute("data-id", id)
    }
    if (let Some(value) <- stroke && !strokeAfterFill) { out.attribute("stroke", value) }
    if (let Some(value) <- fill && !fillAfterPosition) {
        out.attribute("fill", value)
    }
    if (let Some(value) <- stroke && strokeAfterFill) { out.attribute("stroke", value) }
    if (let Some(value) <- outlineWidth) { out.attribute("stroke-width", value) }
    if (let Some(value) <- outlineJoin) { out.attribute("stroke-linejoin", value) }
    if (let Some(value) <- inlineStyle) {
        out.attribute("style", value)
    }
    if (title) {
        out.attribute("font-weight", "var(--_tw)")
    } else if (heading) {
        out.attribute("font-weight", "var(--_hw)")
    } else if (sharedBold) {
        out.attribute("font-weight", "var(--_w)")
    }
    if (sharedItalic) { out.attribute("font-style", "italic") }
    if (sharedMono) { out.attribute("font-family", "var(--_fm)") }
    let spanRuns = semanticSpans || continuousSpans
    let compactLines: Array<Array<MermaidLabelRun>> = if (spanRuns) {
        Array<Array<MermaidLabelRun>>(label.lines.size, {i =>
            let line = label.lines[i]
            if (semanticSpans) { line.semanticRuns.getOrThrow() } else { cssContinuousLabelRuns(line) }
        })
    } else {
        []
    }
    let spans = preserveSpace || title || heading || label.lines.size > 1 || sharedBold || sharedItalic || sharedMono ||
        compactLines.iterator().any({line => line.size != 1 ||
            line.iterator().any({run => run.href.isSome() || run.underline || run.strike ||
                run.color.isSome() || run.font.baselineShift != 0.0})})
    // the renderer centers plain lines within their measured box before applying the font baseline offset.
    // Styled plans already place their own baselines and can have nonuniform line heights.
    let baseline = {i: Int64 =>
        if (centeredBaseline && label.styledPlan.isNone() && !label.lines[i].runs.isEmpty() &&
            label.lines[i].runs.iterator().all({run =>
                run.run.font.size == label.lines[i].runs[0].run.font.size && run.run.font.baselineShift == 0.0
            })) {
            let step = label.height / Float64(label.lines.size)
            (Float64(i) + 0.5) * step + 0.35 * label.lines[i].runs[0].run.font.size
        } else { label.lines[i].baseline }
    }
    if (!spans) {
        out.attribute("x", svgRouteCoordinate(x))
        out.attribute("y", svgRouteCoordinate(top + baseline(0)))
    }
    if (let Some(value) <- anchor) {
        out.attribute("text-anchor", value)
    }
    if (let Some(value) <- fill && fillAfterPosition) {
        out.attribute("fill", value)
    }
    if (spans) {
        out.attribute("xml:space", "preserve")
    }
    for (row in 0..label.lines.size) {
        let line = label.lines[row]
        if (spans && !spanRuns) {
            out.start("tspan")
            out.attribute("x", svgRouteCoordinate(x))
            out.attribute("y", svgRouteCoordinate(top + baseline(row)))
        }
        let runCount = if (spanRuns) { compactLines[row].size } else { line.runs.size }
        if (runCount == 0) {
            if (spanRuns && spans) {
                out.start("tspan")
                out.attribute("x", svgRouteCoordinate(x))
                out.attribute("y", svgRouteCoordinate(top + baseline(row)))
            }
            out.text(" ")
            if (spanRuns && spans) { out.end() }
        }
        var activeHref = None<String>
        for (i in 0..runCount) {
            let run = if (spanRuns) { compactLines[row][i] } else { line.runs[i].run }
            let href = if (spanRuns) { run.href.flatMap({url => mermaidSafeHref(url)}) } else { None<String> }
            if (href != activeHref) {
                if (activeHref.isSome()) { out.end() }
                if (let Some(url) <- href) {
                    out.start("a")
                    out.attribute("href", url)
                }
                activeHref = href
            }
            let styled = (run.font.weight >= 700 && !sharedBold) ||
                (run.font.italic && !sharedItalic) || (run.font.monospace && !sharedMono) ||
                run.underline || run.strike || run.color.isSome() || run.font.baselineShift != 0.0
            let span = styled || (spanRuns && spans)
            if (span) {
                out.start("tspan")
                if (spanRuns && spans && i == 0) {
                    out.attribute("x", svgRouteCoordinate(x))
                    out.attribute("y", svgRouteCoordinate(top + baseline(row)))
                }
                if (run.font.weight >= 700 && !sharedBold) { out.attribute("font-weight", "var(--_w)") }
                if (run.font.italic && !sharedItalic) { out.attribute("font-style", "italic") }
                if (run.font.monospace && !sharedMono) { out.attribute("font-family", "var(--_fm)") }
                if (run.underline || run.strike) {
                    out.attribute("text-decoration", if (run.underline && run.strike) { "underline line-through" }
                        else if (run.underline) { "underline" } else { "line-through" })
                }
                if (let Some(color) <- run.color) { out.attribute("fill", color) }
                if (run.font.baselineShift != 0.0) {
                    out.attribute("baseline-shift", svgRouteCoordinate(run.font.baselineShift))
                }
            }
            out.text(run.text, escapeQuotes: escapeQuotes)
            if (span) { out.end() }
        }
        if (activeHref.isSome()) { out.end() }
        if (spans && !spanRuns) {
            out.end()
        }
    }
    out.end()
}

private func cssContinuousLabelRuns(line: MermaidMeasuredLine): Array<MermaidLabelRun> {
    let runs = ArrayList<MermaidLabelRun>()
    var active = None<MermaidLabelRun>
    var text = StringBuilder()
    for (piece in line.runs) {
        let run = piece.run
        if (run.text.isEmpty()) { continue }
        if (let Some(previous) <- active && !cssSameLabelRun(previous, run)) {
            runs.add(MermaidLabelRun(text.toString(), previous.font, underline: previous.underline,
                strike: previous.strike, href: previous.href, color: previous.color))
            text = StringBuilder()
        }
        active = Some(run)
        text.append(run.text)
    }
    if (let Some(run) <- active) {
        runs.add(MermaidLabelRun(text.toString(), run.font, underline: run.underline,
            strike: run.strike, href: run.href, color: run.color))
    }
    return runs.toArray()
}

private func cssSameLabelRun(a: MermaidLabelRun, b: MermaidLabelRun): Bool {
    let af = a.font
    let bf = b.font
    return af.family == bf.family && af.size == bf.size && af.weight == bf.weight && af.italic == bf.italic &&
        af.monospace == bf.monospace && af.letterSpacing == bf.letterSpacing && af.baselineShift == bf.baselineShift &&
        a.underline == b.underline && a.strike == b.strike && a.href == b.href && a.color == b.color
}

internal func supportsSemanticCssLabel(label: MermaidMeasuredLabel): Bool {
    if (let Some(plan) <- label.styledPlan && plan.transform.isNone()) {
        let font = plan.rootStyle.font
        return label.lines.iterator().all({line => line.semanticRuns.isSome()}) &&
            label.parsed.runs.iterator().all({run =>
            (run.font.weight == 400 || run.font.weight == 700) && run.font.size == font.size &&
            run.font.family == font.family && run.font.letterSpacing == font.letterSpacing
        })
    }
    return false
}


// the renderer backs a measured edge label with a symmetric four-pixel inset.
internal func appendSvgLabelBackground(out: XmlWriter, label: MermaidMeasuredLabel, classes: String,
    cx: Float64, cy: Float64, fill: String, insetX!: Float64 = 4.0, insetY!: Float64 = 0.0,
    contentWidth!: ?Float64 = None, stroke!: ?String = None): Unit {
    let height = label.height - 2.0 * insetY
    let measuredWidth = contentWidth ?? label.width
    if (measuredWidth <= 0.0 || height <= 0.0) { return }
    let width = measuredWidth + 2.0 * insetX
    out.start("rect")
    if (!classes.isEmpty()) { out.attribute("class", classes) }
    out.attribute("x", svgRouteCoordinate(cx - width / 2.0))
    out.attribute("y", svgRouteCoordinate(cy - height / 2.0))
    out.attribute("width", svgRouteCoordinate(width))
    out.attribute("height", svgRouteCoordinate(height))
    out.attribute("rx", "3")
    out.attribute("fill", fill)
    if (let Some(value) <- stroke) { out.attribute("stroke", value) }
    out.end()
}
