package mermaid4cj.svg

import mermaid4cj.core.{DefaultMermaidTextMeasurer, MermaidAutoTextMeasurer, ThemePaints, mermaidThemePaints}
import mermaid4cj.core.DiagramKind
import std.collection.{ArrayList, HashMap, HashSet}
import std.math.{abs, ceil, floor}
import std.sort.sort
import mermaid4cj.layout.{GraphDirection, GraphEdge, GraphLayoutOptions, GraphLayoutResult, GraphNode, GraphNodeBox, GraphPoint, GraphRoute, layoutGraph, mermaidLabelAdvanceWidth}
import mermaid4cj.svg.xml.XmlWriter
import mermaid4cj.core.{ClassDef, ClassDiagram, ClassRelation, MermaidComputedStyle,
    ClassNamespace, MermaidClassConfig, MermaidFontStyle, MermaidLabelLayout, MermaidLabelParser, MermaidTextMeasurer, mermaidDefaultTextMeasurer,
    MermaidLabelProfile, MermaidLabelRole, MermaidLabelSyntax, MermaidMeasuredLabel, MermaidRenderOptions, MermaidStyleElement, MermaidStyleResolver, classGenericTypes, mermaidCssColorText, mermaidSafeHref, mermaidStyledSvgCss, mermaidSvgFontCss,
    mermaidContrastInk, stateSvgAuthoredDeclarations}

private let classLoopReach = 26.0
private let classShapeProperties = ["fill", "fill-opacity", "stroke", "stroke-width", "stroke-dasharray",
    "stroke-dashoffset", "stroke-linecap", "stroke-linejoin", "stroke-opacity", "opacity", "rx", "ry"]

public class ClassSvgWriter {
    public ClassSvgWriter() {}

    public func write(diagram: ClassDiagram, options: MermaidRenderOptions): String {
        return writeWithLayout(diagram, options, {nodes, edges, settings => layoutGraph(nodes, edges, options: settings)})
    }

