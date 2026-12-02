package mermaid4cj.svg

import std.collection.HashMap
import std.math.abs
import mermaid4cj.core.{FlowchartDiagram, FlowEdgeStyle, FlowEdgeMarker}
import mermaid4cj.layout.{FlowchartLayoutResult, GraphPoint, LayoutEdge}

internal class FlowchartStroke {
    FlowchartStroke(let path: MermaidCurvePath, let startTip: GraphPoint, let startToward: GraphPoint,
        let endTip: GraphPoint, let endToward: GraphPoint) {}
}

// Ends on the same painted side keep enough straight run for the largest head.
internal func flowchartMarkerReach(diagram: FlowchartDiagram, layout: FlowchartLayoutResult): HashMap<String, Array<Float64>> {
    let reach = HashMap<String, Array<Float64>>()
    for (i in 0..layout.edges.size) {
        let edge = layout.edges[i]
        if (edge.source == edge.target || edge.points.size < 2) { continue }
        let model = diagram.edges[if (edge.sourceIndex >= 0) { edge.sourceIndex } else { i }]
        if (let FlowEdgeStyle.Invisible <- model.style) { continue }
        flowchartAddReach(reach, edge.source, edge.startSide, model.markerStart)
        flowchartAddReach(reach, edge.target, edge.endSide, model.markerEnd)
    }
    return reach
}

private func flowchartAddReach(reach: HashMap<String, Array<Float64>>, node: String, side: Int64,
    marker: FlowEdgeMarker): Unit {
    if (side < 0) { return }
    let length = match (marker) {
        case FlowEdgeMarker.Point => 7.0
        case FlowEdgeMarker.Circle => 8.0
        case FlowEdgeMarker.Cross => 4.0
        case _ => 0.0
    }
    if (length == 0.0) { return }
    let sides = reach.get(node) ?? Array<Float64>(4, repeat: 0.0)
    sides[side] = max(sides[side], length + 6.0)
    reach[node] = sides
}

internal func flowchartRoutedEdge(edge: LayoutEdge, curve: String, horizontal: Bool,
    startMarker: String, endMarker: String, reach: HashMap<String, Array<Float64>>): FlowchartStroke {
    let start = GraphPoint(edge.x1, edge.y1)
    let end = GraphPoint(edge.x2, edge.y2)
    let flowHorizontal = edge.sideways ?? horizontal
    let startTrim = svgEndpointTrim(startMarker)
    let endTrim = svgEndpointTrim(endMarker)
    if (edge.loopControls.size == 2) {
        let controls = edge.loopControls
        let first = GraphPoint(controls[0].x, controls[0].y)
        let last = GraphPoint(controls[1].x, controls[1].y)
        let line = MermaidCurvePath()
        line.move(if (flowHorizontal) { GraphPoint(start.x, start.y + startTrim) }
            else { GraphPoint(start.x + startTrim, start.y) })
        line.cubic(first, last, svgTrimEndpoint(end, last, endTrim))
        let outward = if (flowHorizontal) { GraphPoint(start.x, start.y + 1.0) } else { GraphPoint(start.x + 1.0, start.y) }
        return FlowchartStroke(line, start, outward, end, last)
    }
    let points = if (edge.points.isEmpty()) { [start, end] } else {
        Array<GraphPoint>(edge.points.size, {i => GraphPoint(edge.points[i].x, edge.points[i].y)})
    }
    let shared = curve == "basis" || curve == "linear" || curve == "step" || curve == "stepBefore" || curve == "stepAfter"
    let from = flowchartEndpointNeighbor(points, start, true, curve, flowHorizontal, shared)
    let to = flowchartEndpointNeighbor(points, end, false, curve, flowHorizontal, shared)
    let path = if (shared) {
        let startReach = if (edge.startSide >= 0) { reach.get(edge.source).map({sides => sides[edge.startSide]}) ?? 0.0 } else { 0.0 }
        let endReach = if (edge.endSide >= 0) { reach.get(edge.target).map({sides => sides[edge.endSide]}) ?? 0.0 } else { 0.0 }
        smoothEdgeRoute(points, flowHorizontal, startTrim: startTrim, endTrim: endTrim, startReach: startReach,
            endReach: endReach, curve: curve)
    } else {
        points[0] = svgTrimEndpoint(start, from, startTrim)
        points[points.size - 1] = svgTrimEndpoint(end, to, endTrim)
        mermaidCurvePath(points, curve)
    }
    return FlowchartStroke(path, start, from, end, to)
}

private func flowchartEndpointNeighbor(points: Array<GraphPoint>, tip: GraphPoint, first: Bool, curve: String,
    horizontal: Bool, shared: Bool): GraphPoint {
    for (i in 1..points.size) {
        let neighbor = points[if (first) { i } else { points.size - i - 1 }]
        let dx = neighbor.x - tip.x
        let dy = neighbor.y - tip.y
        if (abs(dx) < 0.01 && abs(dy) < 0.01) { continue }
        if (!shared || curve == "linear" || abs(dx) < 0.01 || abs(dy) < 0.01) { return neighbor }
        let transverse = (curve == "stepBefore" && first) || (curve == "stepAfter" && !first)
        return if (horizontal != transverse) { GraphPoint(neighbor.x, tip.y) } else { GraphPoint(tip.x, neighbor.y) }
    }
    return tip
}
