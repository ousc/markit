package mermaid4cj.svg

import mermaid4cj.core.{ThemePaints, SeriesPalette, mermaidThemePaints}
import mermaid4cj.core.DiagramKind
import mermaid4cj.core.mermaidDecodeEntities
import std.collection.{ArrayList, HashMap, HashSet}
import std.math.{ceil, cos, round, sin, sqrt}
import mermaid4cj.core.{DefaultMermaidTextMeasurer, FlowDirection, FlowEdge, FlowEdgeMarker, FlowEdgeStyle, FlowNode, FlowNodeRole, FlowNodeShape,
    FlowchartDiagram, FlowLabelKind, FlowSubgraph, MermaidFontStyle,
    MermaidLabelRole, MermaidMeasuredLabel, MermaidRenderOptions, MermaidTextMeasurer, MermaidStyleElement,
    MermaidStyleResolver, mermaidCssColorText, mermaidResolvedFontFamily, mermaidContrastInk, stateSvgAuthoredDeclarations,
    MermaidComputedStyle, mermaidThemeRoot, mermaidMetadataPlainText, mermaidSafeHref}
import mermaid4cj.layout.{AnchorPoint, FlowchartLayoutResult, GraphNodeBox, GraphPoint, LayoutNode, LayoutEdge, flowSlopedOutline, flowchartAssetDimension, flowchartCylinderCap, flowchartNodeClasses, measureFlowchartLabel, mindmapCloudContour, mindmapCloudPath, LayoutCluster}
import mermaid4cj.svg.xml.XmlWriter

private class FlowNodePaint {
    FlowNodePaint(let fill!: ?String = None, let stroke!: ?String = None, let color!: ?String = None,
        let strokeWidth!: ?String = None, let sketch!: ?MermaidRoughShape = None, let neo!: Bool = false,
        let compact!: Bool = false, let shapeCss!: String = "", let labelCss!: String = "",
        let ink!: ?String = None) {}
}

private class FlowEdgePaint {
    FlowEdgePaint(let stroke: String, let width: String, let labelColor: String,
        let dash!: ?String = None, let lineCap!: ?String = None, let lineJoin!: ?String = None,
        let opacity!: ?String = None, let strokeOpacity!: ?String = None,
        let lineCss!: String = "", let labelCss!: String = "") {}
}

private class FlowMarkerDefinition {
    FlowMarkerDefinition(let id: String, let marker: FlowEdgeMarker, let end: Bool, let color: String) {}
}

public func appendD3BasisPath(out: StringBuilder, points: Array<AnchorPoint>): Unit {
    let curve = D3BasisPath(out)
    curve.lineStart()
    for (point in points) {
        curve.point(point.x, point.y)
    }
    curve.lineEnd()
}

class D3BasisPath {
    let out: StringBuilder
    var x0: Float64 = 0.0
    var y0: Float64 = 0.0
    var x1: Float64 = 0.0
    var y1: Float64 = 0.0
    var pointCount: Int64 = 0
    var lineState: Int64 = -1

    D3BasisPath(out: StringBuilder) {
        this.out = out
    }

    func lineStart(): Unit {
        x0 = 0.0
        y0 = 0.0
        x1 = 0.0
        y1 = 0.0
        pointCount = 0
    }

    func lineEnd(): Unit {
        match (pointCount) {
            case 3 =>
                appendBasisPoint(x1, y1)
                out.append(" L ")
                out.append(x1)
                out.append(" ")
                out.append(y1)
            case 2 =>
                out.append(" L ")
                out.append(x1)
                out.append(" ")
                out.append(y1)
            case _ => ()
        }
        if (lineState == 1 || (lineState != 0 && pointCount == 1)) {
            out.append(" Z")
        }
        lineState = 1 - lineState
    }

    func point(x: Float64, y: Float64): Unit {
        match (pointCount) {
            case 0 =>
                pointCount = 1
                if (lineState == 1) {
                    out.append(" L ")
                } else {
                    out.append(" M ")
                }
                out.append(x)
                out.append(" ")
                out.append(y)
            case 1 => pointCount = 2
            case 2 =>
                pointCount = 3
                out.append(" L ")
                out.append((5.0 * x0 + x1) / 6.0)
                out.append(" ")
                out.append((5.0 * y0 + y1) / 6.0)
                appendBasisPoint(x, y)
            case _ => appendBasisPoint(x, y)
        }
        x0 = x1
        x1 = x
        y0 = y1
        y1 = y
    }

    func appendBasisPoint(x: Float64, y: Float64): Unit {
        out.append(" C ")
        out.append((2.0 * x0 + x1) / 3.0)
        out.append(" ")
        out.append((2.0 * y0 + y1) / 3.0)
        out.append(", ")
        out.append((x0 + 2.0 * x1) / 3.0)
        out.append(" ")
        out.append((y0 + 2.0 * y1) / 3.0)
        out.append(", ")
        out.append((x0 + 4.0 * x1 + x) / 6.0)
        out.append(" ")
        out.append((y0 + 4.0 * y1 + y) / 6.0)
    }
}

public class FlowchartSvgWriter {
    public FlowchartSvgWriter(let textMeasurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer()) {}

