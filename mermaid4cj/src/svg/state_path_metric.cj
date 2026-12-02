package mermaid4cj.svg

import std.collection.ArrayList
import std.math.{abs, sqrt, asin, floor}
import mermaid4cj.layout.GraphPoint

private func stateMetricDistance(a: GraphPoint, b: GraphPoint): Float64 {
    let dx = abs(a.x - b.x);
    let dy = abs(a.y - b.y);
    let scale = max(dx, dy)
    if (scale == 0.0) {
        return 0.0
    }
    return scale * sqrt((dx / scale) * (dx / scale) + (dy / scale) * (dy / scale))
}

private func stateMetricMid(a: GraphPoint, b: GraphPoint): GraphPoint {
    return GraphPoint(a.x / 2.0 + b.x / 2.0, a.y / 2.0 + b.y / 2.0)
}

private func stateMetricCubic(a: GraphPoint, b: GraphPoint, c: GraphPoint, d: GraphPoint): Float64 {
    let stack = ArrayList<(GraphPoint, GraphPoint, GraphPoint, GraphPoint, Float64)>()
    let polygon = stateMetricDistance(a, b) + stateMetricDistance(b, c) + stateMetricDistance(c, d)
    stack.add((a, b, c, d, 0.000001 + polygon * 0.0000000001))
    var length = 0.0
    while (!stack.isEmpty()) {
        let part = stack.remove(at: stack.size - 1)
        let ab = stateMetricMid(part[0], part[1]);
        let bc = stateMetricMid(part[1], part[2]);
        let cd = stateMetricMid(part[2], part[3])
        let abc = stateMetricMid(ab, bc);
        let bcd = stateMetricMid(bc, cd);
        let middle = stateMetricMid(abc, bcd)
        let chord = stateMetricDistance(part[0], part[3])
        let upper = stateMetricDistance(part[0], part[1]) + stateMetricDistance(part[1], part[2]) + stateMetricDistance(
            part[2], part[3])
        if (upper.isNaN() || upper.isInf()) {
            throw IllegalArgumentException("state.path.numeric: Nonfinite path metric")
        }
        let leftStalled = ab.x == part[1].x && ab.y == part[1].y && abc.x == part[2].x && abc.y == part[2].y &&
            middle.x == part[3].x && middle.y == part[3].y
        let rightStalled = middle.x == part[0].x && middle.y == part[0].y && bcd.x == part[1].x && bcd.y == part[1].y &&
            cd.x == part[2].x && cd.y == part[2].y
        if (upper - chord <= part[4] || leftStalled || rightStalled) {
            length += upper / 2.0 + chord / 2.0
        } else {
            stack.add((middle, bcd, cd, part[3], part[4] / 2.0));
            stack.add((part[0], ab, abc, middle, part[4] / 2.0))
        }
    }
    return length
}

// State Neo dashed note edges need the fixed renderer's complete 2px dash/gap
// pairs. Consume only existing numeric commands; no SVG data is reparsed. The
// chord/control-polygon interval bounds each subdivision's cumulative error.
protected func stateEdgeMetric(path: MermaidCurvePath): Float64 {
    var at = GraphPoint(0.0, 0.0);
    var first = at;
    var total = 0.0
    for (command in path.commands) {
        match (command) {
            case MermaidCurveCommand.Move(point) =>
                at = point
                first = point
            case MermaidCurveCommand.Line(point) =>
                total += stateMetricDistance(at, point)
                at = point
            case MermaidCurveCommand.Cubic(a, b, end) =>
                total += stateMetricCubic(at, a, b, end)
                at = end
            case MermaidCurveCommand.Quadratic(control, end) =>
                let a = GraphPoint(at.x / 3.0 + control.x * 2.0 / 3.0, at.y / 3.0 + control.y * 2.0 / 3.0)
                let b = GraphPoint(end.x / 3.0 + control.x * 2.0 / 3.0, end.y / 3.0 + control.y * 2.0 / 3.0)
                total += stateMetricCubic(at, a, b, end)
                at = end
            case MermaidCurveCommand.CircularArc(radius, _, end) =>
                let chord = stateMetricDistance(at, end)
                if (radius > 0.0 && chord > 0.0) {
                    let actual = max(radius, chord / 2.0);
                    total += 2.0 * actual * asin(min(1.0, chord / (2.0 * actual)))
                }
                at = end
            case MermaidCurveCommand.Close =>
                total += stateMetricDistance(at, first)
                at = first
        }
    }
    if (total.isNaN() || total.isInf()) {
        throw IllegalArgumentException("state.path.numeric: Nonfinite path metric")
    }
    return total
}

protected func stateNeoNoteDashes(path: MermaidCurvePath): String {
    let pairs = floor(stateEdgeMetric(path) / 4.0)
    if (pairs > 4294967295.0) {
        throw IllegalArgumentException("state.path.numeric: Neo dash count exceeds the fixed renderer's Array bound")
    }
    let count = Int64(max(0.0, pairs))
    let out = StringBuilder("0 0 ")
    for (_ in 0..count) {
        out.append("2 2 ")
    }
    out.append("0")
    return out.toString()
}
