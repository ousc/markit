package mermaid4cj.svg

import std.collection.{ArrayList, HashMap}
import std.sort.sort
import std.math.{abs, sqrt, acos, sin}
import mermaid4cj.layout.{GraphPoint, GraphNodeBox, GraphRoute, GraphHop, GraphHopKind}
import mermaid4cj.core.mermaidJsNumberString

// Cangjie scalar adaptation of the fixed runtime d3-shape3.2.1 curve factories.
// Source/license SHA are recorded in24/curve-attribution/manifest.json.
// Commands are transient drawing geometry, not a second graph or source AST.
protected enum MermaidCurveCommand {
    Move(GraphPoint)
    | Line(GraphPoint)
    | Cubic(GraphPoint, GraphPoint, GraphPoint)
    | Quadratic(GraphPoint, GraphPoint)
    | CircularArc(Float64, Bool, GraphPoint)
    | Close
}

protected class MermaidCurvePath {
    protected let commands = ArrayList<MermaidCurveCommand>()
    protected var finite = true
    private var left = Float64.Inf
    private var top = Float64.Inf
    private var right = -Float64.Inf
    private var bottom = -Float64.Inf
    private func reserve(point: GraphPoint): Unit {
        if (point.x.isInf() || point.y.isInf() || point.x.isNaN() || point.y.isNaN()) {
            finite = false
            return
        }
        left = min(left, point.x)
        top = min(top, point.y)
        right = max(right, point.x)
        bottom = max(bottom, point.y)
    }
    protected func move(point: GraphPoint): Unit {
        reserve(point);
        commands.add(MermaidCurveCommand.Move(point))
    }
    protected func line(point: GraphPoint): Unit {
        reserve(point);
        commands.add(MermaidCurveCommand.Line(point))
    }
    protected func cubic(a: GraphPoint, b: GraphPoint, end: GraphPoint): Unit {
        reserve(a);
        reserve(b);
        reserve(end);
        commands.add(MermaidCurveCommand.Cubic(a, b, end))
    }
    protected func quadratic(control: GraphPoint, end: GraphPoint): Unit {
        reserve(control);
        reserve(end);
        commands.add(MermaidCurveCommand.Quadratic(control, end))
    }
    protected func circularArc(center: GraphPoint, radius: Float64, clockwise: Bool, end: GraphPoint): Unit {
        if (radius < 0.0 || radius.isNaN() || radius.isInf()) {
            finite = false
            return
        }
        // Conservative exact circle extents include every possible half-arc;
        // bounds already use control hulls for other command kinds.
        reserve(GraphPoint(center.x - radius, center.y - radius))
        reserve(GraphPoint(center.x + radius, center.y + radius))
        reserve(end)
        commands.add(MermaidCurveCommand.CircularArc(radius, clockwise, end))
    }
    protected func snapshot(): MermaidCurvePath {
        let out = MermaidCurvePath()
        out.finite = finite
        out.left = left
        out.top = top
        out.right = right
        out.bottom = bottom
        for (command in commands) {
            out.commands.add(command)
        }
        return out
    }
    protected prop bounds: GraphNodeBox {
        get() {
            return if (commands.isEmpty()) {
                GraphNodeBox(0.0, 0.0, 0.0, 0.0)
            } else {
                GraphNodeBox(left, top, right - left, bottom - top)
            }
        }
    }
    protected func svg(routePairs!: Bool = false, orthogonalLines!: Bool = false): String {
        let b = StringBuilder()
        var previous: ?GraphPoint = None
        for (command in commands) {
            match (command) {
                case MermaidCurveCommand.Move(point) =>
                    b.append("M");
                    mermaidCurveSvgPoint(b, point, routePairs)
                    previous = Some(point)
                case MermaidCurveCommand.Line(point) =>
                    if (let Some(start) <- previous && orthogonalLines && start.x == point.x) {
                        b.append("V" + svgRouteCoordinate(point.y))
                    } else if (let Some(start) <- previous && orthogonalLines && start.y == point.y) {
                        b.append("H" + svgRouteCoordinate(point.x))
                    } else {
                        b.append("L")
                        mermaidCurveSvgPoint(b, point, routePairs)
                    }
                    previous = Some(point)
                case MermaidCurveCommand.Cubic(a, c, end) =>
                    b.append("C");
                    mermaidCurveSvgPoint(b, a, routePairs);
                    b.append(" ")
                    mermaidCurveSvgPoint(b, c, routePairs);
                    b.append(" ");
                    mermaidCurveSvgPoint(b, end, routePairs)
                    previous = Some(end)
                case MermaidCurveCommand.Quadratic(control, end) =>
                    b.append("Q");
                    mermaidCurveSvgPoint(b, control, routePairs);
                    b.append(" ");
                    mermaidCurveSvgPoint(b, end, routePairs)
                    previous = Some(end)
                case MermaidCurveCommand.CircularArc(radius, clockwise, end) =>
                    b.append("A" + mermaidJsNumberString(radius) + " " + mermaidJsNumberString(radius))
                    b.append(if (clockwise) {
                        " 0 0 1 "
                    } else {
                        " 0 0 0 "
                    })
                    mermaidCurveSvgPoint(b, end, false)
                    previous = Some(end)
                case MermaidCurveCommand.Close =>
                    b.append("Z")
                    previous = None
            }
        }
        return b.toString()
    }
}

