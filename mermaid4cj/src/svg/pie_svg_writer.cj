// Pie geometry/painting adapted from reference; all labels use Core plans.
// Copyright (c) 2026 kepano. MIT.
package mermaid4cj.svg

import mermaid4cj.core.*
import mermaid4cj.layout.{PieLayout, PieLayoutResult, PieLayoutText, PieLayoutSlice, GraphPoint, pieSvgPresentation}
import std.collection.{ArrayList, HashMap}
import std.math.{abs, sin, cos, tan, ceil, floor}
import std.sync.Mutex
import mermaid4cj.svg.xml.XmlWriter

private class PiePaintText {
    let label: MermaidMeasuredLabel
    let box: Array<Float64>
    let x: Float64
    let y: Float64
    let nativeLines: Bool
    let leftAligned: Bool
    let inherited: MermaidComputedStyle
    let semanticCenter: ?Float64

    PiePaintText(label: MermaidMeasuredLabel, box: Array<Float64>, x: Float64, y: Float64,
        nativeLines: Bool, leftAligned: Bool, inherited: MermaidComputedStyle, semanticCenter!: ?Float64 = None) {
        this.label = label
        this.box = box
        this.x = x
        this.y = y
        this.nativeLines = nativeLines
        this.leftAligned = leftAligned
        this.inherited = inherited
        this.semanticCenter = semanticCenter
    }
}

private class PiePaintShape {
    let tag: String
    let attributes: HashMap<String, String>
    let classes: Array<String>
    let style: MermaidComputedStyle
    let matrix: MermaidAffineTransform
    let box: Array<Float64>
    let rough: ?MermaidRoughDrawable
    PiePaintShape(tag: String, attributes: HashMap<String, String>, classes: Array<String>, style: MermaidComputedStyle,
        matrix: MermaidAffineTransform, box: Array<Float64>, rough: ?MermaidRoughDrawable) {
        this.tag = tag
        this.attributes = attributes
        this.classes = classes
        this.style = style
        this.matrix = matrix
        this.box = box
        this.rough = rough
    }
}

