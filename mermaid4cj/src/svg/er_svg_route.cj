package mermaid4cj.svg

import mermaid4cj.core.*
import mermaid4cj.layout.{GraphDirection, GraphEdge, GraphNodeBox, GraphPoint, GraphRoute}
import mermaid4cj.svg.xml.XmlWriter
import std.collection.{ArrayList, HashMap}
import std.math.{abs, sqrt}
import std.sort.sort

private let erMarkerLength = 18.0
private let erLoopDepth = 28.0
internal let erLoopLayoutClearance = erMarkerLength + erLoopDepth * 0.75 + 10.0

internal class ErSvgEdgePaint {
    ErSvgEdgePaint(let path: MermaidCurvePath, let labelCenter: ?GraphPoint,
        let startContact: GraphPoint, let endContact: GraphPoint,
        let startNormal: GraphPoint, let endNormal: GraphPoint) {}
}

internal func erHorizontal(direction: GraphDirection): Bool {
    return match (direction) {
        case GraphDirection.LR | GraphDirection.RL => true
        case _ => false
    }
}

private func erPortNormal(port: GraphPoint, next: GraphPoint, box: GraphNodeBox): GraphPoint {
    let x = port.x - box.x - box.width / 2.0
    let y = port.y - box.y - box.height / 2.0
    let onHorizontal = abs(abs(y) - box.height / 2.0) < 0.01
    let onVertical = abs(abs(x) - box.width / 2.0) < 0.01
    if (onVertical && (!onHorizontal || abs(next.x - port.x) > abs(next.y - port.y))) {
        return GraphPoint(if (x < 0.0) { -1.0 } else { 1.0 }, 0.0)
    }
    return if (onHorizontal) {
        GraphPoint(0.0, if (y < 0.0) { -1.0 } else { 1.0 })
    } else {
        GraphPoint(0.0, 0.0)
    }
}

private struct ErRouteEnd {
    ErRouteEnd(let route: Int64, let source: Bool, let toward: Float64, let peer: Float64) {}
}

// Separate the visible cardinality markers along each physical side. Routes
// still run through the same interior lane, including a collapsed straight band.
internal func erSpreadPorts(routes: Array<GraphRoute>, edges: Array<GraphEdge>, boxes: Array<GraphNodeBox>): Array<GraphRoute> {
    let sides = HashMap<Int64, ArrayList<ErRouteEnd>>()
    let starts = Array<GraphPoint>(routes.size, repeat: GraphPoint(0.0, 0.0))
    let finishes = Array<GraphPoint>(routes.size, repeat: GraphPoint(0.0, 0.0))
    for (i in 0..routes.size) {
        let points = routes[i].points
        if (points.size < 2) {
            continue
        }
        starts[i] = points[0]
        finishes[i] = points[points.size - 1]
        for (source in [true, false]) {
            let node = if (source) { edges[i].source } else { edges[i].target }
            let port = if (source) { starts[i] } else { finishes[i] }
            let next = points[if (source) { 1 } else { points.size - 2 }]
            let normal = erPortNormal(port, next, boxes[node])
            if (normal.x == 0.0 && normal.y == 0.0) {
                continue
            }
            let side = if (normal.y < 0.0) { 0 } else if (normal.x > 0.0) { 1 } else if (normal.y > 0.0) { 2 } else { 3 }
            let key = node * 4 + side
            let ends = sides.get(key).getOrDefault({=> ArrayList<ErRouteEnd>()})
            let other = boxes[if (source) { edges[i].target } else { edges[i].source }]
            let vertical = side % 2 == 1
            ends.add(ErRouteEnd(i, source, if (vertical) { next.y } else { next.x },
                if (vertical) { other.y + other.height / 2.0 } else { other.x + other.width / 2.0 }))
            sides[key] = ends
        }
    }
    for ((key, ends) in sides) {
        if (ends.size < 2) {
            continue
        }
        let box = boxes[key / 4]
        let vertical = key % 2 == 1
        let size = if (vertical) { box.height } else { box.width }
        let center = (if (vertical) { box.y } else { box.x }) + size / 2.0
        let last = Float64(ends.size - 1)
        let step = max(0.0, min(18.0, (size - 28.0) / last))
        // Closely packed ports follow the far boxes so a label detour near
        // the ports cannot swap branches. Parallel edges use their own lanes.
        sort(ends, lessThan: {a, b =>
            if (step < 18.0 && a.peer != b.peer) {
                a.peer < b.peer
            } else if (a.toward != b.toward) {
                a.toward < b.toward
            } else {
                a.route < b.route
            }
        })
        for (i in 0..ends.size) {
            let end = ends[i]
            let coordinate = center + (Float64(i) - last / 2.0) * step
            let old = if (end.source) { starts[end.route] } else { finishes[end.route] }
            let point = if (vertical) { GraphPoint(old.x, coordinate) } else { GraphPoint(coordinate, old.y) }
            if (end.source) {
                starts[end.route] = point
            } else {
                finishes[end.route] = point
            }
        }
    }
    return Array<GraphRoute>(routes.size, {i =>
        let route = routes[i]
        let points = route.points
        if (points.size < 2 || (erSamePoint(starts[i], points[0]) && erSamePoint(finishes[i], points[points.size - 1]))) {
            route
        } else {
            let moved = erPortLane(route, edges[i], starts[i], finishes[i])
            GraphRoute(moved, labelCenter: route.labelCenter, sourceLabelCenter: route.sourceLabelCenter,
                targetLabelCenter: route.targetLabelCenter, hops: route.hops, feedback: route.feedback)
        }
    })
}

