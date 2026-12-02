package mermaid4cj.svg

import mermaid4cj.core.*
import mermaid4cj.layout.{GraphDirection, GraphEdge, GraphLayoutOptions, GraphLayoutResult, GraphNode, GraphNodeBox,
    GraphPoint, GraphRoute, layoutGraph}
import mermaid4cj.svg.xml.XmlWriter
import std.collection.{ArrayList, HashMap, HashSet}
import std.math.{ceil, floor}
import std.sort.sort

public class ErSvgWriter {
    public ErSvgWriter() {}

    public func write(diagram: ErDiagram, options: MermaidRenderOptions): String {
        return ErSvgRender(diagram, options).write()
    }
}

private class ErSvgLabel {
    ErSvgLabel(let prepared: MermaidPreparedLabel, let element: MermaidStyleElement, let inherited: MermaidComputedStyle,
        let compact: Bool, let rootFont: MermaidComputedStyle) {}

    prop width: Float64 {
        get() { return prepared.logicalCellWidth }
    }

    prop height: Float64 {
        get() { return prepared.logicalCellHeight }
    }

    prop baseline: Float64 {
        get() {
            let lines = prepared.geometry.lines
            return if (lines.isEmpty()) { 0.0 } else { lines[0].baseline }
        }
    }

    func appendAligned(out: XmlWriter, cx: Float64, cy: Float64, classes: String,
        fill!: ?String = None, inlineStyle!: ?String = None): Unit {
        let geometry = prepared.geometry
        let semantic = !plain() && supportsSemanticCssLabel(geometry)
        if (!plain() && !semantic) {
            append(out, cx, cy, centered: true)
            return
        }
        appendCssLabel(out, geometry, classes, cx, cy - height / 2.0, fill: fill, semanticSpans: semantic,
            inlineStyle: inlineStyle)
    }

    func appendAlignedCell(out: XmlWriter, x: Float64, cy: Float64, column: Int64,
        fill!: ?String = None): Unit {
        let geometry = prepared.geometry
        let role = ["er-attribute-type", "er-attribute-name", "er-attribute-key", "er-attribute-comment"]
        if (geometry.lines.size != 1 || !plain()) {
            if (column == 3 && supportsSemanticCssLabel(geometry)) {
                appendCssLabel(out, geometry, role[column], x, cy - height / 2.0,
                    anchor: None<String>, fill: fill ?? "var(--_m)", semanticSpans: true)
            } else {
                append(out, x, cy)
            }
            return
        }
        out.start("text")
        out.attribute("class", role[column])
        if (column == 2) {
            out.attribute("font-size", svgRouteCoordinate(floor(rootFont.font.size * 0.75 + 0.5)))
        }
        if (let Some(ink) <- fill) {
            out.attribute("fill", ink)
        } else if (column != 1) {
            out.attribute("fill", "var(--_m)")
        }
        out.attribute("x", svgRouteCoordinate(x))
        out.attribute("y", svgRouteCoordinate(cy - height / 2.0 + baseline))
        for (run in geometry.lines[0].runs) {
            out.text(run.run.text)
        }
        out.end()
    }

    private func plain(): Bool {
        for (run in prepared.geometry.parsed.runs) {
            if (run.font.weight != rootFont.font.weight || run.font.italic != rootFont.font.italic ||
                run.font.monospace || run.underline || run.strike || run.href.isSome() || run.color.isSome()) {
                return false
            }
        }
        return true
    }

    func append(out: XmlWriter, cx: Float64, cy: Float64, centered!: Bool = false): Unit {
        let anchor = prepared.geometry.styledPlan.getOrThrow().rootStyle.readProperty("text-anchor") ?? "start"
        let origin = cx + if (centered) {
            match (anchor) {
                case "middle" => 0.0
                case "end" => width / 2.0
                case _ => -width / 2.0
            }
        } else {
            match (anchor) {
                case "middle" => width / 2.0
                case "end" => width
                case _ => 0.0
            }
        }
        let x = origin - prepared.geometry.contentOffsetX
        let y = cy - height / 2.0 - prepared.geometry.inkPadding
        let placed = MermaidLabelLayout.placeStyled(prepared, element, x: x, y: y, inherited: inherited)
        MermaidSvgText.append(out, placed, x: x, y: y, compact: compact, inheritedFont: rootFont)
    }
}

private class ErSvgRow {
    ErSvgRow(let cells: Array<ErSvgLabel>, let height: Float64, let baseline: Float64) {}
}

private class ErSvgNode {
    ErSvgNode(let id: String, let label: ErSvgLabel, let facet: MermaidStyleElement, let shape: MermaidComputedStyle,
        let width: Float64, let height: Float64, let headerHeight: Float64,
        let group!: Bool = false, let localDirection!: ?GraphDirection = None,
        let columns!: Array<Float64> = [], let rows!: Array<ErSvgRow> = [], let authoredStyle!: String = "") {}
}

private class ErSvgEdge {
    ErSvgEdge(let relationship: ErRelationship, let label: ErSvgLabel, let source: Int64, let target: Int64,
        let routeIndex: Int64, let outputId: String) {}
}

private class ErLoopPlan {
    let below: Array<Bool>
    let bands: Array<Float64>
    let widths: Array<Float64>
    let room: Array<Float64>

    ErLoopPlan(nodes: ArrayList<ErSvgNode>, parents: Array<?Int64>, edges: ArrayList<ErSvgEdge>, direction: GraphDirection) {
        below = Array<Bool>(nodes.size, repeat: false)
        bands = Array<Float64>(nodes.size, repeat: 0.0)
        widths = Array<Float64>(edges.size, repeat: 0.0)
        room = Array<Float64>(nodes.size, repeat: 0.0)
        for (i in 0..edges.size) {
            let edge = edges[i]
            let owner = edge.source
            if (owner != edge.target) {
                continue
            }
            if (bands[owner] == 0.0 && !nodes[owner].group) {
                var local = direction
                var parent = parents[owner]
                while (let Some(index) <- parent) {
                    if (let Some(configured) <- nodes[index].localDirection) {
                        local = configured
                        break
                    }
                    parent = parents[index]
                }
                below[owner] = erHorizontal(local)
            }
            let label = edge.label
            let band = if (below[owner]) { label.width + 12.0 } else { label.height + 6.0 }
            widths[i] = max(38.0, band)
            bands[owner] += widths[i]
            let reach = if (below[owner]) { label.height } else { label.width }
            room[owner] = max(room[owner], erLoopLayoutClearance + reach)
        }
    }

    func bodySize(node: ErSvgNode, index: Int64): GraphPoint {
        if (node.group || bands[index] == 0.0) {
            return GraphPoint(node.width, node.height)
        }
        let face = bands[index] + 8.0
        if (below[index]) {
            return GraphPoint(max(node.width, face), node.height)
        }
        return GraphPoint(node.width, if (node.rows.isEmpty()) { max(node.height, face) } else { node.height })
    }

    func placementSize(node: ErSvgNode, index: Int64, size: GraphPoint): GraphPoint {
        if (node.group) {
            return size
        }
        let reserve = 2.0 * room[index]
        return if (below[index]) { GraphPoint(size.x, size.y + reserve) } else { GraphPoint(size.x + reserve, size.y) }
    }
}

private class ErSvgRender {
    let diagram: ErDiagram
    let options: MermaidRenderOptions
    let config: MermaidConfig
    let family: MermaidErConfig
    let resolver: MermaidStyleResolver
    let root: MermaidStyleElement
    let rootStyle: MermaidComputedStyle
    let theme: ThemePaints
    let compactText: Bool
    let defaultCss: Bool
    let paintScope: SvgPaintScope
    let padding: Float64
    let textSize: Float64
    let configuredWidth: ?Float64
    let availableWidth: ?Float64
    let look: String
    let seed: Float64