public class PieSvgWriter {
    private let engine = PieLayout()
    private let mutex = Mutex()
    private var roughMemo = HashMap<String, MermaidRoughDrawable>()
    public PieSvgWriter() {}
    public func write(diagram: PieDiagram, options: MermaidRenderOptions): String {
        return writeMeasured(diagram, options)[0]
    }
    protected func plan(diagram: PieDiagram, options: MermaidRenderOptions): PieLayoutResult {
        return engine.layout(diagram, options)
    }
    private func roughPath(key: String, path: MermaidCurvePath, options: MermaidRenderOptions, stroke: Float64,
        filled: Bool, current: HashMap<String, MermaidRoughDrawable>): MermaidRoughDrawable {
        let old = synchronized(mutex) {
            roughMemo.get(key).map({v => MermaidRoughDrawable(v.outline.snapshot(), v.fill.snapshot(), v.solid)})
        }
        let result = old.getOrDefault({
            => pieSketchContour(path, options.config.handDrawnSeed ?? 0.0, stroke, filled)
        })
        current[key] = result
        return result
    }
    protected func writeMeasured(diagram: PieDiagram, options: MermaidRenderOptions): (String, Array<String>) {
        let layout = engine.layout(diagram, options)
        let compactText = options.config.themeCSS.isNone()
        let sketched = (options.config.pie.look ?? options.config.look ?? "classic") == "handDrawn"
        let messages = ArrayList<String>()
        addMessages(messages, layout.diagnostics)
        let resolver = MermaidStyleResolver(options)
        let work = MermaidSvgPaintWork("")
        let input = mermaidTextPresentation(options, DiagramKind.Pie, MermaidTextRole.Node, options.tokens)
        let rootProperties = input.rootProperties
        for ((name, value) in SeriesPalette(options, DiagramKind.Pie).rootProperties) {
            rootProperties[name] = value
        }
        let rootAttributes = HashMap<String, String>()
        rootAttributes["width"] = svgRouteCoordinate(layout.width)
        rootAttributes["height"] = svgRouteCoordinate(layout.height)
        rootAttributes["viewBox"] = "0 0 " + svgRouteCoordinate(layout.width) + " " + svgRouteCoordinate(layout.height)
        let fit = sizing(options)
        rootAttributes["style"] = ";" + fit
        let root = MermaidStyleElement("svg", id: options.idPrefix, classes: layout.root.classes,
            attributes: rootAttributes)
        let rootStyle = work.resolvePaint(resolver, root, layout.rootStyle, presentation: rootProperties,
            presentationDeclarations: input.rootDeclarationFacts)
        let alignRequested = options.cssVariables && compactText && !sketched
        let paintScope = SvgPaintScope(rootStyle, options)
        let paints = options
            .tokens
            .resolve(options.cssVariables, variables: rootStyle.properties,
                facts: MermaidStaticColorFacts(currentColor: rootStyle.readProperty("color")),
                declarations: rootStyle.specifiedCustomProperties)
        let series = SeriesPalette(options, DiagramKind.Pie, currentColor: rootStyle.readProperty("color"))
        let groupElements = ArrayList<MermaidStyleElement>()
        let groupStyles = ArrayList<MermaidComputedStyle>()
        let groupMatrices = ArrayList<MermaidAffineTransform>()
        for (i in 0..layout.groups.size) {
            let attrs = layout.groups[i].attributes
            if (i == 1 || i == 2) {
                attrs["transform"] = MermaidAffineTransform(e: layout.cx, f: layout.cy).css()
            }
            let original = layout.groups[i]
            let facet = MermaidStyleElement("g", classes: original.classes, attributes: attrs, parent: root,
                previousSibling: original.previousSibling.map({v => finalFacet(v, root)}), index: original.index,
                count: original.count, pendingAttributeValues: ["transform", "style"])
            let geometry = work.resolveGeometry(resolver, facet, inherited: rootStyle,
                presentation: pieSvgPresentation(attrs))
            let transform = mermaidSvgShapeTransform(geometry,
                (-layout.radius, -layout.radius, layout.radius * 2.0, layout.radius * 2.0), rootStyle.font.size,
                viewport: (0.0, 0.0, layout.width, layout.height), context: options.sourceContext)
            addMessages(messages, transform[1])
            let style = work.resolvePaint(resolver, facet, geometry, inherited: rootStyle,
                presentation: pieSvgPresentation(attrs))
            styleMessages(messages, style)
            let actual = attrs.clone();
            actual["transform"] = transform[0].css()
            let final = MermaidStyleElement("g", classes: facet.classes, attributes: actual, parent: root,
                previousSibling: facet.previousSibling, index: facet.index, count: facet.count,
                pendingAttributeValues: ["style"])
            groupElements.add(final);
            groupStyles.add(style);
            groupMatrices.add(transform[0])
        }
        let roughNow = HashMap<String, MermaidRoughDrawable>()
        let shapeCount = if (layout.slices.isEmpty()) {
            1
        } else {
            layout.slices.size
        }
        let slices = ArrayList<PiePaintShape>()
        var previousSlice: ?MermaidStyleElement = None
        if (layout.slices.isEmpty()) {
            let attrs = HashMap<String, String>();
            attrs["r"] = num(layout.radius)
            attrs["fill"] = "none"
            attrs["stroke"] = paints.border
            let facet = MermaidStyleElement("circle", classes: ["pie-slice", "pieCircle"], attributes: attrs,
                parent: groupElements[1])
            slices.add(
                shape(facet, attrs, layout, resolver, groupStyles[1], options, None<MermaidCurvePath>, sketched, "empty",
                    roughNow, messages))
        } else {
            for (position in 0..layout.slices.size) {
                let slice = layout.slices[position];
                let model = diagram.slices[slice.index]
                let attrs = HashMap<String, String>()
                attrs["data-id"] = model.label
                attrs["data-label"] = model.label
                attrs["data-value"] = num(model.value)
                attrs["data-percent"] = num(slice.share * 100.0)
                attrs["d"] = arcPath(slice.start, slice.end, layout.radius, layout.inner)
                attrs["fill"] = series.color(slice.index, variables: rootStyle.properties)
                attrs["stroke"] = paints.background
                attrs["stroke-width"] = "1"
                attrs["stroke-linejoin"] = "round"
                let classes = ArrayList<String>();
                classes.add("pie-slice");
                classes.add("pieCircle")
                if (slice.highlighted) {
                    classes.add("highlighted");
                    attrs["transform"] = "scale(1.05)"
                    attrs["opacity"] = "1"
                }
                if (options.config.pie.highlightSlice == Some("hover")) {
                    classes.add("highlightedOnHover")
                }
                let facet = MermaidStyleElement("path", classes: classes.toArray(), attributes: attrs,
                    parent: groupElements[1], previousSibling: previousSlice, index: position + 1, count: shapeCount)
                previousSlice = facet
                let ideal = if (sketched) {
                    Some(arcCurve(slice.start, slice.end, layout.radius, layout.inner))
                } else {
                    None<MermaidCurvePath>
                }
                slices.add(
                    shape(facet, attrs, layout, resolver, groupStyles[1], options, ideal, sketched,
                        "slice-${slice.index}", roughNow, messages,
                        naturalBox: arcBounds(slice.start, slice.end, layout.radius, layout.inner)))
            }
        }
        let actualGroups = groupElements.toArray()
        let percents = ArrayList<PiePaintText>()
        let outsideProperties = pieSvgPresentation(layout.groups[2].attributes)
        outsideProperties["fill"] = paints.foreground
        let outsideStyle = work.resolvePaint(resolver, groupElements[2], groupStyles[2], inherited: rootStyle,
            presentation: outsideProperties)
        for (slice in layout.slices) {
            let color = if (slice.outside) {
                outsideStyle.readProperty("fill") ?? paints.foreground
            } else {
                series.ink(slice.index, variables: rootStyle.properties) ??
                    groupStyles[2].readProperty("fill").getOrDefault({=> paints.background})
            }
            percents.add(
                text(slice.percent, slice.x, slice.y, root, groupStyles[2], options, color, messages, baseline: true,
                    groups: actualGroups))
        }
        let title = text(layout.title, layout.width / 2.0, 8.0 + layout.title.height / 2.0, root, groupStyles[0],
            options, None<String>, messages, groups: actualGroups)
        let legend = ArrayList<(String, MermaidComputedStyle, PiePaintShape, PiePaintText)>()
        for (item in layout.legend) {
            let original = item.label.element.parent.getOrThrow()
            let facet = finalFacet(original, root, groups: actualGroups)
            let itemGeometry = work.resolveGeometry(resolver, facet, inherited: groupStyles[3])
            let itemStyle = work.resolvePaint(resolver, facet, itemGeometry, inherited: groupStyles[3])
            styleMessages(messages, itemStyle)
            let attrs = HashMap<String, String>()
            attrs["x"] = num(item.x)
            attrs["y"] = num(item.y - 6.0)
            attrs["width"] = "12"
            attrs["height"] = "12"
            attrs["rx"] = "2"
            attrs["fill"] = series.color(item.index, variables: rootStyle.properties)
            attrs["stroke"] = "none"
            let swatch = MermaidStyleElement("rect", attributes: attrs, parent: facet, index: 1, count: 2)
            let primitive = shape(swatch, attrs, layout, resolver, itemStyle, options, None<MermaidCurvePath>, false,
                "swatch-${item.index}", roughNow, messages,
                rectangle: MermaidSvgRectGeometry(item.x, item.y - 6.0, 12.0, 12.0, 2.0, 2.0))
            let label = text(item.label, item.x + 20.0 + item.label.width / 2.0, item.y, root, itemStyle, options,
                None<String>, messages, groups: actualGroups)
            legend.add((diagram.slices[item.index].label, itemStyle, primitive, label))
        }
        let extent = [0.0, 0.0, layout.width, layout.height]
        let reserve = {
            box: Array<Float64>, matrix: MermaidAffineTransform =>
                let bound = matrix.bounds(box[0], box[1], box[2], box[3])
                // The original logical canvas already contains its normal8px pad.
                extent[0] = if (bound[0] < extent[0]) {
                    floor(bound[0] - 8.0)
                } else {
                    extent[0]
                }
                extent[1] = if (bound[1] < extent[1]) {
                    floor(bound[1] - 8.0)
                } else {
                    extent[1]
                }
                extent[2] = if (bound[0] + bound[2] > extent[2]) {
                    ceil(bound[0] + bound[2] + 8.0)
                } else {
                    extent[2]
                }
                extent[3] = if (bound[1] + bound[3] > extent[3]) {
                    ceil(bound[1] + bound[3] + 8.0)
                } else {
                    extent[3]
                }
        }
        reserve(title.box, groupMatrices[0])
        for (s in slices) {
            reserve(s.box, groupMatrices[1])
        }
        for (p in percents) {
            reserve(p.box, groupMatrices[2])
        }
        for ((_, _, swatch, label) in legend) {
            reserve(swatch.box, groupMatrices[3])
            reserve(label.box, groupMatrices[3])
        }
        let left = extent[0];
        let top = extent[1];
        let width = extent[2] - left;
        let height = extent[3] - top
        if (let Some(available) <- options.availableWidth) {
            if (width > available + 0.01) {
                addMessages(messages,
                    ["warning pie.layout.available-width: Complete selected ink exceeds the host width; no clipping or text scaling was applied"])
            }
        }
        let out = StringBuilder(8192 + diagram.source.size)
        let titleText = layout.title.prepared.geometry.parsed.plainText()
        let fallback = if (titleText.isEmpty()) { "Mermaid pie diagram" } else { titleText }
        let rootPaint = paints.rootStyle + ";" + mermaidStyledSvgCss(rootStyle, paints.foreground, root: true)
        let rootCss = if (options.cssVariables && compactText) {
            svgFitFirstStyle(rootPaint, fit)
        } else {
            rootPaint + ";" + fit
        }
        let svg = SvgDocument(out, options, options.classPrefix + "-pie mermaid4cj-pie",
            num(left) + " " + num(top) + " " + num(width) + " " + num(height), num(width), num(height),
            rootCss,
            diagram: "pie", fallbackTitle: fallback, alignedTheme: if (alignRequested) {
                Some(SvgDocumentTheme(paints, rootStyle.font, options.config.pie.useMaxWidth ?? true))
            } else { None<SvgDocumentTheme> })
        let aligned = svg.usesAlignedTheme
        let document = svg.body
        if (options.config.pie.highlightSlice == Some("hover")) {
            document.start("style")
            let scope = if (aligned) { ".mermaid4cj-pie" } else { "#" + mermaidCssIdentifier(options.idPrefix) }
            document.text(scope + " .highlightedOnHover:hover{transform:scale(1.05);opacity:1;transition-duration:250ms}")
            document.end()
        }
        if (!aligned) {
            appendGroup(document, layout.groups[0], groupStyles[0], groupMatrices[0], paintScope, rootStyle)
        }
        appendText(document, title, compactText, aligned: aligned, title: true)
        if (!aligned) {
            document.end()
        }
        appendGroup(document, layout.groups[1], groupStyles[1], groupMatrices[1], paintScope, rootStyle,
            aligned: aligned, layer: 1)
        for (slice in slices) {
            appendShape(document, slice, paintScope, groupStyles[1], aligned: aligned)
        }
        document.end()
        if (aligned) {
            for (outside in [false, true]) {
                if (!layout.slices.iterator().any({slice => slice.outside == outside})) {
                    continue
                }
                appendGroup(document, layout.groups[2], groupStyles[2], groupMatrices[2], paintScope, rootStyle,
                    aligned: true, layer: 2, outside: outside)
                for (i in 0..percents.size) {
                    if (layout.slices[i].outside == outside) {
                        appendText(document, percents[i], compactText, aligned: true, percentage: true, outside: outside)
                    }
                }
                document.end()
            }
        } else {
            appendGroup(document, layout.groups[2], groupStyles[2], groupMatrices[2], paintScope, rootStyle)
            for (percent in percents) {
                appendText(document, percent, compactText)
            }
            document.end()
        }
        if (!aligned || !legend.isEmpty()) {
            appendGroup(document, layout.groups[3], groupStyles[3], groupMatrices[3], paintScope, rootStyle,
                aligned: aligned, layer: 3)
            for ((id, itemStyle, swatch, label) in legend) {
                document.start("g")
                document.attribute("class", "pie-legend-item legend")
                document.attribute("data-id", id)
                if (!aligned) {
                    appendSvgElementPaint(document, compactSvgPaintCss(itemStyle, paints.foreground, scope: paintScope,
                        inheritedFont: groupStyles[3]), compactText, parentColor: groupStyles[3].readProperty("color"))
                }
                appendShape(document, swatch, paintScope, itemStyle, aligned: aligned)
                appendText(document, label, compactText, aligned: aligned)
                document.end()
            }
            document.end()
        }
        synchronized(mutex) {
            roughMemo = roughNow
        }
        return (svg.finish(), messages.toArray())
    }

