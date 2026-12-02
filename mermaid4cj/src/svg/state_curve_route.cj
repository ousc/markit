package mermaid4cj.svg

import std.collection.ArrayList
import std.math.{abs, sqrt}
import mermaid4cj.layout.{GraphPoint, GraphRoute}

// reference svg/edges.ts routePath. This only renders the existing07
// polyline; it does not choose ranks, node positions, bends or label positions.
// Its SVG marker uses a matching shifted reference so trimming7 keeps the
// arrow tip at the exact original07 clipped endpoint.
private func stateRouteNear(a: GraphPoint, b: GraphPoint): Bool {
    return abs(a.x - b.x) < 0.01 && abs(a.y - b.y) < 0.01
}

private func stateRouteSign(value: Float64): Float64 {
    return if (value < 0.0) {
        -1.0
    } else if (value > 0.0) {
        1.0
    } else {
        0.0
    }
}

// Physical side of an existing route endpoint, not a second port policy.
internal func stateRouteEndpointSide(route: GraphRoute, horizontal: Bool, start: Bool): Int64 {
    if (route.points.size < 2) {
        return -1
    }
    let endpoint = if (start) {
        route.points[0]
    } else {
        route.points[route.points.size - 1]
    }
    var i = if (start) {
        1
    } else {
        route.points.size - 2
    }
    while (i >= 0 && i < route.points.size) {
        let other = route.points[i]
        if (!stateRouteNear(endpoint, other)) {
            let dx = other.x - endpoint.x
            let dy = other.y - endpoint.y
            if (abs(dx) >= 0.01 && abs(dy) >= 0.01) {
                return if (horizontal) {
                    if (dx < 0.0) {
                        3
                    } else {
                        1
                    }
                } else {
                    if (dy < 0.0) {
                        0
                    } else {
                        2
                    }
                }
            }
            return if (abs(dx) >= 0.01) {
                if (dx < 0.0) {
                    3
                } else {
                    1
                }
            } else {
                if (dy < 0.0) {
                    0
                } else {
                    2
                }
            }
        }
        i += if (start) {
            1
        } else {
            -1
        }
    }
    return -1
}

protected func stateEdgeCurvePath(route: GraphRoute, horizontal: Bool, startReach!: Float64 = 0.0, endReach!: Float64 = 13.0, curve!: String = "basis"): MermaidCurvePath {
    return smoothEdgeRoute(route.points, horizontal, startReach: startReach, endReach: endReach, endTrim: 7.0, curve: curve)
}

// Draw the shared route with flow-aligned curves. Marker stubs, when present,
// connect the curve endpoints to the original box ports with straight segments.
public func mermaidRelationRoute(points: Array<GraphPoint>, horizontal: Bool, startTrim: Float64, endTrim: Float64,
    curve!: String = "basis"): String {
    return smoothEdgeRoute(points, horizontal, startTrim: startTrim, endTrim: endTrim,
        startReach: if (startTrim > 0.0) {startTrim + 6.0} else {0.0},
        endReach: if (endTrim > 0.0) {endTrim + 6.0} else {0.0}, curve: curve).svg(routePairs: true)
}