private func mermaidCurveSvgPoint(out: StringBuilder, point: GraphPoint, routePairs: Bool): Unit {
    if (routePairs) {
        out.append(svgRouteCoordinate(point.x))
        out.append(",")
        out.append(svgRouteCoordinate(point.y))
    } else {
        out.append(mermaidJsNumberString(point.x))
        out.append(" ")
        out.append(mermaidJsNumberString(point.y))
    }
}

private func mermaidCurveBlend(a: GraphPoint, b: GraphPoint, t: Float64): GraphPoint {
    return GraphPoint(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
}

private func mermaidCurveBasis(out: MermaidCurvePath, p: Array<GraphPoint>): Unit {
    out.move(p[0])
    if (p.size == 1) {
        out.commands.add(MermaidCurveCommand.Close);
        return
    }
    if (p.size == 2) {
        out.line(p[1]);
        return
    }
    out.line(GraphPoint((5.0 * p[0].x + p[1].x) / 6.0, (5.0 * p[0].y + p[1].y) / 6.0))
    for (i in 2..p.size + 1) {
        let a = p[i - 2];
        let b = p[i - 1]
        let c = p[min(i, p.size - 1)]
        out.cubic(GraphPoint((2.0 * a.x + b.x) / 3.0, (2.0 * a.y + b.y) / 3.0),
            GraphPoint((a.x + 2.0 * b.x) / 3.0, (a.y + 2.0 * b.y) / 3.0),
            GraphPoint((a.x + 4.0 * b.x + c.x) / 6.0, (a.y + 4.0 * b.y + c.y) / 6.0))
    }
    out.line(p[p.size - 1])
}

private func mermaidCurveCardinal(out: MermaidCurvePath, p: Array<GraphPoint>, catmull: Bool): Unit {
    out.move(p[0])
    if (p.size == 1) {
        out.commands.add(MermaidCurveCommand.Close);
        return
    }
    if (p.size == 2) {
        out.line(p[1]);
        return
    }
    for (i in 0..p.size - 1) {
        let a = p[if (i == 0) {
                0
            } else {
                i - 1
            }]
        let b = p[i];
        let c = p[i + 1];
        let d = p[min(i + 2, p.size - 1)]
        var first = b;
        var second = c
        if (!catmull) {
            if (i > 0) {
                first = GraphPoint(b.x + (c.x - a.x) / 6.0, b.y + (c.y - a.y) / 6.0)
            }
            if (i + 2 < p.size) {
                second = GraphPoint(c.x + (b.x - d.x) / 6.0, c.y + (b.y - d.y) / 6.0)
            }
        } else {
            // alpha0.5: _lXX_2a is Euclidean distance, _lXX_a its square root.
            let ab2 = sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y))
            let bc2 = sqrt((b.x - c.x) * (b.x - c.x) + (b.y - c.y) * (b.y - c.y))
            let cd2 = sqrt((c.x - d.x) * (c.x - d.x) + (c.y - d.y) * (c.y - d.y))
            let ab = sqrt(ab2);
            let bc = sqrt(bc2);
            let cd = sqrt(cd2)
            if (ab > 1.0e-6) {
                let coefficient = 2.0 * ab2 + 3.0 * ab * bc + bc2
                let denominator = 3.0 * ab * (ab + bc)
                first = GraphPoint((b.x * coefficient - a.x * bc2 + c.x * ab2) / denominator,
                    (b.y * coefficient - a.y * bc2 + c.y * ab2) / denominator)
            }
            if (cd > 1.0e-6) {
                let coefficient = 2.0 * cd2 + 3.0 * cd * bc + bc2
                let denominator = 3.0 * cd * (cd + bc)
                second = GraphPoint((c.x * coefficient + b.x * cd2 - d.x * bc2) / denominator,
                    (c.y * coefficient + b.y * cd2 - d.y * bc2) / denominator)
            }
        }
        out.cubic(first, second, c)
    }
}

