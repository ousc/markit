package mermaid4cj.svg

import std.collection.ArrayList
import std.math.{abs, sqrt, sin, cos, ceil, floor, asin, tan, fmod}
import std.random.Random
import std.sort.sort
import mermaid4cj.layout.GraphPoint

// Numeric adaptation of fixed roughjs4.6.6 renderer/generator and
// hachure-fill0.5.2 scan-line algorithm. Transient drawing commands only.
protected class MermaidRoughDrawable {
    protected MermaidRoughDrawable(protected let outline: MermaidCurvePath, protected let fill: MermaidCurvePath,
        protected let solid: Bool) {}
}

private class MermaidRoughRandom {
    private var seed: Float64
    private let fallback = Random()
    MermaidRoughRandom(value: Float64) {
        seed = value
    }
    func next(): Float64 {
        if (seed != 0.0 && !seed.isNaN() && !seed.isInf()) {
            // JS Math.imul keeps the low32 bits; the final mask takes low31.
            // Reduce before the safe Int64 conversion, including fractional seeds.
            let raw = if (seed < 0.0) {
                -floor(-seed)
            } else {
                floor(seed)
            }
            let wrapped = fmod(raw, 4294967296.0)
            let integer = Int64(wrapped)
            let bits = (integer * 48271) & 4294967295
            seed = Float64(if (bits >= 2147483648) {
                bits - 4294967296
            } else {
                bits
            })
            return Float64(bits & 2147483647) / 2147483648.0
        }
        return fallback.nextFloat64()
    }
}