    public func write(diagram: FlowchartDiagram, layout: FlowchartLayoutResult, options: MermaidRenderOptions): String {
        let theme = mermaidThemePaints(options, DiagramKind.Flowchart)
        let config = options.config
        let look = config.flowchart.look ?? config.look ?? "classic"
        let sketch: ?MermaidRoughShape = if (look == "handDrawn") {
            Some(MermaidRoughShape(seed: config.handDrawnSeed ?? 1.0, strokeWidth: 1.0))
        } else { None }
        let out = StringBuilder(1024 + diagram.nodes.size * 240 + diagram.edges.size * 180)
        let responsive = config.flowchart.useMaxWidth ?? true
        let sizing = if (options.isConfigExplicit("flowchart.useMaxWidth")) {
            if (responsive) { "max-width:100%;height:auto" } else { "max-width:none;height:auto" }
        } else { "" }
        let rootStyle = mermaidThemeRoot(options, DiagramKind.Flowchart)
        let rootFont = rootStyle.font
        let alignsRoot = options.cssVariables && responsive && config.themeCSS.isNone() &&
            rootFont.weight == 400 && !rootFont.italic && rootFont.letterSpacing == 0.0
        let inlineEndpoints = svgUseInlineEndpoints(options, DiagramKind.Flowchart)
        let compact = alignsRoot && look == "classic" && inlineEndpoints
        let diagramName = if (layout.laneHeader.isSome()) { "swimlane" } else { "flowchart" }
        let positioned = if (compact) { flowAbsoluteGeometry(layout) } else { layout }
        let width = if (alignsRoot) { ceil(positioned.width) } else { positioned.width }
        let height = if (alignsRoot) { ceil(positioned.height) } else { positioned.height }
        let svg = SvgDocument(out, options, options.classPrefix + " mermaid4cj-" + diagramName,
            "0 0 " + svgRouteCoordinate(width) + " " + svgRouteCoordinate(height),
            svgRouteCoordinate(width), svgRouteCoordinate(height), sizing,
            diagram: if (options.cssVariables) { Some(diagramName) } else { None<String> },
            alignedTheme: if (options.cssVariables) {
                Some(SvgDocumentTheme(theme, rootFont, responsive))
            } else { None<SvgDocumentTheme> }, scopeId: !alignsRoot)
        let body = svg.body
        let clustersLayer = SvgDocumentLayer(svg, compact)
        let clusterTitlesLayer = SvgDocumentLayer(svg, compact)
        let edgesLayer = SvgDocumentLayer(svg, compact)
        let labelsLayer = SvgDocumentLayer(svg, compact)
        let nodesLayer = SvgDocumentLayer(svg, compact)
        if (!alignsRoot) { writeStyle(body, options.idPrefix, theme, svg.usesAlignedTheme) }
        let edgeIds = buildEdgeDataIds(diagram, compact)
        let resolver = MermaidStyleResolver(options)
        let rootFacet = MermaidStyleElement("svg", id: options.idPrefix,
            classes: (options.classPrefix + " mermaid4cj-flowchart").split(" ", removeEmpty: true))
        let rootLayer = MermaidStyleElement("g", classes: ["root"], parent: rootFacet)
        let edgeLayer = MermaidStyleElement("g", classes: ["edgePaths"], parent: rootLayer)
        let edgePaints = Array<FlowEdgePaint>(diagram.edges.size, {
            i => resolveFlowEdgePaint(diagram, diagram.edges[i], edgeIds[i], options, theme, resolver,
                rootStyle, edgeLayer, config.themeCSS.isSome(), compact)
        })
        let markerIds = if (inlineEndpoints) { HashMap<String, String>() } else {
            writeMarkers(body, diagram, positioned, options, edgePaints, theme.line)
        }
        if (let Some(title) <- positioned.titleLabel) {
            appendCssLabel(body, title, if(diagramName=="swimlane"){"mermaid4cj-title"}else{"flowchart-title"}, positioned.width / 2.0, positioned.titleTop,
                fill: if (compact) { None } else { Some(theme.foreground) }, title: true, centeredBaseline: compact)
        }
        let font = MermaidFontStyle(family: config.fontFamily ?? "Arial", size: config.fontSize ?? 16.0)
        let wrap = config.flowchart.wrappingWidth ?? 200.0
        let htmlLabels = config.flowchart.htmlLabels ?? config.htmlLabels ?? true
        let transform: Array<(String, String)> = if (positioned.xOffset > 0.0 || positioned.yOffset > 0.0) {
            let x = svgRouteCoordinate(positioned.xOffset)
            let y = svgRouteCoordinate(positioned.yOffset)
            [("transform", "translate(${x},${y})")]
        } else { [] }
        if (!compact) {
            body.start("g")
            body.attribute("class", "root")
            for ((name, value) in transform) { body.attribute(name, value) }
        }
        let clusterXml = clustersLayer.writer
        let edgeXml = edgesLayer.writer
        let labelXml = labelsLayer.writer
        let nodeXml = nodesLayer.writer
        if (!compact) {
            clusterXml.start("g")
            clusterXml.attribute("class", if (positioned.clusters.isEmpty()) { "clusters" } else {
                "clusters " + options.classPrefix + "-subgraphs"
            })
        }
        let groups = HashMap<String, FlowSubgraph>()
        for (group in diagram.subgraphDefs) { groups[group.id] = group }
        let clusterCrossings = HashMap<Int64, ArrayList<Float64>>()
        let clusterLayer = MermaidStyleElement("g", classes: ["clusters", options.classPrefix + "-subgraphs"], parent: rootLayer)
        if (compact && !positioned.clusters.isEmpty()) {
            for (route in positioned.edges) {
                for (point in route.points) { recordSvgGroupCrossing(clusterCrossings, point.y, point.x) }
            }
        }
        for (i in 0..positioned.clusters.size) {
            let cluster = positioned.clusters[if (compact) { positioned.clusters.size - 1 - i } else { i }]
            if (let Some(header) <- positioned.laneHeader && cluster.parentId.isNone()) {
                let horizontal = positioned.laneHorizontal ?? (if (let FlowDirection.LR | FlowDirection.RL <- diagram.direction) { true } else { false })
                let paint = resolveFlowClusterPaint(diagram, cluster.id, groups.get(cluster.id),
                    resolver, rootStyle, clusterLayer, rounded: false)
                let classes=groups.get(cluster.id).map({g=>g.facts.classes}) ?? Array<String>()
                writeFlowLane(clusterXml, cluster, header, horizontal, theme, paint,classes)
                continue
            }
            if (cluster.collapsed) {
                if (compact) {
                    let group = groups.get(cluster.id)
                    let classes = "node collapsed-group" + group.map({value =>
                        if (value.facts.classes.isEmpty()) { "" } else { " " + String.join(value.facts.classes, delimiter: " ") }
                    }).getOrDefault({=> ""})
                    let style = resolveFlowNodePaint(diagram, cluster.id, FlowNodeShape.Rectangle,
                        options.idPrefix + "-" + cluster.id, classes, options.classPrefix, theme, resolver,
                        rootStyle, rootLayer, false, None<String>, None<MermaidRoughShape>, false, compact: true)
                    writeCompactCollapsedGroup(nodesLayer.writer, cluster, group, diagram, font, rootFont,
                        theme, style, classes, htmlLabels)
                } else {
                    writeCollapsedGroup(clusterXml, cluster, diagram, options, font, theme, htmlLabels)
                }
                continue
            }
            if (compact) {
                let paint = resolveFlowClusterPaint(diagram, cluster.id, groups.get(cluster.id),
                    resolver, rootStyle, clusterLayer)
                writeCompactFlowCluster(clusterXml, clusterTitlesLayer.writer, diagram, cluster, groups, font,
                    rootFont, theme, htmlLabels, clusterCrossings, paint)
                continue
            }
            clusterXml.start("g")
            clusterXml.attribute("class", "cluster")
            clusterXml.identifier("id", options.idPrefix + "-" + cluster.id)
            clusterXml.identifier("data-id", cluster.id)
            clusterXml.attribute("transform", "translate(${svgRouteCoordinate(cluster.x)}, ${svgRouteCoordinate(cluster.y)})")
            clusterXml.start("rect")
            clusterXml.attribute("class", options.classPrefix + "-cluster")
            clusterXml.attribute("width", svgRouteCoordinate(cluster.width))
            clusterXml.attribute("height", svgRouteCoordinate(cluster.height))
            clusterXml.attribute("rx", "4")
            clusterXml.attribute("fill", theme.background)
            clusterXml.attribute("stroke", theme.border)
            clusterXml.attribute("stroke-width", "1")
            clusterXml.end()
            let group = groups.get(cluster.id)
            let title = group.flatMap({value => value.facts.titleText}) ??
                diagram.source[cluster.title.start..cluster.title.end]
            let markdown = group.map({value =>
                if (let FlowLabelKind.Markdown <- value.facts.labelKind) { true } else { false }
            }) ?? false
            appendFlowText(clusterXml, title, "cluster-label", cluster.width / 2.0, cluster.titleTop, font, theme.foreground,
                MermaidLabelRole.Title, markdown, None<Float64>, html: htmlLabels, measured: cluster.label,
                authoredFont: cluster.labelFont, centeredBaseline: options.cssVariables)
            clusterXml.end()
        }
        if (!compact) { clusterXml.end() }

        if (!compact) {
            edgeXml.start("g")
            edgeXml.attribute("class", "edgePaths")
        }
        let horizontal = positioned.laneHorizontal ?? (if (let FlowDirection.LR | FlowDirection.RL <- diagram.direction) { true } else { false })
        let defaultCurve = diagram.defaultCurve ?? config.flowchart.curve ?? "basis"
        let reach = if (compact) { flowchartMarkerReach(diagram, positioned) } else {
            HashMap<String, Array<Float64>>()
        }
        for (i in 0..positioned.edges.size) {
            let edge = positioned.edges[i]
            let index = if (edge.sourceIndex >= 0) { edge.sourceIndex } else { i }
            let model = diagram.edges[index]
            if (let FlowEdgeStyle.Invisible <- model.style) { continue }
            let paint = edgePaints[index]
            let curve = model.facts.curve ?? defaultCurve
            if (compact) {
                appendCompactFlowEdge(edgeXml, edge, model, edgeIds[index], paint, theme, curve, horizontal, reach)
                continue
            }
            let adjusted = markerAdjustedPoints(edge, model.markerStart, model.markerEnd)
            let points = Array<GraphPoint>(adjusted.size, {j => GraphPoint(adjusted[j].x, adjusted[j].y)})
            let startMarker = flowInlineMarker(model.markerStart)
            let endMarker = flowInlineMarker(model.markerEnd)
            let tipStart = GraphPoint(edge.x1, edge.y1)
            let tipEnd = GraphPoint(edge.x2, edge.y2)
            let next = if (edge.points.size > 1) { GraphPoint(edge.points[1].x, edge.points[1].y) } else { tipEnd }
            let previous = if (edge.points.size > 1) {
                let point = edge.points[edge.points.size - 2]
                GraphPoint(point.x, point.y)
            } else { tipStart }
            if (inlineEndpoints && points.size > 1) {
                points[0] = svgTrimEndpoint(tipStart, next, svgEndpointTrim(startMarker))
                points[points.size - 1] = svgTrimEndpoint(tipEnd, previous, svgEndpointTrim(endMarker))
            }
            let route = if (curve == "basis") {
                smoothEdgeRoute(points, horizontal, curve: curve)
            } else {
                mermaidCurvePath(points, curve)
            }
            if (let Some(rough) <- sketch) {
                let stroke = rough.path(route)
                edgeXml.start("path")
                edgeXml.attribute("class", "flow-rough-edge")
                edgeXml.attribute("d", stroke.outline.svg())
                edgeXml.attribute("fill", "none")
                edgeXml.attribute("stroke", paint.stroke)
                edgeXml.attribute("stroke-width", paint.width)
                if (let Some(dash) <- paint.dash) { edgeXml.attribute("stroke-dasharray", dash) }
                if (let Some(cap) <- paint.lineCap) { edgeXml.attribute("stroke-linecap", cap) }
                if (let Some(join) <- paint.lineJoin) { edgeXml.attribute("stroke-linejoin", join) }
                if (let Some(opacity) <- paint.opacity) { edgeXml.attribute("opacity", opacity) }
                if (let Some(opacity) <- paint.strokeOpacity) { edgeXml.attribute("stroke-opacity", opacity) }
                edgeXml.end()
            }
            edgeXml.start("path")
            edgeXml.attribute("d", route.svg())
            edgeXml.identifier("id", options.idPrefix + "-" + edgeIds[index])
            edgeXml.attribute("class", flowEdgeClasses(model, options.classPrefix))
            edgeXml.attribute("data-edge", "true")
            edgeXml.attribute("data-et", "edge")
            edgeXml.identifier("data-id", edgeIds[index])
            edgeXml.attribute("data-look", look)
            edgeXml.attribute("fill", "none")
            edgeXml.attribute("stroke", paint.stroke)
            edgeXml.attribute("stroke-width", paint.width)
            if (let Some(dash) <- paint.dash) { edgeXml.attribute("stroke-dasharray", dash) }
            if (let Some(cap) <- paint.lineCap) {
                edgeXml.attribute("stroke-linecap", cap)
            } else if (look == "neo") {
                edgeXml.attribute("stroke-linecap", "round")
            }
            if (let Some(join) <- paint.lineJoin) { edgeXml.attribute("stroke-linejoin", join) }
            if (let Some(opacity) <- paint.opacity) { edgeXml.attribute("opacity", opacity) }
            if (sketch.isSome()) {
                edgeXml.attribute("stroke-opacity", "0")
            } else if (let Some(opacity) <- paint.strokeOpacity) {
                edgeXml.attribute("stroke-opacity", opacity)
            }
            if (!inlineEndpoints) {
                writeMarkerRef(edgeXml, "marker-start", options, model.markerStart, paint.stroke, markerIds)
                writeMarkerRef(edgeXml, "marker-end", options, model.markerEnd, paint.stroke, markerIds)
            }
            edgeXml.end()
            if (inlineEndpoints) {
                appendSvgEndpoint(edgeXml, startMarker, tipStart, next, paint.stroke, theme.background)
                appendSvgEndpoint(edgeXml, endMarker, tipEnd, previous, paint.stroke, theme.background)
            }
        }
        if (!compact) { edgeXml.end() }

        if (!compact) {
            labelXml.start("g")
            labelXml.attribute("class", "edgeLabels")
        }
        for (i in 0..positioned.edges.size) {
            let edge = positioned.edges[i]
            let index = if (edge.sourceIndex >= 0) { edge.sourceIndex } else { i }
            let model = diagram.edges[index]
            if (let Some(label) <- model.label) {
                if (label.isEmpty()) { continue }
                let labelX = edge.labelX ?? ((edge.x1 + edge.x2) / 2.0)
                let labelY = edge.labelY ?? ((edge.y1 + edge.y2) / 2.0)
                let markdown = if (let FlowLabelKind.Markdown <- model.facts.labelKind) { true } else { false }
                let text = if (model.facts.text.isEmpty()) { diagram.source[label.start..label.end] } else { model.facts.text }
                if (compact) {
                    let edgeFont = MermaidFontStyle(family: rootFont.family, size: round(rootFont.size * 0.875))
                    let paint = edgePaints[index]
                    if (let Some(geometry) <- edge.label) {
                        if (geometry.width <= 0.0) { continue }
                        labelXml.start("g")
                        labelXml.attribute("class", "flowchart-edge-label")
                        labelXml.identifier("data-id", edgeIds[index])
                        appendSvgLabelBackground(labelXml, geometry, "", labelX, labelY, theme.background)
                        appendFlowText(labelXml, text, "", labelX, labelY, font, theme.foreground,
                            MermaidLabelRole.Edge, markdown, None<Float64>, centered: true, html: htmlLabels,
                            measured: geometry, authoredFont: edge.labelFont, centeredBaseline: true,
                            inheritedFont: edgeFont, paintCss: paint.labelCss)
                        labelXml.end()
                    }
                    continue
                }
                if (let Some(measured) <- edge.label) {
                    appendSvgLabelBackground(labelXml, measured, "edge-label-background", labelX, labelY, theme.background)
                }
                appendFlowText(labelXml, text, "edgeLabel", labelX, labelY, font, edgePaints[index].labelColor,
                    MermaidLabelRole.Edge, markdown, None<Float64>, centered: true, html: htmlLabels,
                    measured: edge.label, authoredFont: edge.labelFont, centeredBaseline: options.cssVariables)
            }
        }
        if (!compact) { labelXml.end() }

        if (!compact) {
            nodeXml.start("g")
            nodeXml.attribute("class", "nodes")
        }
        let nodeLayer = MermaidStyleElement("g", classes: ["nodes"], parent: rootLayer)
        for (i in 0..positioned.nodes.size) {
            let placed = positioned.nodes[i]
            let index = if (placed.sourceIndex >= 0) { placed.sourceIndex } else { i }
            let node = diagram.nodes[index]
            if (let FlowNodeRole.ContainerReference <- node.facts.role) { continue }
            let classes = flowchartNodeClasses(diagram, node)
            let id = options.idPrefix + "-flowchart-" + node.id + "-" + index.toString()
            let link = node.facts.link.flatMap({href => mermaidSafeHref(href)})
            let style = resolveFlowNodePaint(diagram, node.id, node.shape, id, classes, options.classPrefix,
                theme, resolver, rootStyle, nodeLayer, config.themeCSS.isSome(), link, sketch, look == "neo",
                compact: compact)
            nodeXml.start("g")
            nodeXml.identifier("class", classes)
            if (!compact) { nodeXml.identifier("id", id) }
            nodeXml.identifier("data-id", node.id)
            if (look != "classic") { nodeXml.attribute("data-look", look) }
            let x = svgRouteCoordinate(placed.x + placed.width / 2.0)
            let y = svgRouteCoordinate(placed.y + placed.height / 2.0)
            nodeXml.attribute("transform", if (compact) { "translate(${x},${y})" } else { "translate(${x}, ${y})" })
            nodeXml.finishStart()
            if (let Some(tooltip) <- node.facts.tooltip && !compact) {
                nodeXml.start("title")
                nodeXml.text(mermaidMetadataPlainText(tooltip))
                nodeXml.end()
            }
            if (let Some(href) <- link) {
                nodeXml.start("a")
                nodeXml.attribute("href", if (compact) { svgRootLink(href) } else { href })
                if (let Some(target) <- node.facts.linkTarget) {
                    nodeXml.attribute("target", target)
                    if (target == "_blank") { nodeXml.attribute("rel", "noopener noreferrer") }
                    else if (compact) { nodeXml.attribute("rel", "noopener") }
                } else if (compact) {
                    nodeXml.attribute("rel", "noopener")
                }
            }
            if (let Some(tooltip) <- node.facts.tooltip && compact) {
                nodeXml.start("title")
                nodeXml.text(if(diagramName=="swimlane"){mermaidDecodeEntities(tooltip)}else{mermaidMetadataPlainText(tooltip)})
                nodeXml.end()
            }
            let labelHeight = placed.label.map({label => label.height}) ?? 0.0
            let asset = compact && (node.facts.image.isSome() || node.facts.icon.isSome())
            let labelOffset = if (asset) {
                appendCompactFlowAsset(nodeXml, node, theme, style, placed.height, labelHeight)
            } else {
                writeNode(nodeXml, options.classPrefix, theme, style, node.shape, -placed.width / 2.0, -placed.height / 2.0,
                    placed.width, placed.height)
                flowLabelOffset(node.shape, placed.width, placed.height, labelHeight, compact)
            }
            if (asset || shapeUsesLabel(node.shape)) {
                let markdown = if (let FlowLabelKind.Markdown <- node.facts.labelKind) { true } else { false }
                let label = if (compact) {
                    placed.label.map({value => svgMeasuredLabelGeometry(value, (placed.labelFont ?? font).size)})
                } else { placed.label }
                let textColor = if (compact) { style.ink ?? theme.foreground } else { style.color ?? theme.foreground }
                appendFlowText(nodeXml, node.labelText ?? diagram.source[node.label.start..node.label.end], "nodeLabel",
                    0.0, labelOffset, font, textColor, MermaidLabelRole.Node, markdown,
                    if (markdown && wrap > 0.0) { Some(wrap) } else { None }, centered: true, html: htmlLabels,
                    measured: label, authoredFont: if (compact) { None } else { placed.labelFont }, allowLink: link.isNone(),
                    centeredBaseline: options.cssVariables, inheritedFont: if (compact) { Some(rootFont) } else { None },
                    paintCss: style.labelCss)
            }
            if (link.isSome()) { nodeXml.end() }
            nodeXml.end()
        }
        if (!compact) {
            nodeXml.end()
            body.end()
        } else {
            clustersLayer.append(body, "flowchart-clusters", transform)
            edgesLayer.append(body, "flowchart-edges", transform.concat([("fill", "none"),
                ("stroke", theme.line), ("stroke-linecap", "round")]))
            clusterTitlesLayer.append(body, "flowchart-cluster-titles", transform)
            labelsLayer.append(body, "flowchart-edge-labels", transform.concat([
                ("font-size", svgRouteCoordinate(round(rootFont.size * 0.875)))]))
            nodesLayer.append(body, "flowchart-nodes", transform, always: true)
        }
        return svg.finish()
    }

    private func flowAbsoluteGeometry(layout: FlowchartLayoutResult): FlowchartLayoutResult {
        let dx = layout.xOffset
        let dy = layout.yOffset
        if (dx == 0.0 && dy == 0.0) { return layout }
        let nodes = Array<LayoutNode>(layout.nodes.size, {i =>
            let node = layout.nodes[i]
            LayoutNode(node.id, node.x + dx, node.y + dy, node.width, node.height,
                label: node.label, labelFont: node.labelFont, sourceIndex: node.sourceIndex)
        })
        let clusters = Array<LayoutCluster>(layout.clusters.size, {i =>
            let group = layout.clusters[i]
            LayoutCluster(group.id, group.title, group.parentId, group.x + dx, group.y + dy, group.width,
                group.height, titleTop: group.titleTop, label: group.label, labelFont: group.labelFont,
                collapsed: group.collapsed)
        })
        let shift = {point: AnchorPoint => AnchorPoint(point.x + dx, point.y + dy)}
        let edges = Array<LayoutEdge>(layout.edges.size, {i =>
            let edge = layout.edges[i]
            LayoutEdge(edge.source, edge.target, edge.x1 + dx, edge.y1 + dy, edge.x2 + dx, edge.y2 + dy,
                points: Array<AnchorPoint>(edge.points.size, {j => shift(edge.points[j])}),
                labelX: edge.labelX.map({x => x + dx}), labelY: edge.labelY.map({y => y + dy}),
                label: edge.label, labelFont: edge.labelFont, sourceIndex: edge.sourceIndex,
                startSide: edge.startSide, endSide: edge.endSide, sideways: edge.sideways,
                loopControls: Array<AnchorPoint>(edge.loopControls.size, {j => shift(edge.loopControls[j])}))
        })
        return FlowchartLayoutResult(layout.width, layout.height, nodes, edges, clusters: clusters,
            titleTop: layout.titleTop, titleLabel: layout.titleLabel, laneHeader: layout.laneHeader,laneHorizontal:layout.laneHorizontal)
    }

    private func appendCompactFlowEdge(xml: XmlWriter, edge: LayoutEdge, model: FlowEdge, id: String,
        paint: FlowEdgePaint, theme: ThemePaints, curve: String, horizontal: Bool,
        reach: HashMap<String, Array<Float64>>): Unit {
        let startMarker = flowInlineMarker(model.markerStart)
        let endMarker = flowInlineMarker(model.markerEnd)
        let route = flowchartRoutedEdge(edge, curve, horizontal, startMarker, endMarker, reach)
        xml.start("g")
        xml.attribute("class", if (model.facts.classes.isEmpty()) { "flowchart-edge" } else {
            "flowchart-edge " + String.join(model.facts.classes, delimiter: " ")
        })
        xml.identifier("data-id", id)
        if (!paint.lineCss.isEmpty()) { xml.attribute("style", paint.lineCss) }
        xml.start("path")
        xml.attribute("d", route.path.svg(routePairs: true))
        if (let FlowEdgeStyle.Thick <- model.style && !paint.lineCss.contains("stroke-width:")) {
            xml.attribute("stroke-width", "2.5")
        }
        if (isDotted(model.style) && !paint.lineCss.contains("stroke-dasharray:")) {
            xml.attribute("stroke-dasharray", "3 4")
        }
        xml.end()
        appendSvgEndpoint(xml, startMarker, route.startTip, route.startToward, paint.stroke, theme.background,
            inheritCrossPaint: true, circleStroke: "none")
        appendSvgEndpoint(xml, endMarker, route.endTip, route.endToward, paint.stroke, theme.background,
            inheritCrossPaint: true, circleStroke: "none")
        xml.end()
    }

    private func writeStyle(xml: XmlWriter, idPrefix: String, theme: ThemePaints, inherited: Bool): Unit {
        let out = StringBuilder()
        if (!inherited) {
            out.append("#")
            out.append(idPrefix)
            out.append("{" + theme.rootStyle + ";--_w:700;--_tw:700;--_fm:monospace;font-family:\"trebuchet ms\",verdana,arial,sans-serif;font-size:16px;fill:")
            out.append(theme.foreground)
            out.append(";}")
        }
        out.append("#")
        out.append(idPrefix)
        out.append(" p{margin:0;}#")
        out.append(idPrefix)
        out.append(" .label{font-family:\"trebuchet ms\",verdana,arial,sans-serif;color:")
        out.append(theme.foreground)
        out.append(";text-align:center;}#")
        out.append(idPrefix)
        out.append(" .nodeLabel,#")
        out.append(idPrefix)
        out.append(" .edgeLabel{display:inline-block;line-height:1.5;}")
        xml.start("style")
        xml.text(out.toString())
        xml.end()
    }