    ErSvgRender(diagram: ErDiagram, options: MermaidRenderOptions) {
        this.diagram = diagram
        this.options = options
        let config = options.config
        this.config = config
        this.compactText = config.themeCSS.isNone()
        this.defaultCss = options.cssVariables && this.compactText
        let family = config.er
        this.family = family
        let resolver = MermaidStyleResolver(options)
        this.resolver = resolver
        let classes = [options.classPrefix + "-er", "mermaid4cj-er"]
        let root = MermaidStyleElement("svg", id: options.idPrefix, classes: classes)
        this.root = root
        let text = mermaidTextPresentation(options, DiagramKind.Er, MermaidTextRole.Node, options.tokens)
        let rootStyle = resolver.resolveThemePresentation(root, properties: text.rootProperties,
            declarations: text.rootDeclarationFacts)
        this.rootStyle = rootStyle
        this.paintScope = SvgPaintScope(rootStyle, options)
        this.theme = options.tokens.resolve(options.cssVariables, variables: rootStyle.properties,
            declarations: rootStyle.specifiedCustomProperties,
            facts: MermaidStaticColorFacts(currentColor: rootStyle.properties.get("color")))
        this.padding = erNumber(options, "diagramPadding", family.diagramPadding, 8.0)
        this.textSize = erNumber(options, "fontSize", family.fontSize, rootStyle.font.size)
        let configuredWidth = if (options.isConfigExplicit("er.useWidth")) { family.useWidth } else { None<Float64> }
        this.configuredWidth = configuredWidth
        this.availableWidth = options.availableWidth ?? configuredWidth
        this.look = if (options.isConfigExplicit("er.look")) {
            family.look ?? "classic"
        } else if (options.isConfigExplicit("look")) {
            config.look ?? "classic"
        } else {
            "classic"
        }
        this.seed = config.handDrawnSeed ?? 1.0
    }