private class MermaidRoughState {
    private let random: MermaidRoughRandom
    let seed: Float64
    let roughness: Float64
    let maxOffset: Float64
    let bowing: Float64
    let tightness: Float64
    let curveFitting: Float64
    let steps: Float64
    let preserve: Bool
    let single: Bool
    let singleFill: Bool
    MermaidRoughState(seed: Float64, roughness: Float64, maxOffset: Float64, bowing: Float64, tightness: Float64,
        curveFitting: Float64, steps: Float64, preserve: Bool, single: Bool, singleFill: Bool,
        randomOverride!: ?MermaidRoughRandom = None<MermaidRoughRandom>) {
        this.seed = seed
        this.roughness = roughness
        this.maxOffset = maxOffset
        this.bowing = bowing
        this.tightness = tightness
        this.curveFitting = curveFitting
        this.steps = steps
        this.preserve = preserve
        this.single = single
        this.singleFill = singleFill
        random = randomOverride.getOrDefault({=> MermaidRoughRandom(seed)})
    }
    func fillPathState(): MermaidRoughState {
        return MermaidRoughState(seed, if (roughness == 0.0) {
            0.0
        } else {
            roughness + 0.8
        }, maxOffset, bowing, tightness, curveFitting, steps, preserve, true, singleFill, randomOverride: random)
    }
    func cloneNextSeed(): MermaidRoughState {
        return MermaidRoughState(if (seed != 0.0) {
            seed + 1.0
        } else {
            0.0
        }, roughness, maxOffset, bowing, tightness, curveFitting, steps, preserve, single, singleFill)
    }
    func next(): Float64 {
        return random.next()
    }
    func offset(minimum: Float64, maximum: Float64, gain!: Float64 = 1.0): Float64 {
        return roughness * gain * ((next() * (maximum - minimum)) + minimum)
    }
    func symmetric(value: Float64, gain!: Float64 = 1.0): Float64 {
        return offset(-value, value, gain: gain)
    }
    func line(path: MermaidCurvePath, first: GraphPoint, last: GraphPoint, overlay: Bool): Unit {
        let dx = last.x - first.x;
        let dy = last.y - first.y
        let lengthSquared = dx * dx + dy * dy;
        let length = sqrt(lengthSquared)
        let gain = if (length < 200.0) {
            1.0
        } else if (length > 500.0) {
            0.4
        } else {
            -0.0016668 * length + 1.233334
        }
        let fullOffset = if (maxOffset * maxOffset * 100.0 > lengthSquared) {
            length / 10.0
        } else {
            maxOffset
        }
        let offset = if (overlay) {
            fullOffset / 2.0
        } else {
            fullOffset
        }
        let diverge = 0.2 + next() * 0.2
        let mx = symmetric(bowing * maxOffset * dy / 200.0, gain: gain)
        let my = symmetric(bowing * maxOffset * -dx / 200.0, gain: gain)
        let startX = first.x + if (preserve) {
            0.0
        } else {
            symmetric(offset, gain: gain)
        }
        let startY = first.y + if (preserve) {
            0.0
        } else {
            symmetric(offset, gain: gain)
        }
        path.move(GraphPoint(startX, startY))
        let a = GraphPoint(mx + first.x + dx * diverge + symmetric(offset, gain: gain),
            my + first.y + dy * diverge + symmetric(offset, gain: gain))
        let b = GraphPoint(mx + first.x + 2.0 * dx * diverge + symmetric(offset, gain: gain),
            my + first.y + 2.0 * dy * diverge + symmetric(offset, gain: gain))
        let endX = last.x + if (preserve) {
            0.0
        } else {
            symmetric(offset, gain: gain)
        }
        let endY = last.y + if (preserve) {
            0.0
        } else {
            symmetric(offset, gain: gain)
        }
        path.cubic(a, b, GraphPoint(endX, endY))
    }
    func doubleLine(path: MermaidCurvePath, first: GraphPoint, last: GraphPoint, filling!: Bool = false): Unit {
        line(path, first, last, false)
        if (!(if (filling) {
            singleFill
        } else {
            single
        })) {
            line(path, first, last, true)
        }
    }
    func polygon(points: Array<GraphPoint>, close: Bool): MermaidCurvePath {
        let path = MermaidCurvePath()
        for (i in 1..points.size) {
            doubleLine(path, points[i - 1], points[i])
        }
        if (close && points.size > 2) {
            doubleLine(path, points[points.size - 1], points[0])
        }
        return path
    }
    func bezier(path: MermaidCurvePath, current: GraphPoint, first: GraphPoint, second: GraphPoint, end: GraphPoint): Unit {
        let base = if (maxOffset != 0.0) {
            maxOffset
        } else {
            1.0
        }
        for (i in 0..(if (single) {
            1
        } else {
            2
        })) {
            if (i == 0) {
                path.move(current)
            } else {
                path.move(GraphPoint(current.x + if (preserve) {
                    0.0
                } else {
                    symmetric(base)
                }, current.y + if (preserve) {
                    0.0
                } else {
                    symmetric(base)
                }))
            }
            let amount = base + if (i == 0) {
                0.0
            } else {
                0.3
            }
            // Upstream evaluates the randomized endpoint before the controls.
            let endpoint = if (preserve) {
                end
            } else {
                GraphPoint(end.x + symmetric(amount), end.y + symmetric(amount))
            }
            path.cubic(GraphPoint(first.x + symmetric(amount), first.y + symmetric(amount)),
                GraphPoint(second.x + symmetric(amount), second.y + symmetric(amount)), endpoint)
        }
    }
    func curve(points: Array<GraphPoint>): MermaidCurvePath {
        let path = MermaidCurvePath();
        let s = 1.0 - tightness
        if (points.size > 3) {
            path.move(points[1])
            for (i in 1..points.size - 2) {
                path.cubic(
                    GraphPoint(points[i].x + (s * points[i + 1].x - s * points[i - 1].x) / 6.0,
                        points[i].y + (s * points[i + 1].y - s * points[i - 1].y) / 6.0),
                    GraphPoint(points[i + 1].x + (s * points[i].x - s * points[i + 2].x) / 6.0,
                        points[i + 1].y + (s * points[i].y - s * points[i + 2].y) / 6.0), points[i + 1])
            }
        } else if (points.size == 3) {
            path.move(points[1]);
            path.cubic(points[1], points[2], points[2])
        } else if (points.size == 2) {
            line(path, points[0], points[1], true)
        }
        return path
    }
    func ellipsePoints(increment: Float64, cx: Float64, cy: Float64, rx: Float64, ry: Float64, amount: Float64,
        overlap: Float64): (Array<GraphPoint>, Array<GraphPoint>) {
        let all = ArrayList<GraphPoint>();
        let core = ArrayList<GraphPoint>()
        let pi = 3.141592653589793
        if (roughness == 0.0) {
            let step = increment / 4.0
            all.add(GraphPoint(cx + rx * cos(-step), cy + ry * sin(-step)))
            var angle = 0.0
            while (angle <= pi * 2.0) {
                let p = GraphPoint(cx + rx * cos(angle), cy + ry * sin(angle))
                core.add(p);
                all.add(p);
                angle += step
            }
            all.add(GraphPoint(cx + rx, cy));
            all.add(GraphPoint(cx + rx * cos(step), cy + ry * sin(step)))
        } else {
            let rad = symmetric(0.5) - pi / 2.0
            all.add(
                GraphPoint(symmetric(amount) + cx + 0.9 * rx * cos(rad - increment),
                    symmetric(amount) + cy + 0.9 * ry * sin(rad - increment)))
            var angle = rad
            while (angle < pi * 2.0 + rad - 0.01) {
                let p = GraphPoint(symmetric(amount) + cx + rx * cos(angle), symmetric(amount) + cy + ry * sin(angle))
                core.add(p);
                all.add(p);
                angle += increment
            }
            all.add(
                GraphPoint(symmetric(amount) + cx + rx * cos(rad + pi * 2.0 + overlap * 0.5),
                    symmetric(amount) + cy + ry * sin(rad + pi * 2.0 + overlap * 0.5)))
            all.add(
                GraphPoint(symmetric(amount) + cx + 0.98 * rx * cos(rad + overlap),
                    symmetric(amount) + cy + 0.98 * ry * sin(rad + overlap)))
            all.add(
                GraphPoint(symmetric(amount) + cx + 0.9 * rx * cos(rad + overlap * 0.5),
                    symmetric(amount) + cy + 0.9 * ry * sin(rad + overlap * 0.5)))
        }
        return (all.toArray(), core.toArray())
    }
}