    private func text(label: PieLayoutText, cx: Float64, cy: Float64, root: MermaidStyleElement,
        inherited: MermaidComputedStyle, options: MermaidRenderOptions, ink: ?String, messages: ArrayList<String>,
        baseline!: Bool = false, groups!: Array<MermaidStyleElement> = []): PiePaintText {
        let resolver = MermaidStyleResolver(options);
        let attrs = label.element.attributes
        if (let Some(fill) <- ink) {
            attrs["fill"] = fill
        }
        let facet = MermaidStyleElement(label.element.tag, id: label.element.id, classes: label.element.classes,
            attributes: attrs, parent: finalFacet(label.element.parent.getOrThrow(), root, groups: groups),
            previousSibling: label.element.previousSibling.map({v => finalFacet(v, root, groups: groups)}),
            index: label.element.index, count: label.element.count)
        let prepared = if (ink.isSome()) {
            let input = mermaidTextPresentation(options, DiagramKind.Pie, label.role, options.tokens)
            // Rebuild paint with the exact provisional measurement frame. Final
            // viewport/coordinates belong only to placeStyled below.
            let provisional = MermaidStyleElement(label.element.tag, id: label.element.id,
                classes: label.element.classes, attributes: attrs, parent: label.element.parent,
                previousSibling: label.element.previousSibling, index: label.element.index, count: label.element.count)
            MermaidLabelLayout.prepareStyled(label.source, MermaidLabelProfile(MermaidLabelSyntax.Plain, html: true),
                provisional, resolver, measurer: options.textMeasurer, inherited: label.inherited, availableWidth: label.widthLimit,
                fontRevision: options.fontRevision, span: label.span, reuseGeometry: label.prepared.geometry,
                presentationDeclarations: input.declarationFacts)
        } else {
            label.prepared
        }
        if (prepared.geometry.geometryIdentity != label.prepared.geometry.geometryIdentity) {
            throw IllegalArgumentException("pie.style.geometry: Final physical facts change prepared label geometry")
        }
        let x = cx - prepared.logicalCellWidth / 2.0 - prepared.geometry.contentOffsetX
        let y = if (baseline && !prepared.geometry.lines.isEmpty()) {
            cy + prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size * 0.35 - prepared.geometry.inkPadding - prepared
                .geometry
                .lines[0]
                .baseline
        } else {
            cy - prepared.logicalCellHeight / 2.0 - prepared.geometry.inkPadding
        }
        let placed = MermaidLabelLayout.placeStyled(prepared, facet, x: x, y: y, inherited: inherited)
        addMessages(messages, placed.diagnostics)
        if (label.nativeLines) {
            let legend = label.role == MermaidTextRole.PieLegend
            let anchorX = if (legend) { cx - prepared.logicalCellWidth / 2.0 } else { cx }
            let box = [cx - prepared.logicalCellWidth / 2.0 - placed.inkPadding, y,
                prepared.logicalCellWidth + 2.0 * placed.inkPadding, placed.height]
            return PiePaintText(placed, box, anchorX, y + placed.inkPadding, true, legend, inherited)
        }
        let semanticCenter = if (supportsSemanticCssLabel(placed)) {
            let plan = placed.styledPlan.getOrThrow()
            let paint = ["fill", "fill-opacity", "stroke", "stroke-width", "stroke-opacity", "stroke-dasharray",
                "stroke-dashoffset", "stroke-linejoin", "stroke-linecap", "paint-order", "opacity", "visibility",
                "display", "color", "text-decoration-color"]
            if (plan.atoms.iterator().all({atom =>
                paint.iterator().all({name => atom.style.readProperty(name) == plan.rootStyle.readProperty(name)})
            })) { Some(cx) } else { None<Float64> }
        } else {
            None<Float64>
        }
        return PiePaintText(placed, [x, y, placed.width, placed.height], x, y, false, false, inherited,
            semanticCenter: semanticCenter)
    }