    func write(): String {
        let declared = ArrayList<ErSvgNode>()
        let indices = HashMap<String, Int64>()
        for (group in diagram.subgraphs) {
            if (!indices.contains(group.id)) {
                indices[group.id] = declared.size
                declared.add(groupNode(group))
            }
        }
        for (entity in diagram.entities) {
            if (!indices.contains(entity.id)) {
                indices[entity.id] = declared.size
                declared.add(entityNode(entity))
            }
        }
        let declarationParents = nodeParents(indices, declared.size)
        let sequence = Array<Int64>(declared.size, {i => if (declared[i].group) { declared.size - i } else {
            declared.size + i
        }})
        let groups = groupPaintOrder(declared, declarationParents)
        // A populated group takes its earliest child's position in the model order.
        let firstChild = Array<?Int64>(declared.size, {_ => None})
        let order = ArrayList<Int64>()
        for (i in 0..declared.size) {
            order.add(i)
            if (!declared[i].group && let Some(parent) <- declarationParents[i]) {
                firstChild[parent] = min(firstChild[parent] ?? sequence[i], sequence[i])
            }
        }
        var at = groups.size
        while (at > 0) {
            at--
            let group = groups[at]
            sequence[group] = firstChild[group] ?? sequence[group]
            if (let Some(parent) <- declarationParents[group]) {
                firstChild[parent] = min(firstChild[parent] ?? sequence[group], sequence[group])
            }
        }
        sort(order, lessThan: {a, b => if (sequence[a] == sequence[b]) { a > b } else { sequence[a] < sequence[b] }})
        let nodes = ArrayList<ErSvgNode>()
        let positions = Array<Int64>(declared.size, repeat: 0)
        for (i in order) {
            positions[i] = nodes.size
            indices[declared[i].id] = nodes.size
            nodes.add(declared[i])
        }
        let parents = Array<?Int64>(nodes.size, {i => declarationParents[order[i]].map({parent => positions[parent]})})
        let edges = ArrayList<ErSvgEdge>()
        let graphEdges = ArrayList<GraphEdge>()
        let entityIds = HashMap<String, String>()
        for (i in 0..diagram.entities.size) {
            let id = diagram.entities[i].id
            entityIds[id] = "entity-${id}-${i}"
        }
        for (index in 0..diagram.relationships.size) {
            let relationship = diagram.relationships[index]
            if (let Some(source) <- indices.get(relationship.source) && let Some(target) <- indices.get(relationship.target)) {
                let label = prepare(relationship.label, "er-relationship-label", root, rootStyle,
                    floor(textSize * 0.875 + 0.5), limit: 200.0, span: relationship.labelSpan, centered: true)
                let labelWidth = if (relationship.label.isEmpty()) { 0.0 } else { label.width + 12.0 }
                let labelHeight = if (relationship.label.isEmpty()) { 0.0 } else { label.height + 4.0 }
                // An ER loop is painted on one side of its actual box. Sending it
                // through the generic router would consume ports and reserve an unused detour.
                var routeIndex: Int64 = -1
                if (source != target) {
                    routeIndex = graphEdges.size
                    graphEdges.add(GraphEdge(source, target, labelWidth: labelWidth, labelHeight: labelHeight,
                        curvedBank: true))
                }
                let sourceId = relationship.sourceDbId ?? entityIds.get(relationship.source) ?? relationship.source
                let targetId = relationship.targetDbId ?? entityIds.get(relationship.target) ?? relationship.target
                edges.add(ErSvgEdge(relationship, label, source, target, routeIndex, "id_${sourceId}_${targetId}_${index}"))
            }
        }
        let direction = erGraphDirection(diagram.direction)
        let useConfiguredDirection = !diagram.directionDeclared && (match (diagram.direction) {
            case ErDirection.TB => options.isConfigExplicit("er.layoutDirection")
            case _ => false
        })
        let configured = if (useConfiguredDirection) {
            match (family.layoutDirection ?? "") {
                case "LR" => GraphDirection.LR
                case "RL" => GraphDirection.RL
                case "BT" => GraphDirection.BT
                case "TB" => GraphDirection.TB
                case _ => direction
            }
        } else {
            direction
        }
        let algorithm = if (options.isConfigExplicit("er.layout")) {
            family.layout ?? "dagre"
        } else if (options.isConfigExplicit("layout")) {
            config.layout ?? "dagre"
        } else {
            "dagre"
        }
        let relationships = graphEdges.toArray()
        let hasLoops = edges.size != relationships.size
        let plan = ErLoopPlan(nodes, parents, edges, configured)
        let initial = placeGraph(nodes, parents, relationships, plan, configured, algorithm,
            allowTurn: !hasLoops && !useConfiguredDirection)
        // Width can turn the layout, while the authored scope still owns the loop side.
        let graph = if (hasLoops && !useConfiguredDirection && erHorizontal(configured) &&
            let Some(budget) <- availableWidth && budget > 0.0 && budget < 640.0 && initial.bounds.width > budget) {
            let turned = placeGraph(nodes, parents, relationships, plan, GraphDirection.TB, algorithm,
                allowTurn: false)
            if (turned.nodes.size == nodes.size && turned.bounds.width < initial.bounds.width) {
                turned
            } else {
                initial
            }
        } else {
            initial
        }
        if (graph.nodes.size != nodes.size) {
            throw IllegalArgumentException("ER graph layout could not place all entities and groups")
        }
        let measuredBodies = Array<GraphNodeBox>(nodes.size, {i =>
            let envelope = graph.nodes[i]
            let size = plan.bodySize(nodes[i], i)
            if (nodes[i].group || plan.bands[i] == 0.0) { envelope } else {
                GraphNodeBox(envelope.x + (envelope.width - size.x) / 2.0,
                    envelope.y + (envelope.height - size.y) / 2.0, size.x, size.y)
            }
        })

        let titleSource = options.title ?? diagram.title ?? ""
        let title = prepare(titleSource, "er-title", root, rootStyle, textSize,
            limit: availableWidth.map({width => max(1.0, width - 2.0 * padding)}) ?? 4000.0,
            bold: true, centered: true)
        let titleMargin = erNumber(options, "titleTopMargin", family.titleTopMargin, 12.0)
        let titleExtra = if (titleSource.isEmpty()) { 0.0 } else { title.height + titleMargin }
        let measuredPaints = edgePaints(graph, measuredBodies, relationships, edges, plan, parents)
        let ink = paintedBounds(graph.bounds, measuredBodies, nodes, edges, measuredPaints)
        let span = max(1.0, max(configuredWidth ?? 0.0, max(ink.width, title.width + 2.0 * padding)))
        let width = ceil(span)
        let height = ceil(max(1.0, ink.height + titleExtra))
        let xOffset = (span - ink.width) / 2.0 - ink.x
        let out = StringBuilder(4096 + diagram.source.size)
        let widthText = svgRouteCoordinate(width)
        let heightText = svgRouteCoordinate(height)
        let sizing = if (family.useMaxWidth ?? true) { "max-width:100%;height:auto" } else { "max-width:none;height:auto" }
        let font = if (compactText) { mermaidSvgFontCss(rootStyle) } else { "" }
        let alignedRoot = defaultCss && look == "classic"
        let rootCss = if (defaultCss) {
            svgFitFirstStyle(theme.rootStyle + ";" + font, sizing)
        } else {
            theme.rootStyle + ";" + font + sizing
        }
        let svg = SvgDocument(out, options, String.join(root.classes, delimiter: " "),
            "0 0 " + widthText + " " + heightText, widthText, heightText, rootCss,
            diagram: if (defaultCss) { Some("er") } else { None<String> }, alignedTheme: if (alignedRoot) {
                Some(SvgDocumentTheme(theme, rootStyle.font, family.useMaxWidth ?? true))
            } else {
                None<SvgDocumentTheme>
            })
        let document = svg.body
        let alignedEntities = svg.usesAlignedTheme
        let dy = titleExtra - ink.y
        let placeTitle = alignedEntities && !titleSource.isEmpty() && !options.isConfigExplicit("er.titleTopMargin")
        if (!titleSource.isEmpty()) {
            if (placeTitle) {
                appendCssLabel(document, title.prepared.geometry, "er-title", width / 2.0, padding, title: true)
            } else {
                title.append(document, width / 2.0, padding + titleMargin / 2.0 + title.height / 2.0, centered: true)
            }
        }
        let shiftBox = {box: GraphNodeBox => GraphNodeBox(box.x + xOffset, box.y + dy, box.width, box.height)}
        let shiftPoint = {point: GraphPoint => GraphPoint(point.x + xOffset, point.y + dy)}
        let bodies = if (placeTitle) {
            Array<GraphNodeBox>(nodes.size, {i => shiftBox(measuredBodies[i])})
        } else { measuredBodies }
        let drawGraph = if (placeTitle) {
            let routes = Array<GraphRoute>(graph.routes.size, {i =>
                let route = graph.routes[i]
                GraphRoute(Array<GraphPoint>(route.points.size, {k => shiftPoint(route.points[k])}),
                    labelCenter: route.labelCenter.map(shiftPoint), feedback: route.feedback)
            })
            GraphLayoutResult(Array<GraphNodeBox>(nodes.size, {i => shiftBox(graph.nodes[i])}), routes,
                shiftBox(graph.bounds), ranks: graph.ranks, effectiveDirection: graph.effectiveDirection,
                effectiveLayout: graph.effectiveLayout)
        } else { graph }
        let paints = if (placeTitle) {
            edgePaints(drawGraph, bodies, relationships, edges, plan, parents)
        } else { measuredPaints }
        let translated = !placeTitle && (!alignedEntities || xOffset != 0.0 || dy != 0.0)
        if (translated) {
            document.start("g")
            document.attribute("transform", "translate(${coordinate(xOffset)} ${coordinate(dy)})")
        }
        let groupOrder = Array<Int64>(groups.size, {i => positions[groups[i]]})
        if (!groupOrder.isEmpty() || !compactText) {
            let crossings = HashMap<Int64, ArrayList<Float64>>()
            if (alignedEntities && !groupOrder.isEmpty()) {
                for (i in 0..drawGraph.routes.size) {
                    let route = drawGraph.routes[i]
                    for (point in route.points) {
                        recordSvgGroupCrossing(crossings, point.y, point.x)
                    }
                    // A straight compound route can omit collinear boundary points.
                    // Its intersections must still reserve room in the group title.
                    if (route.points.size == 2 && route.points[0].x == route.points[1].x) {
                        let edge = relationships[i]
                        if (parents[edge.source] != parents[edge.target]) {
                            let top = min(route.points[0].y, route.points[1].y)
                            let bottom = max(route.points[0].y, route.points[1].y)
                            let x = route.points[0].x
                            for (endpoint in [edge.source, edge.target]) {
                                var parent = parents[endpoint]
                                while (let Some(group) <- parent) {
                                    let y = bodies[group].y
                                    if (y > top && y < bottom) {
                                        recordSvgGroupCrossing(crossings, y, x)
                                    }
                                    parent = parents[group]
                                }
                            }
                        }
                    }
                }
            }
            document.start("g")
            document.attribute("class", "er-groups")
            for (i in groupOrder) {
                if (alignedEntities) {
                    appendAlignedGroup(document, nodes[i], bodies[i], crossings)
                } else {
                    appendNode(document, nodes[i], bodies[i], i)
                }
            }
            document.end()
        }
        var hasPaths = false
        var hasLabels = false
        for (i in 0..edges.size) {
            hasPaths = hasPaths || !paints[i].path.commands.isEmpty()
            hasLabels = hasLabels || (paints[i].labelCenter.isSome() && !edges[i].relationship.label.isEmpty())
        }
        if (hasPaths || !compactText) {
            document.start("g")
            document.attribute("class", "er-relationships")
            if (compactText) {
                document.attribute("fill", "none")
                document.attribute("stroke", erPaint(family.stroke, "er.stroke", theme.line))
            }
            document.attribute("stroke-linecap", "round")
            for (i in 0..edges.size) {
                appendRelationship(document, edges[i], paints[i], i)
            }
            document.end()
        }
        if (hasLabels || !compactText) {
            document.start("g")
            document.attribute("class", "er-relationship-labels")
            if (defaultCss && hasLabels) {
                document.attribute("font-size", svgRouteCoordinate(floor(textSize * 0.875 + 0.5)))
            }
            for (i in 0..edges.size) {
                appendRelationshipLabel(document, edges[i], paints[i].labelCenter)
            }
            document.end()
        }
        document.start("g")
        document.attribute("class", "er-entities")
        if (alignedEntities) {
            document.finishStart()
        }
        for (i in 0..nodes.size) {
            if (!nodes[i].group) {
                let node = nodes[i]
                if (alignedEntities) {
                    appendAlignedEntity(document, node, bodies[i])
                } else {
                    appendNode(document, node, bodies[i], i)
                }
            }
        }
        document.end()
        // Markers are referenced via url(#id); SVG allows <defs> anywhere, so
        // emit them after content to match the renderer’s content-first order.
        // In aligned mode, markers are drawn inline; no <defs> needed.
        if (!defaultCss) {
            appendMarkers(document, edges, paints)
        }
        if (translated) {
            document.end()
        }
        return svg.finish()
    }

