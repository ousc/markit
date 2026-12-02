package mermaid4cj.svg

import std.collection.ArrayList
import std.math.{abs, sqrt}
import mermaid4cj.core.MermaidAffineTransform
import mermaid4cj.layout.{GraphPoint, GraphNodeBox}

private func roughPortQuadratic(a: Float64, b: Float64, c: Float64): Array<Float64> {
    if (a == 0.0) {
        return if (b == 0.0) {
            []
        } else {
            [-c / b]
        }
    }
    let scale = max(abs(a), max(abs(b), abs(c)))
    let aa = a / scale;
    let bb = b / scale;
    let cc = c / scale
    let discriminant = bb * bb - 4.0 * aa * cc
    if (discriminant < 0.0) {
        return []
    }
    let q = -0.5 * (bb + if (bb < 0.0) {
        -sqrt(discriminant)
    } else {
        sqrt(discriminant)
    })
    return if (q == 0.0) {
        [-bb / (2.0 * aa)]
    } else {
        [q / aa, cc / q]
    }
}

private func roughPortEval(a: Float64, b: Float64, c: Float64, d: Float64, t: Float64): Float64 {
    return ((a * t + b) * t + c) * t + d
}

private func roughPortCuts(a: Float64, b: Float64, c: Float64): Array<Float64> {
    let cuts = ArrayList<Float64>();
    cuts.add(0.0)
    for (value in roughPortQuadratic(3.0 * a, 2.0 * b, c)) {
        if (value > 0.0 && value < 1.0 && !value.isNaN() && !value.isInf()) {
            if (cuts.size == 2 && value < cuts[1]) {
                let previous = cuts[1];
                cuts[1] = value
                cuts.add(previous)
            } else {
                cuts.add(value)
            }
        }
    }
    cuts.add(1.0);
    return cuts.toArray()
}

private func roughPortCubicAt(points: Array<GraphPoint>, t: Float64): GraphPoint {
    let u = 1.0 - t
    return GraphPoint(u * u * u * points[0].x + 3.0 * u * u * t * points[1].x + 3.0 * u * t * t * points[2].x +
        t * t * t * points[3].x,
        u * u * u * points[0].y + 3.0 * u * u * t * points[1].y + 3.0 * u * t * t * points[2].y + t * t * t * points[3]
            .y)
}

private class RoughPortRay {
    let origin: GraphPoint
    let ux: Float64
    let uy: Float64
    var hit: ?GraphPoint = None<GraphPoint>
    var distance: Float64 = -Float64.Inf
    RoughPortRay(origin: GraphPoint, toward: GraphPoint) {
        this.origin = origin
        let x = toward.x - origin.x;
        let y = toward.y - origin.y;
        let scale = max(abs(x), abs(y))
        ux = if (scale == 0.0) {
            1.0
        } else {
            x / scale
        };
        uy = if (scale == 0.0) {
            0.0
        } else {
            y / scale
        }
    }
    func accept(point: GraphPoint): Unit {
        if (point.x.isNaN() || point.x.isInf() || point.y.isNaN() || point.y.isInf()) {
            return
        }
        let along = if (abs(ux) >= abs(uy)) {
            (point.x - origin.x) / ux
        } else {
            (point.y - origin.y) / uy
        }
        if (along >= 0.0 && along > distance) {
            distance = along
            hit = point
        }
    }
    func crossings(points: Array<GraphPoint>): Array<Float64> {
        var scale = 0.0
        for (point in points) {
            scale = max(scale, max(abs(point.x - origin.x), abs(point.y - origin.y)))
        }
        if (scale == 0.0) {
            return Array<Float64>(points.size, {_ => 0.0})
        }
        if (scale.isNaN() || scale.isInf()) {
            return []
        }
        let fixedScale = scale
        return Array<Float64>(points.size, {
            i => (points[i].x - origin.x) / fixedScale * uy - (points[i].y - origin.y) / fixedScale * ux
        })
    }
    func line(a: GraphPoint, b: GraphPoint): Unit {
        let cross = crossings([a, b]);
        if (cross.isEmpty()) {
            return
        }
        if (cross[0] == 0.0) {
            accept(a)
        };
        if (cross[1] == 0.0) {
            accept(b)
        }
        if ((cross[0] < 0.0) != (cross[1] < 0.0)) {
            let t = cross[0] / (cross[0] - cross[1]);
            accept(GraphPoint(a.x * (1.0 - t) + b.x * t, a.y * (1.0 - t) + b.y * t))
        }
    }
    func cubic(points: Array<GraphPoint>): Unit {
        let cross = crossings(points);
        if (cross.isEmpty()) {
            return
        }
        let a = -cross[0] + 3.0 * cross[1] - 3.0 * cross[2] + cross[3]
        let b = 3.0 * cross[0] - 6.0 * cross[1] + 3.0 * cross[2]
        let c = -3.0 * cross[0] + 3.0 * cross[1];
        let d = cross[0]
        if (a == 0.0 && b == 0.0 && c == 0.0 && d == 0.0) {
            // A collapsed, collinear cubic can overshoot its endpoints. Use
            // its true scalar extrema, not a control-point bounding rectangle.
            let raw = Array<Float64>(4, {
                i => if (abs(ux) >= abs(uy)) {
                    points[i].x - origin.x
                } else {
                    points[i].y - origin.y
                }
            })
            var maximum = 0.0;
            for (value in raw) {
                maximum = max(maximum, abs(value))
            }
            let normalizer = if (maximum == 0.0) {
                1.0
            } else {
                maximum
            }
            let values = Array<Float64>(4, {i => raw[i] / normalizer})
            let aa = -values[0] + 3.0 * values[1] - 3.0 * values[2] + values[3]
            let bb = 3.0 * values[0] - 6.0 * values[1] + 3.0 * values[2]
            let cc = -3.0 * values[0] + 3.0 * values[1]
            for (t in roughPortCuts(aa, bb, cc)) {
                accept(roughPortCubicAt(points, t))
            }
            return
        }
        let norm = max(abs(a), max(abs(b), max(abs(c), abs(d))))
        let aa = a / norm;
        let bb = b / norm;
        let cc = c / norm;
        let dd = d / norm
        let cuts = roughPortCuts(aa, bb, cc)
        for (t in cuts) {
            if (abs(roughPortEval(aa, bb, cc, dd, t)) <= 0.000000000000014210854715202004) {
                accept(roughPortCubicAt(points, t))
            }
        }
        for (i in 1..cuts.size) {
            var lo = cuts[i - 1];
            var hi = cuts[i]
            var low = roughPortEval(aa, bb, cc, dd, lo);
            let high = roughPortEval(aa, bb, cc, dd, hi)
            if (low == 0.0 || high == 0.0 || (low < 0.0) == (high < 0.0)) {
                continue
            }
            while (true) {
                let mid = lo / 2.0 + hi / 2.0
                if (mid == lo || mid == hi) {
                    accept(roughPortCubicAt(points, mid));
                    break
                }
                let value = roughPortEval(aa, bb, cc, dd, mid)
                if (value == 0.0) {
                    accept(roughPortCubicAt(points, mid));
                    break
                }
                if ((value < 0.0) == (low < 0.0)) {
                    lo = mid
                    low = value
                } else {
                    hi = mid
                }
            }
        }
    }
}