internal func smoothEdgeRoute(polyline: Array<GraphPoint>, horizontal: Bool, startReach!: Float64 = 0.0,
    endReach!: Float64 = 0.0, endTrim!: Float64 = 0.0, startPort!: ?GraphPoint = None,
    endPort!: ?GraphPoint = None, curve!: String = "basis", startTrim!: Float64 = 0.0): MermaidCurvePath {
    let linear = curve == "linear"
    let stepped = curve == "step" || curve == "stepBefore" || curve == "stepAfter"
    let out = MermaidCurvePath();
    if (polyline.isEmpty()) {
        return out
    }
    let points = ArrayList<GraphPoint>()
    for (point in polyline) {
        if (stepped && !points.isEmpty()) {
            let previous = points[points.size - 1]
            if (abs(point.x - previous.x) >= 0.01 && abs(point.y - previous.y) >= 0.01) {
                let middle = if (curve == "stepBefore") {
                    previous
                } else if (curve == "stepAfter") {
                    point
                } else {
                    GraphPoint((previous.x + point.x) / 2.0, (previous.y + point.y) / 2.0)
                }
                let corners = if (horizontal) {
                    [GraphPoint(middle.x, previous.y), GraphPoint(middle.x, point.y)]
                } else {
                    [GraphPoint(previous.x, middle.y), GraphPoint(point.x, middle.y)]
                }
                for (corner in corners) {
                    if (!stateRouteNear(corner, previous) && !stateRouteNear(corner, point)) {
                        points.add(corner)
                    }
                }
            }
        }
        if (points.isEmpty() || !stateRouteNear(points[points.size - 1], point)) {
            points.add(point)
        }
    }
    if (points.size < 2) {
        out.move(startPort ?? points[0])
        if (startPort.isSome()) {
            out.line(points[0])
        }
        if (let Some(end) <- endPort) {
            out.line(end)
        }
        return out
    }
    let aligned = {i: Int64 => abs(points[i].x - points[i - 1].x) < 0.01 || abs(points[i].y - points[i - 1].y) < 0.01}
    let straight = {i: Int64 => linear || aligned(i)}
    let length = {i: Int64 => abs(points[i].x - points[i - 1].x) + abs(points[i].y - points[i - 1].y)}
    let turns = {
        i: Int64 => !linear && i > 0 && i < points.size - 1 && aligned(i) && aligned(i + 1) && length(i) >= 0.01 && length(i + 1) >=
            0.01 && ((abs(points[i].x - points[i - 1].x) < 0.01) != (abs(points[i + 1].x - points[i].x) < 0.01))
    }
    let unit = {
        i: Int64, j: Int64 =>
            let dx = points[j].x - points[i].x;
            let dy = points[j].y - points[i].y
            if (!straight(max(i, j))) {
                if (horizontal) {
                    GraphPoint(if (dx == 0.0) {
                        1.0
                    } else {
                        stateRouteSign(dx)
                    }, 0.0)
                } else {
                    GraphPoint(0.0, if (dy == 0.0) {
                        1.0
                    } else {
                        stateRouteSign(dy)
                    })
                }
            } else {
                let size = sqrt(dx * dx + dy * dy);
                GraphPoint(dx / size, dy / size)
            }
    }
    let last = points.size - 1
    let startUnit = unit(0, 1)
    let endUnit = unit(last - 1, last)
    let endpoint = points[last];
    if (startTrim != 0.0) {
        let start = points[0]
        points[0] = GraphPoint(start.x + startUnit.x * startTrim, start.y + startUnit.y * startTrim)
    }
    if (endTrim != 0.0) {
        points[last] = GraphPoint(endpoint.x - endUnit.x * endTrim, endpoint.y - endUnit.y * endTrim)
    }
    let along = {
        i: Int64, u: GraphPoint => abs(points[i].x - points[i - 1].x) * abs(u.x) + abs(points[i].y - points[i - 1].y) *
            abs(u.y)
    }
    // Pinned svg/edges.ts lead(): reserve the neighbouring marker's reach
    // while limiting the remaining lead to a quarter of the available run.
    let lead = {
        reach: Float64, trim: Float64, run: Float64 =>
            let room = min(max(0.0, reach - 6.0 - trim), run / 4.0)
            room + min(reach - trim - room, (run - room) / 4.0)
    }
    let arrives = if (endReach > endTrim && (!straight(last) || turns(last - 1))) {
        lead(endReach, endTrim, along(last, endUnit))
    } else {
        0.0
    }
    let leaves = if (startReach > startTrim && (!straight(1) || turns(1))) {
        lead(startReach, startTrim, along(1, startUnit))
    } else {
        0.0
    }
    if (arrives >= 1.0) {
        let end = points[last]
        points.add(end)
        points[last] = GraphPoint(end.x - endUnit.x * arrives, end.y - endUnit.y * arrives)
    }
    if (leaves >= 1.0) {
        let start = points[0]
        points.add(GraphPoint(start.x + startUnit.x * leaves, start.y + startUnit.y * leaves), at: 1)
    }
    var at = points[0];
    out.move(startPort ?? at)
    if (startPort.isSome()) {
        out.line(at)
    }
    for (i in 1..points.size) {
        let point = points[i]
        if (!straight(i)) {
            let along = if (horizontal) {
                point.x - at.x
            } else {
                point.y - at.y
            }
            let across = if (horizontal) {
                point.y - at.y
            } else {
                point.x - at.x
            }
            let denominator = if (abs(across) > 0.0) {
                abs(across)
            } else {
                1.0
            }
            let k = abs(along) * max(0.25, min(0.5, 4.0 * abs(along) / denominator))
            let ux = if (horizontal) {
                stateRouteSign(along) * k
            } else {
                0.0
            }
            let uy = if (horizontal) {
                0.0
            } else {
                stateRouteSign(along) * k
            }
            out.cubic(GraphPoint(at.x + ux, at.y + uy), GraphPoint(point.x - ux, point.y - uy), point);
            at = point
        } else if (turns(i)) {
            var before = if (turns(i - 1)) {
                length(i) / 2.0
            } else {
                length(i)
            }
            var after = if (turns(i + 1)) {
                length(i + 1) / 2.0
            } else {
                length(i + 1)
            }
            if (stepped) {
                before = min(12.0, min(before, after))
                after = before
            }
            let u = unit(i - 1, i);
            let v = unit(i, i + 1)
            let from = GraphPoint(point.x - u.x * before, point.y - u.y * before)
            if (!stateRouteNear(at, from)) {
                out.line(from)
            }
            at = GraphPoint(point.x + v.x * after, point.y + v.y * after)
            if (stepped) {
                out.quadratic(point, at)
            } else {
                out.cubic(GraphPoint(point.x - u.x * before * 0.38, point.y - u.y * before * 0.38),
                    GraphPoint(point.x + v.x * after * 0.38, point.y + v.y * after * 0.38), at)
            }
        } else {
            if (i < points.size - 1 && aligned(i) && aligned(i + 1) &&
                (point.x - points[i - 1].x) * (points[i + 1].x - point.x) + (point.y - points[i - 1].y) * (points[i + 1]
                .y - point.y) > 0.0) {
                continue
            }
            if (!stateRouteNear(at, point)) {
                out.line(point);
                at = point
            }
        }
    }
    if (let Some(end) <- endPort) {
        out.line(end)
    }
    return out
}