    protected func writeWithLayout(diagram: ClassDiagram, options: MermaidRenderOptions,
        arrange: (Array<GraphNode>, Array<GraphEdge>, GraphLayoutOptions) -> GraphLayoutResult): String {
        let theme = mermaidThemePaints(options, DiagramKind.Class)
        let config = options.config
        let family = config.classDiagram
        let look = family.look ?? config.look ?? "classic"
        let sketchSeed = config.handDrawnSeed ?? 1.0
        let hierarchical = family.hierarchicalNamespaces ?? true
        let classIndex = HashMap<String, Int64>()
        let namespaces = HashMap<String, Int64>()
        let nodes = ArrayList<GraphNode>()
        let measure = options.textMeasurer
        let resolver = MermaidStyleResolver(options,
            baseFont: MermaidFontStyle(family: config.fontFamily ?? "Arial", size: config.fontSize ?? 16.0,
                lineHeight: 1.5))
        let rootFacet = MermaidStyleElement("svg", id: options.idPrefix,
            classes: [options.classPrefix + "-class", "mermaid4cj-class"])
        let classFacet = MermaidStyleElement("g", classes: ["class-nodes"],
            parent: MermaidStyleElement("g", parent: rootFacet))
        let classStyles = HashMap<String, MermaidComputedStyle>()
        let classPaints = HashMap<String, MermaidComputedStyle>()
        let classTitles = HashMap<String, MermaidMeasuredLabel>()
        let classMembers = HashMap<String, Array<MermaidMeasuredLabel>>()
        let hideEmpty = family.hideEmptyMembersBox ?? false
        let configuredWidth = if (let Some(width) <- family.useWidth &&
            options.isConfigExplicit("class.useWidth") && width > 0.0) { Some(width) } else { None<Float64> }
        let availableWidth = if (options.availableWidth.isSome()) { options.availableWidth } else { configuredWidth }
        let responsive = family.useMaxWidth ?? true
        let rootFont = resolver.resolve(rootFacet).font
        let classDeclarations = HashMap<String, String>()
        for (classDef in diagram.classes) {
            classDeclarations[classDef.id] = classAuthoredDeclarations(diagram, classDef)
        }
        let compact = options.cssVariables && responsive && look == "classic" && config.themeCSS.isNone() &&
            diagram.classes.iterator().all({item =>
                let authored = classDeclarations[item.id]
                authored.isEmpty() || stateSvgAuthoredDeclarations(authored).iterator().all({declaration =>
                    declaration[0] == "color" || classShapeProperties.contains(declaration[0])
                })
            }) && rootFont.weight == 400 && !rootFont.italic && rootFont.letterSpacing == 0.0
        let textMeasurer = if (compact) { mermaidDefaultTextMeasurer(measure) } else { measure }
        let canvasPadding = max(0.0, Float64(family.diagramPadding ?? 8))
        let visibleNamespaces = ArrayList<ClassNamespace>()
        for (space in diagram.namespaces) {
            if (hierarchical || space.explicit) { visibleNamespaces.add(space) }
        }
        for (i in 0..visibleNamespaces.size) {
            namespaces[visibleNamespaces[i].id] = i
        }
        let namespaceLabels = ArrayList<MermaidMeasuredLabel>()
        for (space in visibleNamespaces) {
            let title = if (hierarchical) { space.label } else { space.id }
            let label = MermaidLabelLayout.measure(
                MermaidLabelParser.parse(title, MermaidLabelProfile(MermaidLabelSyntax.Plain, html: false), font: rootFont),
                measurer: textMeasurer)
            namespaceLabels.add(label)
            let titleWidth = if (compact) { mermaidLabelAdvanceWidth(label) } else { measure.measureText(title) }
            nodes.add(GraphNode(0.0, 0.0, parent: if (hierarchical) { space.parentId.flatMap({id => namespaces.get(id)}) } else { None<Int64> },
                container: true, headerWidth: titleWidth, headerHeight: 20.0, padding: 20.0))
        }
        for (classDef in diagram.classes) {
            classIndex[classDef.id] = nodes.size
            let (style, paint) = classStyle(classDef, classDeclarations[classDef.id], options, resolver, theme, classFacet)
            classStyles[classDef.id] = style
            classPaints[classDef.id] = paint
            let title = measureClassTitle(classDef, options, style.font, textMeasurer, compact)
            if (let Some(label) <- title) { classTitles[classDef.id] = label }
            let members = availableWidth.map({budget => measureClassMembers(classDef, options, style,
                max(1.0, budget - 2.0 * (canvasPadding + max(0.0, family.padding ?? 12.0))))})
            if (let Some(labels) <- members) { classMembers[classDef.id] = labels }
            nodes.add(GraphNode(max(64.0, classWidth(classDef, textMeasurer, style, family, title, members)),
                classHeight(classDef, style, hideEmpty, family, title, members),
                parent: classDef.namespaceId.flatMap({id => namespaces.get(id)})))
        }
        let smallSize = floor((config.fontSize ?? 16.0) * 0.875 + 0.5)
        let cardSize = floor((config.fontSize ?? 16.0) * 0.8 + 0.5)
        let cardFont = MermaidFontStyle(family: rootFont.family, size: cardSize)
        let interfaceStart = nodes.size
        let interfaceIndex = HashMap<String, Int64>()
        let interfaceLabels = ArrayList<MermaidMeasuredLabel>()
        for (item in diagram.interfaces) {
            let label = if (compact) {
                alignedClassLabel(item.label, options, MermaidLabelRole.Node, smallSize, 200.0, rich: false)
            } else { classRichLabel(item.label, options, MermaidLabelRole.Node) }
            interfaceLabels.add(label)
            interfaceIndex[item.id] = nodes.size
            let parent = classIndex.get(item.classId).flatMap({index => nodes[index].parent})
            nodes.add(GraphNode(max(label.width, 12.0) + 4.0, max(label.height, 12.0), parent: parent))
        }
        let noteStart = nodes.size
        let edges = ArrayList<GraphEdge>()
        let noteRoutes = HashMap<Int64, Int64>()
        let noteLabels = ArrayList<MermaidMeasuredLabel>()
        let noteFont = MermaidFontStyle(family: rootFont.family, size: smallSize)
        let noteResolver = MermaidStyleResolver(options, baseFont: noteFont)
        let noteText = MermaidStyleElement("text", classes: ["class-relation-label"])
        for (i in 0..diagram.notes.size) {
            let note = diagram.notes[i]
            let label = if (compact) {
                let source = note.text.trimAscii()
                if (source.isEmpty() && !note.text.isEmpty()) {
                    let parsed = MermaidLabelParser.parse(" ", MermaidLabelProfile(MermaidLabelSyntax.Literal,
                        html: false), font: noteFont)
                    alignClassLabelGeometry(MermaidLabelLayout.measure(parsed, measurer: textMeasurer), smallSize)
                } else {
                    let measured = MermaidLabelLayout.measureStyled(source,
                        classLabelProfile(options, MermaidLabelRole.Note), noteText, noteResolver,
                        measurer: options.textMeasurer, availableWidth: 260.0)
                    alignClassLabelGeometry(measured, smallSize)
                }
            } else { classRichLabel(note.text, options, MermaidLabelRole.Note) }
            noteLabels.add(label)
            let noteWidth = if (compact) { max(40.0, label.width + 24.0) }
                else { max(48.0, label.width + 28.0) }
            nodes.add(GraphNode(noteWidth, label.height + 16.0,
                parent: note.namespaceId.flatMap({id => namespaces.get(id)})))
            if (let Some(target) <- note.classId.flatMap({id => classIndex.get(id)})) {
                noteRoutes[i] = edges.size
                edges.add(GraphEdge(noteStart + i, target))
            }
        }
        let pairs = HashSet<Int64>()
        let flat = visibleNamespaces.isEmpty()
        let sourcesSeen = HashSet<Int64>()
        let targetsSeen = HashSet<Int64>()
        var needsOrderedLanes = false
        let relationRoutes = HashMap<Int64, Int64>()
        let relationLabels = HashMap<Int64, MermaidMeasuredLabel>()
        let relationLoops = HashMap<Int64, (Int64, Int64)>()
        let loopCounts = Array<Int64>(interfaceStart, repeat: 0)
        let loopClearance = Array<Float64>(interfaceStart, repeat: 0.0)
        let alignLoops = compact && availableWidth.isNone() && (family.layout ?? config.layout ?? "dagre") == "dagre"
        var hasRelationCardinalities = false
        for (i in 0..diagram.relations.size) {
            let relation = diagram.relations[i]
            let sources = if (relation.startMarker == "lollipop" && relation.endMarker.isEmpty()) {
                interfaceIndex
            } else { classIndex }
            let targets = if (relation.endMarker == "lollipop" && relation.startMarker.isEmpty()) {
                interfaceIndex
            } else { classIndex }
            if (let Some(source) <- sources.get(relation.source)) {
                if (let Some(target) <- targets.get(relation.target)) {
                    let label = if (compact) {
                        alignedClassLabel(relation.label, options, MermaidLabelRole.Edge, smallSize, 200.0)
                    } else { classRichLabel(relation.label, options, MermaidLabelRole.Edge) }
                    let hasStartCardinality = hasCardinality(relation.startCardinality)
                    let hasEndCardinality = hasCardinality(relation.endCardinality)
                    hasRelationCardinalities = hasRelationCardinalities || hasStartCardinality || hasEndCardinality
                    relationLabels[i] = label
                    if (alignLoops && source == target && source < interfaceStart &&
                        !hasStartCardinality && !hasEndCardinality) {
                        let loop = loopCounts[source]
                        loopCounts[source]++
                        loopClearance[source] += classLoopReach + (if (label.width > 0.0) { label.width + 12.0 } else { 0.0 })
                        relationLoops[i] = (source, loop)
                        continue
                    }
                    if (source != target) {
                        let pair = source * nodes.size + target
                        let flatFork = flat && (sourcesSeen.contains(source) || targetsSeen.contains(target))
                        needsOrderedLanes = needsOrderedLanes || flatFork || pairs.contains(pair) ||
                            nodes[source].parent != nodes[target].parent
                        if (flat) {
                            sourcesSeen.add(source)
                            targetsSeen.add(target)
                        }
                        pairs.add(pair)
                    }
                    relationRoutes[i] = edges.size
                    edges.add(GraphEdge(source, target,
                        labelWidth: if (relation.label.isEmpty()) { 0.0 } else { label.width + 12.0 },
                        labelHeight: if (relation.label.isEmpty()) { 0.0 } else { label.height + 4.0 },
                        sourceLabelWidth: classCardinalityWidth(relation.startCardinality, options),
                        sourceLabelHeight: if (hasStartCardinality) { 16.0 } else { 0.0 },
                        targetLabelWidth: classCardinalityWidth(relation.endCardinality, options),
                        targetLabelHeight: if (hasEndCardinality) { 16.0 } else { 0.0 }))
                }
            }
        }
        if (compact && !visibleNamespaces.isEmpty()) {
            let hasChildren = Array<Bool>(visibleNamespaces.size, repeat: false)
            for (node in nodes) {
                if (let Some(parent) <- node.parent) { hasChildren[parent] = true }
            }
            let crossed = Array<Bool>(visibleNamespaces.size, repeat: false)
            for (edge in edges) {
                let source = nodes[edge.source].parent
                let target = nodes[edge.target].parent
                if (source == target) { continue }
                for (parent in [source, target]) {
                    var current = parent
                    while (let Some(index) <- current && !crossed[index]) {
                        crossed[index] = true
                        current = nodes[index].parent
                    }
                }
            }
            for (i in 0..visibleNamespaces.size) {
                let titleWidth = nodes[i].headerWidth
                let parent = nodes[i].parent
                if (hasChildren[i]) {
                    let reserve = if (crossed[i] && availableWidth.isNone()) { min(titleWidth + 24.0, 240.0) } else { 0.0 }
                    nodes[i] = GraphNode(titleWidth + 28.0 + reserve, 0.0, parent: parent,
                        container: true, headerWidth: titleWidth, headerHeight: 20.0, padding: 20.0)
                } else {
                    nodes[i] = GraphNode(max(titleWidth + 40.0, 80.0), 64.0, parent: parent)
                }
            }
        }
        let direction = match (diagram.direction) {
            case "LR" => GraphDirection.LR
            case "RL" => GraphDirection.RL
            case "BT" => GraphDirection.BT
            case _ => GraphDirection.TB
        }
        for (i in visibleNamespaces.size..interfaceStart) {
            let clearance = loopClearance[i]
            if (clearance > 0.0) {
                let node = nodes[i]
                nodes[i] = GraphNode(node.width + 2.0 * clearance, node.height, parent: node.parent)
            }
        }
        let defaultRankSpacing = if (compact && hasRelationCardinalities) { 72 } else { 56 }
        let orderedRelations = (needsOrderedLanes || independentChains(edges, nodes.size)) &&
            compact && (family.layout ?? config.layout ?? "dagre") == "dagre"
        let settings = GraphLayoutOptions(direction: direction,
            layout: family.layout ?? config.layout ?? "dagre",
            nodeSpacing: max(0.0, Float64(family.nodeSpacing ?? 40)),
            rankSpacing: max(0.0, Float64(family.rankSpacing ?? defaultRankSpacing)),
            edgeSpacing: 16.0, padding: canvasPadding,
            availableWidth: availableWidth, compoundPortSpacing: 20.0,
            alignRankToEdges: !orderedRelations, orderedRelationPorts: orderedRelations)
        let layout = if (compact && edges.isEmpty() && !visibleNamespaces.isEmpty()) {
            arrangeUnconnectedNamespaces(diagram, visibleNamespaces, nodes.toArray(), settings, arrange)
        } else {
            arrange(nodes.toArray(), edges.toArray(), settings)
        }
        if (layout.nodes.size != nodes.size || layout.routes.size != edges.size) {
            throw IllegalArgumentException("Unable to lay out class diagram")
        }
        let relationBoxes = Array<GraphNodeBox>(nodes.size, {i =>
            let box = layout.nodes[i]
            let clearance = if (i < interfaceStart) { loopClearance[i] } else { 0.0 }
            GraphNodeBox(box.x + clearance, box.y, box.width - 2.0 * clearance, box.height)
        })
        let cardinalityLeads = compact && availableWidth.isNone() && svgUseInlineEndpoints(options, DiagramKind.Class) &&
            (family.layout ?? config.layout ?? "dagre") == "dagre"
        let paintedRelations = HashMap<Int64, GraphRoute>()
        for ((i, index) in relationRoutes) {
            let edge = edges[index]
            let source = relationBoxes[edge.source]
            let target = relationBoxes[edge.target]
            let route = svgInsetRoute(layout.routes[index], layout.nodes[edge.source], layout.nodes[edge.target],
                source, target)
            paintedRelations[i] = if (compact && edge.source != edge.target &&
                (edge.sourceLabelWidth > 0.0 || edge.targetLabelWidth > 0.0)) {
                let relation = diagram.relations[i]
                classCardinalityRoute(route, source, target, relation, cardFont, options, leads: cardinalityLeads)
            } else { route }
        }
        for ((i, (node, loop)) in relationLoops) {
            paintedRelations[i] = classLoopRoute(relationBoxes[node], loop, relationLabels[i])
        }
        let titleMargin = max(0.0, Float64(family.titleTopMargin ?? 0))
        let alignedTitle = if (compact && !options.isConfigExplicit("class.titleTopMargin")) {
            diagram.title.filter({title => !title.isEmpty()}).map({title =>
                let font = MermaidFontStyle(family: rootFont.family, size: rootFont.size, weight: 700)
                measureAlignedClassLabel(title, options, MermaidLabelProfile(MermaidLabelSyntax.Literal, html: false),
                    font, 4000.0)
            })
        } else { None<MermaidMeasuredLabel> }
        let titleRoom = alignedTitle.map({label => label.height + 12.0}) ??
            (if (diagram.title.isSome()) { 34.0 + titleMargin } else { 0.0 })
        let titleWidth = alignedTitle.map({label => ceil(label.width + canvasPadding * 2.0)}) ??
            (diagram.title.map({text => measure.measureText(text) + 16.0}) ?? 0.0)
        let bounds = if (compact && hasRelationCardinalities && availableWidth.isNone() &&
            visibleNamespaces.isEmpty() && relationLoops.isEmpty() && svgUseInlineEndpoints(options, DiagramKind.Class)) {
            classRelationBounds(diagram, layout, paintedRelations, relationLabels, cardFont, options, canvasPadding)
        } else { layout.bounds }
        let naturalWidth = max(bounds.width, titleWidth)
        let width = max(naturalWidth, configuredWidth ?? 0.0)
        let xOffset = (width - bounds.width) / 2.0 - bounds.x
        let yOffset = titleRoom - bounds.y
        let height = bounds.height + titleRoom
        let viewportWidth = if (compact && configuredWidth.isNone()) { ceil(width) } else { width }
        let viewportHeight = if (compact && configuredWidth.isNone()) { ceil(height) } else { height }
        let displayWidth = configuredWidth ?? viewportWidth
        let displayHeight = if (viewportWidth > 0.0) {
            viewportHeight * (displayWidth / viewportWidth)
        } else { viewportHeight }
        let out = StringBuilder(4096 + diagram.source.size)
        let sizing = if (options.isConfigExplicit("class.useMaxWidth")) {
            if (responsive) { "max-width:100%;height:auto" } else { "max-width:none;height:auto" }
        } else { "" }
        let svg = SvgDocument(out, options, options.classPrefix + "-class mermaid4cj-class",
            "0 0 " + svgRouteCoordinate(viewportWidth) + " " + svgRouteCoordinate(viewportHeight),
            svgRouteCoordinate(displayWidth), svgRouteCoordinate(displayHeight), sizing,
            diagram: if (options.cssVariables) { Some("class") } else { None<String> },
            alignedTheme: if (options.cssVariables) {
                Some(SvgDocumentTheme(theme, rootFont, responsive))
            } else { None<SvgDocumentTheme> }, scopeId: !compact)
        let xml = svg.body
        if (!compact) { appendStyle(xml, options, theme, rootFont, svg.usesAlignedTheme) }
        let usedMarkers = HashSet<String>()
        for ((i, _) in relationRoutes) {
            let relation = diagram.relations[i]
            if (!relation.startMarker.isEmpty()) { usedMarkers.add(relation.startMarker) }
            if (!relation.endMarker.isEmpty()) { usedMarkers.add(relation.endMarker) }
        }
        if (!svgUseInlineEndpoints(options, DiagramKind.Class)) {
            appendMarkers(xml, options.idPrefix, theme, usedMarkers)
        }
        if (let Some(title) <- alignedTitle) {
            appendCssLabel(xml, title, "class-title", viewportWidth / 2.0, canvasPadding, title: true,
                centeredBaseline: true)
        } else if (let Some(title) <- diagram.title) {
            xml.start("text")
            xml.attribute("class", "class-title")
            if (compact) {
                xml.attribute("font-size", "18")
                xml.attribute("font-weight", "var(--_tw)")
            }
            xml.attribute("x", (width / 2.0).toString())
            xml.attribute("y", svgRouteCoordinate(28.0 + titleMargin))
            xml.attribute("text-anchor", "middle")
            xml.text(title)
            xml.end()
        }
        let translated = xOffset != 0.0 || yOffset != 0.0
        if (translated) {
            xml.start("g")
            xml.attribute("transform", "translate(${svgRouteCoordinate(xOffset)},${svgRouteCoordinate(yOffset)})")
        }
        let crossings = HashMap<Int64, ArrayList<Float64>>()
        if (compact && !visibleNamespaces.isEmpty()) {
            for (route in layout.routes) {
                for (point in route.points) { recordSvgGroupCrossing(crossings, point.y, point.x) }
            }
        }
        if (!visibleNamespaces.isEmpty()) {
            xml.start("g")
            xml.attribute("class", "class-namespaces")
        }
        for (i in 0..visibleNamespaces.size) {
            let space = visibleNamespaces[i]
            let box = layout.nodes[i]
            xml.start("g")
            xml.attribute("data-id", space.id)
            xml.start("rect")
            xml.attribute("class", "class-box")
            xml.attribute("x", svgRouteCoordinate(box.x))
            xml.attribute("y", svgRouteCoordinate(box.y))
            xml.attribute("width", svgRouteCoordinate(box.width))
            xml.attribute("height", svgRouteCoordinate(box.height))
            if (compact) {
                xml.attribute("fill", theme.surfaceAlt)
                xml.attribute("fill-opacity", "0.5")
                xml.attribute("stroke", theme.border)
                xml.attribute("style", "rx:var(--_r)")
            }
            xml.end()
            if (compact) {
                let label = namespaceLabels[i]
                let x = if (nodes[i].container) { svgGroupTitleX(box, mermaidLabelAdvanceWidth(label), crossings) }
                    else { box.x + box.width / 2.0 }
                appendCssLabel(xml, label, "class-name", x, box.y + 8.0 - label.inkPadding,
                    fill: theme.muted, centeredBaseline: true)
            } else {
                appendClassLabel(xml, if (hierarchical) { space.label } else { space.id }, box.x + box.width / 2.0,
                    box.y + 16.0, "class-name")
            }
            xml.end()
        }
        if (!visibleNamespaces.isEmpty()) { xml.end() }
        let hasEdges = !edges.isEmpty() || !relationLoops.isEmpty()
        if (hasEdges) {
            xml.start("g")
            xml.attribute("class", "class-relations")
            if (compact) {
                xml.attribute("fill", "none")
                xml.attribute("stroke", theme.line)
                xml.attribute("stroke-linecap", "round")
            }
        }
        for (i in 0..diagram.notes.size) {
            if (let Some(index) <- noteRoutes.get(i)) {
                if (compact) {
                    xml.start("g")
                    xml.attribute("class", "class-note-edge")
                    xml.attribute("data-id", "edgeNote${diagram.notes[i].index ?? i}")
                }
                xml.start("path")
                xml.attribute("class", "class-relation class-relation-dashed")
                let edge = edges[index]
                let route = svgInsetRoute(layout.routes[index], layout.nodes[edge.source], layout.nodes[edge.target],
                    relationBoxes[edge.source], relationBoxes[edge.target])
                let path = if (compact) {
                    let horizontal = if (let GraphDirection.LR | GraphDirection.RL <- direction) { true } else { false }
                    smoothEdgeRoute(route.points, horizontal)
                } else { mermaidCurveRoute(route, "linear") }
                xml.attribute("d", path.svg(routePairs: compact))
                if (compact) { xml.attribute("stroke-dasharray", "2 4") }
                xml.end()
                if (compact) { xml.end() }
            }
        }
        for (i in 0..diagram.relations.size) {
            if (let Some(route) <- paintedRelations.get(i)) {
                let relation = diagram.relations[i]
                let labeledEnd = hasCardinality(relation.startCardinality) || hasCardinality(relation.endCardinality)
                appendRelation(xml, options, relation, route, direction, theme, look,
                    sketchSeed + Float64(i), i + 1, compact, relationLabels[i], relationLoops.contains(i),
                    orderedRelations || (cardinalityLeads && labeledEnd))
            }
        }
        if (hasEdges) { xml.end() }
        if (compact) {
            appendRelationLabelLayers(xml, options, diagram, paintedRelations, relationLabels, theme)
        }
        xml.start("g")
        xml.attribute("class", "class-nodes")
        xml.finishStart()
        for (classDef in diagram.classes) {
            let box = relationBoxes[classIndex[classDef.id]]
            appendClass(xml, options, theme, classDef, ClassBox(box.x, box.y, box.width, box.height),
                classStyles[classDef.id], classPaints[classDef.id], hideEmpty, family, classTitles.get(classDef.id),
                classMembers.get(classDef.id), look, sketchSeed + Float64(classIndex[classDef.id]), compact,
                classDeclarations[classDef.id])
        }
        for (i in 0..diagram.interfaces.size) {
            let item = diagram.interfaces[i]
            let box = layout.nodes[interfaceStart + i]
            let label = interfaceLabels[i]
            xml.start("g")
            xml.attribute("class", "class-interface")
            xml.attribute("data-id", item.id)
            let cx = svgRouteCoordinate(box.x + box.width / 2.0)
            let cy = svgRouteCoordinate(box.y + box.height / 2.0)
            xml.attribute("transform", "translate(${cx},${cy})")
            if (!compact) { xml.attribute("font-size", svgRouteCoordinate(smallSize)) }
            appendCssLabel(xml, label, "class-interface-label", 0.0, -label.height / 2.0,
                centeredBaseline: options.cssVariables, fontSize: if (compact) { Some(smallSize) } else { None })
            xml.end()
        }
        if (!compact) { xml.end() }
        if (!compact && !diagram.notes.isEmpty()) {
            xml.start("g")
            xml.attribute("class", "class-notes")
        }
        for (i in 0..diagram.notes.size) {
            let box = layout.nodes[noteStart + i]
            xml.start("g")
            xml.attribute("class", "class-note")
            let label = noteLabels[i]
            if (compact) {
                xml.attribute("data-id", diagram.notes[i].id ?? "note${i}")
                let cx = svgRouteCoordinate(box.x + box.width / 2.0)
                let cy = svgRouteCoordinate(box.y + box.height / 2.0)
                xml.attribute("transform", "translate(${cx},${cy})")
                let (outline, crease) = svgFoldedNotePaths(box.width, box.height)
                for ((path, fill) in [(outline, theme.surfaceAlt), (crease, "none")]) {
                    xml.start("path")
                    xml.attribute("d", path)
                    xml.attribute("fill", fill)
                    xml.attribute("stroke", theme.border)
                    xml.attribute("stroke-linejoin", "round")
                    xml.end()
                }
                appendCssLabel(xml, label, "class-relation-label", 0.0, -label.height / 2.0,
                    centeredBaseline: true, fontSize: smallSize, semanticSpans: supportsSemanticCssLabel(label),
                    preserveSpace: !diagram.notes[i].text.isEmpty() && diagram.notes[i].text.trimAscii().isEmpty())
            } else {
                xml.start("rect")
                xml.attribute("x", box.x.toString())
                xml.attribute("y", box.y.toString())
                xml.attribute("width", box.width.toString())
                xml.attribute("height", box.height.toString())
                xml.attribute("rx", "2")
                xml.end()
                appendCssLabel(xml, label, "class-relation-label", box.x + box.width / 2.0, box.y + 8.0)
            }
            xml.end()
        }
        if (compact || !diagram.notes.isEmpty()) { xml.end() }
        if (translated) { xml.end() }
        return svg.finish()
    }