    private func appendText(out: XmlWriter, text: PiePaintText, compact: Bool, aligned!: Bool = false,
        title!: Bool = false, percentage!: Bool = false, outside!: Bool = false): Unit {
        if (let Some(center) <- text.semanticCenter && aligned) {
            let classes = text.label.styledPlan.getOrThrow().elementClasses
            appendCssLabel(out, text.label, String.join(classes, delimiter: " "), center,
                text.y + text.label.inkPadding, semanticSpans: true)
            return
        }
        if (aligned && text.nativeLines) {
            let plan = text.label.styledPlan.getOrThrow()
            let center = if (text.leftAligned) { text.box[0] + text.box[2] / 2.0 } else { text.x }
            let fill = plan.rootStyle.readProperty("fill")
            appendCssLabel(out, text.label, String.join(plan.elementClasses, delimiter: " "), center, text.y,
                anchor: if (percentage) { None<String> } else { Some("middle") }, title: title,
                fill: if (percentage && !outside && fill != Some("var(--_bg)")) { fill } else { None<String> },
                fillAfterPosition: true)
            return
        }
        if (!text.nativeLines) {
            MermaidSvgText.append(out, text.label, x: text.x, y: text.y, compact: compact, inheritedFont: text.inherited)
            return
        }
        if (text.label.lines.isEmpty()) {
            return
        }
        let plan = text.label.styledPlan.getOrThrow()
        let inheritedFont = if (compact) { Some(text.inherited) } else { None<MermaidComputedStyle> }
        out.start("text")
        out.attribute("xml:space", "preserve")
        out.attribute("class", String.join(plan.elementClasses, delimiter: " "))
        let anchor = if (text.leftAligned) { "start" } else { "middle" }
        appendSvgElementPaint(out, mermaidStyledSvgCss(plan.rootStyle, "#222222", root: true,
            inheritedFont: inheritedFont) + "text-anchor:" + anchor, compact,
            parentColor: inheritedFont.flatMap({style => style.readProperty("color")}),
            inherited: {name => inheritedFont.flatMap({style => style.readProperty(name)})})
        let single = text.label.lines.size == 1 && compact
        for (line in text.label.lines) {
            if (!single) {
                out.start("tspan")
            }
            out.attribute("x", svgCoordinate(text.x, compact: compact))
            out.attribute("y", svgCoordinate(text.y + line.baseline, compact: compact))
            for (piece in line.runs) {
                out.text(piece.run.text)
            }
            if (!single) {
                out.end()
            }
        }
        out.end()
    }