private func mermaidCurveNaturalControls(x: Array<Float64>): (Array<Float64>, Array<Float64>) {
    let n = x.size - 1
    let a = Array<Float64>(n, {_ => 0.0});
    let b = Array<Float64>(n, {_ => 0.0})
    let r = Array<Float64>(n, {_ => 0.0})
    b[0] = 2.0
    r[0] = x[0] + 2.0 * x[1]
    for (i in 1..n - 1) {
        a[i] = 1.0
        b[i] = 4.0
        r[i] = 4.0 * x[i] + 2.0 * x[i + 1]
    }
    a[n - 1] = 2.0
    b[n - 1] = 7.0
    r[n - 1] = 8.0 * x[n - 1] + x[n]
    for (i in 1..n) {
        let m = a[i] / b[i - 1];
        b[i] -= m
        r[i] -= m * r[i - 1]
    }
    a[n - 1] = r[n - 1] / b[n - 1]
    var i = n - 1
    while (i > 0) {
        i--;
        a[i] = (r[i] - a[i + 1]) / b[i]
    }
    b[n - 1] = (x[n] + a[n - 1]) / 2.0
    for (j in 0..n - 1) {
        b[j] = 2.0 * x[j + 1] - a[j + 1]
    }
    return (a, b)
}

private func mermaidCurveNatural(out: MermaidCurvePath, p: Array<GraphPoint>): Unit {
    out.move(p[0])
    if (p.size == 1) {
        out.commands.add(MermaidCurveCommand.Close);
        return
    }
    if (p.size == 2) {
        out.line(p[1]);
        return
    }
    let (ax, bx) = mermaidCurveNaturalControls(Array<Float64>(p.size, {i => p[i].x}))
    let (ay, by) = mermaidCurveNaturalControls(Array<Float64>(p.size, {i => p[i].y}))
    for (i in 0..p.size - 1) {
        out.cubic(GraphPoint(ax[i], ay[i]), GraphPoint(bx[i], by[i]), p[i + 1])
    }
}

private func mermaidCurveSign(value: Float64): Float64 {
    return if (value < 0.0) {
        -1.0
    } else {
        1.0
    }
}

private func mermaidCurveSlope3(a: GraphPoint, b: GraphPoint, c: GraphPoint): Float64 {
    let h0 = b.x - a.x;
    let h1 = c.x - b.x
    let denominator0 = if (h0 != 0.0) {
        h0
    } else if (h1 < 0.0) {
        -0.0
    } else {
        0.0
    }
    let denominator1 = if (h1 != 0.0) {
        h1
    } else if (h0 < 0.0) {
        -0.0
    } else {
        0.0
    }
    let s0 = (b.y - a.y) / denominator0;
    let s1 = (c.y - b.y) / denominator1
    let average = (s0 * h1 + s1 * h0) / (h0 + h1)
    if (s0.isNaN() || s1.isNaN() || average.isNaN()) {
        return 0.0
    }
    let value = (mermaidCurveSign(s0) + mermaidCurveSign(s1)) * min(min(abs(s0), abs(s1)), 0.5 * abs(average))
    return if (value.isNaN() || value == 0.0) {
        0.0
    } else {
        value
    }
}