    private func appendStyle(xml: XmlWriter, options: MermaidRenderOptions, theme: ThemePaints,
        rootFont: MermaidFontStyle, inherited: Bool): Unit {
        let idPrefix = options.idPrefix
        let config = options.config
        let out = StringBuilder()
        if (!inherited) {
            appendSvgStyleScope(out, idPrefix)
            out.append("{")
            out.append(theme.rootStyle + ";--_w:700;--_fm:monospace")
            out.append(";font-family:" + mermaidCssColorText(if (config.fontFamily.isSome()) { rootFont.family } else {
                "Arial,sans-serif"
            }) + ";font-size:" + svgRouteCoordinate(config.fontSize.map({size => size * 0.875}) ?? 13.0) + "px}")
        }
        appendSvgStyleScopeSelector(out, idPrefix, "text")
        out.append("{fill:")
        out.append(theme.foreground)
        out.append("}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-title")
        out.append("{font-size:18px;font-weight:bold}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-box")
        out.append("{fill:")
        out.append(theme.surface)
        out.append(";stroke:")
        out.append(theme.border)
        out.append(";stroke-width:1.4}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-divider")
        out.append("{stroke:")
        out.append(theme.border)
        out.append(";stroke-width:1}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-name")
        out.append("{font-weight:bold;text-anchor:middle}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-annotation")
        out.append("{font-style:italic;text-anchor:middle}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-member")
        out.append("{text-anchor:start}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-relation")
        out.append("{fill:none;stroke:")
        out.append(theme.line)
        out.append(";stroke-width:1.5}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-relation-dashed")
        out.append("{stroke-dasharray:5 5}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-relation-label")
        out.append("{fill:")
        out.append(theme.foreground)
        out.append("}")
        appendSvgStyleScopeSelector(out, idPrefix, ".class-note rect")
        out.append("{fill:" + theme.surfaceAlt + ";stroke:" + theme.border + ";stroke-width:1.2}")
        xml.start("style")
        xml.text(out.toString())
        xml.end()
    }