    private func shape(element: MermaidStyleElement, attrs: HashMap<String, String>, layout: PieLayoutResult,
        resolver: MermaidStyleResolver, inherited: MermaidComputedStyle, options: MermaidRenderOptions,
        ideal: ?MermaidCurvePath, sketched: Bool, key: String, current: HashMap<String, MermaidRoughDrawable>,
        messages: ArrayList<String>, rectangle!: ?MermaidSvgRectGeometry = None,
        naturalBox!: ?(Float64, Float64, Float64, Float64) = None): PiePaintShape {
        let work = MermaidSvgPaintWork("")
        attrs["style"] = ""
        attrs["transform"] = attrs.get("transform").getOrDefault({=> ""})
        let selected = MermaidStyleElement(element.tag, classes: element.classes, attributes: attrs,
            parent: element.parent, previousSibling: element.previousSibling, index: element.index, count: element.count,
            pendingAttributeValues: ["x", "y", "width", "height", "r", "cx", "cy", "rx", "ry", "style", "transform"])
        let geometry = work.resolveGeometry(resolver, selected, inherited: inherited,
            presentation: pieSvgPresentation(attrs))
        var box = naturalBox.getOrDefault({=> (-layout.radius, -layout.radius, layout.radius * 2.0, layout.radius * 2.0)})
        var path = ideal
        if (element.tag == "circle") {
            let circle = mermaidSvgCircleGeometry(geometry, MermaidSvgCircleGeometry(0.0, 0.0, layout.radius),
                layout.rootStyle.font.size, viewport: (0.0, 0.0, layout.width, layout.height),
                context: options.sourceContext)
            addMessages(messages, circle[1]);
            attrs["cx"] = num(circle[0].cx)
            attrs["cy"] = num(circle[0].cy)
            attrs["r"] = num(circle[0].radius)
            box = (circle[0].cx - circle[0].radius, circle[0].cy - circle[0].radius, circle[0].radius * 2.0,
                circle[0].radius * 2.0)
            if (sketched) {
                let center = GraphPoint(circle[0].cx, circle[0].cy)
                path = arcCurve(0.0, 6.283185307179586, circle[0].radius, 0.0, center: center)
            }
        } else if (element.tag == "rect") {
            let natural = rectangle.getOrThrow()
            let rect = mermaidSvgRectGeometry(geometry, natural, layout.rootStyle.font.size,
                viewport: (0.0, 0.0, layout.width, layout.height), context: options.sourceContext)
            addMessages(messages, rect[1]);
            box = (rect[0].x, rect[0].y, rect[0].width, rect[0].height)
            attrs["x"] = num(rect[0].x)
            attrs["y"] = num(rect[0].y)
            attrs["width"] = num(rect[0].width)
            attrs["height"] = num(rect[0].height)
            attrs["rx"] = num(rect[0].rx)
            attrs["ry"] = num(rect[0].ry)
        }
        let stroke = mermaidSvgStrokeWidth(geometry, if (element.tag == "rect") {
            0.0
        } else {
            1.0
        }, layout.rootStyle.font.size, viewport: (0.0, 0.0, layout.width, layout.height), context: options.sourceContext)
        addMessages(messages, stroke[1])
        let width = if (geometry.readProperty("stroke-ink-enabled").getOrDefault({=> "0"}) == "0") {
            0.0
        } else {
            stroke[0]
        }
        let transform = mermaidSvgShapeTransform(geometry, box, layout.rootStyle.font.size,
            viewport: (0.0, 0.0, layout.width, layout.height),
            strokeBox: (box[0] - width / 2.0, box[1] - width / 2.0, box[2] + width, box[3] + width),
            context: options.sourceContext)
        addMessages(messages, transform[1])
        attrs["transform"] = transform[0].css()
        let physical = MermaidStyleElement(element.tag, classes: element.classes, attributes: attrs,
            parent: element.parent, previousSibling: element.previousSibling, index: element.index, count: element.count,
            pendingAttributeValues: ["style"])
        let style = work.resolvePaint(resolver, physical, geometry, inherited: inherited,
            presentation: pieSvgPresentation(attrs))
        styleMessages(messages, style)
        var rough: ?MermaidRoughDrawable = None
        if (sketched && path.isSome()) {
            let filled = style.readProperty("fill").getOrDefault({=> "none"}) != "none"
            let cacheKey = key + ":" + num(options.config.handDrawnSeed ?? 0.0) + ":" + num(width) + ":" +
                filled.toString() + ":" + path.getOrThrow().svg()
            let drawable = roughPath(cacheKey, path.getOrThrow(), options, width, filled, current)
            rough = drawable
            let actual = mermaidRoughCurveBounds(drawable.outline)
            box = (actual.x, actual.y, actual.width, actual.height)
        }
        let b = transform[0].bounds(box[0] - width / 2.0, box[1] - width / 2.0, box[2] + width, box[3] + width)
        return PiePaintShape(element.tag, attrs, element.classes, style, transform[0], [b[0], b[1], b[2], b[3]], rough)
    }