private class MermaidHachureEdge {
    let minimum: Float64
    let maximum: Float64
    var x: Float64
    let slope: Float64
    let index: Int64
    MermaidHachureEdge(a: GraphPoint, b: GraphPoint, index: Int64) {
        minimum = min(a.y, b.y)
        maximum = max(a.y, b.y)
        x = if (minimum == a.y) {
            a.x
        } else {
            b.x
        }
        slope = (b.x - a.x) / (b.y - a.y)
        this.index = index
    }
}

private func mermaidRoughRotate(p: GraphPoint, degrees: Float64): GraphPoint {
    let angle = 3.141592653589793 / 180.0 * degrees
    return GraphPoint(p.x * cos(angle) - p.y * sin(angle), p.x * sin(angle) + p.y * cos(angle))
}

private func mermaidRoughAppend(target: MermaidCurvePath, value: MermaidCurvePath): Unit {
    for (op in value.commands) {
        match (op) {
            case MermaidCurveCommand.Move(p) => target.move(p)
            case MermaidCurveCommand.Line(p) => target.line(p)
            case MermaidCurveCommand.Cubic(a, b, p) => target.cubic(a, b, p)
            case MermaidCurveCommand.Quadratic(a, p) => target.quadratic(a, p)
            case MermaidCurveCommand.Close => target.commands.add(MermaidCurveCommand.Close)
            case MermaidCurveCommand.CircularArc(_, _, _) => throw IllegalStateException(
                "Rough operation set must contain normalized commands")
        }
    }
}

