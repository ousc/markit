package mermaid4cj.svg

import std.collection.{ArrayList, HashSet}
import std.sort.sort
import std.math.ceil
import mermaid4cj.core.*
import mermaid4cj.svg.xml.XmlWriter
import mermaid4cj.layout.{StateLayoutKind, StateLayoutLabel, StateLayoutNode, StateLayoutPlan, GraphNodeBox, GraphPoint,
    GraphRoute, GraphDirection, StateLayoutMemo, layoutStateDiagram, stateShapeNominalInk, stateLayoutFinalPaint,
    stateShapePort, stateShapeLocalBox, stateLayoutEdgeDirection, stateLayoutLabelInk, StateLoopGeometry,
    stateRootSvgStyle}

// Shape writer consumes one measured graph plan. It does not parse source,
// resolve a second configuration or estimate text width while serializing.
public class StateSvgWriter {
    private let memo = StateLayoutMemo()
    private let sketchMemo = StateSketchMemo()
    public StateSvgWriter() {}

    public func write(diagram: StateDiagram, options: MermaidRenderOptions): String {
        return writeResult(diagram, options).svg
    }

    protected func writeResult(diagram: StateDiagram, options: MermaidRenderOptions,
        data!: ?StateDataView = None<StateDataView>): MermaidRenderResult {
        let config = options.config
        let compactText = config.themeCSS.isNone()
        let defaultCss = options.cssVariables && compactText
        let sketches = sketchMemo.begin(config.handDrawnSeed ?? 0.0)
        let measured = layoutStateDiagram(
            diagram,
            options,
            dataOverride: data,
            memo: memo,
            shapeInk: {
                index, spec => if (spec.sketched) {
                    sketches.measure(index, spec)
                } else {
                    stateShapeNominalInk(spec)
                }
            },
            roughBoxes: {index, spec => sketches.boxes(index, spec)},
            shapePort: {
                index, spec, origin, aim, port =>
                    let ideal = stateShapePort(spec, origin, aim, port: port)
                    if (spec.sketched && !spec.parts.isEmpty()) {
                        let part = spec.parts[0];
                        let local = stateShapeLocalBox(part.body)
                        let matrix = MermaidAffineTransform(e: origin.x, f: origin.y)
                            .then(spec.group)
                            .then(part.matrix)
                        let center = matrix.point(local.x + local.width / 2.0, local.y + local.height / 2.0)
                        mermaidRoughOutlinePort(sketches.parts(index, spec)[0].outline, matrix,
                            GraphPoint(center[0], center[1]), ideal).getOrDefault({=> ideal})
                    } else {
                        ideal
                    }
            }
        )
        let diagnostics = ArrayList<String>()
        let seen = HashSet<String>()
        var supported = true
        for (message in measured.warnings) {
            stateOutputMessage(diagnostics, seen, message)
        }
        for (message in measured.geometry.diagnostics) {
            let severity = match (message.severity) {
                case MermaidDiagnosticSeverity.Error =>
                    supported = false
                    "error"
                case _ => "warning"
            }
            // The indexed graph core has no author positions. Its placeholder
            // span must never masquerade as source byte0 in public output.
            stateOutputMessage(diagnostics, seen, severity + " " + message.code + ": " + message.message)
        }
        if (!supported) {
            let svg = if (options.errorSvg && !(options.config.suppressErrorRendering ?? false)) {
                ErrorSvgWriter().write("Mermaid layout error", String.join(diagnostics.toArray(), delimiter: "\n"),
                    options)
            } else {
                ""
            }
            return MermaidRenderResult(svg, kind: DiagramKind.State, diagnostics: diagnostics.toArray(),
                supported: false)
        }
        let curvedBanks = Array<Bool>(measured.edges.size, {
            i =>
                let edge = measured.edges[i].graph
                let route = measured.geometry.routes[i]
                measured.geometry.effectiveLayout == "elk" && edge.curvedBank && edge.labelWidth == 0.0 &&
                    route.points.size == 2 && !route.feedback &&
                    measured.nodes[edge.source].parent == measured.nodes[edge.target].parent &&
                    measured.geometry.ranks[edge.target] == measured.geometry.ranks[edge.source] + 1
        })
        let routedPaths = Array<Bool>(measured.edges.size, {
            i => curvedBanks[i] || (measured.geometry.effectiveLayout != "elk" &&
                measured.geometry.routes[i].hops.isEmpty() && measured.edges[i].source.pattern != Some("dashed") &&
                measured.edges[i].source.look != "neo")
        })
        // Request-local shared side reach (the renderer svg/edges.ts sideReach).
        // It only reads the final physical routes and original typed endpoints.
        let reaches = Array<Float64>(measured.nodes.size * 4, repeat: 0.0)
        for (i in 0..measured.edges.size) {
            if (measured.edges[i].source.pattern == Some("dashed") || (i < measured.loops.size &&
                measured.loops[i].isSome())) {
                continue
            }
            let direction = stateLayoutEdgeDirection(measured, measured.edges[i])
            let horizontal = match (direction) {
                case GraphDirection.LR | GraphDirection.RL => true;
                case _ => false
            }
            let physical = stateEdgeLookRoute(measured.geometry.routes[i], measured.edges[i].source,
                measured.geometry.effectiveLayout == "elk")
            let side = stateRouteEndpointSide(physical, horizontal, false)
            if (side >= 0) {
                let reach = if (measured.edges[i].source.arrowTypeEnd == "arrow_barb_neo") {
                    11.5
                } else {
                    13.0
                }
                let at = measured.edges[i].graph.target * 4 + side
                reaches[at] = max(reaches[at], reach)
            }
        }
        let paths = ArrayList<MermaidCurvePath>()
        let pathMatrices = ArrayList<MermaidAffineTransform>()
        let pathDashes = ArrayList<?String>()
        let title = if (let Some(label) <- measured.title && defaultCss &&
            measured.geometry.effectiveLayout == "dagre" && !options.isConfigExplicit("state.titleTopMargin") &&
            label.prepared.geometry.styledPlan.flatMap({plan => plan.transform}).isNone() &&
            measured.edges.iterator().all({edge => (edge.style.readProperty("transform") ?? "none") == "none"}) &&
            measured.physical.iterator().all({shape => !shape.spec.sketched && svgIdentityTransform(shape.spec.group) &&
                shape.spec.parts.iterator().all({part => svgIdentityTransform(part.matrix)})})) {
            Some(label)
        } else {
            None<StateLayoutLabel>
        }
        let graphBounds = if (title.isSome()) { measured.geometry.bounds } else { measured.paintBounds }
        var left = graphBounds.x
        var top = graphBounds.y
        var right = left + graphBounds.width
        var bottom = top + graphBounds.height
        for (i in 0..measured.geometry.routes.size) {
            let route = stateEdgeLookRoute(measured.geometry.routes[i], measured.edges[i].source,
                measured.geometry.effectiveLayout == "elk")
            let curve = if (measured.geometry.effectiveLayout == "elk") {
                "rounded"
            } else {
                options.config.flowchart.curve ?? "basis"
            }
            let loop = if (i < measured.loops.size) {
                measured.loops[i]
            } else {
                None<StateLoopGeometry>
            }
            let smooth = if (let Some(value) <- loop) {
                stateCubicLoopPath(value,
                    trim: if (measured.edges[i].source.pattern == Some("dashed")) {
                        0.0
                    } else if (measured.edges[i].source.arrowTypeEnd == "arrow_barb_neo") {
                        5.5
                    } else if (routedPaths[i]) {
                        7.0
                    } else {
                        0.0
                    })
            } else if (measured.geometry.effectiveLayout == "dagre" &&
                !options.isConfigExplicit("flowchart.curve") && stateNeoSynchronizationEdge(measured, i)) {
                let direction = stateLayoutEdgeDirection(measured, measured.edges[i])
                let horizontal = match (direction) {
                    case GraphDirection.LR | GraphDirection.RL => true
                    case _ => false
                }
                // Take the physical bar ports before the generic Neo marker
                // offset, so the shared curve can align its endpoint tangent.
                smoothEdgeRoute(measured.geometry.routes[i].points, horizontal, endReach: 13.0,
                    endTrim: if (defaultCss) { 7.0 } else { 5.5 })
            } else if (routedPaths[i]) {
                let direction = stateLayoutEdgeDirection(measured, measured.edges[i])
                let horizontal = match (direction) {
                    case GraphDirection.LR | GraphDirection.RL => true;
                    case _ => false
                }
                let sourceSide = stateRouteEndpointSide(route, horizontal, true)
                let targetSide = stateRouteEndpointSide(route, horizontal, false)
                stateEdgeCurvePath(route, horizontal, startReach: if (sourceSide >= 0) {
                    reaches[measured.edges[i].graph.source * 4 + sourceSide]
                } else {
                    0.0
                }, endReach: if (targetSide >= 0) {
                    max(13.0, reaches[measured.edges[i].graph.target * 4 + targetSide])
                } else {
                    13.0
                }, curve: curve)
            } else {
                mermaidCurveRoute(route, curve)
            }
            paths.add(smooth)
        }
        if (curvedBanks.contains(true)) {
            match (options.config.elk.lineHops) {
                case Some(MermaidLineHops.Disabled) => ()
                case Some(MermaidLineHops.Gap) => stateEdgeLineHops(paths, curvedBanks, true)
                case _ => stateEdgeLineHops(paths, curvedBanks, false)
            }
        }
        for (i in 0..paths.size) {
            let smooth = paths[i]
            let path = if (measured.edges[i].source.look == "handDrawn") {
                sketches.edge(i, smooth, measured.edges[i].style.length("stroke-width").getOrDefault({=> 1.3})).outline
            } else {
                smooth
            }
            if (!path.finite) {
                let message = "error state.path.numeric: Curve control points exceed finite SVG coordinates"
                stateOutputMessage(diagnostics, seen, message)
                let svg = if (options.errorSvg && !(options.config.suppressErrorRendering ?? false)) {
                    ErrorSvgWriter().write("Mermaid path error", message, options)
                } else {
                    ""
                }
                return MermaidRenderResult(svg, kind: DiagramKind.State, diagnostics: diagnostics.toArray(),
                    supported: false)
            }
            paths[i] = path
            pathDashes.add(if (measured.edges[i].source.pattern == Some("dashed")) {
                if (measured.edges[i].source.look == "neo") {
                    stateNeoNoteDashes(path)
                } else {
                    "3 4"
                }
            } else {
                None<String>
            })
            let lineStyle = measured.edges[i].style
            let stroke = max(0.0, lineStyle.length("stroke-width").getOrDefault({=> 1.0})) / 2.0
            let box = path.bounds
            let transformed = mermaidSvgShapeTransform(lineStyle, (box.x, box.y, box.width, box.height),
                measured.rootStyle.font.size,
                strokeBox: (box.x - stroke, box.y - stroke, box.width + 2.0 * stroke, box.height + 2.0 * stroke),
                context: options.sourceContext)
            pathMatrices.add(transformed[0])
            for (message in transformed[1]) {
                stateOutputMessage(diagnostics, seen, message)
            }
            let ink = transformed[0].bounds(box.x - stroke, box.y - stroke, box.width + 2.0 * stroke,
                box.height + 2.0 * stroke)
            left = if (ink[0] < left) {
                ink[0]
            } else {
                left
            }
            top = if (ink[1] < top) {
                ink[1]
            } else {
                top
            }
            right = if (ink[0] + ink[2] > right) {
                ink[0] + ink[2]
            } else {
                right
            }
            bottom = if (ink[1] + ink[3] > bottom) {
                ink[1] + ink[3]
            } else {
                bottom
            }
        }
        for (i in 0..measured.physical.size) {
            let physical = measured.physical[i];
            let origin = measured.origins[i]
            let ink = if (physical.spec.sketched) {
                sketches.measure(i, physical.spec)
            } else {
                stateShapeNominalInk(physical.spec)
            }
            left = min(left, origin.x + ink.x)
            top = min(top, origin.y + ink.y)
            right = max(right, origin.x + ink.x + ink.width)
            bottom = max(bottom, origin.y + ink.y + ink.height)
        }
        for (i in 0..measured.edges.size) {
            if (let Some(center) <- measured.geometry.routes[i].labelCenter) {
                let label = measured.edges[i].label;
                let ink = stateLayoutLabelInk(label, center.x, center.y - label.height / 2.0)
                left = min(left, ink.x)
                top = min(top, ink.y)
                right = max(right, ink.x + ink.width)
                bottom = max(bottom, ink.y + ink.height)
            }
        }
        let (b, titleBodyOffset) = if (let Some(label) <- title) {
            // the renderer svg/title.ts composes the heading above a centered graph in
            // a zero-origin viewport. Graph ink already includes its padding.
            let graphWidth = ceil(right - left)
            let width = max(graphWidth, ceil(label.width + 16.0))
            let shift = label.height + 12.0
            (GraphNodeBox(0.0, 0.0, width, ceil(bottom - top + shift)),
                Some(GraphPoint((width - graphWidth) / 2.0 - left, shift - top)))
        } else {
            var width = ceil(right - left)
            if (let Some(label) <- measured.title) {
                let ink = stateLayoutLabelInk(label, 0.0, measured.titleOrigin.y)
                width = ceil(max(width, max(-2.0 * ink.x, 2.0 * (ink.x + ink.width))))
                top = min(top, ink.y)
                bottom = max(bottom, ink.y + ink.height)
            }
            (GraphNodeBox(left, top, width, ceil(bottom - top)), None<GraphPoint>)
        }
        let roughSources = Array<Array<(String, String)>>(measured.physical.size, {
            i => if (!measured.physical[i].spec.sketched) {
                []
            } else {
                let values = sketches.parts(i, measured.physical[i].spec)
                Array<(String, String)>(values.size, {j => (values[j].fill.svg(), values[j].outline.svg())})
            }
        })
        let paintPaths = ArrayList<(String, GraphNodeBox, ?String)>()
        for (i in 0..paths.size) {
            let path = paths[i]
            paintPaths.add((path.svg(), path.bounds, pathDashes[i]))
        }
        let plan = stateLayoutFinalPaint(measured, options, b, paintPaths.toArray(), pathMatrices.toArray(),
            roughSources)
        let theme = plan.paints
        let paintScope = SvgPaintScope(plan.rootStyle, options)
        for (message in plan.warnings) {
            stateOutputMessage(diagnostics, seen, message)
        }
        // Ink/stroke/arrow extents have a real margin outside graph bounds.
        let margin = 0.0
        let out = StringBuilder()
        let widthText = svgRouteCoordinate(ceil(max(1.0, b.width + 2.0 * margin)))
        let heightText = svgRouteCoordinate(ceil(max(1.0, b.height + 2.0 * margin)))
        let viewBox = svgRouteCoordinate(b.x - margin) + " " + svgRouteCoordinate(b.y - margin) + " " +
            widthText + " " + heightText
        let style = plan.rootElement.attributes.get("style")
            .getOrDefault({=> stateRootSvgStyle(plan.rootStyle, theme.rootStyle)})
        let responsive = options.config.state.useMaxWidth ?? true
        let rootCss = if (defaultCss) {
            svgFitFirstStyle(style, if (responsive) { "max-width:100%;height:auto" } else { "" })
        } else if (responsive) {
            style + ";max-width:100%;height:auto"
        } else {
            style
        }
        let svg = SvgDocument(out, options, options.classPrefix + "-state mermaid4cj-state", viewBox, widthText, heightText,
            rootCss, diagram: if (defaultCss) { Some("state") } else { None<String> },
            alignedTheme: if (defaultCss) { Some(SvgDocumentTheme(theme, plan.rootStyle.font, responsive)) }
                else { None<SvgDocumentTheme> })
        let document = svg.body
        // Keep the original precision for crossing a container boundary and
        // use the ordinary the renderer route grammar within a single classic scope.
        let ordinaryRoutes = Array<Bool>(plan.edges.size, {
            i =>
                let edge = plan.edges[i]
                let source = plan.nodes[edge.graph.source]
                let target = plan.nodes[edge.graph.target]
                defaultCss && routedPaths[i] && !curvedBanks[i] && edge.graph.source != edge.graph.target &&
                    edge.source.look == "classic" && source.parent == target.parent &&
                    source.kind != StateLayoutKind.Composite && target.kind != StateLayoutKind.Composite &&
                    svgIdentityTransform(pathMatrices[i])
        })
        let absoluteMarkers = config.state.arrowMarkerAbsolute ?? config.arrowMarkerAbsolute ?? false
        let inlineArrows = Array<?String>(plan.edges.size, {
            i =>
                let edge = plan.edges[i]
                // aligned 模式下，所有可以内联的箭头都内联（避免 <defs>）
                // Inline arrows carry no url(), so arrowMarkerAbsolute only applies to the non-inline path.
                if ((defaultCss || (ordinaryRoutes[i] && !absoluteMarkers)) &&
                    (edge.source.arrowTypeEnd == "arrow_barb" || edge.source.arrowTypeEnd == "arrow_barb_neo")) {
                    stateInlineArrow(paths[i])
                } else {
                    None<String>
                }
        })
        for (node in plan.nodes) {
            if (let Some(click) <- node.link) {
                if (mermaidSafeHref(mermaidDecodeEntities(click.url)).isNone()) {
                    let text = "Unsafe State link was omitted"
                    if (let Some(span) <- click.urlSpan) {
                        if (let Some(context) <- options.sourceContext) {
                            let warning = MermaidDiagnostic("state.link.unsafe", text, span,
                                MermaidDiagnosticSeverity.Warning)
                            for (message in context.withDiagnostics([warning]).formattedDiagnostics([])) {
                                stateOutputMessage(diagnostics, seen, message)
                            }
                        } else {
                            stateOutputMessage(diagnostics, seen, "warning state.link.unsafe: " + text)
                        }
                    } else {
                        stateOutputMessage(diagnostics, seen, "warning state.link.unsafe: " + text)
                    }
                }
            }
        }
        if (svg.usesAlignedTheme && (config.state.look ?? config.look ?? "classic") == "classic" &&
            stateCanAlignBody(plan, inlineArrows, pathMatrices)) {
            stateAppendAlignedBody(document, plan, paths, inlineArrows, titleBodyOffset,
                {=> appendRegionDividers(document, plan, theme, omitEmpty: true, inheritPaint: true)})
            sketchMemo.commit(sketches)
            return MermaidRenderResult(svg.finish(), kind: DiagramKind.State, diagnostics: diagnostics.toArray(),
                supported: true)
        }
        let markerIds = HashSet<String>();
        for (i in 0..plan.edges.size) {
            let edge = plan.edges[i]
            // aligned 模式下完全不输出 <defs>，所有箭头都内联处理
            if (defaultCss || edge.source.pattern == Some("dashed") || inlineArrows[i].isSome()) {
                continue
            }
            let stroke = edge.style.properties.get("stroke").getOrDefault({=> theme.line})
            let id = stateEdgeMarkerId(edge.source, i, stroke, theme, options, useCompactMarker: routedPaths[i])
            if (!markerIds.contains(id)) {
                if (markerIds.isEmpty()) {
                    document.start("defs")
                }
                markerIds.add(id)
                stateAppendArrowMarker(document, id, stroke, edge.source.arrowTypeEnd == "arrow_barb_neo",
                    useCompactMarker: routedPaths[i])
            }
        }
        if (!markerIds.isEmpty()) {
            document.end()
        }
        for (message in mermaidSvgMarkerWarnings(options, DiagramKind.State)) {
            stateOutputMessage(diagnostics, seen, message)
        }
        if (let Some(offset) <- titleBodyOffset) {
            if (svg.usesAlignedTheme && statePlainLabel(plan.title.getOrThrow(), weight: 700)) {
                stateAppendAlignedTitle(document, plan, b.width / 2.0)
            } else {
                appendLabel(document, plan.title.getOrThrow(), b.width / 2.0, 8.0, theme.foreground, diagnostics, seen,
                    compactText, inherited: plan.rootStyle, svgFont: plan.rootStyle)
            }
            document.start("g")
            document.attribute("transform", "translate(${svgRouteCoordinate(offset.x)},${svgRouteCoordinate(offset.y)})")
        }
        // Containers are behind all routes and leaves. Coordinates stay absolute,
        // so nested scopes do not accumulate accidental translations.
        let groupComposites = defaultCss && plan.nodes.iterator().any({node => node.kind == StateLayoutKind.Composite})
        if (groupComposites) {
            document.start("g")
            document.attribute("class", "state-composites")
        }
        for (i in 0..plan.nodes.size) {
            if (plan.nodes[i].kind == StateLayoutKind.Composite) {
                appendNode(document, plan.nodes[i], i, plan, options, theme, diagnostics, seen,
                    sketches, compactText, paintScope)
            }
        }
        if (groupComposites) {
            document.end()
        }
        appendRegionDividers(document, plan, theme, omitEmpty: defaultCss, inheritPaint: defaultCss)
        let sharedEdges = compactText && !plan.edges.isEmpty()
        if (sharedEdges) {
            document.start("g")
            document.attribute("class", "state-transitions")
            document.attribute("fill", "none")
            document.attribute("stroke", theme.line)
            if (defaultCss) {
                document.attribute("stroke-linecap", "round")
            }
        }
        for (i in 0..plan.edges.size) {
            let edge = plan.edges[i]
            let route = plan.geometry.routes[i]
            document.start("g")
            if (!defaultCss) {
                document.attribute("id", edge.element.id)
            }
            document.attribute("class", "state-transition-group")
            if (defaultCss) {
                document.attribute("data-id", edge.source.id)
            }
            document.start("path")
            document.attribute("class", "state-transition")
            let stroke = edge.style.readProperty("stroke") ?? theme.line
            let dashes = edge.style.readProperty("stroke-dasharray")
            if (!sharedEdges) {
                document.attribute("fill", "none")
            }
            if (!sharedEdges || stroke != theme.line) {
                document.attribute("stroke", stroke)
            }
            appendSvgElementPaint(document, compactSvgPaintCss(edge.style, "none", scope: paintScope, leaf: true),
                compactText, existing: {name => match (name) {
                    case "fill" => Some("none")
                    case "stroke" => Some(stroke)
                    case "stroke-dasharray" => dashes
                    case _ => None<String>
                }}, parentColor: plan.rootStyle.readProperty("color"), inherited: {name =>
                    if (sharedEdges) { svgDefaultPaint(name) } else { None<String> }
                })
            document.attribute("d", if (ordinaryRoutes[i]) {
                paths[i].svg(routePairs: true)
            } else {
                svgCoordinates(paths[i].svg(), compactText)
            })
            appendSvgTransform(document, pathMatrices[i], compactText)
            if (let Some(dashes) <- dashes) {
                document.attribute("stroke-dasharray", dashes)
            }
            if (edge.source.pattern != Some("dashed") && inlineArrows[i].isNone() && !defaultCss) {
                document.attribute("marker-end",
                    mermaidSvgMarkerReference(
                        stateEdgeMarkerId(edge.source, i,
                            edge.style.properties.get("stroke").getOrDefault({=> theme.line}), theme, options,
                            useCompactMarker: routedPaths[i]), options, DiagramKind.State))
            }
            document.end()
            if (let Some(arrow) <- inlineArrows[i]) {
                document.start("path")
                document.attribute("class", "state-arrow")
                document.attribute("d", arrow)
                document.attribute("fill", edge.style.properties.get("stroke") ?? theme.line)
                document.attribute("stroke", "none")
                document.end()
            }
            if (let Some(center) <- route.labelCenter) {
                let label = edge.label
                if (label.height > 0.0 && label.width > 0.0) {
                    document.start("rect")
                    document.attribute("class", "state-edge-label-bg")
                    document.attribute("x", svgCoordinate(center.x - label.width / 2.0 - 4.0, compact: compactText))
                    document.attribute("y", svgCoordinate(center.y - label.height / 2.0, compact: compactText))
                    document.attribute("width", svgCoordinate(label.width + 8.0, compact: compactText))
                    document.attribute("height", svgCoordinate(label.height, compact: compactText))
                    document.attribute("rx", "3")
                    document.attribute("fill", theme.background)
                    if (sharedEdges) {
                        document.attribute("stroke", "none")
                    }
                    document.end()
                    appendLabel(document, label, center.x, center.y - label.height / 2.0, theme.foreground, diagnostics, seen,
                        compactText, inherited: edge.textParent, svgFont: plan.rootStyle)
                }
            }
            document.end()
        }
        if (sharedEdges) {
            document.end()
        }
        if (defaultCss) {
            document.start("g")
            document.attribute("class", "state-nodes")
            document.finishStart()
        }
        for (i in 0..plan.nodes.size) {
            let node = plan.nodes[i]
            if (node.kind != StateLayoutKind.Composite && node.kind != StateLayoutKind.Region && node.kind != StateLayoutKind
                .NoteGroup) {
                appendNode(document, node, i, plan, options, theme, diagnostics, seen, sketches,
                    compactText, paintScope, localCoordinates: defaultCss)
            }
        }
        if (defaultCss) {
            document.end()
        }
        if (titleBodyOffset.isSome()) {
            document.end()
        } else if (let Some(title) <- plan.title) {
            appendLabel(document, title, plan.titleOrigin.x, plan.titleOrigin.y, theme.foreground, diagnostics, seen,
                compactText, inherited: plan.rootStyle, svgFont: plan.rootStyle)
        }
        sketchMemo.commit(sketches)
        return MermaidRenderResult(svg.finish(), kind: DiagramKind.State,
            diagnostics: diagnostics.toArray(), supported: true)
    }