    private func appendGroup(out: XmlWriter, element: MermaidStyleElement, style: MermaidComputedStyle,
        matrix: MermaidAffineTransform, paintScope: SvgPaintScope, rootStyle: MermaidComputedStyle,
        aligned!: Bool = false, layer!: Int64 = 0, outside!: Bool = false): Unit {
        out.start("g")
        if (aligned) {
            out.attribute("class", String.join(element.classes, delimiter: " "))
            if (layer == 1 || layer == 2) {
                out.attribute("transform", "translate(" + svgRouteCoordinate(matrix.e) + "," +
                    svgRouteCoordinate(matrix.f) + ")")
            }
            if (let Some(size) <- element.attributes.get("font-size")) {
                out.attribute("font-size", if (size.endsWith("px")) { size[..size.size - 2] } else { size })
            }
            if (layer == 1) {
                for (name in ["stroke", "stroke-width", "stroke-linejoin"]) {
                    if (let Some(value) <- element.attributes.get(name)) {
                        out.attribute(name, value)
                    }
                }
            } else if (layer == 2) {
                out.attribute("text-anchor", "middle")
                if (!outside) {
                    out.attribute("fill", element.attributes["fill"])
                }
            }
            return
        }
        let paintAttributes = ["font-size", "fill", "stroke", "stroke-width", "stroke-dasharray", "stroke-linejoin"]
        for (name in paintAttributes) {
            if (let Some(value) <- element.attributes.get(name)) {
                out.attribute(name, value)
            }
        }
        out.attribute("class", String.join(element.classes, delimiter: " "))
        let compact = paintScope.canInheritFont()
        if (compact && !svgIdentityTransform(matrix) && matrix.a == 1.0 && matrix.b == 0.0 &&
            matrix.c == 0.0 && matrix.d == 1.0) {
            out.attribute("transform", "translate(" + num(matrix.e) + "," + num(matrix.f) + ")")
        } else {
            appendSvgTransform(out, matrix, compact)
        }
        appendSvgElementPaint(out, compactSvgPaintCss(style, "none", scope: paintScope, inheritedFont: rootStyle),
            compact, existing: {name => if (paintAttributes.contains(name)) {
                element.attributes.get(name)
            } else { None<String> }}, parentColor: rootStyle.readProperty("color"))
    }

