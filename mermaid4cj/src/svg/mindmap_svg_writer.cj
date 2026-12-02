// Mindmap geometry and styling adapted from the renderer.
// Copyright (c) 2026 kepano. MIT License.
package mermaid4cj.svg

import mermaid4cj.core.*
import mermaid4cj.svg.xml.XmlWriter
import std.collection.{ArrayList, HashMap}
import std.math.{cos, sin, ceil}
import mermaid4cj.layout.{GraphPoint, MindmapLayoutEdge, MindmapLayoutNode, MindmapLayoutResult, mindmapCloudPath, mindmapCloudContour,
    mindmapSizingStyle}

public class MindmapSvgWriter {
    public MindmapSvgWriter() {}

    public func write(diagram: MindmapDiagram, layout: MindmapLayoutResult, options: MermaidRenderOptions): String {
        return writeResult(diagram, layout, options).svg
    }
    protected func writeResult(diagram: MindmapDiagram, layout: MindmapLayoutResult, options: MermaidRenderOptions): MermaidRenderResult {
        let messages = ArrayList<String>();
        for (message in layout.warnings) {
            messages.add(message)
        }
        let theme = if (let Some(root) <- layout.rootStyle) {
            options
                .tokens
                .resolve(options.cssVariables, variables: root.properties, declarations: root.specifiedCustomProperties)
        } else {
            mermaidThemePaints(options, DiagramKind.Mindmap)
        }
        let series = SeriesPalette(options, DiagramKind.Mindmap, currentColor: theme.foreground)
        let compactText = options.config.themeCSS.isNone()
        let look = options.config.mindmap.look ?? options.config.look ?? "classic"
        let sketch = if (look == "handDrawn") {
            Some(MermaidRoughShape(seed: options.config.handDrawnSeed ?? 1.0, fillSolid: true))
        } else {
            None<MermaidRoughShape>
        }
        var width = layout.width
        var height = layout.height
        var titleShift = 0.0
        var horizontalTitleShift = 0.0
        var title: ?(MermaidMeasuredLabel, Float64, Float64) = None
        // options.title performs the existing metadata-wire decoding exactly
        // once. Title is literal text, as the renderer svg/title.ts titleLabel.
        if (let Some(source) <- options.title) {
            if (!source.isEmpty()) {
                let resolver = MermaidStyleResolver(options)
                let root = MermaidStyleElement("svg", id: options.idPrefix,
                    classes: [options.classPrefix + "-mindmap", "mermaid4cj-mindmap", "mindmapDiagram"])
                let inherited = layout.rootStyle.getOrDefault({=> mermaidThemeRoot(options, DiagramKind.Mindmap)})
                let attrs = HashMap<String, String>();
                attrs["font-weight"] = "700"
                attrs["fill"] = theme.foreground
                let element = MermaidStyleElement("text", classes: ["mindmap-title"], attributes: attrs, parent: root)
                let room = options.availableWidth.map({value => max(80.0, value - 16.0)}).getOrDefault({=> 4000.0})
                let prepared = MermaidLabelLayout.prepareStyled(source,
                    MermaidLabelProfile(MermaidLabelSyntax.Literal, html: false), element, resolver,
                    measurer: options.textMeasurer, inherited: inherited, availableWidth: room,
                    fontRevision: options.fontRevision)
                if (prepared.geometry.height > 0.0) {
                    titleShift = prepared.logicalCellHeight + 16.0
                    let titleSpan = if (compactText && options.cssVariables &&
                        prepared.geometry.styledPlan.flatMap({plan => plan.transform}).isNone()) {
                        prepared.logicalCellWidth
                    } else {
                        prepared.geometry.width
                    }
                    let titleWidth = ceil(titleSpan + 16.0)
                    width = if (layout.width > titleWidth) {
                        layout.width
                    } else {
                        titleWidth
                    };
                    horizontalTitleShift = (width - layout.width) / 2.0
                    if (let Some(origin) <- layout.outlineOrigin && compactText && options.cssVariables) {
                        var bodySpan = 0.0
                        for (node in layout.nodes) {
                            bodySpan = max(bodySpan, node.x + node.width / 2.0 - origin.x)
                        }
                        horizontalTitleShift = max(0.0, titleSpan - bodySpan) / 2.0
                    }
                    height = ceil(layout.height + titleShift)
                    let x = (width - prepared.geometry.width) / 2.0;
                    let y = 8.0 - prepared.geometry.inkPadding
                    let placed = MermaidLabelLayout.placeStyled(prepared, element, x: x, y: y, inherited: inherited)
                    title = Some((placed, x, y))
                    for (message in placed.diagnostics) {
                        if (!messages.contains(message)) {
                            messages.add(message)
                        }
                    }
                }
            }
        }
        let out = StringBuilder(4096 + diagram.source.size)
        let rootCss = theme.rootStyle + ";" + (layout.rootStyle.map({style =>
            mermaidStyledSvgCss(style, theme.foreground, root: true)
        }) ?? "font:16px Arial,sans-serif;letter-spacing:normal;word-spacing:normal;text-transform:none;direction:ltr")
        let widthText = svgRouteCoordinate(width)
        let heightText = svgRouteCoordinate(height)
        let sizing = mindmapSizingStyle(options)
        let alignBody = options.cssVariables && compactText && !layout.nodes.isEmpty() &&
            layout.edges.size == layout.nodes.size - 1
        let svg = SvgDocument(out, options, options.classPrefix + "-mindmap mermaid4cj-mindmap mindmapDiagram",
            "0 0 " + widthText + " " + heightText, widthText, heightText,
            if (compactText) { svgFitFirstStyle(rootCss, sizing) } else { sizing }, diagram: "mindmap",
            alignedTheme: if (alignBody) { layout.rootStyle.map({style =>
                SvgDocumentTheme(theme, style.font, options.config.mindmap.useMaxWidth ?? true)
            }) } else { None<SvgDocumentTheme> })
        let aligned = svg.usesAlignedTheme
        let document = svg.body
        if (!compactText) {
            let css = StringBuilder()
            let scope = "#" + mermaidCssIdentifier(options.idPrefix)
            css.append(scope + "{" + rootCss + "}")
            css.append(scope + " .edge{fill:none;stroke-width:1.5;stroke-linecap:round;stroke-linejoin:round}")
            for (i in 0..8) {
                css.append("${scope} .section-edge-${i}{stroke:${series.color(i)}}")
            }
            document.start("style")
            document.text(css.toString())
            document.end()
        }
        if (let Some((placed, x, y)) <- title) {
            if (aligned) {
                appendCssLabel(document, placed, "mindmap-title", width / 2.0, y + placed.inkPadding, title: true)
            } else {
                MermaidSvgText.append(document, placed, x: x, y: y, color: theme.foreground,
                    compact: compactText, inheritedFont: layout.rootStyle)
            }
        }
        let branches = Array<Bool>(layout.nodes.size, {_ => false})
        for (node in layout.nodes) {
            if (node.parentIndex >= 0) {
                branches[node.parentIndex] = true
            }
        }
        if (aligned) {
            appendAlignedBranches(document, options, layout, branches, messages, theme, series,
                horizontalTitleShift, titleShift, look, sketch)
            return MermaidRenderResult(svg.finish(), kind: DiagramKind.Mindmap, diagnostics: messages.toArray(), supported: true)
        }
        document.start("g")
        if (titleShift > 0.0) {
            let x = svgCoordinate((width - layout.width) / 2.0, compact: compactText)
            let y = svgCoordinate(titleShift, compact: compactText)
            document.attribute("transform", "translate(${x},${y})")
        }
        if (!compactText) {
            document.start("g")
            document.attribute("class", "subgraphs")
            document.end()
        }
        document.start("g")
        document.attribute("class", "edgePaths")
        if (compactText) {
            document.attribute("fill", "none")
            document.attribute("stroke-width", "1.5")
            document.attribute("stroke-linecap", "round")
            document.attribute("stroke-linejoin", "round")
        }
        if (compactText) {
            appendSectionEdges(document, options.idPrefix, layout.edges, series, sketch)
        } else {
            for (edge in layout.edges) {
                appendEdge(document, options.idPrefix, edge, false, sketch)
            }
        }
        document.end()
        if (!compactText) {
            document.start("g")
            document.attribute("class", "edgeLabels")
            document.end()
        }
        document.start("g")
        document.attribute("class", "nodes")
        for (i in 0..layout.nodes.size) {
            let node = layout.nodes[i]
            let paint = node.section.map({section => series.color(section)})
            appendNode(document, options, node, branches[i], messages, compactText, layout.rootStyle,
                foreground: theme.foreground, fill: paint ?? theme.surface, stroke: paint ?? theme.border,
                look: look, sketch: sketch)
        }
        document.end()
        document.end()
        return MermaidRenderResult(svg.finish(), kind: DiagramKind.Mindmap, diagnostics: messages.toArray(),
            supported: true)
    }

