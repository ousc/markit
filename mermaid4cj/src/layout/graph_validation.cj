package mermaid4cj.layout

import std.collection.ArrayList
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceSpan}

internal func graphFinite(value: Float64): Bool {
    return !value.isNaN() && !value.isInf()
}

internal func graphDiagnostic(code: String, message: String, error!: Bool = true): MermaidDiagnostic {
    let severity = if (error) {
        MermaidDiagnosticSeverity.Error
    } else {
        MermaidDiagnosticSeverity.Warning
    }
    return MermaidDiagnostic(code, message, MermaidSourceSpan(0, 0), severity)
}

internal func graphValidPort(port: GraphPort): Bool {
    return graphFinite(port.offset) && port.offset >= 0.0 && port.offset <= 1.0
}

// This validator runs before any adjacency/index access. The family adapter maps
// index-bearing messages to its original source span; the geometry core has no source AST.
public func validateGraphLayout(
    nodes: Array<GraphNode>,
    edges: Array<GraphEdge>,
    options!: GraphLayoutOptions = GraphLayoutOptions()
): Array<MermaidDiagnostic> {
    let diagnostics = ArrayList<MermaidDiagnostic>()
    for (i in 0..nodes.size) {
        let node = nodes[i]
        if (!graphFinite(node.width) || !graphFinite(node.height) || node.width < 0.0 || node.height < 0.0 || (!node
            .container && (node.width == 0.0 || node.height == 0.0))) {
            diagnostics.add(
                graphDiagnostic("graph-node-size",
                    "Node ${i} needs finite positive leaf dimensions (containers may have zero intrinsic size)."))
        }
        if (!graphFinite(node.padding) || !graphFinite(node.headerWidth) || !graphFinite(node.headerHeight) ||
            node.padding < 0.0 || node.headerWidth < 0.0 || node.headerHeight < 0.0) {
            diagnostics.add(
                graphDiagnostic("graph-container-size", "Node ${i} has invalid padding or header dimensions."))
        }
        if (let Some(span) <- node.sideSpan) {
            if (!graphFinite(span) || span < 0.0) {
                diagnostics.add(
                    graphDiagnostic("graph-node-side-span", "Node ${i} sideSpan must be finite and nonnegative."))
            }
        }
        if (let Some(position) <- node.initialPosition) {
            if (!graphFinite(position.x) || !graphFinite(position.y)) {
                diagnostics.add(
                    graphDiagnostic("graph-initial-position", "Node ${i} has a non-finite initial position."))
            }
        }
        if (let Some(parent) <- node.parent) {
            if (parent < 0 || parent >= nodes.size || parent == i) {
                diagnostics.add(graphDiagnostic("graph-parent-index", "Node ${i} has invalid parent index ${parent}."))
            } else if (!nodes[parent].container) {
                diagnostics.add(
                    graphDiagnostic("graph-parent-container", "Node ${i} parent ${parent} must be a container."))
            }
        }
        match (node.outline) {
            case GraphOutline.Polygon(points) =>
                if (points.size < 3) {
                    diagnostics.add(
                        graphDiagnostic("graph-outline", "Node ${i} polygon needs at least three unit-box vertices."))
                }
                for (point in points) {
                    if (!graphFinite(point.x) || !graphFinite(point.y) || point.x < 0.0 || point.x > 1.0 || point.y < 0.0 ||
                        point.y > 1.0) {
                        diagnostics.add(
                            graphDiagnostic("graph-outline",
                                "Node ${i} polygon vertices must be finite unit-box coordinates."))
                        break
                    }
                }
                if (points.size >= 3) {
                    var area = 0.0
                    for (j in 0..points.size) {
                        let a = points[j]
                        let b = points[if (j + 1 < points.size) {
                                j + 1
                            } else {
                                0
                            }]
                        area += a.x * b.y - a.y * b.x
                    }
                    if (graphFinite(area) && area == 0.0) {
                        diagnostics.add(graphDiagnostic("graph-outline", "Node ${i} polygon has zero signed area."))
                    }
                }
            case _ => ()
        }
    }
    for (i in 0..edges.size) {
        let edge = edges[i]
        if (edge.source < 0 || edge.source >= nodes.size || edge.target < 0 || edge.target >= nodes.size) {
            diagnostics.add(
                graphDiagnostic("graph-edge-index", "Edge ${i} has invalid endpoints ${edge.source} -> ${edge.target}."))
        }
        if (edge.minRankLength < 1 || (nodes.size > 0 && edge.minRankLength > (4503599627370495 - nodes.size) / nodes
            .size)) {
            diagnostics.add(
                graphDiagnostic("graph-edge-rank",
                    "Edge ${i} minRankLength must be positive and its longest path must retain exact Float64 half-rank positions."))
        }
        if (!graphFinite(edge.labelWidth) || !graphFinite(edge.labelHeight) || edge.labelWidth < 0.0 ||
            edge.labelHeight < 0.0 || !graphFinite(edge.sourceLabelWidth) || !graphFinite(edge.sourceLabelHeight) ||
            edge.sourceLabelWidth < 0.0 || edge.sourceLabelHeight < 0.0 || !graphFinite(edge.targetLabelWidth) ||
            !graphFinite(edge.targetLabelHeight) || edge.targetLabelWidth < 0.0 || edge.targetLabelHeight < 0.0 ||
            !graphFinite(edge.labelSpacing) || edge.labelSpacing < 0.0) {
            diagnostics.add(
                graphDiagnostic("graph-edge-label", "Edge ${i} has invalid measured label dimensions or spacing."))
        }
        if (!graphFinite(edge.targetClearance) || edge.targetClearance < 0.0) {
            diagnostics.add(
                graphDiagnostic("graph-edge-target-clearance",
                    "Edge ${i} targetClearance must be finite and nonnegative."))
        }
        if (!graphValidPort(edge.sourcePort) || !graphValidPort(edge.targetPort)) {
            diagnostics.add(
                graphDiagnostic("graph-edge-port", "Edge ${i} port offset must be finite and between zero and one."))
        }
    }
    if (!graphFinite(options.nodeSpacing) || !graphFinite(options.rankSpacing) || !graphFinite(options.edgeSpacing) ||
        !graphFinite(options.padding) || options.nodeSpacing < 0.0 || options.rankSpacing < 0.0 ||
        options.edgeSpacing <= 0.0 || options.padding < 0.0) {
        diagnostics.add(
            graphDiagnostic("graph-spacing",
                "Layout spacing/padding must be finite and nonnegative; edgeSpacing must be positive."))
    }
    if (options.layeringLayerBound < 1) {
        diagnostics.add(graphDiagnostic("graph-layer-bound", "layeringLayerBound must be positive."))
    }
    if (let Some(width) <- options.availableWidth) {
        if (!graphFinite(width) || width <= 0.0) {
            diagnostics.add(graphDiagnostic("graph-width", "availableWidth must be finite and positive."))
        }
    }
    // All distance/cross-product operations need a representable squared span.
    // Diagnose numeric impossibility before iterative placement or indexing.
    var measure = graphAbs(options.nodeSpacing) + graphAbs(options.rankSpacing) + graphAbs(options.edgeSpacing) +
        graphAbs(options.padding)
    if (!graphFinite(options.compoundPortSpacing) || options.compoundPortSpacing < 0.0) {
        diagnostics.add(graphDiagnostic("graph-invalid-spacing", "Compound port spacing must be finite and nonnegative."))
    }
    measure += graphAbs(options.compoundPortSpacing) * Float64(nodes.size)
    var longest: Int64 = 1
    for (node in nodes) {
        measure += graphAbs(node.width) + graphAbs(node.height) + graphAbs(node.padding) * 2.0 + graphAbs(
            node.headerWidth) + graphAbs(node.headerHeight)
        if (let Some(position) <- node.initialPosition) {
            measure += graphAbs(position.x) + graphAbs(position.y)
        }
    }
    for (edge in edges) {
        measure += graphAbs(edge.labelWidth) + graphAbs(edge.labelHeight) + graphAbs(edge.sourceLabelWidth) + graphAbs(
            edge.sourceLabelHeight) + graphAbs(edge.targetLabelWidth) + graphAbs(edge.targetLabelHeight) + graphAbs(
            edge.labelSpacing) + graphAbs(edge.targetClearance)
        if (edge.minRankLength > longest) {
            longest = edge.minRankLength
        }
    }
    let span = measure * Float64(nodes.size + edges.size + 1) * Float64(longest)
    if (!graphFinite(span) || !graphFinite(span * span)) {
        diagnostics.add(
            graphDiagnostic("graph-numeric-range",
                "Measured graph span exceeds representable Float64 squared-distance range."))
    }
    graphValidateChoice(options.ranker, ["network-simplex", "tight-tree", "longest-path"], "ranker", diagnostics)
    graphValidateChoice(options.preset, ["default", "legacy", "modelOrder", "depthFirst"], "preset", diagnostics)
    graphValidateChoice(options.considerModelOrder, ["NONE", "NODES_AND_EDGES", "PREFER_EDGES", "PREFER_NODES"],
        "model-order", diagnostics)
    graphValidateChoice(options.lineHops, ["disabled", "arc", "gap"], "line-hops", diagnostics)
    if (let Some(value) <- options.nodePlacementStrategy) {
        graphValidateChoice(value, ["SIMPLE", "NETWORK_SIMPLEX", "LINEAR_SEGMENTS", "BRANDES_KOEPF"], "placement",
            diagnostics)
    }
    if (let Some(value) <- options.containerPlacementStrategy) {
        graphValidateChoice(value, ["SIMPLE", "NETWORK_SIMPLEX", "LINEAR_SEGMENTS", "BRANDES_KOEPF"],
            "container-placement", diagnostics)
    }
    if (let Some(value) <- options.nodePlacementAlignment) {
        graphValidateChoice(value, ["LEFTUP", "LEFTDOWN", "RIGHTUP", "RIGHTDOWN", "BALANCED", "NONE"], "alignment",
            diagnostics)
    }
    if (let Some(value) <- options.layeringStrategy) {
        graphValidateChoice(value,
            ["NETWORK_SIMPLEX", "LONGEST_PATH", "LONGEST_PATH_SOURCE", "COFFMAN_GRAHAM", "MIN_WIDTH", "STRETCH_WIDTH",
                "INTERACTIVE"], "layering", diagnostics)
    }
    if (let Some(value) <- options.cycleBreakingStrategy) {
        graphValidateChoice(value, ["GREEDY", "DEPTH_FIRST", "MODEL_ORDER", "GREEDY_MODEL_ORDER", "INTERACTIVE"],
            "cycle-breaking", diagnostics)
    }
    if (!diagnostics.isEmpty()) {
        return diagnostics.toArray()
    }
    // Iterative parent coloring: no recursive walk even for very deep compounds.
    let colors = Array<Int64>(nodes.size, repeat: 0)
    for (start in 0..nodes.size) {
        if (colors[start] != 0) {
            continue
        }
        let path = ArrayList<Int64>()
        var current = start
        while (current >= 0 && colors[current] == 0) {
            colors[current] = 1
            path.add(current)
            current = nodes[current].parent ?? -1
        }
        if (current >= 0 && colors[current] == 1) {
            diagnostics.add(graphDiagnostic("graph-parent-cycle", "Parent cycle includes node ${current}."))
        }
        for (index in path) {
            colors[index] = 2
        }
    }
    return diagnostics.toArray()
}

internal func graphValidateChoice(value: String, allowed: Array<String>, name: String,
    diagnostics: ArrayList<MermaidDiagnostic>): Unit {
    for (candidate in allowed) {
        if (value == candidate) {
            return
        }
    }
    diagnostics.add(graphDiagnostic("graph-${name}", "Unsupported ${name} value '${value}'."))
}