    private func appendShape(out: XmlWriter, shape: PiePaintShape, paintScope: SvgPaintScope,
        parent: MermaidComputedStyle, aligned!: Bool = false): Unit {
        if (aligned) {
            out.start(shape.tag)
            if (!shape.classes.isEmpty()) {
                out.attribute("class", String.join(shape.classes, delimiter: " "))
            }
            match (shape.tag) {
                case "path" =>
                    out.attribute("data-id", shape.attributes["data-id"])
                    out.attribute("d", svgCssPath(shape.attributes["d"]))
                    out.attribute("fill", shape.attributes["fill"])
                case "circle" =>
                    out.attribute("r", svgCssPath(shape.attributes["r"]))
                    out.attribute("fill", shape.attributes["fill"])
                    out.attribute("stroke", shape.attributes["stroke"])
                case _ =>
                    for (name in ["x", "y", "width", "height", "rx"]) {
                        out.attribute(name, svgCssPath(shape.attributes[name]))
                    }
                    out.attribute("fill", shape.attributes["fill"])
            }
            out.end()
            return
        }
        let compact = paintScope.canInheritFont()
        if (let Some(rough) <- shape.rough) {
            out.start("g")
            out.attribute("class", String.join(shape.classes, delimiter: " "))
            for (name in ["data-id", "data-label", "data-value", "data-percent"]) {
                if (let Some(value) <- shape.attributes.get(name)) {
                    out.attribute(name, value)
                }
            }
            appendSvgTransform(out, shape.matrix, compact)
            for ((path, fill) in [(rough.fill, true), (rough.outline, false)]) {
                if (path.commands.isEmpty()) {
                    continue
                }
                out.start("path")
                out.attribute("d", svgCoordinates(path.svg(), compact))
                let overrides = HashMap<String, String>()
                if (!fill) {
                    overrides["fill"] = "none"
                } else {
                    overrides["stroke"] = "none"
                }
                appendSvgElementPaint(out, compactSvgPaintCss(shape.style, "none", scope: paintScope,
                    leaf: true, overrides: overrides), compact, inherited: {name => parent.readProperty(name)})
                out.end()
            }
            out.end()
            return
        }
        out.start(shape.tag)
        if (!shape.classes.isEmpty()) {
            out.attribute("class", String.join(shape.classes, delimiter: " "))
        }
        let coordinates = ["d", "r", "cx", "cy", "x", "y", "width", "height", "rx", "ry"]
        let emitted = ["data-id", "data-label", "data-value", "data-percent", "d", "r", "cx", "cy", "x", "y", "width",
            "height", "rx", "ry", "fill", "stroke", "stroke-width", "stroke-linejoin", "opacity", "fill-opacity"]
        let written = {name: String =>
            let value = shape.attributes.get(name)
            if (!emitted.contains(name)) {
                None<String>
            } else if (compact && shape.tag == "path" && ["stroke", "stroke-width", "stroke-linejoin"].contains(name) &&
                let Some(selected) <- shape.style.readProperty(name) && parent.readProperty(name) == Some(selected)) {
                None<String>
            } else if (compact && shape.tag == "rect" && name == "ry" && shape.attributes.get("rx") == value) {
                None<String>
            } else {
                value
            }
        }
        for (name in emitted) {
            if (let Some(value) <- written(name)) {
                out.attribute(name, if (coordinates.contains(name)) { svgCoordinates(value, compact) } else { value })
            }
        }
        appendSvgTransform(out, shape.matrix, compact)
        appendSvgElementPaint(out, compactSvgPaintCss(shape.style, "none", scope: paintScope, leaf: true),
            compact, existing: written, inherited: {name => parent.readProperty(name)})
        out.end()
    }

    private func finalFacet(element: MermaidStyleElement, root: MermaidStyleElement,
        groups!: Array<MermaidStyleElement> = []): MermaidStyleElement {
        if (element.parent.isNone()) {
            return root
        }
        if (element.parent.getOrThrow().parent.isNone() && element.tag == "g") {
            for (group in groups) {
                if (group.index == element.index) {
                    return group
                }
            }
        }
        return MermaidStyleElement(element.tag, id: element.id, classes: element.classes, attributes: element.attributes,
            parent: finalFacet(element.parent.getOrThrow(), root, groups: groups),
            previousSibling: element.previousSibling.map({v => finalFacet(v, root, groups: groups)}),
            index: element.index, count: element.count)
    }
    private func styleMessages(out: ArrayList<String>, style: MermaidComputedStyle): Unit {
        addMessages(out, style.unpositionedWarnings)
        for (d in style.diagnostics) {
            addMessages(out, ["warning " + d.code + " [bytes ${d.span.startByte}..${d.span.endByte}]: " + d.message])
        }
    }
    private func addMessages(out: ArrayList<String>, values: Array<String>): Unit {
        for (value in values) {
            let message = if (value.startsWith("warning ") || value.startsWith("error ")) {
                value
            } else {
                "warning label.measure: " + value
            };
            if (!out.contains(message)) {
                out.add(message)
            }
        }
    }
    private func sizing(options: MermaidRenderOptions): String {
        return if (options.config.pie.useMaxWidth ?? true) {
            "max-width:100%;height:auto"
        } else {
            "max-width:none;height:auto"
        }
    }
    private func num(value: Float64): String {
        return svgRouteCoordinate(value)
    }
    private func point(angle: Float64, radius: Float64): String {
        return num(sin(angle) * radius) + "," + num(-cos(angle) * radius)
    }
    private func arcBounds(start: Float64, end: Float64, outer: Float64, inner: Float64): (Float64, Float64, Float64,
        Float64) {
        if (end - start >= 6.283185307179586 - 0.000000001) {
            return (-outer, -outer, outer * 2.0, outer * 2.0)
        }
        let points = ArrayList<GraphPoint>()
        for (angle in [start, end]) {
            points.add(GraphPoint(sin(angle) * outer, -cos(angle) * outer))
            points.add(GraphPoint(sin(angle) * inner, -cos(angle) * inner))
        }
        for (i in 0..5) {
            let angle = Float64(i) * 1.5707963267948966
            if (angle >= start && angle <= end) {
                points.add(GraphPoint(sin(angle) * outer, -cos(angle) * outer))
            }
        }
        var left = points[0].x;
        var right = left;
        var top = points[0].y;
        var bottom = top
        for (point in points) {
            left = if (point.x < left) {
                point.x
            } else {
                left
            };
            right = if (point.x > right) {
                point.x
            } else {
                right
            }
            top = if (point.y < top) {
                point.y
            } else {
                top
            };
            bottom = if (point.y > bottom) {
                point.y
            } else {
                bottom
            }
        }
        return (left, top, right - left, bottom - top)
    }
    private func arcPath(start: Float64, end: Float64, outer: Float64, inner: Float64): String {
        if (end - start >= 6.283185307179586 - 0.000000001) {
            let ring = {
                r: Float64, sweep: String => "M0," + num(-r) + "A" + num(r) + "," + num(r) + " 0 1 " + sweep + " 0," +
                    num(r) + "A" + num(r) + "," + num(r) + " 0 1 " + sweep + " 0," + num(-r) + "Z"
            }
            return ring(outer, "1") + if (inner > 0.0) {
                ring(inner, "0")
            } else {
                ""
            }
        }
        let large = if (end - start > 3.141592653589793) {
            "1"
        } else {
            "0"
        }
        if (inner <= 0.0) {
            return "M0,0L" + point(start, outer) + "A" + num(outer) + "," + num(outer) + " 0 " + large + " 1 " + point(
                end, outer) + "Z"
        }
        return "M" + point(start, outer) + "A" + num(outer) + "," + num(outer) + " 0 " + large + " 1 " + point(end,
            outer) + "L" + point(end, inner) + "A" + num(inner) + "," + num(inner) + " 0 " + large + " 0 " + point(
            start, inner) + "Z"
    }
    private func arcCurve(start: Float64, end: Float64, outer: Float64, inner: Float64,
        center!: GraphPoint = GraphPoint(0.0, 0.0)): MermaidCurvePath {
        let path = MermaidCurvePath()
        let full = end - start >= 6.283185307179586 - 0.000000001
        if (!full && inner <= 0.0) {
            path.move(center)
        }
        appendPieSketchArc(path, center, outer, start, end, move: full || inner > 0.0)
        if (inner > 0.0) {
            if (full) {
                path.commands.add(MermaidCurveCommand.Close)
            }
            appendPieSketchArc(path, center, inner, end, start, move: full)
        }
        path.commands.add(MermaidCurveCommand.Close);
        return path
    }
}

