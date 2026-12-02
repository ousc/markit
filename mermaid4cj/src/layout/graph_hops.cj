package mermaid4cj.layout

import std.collection.ArrayList
import std.sort.sort

internal struct GraphVerticalSegment {
    GraphVerticalSegment(internal let edge: Int64, internal let segment: Int64, internal let x: Float64,
        internal let low: Float64, internal let high: Float64) {}
}

internal func graphAddHops(state: GraphIndexedState, routes: Array<GraphRoute>): Array<GraphRoute> {
    if (state.options.lineHops == "disabled") {
        return routes
    }
    let vertical = ArrayList<GraphVerticalSegment>()
    for (edge in 0..routes.size) {
        let points = routes[edge].points
        for (i in 1..points.size) {
            let a = points[i - 1];
            let b = points[i]
            if (a.x == b.x && a.y != b.y) {
                vertical.add(GraphVerticalSegment(edge, i - 1, a.x, graphMin(a.y, b.y), graphMax(a.y, b.y)))
            }
        }
    }
    sort(vertical, lessThan: {
        a, b => if (a.x == b.x) {
            a.edge < b.edge
        } else {
            a.x < b.x
        }
    })
    let hops = Array<ArrayList<GraphHop>>(routes.size, {_ => ArrayList<GraphHop>()})
    for (edge in 0..routes.size) {
        let points = routes[edge].points
        for (i in 1..points.size) {
            let a = points[i - 1];
            let b = points[i]
            if (a.y != b.y || a.x == b.x) {
                continue
            }
            let left = graphMin(a.x, b.x);
            let right = graphMax(a.x, b.x)
            var lo: Int64 = 0;
            var hi = vertical.size
            while (lo < hi) {
                let middle = lo + (hi - lo) / 2
                if (vertical[middle].x <= left) {
                    lo = middle + 1
                } else {
                    hi = middle
                }
            }
            var at = lo
            while (at < vertical.size && vertical[at].x < right) {
                let other = vertical[at];
                at++
                if (other.edge == edge || a.y <= other.low || a.y >= other.high) {
                    continue
                }
                let owner = if (edge > other.edge) {
                    edge
                } else {
                    other.edge
                }
                let segment = if (owner == edge) {
                    i - 1
                } else {
                    other.segment
                }
                let point = GraphPoint(other.x, a.y)
                let radius = graphMin(4.0,
                    graphMin(graphMin(other.x - left, right - other.x), graphMin(a.y - other.low, other.high - a.y)) /
                        3.0)
                if (radius <= 0.1) {
                    continue
                }
                var duplicate = false
                for (hop in hops[owner]) {
                    if (graphPointEqual(hop.center, point)) {
                        duplicate = true
                    }
                }
                if (!duplicate) {
                    let kind = if (state.options.lineHops == "gap") {
                        GraphHopKind.Gap
                    } else {
                        GraphHopKind.Arc
                    }
                    hops[owner].add(GraphHop(point, segment, kind, radius: radius))
                }
            }
        }
    }
    return Array<GraphRoute>(
        routes.size,
        {
            i =>
                let route = routes[i]
                GraphRoute(route.points, labelCenter: route.labelCenter, sourceLabelCenter: route.sourceLabelCenter,
                    targetLabelCenter: route.targetLabelCenter, hops: hops[i].toArray(), feedback: route.feedback)
        }
    )
}