// The existing Rough generator emits only these numeric commands. It has
// already lowered Arc/Quadratic inputs; no second arc normalizer or SVG parser
// is introduced. Returning None lets the family use its exact ideal contour
// for a fully collapsed/no-intersection case and retain existing diagnostics.
protected func mermaidRoughOutlinePort(path: MermaidCurvePath, matrix: MermaidAffineTransform, rayOrigin: GraphPoint,
    toward: GraphPoint): ?GraphPoint {
    let ray = RoughPortRay(rayOrigin, toward)
    let point = {
        p: GraphPoint =>
            let q = matrix.point(p.x, p.y);
            GraphPoint(q[0], q[1])
    }
    var at = GraphPoint(0.0, 0.0);
    var first = at
    for (command in path.commands) {
        match (command) {
            case MermaidCurveCommand.Move(value) =>
                at = value
                first = value
            case MermaidCurveCommand.Line(value) =>
                ray.line(point(at), point(value));
                at = value
            case MermaidCurveCommand.Cubic(a, b, end) =>
                ray.cubic([point(at), point(a), point(b), point(end)]);
                at = end
            case MermaidCurveCommand.Close =>
                ray.line(point(at), point(first));
                at = first
            case _ => throw IllegalArgumentException("Unexpected non-Rough command in rough outline")
        }
    }
    return ray.hit
}

private func roughBoundsAxisCuts(points: Array<GraphPoint>, horizontal: Bool): Array<Float64> {
    let base = if (horizontal) {
        points[0].x
    } else {
        points[0].y
    }
    let values = Array<Float64>(4, {
        i => (if (horizontal) {
            points[i].x
        } else {
            points[i].y
        }) - base
    })
    var scale = 0.0;
    for (value in values) {
        scale = max(scale, abs(value))
    }
    if (scale == 0.0) {
        return [0.0, 1.0]
    }
    if (scale.isNaN() || scale.isInf()) {
        throw IllegalArgumentException("Rough curve bounds are not finite")
    }
    let fixedScale = scale
    let q = Array<Float64>(4, {i => values[i] / fixedScale})
    return roughPortCuts(-q[0] + 3.0 * q[1] - 3.0 * q[2] + q[3], 3.0 * q[0] - 6.0 * q[1] + 3.0 * q[2],
        -3.0 * q[0] + 3.0 * q[1])
}
// Tight fill-box geometry for transform-origin, distinct from the conservative
// control hull used to reserve viewBox/graph ink. Same Rough command domain.
protected func mermaidRoughCurveBounds(path: MermaidCurvePath,
    matrix!: MermaidAffineTransform = MermaidAffineTransform()): GraphNodeBox {
    var left = Float64.Inf;
    var top = Float64.Inf;
    var right = -Float64.Inf
    var bottom = -Float64.Inf
    let points = ArrayList<GraphPoint>()
    let transform = {
        p: GraphPoint =>
            let q = matrix.point(p.x, p.y);
            GraphPoint(q[0], q[1])
    }
    var at = GraphPoint(0.0, 0.0);
    var first = at
    for (command in path.commands) {
        match (command) {
            case MermaidCurveCommand.Move(value) =>
                at = value
                first = value
            case MermaidCurveCommand.Line(value) =>
                points.add(transform(at));
                points.add(transform(value));
                at = value
            case MermaidCurveCommand.Cubic(a, b, end) =>
                let control = [transform(at), transform(a), transform(b), transform(end)]
                for (axis in [true, false]) {
                    for (t in roughBoundsAxisCuts(control, axis)) {
                        points.add(roughPortCubicAt(control, t))
                    }
                }
                at = end
            case MermaidCurveCommand.Close =>
                points.add(transform(at));
                points.add(transform(first));
                at = first
            case _ => throw IllegalArgumentException("Unexpected non-Rough command in rough bounds")
        }
    }
    if (points.isEmpty()) {
        return GraphNodeBox(0.0, 0.0, 0.0, 0.0)
    }
    for (p in points) {
        left = min(left, p.x)
        top = min(top, p.y)
        right = max(right, p.x)
        bottom = max(bottom, p.y)
    }
    return GraphNodeBox(left, top, right - left, bottom - top)
}