// Each drawable starts with its own RNG exactly as RoughGenerator._o. Nonzero
// seeds are repeatable; seed0 uses the host RNG, matching upstream's unseeded API.
protected class MermaidRoughShape {
    protected let seed: Float64
    protected let roughness: Float64
    protected let strokeWidth: Float64
    protected let hachureAngle: Float64
    protected let hachureGap: Float64
    protected let fillSolid: Bool
    protected let single: Bool
    protected let singleFill: Bool
    protected MermaidRoughShape(seed!: Float64 = 0.0, roughness!: Float64 = 0.7, strokeWidth!: Float64 = 1.3,
        hachureAngle!: Float64 = -41.0, hachureGap!: Float64 = 1.5, fillSolid!: Bool = false, single!: Bool = false,
        singleFill!: Bool = false) {
        this.seed = seed
        this.roughness = roughness
        this.strokeWidth = strokeWidth
        this.hachureAngle = hachureAngle
        this.hachureGap = hachureGap
        this.fillSolid = fillSolid
        this.single = single
        this.singleFill = singleFill
    }
    private func state(): MermaidRoughState {
        return MermaidRoughState(seed, roughness, 2.0, 1.0, 0.0, 0.95, 9.0, false, single, singleFill)
    }
    private func fill(polygons: Array<Array<GraphPoint>>, options: MermaidRoughState): MermaidCurvePath {
        let path = MermaidCurvePath()
        if (fillSolid) {
            for (points in polygons) {
                if (points.size > 2) {
                    for (i in 0..points.size) {
                        let p = GraphPoint(points[i].x + options.symmetric(options.maxOffset),
                            points[i].y + options.symmetric(options.maxOffset))
                        if (i == 0) {
                            path.move(p)
                        } else {
                            path.line(p)
                        }
                    }
                }
            }
            return path
        }
        let angle = hachureAngle + 90.0
        let roundedGap = floor(max(if (hachureGap < 0.0) {
            strokeWidth * 4.0
        } else {
            hachureGap
        }, 0.1) + 0.5)
        let gap = max(roundedGap, 0.1)
        var skip = 1.0
        if (roughness >= 1.0) {
            let draw = options.next()
            if ((if (draw == 0.0) {
                options.next()
            } else {
                draw
            }) > 0.7 && roundedGap != 0.0) {
                skip = roundedGap
            }
        }
        let edges = ArrayList<MermaidHachureEdge>()
        for (points in polygons) {
            if (points.size > 2) {
                let rotated = Array<GraphPoint>(points.size, {i => mermaidRoughRotate(points[i], angle)})
                for (i in 0..rotated.size) {
                    let a = rotated[i];
                    let b = rotated[(i + 1) % rotated.size]
                    if (a.y != b.y) {
                        edges.add(MermaidHachureEdge(a, b, edges.size))
                    }
                }
            }
        }
        let sorted = edges.toArray()
        sort(sorted, lessThan: {
            a, b => if (a.minimum != b.minimum) {
                a.minimum < b.minimum
            } else if (a.x != b.x) {
                a.x < b.x
            } else if (a.maximum != b.maximum) {
                a.maximum < b.maximum
            } else {
                a.index < b.index
            }
        })
        if (sorted.isEmpty()) {
            return path
        }
        let active = ArrayList<MermaidHachureEdge>()
        var next: Int64 = 0;
        var iteration: Int64 = 0;
        var y = sorted[0].minimum
        while (!active.isEmpty() || next < sorted.size) {
            while (next < sorted.size && sorted[next].minimum <= y) {
                active.add(sorted[next]);
                next++
            }
            var i = active.size
            while (i > 0) {
                i--;
                if (active[i].maximum <= y) {
                    active.remove(at: i)
                }
            }
            let order = Array<Int64>(active.size, {i => i})
            sort(order, lessThan: {
                a, b => if (active[a].x != active[b].x) {
                    active[a].x < active[b].x
                } else {
                    a < b
                }
            })
            let ordered = Array<MermaidHachureEdge>(order.size, {i => active[order[i]]})
            active.clear()
            for (edge in ordered) {
                active.add(edge)
            }
            if (skip != 1.0 || fmod(Float64(iteration), max(gap, 0.1)) == 0.0) {
                var pair: Int64 = 0
                while (pair + 1 < ordered.size) {
                    let a = mermaidRoughRotate(GraphPoint(floor(ordered[pair].x + 0.5), y), -angle)
                    let b = mermaidRoughRotate(GraphPoint(floor(ordered[pair + 1].x + 0.5), y), -angle)
                    options.doubleLine(path, a, b, filling: true);
                    pair += 2
                }
            }
            let nextY = y + skip
            if (nextY <= y || nextY.isNaN() || nextY.isInf()) {
                throw IllegalArgumentException("Rough fill scan has no finite representable progress")
            }
            y = nextY
            for (edge in active) {
                edge.x += skip * edge.slope
            }
            iteration++
        }
        return path
    }
    protected func polygon(points: Array<GraphPoint>, filled!: Bool = true, closed!: Bool = true): MermaidRoughDrawable {
        let options = state()
        let outline = options.polygon(points, closed)
        return MermaidRoughDrawable(outline, if (filled) {
            fill([points], options)
        } else {
            MermaidCurvePath()
        }, fillSolid)
    }
    protected func rectangle(x: Float64, y: Float64, width: Float64, height: Float64, filled!: Bool = true): MermaidRoughDrawable {
        return polygon([GraphPoint(x, y), GraphPoint(x + width, y), GraphPoint(x + width, y + height),
            GraphPoint(x, y + height)], filled: filled)
    }
    protected func ellipse(cx: Float64, cy: Float64, width: Float64, height: Float64, filled!: Bool = true): MermaidRoughDrawable {
        let options = state();
        let pi = 3.141592653589793
        let psq = sqrt(pi * 2.0 * sqrt(((width / 2.0) * (width / 2.0) + (height / 2.0) * (height / 2.0)) / 2.0))
        let increment = pi * 2.0 / ceil(max(options.steps, options.steps / sqrt(200.0) * psq))
        let rx = abs(width / 2.0) + options.symmetric(abs(width / 2.0) * (1.0 - options.curveFitting))
        let ry = abs(height / 2.0) + options.symmetric(abs(height / 2.0) * (1.0 - options.curveFitting))
        let overlapInner = options.offset(0.4, 1.0)
        let first = options.ellipsePoints(increment, cx, cy, rx, ry, 1.0, increment * options.offset(0.1, overlapInner))
        let outline = options.curve(first[0])
        if (!single && roughness != 0.0) {
            let second = options.ellipsePoints(increment, cx, cy, rx, ry, 1.5, 0.0)
            mermaidRoughAppend(outline, options.curve(second[0]))
        }
        let fillPath = if (!filled) {
            MermaidCurvePath()
        } else if (fillSolid) {
            let overlap = options.offset(0.4, 1.0)
            let points = options.ellipsePoints(increment, cx, cy, rx, ry, 1.0, increment * options.offset(0.1, overlap))
            let result = options.curve(points[0])
            if (!single && roughness != 0.0) {
                let second = options.ellipsePoints(increment, cx, cy, rx, ry, 1.5, 0.0)
                mermaidRoughAppend(result, options.curve(second[0]))
            }
            result
        } else {
            fill([first[1]], options)
        }
        return MermaidRoughDrawable(outline, fillPath, fillSolid)
    }
    private func strokePath(source: MermaidCurvePath, options: MermaidRoughState): MermaidCurvePath {
        let outline = MermaidCurvePath()
        var current = GraphPoint(0.0, 0.0);
        var first = current
        for (command in source.commands) {
            match (command) {
                case MermaidCurveCommand.Move(p) =>
                    current = p
                    first = p
                case MermaidCurveCommand.Line(p) =>
                    options.doubleLine(outline, current, p);
                    current = p
                case MermaidCurveCommand.Cubic(a, b, p) =>
                    options.bezier(outline, current, a, b, p);
                    current = p
                case MermaidCurveCommand.Quadratic(a, p) =>
                    options.bezier(outline, current,
                        GraphPoint(current.x + (a.x - current.x) * 2.0 / 3.0, current.y + (a.y - current.y) * 2.0 / 3.0),
                        GraphPoint(p.x + (a.x - p.x) * 2.0 / 3.0, p.y + (a.y - p.y) * 2.0 / 3.0), p);
                    current = p
                case MermaidCurveCommand.Close =>
                    options.doubleLine(outline, current, first);
                    current = first
                case MermaidCurveCommand.CircularArc(_, _, _) => throw IllegalStateException(
                    "Rough path must be normalized before stroke")
            }
        }
        return outline
    }
    protected func path(source: MermaidCurvePath, filled!: Bool = false): MermaidRoughDrawable {
        let options = state()
        let normalized = mermaidRoughNormalizeArcs(source)
        let contours = if (filled) {
            MermaidRoughPathPoints().collect(normalized, (1.0 + roughness) / 2.0)
        } else {
            Array<Array<GraphPoint>>()
        }
        let outline = strokePath(normalized, options)
        var paint = MermaidCurvePath()
        if (filled) {
            if (fillSolid && contours.size == 1) {
                let shape = strokePath(normalized, options.fillPathState())
                for (i in 0..shape.commands.size) {
                    match (shape.commands[i]) {
                        case MermaidCurveCommand.Move(p) =>
                            if (i == 0) {
                                paint.move(p)
                            }
                        case MermaidCurveCommand.Line(p) => paint.line(p)
                        case MermaidCurveCommand.Cubic(a, b, p) => paint.cubic(a, b, p)
                        case _ => ()
                    }
                }
            } else {
                paint = fill(contours, options)
            }
        }
        return MermaidRoughDrawable(outline, paint, fillSolid)
    }
    protected func roundedRectangle(x: Float64, y: Float64, width: Float64, height: Float64, radius: Float64,
        filled!: Bool = true): MermaidRoughDrawable {
        if (radius == 0.0) {
            return rectangle(x, y, width, height, filled: filled)
        }
        let path = MermaidCurvePath();
        path.move(GraphPoint(x + radius, y))
        path.line(GraphPoint(x + width - radius, y))
        mermaidRoughQuarterArc(path, GraphPoint(x + width - radius, y), GraphPoint(x + width, y + radius), radius)
        path.line(GraphPoint(x + width, y + height - radius))
        mermaidRoughQuarterArc(path, GraphPoint(x + width, y + height - radius), GraphPoint(x + width - radius,
            y + height), radius)
        path.line(GraphPoint(x + radius, y + height))
        mermaidRoughQuarterArc(path, GraphPoint(x + radius, y + height), GraphPoint(x, y + height - radius), radius)
        path.line(GraphPoint(x, y + radius))
        mermaidRoughQuarterArc(path, GraphPoint(x, y + radius), GraphPoint(x + radius, y), radius)
        path.commands.add(MermaidCurveCommand.Close)
        return this.path(path, filled: filled)
    }
}