    private func appendMarkers(xml: XmlWriter, idPrefix: String, theme: ThemePaints,
        used: HashSet<String>): Unit {
        if (used.isEmpty()) { return }
        xml.start("defs")
        if (used.contains("association")) {
            writeClassMarkerPath(xml, idPrefix + "-class-association", "0 0 10 10", "9", "8",
                "M 0 0 L 10 5 L 0 10", "none", theme.line, "1.7")
        }
        if (used.contains("inheritance")) {
            writeClassMarkerPath(xml, idPrefix + "-class-inheritance", "0 0 12 10", "11", "10",
                "M 1 1 L 11 5 L 1 9 Z", theme.background, theme.line, "1.4")
        }
        let diamond = "M 1 5 L 6 1 L 11 5 L 6 9 Z"
        if (used.contains("composition")) {
            writeClassMarkerPath(xml, idPrefix + "-class-composition", "0 0 12 10", "11", "10",
                diamond, theme.line, theme.line, "1.2")
        }
        if (used.contains("aggregation")) {
            writeClassMarkerPath(xml, idPrefix + "-class-aggregation", "0 0 12 10", "11", "10",
                diamond, theme.background, theme.line, "1.2")
        }
        if (used.contains("lollipop")) {
            beginSvgMarker(xml, idPrefix + "-class-lollipop", "0 0 12 12", "10", "6", "11")
            xml.start("circle")
            xml.attribute("cx", "6")
            xml.attribute("cy", "6")
            xml.attribute("r", "4")
            xml.attribute("fill", theme.background)
            xml.attribute("stroke", theme.line)
            xml.attribute("stroke-width", "1.4")
            xml.end()
            xml.end()
        }
        xml.end()
    }

    private func writeClassMarkerPath(xml: XmlWriter, id: String, viewBox: String, refX: String,
        size: String, path: String, fill: String, stroke: String, strokeWidth: String): Unit {
        beginSvgMarker(xml, id, viewBox, refX, "5", size)
        xml.start("path")
        xml.attribute("d", path)
        xml.attribute("fill", fill)
        xml.attribute("stroke", stroke)
        xml.attribute("stroke-width", strokeWidth)
        xml.end()
        xml.end()
    }

    private func classAuthoredDeclarations(diagram: ClassDiagram, node: ClassDef): String {
        if (diagram.styleDefinitions.isEmpty() && node.styles.isEmpty()) { return "" }
        let classes = node.cssClasses.split(" ", removeEmpty: true)
        let inline = ArrayList<String>()
        for (name in classes) {
            for (definition in diagram.styleDefinitions) {
                if (definition.id == name) {
                    for (item in definition.styles) { inline.add(item) }
                }
            }
        }
        for (item in node.styles) { inline.add(item) }
        return String.join(inline.toArray(), delimiter: ";")
    }

    private func classStyle(node: ClassDef, declarations: String, options: MermaidRenderOptions,
        resolver: MermaidStyleResolver, theme: ThemePaints, parent: MermaidStyleElement): (MermaidComputedStyle, MermaidComputedStyle) {
        let attrs = HashMap<String, String>()
        attrs["data-id"] = node.id
        let containerClasses = ("class-node " + node.cssClasses).split(" ", removeEmpty: true)
        let selector = MermaidStyleElement("g", id: options.idPrefix + "-" + node.id, classes: containerClasses,
            attributes: attrs, parent: parent)
        let textDefaults = HashMap<String, String>()
        textDefaults["color"] = theme.foreground
        let shapeDefaults = HashMap<String, String>()
        shapeDefaults["fill"] = theme.surface
        shapeDefaults["stroke"] = theme.border
        shapeDefaults["stroke-width"] = "1.4"
        let style = resolver.resolve(selector, inlineStyle: declarations, presentation: textDefaults)
        let paint = resolver.resolve(MermaidStyleElement("rect", classes: ["class-box"], parent: selector),
            inherited: style, inlineStyle: declarations, presentation: shapeDefaults)
        return (style, paint)
    }

    private func classAlignedPaint(authored: String, style: MermaidComputedStyle,
        paint: MermaidComputedStyle): (String, ?String, ?String, ?String) {
        if (authored.isEmpty()) { return ("rx:var(--_r)", None, None, None) }
        let declarations = stateSvgAuthoredDeclarations(authored)
        let css = StringBuilder("rx:var(--_r)")
        let seen = HashSet<String>()
        var color = None<String>
        var fill = None<String>
        var stroke = None<String>
        var hasShape = false
        for ((name, _) in declarations) {
            if (seen.contains(name)) { continue }
            seen.add(name)
            if (name == "color") {
                color = style.readProperty("color").map({value => mermaidCssColorText(value)})
            } else if (let Some(value) <- paint.readProperty(name)) {
                if (!hasShape) {
                    css.append(";")
                    hasShape = true
                }
                css.append("${name}:${value};")
                if (name == "fill") { fill = Some(value) }
                if (name == "stroke") { stroke = Some(value) }
            }
        }
        let opacity = paint.length("opacity", percentBase: 1.0) ?? 1.0
        let fillOpacity = paint.length("fill-opacity", percentBase: 1.0) ?? 1.0
        let ink = if (color.isNone() && opacity * fillOpacity >= 0.5) {
            fill.flatMap({value => mermaidContrastInk(value, true, paint.properties)})
        } else { None<String> }
        return (css.toString(), color, ink, stroke)
    }