private func mermaidCurveSlope2(a: GraphPoint, b: GraphPoint, slope: Float64): Float64 {
    let h = b.x - a.x
    return if (h != 0.0) {
        (3.0 * (b.y - a.y) / h - slope) / 2.0
    } else {
        slope
    }
}

private func mermaidCurveMonotone(out: MermaidCurvePath, input: Array<GraphPoint>, reflect: Bool): Unit {
    let unique = ArrayList<GraphPoint>()
    for (point in input) {
        let next = if (reflect) {
            GraphPoint(point.y, point.x)
        } else {
            point
        }
        if (unique.isEmpty() || unique[unique.size - 1].x != next.x || unique[unique.size - 1].y != next.y) {
            unique.add(next)
        }
    }
    let p = unique.toArray()
    let projected = {
        point: GraphPoint => if (reflect) {
            GraphPoint(point.y, point.x)
        } else {
            point
        }
    }
    out.move(projected(p[0]))
    if (p.size == 1) {
        out.commands.add(MermaidCurveCommand.Close);
        return
    }
    if (p.size == 2) {
        out.line(projected(p[1]));
        return
    }
    let slopes = Array<Float64>(p.size, {_ => 0.0})
    for (i in 1..p.size - 1) {
        slopes[i] = mermaidCurveSlope3(p[i - 1], p[i], p[i + 1])
    }
    slopes[0] = mermaidCurveSlope2(p[0], p[1], slopes[1])
    slopes[p.size - 1] = mermaidCurveSlope2(p[p.size - 2], p[p.size - 1], slopes[p.size - 2])
    for (i in 0..p.size - 1) {
        let a = p[i];
        let b = p[i + 1];
        let dx = (b.x - a.x) / 3.0
        out.cubic(projected(GraphPoint(a.x + dx, a.y + dx * slopes[i])),
            projected(GraphPoint(b.x - dx, b.y - dx * slopes[i + 1])), projected(b))
    }
}

// Fixed Mermaid edges.js generateRoundedPath(...,5), retaining its angle and
// half-leg bounds. It is separate from the d3 spline enum factories.
private func mermaidCurveRounded(out: MermaidCurvePath, p: Array<GraphPoint>): Unit {
    if (p.size < 2) {
        return
    }
    out.move(p[0])
    for (i in 1..p.size - 1) {
        let a = p[i - 1];
        let b = p[i];
        let c = p[i + 1]
        let dx1 = b.x - a.x;
        let dy1 = b.y - a.y
        let dx2 = c.x - b.x;
        let dy2 = c.y - b.y
        let l1 = sqrt(dx1 * dx1 + dy1 * dy1);
        let l2 = sqrt(dx2 * dx2 + dy2 * dy2)
        if (l1 < 1.0e-5 || l2 < 1.0e-5) {
            out.line(b);
            continue
        }
        let nx1 = dx1 / l1;
        let ny1 = dy1 / l1
        let nx2 = dx2 / l2;
        let ny2 = dy2 / l2
        let angle = acos(max(-1.0, min(1.0, nx1 * nx2 + ny1 * ny2)))
        if (angle < 1.0e-5 || abs(3.141592653589793 - angle) < 1.0e-5) {
            out.line(b);
            continue
        }
        let cut = min(min(5.0 / sin(angle / 2.0), l1 / 2.0), l2 / 2.0)
        out.line(GraphPoint(b.x - nx1 * cut, b.y - ny1 * cut))
        out.quadratic(b, GraphPoint(b.x + nx2 * cut, b.y + ny2 * cut))
    }
    out.line(p[p.size - 1])
}