    private func appendFlowText(out: XmlWriter, text: String, classes: String, x: Float64, y: Float64,
        font: MermaidFontStyle, color: String, role: MermaidLabelRole, markdown: Bool, width: ?Float64,
        centered!: Bool = false, html!: Bool = true, measured!: ?MermaidMeasuredLabel = None,
        authoredFont!: ?MermaidFontStyle = None, allowLink!: Bool = true, centeredBaseline!: Bool = false,
        inheritedFont!: ?MermaidFontStyle = None, paintCss!: String = ""): Unit {
        let label = measured.getOrDefault({=> measureFlowchartLabel(text, authoredFont ?? font, role, markdown,
            width, textMeasurer, html: html)})
        let top = if (centered) { y - label.height / 2.0 } else { y }
        let inlineLink = label.parsed.runs.iterator().any({run => run.href.isSome()})
        if (allowLink && inlineLink) {
            out.start("g")
            if (!classes.isEmpty()) { out.attribute("class", classes) }
            if (!paintCss.isEmpty()) { out.attribute("style", paintCss) }
            MermaidSvgText.append(out, label, x: x - label.width / 2.0, y: top, color: color)
            out.end()
            return
        }
        let css = authoredFont.filter({value =>
            if (let Some(baseFont) <- inheritedFont) {
                value.family != baseFont.family || value.size != baseFont.size ||
                    value.weight != baseFont.weight || value.italic != baseFont.italic
            } else { true }
        }).map({value =>
            "font-family:" + mermaidCssColorText(mermaidResolvedFontFamily(value)) + ";font-size:" +
                svgRouteCoordinate(value.size) + "px;font-weight:" + value.weight.toString() +
                ";font-style:" + (if (value.italic) { "italic" } else { "normal" })
        })
        let styles = (css.map({value => value + ";"}) ?? "") + paintCss
        appendCssLabel(out, label, classes, x, top,
            fill: if (inheritedFont.isSome() && color == "var(--_fg)") { None } else { Some(color) },
            inlineStyle: if (paintCss.isEmpty()) { css } else { Some(styles) },
            semanticSpans: allowLink && supportsSemanticCssLabel(label),
            centeredBaseline: centeredBaseline, continuousSpans: inheritedFont.isSome() && !inlineLink,
            escapeQuotes: inheritedFont.isSome())
    }

    private func buildEdgeDataIds(diagram: FlowchartDiagram, compact: Bool): Array<String> {
        let pairCounts = HashMap<String, Int64>()
        return Array<String>(
            diagram.edges.size,
            {
                i =>
                    let edge = diagram.edges[i]
                    let key = edge.source + "\u{0}" + edge.target
                    let count = pairCounts.get(key) ?? 0
                    if (compact) { pairCounts[key] = count + 1 }
                    if (let Some(id) <- edge.id && !id.isEmpty()) {
                        return if (compact) { id } else { sanitizeStableId(id) }
                    }
                    if (compact) {
                        let ordinal = if (count == 0) { count } else { count + 1 }
                        return "L_${edge.source}_${edge.target}_${ordinal}"
                    }
                    pairCounts[key] = count + 1
                    let out = StringBuilder(edge.source.size + edge.target.size + 8)
                    out.append("L_")
                    appendStableIdPart(out, edge.source)
                    out.append("_")
                    appendStableIdPart(out, edge.target)
                    out.append("_")
                    out.append(count)
                    out.toString()
            }
        )
    }

    private func sanitizeStableId(id: String): String {
        let out = StringBuilder(id.size)
        appendStableIdPart(out, id)
        return out.toString()
    }

    private func appendStableIdPart(out: StringBuilder, id: String): Unit {
        for (r in id.runes()) {
            if ((r >= r'a' && r <= r'z') || (r >= r'A' && r <= r'Z') || (r >= r'0' && r <= r'9') || r == r'_' || r ==
                r'-') {
                out.append(r)
            } else {
                out.append("_")
            }
        }
    }