    private func appendAlignedBranches(out: XmlWriter, options: MermaidRenderOptions, layout: MindmapLayoutResult,
        branches: Array<Bool>, messages: ArrayList<String>, theme: ThemePaints, series: SeriesPalette,
        shiftX: Float64, shiftY: Float64, look: String, sketch: ?MermaidRoughShape): Unit {
        let root = layout.nodes[0]
        let originX = layout.outlineOrigin.map({origin => origin.x}) ?? root.x
        let originY = layout.outlineOrigin.map({origin => origin.y}) ?? root.y
        out.start("g")
        out.attribute("transform", "translate(${svgRouteCoordinate(originX + shiftX)},${svgRouteCoordinate(originY + shiftY)})")
        var from: Int64 = 1
        while (from < layout.nodes.size) {
            var to = from + 1
            while (to < layout.nodes.size && layout.nodes[to].parentIndex != 0) {
                to++
            }
            let section = layout.nodes[from].section ?? 0
            let color = series.color(section)
            out.start("g")
            out.attribute("class", "mindmap-branch section-${section}")
            out.start("g")
            out.attribute("class", "edgePaths")
            out.attribute("fill", "none")
            out.attribute("stroke", color)
            out.attribute("stroke-width", "1.5")
            for (i in from..to) {
                let edge = layout.edges[i - 1]
                out.start("path")
                out.attribute("class", edge.cssClasses)
                if (let Some(rough) <- sketch) {
                    out.attribute("d", svgCssPath(mindmapRoughEdge(edge, rough, originX, originY)))
                    out.end()
                    continue
                }
                if (let Some(route) <- edge.outlineRoute) {
                    let x1 = svgRouteCoordinate(route.start.x - originX)
                    let y1 = svgRouteCoordinate(route.start.y - originY)
                    let x2 = svgRouteCoordinate(route.end.x - originX)
                    let y2 = svgRouteCoordinate(route.end.y - originY)
                    let turnY = svgRouteCoordinate(route.end.y - originY - route.bend)
                    let turnX = svgRouteCoordinate(route.start.x - originX + route.bend)
                    out.attribute("d", "M${x1},${y1}V${turnY}Q${x1},${y2} ${turnX},${y2}H${x2}")
                    out.end()
                    continue
                }
                if (let Some(path) <- edge.path) {
                    out.attribute("d", svgCoordinates(path, true))
                    out.attribute("transform", "translate(${svgCoordinate(-originX, compact: true)},${svgCoordinate(-originY, compact: true)})")
                    out.attribute("stroke-linecap", "round")
                    out.attribute("stroke-linejoin", "round")
                    out.end()
                    continue
                }
                let start = edge.points[0]
                let end = edge.points[edge.points.size - 1]
                let x1 = svgRouteCoordinate(start.x - originX)
                let y1 = svgRouteCoordinate(start.y - originY)
                let x2 = svgRouteCoordinate(end.x - originX)
                let y2 = svgRouteCoordinate(end.y - originY)
                let mid = svgRouteCoordinate((start.x + end.x) / 2.0 - originX)
                out.attribute("d", "M${x1},${y1}C${mid},${y1} ${mid},${y2} ${x2},${y2}")
                out.end()
            }
            out.end()
            for (i in from..to) {
                appendNode(out, options, layout.nodes[i], branches[i], messages, true, layout.rootStyle,
                    foreground: theme.foreground, fill: color, stroke: color, aligned: true, originX: originX, originY: originY,
                    look: look, sketch: sketch)
            }
            out.end()
            from = to
        }
        appendNode(out, options, root, branches[0], messages, true, layout.rootStyle,
            foreground: theme.foreground, fill: theme.surface, stroke: theme.border, aligned: true,
            originX: originX, originY: originY, look: look, sketch: sketch)
        out.end()
    }