protected func mermaidCurvePath(points: Array<GraphPoint>, curve: String): MermaidCurvePath {
    let out = MermaidCurvePath()
    if (points.isEmpty()) {
        return out
    }
    match (curve) {
        case "basis" => mermaidCurveBasis(out, points)
        case "rounded" => mermaidCurveRounded(out, points)
        case "cardinal" => mermaidCurveCardinal(out, points, false)
        case "catmullRom" => mermaidCurveCardinal(out, points, true)
        case "natural" => mermaidCurveNatural(out, points)
        case "monotoneX" => mermaidCurveMonotone(out, points, false)
        case "monotoneY" => mermaidCurveMonotone(out, points, true)
        case _ =>
            out.move(points[0])
            for (i in 1..points.size) {
                let a = points[i - 1];
                let b = points[i]
                match (curve) {
                    case "bumpX" => out.cubic(GraphPoint((a.x + b.x) / 2.0, a.y), GraphPoint((a.x + b.x) / 2.0, b.y), b)
                    case "bumpY" => out.cubic(GraphPoint(a.x, (a.y + b.y) / 2.0), GraphPoint(b.x, (a.y + b.y) / 2.0), b)
                    case "stepBefore" =>
                        out.line(GraphPoint(a.x, b.y));
                        out.line(b)
                    case "stepAfter" =>
                        out.line(GraphPoint(b.x, a.y));
                        out.line(b)
                    case "step" =>
                        out.line(GraphPoint((a.x + b.x) / 2.0, a.y));
                        out.line(GraphPoint((a.x + b.x) / 2.0, b.y))
                        if (i == points.size - 1) {
                            out.line(b)
                        }
                    case _ => out.line(b)
                }
            }
            if (points.size == 1) {
                out.commands.add(MermaidCurveCommand.Close)
            }
    }
    return out
}

private class MermaidCurveCorner {
    MermaidCurveCorner(let before: GraphPoint, let control: GraphPoint, let after: GraphPoint, let cut: Float64) {}
}

private func mermaidCurveCorner(a: GraphPoint, b: GraphPoint, c: GraphPoint): ?MermaidCurveCorner {
    let dx1 = b.x - a.x;
    let dy1 = b.y - a.y;
    let dx2 = c.x - b.x;
    let dy2 = c.y - b.y
    let l1 = sqrt(dx1 * dx1 + dy1 * dy1);
    let l2 = sqrt(dx2 * dx2 + dy2 * dy2)
    if (l1 < 1e-5 || l2 < 1e-5) {
        return None<MermaidCurveCorner>
    }
    let nx1 = dx1 / l1;
    let ny1 = dy1 / l1;
    let nx2 = dx2 / l2;
    let ny2 = dy2 / l2
    let angle = acos(max(-1.0, min(1.0, nx1 * nx2 + ny1 * ny2)))
    if (angle < 1e-5 || abs(3.141592653589793 - angle) < 1e-5) {
        return None<MermaidCurveCorner>
    }
    let cut = min(min(5.0 / sin(angle / 2.0), l1 / 2.0), l2 / 2.0)
    return MermaidCurveCorner(GraphPoint(b.x - nx1 * cut, b.y - ny1 * cut), b, GraphPoint(b.x + nx2 * cut, b.y + ny2 *
        cut), cut)
}

private class MermaidCurveJump {
    let center: GraphPoint
    let d: Float64
    let original: Float64
    var radius: Float64
    let kind: GraphHopKind
    let index: Int64
    MermaidCurveJump(center: GraphPoint, d: Float64, radius: Float64, kind: GraphHopKind, index: Int64) {
        this.center = center
        this.d = d
        this.radius = radius
        this.original = radius
        this.kind = kind
        this.index = index
    }
}