    private func placeGraph(nodes: ArrayList<ErSvgNode>, parents: Array<?Int64>, edges: Array<GraphEdge>,
        plan: ErLoopPlan, direction: GraphDirection, algorithm: String, allowTurn!: Bool): GraphLayoutResult {
        let graphNodes = Array<GraphNode>(nodes.size, {i =>
            let node = nodes[i]
            let body = plan.bodySize(node, i)
            let envelope = plan.placementSize(node, i, body)
            let span = max(0.0, max(body.x, body.y) - 28.0)
            let groupPadding = 20.0
            // The core adds its padding to the header. ER supplies the extra
            // height above its normal top padding, not the full title band.
            let header = if (node.group) { max(0.0, node.headerHeight - groupPadding) } else { node.headerHeight }
            let portSpan = if (plan.bands[i] == 0.0) { span } else {
                min(span, if (plan.below[i]) { body.y } else { body.x })
            }
            GraphNode(envelope.x, envelope.y, parent: parents[i], container: node.group,
                localDirection: node.localDirection, headerWidth: node.label.width,
                headerHeight: header, padding: groupPadding,
                sideSpan: if (node.group) { None<Float64> } else { Some(portSpan) })
        })
        return layoutGraph(graphNodes, edges,
            options: GraphLayoutOptions(direction: direction, layout: algorithm,
                nodeSpacing: erNumber(options, "nodeSpacing", family.nodeSpacing, 48.0),
                rankSpacing: erNumber(options, "rankSpacing", family.rankSpacing, 64.0), edgeSpacing: 20.0,
                padding: padding, availableWidth: availableWidth, lineHops: "disabled",
                nodePlacementStrategy: config.elk.nodePlacementStrategy ?? "BRANDES_KOEPF",
                allowDirectionAdaptation: allowTurn, alignRankToEdges: false,
                compoundPortSpacing: if (algorithm == "dagre") { 24.0 } else { 0.0 }))
    }

    private func edgePaints(graph: GraphLayoutResult, bodies: Array<GraphNodeBox>, relationships: Array<GraphEdge>,
        edges: ArrayList<ErSvgEdge>, plan: ErLoopPlan, parents: Array<?Int64>): Array<ErSvgEdgePaint> {
        let inset = Array<GraphRoute>(relationships.size, {i =>
            let edge = relationships[i]
            svgInsetRoute(graph.routes[i], graph.nodes[edge.source], graph.nodes[edge.target], bodies[edge.source], bodies[edge.target])
        })
        let routes = if (graph.effectiveLayout == "dagre") { erSpreadPorts(inset, relationships, bodies) } else { inset }
        let ranks = HashMap<String, GraphNodeBox>()
        let keys = Array<String>(bodies.size, {i => "${parents[i] ?? -1}:${graph.ranks[i]}"})
        for (i in 0..bodies.size) {
            let box = bodies[i]
            let band = ranks.get(keys[i]) ?? box
            let x = min(band.x, box.x)
            let y = min(band.y, box.y)
            let right = max(band.x + band.width, box.x + box.width)
            let bottom = max(band.y + band.height, box.y + box.height)
            ranks[keys[i]] = GraphNodeBox(x, y, right - x, bottom - y)
        }
        let consumed = Array<Float64>(bodies.size, repeat: 0.0)
        return Array<ErSvgEdgePaint>(edges.size, {i =>
            let edge = edges[i]
            let index = edge.source
            let source = bodies[index]
            if (index != edge.target) {
                let route = routes[edge.routeIndex]
                let sameScope = parents[index] == parents[edge.target]
                let label = if (sameScope && keys[index] != keys[edge.target] && route.points.size == 2 &&
                    route.points[0].x == route.points[1].x) {
                    let a = ranks[keys[index]]
                    let b = ranks[keys[edge.target]]
                    let (upper, lower) = if (a.y < b.y) { (a, b) } else { (b, a) }
                    let bottom = upper.y + upper.height
                    route.labelCenter.flatMap({center => if (bottom < lower.y && center.x == route.points[0].x) {
                        Some(GraphPoint(center.x, (bottom + lower.y) / 2.0))
                    } else { None<GraphPoint> }})
                } else { None<GraphPoint> }
                let settled = if (label.isSome()) {
                    GraphRoute(route.points, labelCenter: label, feedback: route.feedback)
                } else { route }
                erRelationshipPaint(settled, source, bodies[edge.target], erHorizontal(graph.effectiveDirection),
                    centerStraightLabel: sameScope && label.isNone())
            } else {
                let below = plan.below[index]
                let length = if (below) { source.width } else { source.height }
                let scale = min(1.0, max(0.0, length - 8.0) / plan.bands[index])
                let band = plan.widths[i] * scale
                let at = consumed[index] + band / 2.0 - plan.bands[index] * scale / 2.0
                consumed[index] += band
                let label = edge.label
                erLoopPaint(source, below, at, band, label.width, label.height)
            }
        })
    }

    private func paintedBounds(bounds: GraphNodeBox, bodies: Array<GraphNodeBox>, nodes: ArrayList<ErSvgNode>,
        edges: ArrayList<ErSvgEdge>, paints: Array<ErSvgEdgePaint>): GraphNodeBox {
        var left = 0.0
        var top = 0.0
        var right = bounds.width
        var bottom = bounds.height
        for (i in 0..nodes.size) {
            let box = bodies[i]
            let stroke = nodes[i].shape.properties.get("stroke-width")
                .flatMap({value => mermaidCssLength(value)}).getOrDefault({=> 1.0})
            let room = stroke / 2.0 + if (look == "handDrawn") { 3.0 } else { 0.0 }
            left = min(left, box.x - room)
            top = min(top, box.y - room)
            right = max(right, box.x + box.width + room)
            bottom = max(bottom, box.y + box.height + room)
        }
        for (i in 0..paints.size) {
            let paint = paints[i]
            if (paint.path.commands.isEmpty()) {
                continue
            }
            let bounds = paint.path.bounds
            // The crow foot is twelve px across; reserve a half stroke as well.
            let loopPadding = if (edges[i].source == edges[i].target) { padding } else { 0.0 }
            let room = max(6.5, loopPadding) + if (look == "handDrawn") { 3.0 } else { 0.0 }
            left = min(left, bounds.x - room)
            top = min(top, bounds.y - room)
            right = max(right, bounds.x + bounds.width + room)
            bottom = max(bottom, bounds.y + bounds.height + room)
            if (let Some(center) <- paint.labelCenter && !edges[i].relationship.label.isEmpty()) {
                let label = edges[i].label
                left = min(left, center.x - label.width / 2.0 - 4.0 - loopPadding)
                top = min(top, center.y - label.height / 2.0 - loopPadding)
                right = max(right, center.x + label.width / 2.0 + 4.0 + loopPadding)
                bottom = max(bottom, center.y + label.height / 2.0 + loopPadding)
            }
        }
        return GraphNodeBox(left, top, right - left, bottom - top)
    }

    private func nodeParents(indices: HashMap<String, Int64>, count: Int64): Array<?Int64> {
        let parents = Array<?Int64>(count, {_ => None})
        // First declared group wins, as in ErDiagram.parentOf. Break a membership
        // cycle at the final link encountered without dropping any of its groups.
        for (group in diagram.subgraphs) {
            let owner = indices[group.id]
            for (member in group.members) {
                if (let Some(index) <- indices.get(member)) {
                    if (parents[index].isNone() && index != owner) {
                        parents[index] = Some(owner)
                    }
                }
            }
        }
        let states = Array<Int64>(count, repeat: 0)
        for (i in 0..count) {
            if (states[i] != 0) {
                continue
            }
            let chain = ArrayList<Int64>()
            var next = Some(i)
            while (let Some(index) <- next) {
                if (states[index] != 0) {
                    if (states[index] == 1) {
                        parents[chain[chain.size - 1]] = None<Int64>
                    }
                    break
                }
                chain.add(index)
                states[index] = 1
                next = parents[index]
            }
            for (index in chain) {
                states[index] = 2
            }
        }
        return parents
    }