    private func appendSectionEdges(out: XmlWriter, idPrefix: String, edges: Array<MindmapLayoutEdge>,
        series: SeriesPalette, sketch: ?MermaidRoughShape): Unit {
        var sectionStart: Int64 = 0
        while (sectionStart < edges.size) {
            let section = edges[sectionStart].section
            out.start("g")
            if (let Some(index) <- section) {
                out.attribute("stroke", series.color(index))
            }
            while (sectionStart < edges.size && edges[sectionStart].section == section) {
                appendEdge(out, idPrefix, edges[sectionStart], true, sketch)
                sectionStart++
            }
            out.end()
        }
    }

    private func appendEdge(out: XmlWriter, idPrefix: String, edge: MindmapLayoutEdge, compact: Bool,
        sketch: ?MermaidRoughShape): Unit {
        out.start("path")
        out.attribute("id", idPrefix + "-" + edge.id)
        out.attribute("class", "edge-thickness-normal edge-pattern-solid " + edge.cssClasses)
        out.attribute("data-edge", "true")
        out.attribute("data-et", "edge")
        out.attribute("data-id", edge.id)
        let path = if (let Some(rough) <- sketch) {
            mindmapRoughEdge(edge, rough, 0.0, 0.0)
        } else {
            edge.path.getOrDefault({=>
                let start = edge.points[0]
                let end = edge.points[edge.points.size - 1]
                let mid = (start.x + end.x) / 2.0
                "M ${start.x},${start.y} C ${mid},${start.y} ${mid},${end.y} ${end.x},${end.y}"
            })
        }
        out.attribute("d", svgCoordinates(path, compact))
        out.end()
    }