// Fixed path-data-parser0.1.0 arc normalization specialized to the four actual
// axis-aligned quarter circles in Mermaid's createRoundedRectPathD. Same center,
// asin-nine-decimal rounding and reflected first control as that source.
private func mermaidRoughQuarterArc(path: MermaidCurvePath, a: GraphPoint, b: GraphPoint, radius: Float64): Unit {
    let dx = (a.x - b.x) / 2.0;
    let dy = (a.y - b.y) / 2.0
    let squared = radius * radius
    let k = sqrt(abs((squared * squared - squared * dy * dy - squared * dx * dx) / (squared * dy * dy + squared * dx * dx)))
    let cx = k * dy + (a.x + b.x) / 2.0;
    let cy = -k * dx + (a.y + b.y) / 2.0
    // For these four quarter circles the normalized coordinates round to0/±1.
    let firstRatio = floor((a.y - cy) / radius * 1000000000.0 + 0.5) / 1000000000.0
    let lastRatio = floor((b.y - cy) / radius * 1000000000.0 + 0.5) / 1000000000.0
    var first = asin(firstRatio);
    var last = asin(lastRatio);
    let pi = 3.141592653589793
    if (a.x < cx) {
        first = pi - first
    };
    if (b.x < cx) {
        last = pi - last
    }
    if (first < 0.0) {
        first = pi * 2.0 + first
    };
    if (last < 0.0) {
        last = pi * 2.0 + last
    }
    if (first > last) {
        first -= pi * 2.0
    }
    let amount = 4.0 / 3.0 * radius * tan((last - first) / 4.0)
    let pre = GraphPoint(a.x + amount * sin(first), a.y - amount * cos(first))
    let control = GraphPoint(2.0 * a.x - pre.x, 2.0 * a.y - pre.y)
    path.cubic(control, GraphPoint(b.x + amount * sin(last), b.y - amount * cos(last)), b)
}