    private func groupPaintOrder(nodes: ArrayList<ErSvgNode>, parents: Array<?Int64>): Array<Int64> {
        let ordered = ArrayList<Int64>()
        let pending = ArrayList<Int64>()
        let children = Array<ArrayList<Int64>>(nodes.size, {_ => ArrayList<Int64>()})
        for (i in 0..nodes.size) {
            if (!nodes[i].group) {
                continue
            }
            if (let Some(parent) <- parents[i]) {
                children[parent].add(i)
            } else {
                pending.add(i)
            }
        }
        // Group declarations close in postorder. Emit parents first and paint
        // sibling groups in reverse close order, as in the compound model.
        while (!pending.isEmpty()) {
            let group = pending.remove(at: pending.size - 1)
            ordered.add(group)
            for (child in children[group]) {
                pending.add(child)
            }
        }
        return ordered.toArray()
    }

    private func groupNode(group: ErSubgraph): ErSvgNode {
        let classes = group.classes.toArray()
        let facet = nodeFacet(group.id, "er-group", classes, "er-groups")
        let inline = nodeInline(classes, group.cssStyles)
        let nodeStyle = resolveNode(facet, inline)
        let limit = availableWidth.map({width => min(4000.0, max(1.0, width - 2.0 * padding - 40.0))}) ?? 4000.0
        let label = prepare(group.title, "er-group-label", facet, nodeStyle, nodeStyle.font.size,
            limit: limit, span: group.titleSpan, centered: true)
        let shape = shapeStyle(facet, nodeStyle, "er-group-box", inline, group: true)
        return ErSvgNode(group.id, label, facet, shape, max(96.0, label.width + 28.0), 0.0, label.height + 16.0,
            group: true, localDirection: group.direction.map({value => erGraphDirection(value)}), authoredStyle: inline)
    }

    private func entityNode(entity: ErEntity): ErSvgNode {
        let classes = entity.cssClasses.split(" ")
        let facet = nodeFacet(entity.id, "er-entity", classes, "er-entities")
        let inline = nodeInline(classes, entity.cssStyles)
        let nodeStyle = resolveNode(facet, inline)
        let nameSize = nodeStyle.font.size
        let explicitSize = options.isConfigExplicit("er.fontSize") || nameSize != textSize
        let rowSize = if (explicitSize) { nameSize } else { floor(nameSize * 0.875 + 0.5) }
        let keySize = if (explicitSize) { nameSize } else { floor(nameSize * 0.75 + 0.5) }
        let cellPadding = erNumber(options, "entityPadding", family.entityPadding, 12.0)
        let boxPadding = erNumber(options, "entityPadding", family.entityPadding, 18.0)
        let headerPadding = erNumber(options, "entityPadding", family.entityPadding, 9.0)
        let maxBox = availableWidth.map({width => max(1.0, width - 2.0 * padding)})
        let nameLimit = maxBox.map({width => min(240.0, max(1.0, width - 2.0 * boxPadding))}) ?? 240.0
        let label = prepare(entity.label, "er-entity-name", facet, nodeStyle, nameSize, limit: nameLimit,
            span: entity.aliasSpan ?? entity.sourceSpan, centered: true)
        let minimumWidth = erNumber(options, "minEntityWidth", family.minEntityWidth, 96.0)
        let minimumHeight = erNumber(options, "minEntityHeight", family.minEntityHeight, 0.0)
        let shape = shapeStyle(facet, nodeStyle, "er-entity-box", inline)
        let nameHeight = max(label.height, floor(nameSize * 1.5 + 0.5))
        if (entity.attributes.isEmpty()) {
            return ErSvgNode(entity.id, label, facet, shape, max(minimumWidth, label.width + 2.0 * boxPadding),
                max(minimumHeight, nameHeight + 2.0 * cellPadding), 0.0, authoredStyle: inline)
        }

        let roles = ["er-attribute-type", "er-attribute-name", "er-attribute-key", "er-attribute-comment"]
        let limits = [4000.0, 4000.0, 4000.0, 260.0]
        let sizes = [rowSize, rowSize, keySize, rowSize]
        let widths = Array<Float64>(4, {_ => 0.0})
        let measured = ArrayList<Array<ErSvgLabel>>()
        for (attribute in entity.attributes) {
            let spans = attributeSpans(attribute)
            let values = attributeValues(attribute)
            let cells = Array<ErSvgLabel>(
                4,
                {
                    i => prepare(values[i], roles[i], facet, nodeStyle, sizes[i], limit: limits[i],
                        muted: i != 1, span: spans[i])
                }
            )
            for (i in 0..4) {
                widths[i] = max(widths[i], cells[i].width)
            }
            measured.add(cells)
        }
        var columnCount: Int64 = 0
        var content = 0.0
        for (width in widths) {
            if (width > 0.0) {
                columnCount++
                content += width
            }
        }
        let gap = 16.0
        let margins = 2.0 * cellPadding + Float64(max(0, columnCount - 1)) * gap
        let room = maxBox.map({width => max(1.0, width - margins)}) ?? content
        let reflow = content > room
        if (reflow) {
            let floors = [widths[0], min(widths[1], rowSize * 3.0), widths[2], min(widths[3], rowSize * 2.0)]
            let base = floors[0] + floors[1] + floors[2] + floors[3]
            for (i in 0..4) {
                if (widths[i] > 0.0) {
                    widths[i] = if (base >= room) {
                        max(1.0, widths[i] * room / content)
                    } else {
                        floors[i] + (widths[i] - floors[i]) * (room - base) / (content - base)
                    }
                }
            }
            content = room
        }
        let width = max(minimumWidth, max(label.width + 2.0 * boxPadding, content + margins))
        let spare = if (columnCount == 0) { 0.0 } else { max(0.0, width - content - margins) / Float64(columnCount) }
        let columns = Array<Float64>(4, {_ => 0.0})
        var x = cellPadding
        for (i in 0..4) {
            columns[i] = x
            if (widths[i] > 0.0) {
                x += widths[i] + gap + spare
            }
        }
        let rows = ArrayList<ErSvgRow>()
        let head = nameHeight + 2.0 * headerPadding
        var height = head
        for (row in 0..measured.size) {
            let attribute = entity.attributes[row]
            let values = attributeValues(attribute)
            let spans = attributeSpans(attribute)
            let cells = measured[row]
            for (i in 0..4) {
                if (widths[i] > 0.0 && cells[i].width > widths[i] + 0.000001) {
                    cells[i] = prepare(values[i], roles[i], facet, nodeStyle, sizes[i], limit: max(1.0, widths[i]),
                        muted: i != 1, span: spans[i])
                }
            }
            let nominalHeight = floor(rowSize * 1.5 + 0.5)
            var baseline = nominalHeight / 2.0 + rowSize * 0.35
            if (reflow || !defaultCss) {
                for (cell in cells) {
                    baseline = max(baseline, cell.baseline)
                }
            }
            var rowHeight = nominalHeight
            for (cell in cells) {
                if (cell.width > 0.0) {
                    let height = if (reflow || !defaultCss) {
                        cell.height - cell.baseline + baseline
                    } else {
                        cell.height
                    }
                    rowHeight = max(rowHeight, height)
                }
            }
            rows.add(ErSvgRow(cells, rowHeight + 9.0, baseline + 4.5))
            height += rowHeight + 9.0
        }
        return ErSvgNode(entity.id, label, facet, shape, width, max(minimumHeight, height), head,
            columns: columns, rows: rows.toArray(), authoredStyle: inline)
    }

    private func attributeValues(attribute: ErAttribute): Array<String> {
        return [erGenericText(attribute.attributeType), erGenericText(attribute.name),
            String.join(attribute.keys.toArray(), delimiter: ", "), attribute.comment]
    }

    private func attributeSpans(attribute: ErAttribute): Array<?MermaidSourceSpan> {
        return [attribute.typeSpan, attribute.nameSpan, None<MermaidSourceSpan>, attribute.commentSpan]
    }