    private func appendNode(out: XmlWriter, options: MermaidRenderOptions, node: MindmapLayoutNode, branch: Bool,
        messages: ArrayList<String>, compactText: Bool, rootFont: ?MermaidComputedStyle, foreground!: String,
        fill!: String, stroke!: String, aligned!: Bool = false, originX!: Float64 = 0.0, originY!: Float64 = 0.0,
        look!: String = "classic", sketch!: ?MermaidRoughShape = None): Unit {
        out.start("g")
        out.attribute("class", "node " + node.cssClasses + if (node.parentIndex < 0) {
            " mindmap-root"
        } else if (branch) {
            " mindmap-branch"
        } else {
            " mindmap-leaf"
        })
        if (!aligned) {
            out.attribute("id", options.idPrefix + "-" + node.id)
        }
        out.attribute("data-id", node.authorId ?? node.id)
        if (!aligned || look != "classic") {
            out.attribute("data-look", look)
        }
        let x = if (aligned) { svgRouteCoordinate(node.x - originX) } else { svgCoordinate(node.x, compact: compactText) }
        let y = if (aligned) { svgRouteCoordinate(node.y - originY) } else { svgCoordinate(node.y, compact: compactText) }
        out.attribute("transform", "translate(${x},${y})")
        let explicitShape = match (node.shape) {
            case MindmapNodeShape.Default => false
            case _ => true
        }
        let hasShape = explicitShape || branch || node.parentIndex < 0
        let neo = look == "neo"
        let ink = if (neo && hasShape && node.parentIndex >= 0) {
            let variables = options.resolvedVariables
            let paint = node.shapeStyle.flatMap({style => style.readProperty("fill")}) ?? fill
            let opacity = node.shapeStyle.flatMap({style => style.readProperty("fill-opacity")}) ?? "1"
            if (opacity == "1" || opacity == "100%") {
                let background = mermaidResolveOutputPaint(paint, variables: variables).rgba
                background.flatMap({value => mermaidContrastInk(value, options.cssVariables, variables)}) ?? foreground
            } else {
                foreground
            }
        } else {
            foreground
        }
        if (hasShape) {
            if (let Some(rough) <- sketch) {
                let drawing = mindmapRoughNode(node, rough)
                out.start("path")
                out.attribute("class", if (explicitShape) { "basic label-container" } else { "node-bkg" })
                out.attribute("d", svgCssPath(drawing.fill.svg()))
                appendShapePaint(out, node, fill, stroke, compactText, false, fillOnly: true)
                out.end()
                out.start("path")
                out.attribute("class", "mindmap-rough-outline")
                out.attribute("d", svgCssPath(drawing.outline.svg()))
                appendShapePaint(out, node, fill, stroke, compactText, false, strokeOnly: true)
                out.end()
            } else {
                if (explicitShape) {
                    startShape(out, node.shape, node.width, node.height, compactText, aligned)
                } else {
                    startRect(out, "node-bkg", -node.width / 2.0, -node.height / 2.0, node.width, node.height,
                        node.height / 2.0, compactText, aligned: aligned)
                }
                appendShapePaint(out, node, fill, stroke, compactText, neo)
                let squareRadius = aligned && (match (node.shape) { case MindmapNodeShape.Square => true; case _ => false })
                if (neo || squareRadius) {
                    let radius = if (squareRadius) { "rx:var(--_r);" } else { "" }
                    let shadow = if (neo) { "filter:drop-shadow(1px 2px 2px #0003)" } else { "" }
                    out.attribute("style", if (neo) { radius + shadow } else { "rx:var(--_r)" })
                }
                out.end()
            }
        }
        if (let Some(prepared) <- node.prepared) {
            let anchor = prepared.geometry.styledPlan.getOrThrow().rootStyle.readProperty("text-anchor") ?? "start"
            let halfWidth = prepared.logicalCellWidth / 2.0
            let origin = match (anchor) {
                case "middle" => 0.0
                case "end" => halfWidth
                case _ => -halfWidth
            }
            let labelX = origin - prepared.geometry.contentOffsetX
            let labelY = -prepared.logicalCellHeight / 2.0 - prepared.geometry.inkPadding
            let placed = MermaidLabelLayout.placeStyled(prepared, node.labelElement.getOrThrow(), x: labelX, y: labelY,
                inherited: node.labelInherited)
            if (aligned && supportsSemanticCssLabel(placed)) {
                appendCssLabel(out, placed, "mindmap-node-label nodeLabel", origin, labelY + placed.inkPadding,
                    anchor: Some(anchor), semanticSpans: true, leftLines: anchor == "start",
                    fill: if (ink == "var(--_fg)") { None<String> } else { Some(ink) })
            } else {
                MermaidSvgText.append(out, placed, x: labelX, y: labelY, color: ink, compact: compactText,
                    inheritedFont: rootFont)
            }
            for (message in placed.diagnostics) {
                if (!messages.contains(message)) {
                    messages.add(message)
                }
            }
            out.end()
            return
        }
        let lines = if (node.labelLines.isEmpty()) {
            [node.label]
        } else {
            node.labelLines
        }
        out.start("text")
        out.attribute("class", "mindmap-node-label nodeLabel")
        out.attribute("text-anchor", "middle")
        out.attribute("fill", ink)
        for (i in 0..lines.size) {
            let step = if (lines.size > 1) { 21.0 } else { 24.0 }
            let y = (Float64(i) - Float64(lines.size - 1) / 2.0) * step + 5.6
            out.start("tspan")
            out.attribute("x", "0")
            out.attribute("y", "${y}")
            out.text(lines[i])
            out.end()
        }
        out.end()
        out.end()
    }

