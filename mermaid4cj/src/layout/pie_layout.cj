// Pie layout adapted from reference render.ts and fit-width.ts.
// Copyright (c) 2026 kepano. MIT.
package mermaid4cj.layout

import mermaid4cj.core.*
import std.collection.{ArrayList, HashMap}
import std.math.{ceil, floor, sin, cos, abs, sqrt}
import std.sync.Mutex

protected class PieLayoutText {
    protected PieLayoutText(protected let prepared: MermaidPreparedLabel, protected let element: MermaidStyleElement,
        protected let inherited: MermaidComputedStyle, protected let source: String,
        protected let role: MermaidTextRole, protected let widthLimit: Float64, protected let span: ?MermaidSourceSpan,
        protected let nativeLines: Bool) {}
    protected prop width: Float64 {
        get() {
            return prepared.logicalCellWidth
        }
    }
    protected prop height: Float64 {
        get() {
            return prepared.logicalCellHeight
        }
    }
    protected prop rightInk: Float64 {
        get() {
            return prepared.geometry.width - prepared.geometry.contentOffsetX
        }
    }
}

protected class PieLayoutSlice {
    protected PieLayoutSlice(protected let index: Int64, protected let share: Float64, protected let start: Float64,
        protected let end: Float64, protected let percent: PieLayoutText, protected let x: Float64,
        protected let y: Float64, protected let outside: Bool, protected let highlighted: Bool) {}
}

protected class PieLayoutLegend {
    protected PieLayoutLegend(protected let index: Int64, protected let label: PieLayoutText, protected let x: Float64,
        protected let y: Float64) {}
}

// Same-request geometry and prepared text. No model, style work or facets enter the memo.
protected class PieLayoutResult {
    protected PieLayoutResult(protected let width: Float64, protected let height: Float64, protected let cx: Float64,
        protected let cy: Float64, protected let radius: Float64, protected let inner: Float64,
        protected let title: PieLayoutText, protected let slices: Array<PieLayoutSlice>,
        protected let legend: Array<PieLayoutLegend>, protected let root: MermaidStyleElement,
        protected let rootStyle: MermaidComputedStyle, protected let groups: Array<MermaidStyleElement>,
        protected let groupStyles: Array<MermaidComputedStyle>, protected let legendPosition: String,
        protected let diagnostics: Array<String>) {}
}

private func pieMin(a: Float64, b: Float64): Float64 {
    return if (a < b) {
        a
    } else {
        b
    }
}

private func pieMax(a: Float64, b: Float64): Float64 {
    return if (a > b) {
        a
    } else {
        b
    }
}

private func piePercentDistance(label: PieLayoutText, angle: Float64, share: Float64,
    radius: Float64, inner: Float64, requested: Float64): ?Float64 {
    let measured = label.prepared.geometry
    if (measured.lines.isEmpty()) {
        return Some(requested)
    }
    let line = measured.lines[0]
    let baselineOffset = measured.styledPlan.getOrThrow().rootStyle.font.size * 0.35
    let (halfWidth, halfHeight) = if (label.nativeLines) {
        // The browser shapes this line as a unit. Per-atom fallback reserves
        // include extra blank space and would move otherwise fitting labels.
        (label.width / 2.0, pieMax(line.ascent - baselineOffset, line.descent + baselineOffset))
    } else {
        let ink = label.prepared.logicalInkBounds
        let baseline = line.baseline - baselineOffset
        (pieMax(abs(ink[0] - label.width / 2.0), abs(ink[2] - label.width / 2.0)),
            pieMax(abs(ink[1] - baseline), abs(ink[3] - baseline)))
    }
    let halfSweep = share * 3.141592653589793
    // Angular clearance decides whether a percentage belongs outside the rim.
    // Moving a narrow label along its bisector changes the requested position
    // without providing the outside margin needed by the plot and its legend.
    if (share < 0.5 && 2.0 * requested * sin(halfSweep) < label.width + 6.0) {
        return None<Float64>
    }
    if (inner == 0.0) {
        return Some(requested)
    }
    let mid = angle + halfSweep
    let radial = halfWidth * abs(sin(mid)) + halfHeight * abs(cos(mid))
    let outer = pieMax(0.0, radius - 0.5)
    let square = radial * radial + outer * outer - halfWidth * halfWidth - halfHeight * halfHeight
    if (square < 0.0) {
        return None<Float64>
    }
    // Preserve the renderer’s requested radius within the ring. The established rim
    // guard keeps labels at textPosition=1 inside the donut; a position wholly
    // inside its hole still needs a readable position in the ring.
    let maximum = sqrt(square) - radial
    let minimum = if (requested < inner) { inner + 0.5 + radial } else { 0.0 }
    return if (minimum <= maximum) {
        Some(pieMax(minimum, pieMin(requested, maximum)))
    } else {
        None<Float64>
    }
}