    private func prepare(source: String, role: String, parent: MermaidStyleElement, inherited: MermaidComputedStyle,
        size: Float64, limit!: Float64 = 4000.0, muted!: Bool = false, bold!: Bool = false,
        span!: ?MermaidSourceSpan = None, centered!: Bool = false): ErSvgLabel {
        let presentation = HashMap<String, String>()
        presentation["font-size"] = "${svgRouteCoordinate(size)}px"
        presentation["text-anchor"] = if (centered) { "middle" } else { "start" }
        if (inherited.properties.contains("stroke")) {
            presentation["stroke"] = "none"
        }
        let inheritedColor = inherited.properties.get("color") ?? theme.foreground
        let rootColor = rootStyle.properties.get("color") ?? theme.foreground
        presentation["fill"] = if (inheritedColor != rootColor) {
            inheritedColor
        } else if (muted) {
            theme.muted
        } else {
            theme.foreground
        }
        if (bold) {
            presentation["font-weight"] = "700"
        }
        let element = MermaidStyleElement("text", classes: [role], attributes: presentation, parent: parent)
        let labelRole = if (role == "er-attribute-key") { MermaidLabelRole.Key } else { MermaidLabelRole.Node }
        let profile = MermaidLabelProfile.forKind(DiagramKind.Er, role: labelRole)
        if (defaultCss && (role == "er-entity-name" || role == "er-relationship-label" ||
            (role == "er-attribute-comment" && availableWidth.isNone())) &&
            !(source.contains("<") && source.toAsciiLower().contains("style"))) {
            profile.withSemanticSpans()
        }
        let label = MermaidLabelLayout.prepareStyled(source, profile, element,
            resolver, measurer: options.textMeasurer, inherited: inherited, availableWidth: limit,
            fontRevision: options.fontRevision, span: span)
        return ErSvgLabel(label, element, inherited, compactText, rootStyle)
    }

    private func nodeFacet(id: String, role: String, classNames: Array<String>, layer: String): MermaidStyleElement {
        let names = ArrayList<String>()
        names.add(role)
        for (name in classNames) {
            if (!name.isEmpty() && name != "default") {
                names.add(name)
            }
        }
        let attrs = HashMap<String, String>()
        attrs["data-id"] = id
        return MermaidStyleElement("g", id: options.idPrefix + "-" + id, classes: names.toArray(), attributes: attrs,
            parent: MermaidStyleElement("g", classes: [layer], parent: root))
    }

    private func nodeInline(classes: Array<String>, direct: ArrayList<String>): String {
        return String.join(diagram.compiledDeclarations(classes), delimiter: ";") + ";" +
            String.join(direct.toArray(), delimiter: ";")
    }

    private func resolveNode(facet: MermaidStyleElement, inline: String): MermaidComputedStyle {
        let presentation = HashMap<String, String>()
        presentation["font-size"] = "${svgRouteCoordinate(textSize)}px"
        presentation["fill"] = theme.foreground
        return resolver.resolve(facet, inherited: rootStyle, inlineStyle: inline, presentation: presentation)
    }

    private func shapeStyle(facet: MermaidStyleElement, inherited: MermaidComputedStyle, role: String, inline: String,
        group!: Bool = false): MermaidComputedStyle {
        let presentation = HashMap<String, String>()
        presentation["fill"] = if (group) { theme.surfaceAlt } else if (options.isConfigExplicit("er.fill")) {
            family.fill ?? theme.surface
        } else {
            theme.surface
        }
        presentation["stroke"] = if (options.isConfigExplicit("er.stroke")) { family.stroke ?? theme.border } else { theme.border }
        presentation["stroke-width"] = "1"
        return resolver.resolve(MermaidStyleElement("rect", classes: [role], parent: facet),
            inherited: inherited, inlineStyle: inline, presentation: presentation)
    }

    private func appendNode(out: XmlWriter, node: ErSvgNode, box: GraphNodeBox, index: Int64): Unit {
        out.start("g")
        out.attribute("class", String.join(node.facet.classes, delimiter: " "))
        if (!compactText) {
            out.attribute("id", node.facet.id)
        }
        out.attribute("data-id", node.id)
        let role = if (node.group) { "er-group-box" } else { "er-entity-box" }
        let radius = if (look == "neo") { 6.0 } else { 4.0 }
        let stroke = node.shape.properties.get("stroke") ?? theme.border
        let overrides = HashMap<String, String>()
        if (look == "handDrawn") {
            overrides["stroke"] = "none"
        }
        startRect(out, role, box.x, box.y, box.width, box.height)
        out.attribute("rx", svgRouteCoordinate(radius))
        appendSvgElementPaint(out, compactSvgPaintCss(node.shape, theme.surface, scope: paintScope, leaf: true,
            overrides: overrides), compactText, parentColor: rootStyle.readProperty("color"))
        out.end()
        if (look == "handDrawn") {
            let rough = MermaidRoughShape(seed: seed + Float64(index), strokeWidth: 1.0)
            let outline = rough.rectangle(box.x, box.y, box.width, box.height, filled: false)
            out.start("path")
            out.attribute("class", "er-rough-outline")
            out.attribute("fill", "none")
            out.attribute("stroke", stroke)
            out.attribute("d", svgCoordinates(outline.outline.svg(), compactText))
            out.end()
        }
        let header = if (node.group || !node.rows.isEmpty()) { node.headerHeight } else { box.height }
        if (!node.rows.isEmpty()) {
            var y = box.y + header
            for (i in 0..node.rows.size) {
                let row = node.rows[i]
                if (i % 2 == 0) {
                    startRect(out, "er-row-stripe", box.x + 0.5, y, max(0.0, box.width - 1.0), row.height)
                    out.attribute("fill", theme.background)
                    out.attribute("fill-opacity", "0.45")
                    out.end()
                }
                for (c in 0..row.cells.size) {
                    let cell = row.cells[c]
                    if (cell.width > 0.0) {
                        cell.append(out, box.x + node.columns[c], y + row.baseline + cell.height / 2.0 - cell.baseline)
                    }
                }
                y += row.height
            }
            out.start("path")
            out.attribute("class", "er-divider")
            out.attribute("d", "M${coordinate(box.x)} ${coordinate(box.y + header)}H${coordinate(box.x + box.width)}")
            out.attribute("stroke", stroke)
            out.end()
        }
        node.label.append(out, box.x + box.width / 2.0, box.y + header / 2.0, centered: true)
        out.end()
    }

    private func appendAlignedEntity(out: XmlWriter, node: ErSvgNode, box: GraphNodeBox): Unit {
        let halfWidth = box.width / 2.0
        let halfHeight = box.height / 2.0
        let x = svgRouteCoordinate(box.x + halfWidth)
        let y = svgRouteCoordinate(box.y + halfHeight)
        out.start("g")
        out.attribute("class", String.join(node.facet.classes, delimiter: " "))
        out.identifier("data-id", node.id)
        out.attribute("transform", "translate(${x},${y})")
        let baseFill = erPaint(family.fill, "er.fill", theme.surface)
        let baseStroke = erPaint(family.stroke, "er.stroke", theme.border)
        let fill = node.shape.readProperty("fill") ?? baseFill
        let ink = alignedContrast(node, fill, fill != baseFill)
        appendAlignedBox(out, box.width, box.height, baseFill, baseStroke,
            css: alignedShapeCss(node, baseFill, baseStroke))
        if (node.rows.isEmpty()) {
            let color = node.label.inherited.readProperty("color")
            let explicitColor = color.isSome() && color != rootStyle.readProperty("color")
            node.label.appendAligned(out, 0.0, 0.0, "er-entity-name",
                fill: if (explicitColor) { None<String> } else { ink },
                inlineStyle: if (explicitColor) { color.map({value => "fill:${value};"}) } else { None<String> })
        } else {
            let top = node.headerHeight - halfHeight
            appendAlignedRows(out, node, box, top, baseStroke, ink, fill != baseFill)
        }
        out.end()
    }

