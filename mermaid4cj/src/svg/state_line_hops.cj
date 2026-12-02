package mermaid4cj.svg

import std.collection.{ArrayList, HashMap}
import std.math.{abs, floor, sqrt}
import std.sort.sort
import mermaid4cj.layout.GraphPoint

private class StateRouteSegment {
    StateRouteSegment(let start: GraphPoint, let a: GraphPoint, let b: GraphPoint, let end: GraphPoint,
        let cubic: Bool) {}

    func point(t: Float64): GraphPoint {
        if (!cubic) {
            return stateHopMix(start, end, t)
        }
        let first = stateHopMix(start, a, t)
        let middle = stateHopMix(a, b, t)
        let last = stateHopMix(b, end, t)
        return stateHopMix(stateHopMix(first, middle, t), stateHopMix(middle, last, t), t)
    }

    func slope(t: Float64): GraphPoint {
        if (!cubic) {
            return GraphPoint(end.x - start.x, end.y - start.y)
        }
        let first = GraphPoint(a.x - start.x, a.y - start.y)
        let middle = GraphPoint(b.x - a.x, b.y - a.y)
        let last = GraphPoint(end.x - b.x, end.y - b.y)
        let delta = stateHopMix(stateHopMix(first, middle, t), stateHopMix(middle, last, t), t)
        return GraphPoint(3.0 * delta.x, 3.0 * delta.y)
    }

    func append(out: MermaidCurvePath, from: Float64, to: Float64): Unit {
        if (from == 0.0 && to == 1.0 && cubic) {
            out.cubic(a, b, end)
        } else if (cubic) {
            let left = point(from)
            let right = point(to)
            let l = slope(from)
            let r = slope(to)
            let handle = (to - from) / 3.0
            // The endpoint derivatives give the exact de Casteljau subcurve.
            out.cubic(GraphPoint(left.x + l.x * handle, left.y + l.y * handle),
                GraphPoint(right.x - r.x * handle, right.y - r.y * handle), right)
        } else {
            out.line(point(to))
        }
    }
}