    private func appendClass(xml: XmlWriter, options: MermaidRenderOptions, theme: ThemePaints, classDef: ClassDef,
        box: ClassBox, style: MermaidComputedStyle, paint: MermaidComputedStyle, hideEmpty: Bool,
        family: MermaidClassConfig, richTitle: ?MermaidMeasuredLabel, memberLabels: ?Array<MermaidMeasuredLabel>,
        look: String, sketchSeed: Float64, compact: Bool, authored: String): Unit {
        let (shapeCss, color, ink, dividerStroke) = if (compact) {
            classAlignedPaint(authored, style, paint)
        } else { ("", None<String>, None<String>, None<String>) }
        let textCss = color.map({value => "fill:${value};"}) ?? ""
        let titleSize = style.font.size
        let memberSize = classMemberSize(style)
        let lineHeight = max(memberSize, family.textHeight ?? floor(memberSize * 1.5 + 0.5))
        let attributes = countMembers(classDef, false)
        let methods = countMembers(classDef, true)
        let sections = !hideEmpty || attributes + methods > 0
        let header = classHeaderHeight(classDef, style, richTitle)
        let dividerMargin = max(0.0, family.dividerMargin ?? 6.0)
        let attributeHeight = classSectionHeight(classDef, lineHeight, dividerMargin, false, memberLabels)
        let cx = box.x + box.width / 2.0
        let cy = box.y + box.height / 2.0
        let local = if (compact) { ClassBox(-box.width / 2.0, -box.height / 2.0, box.width, box.height) } else { box }
        let center = if (compact) { 0.0 } else { cx }
        xml.start("g")
        xml.identifier("class", "class-node " + classDef.cssClasses)
        if (!compact) { xml.identifier("id", options.idPrefix + "-" + classDef.id) }
        xml.attribute("data-id", classDef.id)
        if (compact) {
            xml.attribute("transform", "translate(${svgRouteCoordinate(cx)},${svgRouteCoordinate(cy)})")
        }
        let link = classDef.link.flatMap({href => mermaidSafeHref(href)})
        if (!compact) { appendClassTooltip(xml, classDef.tooltip) }
        if (let Some(href) <- link) {
            xml.start("a")
            xml.attribute("href", if (compact) { svgRootLink(href) } else { href })
            if (let Some(target) <- classDef.linkTarget) {
                xml.attribute("target", target)
                if (target == "_blank") { xml.attribute("rel", "noopener noreferrer") }
            }
            if (compact && classDef.linkTarget != Some("_blank")) { xml.attribute("rel", "noopener") }
        }
        if (compact) { appendClassTooltip(xml, classDef.tooltip) }
        xml.start("rect")
        xml.attribute("class", "class-box")
        xml.attribute("x", svgRouteCoordinate(local.x))
        xml.attribute("y", svgRouteCoordinate(local.y))
        xml.attribute("width", svgRouteCoordinate(local.width))
        xml.attribute("height", svgRouteCoordinate(local.height))
        if (compact) {
            xml.attribute("fill", theme.surface)
            xml.attribute("stroke", theme.border)
            xml.attribute("style", shapeCss)
        } else {
            xml.attribute("rx", if (look == "neo") { "6" } else { "2" })
            let boxPaint = if (options.cssVariables) {
                compactSvgPaintCss(paint, theme.surface, leaf: true)
            } else { mermaidStyledSvgCss(paint, theme.surface) }
            appendSvgElementPaint(xml, if (look == "handDrawn") { boxPaint + "stroke:none;" } else { boxPaint },
                options.cssVariables, existing: {name =>
                    if (["fill", "stroke", "stroke-width"].contains(name)) { Some("") } else { None<String> }
                })
        }
        xml.end()
        if (look == "handDrawn") {
            let rough = MermaidRoughShape(seed: sketchSeed, strokeWidth: 1.0)
            let outline = rough.rectangle(local.x, local.y, local.width, local.height, filled: false)
            xml.start("path")
            xml.attribute("class", "class-rough-outline")
            xml.attribute("fill", "none")
            xml.attribute("stroke", paint.readProperty("stroke") ?? theme.border)
            xml.attribute("d", outline.outline.svg())
            xml.end()
        }
        let dividerY = local.y + header
        if (compact && sections) {
            appendClassDivider(xml, local, dividerY, dividerY + attributeHeight, paint, theme.border,
                compact: true, authoredStroke: dividerStroke)
        }
        for (i in 0..classDef.annotations.size) {
            let size = classAnnotationSize(style)
            let lineHeight = classAnnotationHeight(style)
            let top = local.y + 8.0 + Float64(i) * lineHeight
            let text = "«" + classDef.annotations[i] + "»"
            if (compact) {
                xml.start("text")
                xml.attribute("class", "class-annotation")
                xml.attribute("x", svgRouteCoordinate(center))
                xml.attribute("y", svgRouteCoordinate(top + lineHeight / 2.0 + size * 0.35))
                xml.attribute("text-anchor", "middle")
                xml.attribute("font-size", svgRouteCoordinate(size))
                xml.attribute("fill", ink ?? theme.muted)
                xml.text(text)
                xml.end()
            } else {
                appendClassLabel(xml, text, center, top + size, "class-annotation",
                    style: classTextCss(style, theme.foreground, size))
            }
        }
        let titleCss = classTextCss(style, theme.foreground, titleSize) + ";font-weight:700"
        if (compact && richTitle.isNone()) {
            let titleHeight = floor(titleSize * 1.5 + 0.5)
            let baseline = local.y + header - 8.0 - titleHeight / 2.0 + titleSize * 0.35
            xml.start("text")
            xml.attribute("class", "class-name")
            xml.attribute("font-weight", "var(--_hw)")
            if (let Some(value) <- ink) { xml.attribute("fill", value) }
            if (!textCss.isEmpty()) { xml.attribute("style", textCss) }
            xml.attribute("text-anchor", "middle")
            xml.attribute("xml:space", "preserve")
            xml.start("tspan")
            xml.attribute("x", "0")
            xml.attribute("y", svgRouteCoordinate(baseline))
            let title = classTitle(classDef)
            if (title.trimAscii().isEmpty()) {
                xml.attribute("font-weight", "var(--_w)")
                xml.finishStart()
            } else {
                xml.text(title)
            }
            xml.end()
            xml.end()
        } else if (let Some(label) <- richTitle) {
            let top = local.y + header - 8.0 - label.height
            if (compact) {
                appendCssLabel(xml, label, "class-name", center, top, heading: true, fill: ink,
                    centeredBaseline: true)
            } else {
                appendCssLabel(xml, label, "class-name", center, top, inlineStyle: titleCss)
            }
        } else {
            appendClassLabel(xml, classTitle(classDef), center, local.y + header - 8.0 - (floor(titleSize * 1.5 + 0.5) - titleSize) / 2.0,
                "class-name", style: titleCss)
        }
        if (sections) {
            if (!compact) { appendClassDivider(xml, local, dividerY, dividerY + attributeHeight, paint, theme.border) }
            let memberX = local.x + max(0.0, family.padding ?? 12.0)
            if (compact && attributes + methods > 0) {
                xml.start("g")
                xml.attribute("class", "class-members")
                xml.attribute("font-size", svgRouteCoordinate(memberSize))
                if (let Some(value) <- ink) { xml.attribute("fill", value) }
            }
            appendMembers(xml, classDef, style, theme.foreground, memberX, dividerY + dividerMargin, lineHeight,
                false, memberLabels, compact, authoredText: textCss)
            appendMembers(xml, classDef, style, theme.foreground, memberX, dividerY + attributeHeight + dividerMargin,
                lineHeight, true, memberLabels, compact, authoredText: textCss)
            if (compact && attributes + methods > 0) { xml.end() }
        }
        if (link.isSome()) { xml.end() }
        xml.end()
    }

    private func appendClassTooltip(xml: XmlWriter, tooltip: ?String): Unit {
        if (let Some(text) <- tooltip) {
            xml.start("title")
            xml.text(text)
            xml.end()
        }
    }

    private func appendClassDivider(xml: XmlWriter, box: ClassBox, first: Float64, second: Float64,
        paint: MermaidComputedStyle, border: String, compact!: Bool = false,
        authoredStroke!: ?String = None): Unit {
        let left = svgRouteCoordinate(box.x)
        let right = svgRouteCoordinate(box.x + box.width)
        xml.start("path")
        xml.attribute("class", "class-divider")
        xml.attribute("d", "M${left},${svgRouteCoordinate(first)}H${right}M${left},${svgRouteCoordinate(second)}H${right}")
        xml.attribute("fill", "none")
        if (compact) {
            xml.attribute("stroke", border)
            if (let Some(value) <- authoredStroke) { xml.attribute("style", "stroke:${value}") }
        } else {
            xml.attribute("stroke", paint.readProperty("stroke").map({value => mermaidCssColorText(value)}) ?? border)
        }
        xml.end()
    }

    private func appendMembers(xml: XmlWriter, classDef: ClassDef, style: MermaidComputedStyle, fallback: String,
        x: Float64, sectionY: Float64, lineHeight: Float64, methods: Bool, labels: ?Array<MermaidMeasuredLabel>,
        compact: Bool, authoredText!: String = ""): Unit {
        let size = classMemberSize(style)
        let css = if (compact) { authoredText } else { classTextCss(style, fallback, size) }
        var baseline = sectionY + (if (compact) { lineHeight / 2.0 + size * 0.35 } else { size })
        for (i in 0..classDef.members.size) {
            let member = classDef.members[i]
            if (member.isMethod == methods) {
                let separator = if (css.isEmpty() || css.endsWith(";")) { "" } else { ";" }
                let memberCss = match (member.classifier) {
                    case "$" => css + separator + "text-decoration:underline"
                    case "*" => css + separator + "font-style:italic"
                    case _ => css
                }
                if (let Some(measured) <- labels && measured[i].lines.size > 1) {
                    let label = measured[i]
                    appendCssLabel(xml, label, "class-member", x, baseline - label.lines[0].baseline,
                        anchor: "start", inlineStyle: if (memberCss.isEmpty()) { None<String> } else { Some(memberCss) })
                    baseline += max(lineHeight, label.height)
                } else {
                    if (compact) {
                        xml.start("text")
                        xml.attribute("class", "class-member")
                        if (member.classifier == "*") { xml.attribute("font-style", "italic") }
                        let inline = if (member.classifier == "$") { memberCss } else { css }
                        if (!inline.isEmpty()) { xml.attribute("style", inline) }
                        xml.attribute("x", svgRouteCoordinate(x))
                        xml.attribute("y", svgRouteCoordinate(baseline))
                        xml.text(member.displayText)
                        xml.end()
                    } else {
                        appendClassLabel(xml, member.displayText, x, baseline, "class-member", anchor: "start", style: memberCss)
                    }
                    baseline += lineHeight
                }
            }
        }
    }

