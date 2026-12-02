package mermaid4cj.layout

import std.collection.ArrayList
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity}

internal func graphHasErrors(diagnostics: Array<MermaidDiagnostic>): Bool {
    for (diagnostic in diagnostics) {
        match (diagnostic.severity) {
            case MermaidDiagnosticSeverity.Error => return true
            case _ => ()
        }
    }
    return false
}

internal func graphSwimlaneScope(state: GraphIndexedState, scope: Int64): Unit {
    let graph = GraphLocalGraph(state, scope)
    let boxes = Array<GraphNodeBox>(graph.global.size, {i => graphAllocation(state, graph.global[i])})
    let points = Array<GraphPoint>(graph.global.size, {_ => GraphPoint(0.0, 0.0)})
    var cross = 0.0
    let horizontal = graphHorizontal(state.directions[scope])
    for (i in 0..graph.global.size) {
        points[i] = if (horizontal) {
            GraphPoint(0.0, cross)
        } else {
            GraphPoint(cross, 0.0)
        }
        cross += (if (horizontal) {
            boxes[i].height
        } else {
            boxes[i].width
        }) + state.options.nodeSpacing
    }
    graphStoreScope(state, scope, graph.global, points, boxes)
}

internal func graphRunLayout(nodes: Array<GraphNode>, edges: Array<GraphEdge>, options: GraphLayoutOptions,
    direction: GraphDirection, widthTarget: ?Float64, warnings: Array<MermaidDiagnostic>,
    reservations!: Array<GraphPoint> = [], selfLoopsAlreadyMeasured!: Bool = false): GraphLayoutResult {
    let diagnostics = ArrayList<MermaidDiagnostic>()
    for (warning in warnings) {
        diagnostics.add(warning)
    }
    let state = GraphIndexedState(nodes, edges, options, diagnostics, rootDirection: Some(direction),
        selfLoopsAlreadyMeasured: selfLoopsAlreadyMeasured)
    let budgets = Array<?Float64>(nodes.size + 1, {_ => None})
    budgets[state.root] = widthTarget
    for (scope in state.scopes) {
        if (scope != state.root) {
            if (let Some(parentBudget) <- budgets[state.parents[scope]]) {
                let parent = state.parents[scope]
                let pad = if (parent == state.root) {
                    options.padding
                } else {
                    nodes[parent].padding
                }
                budgets[scope] = Some(graphMax(1.0, parentBudget - 2.0 * pad))
            }
        }
    }
    var scopeAt = state.scopes.size
    while (scopeAt > 0) {
        scopeAt--
        let scope = state.scopes[scopeAt]
        let algorithm = state.algorithms[scope]
        match (algorithm) {
            case "elk.box" => graphPackedScope(state, scope, budgets[scope], false)
            case "elk.rectpacking" => graphPackedScope(state, scope, budgets[scope], true)
            case "elk.force" | "elk.stress" | "elk.sporeOverlap" | "cose-bilkent" => graphForceScope(state, scope,
                budgets[scope], algorithm)
            case "elk.mrtree" | "tidy-tree" => graphTreeScope(state, scope)
            case "swimlane" => graphSwimlaneScope(state, scope)
            case _ => graphLayeredScope(state, scope, budgets[scope])
        }
        var finite = graphFinite(state.widths[scope]) && graphFinite(state.heights[scope])
        for (j in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
            let node = state.children[j]
            finite = finite && graphFinite(state.xs[node]) && graphFinite(state.ys[node])
        }
        if (!finite) {
            diagnostics.add(
                graphDiagnostic("graph-numeric-layout",
                    "Scope ${scope} could not be represented with finite Float64 coordinates."))
            return GraphLayoutResult([], [], GraphNodeBox(0.0, 0.0, 0.0, 0.0), diagnostics: diagnostics.toArray(),
                effectiveDirection: direction, effectiveLayout: state.algorithms[state.root])
        }
        graphRouteScope(state, scope)
        // Caller-owned numeric cross envelopes are resolved only after this
        // compound's actual children have their one07 layout. Its real body
        // stays centered; no ordinary semantic or synthetic author node exists.
        if (scope < reservations.size) {
            let room = reservations[scope]
            if (room.x > 0.0 || room.y > 0.0) {
                for (at in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
                    let child = state.children[at]
                    state.xs[child] += room.x
                    state.ys[child] += room.y
                }
                for (edge in state.scopeEdges[scope]) {
                    state.localRoutes[edge] = graphTranslateRoute(state.localRoutes[edge], room.x, room.y)
                }
                state.widths[scope] += 2.0 * room.x
                state.heights[scope] += 2.0 * room.y
                if (!graphFinite(state.widths[scope]) || !graphFinite(state.heights[scope])) {
                    diagnostics.add(
                        graphDiagnostic("graph-numeric-layout",
                            "Reserved compound envelope exceeds finite layout coordinates."))
                    return GraphLayoutResult([], [], GraphNodeBox(0.0, 0.0, 0.0, 0.0),
                        diagnostics: diagnostics.toArray(), effectiveDirection: direction,
                        effectiveLayout: state.algorithms[state.root])
                }
            }
        }
    }
    let boxes = graphScopeBoxes(state, state.root)
    let globalRoutes = Array<GraphRoute>(
        edges.size,
        {
            i =>
                let scope = state.edgeScopes[i]
                let origin = if (scope == state.root) {
                    GraphPoint(0.0, 0.0)
                } else {
                    GraphPoint(boxes[scope].x, boxes[scope].y)
                }
                graphTranslateRoute(state.localRoutes[i], origin.x, origin.y)
        }
    )
    let routes = graphAddHops(state, globalRoutes)
    var feedbackCount: Int64 = 0
    for (route in routes) {
        if (route.feedback) {
            feedbackCount++
        }
    }
    // Account for hop bulges in geometric output bounds. Curve/marker/stroke
    // paint bounds are expanded by the consumer after interpolation and styling.
    var right = state.widths[state.root]
    var bottom = state.heights[state.root]
    for (route in routes) {
        for (hop in route.hops) {
            right = graphMax(right, hop.center.x + hop.radius)
            bottom = graphMax(bottom, hop.center.y + hop.radius)
        }
    }
    let statistics = GraphLayoutStatistics(nodes.size, edges.size, state.outEdges.size + state.inEdges.size,
        state.scopes.size, feedbackCount, state.obstacleQueries, 8 * state.ranks.size,
        // Numeric buffer lower bound; dynamic ArrayList/object overhead is
        // measured separately by the evidence driver, not claimed as exact RSS.
        workingIndexBytesLowerBound: 8 * (nodes.size * 18 + edges.size * 7 + state.virtualSlots * 7 + 7))
    return GraphLayoutResult(boxes, routes, GraphNodeBox(0.0, 0.0, right, bottom), diagnostics: diagnostics.toArray(),
        ranks: state.ranks, effectiveDirection: direction, effectiveLayout: state.algorithms[state.root],
        statistics: statistics)
}