// Paint existing07 indexed crossings only. Detection, ownership and endpoints
// stay in the graph core; no second graph and no DOM/source reinspection.
// Fixed lineJump.ts leaves unsupported smoothed curves unchanged.
protected func mermaidCurveRoute(route: GraphRoute, curve: String): MermaidCurvePath {
    if (route.hops.isEmpty() || !["linear", "rounded", "step", "stepBefore", "stepAfter", ""].contains(curve)) {
        return mermaidCurvePath(route.points, curve)
    }
    let out = MermaidCurvePath();
    let points = route.points
    if (points.size < 2) {
        return out
    }
    let bySegment = HashMap<Int64, ArrayList<MermaidCurveJump>>()
    for (i in 0..route.hops.size) {
        let hop = route.hops[i]
        if (hop.segment < 0 || hop.segment + 1 >= points.size) {
            continue
        }
        let a = points[hop.segment];
        let b = points[hop.segment + 1]
        let dx = b.x - a.x;
        let dy = b.y - a.y;
        let length = sqrt(dx * dx + dy * dy)
        let d = if (length == 0.0) {
            0.0
        } else {
            ((hop.center.x - a.x) * dx + (hop.center.y - a.y) * dy) / length
        }
        if (!bySegment.contains(hop.segment)) {
            bySegment[hop.segment] = ArrayList<MermaidCurveJump>()
        }
        bySegment[hop.segment].add(MermaidCurveJump(hop.center, d, hop.radius, hop.kind, i))
    }
    out.move(points[0])
    for (i in 0..points.size - 1) {
        let a = points[i];
        let b = points[i + 1];
        let dx = b.x - a.x;
        let dy = b.y - a.y
        let length = sqrt(dx * dx + dy * dy);
        let ux = if (length == 0.0) {
            0.0
        } else {
            dx / length
        };
        let uy = if (length == 0.0) {
            0.0
        } else {
            dy / length
        }
        let entering = if (curve == "rounded" && i > 0) {
            mermaidCurveCorner(points[i - 1], a, b)
        } else {
            None<MermaidCurveCorner>
        }
        let leaving = if (curve == "rounded" && i + 2 < points.size) {
            mermaidCurveCorner(a, b, points[i + 2])
        } else {
            None<MermaidCurveCorner>
        }
        let consumed = entering.map({c => c.cut}).getOrDefault({=> 0.0})
        let stop = length - leaving.map({c => c.cut}).getOrDefault({=> 0.0})
        let candidates = bySegment.get(i).getOrDefault({=> ArrayList<MermaidCurveJump>()})
        let sorted = candidates.toArray()
        sort(sorted, lessThan: {
            a, b => if (a.d == b.d) {
                a.index < b.index
            } else {
                a.d < b.d
            }
        })
        let useful = ArrayList<MermaidCurveJump>()
        for (jump in sorted) {
            jump.radius = min(jump.radius, min(jump.d - consumed, stop - jump.d) - 2.0)
            if (jump.radius >= jump.original * 0.6) {
                useful.add(jump)
            }
        }
        for (j in 1..useful.size) {
            let gap = useful[j].d - useful[j - 1].d
            if (useful[j].radius + useful[j - 1].radius > gap) {
                useful[j].radius = min(useful[j].radius, gap / 2.0)
                useful[j - 1].radius = min(useful[j - 1].radius, gap / 2.0)
            }
        }
        for (jump in useful) {
            if (jump.radius < jump.original * 0.6) {
                continue
            }
            let before = GraphPoint(jump.center.x - ux * jump.radius, jump.center.y - uy * jump.radius)
            let after = GraphPoint(jump.center.x + ux * jump.radius, jump.center.y + uy * jump.radius)
            out.line(before)
            match (jump.kind) {
                case GraphHopKind.Gap => out.move(after)
                case GraphHopKind.Arc =>
                    let sweep = if (abs(dx) >= abs(dy)) {
                        dx >= 0.0
                    } else {
                        dy >= 0.0
                    }
                    out.circularArc(jump.center, jump.radius, sweep, after)
            }
        }
        if (let Some(corner) <- leaving) {
            out.line(corner.before);
            out.quadratic(corner.control, corner.after)
        } else {
            out.line(b)
        }
    }
    return out
}