    private func classTextCss(style: MermaidComputedStyle, fallback: String, size: Float64): String {
        return mermaidSvgFontCss(style) + "font-size:" + svgRouteCoordinate(size) + "px;fill:" +
            mermaidCssColorText(style.readProperty("color") ?? fallback)
    }

    private func appendRelation(xml: XmlWriter, options: MermaidRenderOptions, relation: ClassRelation,
        route: GraphRoute, direction: GraphDirection, theme: ThemePaints, look: String, sketchSeed: Float64,
        ordinal: Int64, compact: Bool, label: MermaidMeasuredLabel, loop: Bool, ordered: Bool): Unit {
        if (route.points.size < 2) { return }
        let horizontal = if (let GraphDirection.LR | GraphDirection.RL <- direction) { true } else { false }
        xml.start("g")
        xml.attribute("class", "class-relation-group")
        xml.attribute("data-id", "id_${relation.source}_${relation.target}_${ordinal}")
        let inlineEndpoints = svgUseInlineEndpoints(options, DiagramKind.Class)
        let pathPoints = Array<GraphPoint>(route.points.size, {i => route.points[i]})
        let last = pathPoints.size - 1
        let startMarker = if (relation.startMarker == "association") { "point" } else { relation.startMarker }
        let endMarker = if (relation.endMarker == "association") { "point" } else { relation.endMarker }
        let path = if (loop) {
            let startTrim = if (inlineEndpoints) { svgEndpointTrim(startMarker) } else { 0.0 }
            let endTrim = if (inlineEndpoints) { svgEndpointTrim(endMarker) } else { 0.0 }
            let result = MermaidCurvePath()
            result.move(GraphPoint(pathPoints[0].x + startTrim, pathPoints[0].y))
            result.cubic(GraphPoint(pathPoints[1].x + startTrim, pathPoints[1].y),
                GraphPoint(pathPoints[2].x + endTrim, pathPoints[2].y),
                GraphPoint(pathPoints[3].x + endTrim, pathPoints[3].y))
            result
        } else if (ordered && inlineEndpoints) {
            let startTrim = svgEndpointTrim(startMarker)
            let endTrim = svgEndpointTrim(endMarker)
            smoothEdgeRoute(pathPoints, horizontal, startTrim: startTrim, endTrim: endTrim,
                startReach: if (startTrim > 0.0) { startTrim + 6.0 } else { 0.0 },
                endReach: if (endTrim > 0.0) { endTrim + 6.0 } else { 0.0 })
        } else {
            if (inlineEndpoints) {
                pathPoints[0] = svgTrimEndpoint(route.points[0], route.points[1], svgEndpointTrim(startMarker))
                pathPoints[last] = svgTrimEndpoint(route.points[last], route.points[last - 1], svgEndpointTrim(endMarker))
            }
            smoothEdgeRoute(pathPoints, horizontal)
        }
        if (look == "handDrawn") {
            let rough = MermaidRoughShape(seed: sketchSeed, strokeWidth: 1.0).path(path)
            xml.start("path")
            xml.attribute("class", "class-rough-relation")
            xml.attribute("d", rough.outline.svg())
            xml.attribute("fill", "none")
            xml.attribute("stroke", theme.line)
            if (relation.dashed) { xml.attribute("stroke-dasharray", "5 5") }
            xml.end()
        }
        xml.start("path")
        xml.attribute("class", if (relation.dashed) { "class-relation class-relation-dashed" } else { "class-relation" })
        xml.attribute("d", path.svg(routePairs: inlineEndpoints))
        if (compact && relation.dashed) { xml.attribute("stroke-dasharray", "6 4") }
        if (look == "handDrawn") { xml.attribute("stroke-opacity", "0") }
        if (!inlineEndpoints) {
            appendMarker(xml, options, "start", relation.startMarker)
            appendMarker(xml, options, "end", relation.endMarker)
        }
        xml.end()
        if (inlineEndpoints) {
            let neighbor = {at: Int64, next: Int64 =>
                let port = route.points[at]
                let adjacent = route.points[next]
                if (!ordered || loop || abs(port.x - adjacent.x) < 0.01 || abs(port.y - adjacent.y) < 0.01) {
                    adjacent
                } else if (horizontal) { GraphPoint(adjacent.x, port.y) }
                else { GraphPoint(port.x, adjacent.y) }
            }
            appendSvgEndpoint(xml, startMarker, route.points[0], neighbor(0, 1), theme.line, theme.background,
                inheritClassPaint: compact)
            appendSvgEndpoint(xml, endMarker, route.points[last], neighbor(last, last - 1), theme.line, theme.background,
                inheritClassPaint: compact)
        }
        if (!compact) {
            if (let Some(point) <- route.labelCenter && !relation.label.isEmpty()) {
                if (options.cssVariables) {
                    appendSvgLabelBackground(xml, label, "class-relation-label-background", point.x, point.y, theme.background)
                }
                appendCssLabel(xml, label, "class-relation-label", point.x, point.y - label.height / 2.0,
                    semanticSpans: supportsSemanticCssLabel(label), centeredBaseline: options.cssVariables)
            }
            appendRelationCardinality(xml, relation.startCardinality, route.sourceLabelCenter, 4.0)
            appendRelationCardinality(xml, relation.endCardinality, route.targetLabelCenter, 4.0)
        }
        xml.end()
    }

    // Routing reserves space to place cards. The fitted canvas instead uses
    // the cards at their final positions beside the actual ports.
    private func classRelationBounds(diagram: ClassDiagram, layout: GraphLayoutResult, routes: HashMap<Int64, GraphRoute>,
        labels: HashMap<Int64, MermaidMeasuredLabel>, font: MermaidFontStyle, options: MermaidRenderOptions,
        padding: Float64): GraphNodeBox {
        // left, top, right, bottom in the same coordinate space as the routes.
        let extents = Array<Float64>(4, repeat: 0.0)
        let include = {x: Float64, y: Float64, width: Float64, height: Float64 =>
            extents[0] = min(extents[0], x - padding)
            extents[1] = min(extents[1], y - padding)
            extents[2] = max(extents[2], x + width + padding)
            extents[3] = max(extents[3], y + height + padding)
        }
        for (box in layout.nodes) { include(box.x, box.y, box.width, box.height) }
        for (route in layout.routes) {
            for (point in route.points) { include(point.x, point.y, 0.0, 0.0) }
        }
        let cardHeight = floor(font.size * 1.4 + 0.5)
        for ((index, route) in routes) {
            let label = labels[index]
            if (let Some(center) <- route.labelCenter && label.width > 0.0) {
                let width = label.width + 12.0
                let height = label.height + 4.0
                include(center.x - width / 2.0, center.y - height / 2.0, width, height)
            }
            let relation = diagram.relations[index]
            for ((text, center) in [(relation.startCardinality, route.sourceLabelCenter),
                (relation.endCardinality, route.targetLabelCenter)]) {
                if (let Some(point) <- center && hasCardinality(text)) {
                    let width = options.textMeasurer.measureText(text, font).width
                    include(point.x - width / 2.0, point.y - cardHeight / 2.0, width, cardHeight)
                }
            }
        }
        return GraphNodeBox(extents[0], extents[1], extents[2] - extents[0], extents[3] - extents[1])
    }

    private func arrangeUnconnectedNamespaces(diagram: ClassDiagram, spaces: ArrayList<ClassNamespace>,
        nodes: Array<GraphNode>, settings: GraphLayoutOptions,
        arrange: (Array<GraphNode>, Array<GraphEdge>, GraphLayoutOptions) -> GraphLayoutResult): GraphLayoutResult {
        // The writer keeps namespace, class, interface and note arrays
        // separately, while the layered layout sees authored siblings together.
        let unknown = Int64.Max
        let offsets = ArrayList<Int64>()
        for (space in spaces) {
            offsets.add(if (space.sourceSpans.isEmpty()) { unknown } else { space.sourceSpans[0].startByte })
        }
        for (item in diagram.classes) {
            offsets.add(if (item.sourceSpans.isEmpty()) { unknown } else { item.sourceSpans[0].startByte })
        }
        for (item in diagram.interfaces) { offsets.add(item.sourceSpan.map({span => span.startByte}) ?? unknown) }
        for (item in diagram.notes) { offsets.add(item.sourceSpan.map({span => span.startByte}) ?? unknown) }
        // Synthetic prefixes inherit the earliest declaration within them.
        let first = offsets.toArray()
        var at = nodes.size
        while (at > 0) {
            at--
            if (let Some(parent) <- nodes[at].parent && offsets[parent] == unknown) {
                first[parent] = min(first[parent], first[at])
            }
        }
        let order = Array<Int64>(nodes.size, {i => i})
        sort(order, lessThan: {a, b => if (first[a] == first[b]) { a < b } else { first[a] < first[b] }})
        let position = Array<Int64>(nodes.size, repeat: 0)
        for (i in 0..order.size) { position[order[i]] = i }
        let ordered = Array<GraphNode>(nodes.size, {i =>
            let node = nodes[order[i]]
            GraphNode(node.width, node.height, parent: node.parent.map({p => position[p]}),
                container: node.container, outline: node.outline, localDirection: node.localDirection,
                headerWidth: node.headerWidth, headerHeight: node.headerHeight, padding: node.padding,
                initialPosition: node.initialPosition, algorithm: node.algorithm, sideSpan: node.sideSpan)
        })
        let layout = arrange(ordered, [], settings)
        if (layout.nodes.size != nodes.size) { return layout }
        return GraphLayoutResult(Array<GraphNodeBox>(nodes.size, {i => layout.nodes[position[i]]}),
            layout.routes, layout.bounds, diagnostics: layout.diagnostics,
            ranks: if (layout.ranks.size == nodes.size) { Array<Int64>(nodes.size, {i => layout.ranks[position[i]]}) }
                else { layout.ranks },
            effectiveDirection: layout.effectiveDirection, effectiveLayout: layout.effectiveLayout,
            statistics: layout.statistics)
    }