    private func writeNode(xml: XmlWriter, classPrefix: String, theme: ThemePaints, style: FlowNodePaint,
        shape: FlowNodeShape, x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let prefix = classPrefix
        let nodeClass = classPrefix + "-node"
        if (style.compact && writeCompactSpecialNode(xml, nodeClass, theme, style, shape, width, height)) { return }
        let cx = svgRouteCoordinate(x + width / 2.0)
        let cy = svgRouteCoordinate(y + height / 2.0)
        match (shape) {
            case FlowNodeShape.Circle =>
                if (style.compact) {
                    appendFlowCompactCircle(xml, nodeClass, max(width, height) / 2.0, theme, style)
                    return
                }
                appendFlowCircle(xml, nodeClass + " label-container", x + width / 2.0, y + height / 2.0,
                    max(width, height) / 2.0, style.fill ?? theme.surface, style.stroke ?? theme.border,
                    strokeWidth: style.strokeWidth ?? "1.5", sketch: style.sketch)
            case FlowNodeShape.Ellipse =>
                if (style.compact) {
                    xml.start("ellipse")
                    xml.attribute("class", nodeClass + " label-container")
                } else {
                    startFlowShape(xml, "ellipse", nodeClass, theme, style, outline: style.sketch.isNone())
                    xml.attribute("cx", cx)
                    xml.attribute("cy", cy)
                }
                xml.attribute("rx", svgRouteCoordinate(width / 2.0))
                xml.attribute("ry", svgRouteCoordinate(height / 2.0))
                if (style.compact) { appendFlowCompactShapePaint(xml, theme, style) }
                xml.end()
                if (let Some(sketch) <- style.sketch) {
                    let ellipse = sketch.ellipse(x + width / 2.0, y + height / 2.0, width, height, filled: false)
                    appendFlowRoughOutline(xml, ellipse, style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
                }
            case FlowNodeShape.Diamond | FlowNodeShape.Choice =>
                let points = [GraphPoint(x + width / 2.0, y), GraphPoint(x + width, y + height / 2.0),
                    GraphPoint(x + width / 2.0, y + height), GraphPoint(x, y + height / 2.0)]
                appendFlowPolygon(xml, nodeClass, theme, style, points)
            case FlowNodeShape.Hexagon =>
                let m = height / 4.0
                writePolygonNode(
                    xml,
                    prefix,
                    theme,
                    style,
                    [
                        AnchorPoint(x + m, y),
                        AnchorPoint(x + width - m, y),
                        AnchorPoint(x + width, y + height / 2.0),
                        AnchorPoint(x + width - m, y + height),
                        AnchorPoint(x + m, y + height),
                        AnchorPoint(x, y + height / 2.0)
                    ],
                    outlinePolygon: true
                )
            case FlowNodeShape.LeanRight | FlowNodeShape.LeanLeft | FlowNodeShape.Trapezoid |
                FlowNodeShape.InvTrapezoid =>
                let vertices = flowSlopedOutline(shape, width, height)
                let points = Array<AnchorPoint>(vertices.size, {
                    i => AnchorPoint(x + vertices[i].x, y + vertices[i].y)
                })
                writePolygonNode(xml, prefix, theme, style, points, outlinePolygon: true)
            case FlowNodeShape.Subroutine =>
                writeRectNode(xml, prefix, theme, style, x, y, width, height, 4.0)
                if (style.compact) {
                    let left = svgRouteCoordinate(x + 8.0)
                    let right = svgRouteCoordinate(x + width - 8.0)
                    let top = svgRouteCoordinate(y)
                    let bottom = svgRouteCoordinate(y + height)
                    appendFlowDetail(xml, "M${left},${top}V${bottom}M${right},${top}V${bottom}", theme.border,
                        css: compactFlowDetailCss(style))
                    return
                }
                let path = StringBuilder()
                path.append("M ")
                path.append(x + 10.0)
                path.append(" ")
                path.append(y)
                path.append(" L ")
                path.append(x + 10.0)
                path.append(" ")
                path.append(y + height)
                path.append(" M ")
                path.append(x + width - 10.0)
                path.append(" ")
                path.append(y)
                path.append(" L ")
                path.append(x + width - 10.0)
                path.append(" ")
                path.append(y + height)
                appendFlowPath(xml, prefix + "-node-divider", path.toString(),
                    None<String>, style.stroke ?? theme.border, "1")
            case FlowNodeShape.Cylinder =>
                writeCylinderNode(xml, prefix, theme, style, x, y, width, height, lined: false)
            case FlowNodeShape.Datastore => writeDatastoreNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.DoubleCircle => writeDoubleCircleNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.Text => ()
            case FlowNodeShape.Odd =>
                let notch = if (style.compact) { height / 4.0 } else { width * 0.18 }
                writePolygonNode(xml, prefix, theme, style,
                    [AnchorPoint(x, y), AnchorPoint(x + width, y), AnchorPoint(x + width, y + height),
                        AnchorPoint(x, y + height), AnchorPoint(x + notch, y + height / 2.0)], outlinePolygon: true)
            case FlowNodeShape.Card => writePolygonNode(
                xml,
                prefix,
                theme,
                style,
                [
                    AnchorPoint(x + 12.0, y),
                    AnchorPoint(x + width, y),
                    AnchorPoint(x + width, y + height),
                    AnchorPoint(x, y + height),
                    AnchorPoint(x, y + 12.0)
                ]
            )
            case FlowNodeShape.ShadedProcess => writeShadedProcessNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.SmallCircle => writeCircleNode(xml, prefix, theme, style, x, y, width, height, !style.compact,
                false)
            case FlowNodeShape.FramedCircle => writeCircleNode(xml, prefix, theme, style, x, y, width, height, false,
                true)
            case FlowNodeShape.FilledCircle => writeCircleNode(xml, prefix, theme, style, x, y, width, height, true,
                false)
            case FlowNodeShape.Fork => writeRectNode(xml, prefix, theme,
                FlowNodePaint(fill: Some(theme.line), stroke: Some(theme.line), sketch: style.sketch, neo: style.neo),
                    x, y, width, height, 0.0)
            case FlowNodeShape.Document => writeDocumentNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.MultiProcess => writeMultiProcessNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.DividedProcess => writeDividedProcessNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.Triangle => writePolygonNode(
                xml,
                prefix,
                theme,
                style,
                [
                    AnchorPoint(x, y + height),
                    AnchorPoint(x + width, y + height),
                    AnchorPoint(x + width / 2.0, y)
                ]
            )
            case FlowNodeShape.SlopedRectangle => writeSlopedRectangleNode(xml, prefix, theme, style, x, y, width,
                height)
            case FlowNodeShape.CrossedCircle => writeCrossedCircleNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.TaggedProcess => writeTaggedProcessNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.TaggedDocument => writeTaggedDocumentNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.Flag => writeWaveRectangleNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.Hourglass => writePolygonNode(
                xml,
                prefix,
                theme,
                style,
                [
                    AnchorPoint(x, y),
                    AnchorPoint(x + width, y),
                    AnchorPoint(x, y + height),
                    AnchorPoint(x + width, y + height)
                ]
            )
            case FlowNodeShape.NotchedPentagon => writePolygonNode(
                xml,
                prefix,
                theme,
                style,
                [
                    AnchorPoint(x + width * 0.1, y),
                    AnchorPoint(x + width * 0.9, y),
                    AnchorPoint(x + width, y + height * 0.2),
                    AnchorPoint(x + width, y + height),
                    AnchorPoint(x, y + height),
                    AnchorPoint(x, y + height * 0.2)
                ]
            )
            case FlowNodeShape.FlippedTriangle => writePolygonNode(
                xml,
                prefix,
                theme,
                style,
                [
                    AnchorPoint(x, y),
                    AnchorPoint(x + width, y),
                    AnchorPoint(x + width / 2.0, y + height)
                ]
            )
            case FlowNodeShape.Delay => writeDelayNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.CurvedTrapezoid => writeCurvedTrapezoidNode(xml, prefix, theme, style, x, y, width,
                height)
            case FlowNodeShape.WindowPane => writeWindowPaneNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.LinedCylinder =>
                writeCylinderNode(xml, prefix, theme, style, x, y, width, height, lined: true)
            case FlowNodeShape.HorizontalCylinder => writeHorizontalCylinderNode(xml, prefix, theme, style, x, y, width,
                height)
            case FlowNodeShape.MultiDocument => writeMultiDocumentNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.LinedDocument => writeLinedDocumentNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.Folder | FlowNodeShape.Bucket | FlowNodeShape.Console |
                FlowNodeShape.Browser | FlowNodeShape.Person =>
                appendFlowSpecialShape(xml, shape, nodeClass, theme, style, x, y, width, height)
            case FlowNodeShape.Bang =>
                let points = Array<GraphPoint>(28, {
                    i =>
                        let angle = 3.141592653589793 * Float64(i) / 14.0 - 3.141592653589793 / 2.0
                        let scale = if (i % 2 == 0) { 0.5 } else { 0.41 }
                        GraphPoint(cos(angle) * width * scale, sin(angle) * height * scale)
                })
                appendFlowPolygon(xml, nodeClass, theme, style, points)
            case FlowNodeShape.Cloud =>
                startFlowShape(xml, "path", nodeClass, theme, style, outline: style.sketch.isNone())
                xml.attribute("d", svgCssPath(mindmapCloudPath(width, height)))
                xml.end()
                if (let Some(rough) <- style.sketch) {
                    let shape = rough.polygon(mindmapCloudContour(width, height), filled: false)
                    appendFlowRoughOutline(xml, shape, style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
                }
            case FlowNodeShape.LightningBolt => writeLightningBoltNode(xml, prefix, theme, style, x, y, width, height)
            case FlowNodeShape.BowTieRectangle => writeBowTieRectangleNode(xml, prefix, theme, style, x, y, width,
                height)
            case FlowNodeShape.CurlyBraceLeft => writeCurlyBraceNode(xml, prefix, theme, style, x, y, width, height, left: true)
            case FlowNodeShape.CurlyBraceRight => writeCurlyBraceNode(xml, prefix, theme, style, x, y, width, height, left: false)
            case FlowNodeShape.CurlyBraces =>
                writeCurlyBraceNode(xml, prefix, theme, style, x, y, width * 0.28, height, left: true)
                writeCurlyBraceNode(xml, prefix, theme, style, x + width * 0.72, y, width * 0.28, height, left: false)
            case FlowNodeShape.Anchor =>
                appendFlowCircle(xml, nodeClass + " label-container anchor", x + width / 2.0, y + height / 2.0, 1.0,
                    style.fill ?? "#000", style.stroke ?? "none", strokeWidth: style.strokeWidth ?? "1.5")
            case FlowNodeShape.State =>
                appendFlowRectangle(xml, nodeClass, theme, style, x, y, width, height, if (style.neo) { 3.0 } else { 5.0 })
            case FlowNodeShape.Note =>
                let paint = FlowNodePaint(fill: style.fill ?? theme.surfaceAlt, stroke: style.stroke,
                    color: style.color, strokeWidth: style.strokeWidth, sketch: style.sketch, neo: style.neo,
                    compact: style.compact, shapeCss: style.shapeCss)
                appendFlowRectangle(xml, nodeClass, theme, paint, x, y, width, height, 0.0, defaultFill: theme.surfaceAlt)
            case FlowNodeShape.Composite =>
                appendFlowRectangle(xml, nodeClass + " label-container composite", theme, style, x, y, width, height, 0.0)
            case FlowNodeShape.Rounded => appendFlowRectangle(xml, nodeClass, theme, style, x, y, width, height,
                if (style.compact) { min(12.0, height / 2.0) } else { 10.0 }, fixedRadius: true)
            case FlowNodeShape.Stadium =>
                appendFlowRectangle(xml, nodeClass, theme, style, x, y, width, height, height / 2.0, fixedRadius: true)
            case _ => appendFlowRectangle(xml, nodeClass, theme, style, x, y, width, height,
                if (style.neo) { 6.0 } else { 4.0 })
        }
    }

    private func shapeUsesLabel(shape: FlowNodeShape): Bool {
        match (shape) {
            case FlowNodeShape.SmallCircle | FlowNodeShape.FramedCircle | FlowNodeShape.FilledCircle
                | FlowNodeShape.Fork | FlowNodeShape.CrossedCircle | FlowNodeShape.Hourglass
                | FlowNodeShape.LightningBolt | FlowNodeShape.Anchor => return false
            case _ => return true
        }
    }

    private func markerAdjustedPoints(edge: LayoutEdge, markerStart: FlowEdgeMarker, markerEnd: FlowEdgeMarker): Array<AnchorPoint> {
        let base = if (edge.points.isEmpty()) {
            [AnchorPoint(edge.x1, edge.y1), AnchorPoint(edge.x2, edge.y2)]
        } else {
            edge.points
        }
        let points = Array<AnchorPoint>(base.size, {i => AnchorPoint(base[i].x, base[i].y)})
        if (points.size < 2) {
            return points
        }
        let startOffset = markerOffset(markerStart)
        if (startOffset > 0.0) {
            points[0] = movePointToward(points[0], points[1], startOffset)
        }
        let endOffset = markerOffset(markerEnd)
        if (endOffset > 0.0) {
            let last = points.size - 1
            points[last] = movePointToward(points[last], points[last - 1], endOffset)
        }
        return points
    }

    private func movePointToward(point: AnchorPoint, toward: AnchorPoint, distance: Float64): AnchorPoint {
        let dx = toward.x - point.x
        let dy = toward.y - point.y
        let length = sqrt(dx * dx + dy * dy)
        if (length <= 0.000001) {
            return point
        }
        return AnchorPoint(point.x + dx / length * distance, point.y + dy / length * distance)
    }

    private func resolveFlowClusterPaint(diagram: FlowchartDiagram, id: String, group: ?FlowSubgraph,
        resolver: MermaidStyleResolver, rootStyle: MermaidComputedStyle, layer: MermaidStyleElement, rounded!: Bool = true):
        (String, ?String, ?String, ?String) {
        let baseCss = if (rounded) { svgThemeRoundedStyle } else { "" }
        let classes = group.map({value => value.facts.classes}) ??
            (diagram.nodeClasses.get(id) ?? "").split(" ", removeEmpty: true)
        let declarations = ArrayList<String>()
        for (name in classes) {
            for (entry in diagram.classDeclarations(name)) { declarations.add(entry) }
        }
        for (entry in diagram.nodeDeclarations(id)) { declarations.add(entry) }
        if (declarations.isEmpty()) { return (baseCss, None<String>, None<String>, None<String>) }
        let authored = String.join(declarations.toArray(), delimiter: ";")
        let attrs = HashMap<String, String>()
        attrs["data-id"] = id
        let facet = MermaidStyleElement("g", classes: ["cluster"].concat(classes), attributes: attrs, parent: layer)
        let paint = resolver.resolve(facet, inherited: rootStyle, inlineStyle: authored)
        let css = StringBuilder(baseCss)
        let seen = HashSet<String>()
        var fill = None<String>
        var color = None<String>
        for ((property, _) in stateSvgAuthoredDeclarations(authored)) {
            let name = if (property == "background") { "fill" } else { property }
            if (!seen.contains(name)) {
                seen.add(name)
                if (name == "color") {
                    color = paint.readProperty(name)
                } else if (["fill", "fill-opacity", "opacity", "stroke", "stroke-width", "stroke-opacity",
                    "stroke-dasharray", "stroke-dashoffset", "stroke-linejoin", "stroke-linecap", "rx", "ry"].contains(name) &&
                    let Some(value) <- paint.readProperty(name)) {
                    if (css.size > 0) { css.append(";") }
                    css.append("${name}:${value}")
                    if (name == "fill") { fill = Some(value) }
                }
            }
        }
        if (css.toString() != baseCss) { css.append(";") }
        let opacity = (paint.length("opacity", percentBase: 1.0) ?? 1.0) *
            (paint.length("fill-opacity", percentBase: 1.0) ?? 1.0)
        let ink = if (color.isNone() && opacity >= 0.5) {
            fill.flatMap({value => mermaidContrastInk(value, true, paint.properties)})
        } else { None<String> }
        return (css.toString(), fill, color, ink)
    }

    private func writeFlowLane(xml: XmlWriter, cluster: LayoutCluster, header: Float64, horizontal: Bool,
        theme: ThemePaints, paint: (String, ?String, ?String, ?String), classes:Array<String>): Unit {
        let (css, _, color, ink) = paint
        xml.start("g")
        xml.attribute("class", "cluster lane" + (if(classes.isEmpty()){""}else{" "+String.join(classes,delimiter:" ")}))
        xml.identifier("data-id", cluster.id)
        let rect = {width: Float64, height: Float64, fill: String, style: String =>
            xml.start("rect")
            xml.attribute("x", svgRouteCoordinate(cluster.x))
            xml.attribute("y", svgRouteCoordinate(cluster.y))
            xml.attribute("width", svgRouteCoordinate(width))
            xml.attribute("height", svgRouteCoordinate(height))
            xml.attribute("fill", fill)
            xml.attribute("stroke", theme.border)
            if (!style.isEmpty()) { xml.attribute("style", style) }
            xml.end()
        }
        rect(cluster.width, cluster.height, "none", "")
        rect(if (horizontal) { header } else { cluster.width },
            if (horizontal) { cluster.height } else { header }, theme.surfaceAlt, css)
        if (let Some(label) <- cluster.label && !label.parsed.plainText().isEmpty()) {
            let x = cluster.x + (if (horizontal) { header } else { cluster.width }) / 2.0
            let y = cluster.y + (if (horizontal) { cluster.height } else { header }) / 2.0
            if (horizontal) {
                xml.start("g")
                xml.attribute("transform", "rotate(-90 " + svgRouteCoordinate(x) + " " + svgRouteCoordinate(y) + ")")
            }
            appendCssLabel(xml, label, "cluster-label", x, y-label.height/2.0, fill: color ?? ink ?? theme.muted, centeredBaseline: true)
            if (horizontal) { xml.end() }
        }
        xml.end()
    }

    private func writeCompactFlowCluster(xml: XmlWriter, overlay: XmlWriter, diagram: FlowchartDiagram, cluster: LayoutCluster,
        groups: HashMap<String, FlowSubgraph>, font: MermaidFontStyle, rootFont: MermaidFontStyle, theme: ThemePaints, htmlLabels: Bool,
        crossings: HashMap<Int64, ArrayList<Float64>>, paint: (String, ?String, ?String, ?String)): Unit {
        let (css, fill, color, ink) = paint
        xml.start("g")
        xml.attribute("class", "cluster")
        xml.identifier("data-id", cluster.id)
        xml.start("rect")
        xml.attribute("x", svgRouteCoordinate(cluster.x))
        xml.attribute("y", svgRouteCoordinate(cluster.y))
        xml.attribute("width", svgRouteCoordinate(cluster.width))
        xml.attribute("height", svgRouteCoordinate(cluster.height))
        xml.attribute("fill", theme.surfaceAlt)
        if (fill.isNone()) { xml.attribute("fill-opacity", "0.5") }
        xml.attribute("stroke", theme.border)
        xml.attribute("style", css)
        xml.end()
        let group = groups.get(cluster.id)
        let title = group.flatMap({value => value.facts.titleText}) ??
            diagram.source[cluster.title.start..cluster.title.end]
        let markdown = group.map({value =>
            if (let FlowLabelKind.Markdown <- value.facts.labelKind) { true } else { false }
        }) ?? false
        let measured = cluster.label.map({label => svgMeasuredLabelGeometry(label, (cluster.labelFont ?? font).size)})
        let box = GraphNodeBox(cluster.x, cluster.y, cluster.width, cluster.height)
        let titleWidth = measured.map({label => label.width}) ?? 0.0
        let titleX = svgGroupTitleX(box, titleWidth, crossings)
        let struck = svgGroupTitleCrossed(box, titleWidth, titleX, crossings)
        let titleWriter = if (struck) { overlay } else { xml }
        if (struck && let Some(label) <- measured) {
            var depth: Int64 = 1
            var parent = cluster.parentId
            var backing = 50.0
            while (depth < 8 && let Some(id) <- parent) {
                depth++
                backing += (100.0 - backing) / 2.0
                parent = groups.get(id).flatMap({group => group.parentId})
            }
            let halo = "color-mix(in srgb," + theme.surfaceAlt + " " + svgRouteCoordinate(backing) + "%," +
                theme.background + ")"
            titleWriter.start("g")
            titleWriter.attribute("class", "cluster-struck-title")
            titleWriter.identifier("data-id", cluster.id)
            appendCssLabel(titleWriter, label, "", titleX, cluster.y + cluster.titleTop, fill: "none",
                stroke: halo, strokeAfterFill: true, outlineWidth: "5", outlineJoin: "round", centeredBaseline: true)
        }
        appendFlowText(titleWriter, title, "cluster-label", titleX, cluster.y + cluster.titleTop, font,
            if (struck) { color ?? theme.muted } else { color ?? ink ?? theme.muted }, MermaidLabelRole.Title, markdown,
            None<Float64>, html: htmlLabels, measured: measured, authoredFont: cluster.labelFont,
            centeredBaseline: true, inheritedFont: rootFont)
        if (struck) { titleWriter.end() }
        xml.end()
    }

    private func writeCollapsedGroup(xml: XmlWriter, cluster: LayoutCluster, diagram: FlowchartDiagram,
        options: MermaidRenderOptions, font: MermaidFontStyle, theme: ThemePaints, html: Bool): Unit {
        xml.start("g")
        xml.attribute("class", "node collapsed-group")
        xml.identifier("id", options.idPrefix + "-" + cluster.id)
        xml.identifier("data-id", cluster.id)
        xml.attribute("transform", "translate(" + svgRouteCoordinate(cluster.x) + ", " + svgRouteCoordinate(cluster.y) + ")")
        for ((x, y, width, height) in [(6.0, 8.0, cluster.width - 12.0, cluster.height - 8.0),
            (0.0, 0.0, cluster.width, cluster.height - 4.0)]) {
            xml.start("rect")
            xml.attribute("x", svgRouteCoordinate(x))
            xml.attribute("y", svgRouteCoordinate(y))
            xml.attribute("width", svgRouteCoordinate(width))
            xml.attribute("height", svgRouteCoordinate(height))
            xml.attribute("rx", "4")
            xml.attribute("fill", theme.surface)
            xml.attribute("stroke", theme.border)
            xml.end()
        }
        appendFlowText(xml, diagram.source[cluster.title.start..cluster.title.end], "cluster-label",
            cluster.width / 2.0, cluster.height / 2.0 - 2.0, font, theme.foreground, MermaidLabelRole.Title,
            false, None<Float64>, centered: true, html: html, measured: cluster.label, authoredFont: cluster.labelFont, centeredBaseline: options.cssVariables)
        xml.end()
    }

    private func writeCompactCollapsedGroup(xml: XmlWriter, cluster: LayoutCluster, group: ?FlowSubgraph,
        diagram: FlowchartDiagram, font: MermaidFontStyle, rootFont: MermaidFontStyle, theme: ThemePaints,
        style: FlowNodePaint, classes: String, html: Bool): Unit {
        let halfWidth = cluster.width / 2.0
        let halfHeight = cluster.height / 2.0
        let x = svgRouteCoordinate(cluster.x + halfWidth)
        let y = svgRouteCoordinate(cluster.y + halfHeight)
        xml.start("g")
        xml.identifier("class", classes)
        xml.identifier("data-id", cluster.id)
        xml.attribute("transform", "translate(" + x + "," + y + ")")
        for ((left, top, width, height) in [(6.0 - halfWidth, 8.0 - halfHeight,
            cluster.width - 12.0, cluster.height - 8.0),
            (-halfWidth, -halfHeight, cluster.width, cluster.height - 4.0)]) {
            xml.start("rect")
            xml.attribute("x", svgRouteCoordinate(left))
            xml.attribute("y", svgRouteCoordinate(top))
            xml.attribute("width", svgRouteCoordinate(width))
            xml.attribute("height", svgRouteCoordinate(height))
            appendFlowCompactShapePaint(xml, theme, style, radiusStyle: svgThemeRoundedStyle)
            xml.end()
        }
        let title = group.flatMap({value => value.facts.titleText}) ?? diagram.source[cluster.title.start..cluster.title.end]
        let markdown = group.map({value =>
            if (let FlowLabelKind.Markdown <- value.facts.labelKind) { true } else { false }
        }) ?? false
        appendFlowText(xml, title, "cluster-label", 0.0, -2.0, font, style.ink ?? theme.foreground,
            MermaidLabelRole.Title, markdown, None<Float64>, centered: true, html: html, measured: cluster.label,
            authoredFont: cluster.labelFont, centeredBaseline: true, inheritedFont: Some(rootFont),
            paintCss: style.labelCss)
        xml.end()
    }

    private func flowInlineMarker(marker: FlowEdgeMarker): String {
        return match (marker) {
            case FlowEdgeMarker.Point => "point"
            case FlowEdgeMarker.Circle => "circle"
            case FlowEdgeMarker.Cross => "cross"
            case _ => ""
        }
    }

    private func markerOffset(marker: FlowEdgeMarker): Float64 {
        match (marker) {
            case FlowEdgeMarker.Point => return 4.0
            case FlowEdgeMarker.Circle => return 8.0
            case FlowEdgeMarker.Cross => return 4.0
            case _ => return 0.0
        }
    }

    private func writeMarkers(xml: XmlWriter, diagram: FlowchartDiagram, layout: FlowchartLayoutResult,
        options: MermaidRenderOptions,
        paints: Array<FlowEdgePaint>, defaultStroke: String): HashMap<String, String> {
        let common = HashMap<String, FlowEdgeMarker>()
        let ids = HashMap<String, String>()
        let colored = ArrayList<FlowMarkerDefinition>()
        let prefix = options.idPrefix + "_flowchart-v2-"
        for (i in 0..layout.edges.size) {
            let route = layout.edges[i]
            let index = if (route.sourceIndex >= 0) { route.sourceIndex } else { i }
            let edge = diagram.edges[index]
            if (let FlowEdgeStyle.Invisible <- edge.style) { continue }
            let stroke = paints[index].stroke
            for ((attr, marker) in [("marker-start", edge.markerStart), ("marker-end", edge.markerEnd)]) {
                let suffix = markerIdSuffix(attr, marker)
                if (suffix.isEmpty() || ids.contains(suffix + ":" + stroke)) { continue }
                let key = suffix + ":" + stroke
                if (stroke == defaultStroke) {
                    common[suffix] = marker
                    ids[key] = prefix + suffix
                } else {
                    let id = prefix + suffix + "-" + colored.size.toString()
                    ids[key] = id
                    colored.add(FlowMarkerDefinition(id, marker, attr == "marker-end", stroke))
                }
            }
        }
        if (ids.isEmpty()) { return ids }
        xml.start("defs")
        for (suffix in ["pointEnd", "pointStart", "circleEnd", "circleStart", "crossEnd", "crossStart"]) {
            if (let Some(kind) <- common.get(suffix)) {
                appendFlowMarker(xml, prefix + suffix, kind, suffix.endsWith("End"), defaultStroke)
            }
        }
        for (marker in colored) {
            appendFlowMarker(xml, marker.id, marker.marker, marker.end, marker.color)
        }
        xml.end()
        return ids
    }

    private func appendFlowMarker(xml: XmlWriter, id: String, marker: FlowEdgeMarker, end: Bool, color: String): Unit {
        let sign = if (end) { 1.0 } else { -1.0 }
        xml.start("marker")
        xml.identifier("id", id)
        xml.attribute("class", "marker flowchart-v2")
        xml.attribute("viewBox", "-8 -6 16 12")
        xml.attribute("refX", "0")
        xml.attribute("refY", "0")
        xml.attribute("markerUnits", "userSpaceOnUse")
        xml.attribute("markerWidth", "16")
        xml.attribute("markerHeight", "12")
        xml.attribute("orient", "auto")
        match (marker) {
            case FlowEdgeMarker.Point =>
                let tip = svgRouteCoordinate(sign * 4.0)
                let back = svgRouteCoordinate(-sign * 4.0)
                xml.start("path")
                xml.attribute("d", "M${tip},0L${back},-3.36L${back},3.36Z")
                xml.attribute("fill", color)
                xml.attribute("stroke", "none")
                xml.end()
            case FlowEdgeMarker.Circle =>
                xml.start("circle")
                xml.attribute("cx", svgRouteCoordinate(sign * 4.0))
                xml.attribute("cy", "0")
                xml.attribute("r", "3.5")
                xml.attribute("fill", color)
                xml.attribute("stroke", "none")
                xml.end()
            case FlowEdgeMarker.Cross =>
                xml.start("path")
                xml.attribute("d", "M-3.5,-3.5L3.5,3.5M-3.5,3.5L3.5,-3.5")
                xml.attribute("fill", "none")
                xml.attribute("stroke", color)
                xml.attribute("stroke-width", "1.5")
                xml.end()
            case _ => ()
        }
        xml.end()
    }

    private func writeMarkerRef(out: XmlWriter, attr: String, options: MermaidRenderOptions,
        marker: FlowEdgeMarker, stroke: String, ids: HashMap<String, String>): Unit {
        let suffix = markerIdSuffix(attr, marker)
        if (let Some(id) <- ids.get(suffix + ":" + stroke)) {
            out.attribute(attr, mermaidSvgMarkerReference(id, options, DiagramKind.Flowchart))
        }
    }

    private func markerIdSuffix(attr: String, marker: FlowEdgeMarker): String {
        let end = attr == "marker-end"
        match (marker) {
            case FlowEdgeMarker.Point => return if (end) {
                "pointEnd"
            } else {
                "pointStart"
            }
            case FlowEdgeMarker.Circle => return if (end) {
                "circleEnd"
            } else {
                "circleStart"
            }
            case FlowEdgeMarker.Cross => return if (end) {
                "crossEnd"
            } else {
                "crossStart"
            }
            case _ => return ""
        }
    }

    private func appendCompactFlowAsset(xml: XmlWriter, node: FlowNode, theme: ThemePaints, style: FlowNodePaint,
        height: Float64, labelHeight: Float64): Float64 {
        let image = node.facts.image
        let fallback = if (image.isSome()) { 80.0 } else { 48.0 }
        let assetHeight = flowchartAssetDimension(node.facts.assetHeight, fallback)
        let above = node.facts.position == Some("t")
        let top = if (labelHeight <= 0.0) { -assetHeight / 2.0 } else if (above) {
            height / 2.0 - assetHeight
        } else { -height / 2.0 }
        if (let Some(src) <- image) {
            if (let Some(href) <- mermaidSafeHref(src) && !href.isEmpty() && !href.toAsciiLower().startsWith("mailto:")) {
                let width = flowchartAssetDimension(node.facts.assetWidth, fallback)
                xml.start("image")
                xml.attribute("href", href)
                xml.attribute("x", svgRouteCoordinate(-width / 2.0))
                xml.attribute("y", svgRouteCoordinate(top))
                xml.attribute("width", svgRouteCoordinate(width))
                xml.attribute("height", svgRouteCoordinate(assetHeight))
                xml.attribute("preserveAspectRatio", if (node.facts.constraint == Some("on")) { "xMidYMid meet" } else { "none" })
                xml.end()
            }
        } else if (let Some(icon) <- node.facts.icon) {
            let form = node.facts.form ?? ""
            if (form == "circle") {
                xml.start("circle")
                xml.attribute("cy", svgRouteCoordinate(top + assetHeight / 2.0))
                xml.attribute("r", svgRouteCoordinate(assetHeight / 2.0))
                appendFlowCompactShapePaint(xml, theme, style)
                xml.end()
            } else if (form == "square" || form == "rounded") {
                xml.start("rect")
                xml.attribute("x", svgRouteCoordinate(-assetHeight / 2.0))
                xml.attribute("y", svgRouteCoordinate(top))
                xml.attribute("width", svgRouteCoordinate(assetHeight))
                xml.attribute("height", svgRouteCoordinate(assetHeight))
                xml.attribute("rx", if (form == "rounded") { "8" } else { "0" })
                appendFlowCompactShapePaint(xml, theme, style)
                xml.end()
            }
            let glyph = assetHeight * 0.6
            xml.start("svg")
            xml.attribute("class", "flowchart-icon")
            xml.identifier("data-icon", icon)
            xml.attribute("x", svgRouteCoordinate(-glyph / 2.0))
            xml.attribute("y", svgRouteCoordinate(top + (assetHeight - glyph) / 2.0))
            xml.attribute("width", svgRouteCoordinate(glyph))
            xml.attribute("height", svgRouteCoordinate(glyph))
            xml.attribute("viewBox", "0 0 24 24")
            xml.attribute("fill", "none")
            xml.attribute("stroke", "currentColor")
            xml.attribute("stroke-width", "2")
            xml.attribute("stroke-linecap", "round")
            xml.attribute("stroke-linejoin", "round")
            xml.finishStart()
            xml.end()
        }
        return if (labelHeight <= 0.0) { 0.0 } else if (above) { -assetHeight / 2.0 } else { assetHeight / 2.0 }
    }

    private func writeCompactSpecialNode(xml: XmlWriter, classes: String, theme: ThemePaints, style: FlowNodePaint,
        shape: FlowNodeShape, width: Float64, height: Float64): Bool {
        let w = width / 2.0
        let h = height / 2.0
        let n = {value: Float64 => svgRouteCoordinate(value)}
        let p = {x: Float64, y: Float64 => n(x) + "," + n(y)}
        let detail = {path: String => appendFlowDetail(xml, path, theme.border, css: compactFlowDetailCss(style))}
        let contour = {path: String => appendCompactFlowOutline(xml, classes, path, theme, style)}
        let rect = {radius: Float64 => appendFlowRectangle(xml, classes, theme, style, -w, -h, width, height, radius)}
        match (shape) {
            case FlowNodeShape.Text => appendCompactFlowBareRect(xml, classes, width, height, "none")
            case FlowNodeShape.Card =>
                appendFlowPolygon(xml, classes, theme, style,
                    [GraphPoint(-w + 10.0, -h), GraphPoint(w, -h), GraphPoint(w, h), GraphPoint(-w, h), GraphPoint(-w, -h + 10.0)])
            case FlowNodeShape.NotchedPentagon =>
                appendFlowPolygon(xml, classes, theme, style, [GraphPoint(-w + 10.0, -h), GraphPoint(w - 10.0, -h),
                    GraphPoint(w, -h + 10.0), GraphPoint(w, h), GraphPoint(-w, h), GraphPoint(-w, -h + 10.0)])
            case FlowNodeShape.SlopedRectangle =>
                appendFlowPolygon(xml, classes, theme, style,
                    [GraphPoint(-w, -h + 10.0), GraphPoint(w, -h), GraphPoint(w, h), GraphPoint(-w, h)])
            case FlowNodeShape.Triangle =>
                appendFlowPolygon(xml, classes, theme, style, [GraphPoint(0.0, -h), GraphPoint(w, h), GraphPoint(-w, h)])
            case FlowNodeShape.FlippedTriangle =>
                appendFlowPolygon(xml, classes, theme, style, [GraphPoint(-w, -h), GraphPoint(w, -h), GraphPoint(0.0, h)])
            case FlowNodeShape.Hourglass =>
                appendFlowPolygon(xml, classes, theme, style, [GraphPoint(-w, -h), GraphPoint(w, -h), GraphPoint(-w, h), GraphPoint(w, h)])
            case FlowNodeShape.LightningBolt =>
                appendFlowPolygon(xml, classes, theme, style, [GraphPoint(width * 0.15, -h), GraphPoint(-w, height * 0.08),
                    GraphPoint(-width * 0.05, height * 0.08), GraphPoint(-width * 0.15, h),
                    GraphPoint(w, -height * 0.08), GraphPoint(width * 0.05, -height * 0.08)])
            case FlowNodeShape.Fork =>
                appendFlowRectangle(xml, classes, theme, style, -w, -h, width, height, 2.0, defaultFill: theme.line)
            case FlowNodeShape.CrossedCircle =>
                appendFlowCompactCircle(xml, classes, w, theme, style)
                let k = w * sqrt(0.5)
                detail("M${p(-k, -k)}L${p(k, k)}M${p(k, -k)}L${p(-k, k)}")
            case FlowNodeShape.ShadedProcess | FlowNodeShape.DividedProcess | FlowNodeShape.WindowPane =>
                rect(4.0)
                let vertical = "M${p(-w + 8.0, -h)}V${n(h)}"
                let horizontal = "M${p(-w, -h + 8.0)}H${n(w)}"
                detail(match (shape) {
                    case FlowNodeShape.ShadedProcess => vertical
                    case FlowNodeShape.DividedProcess => horizontal
                    case _ => vertical + horizontal
                })
            case FlowNodeShape.MultiProcess =>
                for (i in 0..3) {
                    let offset = Float64(i) * 4.0
                    appendFlowRectangle(xml, classes, theme, style, -w + 8.0 - offset, -h + offset,
                        width - 8.0, height - 8.0, 4.0)
                }
            case FlowNodeShape.Datastore =>
                appendCompactFlowBareRect(xml, classes, width, height, theme.surface, css: style.shapeCss)
                detail("M${p(-w, -h)}H${n(w)}M${p(-w, h)}H${n(w)}")
            case FlowNodeShape.TaggedProcess =>
                rect(4.0)
                detail("M${p(w - 12.0, h)}L${p(w, h - 12.0)}")
            case FlowNodeShape.Document | FlowNodeShape.TaggedDocument | FlowNodeShape.LinedDocument =>
                contour(compactFlowWave(width, height))
                if (let FlowNodeShape.TaggedDocument <- shape) {
                    detail("M${p(w - 12.0, h - 14.0)}L${p(w, h - 26.0)}")
                } else if (let FlowNodeShape.LinedDocument <- shape) {
                    detail("M${p(-w + 8.0, -h)}V${n(h - 6.0)}")
                }
            case FlowNodeShape.MultiDocument =>
                for (i in 0..3) {
                    let offset = (1 - i) * 4
                    xml.start("g")
                    xml.attribute("transform", "translate(${offset},${-offset})")
                    contour(compactFlowWave(width - 8.0, height - 8.0))
                    xml.end()
                }
            case FlowNodeShape.Flag =>
                let y = h - 8.0
                let q = w / 2.0
                contour("M${p(-w, -y)}q${n(q)},-10 ${n(w)},0t${n(w)},0V${n(y)}q${n(-q)},10 ${n(-w)},0t${n(-w)},0Z")
            case FlowNodeShape.Delay =>
                let arc = p(h, h)
                contour("M${p(-w, -h)}H${n(w - h)}A${arc} 0 0 1 ${p(w - h, h)}H${n(-w)}Z")
            case FlowNodeShape.HorizontalCylinder =>
                let cap = min(12.0, height / 4.0)
                let l = -w + cap
                let r = w - cap
                let arc = p(cap, h)
                contour("M${p(l, -h)}H${n(r)}A${arc} 0 0 1 ${p(r, h)}H${n(l)}A${arc} 0 0 1 ${p(l, -h)}Z")
                detail("M${p(r, -h)}A${arc} 0 0 0 ${p(r, h)}")
            case FlowNodeShape.CurvedTrapezoid =>
                let cap = height * 0.3
                contour("M${p(-w + cap, -h)}H${n(w - cap)}A${p(cap, h)} 0 0 1 ${p(w - cap, h)}H${n(-w + cap)}L${p(-w, 0.0)}Z")
            case FlowNodeShape.BowTieRectangle =>
                let cap = height * 0.2
                let arc = p(cap, h)
                contour("M${p(-w + cap, -h)}H${n(w)}A${arc} 0 0 0 ${p(w, h)}H${n(-w + cap)}A${arc} 0 0 1 ${p(-w + cap, -h)}Z")
            case FlowNodeShape.CurlyBraceLeft | FlowNodeShape.CurlyBraceRight | FlowNodeShape.CurlyBraces =>
                appendCompactFlowBareRect(xml, classes, width, height, "none")
                let brace = {at: Float64, k: Float64 =>
                    detail("M${p(at, -h)}q${n(k)},0 ${n(k)},6V-6q0,6 ${n(k)},6q${n(-k)},0 ${n(-k)},6V${n(h - 6.0)}q0,6 ${n(-k)},6")
                }
                match (shape) {
                    case FlowNodeShape.CurlyBraceLeft => brace(-w + 12.0, -6.0)
                    case FlowNodeShape.CurlyBraceRight => brace(w - 12.0, 6.0)
                    case _ =>
                        brace(-w + 12.0, -6.0)
                        brace(w - 12.0, 6.0)
                }
            case FlowNodeShape.Folder =>
                let tab = min(width * 0.4, 48.0)
                contour("M${p(-w, -h)}H${n(-w + tab)}L${p(-w + tab + 8.0, -h + 8.0)}H${n(w)}V${n(h)}H${n(-w)}Z")
            case FlowNodeShape.Bucket =>
                let bottom = w - height / 6.0
                contour("M${p(-w, -h + 5.0)}A${p(w, 5.0)} 0 0 1 ${p(w, -h + 5.0)}L${p(bottom, h - 5.0)}A${p(bottom, 5.0)} 0 0 1 ${p(-bottom, h - 5.0)}Z")
                detail("M${p(-w, -h + 5.0)}A${p(w, 5.0)} 0 0 0 ${p(w, -h + 5.0)}")
            case FlowNodeShape.Cloud =>
                let radius = h * 0.55
                contour("M${p(-w + radius, h)}A${p(radius, radius)} 0 0 1 ${p(-w + radius * 0.6, -h * 0.1)}" +
                    "A${p(w * 0.42, h * 0.7)} 0 0 1 ${p(-w * 0.1, -h * 0.72)}" +
                    "A${p(w * 0.4, h * 0.62)} 0 0 1 ${p(w * 0.62, -h * 0.42)}" +
                    "A${p(radius * 1.05, radius * 1.05)} 0 0 1 ${p(w - radius, h)}Z")
            case FlowNodeShape.Bang =>
                let points = Array<GraphPoint>(28, {i =>
                    let angle = 3.141592653589793 * Float64(i) / 14.0 - 1.5707963267948966
                    let factor = if (i % 2 == 0) { 1.0 } else { 0.82 }
                    GraphPoint(cos(angle) * w * factor, sin(angle) * h * factor)
                })
                appendFlowPolygon(xml, classes, theme, style, points)
            case FlowNodeShape.Person =>
                appendFlowRectangle(xml, classes, theme, style, -w, -h + 26.0, width, height - 26.0, 12.0)
                xml.start("circle")
                xml.attribute("cy", n(-h + 14.0))
                xml.attribute("r", "13")
                appendFlowCompactShapePaint(xml, theme, style)
                xml.end()
            case FlowNodeShape.Console | FlowNodeShape.Browser =>
                rect(4.0)
                let line = "M${p(-w, -h + 12.0)}H${n(w)}"
                if (let FlowNodeShape.Console <- shape) {
                    detail(line + "M${p(-w + 7.0, -h + 4.0)}l3,2.5l-3,2.5M${p(-w + 13.0, -h + 9.0)}h4")
                } else {
                    detail(line)
                    for (i in 0..3) {
                        xml.start("circle")
                        xml.attribute("cx", n(-w + 8.0 + Float64(i) * 7.0))
                        xml.attribute("cy", n(-h + 6.0))
                        xml.attribute("r", "1.5")
                        xml.attribute("fill", "none")
                        xml.attribute("stroke", theme.border)
                        let css = compactFlowDetailCss(style)
                        if (!css.isEmpty()) { xml.attribute("style", css) }
                        xml.end()
                    }
                }
            case _ => return false
        }
        return true
    }

    private func appendCompactFlowOutline(xml: XmlWriter, classes: String, d: String,
        theme: ThemePaints, style: FlowNodePaint): Unit {
        xml.start("path")
        xml.identifier("class", classes + " label-container")
        xml.attribute("d", d)
        appendFlowCompactShapePaint(xml, theme, style)
        xml.end()
    }

    private func appendCompactFlowBareRect(xml: XmlWriter, classes: String, width: Float64, height: Float64, fill: String,
        css!: String = ""): Unit {
        xml.start("rect")
        xml.identifier("class", classes + " label-container")
        xml.attribute("x", svgRouteCoordinate(-width / 2.0))
        xml.attribute("y", svgRouteCoordinate(-height / 2.0))
        xml.attribute("width", svgRouteCoordinate(width))
        xml.attribute("height", svgRouteCoordinate(height))
        xml.attribute("fill", fill)
        xml.attribute("stroke", "none")
        if (!css.isEmpty()) { xml.attribute("style", css) }
        xml.end()
    }

    private func compactFlowWave(width: Float64, height: Float64): String {
        let x = svgRouteCoordinate(width / 2.0)
        let top = svgRouteCoordinate(-height / 2.0)
        let base = svgRouteCoordinate(height / 2.0 - 10.0)
        let quarter = svgRouteCoordinate(-width / 4.0)
        return "M-${x},${top}H${x}V${base}q${quarter},-12 -${x},0t-${x},0Z"
    }

    private func flowLabelOffset(shape: FlowNodeShape, width: Float64, height: Float64, labelHeight: Float64, compact: Bool): Float64 {
        match (shape) {
            case FlowNodeShape.Cylinder => if (compact) { flowchartCylinderCap(width) / 2.0 } else { 0.0 }
            case FlowNodeShape.LinedCylinder => if (compact) { flowchartCylinderCap(width) / 2.0 + 4.0 } else { 0.0 }
            case FlowNodeShape.Folder => 4.0
            case FlowNodeShape.Bucket => 3.0
            case FlowNodeShape.Console | FlowNodeShape.Browser => 6.0
            case FlowNodeShape.Person => 13.0
            case FlowNodeShape.Document | FlowNodeShape.TaggedDocument | FlowNodeShape.LinedDocument =>
                if (compact) { -5.0 } else { 0.0 }
            case FlowNodeShape.MultiDocument => if (compact) { -1.0 } else { 0.0 }
            case FlowNodeShape.SlopedRectangle => if (compact) { 5.0 } else { 0.0 }
            case FlowNodeShape.DividedProcess | FlowNodeShape.WindowPane | FlowNodeShape.MultiProcess =>
                if (compact) { 4.0 } else { 0.0 }
            case FlowNodeShape.Triangle => if (compact) { height / 2.0 - 10.0 - labelHeight / 2.0 } else { 0.0 }
            case FlowNodeShape.FlippedTriangle => if (compact) { 10.0 + labelHeight / 2.0 - height / 2.0 } else { 0.0 }
            case _ => 0.0
        }
    }

    private func appendFlowSpecialShape(xml: XmlWriter, shape: FlowNodeShape, classes: String, theme: ThemePaints,
        style: FlowNodePaint, x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let pos = {dx: Float64, dy: Float64 => svgRouteCoordinate(x + dx) + "," + svgRouteCoordinate(y + dy)}
        let right = svgRouteCoordinate(x + width)
        let outline = style.stroke ?? theme.border
        match (shape) {
            case FlowNodeShape.Folder =>
                let tab = min(width * 0.4, 48.0)
                let path = MermaidCurvePath()
                path.move(GraphPoint(x, y))
                path.line(GraphPoint(x + tab, y))
                path.line(GraphPoint(x + tab + 8.0, y + 8.0))
                path.line(GraphPoint(x + width, y + 8.0))
                path.line(GraphPoint(x + width, y + height))
                path.line(GraphPoint(x, y + height))
                path.commands.add(MermaidCurveCommand.Close)
                appendFlowContour(xml, classes + " label-container", theme, style, path)
            case FlowNodeShape.Bucket =>
                let taper = min(height / 6.0, (width - 2.0) / 2.0)
                let upperLeft = GraphPoint(x, y + 5.0)
                let upperRight = GraphPoint(x + width, y + 5.0)
                let lowerRight = GraphPoint(x + width - taper, y + height - 5.0)
                let lowerLeft = GraphPoint(x + taper, y + height - 5.0)
                let path = MermaidCurvePath()
                path.move(upperLeft)
                appendFlowHalfEllipse(path, upperLeft, upperRight, GraphPoint(0.0, -5.0))
                path.line(lowerRight)
                appendFlowHalfEllipse(path, lowerRight, lowerLeft, GraphPoint(0.0, 5.0))
                path.commands.add(MermaidCurveCommand.Close)
                appendFlowContour(xml, classes + " label-container", theme, style, path)
                let lid = MermaidCurvePath()
                lid.move(upperLeft)
                appendFlowHalfEllipse(lid, upperLeft, upperRight, GraphPoint(0.0, 5.0))
                appendFlowDetail(xml, lid.svg(), outline)
            case FlowNodeShape.Person =>
                appendFlowRectangle(xml, classes, theme, style, x, y + 26.0, width, height - 26.0, 12.0)
                appendFlowCircle(xml, classes + "-head", x + width / 2.0, y + 14.0, 13.0,
                    style.fill ?? theme.surface, outline, strokeWidth: style.strokeWidth ?? "1.5", sketch: style.sketch)
            case FlowNodeShape.Console =>
                appendFlowRectangle(xml, classes, theme, style, x, y, width, height, 4.0)
                appendFlowDetail(xml, "M${pos(0.0, 12.0)}H${right}M${pos(7.0, 4.0)}l3,2.5l-3,2.5M${pos(13.0, 9.0)}h4",
                    outline)
            case _ =>
                appendFlowRectangle(xml, classes, theme, style, x, y, width, height, 4.0)
                appendFlowDetail(xml, "M${pos(0.0, 12.0)}H${right}", outline)
                for (i in 0..3) {
                    xml.start("circle")
                    xml.attribute("cx", svgRouteCoordinate(x + 8.0 + Float64(i) * 7.0))
                    xml.attribute("cy", svgRouteCoordinate(y + 6.0))
                    xml.attribute("r", "1.5")
                    xml.attribute("fill", "none")
                    xml.attribute("stroke", outline)
                    xml.end()
                }
        }
    }

    private func appendFlowDetail(xml: XmlWriter, d: String, stroke: String, css!: String = ""): Unit {
        xml.start("path")
        xml.attribute("d", d)
        xml.attribute("fill", "none")
        xml.attribute("stroke", stroke)
        if (!css.isEmpty()) { xml.attribute("style", css) }
        xml.end()
    }

    private func compactFlowDetailCss(style: FlowNodePaint): String {
        if (style.shapeCss.isEmpty()) { return "" }
        let css = StringBuilder()
        for ((name, value) in stateSvgAuthoredDeclarations(style.shapeCss)) {
            if (name.startsWith("stroke") || name == "opacity") {
                css.append("${name}:${value};")
            }
        }
        return css.toString()
    }

    private func startFlowShape(xml: XmlWriter, name: String, classes: String, theme: ThemePaints,
        style: FlowNodePaint, outline!: Bool = true): Unit {
        xml.start(name)
        xml.identifier("class", if (classes.endsWith("-node")) { classes + " label-container" } else { classes })
        if (style.compact) {
            appendFlowCompactShapePaint(xml, theme, style)
            return
        }
        xml.attribute("fill", style.fill ?? theme.surface)
        xml.attribute("stroke", if (outline) { style.stroke ?? theme.border } else { "none" })
        xml.attribute("stroke-width", style.strokeWidth ?? "1.5")
    }

    private func appendFlowPolygon(xml: XmlWriter, classes: String, theme: ThemePaints, style: FlowNodePaint,
        points: Array<GraphPoint>): Unit {
        if (style.compact) {
            xml.start("polygon")
            xml.identifier("class", classes + " label-container")
        } else {
            startFlowShape(xml, "polygon", classes, theme, style, outline: style.sketch.isNone())
        }
        let positions = Array<String>(points.size, {i =>
            svgRouteCoordinate(points[i].x) + "," + svgRouteCoordinate(points[i].y)
        })
        xml.attribute("points", String.join(positions, delimiter: " "))
        if (style.compact) { appendFlowCompactShapePaint(xml, theme, style) }
        xml.end()
        if (let Some(sketch) <- style.sketch) {
            appendFlowRoughOutline(xml, sketch.polygon(points, filled: false),
                style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
        }
    }

    private func appendFlowRoughOutline(xml: XmlWriter, shape: MermaidRoughDrawable, stroke: String,
        width: String, dash!: ?String = None): Unit {
        appendFlowPath(xml, "flow-rough-outline", shape.outline.svg(), "none", stroke, width, dash: dash)
    }

    private func appendFlowRectangle(xml: XmlWriter, classes: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64, radius: Float64, fixedRadius!: Bool = false,
        defaultFill!: ?String = None): Unit {
        if (style.compact) {
            xml.start("rect")
            xml.identifier("class", classes + " label-container")
        } else {
            startFlowShape(xml, "rect", classes, theme, style, outline: style.sketch.isNone())
        }
        xml.attribute("x", svgRouteCoordinate(x))
        xml.attribute("y", svgRouteCoordinate(y))
        xml.attribute("width", svgRouteCoordinate(width))
        xml.attribute("height", svgRouteCoordinate(height))
        if (style.compact) {
            let themed = radius == 4.0 && !fixedRadius
            if (radius != 0.0 && !themed) { xml.attribute("rx", svgRouteCoordinate(radius)) }
            appendFlowCompactShapePaint(xml, theme, style, radiusStyle: if (themed) { svgThemeRoundedStyle } else { "" },
                defaultFill: defaultFill)
        } else {
            xml.attribute("rx", svgRouteCoordinate(radius))
        }
        xml.end()
        if (let Some(sketch) <- style.sketch) {
            let corner = min(radius, min(width, height) / 2.0)
            let shape = sketch.roundedRectangle(x, y, width, height, corner, filled: false)
            appendFlowRoughOutline(xml, shape, style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
        }
    }

    private func appendFlowCompactCircle(xml: XmlWriter, classes: String, radius: Float64, theme: ThemePaints,
        style: FlowNodePaint, defaultFill!: ?String = None): Unit {
        xml.start("circle")
        xml.attribute("class", classes + " label-container")
        xml.attribute("r", svgRouteCoordinate(radius))
        appendFlowCompactShapePaint(xml, theme, style, defaultFill: defaultFill)
        xml.end()
    }

    private func appendFlowCompactShapePaint(xml: XmlWriter, theme: ThemePaints, style: FlowNodePaint,
        radiusStyle!: String = "", defaultFill!: ?String = None): Unit {
        xml.attribute("fill", defaultFill ?? theme.surface)
        xml.attribute("stroke", theme.border)
        let css = if (radiusStyle.isEmpty()) { style.shapeCss } else if (style.shapeCss.isEmpty()) {
            radiusStyle
        } else { radiusStyle + ";" + style.shapeCss }
        if (!css.isEmpty()) { xml.attribute("style", css) }
    }

    private func writeRectNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint, x: Float64,
        y: Float64, width: Float64, height: Float64, rx: Float64): Unit {
        appendFlowRectangle(xml, prefix + "-node", theme, style, x, y, width, height, rx)
    }

    private func writeCircleNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64, filled: Bool, framed: Bool): Unit {
        let r = max(width, height) / 2.0
        if (style.compact) {
            let classes = prefix + "-node"
            appendFlowCompactCircle(xml, classes, r, theme, style,
                defaultFill: if (filled) { Some(theme.line) } else { None })
            if (framed) { appendCompactFlowDetailCircle(xml, r - 4.0, theme.line, theme, style) }
            return
        }
        let cx = x + width / 2.0
        let cy = y + height / 2.0
        let stroke = style.stroke ?? theme.border
        let fill = style.fill ?? if (filled) { theme.border } else { theme.surface }
        appendFlowCircle(xml, prefix + "-node label-container", cx, cy, r, fill, stroke,
            strokeWidth: style.strokeWidth ?? "1.5", sketch: style.sketch)
        if (framed) {
            appendFlowCircle(xml, prefix + "-node-inner", cx, cy, r * 5.0 / 7.0, stroke, stroke)
        }
    }

    private func appendFlowCircle(xml: XmlWriter, classes: String, cx: Float64, cy: Float64,
        radius: Float64, fill: String, stroke: String, strokeWidth!: String = "1.5",
        sketch!: ?MermaidRoughShape = None): Unit {
        xml.start("circle")
        xml.identifier("class", classes)
        xml.attribute("cx", svgRouteCoordinate(cx))
        xml.attribute("cy", svgRouteCoordinate(cy))
        xml.attribute("r", svgRouteCoordinate(radius))
        xml.attribute("fill", fill)
        xml.attribute("stroke", if (sketch.isSome()) { "none" } else { stroke })
        xml.attribute("stroke-width", strokeWidth)
        xml.end()
        if (let Some(rough) <- sketch) {
            let shape = rough.ellipse(cx, cy, radius * 2.0, radius * 2.0, filled: false)
            appendFlowRoughOutline(xml, shape, stroke, strokeWidth)
        }
    }

    private func writeDoubleCircleNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let outer = max(width, height) / 2.0
        if (style.compact) {
            appendFlowCompactCircle(xml, prefix + "-node", outer, theme, style)
            appendCompactFlowDetailCircle(xml, outer - 5.0, "none", theme, style)
            return
        }
        let cx = x + width / 2.0
        let cy = y + height / 2.0
        let stroke = style.stroke ?? theme.border
        xml.start("g")
        xml.identifier("class", prefix + "-node basic")
        appendFlowCircle(xml, "outer-circle " + prefix + "-node label-container", cx, cy, outer, style.fill ?? theme.surface, stroke,
            strokeWidth: style.strokeWidth ?? "1.5", sketch: style.sketch)
        appendFlowCircle(xml, "inner-circle", cx, cy, outer - 5.0, "none", stroke)
        xml.end()
    }

    private func appendCompactFlowDetailCircle(xml: XmlWriter, radius: Float64, fill: String, theme: ThemePaints,
        style: FlowNodePaint): Unit {
        xml.start("circle")
        xml.attribute("r", svgRouteCoordinate(radius))
        xml.attribute("fill", fill)
        xml.attribute("stroke", theme.border)
        let css = compactFlowDetailCss(style)
        if (!css.isEmpty()) { xml.attribute("style", css) }
        xml.end()
    }

    private func writeDatastoreNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        startFlowShape(xml, "rect", prefix + "-node", theme, style, outline: style.sketch.isNone())
        xml.attribute("x", svgRouteCoordinate(x))
        xml.attribute("y", svgRouteCoordinate(y))
        xml.attribute("width", svgRouteCoordinate(width))
        xml.attribute("height", svgRouteCoordinate(height))
        let dash = svgRouteCoordinate(width) + " " + svgRouteCoordinate(height)
        xml.attribute("stroke-dasharray", dash)
        xml.end()
        if (let Some(rough) <- style.sketch) {
            let shape = rough.rectangle(x, y, width, height, filled: false)
            appendFlowRoughOutline(xml, shape, style.stroke ?? theme.border, style.strokeWidth ?? "1.5", dash: dash)
        }
    }