    private func startShape(out: XmlWriter, shape: MindmapNodeShape, width: Float64, height: Float64,
        compact: Bool, aligned: Bool): Unit {
        let num = {value: Float64 => mindmapCoordinate(value, compact, aligned)}
        match (shape) {
            case MindmapNodeShape.Default => return
            case MindmapNodeShape.Circle =>
                out.start("circle")
                out.attribute("class", "basic label-container")
                out.attribute("r", num(max(width, height) / 2.0))
                if (!aligned) {
                    out.attribute("cx", "0")
                    out.attribute("cy", "0")
                }
            case MindmapNodeShape.Hexagon =>
                let w = width / 2.0
                let h = height / 2.0
                let m = height / 4.0
                let points = "${num(-w + m)},${num(-h)} ${num(w - m)},${num(-h)} " +
                    "${num(w)},0 ${num(w - m)},${num(h)} ${num(-w + m)},${num(h)} ${num(-w)},0"
                out.start("polygon")
                out.attribute("class", "node-bkg")
                out.attribute("points", points)
            case MindmapNodeShape.Bang =>
                let points = StringBuilder()
                for (i in 0..28) {
                    let angle = 3.141592653589793 * Float64(i) / 14.0 - 3.141592653589793 / 2.0
                    let k = if (i % 2 == 0) {
                        1.0
                    } else {
                        0.82
                    }
                    let px = num(cos(angle) * width / 2.0 * k)
                    let py = num(sin(angle) * height / 2.0 * k)
                    if (i > 0) { points.append(" ") }
                    points.append("${px},${py}")
                }
                out.start("polygon")
                out.attribute("class", "node-bkg")
                out.attribute("points", points.toString())
            case MindmapNodeShape.Cloud =>
                out.start("path")
                out.attribute("class", "node-bkg")
                let path = mindmapCloudPath(width, height)
                out.attribute("d", if (aligned) {
                    svgCssPath(path).replace("M ", "M").replace(" A ", "A").replace(" Z", "Z")
                } else {
                    svgCoordinates(path, compact)
                })
            case _ =>
                let rx = match (shape) {
                    case MindmapNodeShape.Rounded => min(12.0, height / 2.0)
                    case _ => if (aligned) { -1.0 } else { 4.0 }
                }
                startRect(out, "basic label-container", -width / 2.0, -height / 2.0, width, height, rx, compact, aligned: aligned)
        }
    }