private func mermaidRoughDistance(a: GraphPoint, b: GraphPoint): Float64 {
    let dx = a.x - b.x;
    let dy = a.y - b.y;
    return dx * dx + dy * dy
}

private func mermaidRoughLerp(a: GraphPoint, b: GraphPoint): GraphPoint {
    return GraphPoint(a.x + (b.x - a.x) * 0.5, a.y + (b.y - a.y) * 0.5)
}

private func mermaidRoughBezierPoints(points: Array<GraphPoint>): Array<GraphPoint> {
    let output = ArrayList<GraphPoint>();
    let pending = ArrayList<Array<GraphPoint>>()
    for (i in 0..(points.size - 1) / 3) {
        pending.add(points[i * 3..i * 3 + 4])
        while (!pending.isEmpty()) {
            let p = pending.remove(at: pending.size - 1)
            let ux = 3.0 * p[1].x - 2.0 * p[0].x - p[3].x;
            let uy = 3.0 * p[1].y - 2.0 * p[0].y - p[3].y
            let vx = 3.0 * p[2].x - 2.0 * p[3].x - p[0].x;
            let vy = 3.0 * p[2].y - 2.0 * p[3].y - p[0].y
            let flatness = max(ux * ux, vx * vx) + max(uy * uy, vy * vy)
            if (flatness.isNaN() || flatness.isInf()) {
                throw IllegalArgumentException("Rough curve exceeds finite sampling geometry")
            }
            if (flatness < 1.0) {
                if (output.isEmpty() || sqrt(mermaidRoughDistance(output[output.size - 1], p[0])) > 1.0) {
                    output.add(p[0])
                }
                output.add(p[3])
            } else {
                let q1 = mermaidRoughLerp(p[0], p[1]);
                let q2 = mermaidRoughLerp(p[1], p[2]);
                let q3 = mermaidRoughLerp(p[2], p[3])
                let r1 = mermaidRoughLerp(q1, q2);
                let r2 = mermaidRoughLerp(q2, q3);
                let center = mermaidRoughLerp(r1, r2)
                pending.add([center, r2, q3, p[3]]);
                pending.add([p[0], q1, r1, center])
            }
        }
    }
    return output.toArray()
}