    private func writeShadedProcessNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let frame = 8.0
        writeRectNode(xml, prefix, theme, style, x, y, width, height, 0.0)
        let path = StringBuilder()
        path.append("M ")
        path.append(x + frame)
        path.append(" ")
        path.append(y)
        path.append(" L ")
        path.append(x + frame)
        path.append(" ")
        path.append(y + height)
        appendFlowPath(xml, prefix + "-node-divider", path.toString(),
            "none", style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
    }

    private func writeDocumentNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let wave = height / 8.0
        let bottom = y + height - wave
        let path = MermaidCurvePath()
        path.move(GraphPoint(x, y))
        path.line(GraphPoint(x + width, y))
        path.line(GraphPoint(x + width, bottom))
        appendSineWave(path, x + width, bottom, x, wave, 0.8)
        path.commands.add(MermaidCurveCommand.Close)
        appendFlowContour(xml, prefix + "-node outer-path label-container", theme, style, path)
    }

    private func appendSineWave(path: MermaidCurvePath, startX: Float64, centerY: Float64, endX: Float64,
        amplitude: Float64, cycles: Float64): Unit {
        let steps: Int64 = 50
        let width = endX - startX
        for (i in 1..(steps + 1)) {
            let t = Float64(i) / Float64(steps)
            let x = startX + t * width
            let y = centerY + amplitude * sin(2.0 * 3.141592653589793 * cycles * t)
            path.line(GraphPoint(x, y))
        }
    }

    private func writeMultiProcessNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let offset = 5.0
        writePolygonNode(
            xml,
            prefix,
            theme,
            style,
            [
                AnchorPoint(x, y + offset),
                AnchorPoint(x, y + height),
                AnchorPoint(x + width - offset, y + height),
                AnchorPoint(x + width - offset, y + height - offset),
                AnchorPoint(x + width, y + height - offset),
                AnchorPoint(x + width, y),
                AnchorPoint(x + offset, y),
                AnchorPoint(x + offset, y + offset)
            ]
        )
        let path = StringBuilder()
        path.append("M ")
        path.append(x + offset)
        path.append(" ")
        path.append(y + offset)
        path.append(" L ")
        path.append(x + width - offset)
        path.append(" ")
        path.append(y + offset)
        path.append(" L ")
        path.append(x + width - offset)
        path.append(" ")
        path.append(y + height)
        appendFlowPath(xml, prefix + "-node-inner", path.toString(),
            "none", style.stroke ?? theme.border, "1")
    }

    private func writeDividedProcessNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let offset = height * 0.2
        writeRectNode(xml, prefix, theme, style, x, y, width, height, 0.0)
        let path = StringBuilder()
        path.append("M ")
        path.append(x)
        path.append(" ")
        path.append(y + offset)
        path.append(" L ")
        path.append(x + width)
        path.append(" ")
        path.append(y + offset)
        appendFlowPath(xml, prefix + "-node-divider", path.toString(),
            "none", style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
    }

    private func writeSlopedRectangleNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let h = height / 1.5
        writePolygonNode(
            xml,
            prefix,
            theme,
            style,
            [
                AnchorPoint(x, y + h / 2.0),
                AnchorPoint(x, y + h + h / 2.0),
                AnchorPoint(x + width, y + h + h / 2.0),
                AnchorPoint(x + width, y)
            ]
        )
    }

    private func writeCrossedCircleNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let r = max(width, height) / 2.0
        let cx = x + width / 2.0
        let cy = y + height / 2.0
        let p = r * 0.7071067811865476
        writeCircleNode(xml, prefix, theme, style, x, y, width, height, false, false)
        let path = StringBuilder()
        path.append("M ")
        path.append(cx - p)
        path.append(",")
        path.append(cy + p)
        path.append(" L ")
        path.append(cx + p)
        path.append(",")
        path.append(cy - p)
        path.append(" M ")
        path.append(cx + p)
        path.append(",")
        path.append(cy + p)
        path.append(" L ")
        path.append(cx - p)
        path.append(",")
        path.append(cy - p)
        appendFlowPath(xml, prefix + "-node-cross", path.toString(),
            "none", style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
    }

    private func writeTaggedProcessNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let tag = height * 0.2
        writeRectNode(xml, prefix, theme, style, x, y, width, height, 0.0)
        writePolygonNode(
            xml,
            prefix,
            theme,
            style,
            [
                AnchorPoint(x + width - tag, y + height),
                AnchorPoint(x + width, y + height),
                AnchorPoint(x + width, y + height - tag)
            ]
        )
    }

    private func writeTaggedDocumentNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        writeDocumentNode(xml, prefix, theme, style, x, y, width, height)
        let tag = height * 0.2
        writePolygonNode(
            xml,
            prefix,
            theme,
            style,
            [
                AnchorPoint(x + width - tag, y + height),
                AnchorPoint(x + width, y + height),
                AnchorPoint(x + width, y + height - tag)
            ]
        )
    }

    private func writeWaveRectangleNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let wave = height / 8.0
        let path = MermaidCurvePath()
        path.move(GraphPoint(x, y + wave))
        appendSineWave(path, x, y + wave, x + width, wave, 1.0)
        path.line(GraphPoint(x + width, y + height - wave))
        appendSineWave(path, x + width, y + height - wave, x, wave, -1.0)
        path.commands.add(MermaidCurveCommand.Close)
        appendFlowContour(xml, prefix + "-node outer-path label-container", theme, style, path)
    }

    private func writeDelayNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let radius = height / 2.0
        let cx = x + width - radius
        let path = MermaidCurvePath()
        path.move(GraphPoint(x, y))
        path.line(GraphPoint(cx, y))
        path.circularArc(GraphPoint(cx, y + radius), radius, true, GraphPoint(cx, y + height))
        path.line(GraphPoint(x, y + height))
        path.commands.add(MermaidCurveCommand.Close)
        appendFlowContour(xml, prefix + "-node outer-path label-container", theme, style, path)
    }

    private func writeCurvedTrapezoidNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let radius = height / 2.0
        let right = x + width - radius
        let slope = height / 4.0
        let path = MermaidCurvePath()
        path.move(GraphPoint(right, y))
        path.line(GraphPoint(x + slope, y))
        path.line(GraphPoint(x, y + radius))
        path.line(GraphPoint(x + slope, y + height))
        path.line(GraphPoint(right, y + height))
        path.circularArc(GraphPoint(right, y + radius), radius, false, GraphPoint(right, y))
        path.commands.add(MermaidCurveCommand.Close)
        appendFlowContour(xml, prefix + "-node outer-path label-container", theme, style, path)
    }

    private func writeWindowPaneNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let offset = 10.0
        writeRectNode(xml, prefix, theme, style, x, y, width, height, 0.0)
        let path = StringBuilder()
        path.append("M ")
        path.append(x)
        path.append(" ")
        path.append(y + offset)
        path.append(" L ")
        path.append(x + width)
        path.append(" ")
        path.append(y + offset)
        path.append(" M ")
        path.append(x + offset)
        path.append(" ")
        path.append(y)
        path.append(" L ")
        path.append(x + offset)
        path.append(" ")
        path.append(y + height)
        appendFlowPath(xml, prefix + "-node-divider", path.toString(),
            "none", style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
    }

    private func writeCylinderNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64, lined!: Bool): Unit {
        if (style.compact) {
            let cap = flowchartCylinderCap(width)
            let top = y + cap
            let bottom = svgRouteCoordinate(y + height - cap)
            let rx = svgRouteCoordinate(width / 2.0)
            let ry = svgRouteCoordinate(cap)
            let left = svgRouteCoordinate(x)
            let right = svgRouteCoordinate(x + width)
            let startY = svgRouteCoordinate(top)
            let arc = {at: Float64 =>
                let level = svgRouteCoordinate(at)
                "M${left},${level}A${rx},${ry} 0 0 0 ${right},${level}"
            }
            xml.start("path")
            xml.attribute("class", prefix + "-node outer-path label-container")
            xml.attribute("d", "M${left},${startY}A${rx},${ry} 0 0 1 ${right},${startY}" +
                "V${bottom}A${rx},${ry} 0 0 1 ${left},${bottom}Z")
            appendFlowCompactShapePaint(xml, theme, style)
            xml.end()
            let line = if (lined) { arc(top) + arc(top + 8.0) } else { arc(top) }
            appendFlowDetail(xml, line, theme.border, css: compactFlowDetailCss(style))
            return
        }
        let cap = (width / 2.0) / (2.5 + width / 50.0)
        let top = y + cap
        let bottom = y + height - cap
        let upperLeft = GraphPoint(x, top)
        let upperRight = GraphPoint(x + width, top)
        let lowerLeft = GraphPoint(x, bottom)
        let lowerRight = GraphPoint(x + width, bottom)
        let path = MermaidCurvePath()
        path.move(upperLeft)
        appendFlowHalfEllipse(path, upperLeft, upperRight, GraphPoint(0.0, cap))
        appendFlowHalfEllipse(path, upperRight, upperLeft, GraphPoint(0.0, -cap))
        path.line(lowerLeft)
        appendFlowHalfEllipse(path, lowerLeft, lowerRight, GraphPoint(0.0, cap))
        path.line(upperRight)
        if (lined) {
            let lineY = top + height * 0.1
            let left = GraphPoint(x, lineY)
            path.move(left)
            appendFlowHalfEllipse(path, left, GraphPoint(x + width, lineY), GraphPoint(0.0, cap))
        }
        appendFlowContour(xml, prefix + "-node outer-path label-container", theme, style, path)
    }

    private func writeHorizontalCylinderNode(xml: XmlWriter, prefix: String, theme: ThemePaints,
        style: FlowNodePaint, x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let cap = (height / 2.0) / (2.5 + height / 50.0)
        // Keep the cap extrema inside the measured width.
        let left = x + cap
        let right = x + width - cap
        let upperLeft = GraphPoint(left, y)
        let lowerLeft = GraphPoint(left, y + height)
        let upperRight = GraphPoint(right, y)
        let lowerRight = GraphPoint(right, y + height)
        let path = MermaidCurvePath()
        path.move(lowerLeft)
        appendFlowHalfEllipse(path, lowerLeft, upperLeft, GraphPoint(-cap, 0.0))
        path.line(upperRight)
        appendFlowHalfEllipse(path, upperRight, lowerRight, GraphPoint(cap, 0.0))
        path.move(upperRight)
        appendFlowHalfEllipse(path, upperRight, lowerRight, GraphPoint(-cap, 0.0))
        path.line(lowerLeft)
        appendFlowContour(xml, prefix + "-node outer-path label-container", theme, style, path)
    }

    // Exact endpoints and tangents for the same elliptical cap in both SVG looks.
    private func appendFlowHalfEllipse(path: MermaidCurvePath, from: GraphPoint, to: GraphPoint,
        normal: GraphPoint): Unit {
        let k = 0.5522847498307936
        let dx = (to.x - from.x) / 2.0
        let dy = (to.y - from.y) / 2.0
        let mid = GraphPoint(from.x + dx + normal.x, from.y + dy + normal.y)
        path.cubic(GraphPoint(from.x + normal.x * k, from.y + normal.y * k),
            GraphPoint(mid.x - dx * k, mid.y - dy * k), mid)
        path.cubic(GraphPoint(mid.x + dx * k, mid.y + dy * k),
            GraphPoint(to.x + normal.x * k, to.y + normal.y * k), to)
    }

    private func writeMultiDocumentNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let offset = 10.0
        writeWaveRectangleNode(xml, prefix, theme, style, x, y + offset, width - offset, height - offset)
        let path = StringBuilder()
        path.append("M ")
        path.append(x + offset)
        path.append(" ")
        path.append(y)
        path.append(" L ")
        path.append(x + width)
        path.append(" ")
        path.append(y)
        path.append(" L ")
        path.append(x + width)
        path.append(" ")
        path.append(y + height - offset)
        path.append(" L ")
        path.append(x + width - offset)
        path.append(" ")
        path.append(y + height - offset)
        appendFlowPath(xml, prefix + "-node-inner", path.toString(),
            "none", style.stroke ?? theme.border, "1")
    }

    private func writeLinedDocumentNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        writeDocumentNode(xml, prefix, theme, style, x, y, width, height)
        let gap = height * 0.16
        let path = StringBuilder()
        path.append("M ")
        path.append(x)
        path.append(" ")
        path.append(y + gap)
        path.append(" L ")
        path.append(x + width)
        path.append(" ")
        path.append(y + gap)
        appendFlowPath(xml, prefix + "-node-divider", path.toString(),
            "none", style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
    }

    private func writeLightningBoltNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let h = height / 2.0
        let gap = 7.0
        writePolygonNode(
            xml,
            prefix,
            theme,
            style,
            [
                AnchorPoint(x + width, y),
                AnchorPoint(x, y + h + gap / 2.0),
                AnchorPoint(x + width - 2.0 * gap, y + h + gap / 2.0),
                AnchorPoint(x, y + 2.0 * h),
                AnchorPoint(x + width, y + h - gap / 2.0),
                AnchorPoint(x + 2.0 * gap, y + h - gap / 2.0)
            ]
        )
    }

    private func writeBowTieRectangleNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        let cap = min(height * 0.2, width / 2.0)
        let upperLeft = GraphPoint(x + cap, y)
        let upperRight = GraphPoint(x + width, y)
        let lowerRight = GraphPoint(x + width, y + height)
        let lowerLeft = GraphPoint(x + cap, y + height)
        let path = MermaidCurvePath()
        path.move(upperLeft)
        path.line(upperRight)
        appendFlowHalfEllipse(path, upperRight, lowerRight, GraphPoint(-cap, 0.0))
        path.line(lowerLeft)
        appendFlowHalfEllipse(path, lowerLeft, upperLeft, GraphPoint(-cap, 0.0))
        path.commands.add(MermaidCurveCommand.Close)
        appendFlowContour(xml, prefix + "-node outer-path label-container", theme, style, path)
    }

    private func writeCurlyBraceNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        x: Float64, y: Float64, width: Float64, height: Float64, left!: Bool): Unit {
        let radius = max(5.0, height * 0.1)
        let tip = if (left) { x } else { x + width }
        let tail = if (left) { x + width } else { x }
        let control = if (left) { x + radius } else { x + width - radius }
        let middle = y + height / 2.0
        let bottom = y + height
        let path = MermaidCurvePath()
        path.move(GraphPoint(tail, y))
        path.cubic(GraphPoint(control, y), GraphPoint(control, middle - radius), GraphPoint(tip, middle - radius))
        path.cubic(GraphPoint(control, middle - radius), GraphPoint(control, middle + radius),
            GraphPoint(tip, middle + radius))
        path.cubic(GraphPoint(control, middle + radius), GraphPoint(control, bottom), GraphPoint(tail, bottom))
        appendFlowContour(xml, prefix + "-node outer-path label-container", theme, style, path, bare: true)
    }

    private func writePolygonNode(xml: XmlWriter, prefix: String, theme: ThemePaints, style: FlowNodePaint,
        points: Array<AnchorPoint>, outlinePolygon!: Bool = false): Unit {
        if (style.compact && outlinePolygon) {
            appendFlowPolygon(xml, prefix + "-node", theme, style,
                Array<GraphPoint>(points.size, {i => GraphPoint(points[i].x, points[i].y)}))
            return
        }
        let path = StringBuilder()
        path.append("M ")
        path.append(points[0].x)
        path.append(" ")
        path.append(points[0].y)
        for (i in 1..points.size) {
            path.append(" L ")
            path.append(points[i].x)
            path.append(" ")
            path.append(points[i].y)
        }
        path.append(" Z")
        appendFlowPath(xml, prefix + "-node label-container", path.toString(),
            style.fill ?? theme.surface, if (style.sketch.isSome()) { "none" } else { style.stroke ?? theme.border },
            style.strokeWidth ?? "1.5")
        if (let Some(rough) <- style.sketch) {
            let vertices = Array<GraphPoint>(points.size, {i => GraphPoint(points[i].x, points[i].y)})
            appendFlowRoughOutline(xml, rough.polygon(vertices, filled: false),
                style.stroke ?? theme.border, style.strokeWidth ?? "1.5")
        }
    }

    private func flowEdgeClasses(edge: FlowEdge, prefix: String): String {
        let base = prefix + "-edge flowchart-link " + edgeThicknessClass(edge.style) + " " + edgePatternClass(edge.style)
        return if (edge.facts.classes.isEmpty()) { base } else { base + " " + String.join(edge.facts.classes, delimiter: " ") }
    }

    private func resolveFlowEdgePaint(diagram: FlowchartDiagram, edge: FlowEdge, edgeId: String,
        options: MermaidRenderOptions, theme: ThemePaints, resolver: MermaidStyleResolver,
        rootStyle: MermaidComputedStyle, layer: MermaidStyleElement, authorCss: Bool, compact: Bool): FlowEdgePaint {
        let width = if (compact) {
            if (let FlowEdgeStyle.Thick <- edge.style) { "2.5" } else { "1" }
        } else { edgeStrokeWidth(edge.style) }
        let dash: ?String = if (isDotted(edge.style)) {
            Some(if (compact) { "3 4" } else { "2" })
        } else { None }
        if (!authorCss && edge.facts.classes.isEmpty() && edge.facts.styles.isEmpty() && diagram.defaultEdgeStyles.isEmpty()) {
            return FlowEdgePaint(theme.line, width, theme.foreground, dash: dash)
        }
        let declarations = ArrayList<String>()
        for (name in edge.facts.classes) {
            if (compact) {
                for (item in diagram.classDeclarations(name)) { declarations.add(item) }
            } else if (let Some(style) <- diagram.classStyles.get(name)) {
                for (item in style.effectiveDeclarations()) { declarations.add(item) }
            }
        }
        for (item in diagram.defaultEdgeStyles) { declarations.add(item) }
        for (item in edge.facts.styles) { declarations.add(item) }
        let attrs = HashMap<String, String>()
        attrs["data-id"] = edgeId
        attrs["data-edge"] = "true"
        attrs["data-et"] = "edge"
        let facet = MermaidStyleElement("path", id: options.idPrefix + "-" + edgeId,
            classes: flowEdgeClasses(edge, options.classPrefix).split(" ", removeEmpty: true),
            attributes: attrs, parent: layer)
        let defaults = HashMap<String, String>()
        defaults["stroke"] = theme.line
        defaults["stroke-width"] = width
        defaults["color"] = theme.foreground
        if (let Some(value) <- dash) { defaults["stroke-dasharray"] = value }
        let inline = String.join(declarations.toArray(), delimiter: ";")
        let paint = resolver.resolve(facet, inherited: rootStyle,
            inlineStyle: inline, presentation: defaults)
        let lineCss = StringBuilder()
        let labelCss = StringBuilder()
        if (compact && !inline.isEmpty()) {
            let seen = HashMap<String, Bool>()
            for ((name, _) in stateSvgAuthoredDeclarations(inline)) {
                if (seen.contains(name)) { continue }
                seen[name] = true
                if (let Some(value) <- paint.readProperty(name)) {
                    let safeValue = mermaidCssColorText(value)
                    match (name) {
                        case "stroke" | "stroke-width" | "stroke-dasharray" | "stroke-dashoffset" |
                            "stroke-linecap" | "stroke-linejoin" | "stroke-opacity" =>
                            lineCss.append("${name}:${safeValue};")
                        case "opacity" =>
                            lineCss.append("opacity:${safeValue};")
                            labelCss.append("opacity:${safeValue};")
                        case "color" => labelCss.append("fill:${safeValue};")
                        case "font-family" | "font-size" | "font-weight" | "font-style" |
                            "text-decoration" | "letter-spacing" | "word-spacing" =>
                            labelCss.append("${name}:${safeValue};")
                        case _ => ()
                    }
                }
            }
        }
        return FlowEdgePaint(paint.readProperty("stroke") ?? theme.line, paint.readProperty("stroke-width") ?? width,
            paint.readProperty("color") ?? theme.foreground,
            dash: paint.readProperty("stroke-dasharray"), lineCap: paint.readProperty("stroke-linecap"),
            lineJoin: paint.readProperty("stroke-linejoin"), opacity: paint.readProperty("opacity"),
            strokeOpacity: paint.readProperty("stroke-opacity"), lineCss: lineCss.toString(), labelCss: labelCss.toString())
    }

    private func resolveFlowNodePaint(diagram: FlowchartDiagram, nodeId: String, shape: FlowNodeShape,
        id: String, classes: String, classPrefix: String, theme: ThemePaints, resolver: MermaidStyleResolver,
        rootStyle: MermaidComputedStyle, layer: MermaidStyleElement, authorCss: Bool, link: ?String,
        sketch: ?MermaidRoughShape, neo: Bool, compact!: Bool): FlowNodePaint {
        let names = classes.split(" ", removeEmpty: true)
        let inline = diagram.nodeStyles.get(nodeId)
        if (!authorCss && inline.isNone() && diagram.classStyles.isEmpty()) {
            return FlowNodePaint(sketch: sketch, neo: neo, compact: compact)
        }
        let values = HashMap<String, String>()
        values["fill"] = match (shape) {
            case FlowNodeShape.Anchor => "#000"
            case FlowNodeShape.Note => theme.surfaceAlt
            case FlowNodeShape.SmallCircle | FlowNodeShape.FilledCircle => theme.border
            case _ => theme.surface
        }
        let defaultFill = values["fill"]
        values["stroke"] = if (let FlowNodeShape.Anchor <- shape) { "none" } else { theme.border }
        values["stroke-width"] = if (compact) { "1" } else { "1.5" }
        values["color"] = theme.foreground
        for (name in names) {
            if (let Some(style) <- diagram.classStyles.get(name)) {
                for (declaration in style.effectiveDeclarations()) {
                    if (let Some(split) <- declaration.indexOf(":")) {
                        let key = declaration[0..split].trimAscii()
                        if (key == "fill" || key == "stroke" || key == "stroke-width" || key == "color") {
                            values[key] = declaration[split + 1..].trimAscii()
                        } else if (key == "background") {
                            values["fill"] = declaration[split + 1..].trimAscii()
                        }
                    }
                }
            }
        }
        let attrs = HashMap<String, String>()
        attrs["data-id"] = nodeId
        let facet = MermaidStyleElement("g", id: id, classes: names, attributes: attrs, parent: layer)
        let scope = resolver.resolve(facet, inherited: rootStyle, presentation: values)
        let prefix = classPrefix + "-node"
        let outlineClasses = match (shape) {
            case FlowNodeShape.Anchor => [prefix, "label-container", "anchor"]
            case FlowNodeShape.Composite => [prefix, "label-container", "composite"]
            case _ => [prefix, "label-container"]
        }
        let outlineParent = if (let Some(href) <- link) {
            let attributes = HashMap<String, String>()
            attributes["href"] = href
            MermaidStyleElement("a", attributes: attributes, parent: facet)
        } else { facet }
        let outline = MermaidStyleElement(flowOutlineTag(shape), classes: outlineClasses, parent: outlineParent)
        if (compact) {
            let declarations = ArrayList<String>()
            for (name in names) {
                for (value in diagram.classDeclarations(name)) { declarations.add(value) }
            }
            if (let Some(style) <- inline) {
                for (value in style.effectiveDeclarations()) { declarations.add(value) }
                for (value in style.textDeclarations) { declarations.add(value) }
            }
            if (declarations.isEmpty()) { return FlowNodePaint(compact: true) }
            let authored = String.join(declarations.toArray(), delimiter: ";")
            let paint = resolver.resolve(outline, inherited: scope, inlineStyle: authored, presentation: values)
            return compactFlowNodePaint(paint, authored, defaultFill)
        }
        let paint = resolver.resolve(outline, inherited: scope,
            inlineStyle: inline.map({style => String.join(style.effectiveDeclarations(), delimiter: ";")}) ?? "",
            presentation: values)
        return FlowNodePaint(fill: paint.readProperty("fill"), stroke: paint.readProperty("stroke"),
            color: paint.readProperty("color"), strokeWidth: paint.readProperty("stroke-width"),
            sketch: sketch, neo: neo, compact: compact)
    }

    private func compactFlowNodePaint(paint: MermaidComputedStyle, authored: String, defaultFill: String): FlowNodePaint {
        let shapeCss = StringBuilder()
        let labelCss = StringBuilder()
        let seen = HashSet<String>()
        var fill = None<String>
        for ((property, _) in stateSvgAuthoredDeclarations(authored)) {
            let name = if (property == "background") { "fill" } else { property }
            if (seen.contains(name)) { continue }
            seen.add(name)
            if (let Some(value) <- paint.readProperty(name)) {
                let safeValue = mermaidCssColorText(value)
                match (name) {
                    case "fill" =>
                        if (value != defaultFill) {
                            fill = Some(value)
                            shapeCss.append("fill:${safeValue};")
                        }
                    case "color" => labelCss.append("fill:${safeValue};")
                    case "opacity" =>
                        shapeCss.append("opacity:${safeValue};")
                        labelCss.append("opacity:${safeValue};")
                    case "fill-opacity" | "stroke" | "stroke-width" | "stroke-opacity" | "stroke-dasharray" |
                        "stroke-dashoffset" | "stroke-linecap" | "stroke-linejoin" | "rx" | "ry" =>
                        shapeCss.append("${name}:${safeValue};")
                    case "font-style" | "font-family" | "font-size" | "font-weight" |
                        "letter-spacing" | "word-spacing" | "text-decoration" =>
                        labelCss.append("${name}:${safeValue};")
                    case _ => ()
                }
            }
        }
        let opacity = (paint.length("opacity", percentBase: 1.0) ?? 1.0) *
            (paint.length("fill-opacity", percentBase: 1.0) ?? 1.0)
        let ink = if (!seen.contains("color") && opacity >= 0.5) {
            fill.flatMap({value => mermaidContrastInk(value, true, paint.properties)})
        } else { None<String> }
        return FlowNodePaint(fill: paint.readProperty("fill"), stroke: paint.readProperty("stroke"),
            color: paint.readProperty("color"), strokeWidth: paint.readProperty("stroke-width"), compact: true,
            shapeCss: shapeCss.toString(), labelCss: labelCss.toString(), ink: ink)
    }

    private func flowOutlineTag(shape: FlowNodeShape): String {
        match (shape) {
            case FlowNodeShape.Circle | FlowNodeShape.SmallCircle | FlowNodeShape.FramedCircle |
                FlowNodeShape.FilledCircle | FlowNodeShape.DoubleCircle | FlowNodeShape.CrossedCircle |
                FlowNodeShape.Anchor => "circle"
            case FlowNodeShape.Ellipse => "ellipse"
            case FlowNodeShape.Diamond | FlowNodeShape.Choice | FlowNodeShape.Bang => "polygon"
            case FlowNodeShape.Rectangle | FlowNodeShape.Rounded | FlowNodeShape.Stadium |
                FlowNodeShape.Subroutine | FlowNodeShape.Datastore | FlowNodeShape.ShadedProcess |
                FlowNodeShape.DividedProcess | FlowNodeShape.TaggedProcess | FlowNodeShape.WindowPane |
                FlowNodeShape.Console | FlowNodeShape.Browser | FlowNodeShape.Person | FlowNodeShape.Fork |
                FlowNodeShape.State | FlowNodeShape.Note | FlowNodeShape.Composite => "rect"
            case _ => "path"
        }
    }

    private func appendFlowContour(xml: XmlWriter, classes: String, theme: ThemePaints, style: FlowNodePaint,
        path: MermaidCurvePath, bare!: Bool = false): Unit {
        let stroke = style.stroke ?? theme.border
        let width = style.strokeWidth ?? "1.5"
        let fill = if (bare) { "none" } else { style.fill ?? theme.surface }
        appendFlowPath(xml, classes, path.svg(), fill,
            if (style.sketch.isSome()) { "none" } else { stroke }, width)
        if (let Some(rough) <- style.sketch) {
            appendFlowRoughOutline(xml, rough.path(path), stroke, width)
        }
    }

    private func appendFlowPath(xml: XmlWriter, classes: String, path: String, fill: ?String,
        stroke: String, strokeWidth: String, dash!: ?String = None): Unit {
        xml.start("path")
        xml.identifier("class", classes)
        xml.attribute("d", path)
        if (let Some(value) <- fill) { xml.attribute("fill", value) }
        xml.attribute("stroke", stroke)
        xml.attribute("stroke-width", strokeWidth)
        if (let Some(value) <- dash) { xml.attribute("stroke-dasharray", value) }
        xml.end()
    }

    private func isDotted(style: FlowEdgeStyle): Bool {
        match (style) {
            case FlowEdgeStyle.Dotted => return true
            case _ => return false
        }
    }

    private func edgeStrokeWidth(style: FlowEdgeStyle): String {
        match (style) {
            case FlowEdgeStyle.Thick => return "3.5"
            case _ => return "1"
        }
    }

    private func edgeThicknessClass(style: FlowEdgeStyle): String {
        match (style) {
            case FlowEdgeStyle.Thick => return "edge-thickness-thick"
            case _ => return "edge-thickness-normal"
        }
    }

    private func edgePatternClass(style: FlowEdgeStyle): String {
        match (style) {
            case FlowEdgeStyle.Dotted => return "edge-pattern-dotted"
            case _ => return "edge-pattern-solid"
        }
    }
}