private func erSamePoint(a: GraphPoint, b: GraphPoint): Bool {
    return abs(a.x - b.x) < 0.01 && abs(a.y - b.y) < 0.01
}

private func erPortLane(route: GraphRoute, edge: GraphEdge, start: GraphPoint, finish: GraphPoint): Array<GraphPoint> {
    let points = route.points
    let original = points[0]
    let last = points.size - 1
    let horizontal = abs(original.y - points[last].y) < 0.01
    let lane = if (horizontal) { original.y } else { original.x }
    var collinear = true
    for (point in points) {
        if (abs((if (horizontal) { point.y } else { point.x }) - lane) >= 0.01) {
            collinear = false
            break
        }
    }
    if (collinear && let Some(label) <- route.labelCenter) {
        let half = (if (horizontal) { edge.labelWidth } else { edge.labelHeight }) / 2.0
        let center = if (horizontal) { label.x } else { label.y }
        let a = if (horizontal) { start.x } else { start.y }
        let b = if (horizontal) { finish.x } else { finish.y }
        if (half > 0.0 && center - half - min(a, b) > erMarkerLength && max(a, b) - center - half > erMarkerLength) {
            let sign = if (b > a) { 1.0 } else { -1.0 }
            let first = center - half * sign
            let second = center + half * sign
            return if (horizontal) {
                [start, GraphPoint(first, lane), GraphPoint(second, lane), finish]
            } else {
                [start, GraphPoint(lane, first), GraphPoint(lane, second), finish]
            }
        }
    }
    return Array<GraphPoint>(points.size, {i => if (i == 0) { start } else if (i == last) { finish } else { points[i] }})
}

private func erMarkerLead(port: GraphPoint, next: GraphPoint, normal: GraphPoint, direct: Bool): GraphPoint {
    let run = (next.x - port.x) * normal.x + (next.y - port.y) * normal.y
    // Preserve space for both ends when the route is unusually short.
    let room = if (direct) { run / 3.0 } else { run - 2.0 }
    let length = min(erMarkerLength, max(0.0, room))
    return GraphPoint(port.x + length * normal.x, port.y + length * normal.y)
}

internal func erRelationshipPaint(route: GraphRoute, source: GraphNodeBox, target: GraphNodeBox,
    horizontal: Bool, centerStraightLabel!: Bool = true): ErSvgEdgePaint {
    let points = route.points
    if (points.size < 2) {
        return ErSvgEdgePaint(MermaidCurvePath(), route.labelCenter,
            GraphPoint(0.0, 0.0), GraphPoint(0.0, 0.0),
            GraphPoint(1.0, 0.0), GraphPoint(1.0, 0.0))
    }
    let last = points.size - 1
    let start = points[0]
    let end = points[last]
    let dx = end.x - start.x
    let dy = end.y - start.y
    let startNormal = erPortNormal(start, points[1], source)
    let endNormal = erPortNormal(end, points[last - 1], target)
    let straight = points.size == 2 &&
        (abs(dx) < 0.01 || abs(dy) < 0.01 || sqrt(dx * dx + dy * dy) <= 3.0 * erMarkerLength)
    if (straight) {
        let center = route.labelCenter.map({preferred =>
            if (centerStraightLabel && ((abs(dx) < 0.01 && abs(preferred.x - start.x) < 0.01) ||
                (abs(dy) < 0.01 && abs(preferred.y - start.y) < 0.01))) {
                GraphPoint((start.x + end.x) / 2.0, (start.y + end.y) / 2.0)
            } else {
                preferred
            }
        })
        return ErSvgEdgePaint(mermaidCurveRoute(route, "linear"), center, start, end, startNormal, endNormal)
    }
    let axis = if (abs(startNormal.x) == abs(endNormal.x) && abs(startNormal.y) == abs(endNormal.y) &&
        abs(startNormal.x) + abs(startNormal.y) > 0.0) { abs(startNormal.x) > 0.0 } else { horizontal }
    let leadIn = erMarkerLead(start, points[1], startNormal, points.size == 2)
    let leadOut = erMarkerLead(end, points[last - 1], endNormal, points.size == 2)
    let inner = Array<GraphPoint>(points.size, {i => if (i == 0) { leadIn } else if (i == last) { leadOut } else { points[i] }})
    let startPort = if (leadIn.x != start.x || leadIn.y != start.y) { Some(start) } else { None<GraphPoint> }
    let endPort = if (leadOut.x != end.x || leadOut.y != end.y) { Some(end) } else { None<GraphPoint> }
    return ErSvgEdgePaint(smoothEdgeRoute(inner, axis, startReach: 6.0, endReach: 6.0,
        startPort: startPort, endPort: endPort), route.labelCenter, start, end, startNormal, endNormal)
}