    private func alignedContrast(node: ErSvgNode, fill: String, authored: Bool): ?String {
        let explicitInk = node.label.inherited.readProperty("color")
        if (explicitInk.isSome() && explicitInk != rootStyle.readProperty("color")) {
            return explicitInk
        }
        let opacity = node.shape.length("opacity", percentBase: 1.0) ?? 1.0
        let fillOpacity = node.shape.length("fill-opacity", percentBase: 1.0) ?? 1.0
        return if (authored && opacity * fillOpacity >= 0.5) {
            mermaidContrastInk(fill, true, node.shape.properties)
        } else { None<String> }
    }

    private func alignedShapeCss(node: ErSvgNode, baseFill: String, baseStroke: String,
        outline!: Bool = false): String {
        let css = StringBuilder()
        let supported = ["fill", "fill-opacity", "stroke", "stroke-width", "stroke-dasharray", "stroke-dashoffset",
            "stroke-linecap", "stroke-linejoin", "stroke-opacity", "opacity", "rx", "ry", "visibility", "display"]
        let written = HashSet<String>()
        let order = ArrayList<String>()
        for ((name, _) in stateSvgAuthoredDeclarations(node.authoredStyle)) {
            if (supported.contains(name) && !written.contains(name)) {
                order.add(name)
                written.add(name)
            }
        }
        for (name in supported) {
            if (!written.contains(name)) { order.add(name) }
        }
        for (name in order) {
            if (outline && (name == "fill" || name == "fill-opacity")) { continue }
            if (let Some(value) <- node.shape.readProperty(name)) {
                let base = match (name) {
                    case "fill" => baseFill
                    case "stroke" => baseStroke
                    case "stroke-width" | "stroke-opacity" | "fill-opacity" | "opacity" => "1"
                    case _ => ""
                }
                if (value != base) { css.append("${name}:${value};") }
            }
        }
        let rules = css.toString()
        return if (rules.isEmpty()) { "rx:var(--_r)" } else { "rx:var(--_r);" + rules }
    }

    private func appendAlignedGroup(out: XmlWriter, node: ErSvgNode, box: GraphNodeBox,
        crossings: HashMap<Int64, ArrayList<Float64>>): Unit {
        let stroke = erPaint(family.stroke, "er.stroke", theme.border)
        let fill = node.shape.readProperty("fill") ?? theme.surfaceAlt
        let authored = fill != theme.surfaceAlt
        out.start("g")
        out.attribute("class", String.join(node.facet.classes, delimiter: " "))
        out.attribute("data-id", node.id)
        out.start("rect")
        out.attribute("class", "er-group-box")
        out.attribute("x", svgRouteCoordinate(box.x))
        out.attribute("y", svgRouteCoordinate(box.y))
        out.attribute("width", svgRouteCoordinate(box.width))
        out.attribute("height", svgRouteCoordinate(box.height))
        out.attribute("fill", theme.surfaceAlt)
        if (!authored) { out.attribute("fill-opacity", "0.5") }
        out.attribute("stroke", stroke)
        out.attribute("style", alignedShapeCss(node, theme.surfaceAlt, stroke))
        out.end()
        node.label.appendAligned(out, svgGroupTitleX(box, node.label.width, crossings),
            box.y + node.headerHeight / 2.0, "er-group-label",
            fill: alignedContrast(node, fill, authored) ?? theme.muted)
        out.end()
    }

    private func appendAlignedBox(out: XmlWriter, width: Float64, height: Float64, fill: String, stroke: String,
        css!: String = "rx:var(--_r)"): Unit {
        out.start("rect")
        out.attribute("class", "er-entity-box")
        out.attribute("x", svgRouteCoordinate(-width / 2.0))
        out.attribute("y", svgRouteCoordinate(-height / 2.0))
        out.attribute("width", svgRouteCoordinate(width))
        out.attribute("height", svgRouteCoordinate(height))
        out.attribute("fill", fill)
        out.attribute("stroke", stroke)
        out.attribute("style", css)
        out.end()
    }

    private func appendAlignedRows(out: XmlWriter, node: ErSvgNode, box: GraphNodeBox, top: Float64, stroke: String,
        ink: ?String, authoredFill: Bool): Unit {
        let left = svgRouteCoordinate(-box.width / 2.0)
        let width = svgRouteCoordinate(box.width)
        out.start("g")
        out.attribute("class", "er-row-stripes")
        let stripe = match (ink ?? "") {
            case "var(--mmd-fg-on-light,#1f1f1f)" => "var(--mmd-fg-on-dark,#fff)"
            case "var(--mmd-fg-on-dark,#fff)" => "var(--mmd-fg-on-light,#1f1f1f)"
            case _ => theme.background
        }
        out.attribute("fill", stripe)
        if (authoredFill) { out.attribute("opacity", "0.6") }
        var y = top
        for (i in 0..node.rows.size) {
            let row = node.rows[i]
            if (i % 2 == 0) {
                let last = i + 1 == node.rows.size
                appendAlignedStripe(out, left, width, y, row.height, last)
                if (last) {
                    appendAlignedStripe(out, left, width, y, row.height / 2.0, false)
                }
            }
            y += row.height
        }
        out.end()
        out.start("path")
        out.attribute("class", "er-divider")
        out.attribute("d", "M${left},${svgRouteCoordinate(top)}H${svgRouteCoordinate(box.width / 2.0)}")
        out.attribute("stroke", node.shape.readProperty("stroke") ?? stroke)
        out.end()
        let baseFill = erPaint(family.fill, "er.fill", theme.surface)
        appendAlignedBox(out, box.width, box.height, "none", stroke,
            css: alignedShapeCss(node, baseFill, stroke, outline: true))
        node.label.appendAligned(out, 0.0, top - node.headerHeight / 2.0, "er-entity-name", fill: ink)
        out.start("g")
        out.attribute("class", "er-attributes")
        out.attribute("font-size", svgRouteCoordinate(floor(textSize * 0.875 + 0.5)))
        y = top
        for (row in node.rows) {
            for (c in 0..row.cells.size) {
                let cell = row.cells[c]
                if (cell.width > 0.0) {
                    cell.appendAlignedCell(out, node.columns[c] - box.width / 2.0,
                        y + row.baseline + cell.height / 2.0 - cell.baseline, c, fill: ink)
                }
            }
            y += row.height
        }
        out.end()
    }

    private func appendAlignedStripe(out: XmlWriter, x: String, width: String, y: Float64, height: Float64,
        rounded: Bool): Unit {
        out.start("rect")
        out.attribute("class", "er-row-stripe")
        out.attribute("x", x)
        out.attribute("width", width)
        out.attribute("y", svgRouteCoordinate(y))
        out.attribute("height", svgRouteCoordinate(height))
        if (rounded) {
            out.attribute("style", "rx:var(--_r)")
        }
        out.end()
    }

    private func startRect(out: XmlWriter, classes: String, x: Float64, y: Float64, width: Float64,
        height: Float64): Unit {
        out.start("rect")
        out.attribute("class", classes)
        out.attribute("x", coordinate(x))
        out.attribute("y", coordinate(y))
        out.attribute("width", coordinate(width))
        out.attribute("height", coordinate(height))
    }