    private func appendLabel(out: XmlWriter, label: StateLayoutLabel, x: Float64, y: Float64, color: String,
        diagnostics: ArrayList<String>, seen: HashSet<String>, compactText: Bool,
        inherited!: ?MermaidComputedStyle = None<MermaidComputedStyle>,
        element!: ?MermaidStyleElement = None<MermaidStyleElement>,
        svgFont!: ?MermaidComputedStyle = None): Unit {
        let drawX = x - label.prepared.geometry.contentOffsetX
        let drawY = y - label.prepared.geometry.inkPadding
        let placed = MermaidLabelLayout.placeStyled(label.prepared, element.getOrDefault({=> label.element}), x: drawX,
            y: drawY, inherited: inherited.getOrDefault({=> label.style}))
        for (message in placed.diagnostics) {
            stateOutputMessage(diagnostics, seen, message)
        }
        MermaidSvgText.append(out, placed, x: drawX, y: drawY, color: color, compact: compactText,
            inheritedFont: svgFont)
    }

    private func appendNode(out: XmlWriter, node: StateLayoutNode, index: Int64,
        plan: StateLayoutPlan, options: MermaidRenderOptions, theme: ThemePaints, diagnostics: ArrayList<String>,
        seen: HashSet<String>, sketches: StateSketchRequest, compactText: Bool, paintScope: SvgPaintScope,
        localCoordinates!: Bool = false): Unit {
        let physical = plan.physical[index]
        let origin = plan.origins[index]
        let labelAnchor = physical.spec.labelAnchor
        let local = (localCoordinates || (compactText &&
            (node.kind == StateLayoutKind.Start || node.kind == StateLayoutKind.End))) &&
            !physical.spec.sketched && svgIdentityTransform(physical.spec.group) &&
            physical.spec.parts.iterator().all({part => svgIdentityTransform(part.matrix)})
        let shapeOrigin = if (local) { GraphPoint(-labelAnchor.x, -labelAnchor.y) } else { origin }
        let x = shapeOrigin.x
        let y = shapeOrigin.y
        let w = physical.spec.width
        let cx = x + labelAnchor.x
        let cy = y + labelAnchor.y
        out.start(node.groupElement.tag)
        if (!compactText) {
            out.attribute("id", node.groupElement.id)
        }
        out.attribute("class", String.join(node.groupElement.classes, delimiter: " "))
        if (!compactText) {
            out.attribute("data-state-key", "state-node-${index}")
        }
        if (node.kind != StateLayoutKind.Note) {
            if (let Some(author) <- node.source.sourceNode) {
                match (author.identityKind) {
                    case StateIdentityKind.Author =>
                        out.attribute("data-id", author.id)
                    case _ => ()
                }
            }
        }
        for (name in if (compactText) { ["href", "target", "rel"] } else { ["href", "target", "rel", "data-look"] }) {
            if (let Some(value) <- node.groupElement.attributes.get(name)) {
                out.attribute(name, value)
            }
        }
        appendSvgElementPaint(out, compactSvgPaintCss(physical.group, "none", scope: paintScope,
            inheritedFont: plan.rootStyle), compactText, parentColor: plan.rootStyle.readProperty("color"),
            inherited: svgDefaultPaint)
        let matrix = MermaidAffineTransform(e: x, f: y)
            .then(physical.spec.group)
            .then(MermaidAffineTransform(e: -x, f: -y))
        if (local) {
            out.attribute("transform", "translate(" + svgCoordinate(origin.x + labelAnchor.x) + "," +
                svgCoordinate(origin.y + labelAnchor.y) + ")")
        } else {
            appendSvgTransform(out, matrix, compactText)
        }
        if (let Some(click) <- node.link) {
            let tooltip = mermaidDecodeEntities(click.tooltip)
            if (!tooltip.isEmpty()) {
                out.start("title")
                out.text(tooltip)
                out.end()
            }
        }
        let stroke = physical.shape.properties.get("stroke").getOrDefault({=> theme.border})
        stateAppendShape(out, physical, shapeOrigin, theme, paintScope, compactText, rough: if (physical.spec.sketched) {
            sketches.parts(index, physical.spec)
        } else {
            None<Array<MermaidRoughDrawable>>
        })
        match (node.kind) {
            case StateLayoutKind.Note => appendLabel(out, node.label, cx, cy - node.label.height / 2.0, theme.muted,
                diagnostics, seen, compactText, inherited: physical.group, element: physical.textElements[0],
                svgFont: physical.group)
            case StateLayoutKind.Composite =>
                if (node.titleHeight > 0.0) {
                    appendRule(out, x, y + node.titleHeight, x + w, y + node.titleHeight, stroke)
                    appendLabel(out, node.label, cx, y + (node.titleHeight - node.label.height) / 2.0 + node.titleShift,
                        theme.foreground, diagnostics, seen, compactText, inherited: physical.titleParent ?? physical.group,
                        element: physical.textElements[0], svgFont: physical.group)
                }
            case StateLayoutKind.Described =>
                appendLabel(out, node.label, cx, y + node.padY, theme.foreground, diagnostics, seen, compactText,
                    inherited: physical.group, element: physical.textElements[0], svgFont: physical.group)
                var at = y + node.padY + max(node.label.height, node.minimumRowHeight) + node.descriptionGap
                appendRule(out, x, at - node.descriptionGap / 2.0, x + w, at - node.descriptionGap / 2.0, stroke)
                var memberIndex: Int64 = 1
                for (line in node.descriptions) {
                    appendLabel(out, line, cx, at, theme.foreground, diagnostics, seen, compactText, inherited: physical.group,
                        element: physical.textElements[memberIndex], svgFont: physical.group)
                    memberIndex++
                    at += max(line.height, node.minimumRowHeight)
                }
            case StateLayoutKind.Start | StateLayoutKind.End | StateLayoutKind.Choice | StateLayoutKind.Fork
                | StateLayoutKind.Join => ()
            case _ => appendLabel(out, node.label, cx, cy - node.label.height / 2.0, theme.foreground, diagnostics, seen,
                compactText, inherited: physical.group, element: physical.textElements[0], svgFont: physical.group)
        }
        out.end()
    }