private func stateHopMix(a: GraphPoint, b: GraphPoint, t: Float64): GraphPoint {
    return GraphPoint(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
}

private func stateHopSegments(path: MermaidCurvePath): Array<StateRouteSegment> {
    let segments = ArrayList<StateRouteSegment>()
    var at = GraphPoint(0.0, 0.0)
    for (command in path.commands) {
        match (command) {
            case MermaidCurveCommand.Move(p) => at = p
            case MermaidCurveCommand.Line(p) =>
                segments.add(StateRouteSegment(at, at, p, p, false))
                at = p
            case MermaidCurveCommand.Cubic(a, b, p) =>
                segments.add(StateRouteSegment(at, a, b, p, true))
                at = p
            case _ => return []
        }
    }
    return segments.toArray()
}

private func stateHopCross(a: GraphPoint, b: GraphPoint): Float64 {
    return a.x * b.y - a.y * b.x
}

private func stateHopOverlaps(a: StateRouteSegment, b: StateRouteSegment): Bool {
    // These State bank cubics are monotone along and across the flow.
    return min(a.start.x, a.end.x) <= max(b.start.x, b.end.x) && min(b.start.x, b.end.x) <= max(a.start.x, a.end.x) &&
        min(a.start.y, a.end.y) <= max(b.start.y, b.end.y) && min(b.start.y, b.end.y) <= max(a.start.y, a.end.y)
}

private func stateHopSolve(a: StateRouteSegment, b: StateRouteSegment, p: GraphPoint, q: GraphPoint, u: GraphPoint,
    v: GraphPoint, sampleA: Int64, sampleB: Int64, stepsA: Float64, stepsB: Float64): ?(Float64, Float64) {
    let alongA = GraphPoint(q.x - p.x, q.y - p.y)
    let alongB = GraphPoint(v.x - u.x, v.y - u.y)
    let delta = GraphPoint(u.x - p.x, u.y - p.y)
    let area = stateHopCross(alongA, alongB)
    if (abs(area) < 0.000001) {
        return None
    }
    let localA = stateHopCross(delta, alongB) / area
    let localB = stateHopCross(delta, alongA) / area
    if (localA < 0.0 || localA > 1.0 || localB < 0.0 || localB > 1.0) {
        return None
    }
    // A segment intersection brackets the crossing. Refine its parameters
    // against the two original curves before calculating the hop.
    var ta = (Float64(sampleA) + localA) / stepsA
    var tb = (Float64(sampleB) + localB) / stepsB
    for (_ in 0..4) {
        let pa = a.point(ta)
        let pb = b.point(tb)
        let error = GraphPoint(pb.x - pa.x, pb.y - pa.y)
        let da = a.slope(ta)
        let db = b.slope(tb)
        let determinant = stateHopCross(da, db)
        if (abs(determinant) < 0.000001) {
            return None
        }
        ta += stateHopCross(error, db) / determinant
        tb += stateHopCross(error, da) / determinant
        if (ta <= 0.0 || ta >= 1.0 || tb <= 0.0 || tb >= 1.0) {
            return None
        }
    }
    return Some((ta, tb))
}

private func stateHopDistance(a: GraphPoint, b: GraphPoint): Float64 {
    let x = a.x - b.x
    let y = a.y - b.y
    return sqrt(x * x + y * y)
}

private struct StateLineHop {
    StateLineHop(let segment: Int64, let at: Float64, let radius: Float64) {}
}

private func stateHopPaint(segments: Array<StateRouteSegment>, hops: ArrayList<StateLineHop>,
    gap: Bool): MermaidCurvePath {
    sort(hops, lessThan: {a, b => a.segment < b.segment || (a.segment == b.segment && a.at < b.at)})
    let out = MermaidCurvePath()
    out.move(segments[0].start)
    var at: Int64 = 0
    for (i in 0..segments.size) {
        let segment = segments[i]
        var from = 0.0
        while (at < hops.size && hops[at].segment == i) {
            let hop = hops[at]
            at++
            let right = if (at < hops.size && hops[at].segment == i) { hops[at].at } else { 1.0 }
            let span = min(hop.radius, min(hop.at - from, right - hop.at) / 2.0)
            let before = hop.at - span
            let after = hop.at + span
            segment.append(out, from, before)
            let end = segment.point(after)
            if (gap) {
                out.move(end)
            } else {
                let start = segment.point(before)
                let clockwise = if (abs(end.x - start.x) >= abs(end.y - start.y)) { end.x >= start.x } else {
                    end.y < start.y
                }
                out.circularArc(stateHopMix(start, end, 0.5), stateHopDistance(start, end) / 2.0, clockwise, end)
            }
            from = after
        }
        segment.append(out, from, 1.0)
    }
    return out
}

// Routes are already clipped and marker-trimmed. Keep their geometry outside
// each bridge and use SVG paint order to own each physical crossing once.
internal func stateEdgeLineHops(paths: ArrayList<MermaidCurvePath>, eligible: Array<Bool>, gap: Bool): Unit {
    let segments = Array<Array<StateRouteSegment>>(paths.size, {i => if (eligible[i]) {
        stateHopSegments(paths[i])
    } else { [] }})
    let samples = Array<Array<Array<GraphPoint>>>(segments.size, {i =>
        Array<Array<GraphPoint>>(segments[i].size, {j =>
            let segment = segments[i][j]
            let steps: Int64 = if (segment.cubic) { 16 } else { 1 }
            Array<GraphPoint>(steps + 1, {k => segment.point(Float64(k) / Float64(steps))})
        })
    })
    let claimed = HashMap<Float64, ArrayList<GraphPoint>>()
    var i = paths.size
    while (i > 0) {
        i--
        let hops = ArrayList<StateLineHop>()
        for (j in 0..i) {
            for (m in 0..segments[i].size) {
                let a = segments[i][m]
                let sa = samples[i][m]
                for (n in 0..segments[j].size) {
                    let b = segments[j][n]
                    if (!stateHopOverlaps(a, b)) {
                        continue
                    }
                    let sb = samples[j][n]
                    for (u in 0..sa.size - 1) {
                        for (v in 0..sb.size - 1) {
                            if (let Some(parameters) <- stateHopSolve(a, b, sa[u], sa[u + 1], sb[v], sb[v + 1],
                                u, v, Float64(sa.size - 1), Float64(sb.size - 1))) {
                                let center = a.point(parameters[0])
                                let other = b.point(parameters[1])
                                if (stateHopDistance(center, other) > 0.01) {
                                    continue
                                }
                                let tangent = a.slope(parameters[0])
                                let speed = stateHopDistance(GraphPoint(0.0, 0.0), tangent)
                                let room = min(min(stateHopDistance(center, a.start), stateHopDistance(center, a.end)),
                                    min(stateHopDistance(center, b.start), stateHopDistance(center, b.end))) / 3.0
                                if (room <= 0.2 || speed <= 0.0) {
                                    continue
                                }
                                let bucket = floor(center.x * 10.0)
                                var seen = false
                                for (offset in [-1.0, 0.0, 1.0]) {
                                    if (let Some(points) <- claimed.get(bucket + offset)) {
                                        for (point in points) {
                                            seen = seen || stateHopDistance(center, point) < 0.1
                                        }
                                    }
                                }
                                if (!seen) {
                                    let points = claimed.get(bucket).getOrDefault({=> ArrayList<GraphPoint>()})
                                    points.add(center)
                                    claimed[bucket] = points
                                    hops.add(StateLineHop(m, parameters[0], min(4.0, room) / speed))
                                }
                            }
                        }
                    }
                }
            }
        }
        if (!hops.isEmpty()) {
            paths[i] = stateHopPaint(segments[i], hops, gap)
        }
    }
}