// Equivalent to positive Number.toFixed(0), without rounding p+0.5 first.
protected func pieRoundedPercent(value: Float64): Int64 {
    let lower = floor(value)
    return Int64(lower) + if (value - lower >= 0.5) {
        1
    } else {
        0
    }
}

protected class PieLayout {
    private let mutex = Mutex()
    private var memo = HashMap<String, MermaidMeasuredLabel>()
    protected PieLayout() {}

    private func previous(): HashMap<String, MermaidMeasuredLabel> {
        synchronized(mutex) {
            let result = HashMap<String, MermaidMeasuredLabel>()
            for ((key, geometry) in memo) {
                result[key] = mermaidMeasuredGeometrySnapshot(geometry)
            }
            return result
        }
    }
    protected func layout(diagram: PieDiagram, options: MermaidRenderOptions): PieLayoutResult {
        let old = previous()
        let current = HashMap<String, MermaidMeasuredLabel>()
        let requestLabels = HashMap<String, PieLayoutText>()
        var target = options.availableWidth
        if (target.isNone()) {
            if (let Some(width) <- options.config.pie.useWidth) {
                if (width > 0.0 && !width.isNaN() && !width.isInf()) {
                    target = width
                }
            }
        }
        if (let Some(width) <- target) {
            if (width <= 0.0 || width.isNaN() || width.isInf()) {
                throw IllegalArgumentException("pie.layout.available-width: finite positive host width required")
            }
        }
        var result = draw(diagram, options, 120.0, false, target, old, current, requestLabels)
        if (let Some(width) <- target) {
            if (result.width > width) {
                // Give a wide side legend the compact plot when it moves below.
                let sideLegend = result.legendPosition == "left" || result.legendPosition == "right"
                var diameter = if (sideLegend &&
                    result.legend.iterator().any({item => item.label.width + 36.0 > width})) {
                    140.0
                } else {
                    240.0
                }
                result = draw(diagram, options, diameter / 2.0, true, target, old, current, requestLabels)
                var round: Int64 = 0
                while (round < 3 && result.width > width && diameter > 140.0) {
                    diameter = pieMax(140.0, diameter - (result.width - width))
                    result = draw(diagram, options, diameter / 2.0, true, target, old, current, requestLabels)
                    round++
                }
                if (result.width > width) {
                    let messages = ArrayList<String>()
                    for (message in result.diagnostics) {
                        messages.add(message)
                    }
                    messages.add(
                        "warning pie.layout.available-width: Minimum readable plot and measured labels exceed the host width; complete bounds are retained")
                    result = PieLayoutResult(result.width, result.height, result.cx, result.cy, result.radius,
                        result.inner, result.title, result.slices, result.legend, result.root, result.rootStyle,
                        result.groups, result.groupStyles, result.legendPosition, messages.toArray())
                }
            }
        }
        synchronized(mutex) {
            let selected = HashMap<String, MermaidMeasuredLabel>()
            for ((key, geometry) in current) {
                selected[key] = mermaidMeasuredGeometrySnapshot(geometry)
            }
            memo = selected
        }
        return result
    }