private func mermaidRoughSimplify(points: Array<GraphPoint>, epsilon: Float64): Array<GraphPoint> {
    if (points.isEmpty()) {
        return []
    }
    let output = ArrayList<GraphPoint>();
    let pending = ArrayList<(Int64, Int64)>()
    pending.add((0, points.size))
    while (!pending.isEmpty()) {
        let range = pending.remove(at: pending.size - 1);
        let start = range[0];
        let end = range[1]
        let a = points[start];
        let b = points[end - 1];
        let denominator = mermaidRoughDistance(a, b)
        var maximum = 0.0;
        var at: Int64 = 1
        for (i in start + 1..end - 1) {
            let t = if (denominator == 0.0) {
                0.0
            } else {
                max(0.0, min(1.0, ((points[i].x - a.x) * (b.x - a.x) + (points[i].y - a.y) * (b.y - a.y)) / denominator))
            }
            let projected = GraphPoint(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t)
            let distance = mermaidRoughDistance(points[i], projected)
            if (distance > maximum) {
                maximum = distance
                at = i
            }
        }
        if (sqrt(maximum) > epsilon) {
            pending.add((at, end));
            pending.add((start, at + 1))
        } else {
            if (output.isEmpty()) {
                output.add(a)
            };
            output.add(b)
        }
    }
    return output.toArray()
}

private class MermaidRoughPathPoints {
    private let sets = ArrayList<Array<GraphPoint>>()
    private let current = ArrayList<GraphPoint>()
    private let pending = ArrayList<GraphPoint>()
    private var start = GraphPoint(0.0, 0.0)
    private func flushCurve(): Unit {
        if (pending.size >= 4) {
            for (p in mermaidRoughBezierPoints(pending.toArray())) {
                current.add(p)
            }
        }
        pending.clear()
    }
    private func flushSet(): Unit {
        flushCurve();
        if (!current.isEmpty()) {
            sets.add(current.toArray());
            current.clear()
        }
    }
    private func cubic(a: GraphPoint, b: GraphPoint, p: GraphPoint): Unit {
        if (pending.isEmpty()) {
            pending.add(if (current.isEmpty()) {
                start
            } else {
                current[current.size - 1]
            })
        }
        pending.add(a);
        pending.add(b);
        pending.add(p)
    }
    func collect(path: MermaidCurvePath, distance: Float64): Array<Array<GraphPoint>> {
        var previous = GraphPoint(0.0, 0.0)
        for (command in path.commands) {
            match (command) {
                case MermaidCurveCommand.Move(p) =>
                    flushSet();
                    start = p
                    current.add(p);
                    previous = p
                case MermaidCurveCommand.Line(p) =>
                    flushCurve();
                    current.add(p);
                    previous = p
                case MermaidCurveCommand.Cubic(a, b, p) =>
                    cubic(a, b, p);
                    previous = p
                case MermaidCurveCommand.Quadratic(a, p) =>
                    cubic(GraphPoint(previous.x + (a.x - previous.x) * 2.0 / 3.0,
                        previous.y + (a.y - previous.y) * 2.0 / 3.0),
                        GraphPoint(p.x + (a.x - p.x) * 2.0 / 3.0, p.y + (a.y - p.y) * 2.0 / 3.0), p);
                    previous = p
                case MermaidCurveCommand.Close =>
                    flushCurve();
                    current.add(start);
                    previous = start
                case MermaidCurveCommand.CircularArc(_, _, _) => throw IllegalStateException(
                    "Rough point collection must use normalized commands")
            }
        }
        flushSet()
        return Array<Array<GraphPoint>>(sets.size, {i => mermaidRoughSimplify(sets[i], distance)})
    }
}