    private func startRect(out: XmlWriter, classes: String, x: Float64, y: Float64, width: Float64,
        height: Float64, radius: Float64, compact: Bool, aligned!: Bool = false): Unit {
        out.start("rect")
        out.attribute("class", classes)
        out.attribute("x", mindmapCoordinate(x, compact, aligned))
        out.attribute("y", mindmapCoordinate(y, compact, aligned))
        out.attribute("width", mindmapCoordinate(width, compact, aligned))
        out.attribute("height", mindmapCoordinate(height, compact, aligned))
        if (radius >= 0.0) {
            out.attribute("rx", mindmapCoordinate(radius, compact, aligned))
        }
    }

    private func appendShapePaint(out: XmlWriter, node: MindmapLayoutNode, fill: String, stroke: String,
        compact: Bool, neo: Bool, strokeOnly!: Bool = false, fillOnly!: Bool = false): Unit {
        if (strokeOnly) {
            out.attribute("fill", "none")
        }
        if (fillOnly) {
            out.attribute("stroke", "none")
        }
        if (compact) {
            if (!strokeOnly) {
                out.attribute("fill", fill)
                if (node.parentIndex >= 0) {
                    out.attribute("fill-opacity", if (neo) { "1" } else { "0.22" })
                }
            }
            if (!fillOnly) {
                out.attribute("stroke", stroke)
            }
        } else if (let Some(value) <- node.shapeStyle) {
            for (name in ["fill", "fill-opacity", "stroke", "stroke-width", "stroke-opacity",
                "stroke-dasharray", "stroke-dashoffset", "stroke-linejoin", "stroke-linecap",
                "opacity", "visibility", "display", "paint-order", "color"]) {
                if ((strokeOnly && name.startsWith("fill")) || (fillOnly && name.startsWith("stroke"))) {
                    continue
                }
                if (let Some(paint) <- value.readProperty(name)) {
                    out.attribute(name, paint)
                }
            }
        }
    }

}