    private func appendRelationship(out: XmlWriter, edge: ErSvgEdge, paint: ErSvgEdgePaint, index: Int64): Unit {
        if (paint.path.commands.isEmpty()) {
            return
        }
        let relationship = edge.relationship
        let dashed = if (relationship.identifying) { "" } else { " er-relationship-dashed" }
        out.start("g")
        out.attribute("class", "er-relationship-group")
        if (!compactText) {
            out.attribute("data-source", relationship.source)
            out.attribute("data-target", relationship.target)
        } else if (defaultCss) {
            out.attribute("data-id", edge.outputId)
        } else {
            out.attribute("data-id", relationship.source + "_" + relationship.target + "_" + index.toString())
        }
        let stroke = erPaint(family.stroke, "er.stroke", theme.line)
        if (look == "handDrawn") {
            let rough = MermaidRoughShape(seed: seed + Float64(index), strokeWidth: 1.0)
            let outline = rough.path(paint.path)
            startRelationshipPath(out, "er-rough-relationship", stroke)
            out.attribute("d", svgCoordinates(outline.outline.svg(), compactText))
            if (!relationship.identifying) {
                out.attribute("stroke-dasharray", "4 3")
            }
            out.end()
        }
        startRelationshipPath(out, "er-relationship" + dashed, stroke)
        out.attribute("d", if (defaultCss) {
            paint.path.svg(routePairs: true, orthogonalLines: edge.source == edge.target)
        } else {
            svgCoordinates(paint.path.svg(), compactText)
        })
        if (look == "handDrawn") {
            out.attribute("stroke-opacity", "0")
        }
        if (!relationship.identifying) {
            out.attribute("stroke-dasharray", "4 3")
        }
        if (defaultCss) {
            // Aligned mode: inline crow-foot markers (like the renderer), no <defs> markers needed
            out.end()
            appendErInlineMarker(out, relationship.sourceCardinality,
                paint.startContact.x, paint.startContact.y,
                -paint.startNormal.x, -paint.startNormal.y, theme.background)
            appendErInlineMarker(out, relationship.targetCardinality,
                paint.endContact.x, paint.endContact.y,
                -paint.endNormal.x, -paint.endNormal.y, theme.background)
        } else {
            let start = options.idPrefix + "-er-" + erMarkerName(relationship.sourceCardinality) + "Start"
            let end = options.idPrefix + "-er-" + erMarkerName(relationship.targetCardinality) + "End"
            out.attribute("marker-start", "url(#${start})")
            out.attribute("marker-end", "url(#${end})")
            out.end()
        }
        out.end()
    }

    private func startRelationshipPath(out: XmlWriter, classes: String, stroke: String): Unit {
        out.start("path")
        out.attribute("class", classes)
        if (!compactText) {
            out.attribute("fill", "none")
            out.attribute("stroke", stroke)
        }
    }

    private func appendRelationshipLabel(out: XmlWriter, edge: ErSvgEdge, labelCenter: ?GraphPoint): Unit {
        if (let Some(center) <- labelCenter) {
            if (!edge.relationship.label.isEmpty()) {
                let width = edge.label.width + 8.0
                let height = edge.label.height
                if (defaultCss) {
                    out.start("g")
                    out.attribute("class", "er-edge-label")
                    out.attribute("data-id", edge.outputId)
                    out.start("rect")
                    out.attribute("class", "er-relationship-label-bg")
                    out.attribute("x", svgRouteCoordinate(center.x - width / 2.0))
                    out.attribute("y", svgRouteCoordinate(center.y - height / 2.0))
                    out.attribute("width", svgRouteCoordinate(width))
                    out.attribute("height", svgRouteCoordinate(height))
                } else {
                    startRect(out, "er-relationship-label-bg", center.x - width / 2.0, center.y - height / 2.0, width, height)
                }
                out.attribute("rx", "3")
                out.attribute("fill", theme.background)
                out.end()
                if (defaultCss) {
                    edge.label.appendAligned(out, center.x, center.y, "er-relationship-label")
                    out.end()
                } else {
                    edge.label.append(out, center.x, center.y, centered: true)
                }
            }
        }
    }

    private func erPaint(value: ?String, key: String, fallback: String): String {
        return if (options.isConfigExplicit(key)) { value.flatMap({text => mermaidLabelColor(text)}) ?? fallback } else { fallback }
    }

    private func coordinate(value: Float64): String {
        return svgCoordinate(value, compact: compactText)
    }

    private func appendMarkers(out: XmlWriter, edges: ArrayList<ErSvgEdge>, paints: Array<ErSvgEdgePaint>): Unit {
        let used = HashSet<String>()
        for (i in 0..edges.size) {
            if (!paints[i].path.commands.isEmpty()) {
                let relationship = edges[i].relationship
                used.add(erMarkerName(relationship.sourceCardinality) + "Start")
                used.add(erMarkerName(relationship.targetCardinality) + "End")
            }
        }
        if (used.isEmpty()) {
            return
        }
        let stroke = erPaint(family.stroke, "er.stroke", theme.line)
        out.start("defs")
        if (compactText) {
            out.attribute("fill", "none")
            out.attribute("stroke", stroke)
        }
        for (name in ["onlyOne", "zeroOrOne", "oneOrMore", "zeroOrMore", "mdParent"]) {
            for (start in [true, false]) {
                let suffix = if (start) { "Start" } else { "End" }
                if (!used.contains(name + suffix)) {
                    continue
                }
                let refX = if (start) { "0" } else { "18" }
                out.start("marker")
                out.attribute("id", options.idPrefix + "-er-" + name + suffix)
                out.attribute("class", "marker ${name} er")
                out.attribute("refX", refX)
                out.attribute("refY", "0")
                out.attribute("markerWidth", "18")
                out.attribute("markerHeight", "14")
                out.attribute("viewBox", "0 -7 18 14")
                out.attribute("orient", "auto")
                out.attribute("markerUnits", "userSpaceOnUse")
                out.start("g")
                if (!compactText) {
                    out.attribute("fill", "none")
                    out.attribute("stroke", stroke)
                    out.attribute("stroke-width", "1")
                }
                if (!start) {
                    out.attribute("transform", "translate(18 0) scale(-1 1)")
                }
                let path = match (name) {
                    case "onlyOne" => "M6 -5V5M10 -5V5"
                    case "zeroOrOne" => "M6 -5V5"
                    case "oneOrMore" => "M0 -6L10 0L0 6M13.5 -5V5"
                    case "zeroOrMore" => "M0 -6L10 0L0 6"
                    case _ => "M0 0L6 4L12 0L6 -4Z"
                }
                out.start("path")
                out.attribute("d", path)
                if (name == "mdParent") {
                    out.attribute("fill", theme.background)
                }
                out.end()
                if (name == "zeroOrOne" || name == "zeroOrMore") {
                    let cx = if (name == "zeroOrOne") { "13.5" } else { "14" }
                    out.start("circle")
                    out.attribute("cx", cx)
                    out.attribute("cy", "0")
                    out.attribute("r", "3.5")
                    out.attribute("fill", theme.background)
                    out.end()
                }
                out.end()
                out.end()
            }
        }
        out.end()
    }
}

private func erNumber(options: MermaidRenderOptions, key: String, value: ?Int64, fallback: Float64): Float64 {
    if (let Some(number) <- value && options.isConfigExplicit("er." + key)) {
        return Float64(number)
    }
    return fallback
}

private func erGraphDirection(direction: ErDirection): GraphDirection {
    return match (direction) {
        case ErDirection.LR => GraphDirection.LR
        case ErDirection.RL => GraphDirection.RL
        case ErDirection.BT => GraphDirection.BT
        case _ => GraphDirection.TB
    }
}

private func erMarkerName(cardinality: ErCardinality): String {
    return match (cardinality) {
        case ErCardinality.ZeroOrOne => "zeroOrOne"
        case ErCardinality.ZeroOrMore => "zeroOrMore"
        case ErCardinality.OneOrMore => "oneOrMore"
        case ErCardinality.MdParent => "mdParent"
        case ErCardinality.ExactlyOne => "onlyOne"
    }
}

private func erGenericText(value: String): String {
    let converted = classGenericTypes(value)
    return if (converted == value) { value } else { classEscapeGenericText(converted) }
}