    private func independentChains(edges: ArrayList<GraphEdge>, nodeCount: Int64): Bool {
        if (edges.size < 2) { return false }
        let previous = Array<Bool>(nodeCount, repeat: false)
        let next = Array<Int64>(nodeCount, repeat: -1)
        for (edge in edges) {
            if (edge.source == edge.target || next[edge.source] >= 0 || previous[edge.target]) { return false }
            next[edge.source] = edge.target
            previous[edge.target] = true
        }
        var chains = 0
        var visited = 0
        for (node in 0..nodeCount) {
            if (previous[node] || next[node] < 0) { continue }
            chains++
            var at = node
            while (next[at] >= 0) {
                visited++
                at = next[at]
            }
        }
        return chains >= 2 && visited == edges.size
    }

    private func classCardinalityRoute(route: GraphRoute, source: GraphNodeBox, target: GraphNodeBox,
        relation: ClassRelation, font: MermaidFontStyle, options: MermaidRenderOptions, leads!: Bool): GraphRoute {
        let points = route.points
        if (points.size < 2) { return route }
        let last = points.size - 1
        let lineHeight = floor(font.size * 1.4 + 0.5)
        let sourceSide = classCardinalitySide(source, points[0])
        let targetSide = classCardinalitySide(target, points[last])
        let endpointWidth = {text: String =>
            if (hasCardinality(text)) { options.textMeasurer.measureText(text, font).width } else { 0.0 }
        }
        let sourceWidth = endpointWidth(relation.startCardinality)
        let targetWidth = endpointWidth(relation.endCardinality)
        let center = {text: String, side: Int64, width: Float64, tip: GraphPoint, toward: GraphPoint, fallback: ?GraphPoint =>
            if (hasCardinality(text)) {
                if (side == 0 || side == 2) {
                    Some(GraphPoint(tip.x + (if (toward.x >= tip.x) { 1.0 } else { -1.0 }) * (9.0 + width / 2.0),
                        tip.y + (if (side == 0) { -1.0 } else { 1.0 }) * (3.0 + lineHeight / 2.0)))
                } else if (side == 1 || side == 3) {
                    Some(GraphPoint(tip.x + (if (side == 3) { -1.0 } else { 1.0 }) * (5.0 + width / 2.0),
                        tip.y + (if (toward.y > tip.y) { 1.0 } else { -1.0 }) * (7.0 + lineHeight / 2.0)))
                } else { fallback }
            } else { None<GraphPoint> }
        }
        let routed = if (leads && route.hops.isEmpty()) {
            let start = classCardinalityLead(points[0], points[1], sourceSide, sourceWidth, lineHeight)
            let end = classCardinalityLead(points[last], points[last - 1], targetSide, targetWidth, lineHeight)
            if (start.isNone() && end.isNone()) { points } else {
                let result = ArrayList<GraphPoint>()
                result.add(points[0])
                if (let Some(point) <- start) { result.add(point) }
                for (i in 1..last) { result.add(points[i]) }
                if (let Some(point) <- end) { result.add(point) }
                result.add(points[last])
                result.toArray()
            }
        } else { points }
        return GraphRoute(routed, labelCenter: route.labelCenter,
            sourceLabelCenter: center(relation.startCardinality, sourceSide, sourceWidth, points[0], points[1],
                route.sourceLabelCenter),
            targetLabelCenter: center(relation.endCardinality, targetSide, targetWidth, points[last], points[last - 1],
                route.targetLabelCenter),
            hops: route.hops, feedback: route.feedback)
    }

    private func classCardinalitySide(box: GraphNodeBox, point: GraphPoint): Int64 {
        let dx = point.x - box.x - box.width / 2.0
        let dy = point.y - box.y - box.height / 2.0
        if (abs(abs(dy) - box.height / 2.0) < 0.5) { return if (dy < 0.0) { 0 } else { 2 } }
        if (abs(abs(dx) - box.width / 2.0) < 0.5) { return if (dx < 0.0) { 3 } else { 1 } }
        return -1
    }

    // the renderer reserves a straight run beside the cardinality before trimming the marker.
    private func classCardinalityLead(tip: GraphPoint, toward: GraphPoint, side: Int64, width: Float64,
        lineHeight: Float64): ?GraphPoint {
        if (side < 0 || width <= 0.0) { return None }
        let horizontal = side == 1 || side == 3
        let reach = if (horizontal) { abs(toward.x - tip.x) } else { abs(toward.y - tip.y) }
        let room = if (horizontal) { width + 10.0 } else { lineHeight + 6.0 }
        let length = min(room, reach * 0.35)
        if (length < 4.0) { return None }
        let step = if (side == 0 || side == 3) { -length } else { length }
        return if (horizontal) { Some(GraphPoint(tip.x + step, tip.y)) }
            else { Some(GraphPoint(tip.x, tip.y + step)) }
    }

    private func classLoopRoute(box: GraphNodeBox, ordinal: Int64, label: MermaidMeasuredLabel): GraphRoute {
        let x = box.x + box.width
        let y = box.y + box.height / 2.0
        let spread = min(box.height / 2.0 - 4.0, 8.0 + Float64(ordinal) * 6.0)
        let reach = classLoopReach + Float64(ordinal) * 8.0
        let center = if (label.width > 0.0) { Some(GraphPoint(x + reach + 10.0 + label.width / 2.0, y)) }
            else { None<GraphPoint> }
        return GraphRoute([GraphPoint(x, y - spread), GraphPoint(x + reach, y - spread),
            GraphPoint(x + reach, y + spread), GraphPoint(x, y + spread)], labelCenter: center)
    }

    private func appendRelationLabelLayers(xml: XmlWriter, options: MermaidRenderOptions, diagram: ClassDiagram,
        routes: HashMap<Int64, GraphRoute>, labels: HashMap<Int64, MermaidMeasuredLabel>,
        theme: ThemePaints): Unit {
        let size = options.config.fontSize ?? 16.0
        let labelSize = floor(size * 0.875 + 0.5)
        let cardSize = floor(size * 0.8 + 0.5)
        let naturalStandardMetrics = options.availableWidth.isNone() && options.config.classDiagram.useWidth.isNone() &&
            (options.textMeasurer is DefaultMermaidTextMeasurer || options.textMeasurer is MermaidAutoTextMeasurer)
        var hasLabels = false
        for (i in 0..diagram.relations.size) {
            if (let Some(route) <- routes.get(i) && let Some(point) <- route.labelCenter &&
                labels[i].width > 0.0) {
                if (!hasLabels) {
                    xml.start("g")
                    xml.attribute("class", "class-edge-labels")
                    xml.attribute("font-size", svgRouteCoordinate(labelSize))
                    hasLabels = true
                }
                let relation = diagram.relations[i]
                let label = labels[i]
                xml.start("g")
                xml.attribute("class", "class-relation-label")
                xml.attribute("data-id", "id_${relation.source}_${relation.target}_${i + 1}")
                // The canvas label plate follows the advance; layout keeps the separate
                // conservative ink width for fallback glyphs and avoids clipping text.
                var contentWidth = None<Float64>
                if (naturalStandardMetrics && label.approximate &&
                    label.parsed.runs.iterator().all({run => !run.font.italic})) {
                    var advance = 0.0
                    for (line in label.lines) { advance = max(advance, line.width) }
                    contentWidth = Some(advance)
                }
                appendSvgLabelBackground(xml, label, "class-relation-label-background", point.x, point.y, theme.background,
                    contentWidth: contentWidth)
                appendCssLabel(xml, label, "", point.x, point.y - label.height / 2.0,
                    semanticSpans: supportsSemanticCssLabel(label), centeredBaseline: true)
                xml.end()
            }
        }
        if (hasLabels) { xml.end() }
        var hasCards = false
        for (i in 0..diagram.relations.size) {
            if (let Some(route) <- routes.get(i)) {
                let relation = diagram.relations[i]
                if ((route.sourceLabelCenter.isSome() && hasCardinality(relation.startCardinality)) ||
                    (route.targetLabelCenter.isSome() && hasCardinality(relation.endCardinality))) {
                    if (!hasCards) {
                        xml.start("g")
                        xml.attribute("class", "class-cardinalities")
                        xml.attribute("font-size", svgRouteCoordinate(cardSize))
                        xml.attribute("fill", theme.muted)
                        hasCards = true
                    }
                    appendRelationCardinality(xml, relation.startCardinality, route.sourceLabelCenter, cardSize * 0.35)
                    appendRelationCardinality(xml, relation.endCardinality, route.targetLabelCenter, cardSize * 0.35)
                }
            }
        }
        if (hasCards) { xml.end() }
    }

    private func appendRelationCardinality(xml: XmlWriter, text: String, center: ?GraphPoint, baseline: Float64): Unit {
        if (let Some(point) <- center && hasCardinality(text)) {
            appendClassLabel(xml, text, point.x, point.y + baseline, "class-cardinality")
        }
    }