    private func measure(source: String, role: MermaidTextRole, element: MermaidStyleElement,
        parent: MermaidComputedStyle, resolver: MermaidStyleResolver, options: MermaidRenderOptions, width: Float64,
        span: ?MermaidSourceSpan, key: String, old: HashMap<String, MermaidMeasuredLabel>,
        current: HashMap<String, MermaidMeasuredLabel>, requestLabels: HashMap<String, PieLayoutText>,
        nativeLines: Bool): PieLayoutText {
        if (let Some(prepared) <- requestLabels.get(key)) {
            return prepared
        }
        let input = mermaidTextPresentation(options, DiagramKind.Pie, role, options.tokens)
        let attributes = input.properties
        // Placement uses the logical cell; ink reserves do not enlarge layout advances.
        attributes["text-anchor"] = "start"
        attributes.remove("font-size")
        attributes.remove("fill")
        let facet = MermaidStyleElement(element.tag, id: element.id, classes: element.classes, attributes: attributes,
            parent: element.parent, previousSibling: element.previousSibling, index: element.index, count: element.count)
        let reused = if (current.contains(key)) {
            Some(current[key])
        } else {
            old.get(key)
        }
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Plain, html: true)
        let semantic = nativeLines && options.cssVariables && role == MermaidTextRole.PieLegend && source.contains("<")
        let geometry = if (semantic) {
            profile.withSemanticSpans()
            reused.flatMap({label =>
                if (label.lines.iterator().all({line => line.semanticRuns.isSome()})) {
                    Some(label)
                } else {
                    None<MermaidMeasuredLabel>
                }
            })
        } else {
            reused
        }
        let prepared = MermaidLabelLayout.prepareStyled(source, profile,
            facet, resolver, measurer: options.textMeasurer, inherited: parent, availableWidth: width,
            fontRevision: options.fontRevision, span: span, reuseGeometry: geometry,
            presentationDeclarations: input.declarationFacts)
        current[key] = mermaidMeasuredGeometrySnapshot(prepared.geometry)
        let result = PieLayoutText(prepared, facet, parent, source, role, width, span,
            nativeLines && !source.contains("<"))
        requestLabels[key] = result
        return result
    }

    private func draw(diagram: PieDiagram, options: MermaidRenderOptions, radius: Float64, tight: Bool,
        target: ?Float64, old: HashMap<String, MermaidMeasuredLabel>, current: HashMap<String, MermaidMeasuredLabel>,
        requestLabels: HashMap<String, PieLayoutText>): PieLayoutResult {
        let config = options.config.pie
        let nativeLines = options.textMeasurer is DefaultMermaidTextMeasurer && !options.isConfigExplicit("themeCSS")
        let position = config.textPosition ?? 0.75
        let textPosition = if (position >= 0.0 && position <= 1.0) {
            position
        } else {
            0.75
        }
        let hole = config.donutHole ?? 0.0
        let inner = if (hole > 0.0 && hole <= 0.9) {
            hole * radius
        } else {
            0.0
        }
        let placed = config.legendPosition ?? "right"
        let legendPosition = if (tight && (placed == "left" || placed == "right")) {
            "bottom"
        } else {
            placed
        }
        let attributes = HashMap<String, String>()
        attributes["width"] = ""
        attributes["height"] = ""
        attributes["viewBox"] = ""
        attributes["style"] = ""
        let root = MermaidStyleElement("svg", id: options.idPrefix,
            classes: [options.classPrefix + "-pie", "mermaid4cj-pie"], attributes: attributes,
            pendingAttributeValues: ["width", "height", "viewBox", "style"])
        let resolver = MermaidStyleResolver(options)
        let input = mermaidTextPresentation(options, DiagramKind.Pie, MermaidTextRole.Node, options.tokens)
        let properties = input.rootProperties
        for ((key, value) in SeriesPalette(options, DiagramKind.Pie).rootProperties) {
            properties[key] = value
        }
        let rootStyle = resolver.resolveThemePresentation(root, properties: properties,
            declarations: input.rootDeclarationFacts)
        let metadata = mermaidOutputMetadataPlan(options, fallbackTitle: "Mermaid pie diagram")
        let metadataCount = (if (metadata[0].isSome()) {
            1
        } else {
            0
        }) + (if (metadata[1].isSome()) {
            1
        } else {
            0
        })
        let rootCount = metadataCount + 5
        let style = MermaidStyleElement("style", parent: root, index: metadataCount + 1, count: rootCount)
        let groups = ArrayList<MermaidStyleElement>()
        var sibling = style
        let groupNames = ["pie-title-layer", "pie-slices", "pie-slice-labels", "pie-legend"]
        let groupStyles = ArrayList<MermaidComputedStyle>()
        let paintWork = MermaidSvgPaintWork("")
        let theme = options
            .tokens
            .resolve(options.cssVariables, variables: rootStyle.properties,
                facts: MermaidStaticColorFacts(currentColor: rootStyle.readProperty("color")),
                declarations: rootStyle.specifiedCustomProperties)
        for (i in 0..groupNames.size) {
            let name = groupNames[i]
            let attrs = HashMap<String, String>();
            attrs["style"] = ""
            attrs["transform"] = ""
            if (i == 2 || i == 3) {
                attrs["font-size"] = mermaidJsNumberString(floor(rootStyle.font.size * 0.875 + 0.5)) + "px"
            }
            attrs["fill"] = if (i == 2) {
                theme.background
            } else {
                theme.foreground
            }
            if (i == 1) {
                attrs["stroke"] = theme.background
                attrs["stroke-width"] = "1"
                attrs["stroke-linejoin"] = "round"
            }
            let group = MermaidStyleElement("g", classes: [name], attributes: attrs, parent: root,
                previousSibling: sibling, index: metadataCount + i + 2, count: rootCount,
                pendingAttributeValues: ["style", "transform"])
            groups.add(group);
            sibling = group
            groupStyles.add(
                paintWork.resolveGeometry(resolver, group, inherited: rootStyle, presentation: pieSvgPresentation(attrs)))
        }
        let messages = ArrayList<String>()
        let titleSource = if (options.sourceContext.flatMap({c => c.metadata.titleSpan}).isSome()) {
            mermaidMetadataPlainText(diagram.title ?? "")
        } else {
            diagram.title ?? ""
        }
        let title = measure(titleSource, MermaidTextRole.Title,
            MermaidStyleElement("text", classes: ["pie-title", "pieTitleText"], parent: groups[0]), groupStyles[0],
            resolver, options, target.map({width => pieMax(80.0, width - 16.0)}).getOrDefault({=> 4000.0}),
            options.sourceContext.flatMap({c => c.metadata.titleSpan}), "title", old, current, requestLabels, nativeLines)
        let titleHeight = if (title.height > 0.0) {
            title.height + 16.0
        } else {
            0.0
        }
        var sum = 0.0
        for (slice in diagram.slices) {
            if (slice.value < 0.0) {
                throw IllegalArgumentException(
                    "pie.value.negative: a negative manual value has no static pie arc representation")
            }
            sum += slice.value
        }
        let legends = ArrayList<PieLayoutText>()
        let legendRows = ArrayList<Float64>()
        var legendWidth = 0.0
        var legendHeight = 0.0
        let stacked = legendPosition == "top" || legendPosition == "bottom"
        let legendLimit = if (tight && stacked) {
            target.map({width => pieMax(1.0, width - 36.0)}).getOrDefault({=> 4000.0})
        } else {
            4000.0
        }
        var previousLegend: ?MermaidStyleElement = None
        for (i in 0..diagram.slices.size) {
            let slice = diagram.slices[i]
            let attrs = HashMap<String, String>();
            attrs["data-id"] = slice.label
            attrs["style"] = ""
            let item = MermaidStyleElement("g", classes: ["pie-legend-item", "legend"], attributes: attrs,
                parent: groups[3], previousSibling: previousLegend, index: i + 1, count: diagram.slices.size,
                pendingAttributeValues: ["style"])
            previousLegend = item
            let swatch = MermaidStyleElement("rect", parent: item, index: 1, count: 2)
            let element = MermaidStyleElement("text", classes: ["pie-legend-label"], parent: item,
                previousSibling: swatch, index: 2, count: 2)
            let source = slice.label + if (diagram.showData) {
                " [" + mermaidJsNumberString(slice.value) + "]"
            } else {
                ""
            }
            let itemStyle = paintWork.resolveGeometry(resolver, item, inherited: groupStyles[3])
            // Plain legends keep their single-line layout at narrow widths.
            let limit = if (nativeLines && !source.contains("<")) { 4000.0 } else { legendLimit }
            var label = measure(source, MermaidTextRole.PieLegend, element, itemStyle, resolver, options,
                limit, slice.labelSpan, "legend-${i}:${limit.toBits()}", old, current, requestLabels, nativeLines)
            if (!label.nativeLines && tight && stacked && label.rightInk > legendLimit && label.rightInk > label.width) {
                let retry = pieMax(1.0, legendLimit - (label.rightInk - label.width))
                label = measure(source, MermaidTextRole.PieLegend, element, itemStyle, resolver, options,
                    retry, slice.labelSpan, "legend-${i}:${retry.toBits()}", old, current, requestLabels, nativeLines)
            }
            legends.add(label);
            let row = pieMax(26.0, if (label.nativeLines && label.prepared.geometry.lines.size == 1) {
                label.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size
            } else {
                label.height
            })
            legendRows.add(legendHeight + row / 2.0)
            legendHeight += row
            legendWidth = pieMax(legendWidth, if (!label.nativeLines && tight && stacked) {
                pieMax(label.width, label.rightInk)
            } else {
                label.width
            })
        }
        if (!legends.isEmpty()) {
            legendWidth += 20.0
        }
        let total = sum
        let shares = Array<Float64>(
            diagram.slices.size,
            {
                i =>
                    let share = if (total > 0.0) {
                        diagram.slices[i].value / total
                    } else {
                        0.0
                    }
                    if (share * 100.0 >= 1.0 && pieRoundedPercent(share * 100.0) != 0) {
                        share
                    } else {
                        0.0
                    }
            }
        )
        var visibleCount: Int64 = 0
        for (share in shares) {
            if (share > 0.0) {
                visibleCount++
            }
        }
        let percent = ArrayList<PieLayoutText>()
        let visibleIndices = ArrayList<Int64>()
        let distances = ArrayList<?Float64>()
        var previousPercent: ?MermaidStyleElement = None
        var outsideMargin = 0.0
        var percentAngle = 0.0
        for (i in 0..shares.size) {
            let share = shares[i]
            if (share <= 0.0) {
                continue
            }
            let element = MermaidStyleElement("text", classes: ["pie-label", "slice"], parent: groups[2],
                previousSibling: previousPercent, index: percent.size + 1, count: visibleCount)
            previousPercent = element
            let label = measure(pieRoundedPercent(share * 100.0).toString() + "%", MermaidTextRole.PieSlice, element,
                groupStyles[2], resolver, options, 4000.0, diagram.slices[i].valueSpan, "percent-${i}", old, current,
                requestLabels, nativeLines)
            percent.add(label);
            visibleIndices.add(i)
            let distance = piePercentDistance(label, percentAngle, share, radius, inner, radius * textPosition)
            distances.add(distance)
            percentAngle += share * 6.283185307179586
            if (distance.isNone()) {
                outsideMargin = 28.0
            }
        }
        let side = legendPosition == "left" || legendPosition == "right" || legendPosition == "center"
        let diameter = (radius + outsideMargin) * 2.0
        var width = diameter;
        var height = diameter
        if (legendPosition == "left" || legendPosition == "right") {
            width += if (legendWidth > 0.0) {
                32.0 + legendWidth
            } else {
                0.0
            }
            height = pieMax(height, legendHeight)
        } else if (stacked) {
            width = pieMax(width, legendWidth)
            height += if (legendHeight > 0.0) {
                20.0 + legendHeight
            } else {
                0.0
            }
        }
        width = pieMax(width, title.width)
        let cx = 8.0 + if (legendPosition == "left") {
            legendWidth + 32.0 + diameter / 2.0
        } else if (legendPosition == "right") {
            diameter / 2.0
        } else {
            width / 2.0
        }
        let bodyTop = 8.0 + titleHeight
        let cy = bodyTop + if (legendPosition == "top") {
            legendHeight + 20.0 + diameter / 2.0
        } else if (stacked) {
            diameter / 2.0
        } else {
            height / 2.0
        }
        let slices = ArrayList<PieLayoutSlice>()
        let outsideX = ArrayList<Float64>();
        let outsideY = ArrayList<Float64>();
        let outsideWidth = ArrayList<Float64>()
        var angle = 0.0
        for (slot in 0..percent.size) {
            let index = visibleIndices[slot];
            let share = shares[index];
            let end = angle + share * 6.283185307179586
            let mid = (angle + end) / 2.0;
            let label = percent[slot]
            let outside = distances[slot].isNone()
            var at = mid
            let rim = radius + 14.0
            if (outside) {
                var step: Int64 = 0;
                var collision = true
                while (step < 360 && collision) {
                    collision = false
                    let x = sin(at) * rim;
                    let y = -cos(at) * rim
                    for (j in 0..outsideX.size) {
                        if (abs(x - outsideX[j]) < (label.width + outsideWidth[j]) / 2.0 + 2.0 && abs(y - outsideY[j]) <
                            label.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size + 2.0) {
                            collision = true
                            break
                        }
                    }
                    if (collision) {
                        at += 2.0 / rim
                        step++
                    }
                }
            }
            let distance = distances[slot].getOrDefault({=> rim})
            let x = sin(at) * distance;
            let y = -cos(at) * distance
            if (outside) {
                outsideX.add(x);
                outsideY.add(y);
                outsideWidth.add(label.width)
            }
            slices.add(
                PieLayoutSlice(index, share, angle, end, label, x, y, outside,
                    config.highlightSlice != Some("hover") && config.highlightSlice == Some(diagram.slices[index].label)))
            angle = end
        }
        let lx = if (legendPosition == "right") {
            cx + diameter / 2.0 + 32.0
        } else if (legendPosition == "left") {
            8.0
        } else if (legendPosition == "center") {
            cx - legendWidth / 2.0
        } else {
            8.0 + (width - legendWidth) / 2.0
        }
        let ly = if (legendPosition == "left" || legendPosition == "right") {
            bodyTop + (height - legendHeight) / 2.0
        } else if (legendPosition == "center") {
            cy - legendHeight / 2.0
        } else if (legendPosition == "top") {
            bodyTop
        } else {
            bodyTop + diameter + 20.0
        }
        let legend = Array<PieLayoutLegend>(legends.size,
            {i => PieLayoutLegend(i, legends[i], lx, ly + legendRows[i])})
        for (label in legends) {
            pieLayoutMessages(messages, label.prepared.geometry.diagnostics)
        }
        for (label in percent) {
            pieLayoutMessages(messages, label.prepared.geometry.diagnostics)
        }
        pieLayoutMessages(messages, title.prepared.geometry.diagnostics)
        let look = config.look ?? options.config.look ?? "classic"
        if (look == "neo") {
            messages.add(
                "warning pie.look: Fixed Pie has no distinct neo circular primitive; explicit author CSS and tokens remain active")
        }
        let selectedEngine = if (config.layout.isSome()) {
            config.layout
        } else {
            options.config.layout
        }
        if (let Some(engine) <- selectedEngine) {
            if (engine != "dagre") {
                messages.add(
                    "warning pie.layout: Pie uses its dedicated radial layout; external graph engine " + engine +
                        " is not applied")
            }
        }
        return PieLayoutResult(ceil(width + 16.0), ceil(height + titleHeight + 16.0), cx, cy, radius, inner, title,
            slices.toArray(), legend, root, rootStyle, groups.toArray(), groupStyles.toArray(), legendPosition,
            messages.toArray())
    }
}

protected func pieLayoutMessages(out: ArrayList<String>, messages: Array<String>): Unit {
    for (message in messages) {
        let value = if (message.startsWith("warning ") || message.startsWith("error ")) {
            message
        } else {
            "warning label.measure: " + message
        }
        if (!out.contains(value)) {
            out.add(value)
        }
    }
}

// Presentation attributes of this producer only; metadata/path bytes stay attributes.
protected func pieSvgPresentation(attributes: HashMap<String, String>): HashMap<String, String> {
    let result = HashMap<String, String>()
    for (name in ["fill", "stroke", "stroke-width", "stroke-linejoin", "stroke-linecap", "stroke-dasharray",
        "fill-opacity", "stroke-opacity", "opacity", "font-size", "transform", "x", "y", "width", "height", "rx", "ry",
        "r", "cx", "cy"]) {
        if (let Some(value) <- attributes.get(name)) {
            if (!value.isEmpty()) {
                result[name] = value
            }
        }
    }
    return result
}