private func pieSketchContour(path: MermaidCurvePath, seed: Float64, stroke: Float64, filled: Bool): MermaidRoughDrawable {
    let sketch = MermaidRoughShape(seed: seed, strokeWidth: stroke, single: true).path(path).outline
    // Rough emits one Move/Cubic pair per edge. Keep its variation along arc
    // tangents so that neighboring segments meet at the original vertices.
    let contour = MermaidCurvePath()
    var segment: Int64 = 0
    var at = GraphPoint(0.0, 0.0)
    for (command in path.commands) {
        match (command) {
            case MermaidCurveCommand.Move(p) =>
                contour.move(p);
                at = p
            case MermaidCurveCommand.Line(p) =>
                contour.line(p);
                at = p;
                segment += 2
            case MermaidCurveCommand.Cubic(a, b, p) =>
                match (sketch.commands[segment + 1]) {
                    case MermaidCurveCommand.Cubic(u, v, _) =>
                        contour.cubic(pieSketchTangent(at, a, u), pieSketchTangent(p, b, v), p)
                    case _ => throw IllegalStateException("Expected a cubic for a sketched Pie arc")
                }
                at = p;
                segment += 2
            case MermaidCurveCommand.Close =>
                contour.commands.add(MermaidCurveCommand.Close);
                segment += 2
            case _ => throw IllegalStateException("Pie sketch requires normalized arcs")
        }
    }
    return MermaidRoughDrawable(contour, if (filled) { contour.snapshot() } else { MermaidCurvePath() }, true)
}

private func pieSketchTangent(vertex: GraphPoint, control: GraphPoint, sketch: GraphPoint): GraphPoint {
    let dx = control.x - vertex.x
    let dy = control.y - vertex.y
    let squared = dx * dx + dy * dy
    if (squared == 0.0) {
        return control
    }
    let shift = ((sketch.x - control.x) * dx + (sketch.y - control.y) * dy) / squared
    let variation = max(-0.25, min(0.25, shift))
    return GraphPoint(control.x + dx * variation, control.y + dy * variation)
}

private func appendPieSketchArc(path: MermaidCurvePath, center: GraphPoint, radius: Float64, start: Float64,
    end: Float64, move!: Bool): Unit {
    let at = {angle: Float64 => GraphPoint(center.x + sin(angle) * radius, center.y - cos(angle) * radius)}
    var angle = start
    var p = at(start)
    if (move) {
        path.move(p)
    } else {
        path.line(p)
    }
    // Equal angular segments avoid tiny, poorly conditioned final cubics.
    let segments = max(1, Int64(ceil(abs(end - start) / 1.5707963267948966)))
    for (i in 1..segments + 1) {
        let next = if (i == segments) { end } else { start + (end - start) * Float64(i) / Float64(segments) }
        let q = at(next)
        let tangent = 4.0 / 3.0 * radius * tan((next - angle) / 4.0)
        path.cubic(GraphPoint(p.x + cos(angle) * tangent, p.y + sin(angle) * tangent),
            GraphPoint(q.x - cos(next) * tangent, q.y - sin(next) * tangent), q)
        angle = next
        p = q
    }
}