    private func appendMarker(xml: XmlWriter, options: MermaidRenderOptions, end: String, marker: String): Unit {
        if (!marker.isEmpty()) {
            xml.attribute("marker-" + end, mermaidSvgMarkerReference(options.idPrefix + "-class-" + marker,
                options, DiagramKind.Class))
        }
    }

    private func classRichLabel(text: String, options: MermaidRenderOptions,
        role: MermaidLabelRole): MermaidMeasuredLabel {
        let config = options.config
        let font = MermaidFontStyle(family: config.fontFamily ?? "Arial", size: (config.fontSize ?? 16.0) * 0.875)
        let source = MermaidLabelParser.parse(text, classLabelProfile(options, role), font: font)
        return MermaidLabelLayout.measure(source, measurer: options.textMeasurer)
    }

    private func alignedClassLabel(text: String, options: MermaidRenderOptions, role: MermaidLabelRole,
        size: Float64, width: Float64, rich!: Bool = true): MermaidMeasuredLabel {
        let font = MermaidFontStyle(family: options.config.fontFamily ?? "Arial", size: size)
        let profile = if (rich) { classLabelProfile(options, role) }
            else { MermaidLabelProfile(MermaidLabelSyntax.Plain, html: false) }
        return measureAlignedClassLabel(text, options, profile, font, width)
    }

    private func classLabelProfile(options: MermaidRenderOptions, role: MermaidLabelRole): MermaidLabelProfile {
        let config = options.config
        if (config.classDiagram.htmlLabels ?? config.htmlLabels ?? true) {
            return MermaidLabelProfile.forKind(DiagramKind.Class, role: role)
        }
        return MermaidLabelProfile(MermaidLabelSyntax.Literal, html: false)
    }

    private func measureAlignedClassLabel(text: String, options: MermaidRenderOptions, profile: MermaidLabelProfile,
        font: MermaidFontStyle, width: Float64): MermaidMeasuredLabel {
        let parsed = MermaidLabelParser.parse(text, profile, font: font)
        let measured = MermaidLabelLayout.measure(parsed, measurer: options.textMeasurer, availableWidth: width)
        return alignClassLabelGeometry(measured, font.size)
    }

    private func alignClassLabelGeometry(measured: MermaidMeasuredLabel, fontSize: Float64): MermaidMeasuredLabel {
        if (measured.lines.isEmpty()) { return measured }
        let step = floor(fontSize * (if (measured.lines.size > 1) { 1.3 } else { 1.5 }) + 0.5)
        return MermaidMeasuredLabel(measured.parsed, measured.lines, mermaidLabelAdvanceWidth(measured),
            step * Float64(measured.lines.size), 0.0, measured.approximate, measured.overflow, measured.geometryIdentity)
    }

    private func classHeight(classDef: ClassDef, style: MermaidComputedStyle, hideEmpty: Bool,
        family: MermaidClassConfig, title: ?MermaidMeasuredLabel, labels: ?Array<MermaidMeasuredLabel>): Float64 {
        let attributes = countMembers(classDef, false)
        let methods = countMembers(classDef, true)
        let header = classHeaderHeight(classDef, style, title)
        if (hideEmpty && attributes + methods == 0) {
            return header
        }
        let size = classMemberSize(style)
        let lineHeight = max(size, family.textHeight ?? floor(size * 1.5 + 0.5))
        let margin = max(0.0, family.dividerMargin ?? 6.0)
        return header + classSectionHeight(classDef, lineHeight, margin, false, labels) +
            classSectionHeight(classDef, lineHeight, margin, true, labels)
    }

    private func classHeaderHeight(classDef: ClassDef, style: MermaidComputedStyle, title: ?MermaidMeasuredLabel): Float64 {
        let height = max(floor(1.5 * style.font.size + 0.5), title.map({label => label.height}).getOrDefault({=> 0.0}))
        return 16.0 + classAnnotationHeight(style) * Float64(classDef.annotations.size) + height
    }

    private func classAnnotationSize(style: MermaidComputedStyle): Float64 {
        return max(1.0, floor(style.font.size * 0.8 + 0.5))
    }

    private func classAnnotationHeight(style: MermaidComputedStyle): Float64 {
        return floor(classAnnotationSize(style) * 1.4 + 0.5)
    }

    private func classSectionHeight(classDef: ClassDef, lineHeight: Float64, margin: Float64, methods: Bool,
        labels: ?Array<MermaidMeasuredLabel>): Float64 {
        if (countMembers(classDef, methods) == 0) { return max(0.0, 2.0 * margin - 2.0) }
        var height = 2.0 * margin
        for (i in 0..classDef.members.size) {
            if (classDef.members[i].isMethod != methods) { continue }
            if (let Some(measured) <- labels && measured[i].lines.size > 1) {
                height += max(lineHeight, measured[i].height)
            } else {
                height += lineHeight
            }
        }
        return height
    }

    private func classMemberSize(style: MermaidComputedStyle): Float64 {
        return max(1.0, floor(style.font.size * 0.875 + 0.5))
    }

    private func classTitle(classDef: ClassDef): String {
        return classDef.label + (classDef.genericType.map({value => "<" + classGenericTypes(value) + ">"}) ?? "")
    }

    private func measureClassTitle(classDef: ClassDef, options: MermaidRenderOptions,
        font: MermaidFontStyle, measurer: MermaidTextMeasurer, compact: Bool): ?MermaidMeasuredLabel {
        let config = options.config
        if (!(config.classDiagram.htmlLabels ?? config.htmlLabels ?? true) || !classDef.label.contains("<")) {
            return None
        }
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Plain)
        let labelFont = if (compact) {
            MermaidFontStyle(family: font.family, size: font.size, weight: 700, italic: font.italic)
        } else { font }
        let parsed = MermaidLabelParser.parse(classTitle(classDef), profile, font: labelFont)
        let measured = MermaidLabelLayout.measure(parsed, measurer: measurer)
        return if (compact) { alignClassLabelGeometry(measured, font.size) } else { measured }
    }

    private func hasCardinality(text: String): Bool {
        return !text.isEmpty() && text != "none"
    }

    private func classCardinalityWidth(text: String, options: MermaidRenderOptions): Float64 {
        return if (hasCardinality(text)) { options.textMeasurer.measureText(text) + 4.0 } else { 0.0 }
    }

    private func appendClassLabel(xml: XmlWriter, text: String, x: Float64, y: Float64, classes: String,
        anchor!: String = "middle", style!: String = ""): Unit {
        xml.start("text")
        xml.attribute("class", classes)
        xml.attribute("x", svgRouteCoordinate(x))
        xml.attribute("y", svgRouteCoordinate(y))
        xml.attribute("text-anchor", anchor)
        if (!style.isEmpty()) { xml.attribute("style", style) }
        xml.text(text)
        xml.end()
    }

    private func classWidth(classDef: ClassDef, measurer: MermaidTextMeasurer, style: MermaidComputedStyle,
        family: MermaidClassConfig, title: ?MermaidMeasuredLabel, labels: ?Array<MermaidMeasuredLabel>): Float64 {
        let padding = 2.0 * max(0.0, family.padding ?? 12.0)
        let font = style.font
        let memberFont = MermaidFontStyle(family: font.family, size: classMemberSize(style), weight: font.weight,
            italic: font.italic, monospace: font.monospace)
        let titleFont = MermaidFontStyle(family: font.family, size: font.size, weight: 700,
            italic: font.italic, monospace: font.monospace)
        let annotationFont = MermaidFontStyle(family: font.family, size: classAnnotationSize(style),
            monospace: font.monospace)
        var width = (title.map({label => label.width}) ??
            measurer.measureText(classTitle(classDef), titleFont).width) + padding
        for (annotation in classDef.annotations) {
            width = max(width, measurer.measureText("«" + annotation + "»", annotationFont).width + padding)
        }
        for (i in 0..classDef.members.size) {
            let measured = if (let Some(layout) <- labels) { layout[i].width } else {
                let member = classDef.members[i]
                let measuredFont = if (member.classifier == "*" && !memberFont.italic) {
                    MermaidFontStyle(family: memberFont.family, size: memberFont.size, weight: memberFont.weight,
                        italic: true, monospace: memberFont.monospace)
                } else { memberFont }
                measurer.measureText(member.displayText, measuredFont).width
            }
            width = max(width, measured + padding)
        }
        return width
    }

    private func measureClassMembers(classDef: ClassDef, options: MermaidRenderOptions, style: MermaidComputedStyle,
        width: Float64): Array<MermaidMeasuredLabel> {
        let font = style.font
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Plain, html: false)
        return Array<MermaidMeasuredLabel>(classDef.members.size, {i =>
            let member = classDef.members[i]
            let memberFont = MermaidFontStyle(family: font.family, size: classMemberSize(style), weight: font.weight,
                italic: font.italic || member.classifier == "*", monospace: font.monospace)
            let parsed = MermaidLabelParser.parse(member.displayText, profile, font: memberFont)
            MermaidLabelLayout.measure(parsed, measurer: options.textMeasurer, availableWidth: width)
        })
    }

    private func countMembers(classDef: ClassDef, methods: Bool): Int64 {
        var count: Int64 = 0
        for (member in classDef.members) {
            if (member.isMethod == methods) {
                count++
            }
        }
        return count
    }

}

class ClassBox {
    ClassBox(let x: Float64, let y: Float64, let width: Float64, let height: Float64) {}
}