internal func erLoopPaint(box: GraphNodeBox, below: Bool, at: Float64, band: Float64, labelWidth: Float64,
    labelHeight: Float64): ErSvgEdgePaint {
    let spread = max(1.0, min(13.0, band / 2.0 - 6.0))
    let face = if (below) { box.y + box.height } else { box.x + box.width }
    let center = at + if (below) { box.x + box.width / 2.0 } else { box.y + box.height / 2.0 }
    let point = {out: Float64, across: Float64 =>
        if (below) { GraphPoint(center + across, face + out) } else { GraphPoint(face + out, center + across) }
    }
    let path = MermaidCurvePath()
    path.move(point(0.0, -spread))
    path.line(point(erMarkerLength, -spread))
    let bend = erMarkerLength + erLoopDepth
    path.cubic(point(bend, -spread), point(bend, spread), point(erMarkerLength, spread))
    path.line(point(0.0, spread))
    let labelReach = if (below) { labelHeight / 2.0 } else { labelWidth / 2.0 }
    let normal = if (below) { GraphPoint(0.0, 1.0) } else { GraphPoint(1.0, 0.0) }
    let startContact = point(0.0, -spread)
    let endContact = point(0.0, spread)
    return ErSvgEdgePaint(path, Some(point(erLoopLayoutClearance - 4.0 + labelReach, 0.0)),
        startContact, endContact, normal, normal)
}

// Port of the renderer’s markers.ts erMarker() — draws inline crow-foot markers over edge endpoints.
// (x, y) is the contact point on the box boundary; (dx, dy) points toward the entity, matching the renderer route endpoint tangents.
internal func appendErInlineMarker(out: XmlWriter, cardinality: ErCardinality, x: Float64, y: Float64,
    dx: Float64, dy: Float64, background: String): Unit {
    let bar: Float64 = 5.0
    let foot: Float64 = 6.0
    let footLength: Float64 = 10.0
    let ring: Float64 = 3.5
    // Subtract the inward tangent so positive back lies outside the entity.
    let at = {back: Float64, side: Float64 =>
        svgRouteCoordinate(x - dx * back - dy * side) + "," + svgRouteCoordinate(y - dy * back + dx * side)
    }
    let barD = {back: Float64 =>
        "M" + at(back, -bar) + "L" + at(back, bar)
    }
    let footD = "M" + at(0.0, -foot) + "L" + at(footLength, 0.0) + "L" + at(0.0, foot)
    let appendPath = {d: String =>
        out.start("path")
        out.attribute("class", "er-marker")
        out.attribute("d", d)
        out.end()
    }
    let appendRing = {back: Float64 =>
        out.start("circle")
        out.attribute("class", "er-marker")
        out.attribute("cx", svgRouteCoordinate(x - dx * back))
        out.attribute("cy", svgRouteCoordinate(y - dy * back))
        out.attribute("r", svgRouteCoordinate(ring))
        out.attribute("fill", background)
        out.end()
    }
    match (cardinality) {
        case ErCardinality.ExactlyOne =>
            appendPath(barD(6.0) + barD(10.0))
        case ErCardinality.ZeroOrOne =>
            appendPath(barD(6.0))
            appendRing(13.5)
        case ErCardinality.OneOrMore =>
            appendPath(footD + barD(footLength + 3.5))
        case ErCardinality.ZeroOrMore =>
            appendPath(footD)
            appendRing(footLength + ring + 0.5)
        case ErCardinality.MdParent =>
            out.start("path")
            out.attribute("class", "er-marker")
            out.attribute("d", "M" + at(0.0, 0.0) + "L" + at(6.0, 4.0) + "L" + at(12.0, 0.0) + "L" + at(6.0, -4.0) + "Z")
            out.attribute("fill", background)
            out.end()
    }
}