private func mindmapRoughEdge(edge: MindmapLayoutEdge, rough: MermaidRoughShape, x: Float64, y: Float64): String {
    let source = MermaidCurvePath()
    let first = edge.points[0]
    let last = edge.points[edge.points.size - 1]
    let start = GraphPoint(first.x - x, first.y - y)
    let end = GraphPoint(last.x - x, last.y - y)
    source.move(start)
    if (let Some(route) <- edge.outlineRoute) {
        source.line(GraphPoint(start.x, end.y - route.bend))
        source.quadratic(GraphPoint(start.x, end.y), GraphPoint(start.x + route.bend, end.y))
        source.line(end)
    } else {
        let mid = (start.x + end.x) / 2.0
        source.cubic(GraphPoint(mid, start.y), GraphPoint(mid, end.y), end)
    }
    return rough.path(source).outline.svg()
}

private func mindmapRoughNode(node: MindmapLayoutNode, rough: MermaidRoughShape): MermaidRoughDrawable {
    let w = node.width / 2.0
    let h = node.height / 2.0
    return match (node.shape) {
        case MindmapNodeShape.Circle => rough.ellipse(0.0, 0.0, 2.0 * max(w, h), 2.0 * max(w, h))
        case MindmapNodeShape.Hexagon =>
            let inset = h / 2.0
            rough.polygon([GraphPoint(-w + inset, -h), GraphPoint(w - inset, -h), GraphPoint(w, 0.0),
                GraphPoint(w - inset, h), GraphPoint(-w + inset, h), GraphPoint(-w, 0.0)])
        case MindmapNodeShape.Bang => rough.polygon(Array<GraphPoint>(28, {i =>
            let angle = 3.141592653589793 * Float64(i) / 14.0 - 3.141592653589793 / 2.0
            let radius = if (i % 2 == 0) { 1.0 } else { 0.82 }
            GraphPoint(cos(angle) * w * radius, sin(angle) * h * radius)
        }))
        case MindmapNodeShape.Cloud => rough.polygon(mindmapCloudContour(node.width, node.height))
        case MindmapNodeShape.Default => rough.roundedRectangle(-w, -h, node.width, node.height, h)
        case MindmapNodeShape.Rounded => rough.roundedRectangle(-w, -h, node.width, node.height, min(12.0, h))
        case _ => rough.rectangle(-w, -h, node.width, node.height)
    }
}

private func mindmapCoordinate(value: Float64, compact: Bool, aligned: Bool): String {
    return if (aligned) { svgRouteCoordinate(value) } else { svgCoordinate(value, compact: compact) }
}