// Same path-data-parser arcToCubicCurves branch used by roughjs.svgPath.
// Circular typed commands need no token parser, rotation or large-arc flag.
private func mermaidRoughNormalizeArcs(source: MermaidCurvePath): MermaidCurvePath {
    let out = MermaidCurvePath();
    out.finite = source.finite
    var current = GraphPoint(0.0, 0.0);
    var first = current
    for (command in source.commands) {
        match (command) {
            case MermaidCurveCommand.Move(p) =>
                out.move(p);
                current = p
                first = p
            case MermaidCurveCommand.Line(p) =>
                out.line(p);
                current = p
            case MermaidCurveCommand.Cubic(a, b, p) =>
                out.cubic(a, b, p);
                current = p
            case MermaidCurveCommand.Quadratic(a, p) =>
                out.quadratic(a, p);
                current = p
            case MermaidCurveCommand.Close =>
                out.commands.add(MermaidCurveCommand.Close);
                current = first
            case MermaidCurveCommand.CircularArc(radius, sweep, p) =>
                if (radius == 0.0) {
                    out.line(p)
                } else if (current.x != p.x || current.y != p.y) {
                    mermaidRoughCircularArc(out, current, p, radius, sweep)
                }
                current = p
        }
    }
    return out
}

private func mermaidRoughCircularArc(out: MermaidCurvePath, a: GraphPoint, b: GraphPoint, radius: Float64, sweep: Bool): Unit {
    var r = abs(radius);
    let dx = (a.x - b.x) / 2.0;
    let dy = (a.y - b.y) / 2.0
    let h = (dx * dx) / (r * r) + (dy * dy) / (r * r)
    if (h > 1.0) {
        r = sqrt(h) * r
    }
    let squared = r * r;
    let denominator = squared * dy * dy + squared * dx * dx
    let k = (if (sweep) {
        1.0
    } else {
        -1.0
    }) * sqrt(abs((squared * squared - squared * dy * dy - squared * dx * dx) / denominator))
    let cx = k * dy + (a.x + b.x) / 2.0;
    let cy = -k * dx + (a.y + b.y) / 2.0
    let firstRatio = floor((a.y - cy) / r * 1000000000.0 + 0.5) / 1000000000.0
    let lastRatio = floor((b.y - cy) / r * 1000000000.0 + 0.5) / 1000000000.0
    var angle = asin(firstRatio);
    var target = asin(lastRatio);
    let pi = 3.141592653589793
    if (a.x < cx) {
        angle = pi - angle
    };
    if (b.x < cx) {
        target = pi - target
    }
    if (angle < 0.0) {
        angle = pi * 2.0 + angle
    };
    if (target < 0.0) {
        target = pi * 2.0 + target
    }
    if (sweep && angle > target) {
        angle -= pi * 2.0
    }
    if (!sweep && target > angle) {
        target -= pi * 2.0
    }
    var start = a
    while (true) {
        let split = abs(target - angle) > pi * 120.0 / 180.0
        let endAngle = if (split) {
            angle + if (sweep && target > angle) {
                pi * 120.0 / 180.0
            } else {
                -pi * 120.0 / 180.0
            }
        } else {
            target
        }
        let end = if (split) {
            GraphPoint(cx + r * cos(endAngle), cy + r * sin(endAngle))
        } else {
            b
        }
        let amount = 4.0 / 3.0 * r * tan((endAngle - angle) / 4.0)
        let pre = GraphPoint(start.x + amount * sin(angle), start.y - amount * cos(angle))
        out.cubic(GraphPoint(2.0 * start.x - pre.x, 2.0 * start.y - pre.y),
            GraphPoint(end.x + amount * sin(endAngle), end.y - amount * cos(endAngle)), end)
        if (!split) {
            break
        };
        angle = endAngle
        start = end
    }
}