    private func appendRule(out: XmlWriter, x1: Float64, y1: Float64, x2: Float64, y2: Float64, color: String): Unit {
        out.start("path")
        out.attribute("class", "state-compartment-divider")
        out.attribute("d", "M${svgRouteCoordinate(x1)} ${svgRouteCoordinate(y1)}L${svgRouteCoordinate(x2)} ${svgRouteCoordinate(y2)}")
        out.attribute("fill", "none")
        out.attribute("stroke", color)
        out.end()
    }

    private func appendRegionDividers(out: XmlWriter, plan: StateLayoutPlan, theme: ThemePaints,
        omitEmpty!: Bool, inheritPaint!: Bool): Unit {
        var group = !omitEmpty
        if (group) {
            startRegionDividers(out, theme, inheritPaint)
        }
        for (parent in -1..plan.nodes.size) {
            let regions = ArrayList<Int64>()
            for (i in 0..plan.nodes.size) {
                if (plan.nodes[i].kind == StateLayoutKind.Region && (plan.nodes[i].parent ?? -1) == parent) {
                    regions.add(i)
                }
            }
            if (regions.size < 2) {
                continue
            }
            if (!group) {
                startRegionDividers(out, theme, inheritPaint)
                group = true
            }
            let bounds = if (parent < 0) {
                plan.geometry.bounds
            } else {
                plan.geometry.nodes[parent]
            }
            let contentTop = bounds.y + if (parent < 0) {
                0.0
            } else {
                plan.nodes[parent].titleHeight
            }
            var drawn = false
            for (horizontal in [true, false]) {
                if (drawn) {
                    break
                }
                let indices = regions.toArray()
                sort(
                    indices,
                    lessThan: {
                        a, b =>
                            let first = plan.geometry.nodes[a];
                            let second = plan.geometry.nodes[b]
                            if (horizontal) {
                                first.x < second.x
                            } else {
                                first.y < second.y
                            }
                    }
                )
                var separate = true
                for (j in 1..indices.size) {
                    let a = plan.geometry.nodes[indices[j - 1]];
                    let b = plan.geometry.nodes[indices[j]]
                    if (if (horizontal) {
                        a.x + a.width > b.x + 0.5
                    } else {
                        a.y + a.height > b.y + 0.5
                    }) {
                        separate = false
                    }
                }
                if (!separate) {
                    continue
                }
                for (j in 1..indices.size) {
                    let a = plan.geometry.nodes[indices[j - 1]];
                    let b = plan.geometry.nodes[indices[j]]
                    let at = if (horizontal) {
                        (a.x + a.width + b.x) / 2.0
                    } else {
                        (a.y + a.height + b.y) / 2.0
                    }
                    out.start("path")
                    out.attribute("class", "state-region-divider")
                    if (!inheritPaint) {
                        out.attribute("fill", "none")
                        out.attribute("stroke-dasharray", "4 4")
                        out.attribute("stroke", theme.border)
                    }
                    out.attribute("d", if (horizontal) {
                        "M${svgRouteCoordinate(at)},${svgRouteCoordinate(contentTop)}V${svgRouteCoordinate(bounds.y + bounds.height)}"
                    } else {
                        "M${svgRouteCoordinate(bounds.x)},${svgRouteCoordinate(at)}H${svgRouteCoordinate(bounds.x + bounds.width)}"
                    })
                    out.end()
                }
                drawn = true
            }
            if (!drawn) {
                for (index in regions) {
                    let b = plan.geometry.nodes[index]
                    out.start("rect")
                    out.attribute("class", "state-region-divider")
                    out.attribute("x", svgRouteCoordinate(b.x))
                    out.attribute("y", svgRouteCoordinate(b.y))
                    out.attribute("width", svgRouteCoordinate(b.width))
                    out.attribute("height", svgRouteCoordinate(b.height))
                    out.attribute("rx", "10")
                    if (!inheritPaint) {
                        out.attribute("fill", "none")
                        out.attribute("stroke-dasharray", "4 4")
                        out.attribute("stroke", theme.border)
                    }
                    out.end()
                }
            }
        }
        if (group) {
            out.end()
        }
    }

    private func startRegionDividers(out: XmlWriter, theme: ThemePaints, inheritPaint: Bool): Unit {
        out.start("g")
        out.attribute("class", "state-region-dividers")
        if (inheritPaint) {
            out.attribute("stroke-dasharray", "4 4")
            out.attribute("fill", "none")
            out.attribute("stroke", theme.border)
        }
        out.finishStart()
    }
}

private func stateNeoSynchronizationEdge(plan: StateLayoutPlan, index: Int64): Bool {
    let edge = plan.edges[index]
    if (edge.source.look != "neo" || edge.source.pattern == Some("dashed") ||
        !plan.geometry.routes[index].hops.isEmpty()) {
        return false
    }
    let source = plan.nodes[edge.graph.source]
    let target = plan.nodes[edge.graph.target]
    return source.parent == target.parent && (source.kind == StateLayoutKind.Fork || source.kind == StateLayoutKind.Join ||
        target.kind == StateLayoutKind.Fork || target.kind == StateLayoutKind.Join)
}

private func stateOutputMessage(out: ArrayList<String>, seen: HashSet<String>, message: String): Unit {
    if (!seen.contains(message)) {
        seen.add(message);
        out.add(message)
    }
}