// Per-call, measured, indexed geometry. No cache, string-ID table, source AST or
// family semantic ownership is retained by this core.
public func layoutGraph(nodes: Array<GraphNode>, edges: Array<GraphEdge>,
    options!: GraphLayoutOptions = GraphLayoutOptions()): GraphLayoutResult {
    return graphLayoutReserved(nodes, edges, options, [])
}

// Module-only numeric adapter. The public graph API and all ordinary callers
// retain their exact original path; no source/style/callback is retained here.
internal func graphLayoutReserved(nodes: Array<GraphNode>, edges: Array<GraphEdge>, options: GraphLayoutOptions,
    reservations: Array<GraphPoint>, compactToWidth!: Bool = true,
    turnedNodes!: ?Array<GraphNode> = None, selfLoopsAlreadyMeasured!: Bool = false): GraphLayoutResult {
    let validation = validateGraphLayout(nodes, edges, options: options)
    for (room in reservations) {
        if (!graphFinite(room.x) || !graphFinite(room.y) || room.x < 0.0 || room.y < 0.0) {
            return GraphLayoutResult([], [], GraphNodeBox(0.0, 0.0, 0.0, 0.0),
                diagnostics: [graphDiagnostic("graph-node-envelope",
                    "Numeric compound reservation must be finite and nonnegative.")],
                effectiveDirection: options.direction)
        }
    }
    if (graphHasErrors(validation)) {
        return GraphLayoutResult([], [], GraphNodeBox(0.0, 0.0, 0.0, 0.0), diagnostics: validation,
            effectiveDirection: options.direction)
    }
    var result = graphRunLayout(nodes, edges, options, options.direction, None, validation,
        reservations: reservations, selfLoopsAlreadyMeasured: selfLoopsAlreadyMeasured)
    if (graphHasErrors(result.diagnostics)) {
        return result
    }
    if (let Some(width) <- options.availableWidth) {
        if (result.bounds.width > width) {
            let budget = if (compactToWidth) { Some(width) } else { None<Float64> }
            if (compactToWidth) {
                let compact = graphRunLayout(nodes, edges, options, options.direction, budget, validation,
                    reservations: reservations, selfLoopsAlreadyMeasured: selfLoopsAlreadyMeasured)
                if (!graphHasErrors(compact.diagnostics) && compact.bounds.width < result.bounds.width) {
                    result = compact
                }
            }
            if (width < 640.0 && options.allowDirectionAdaptation && graphHorizontal(options.direction)) {
                let turned = graphRunLayout(turnedNodes ?? nodes, edges, options, GraphDirection.TB, budget, validation,
                    reservations: reservations, selfLoopsAlreadyMeasured: selfLoopsAlreadyMeasured)
                if (!graphHasErrors(turned.diagnostics) && turned.bounds.width < result.bounds.width) {
                    result = turned
                }
            }
            if (result.bounds.width > width) {
                let diagnostics = ArrayList<MermaidDiagnostic>()
                for (diagnostic in result.diagnostics) {
                    diagnostics.add(diagnostic)
                }
                diagnostics.add(
                    graphDiagnostic("graph-width-overflow",
                        "Complete measured geometry needs ${result.bounds.width}px; available width is ${width}px. No nodes, edges or labels were clipped or resized.",
                        error: false))
                result = GraphLayoutResult(result.nodes, result.routes, result.bounds,
                    diagnostics: diagnostics.toArray(), ranks: result.ranks,
                    effectiveDirection: result.effectiveDirection, effectiveLayout: result.effectiveLayout,
                    statistics: result.statistics)
            }
        }
    }
    return result
}
