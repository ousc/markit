package mermaid4cj.svg

import std.collection.{ArrayList, HashMap}
import std.sync.Mutex
import mermaid4cj.core.MermaidAffineTransform
import mermaid4cj.layout.{StateShapeSpec, StateShapePart, StateShapeBody, StateLayoutKind, GraphPoint, GraphNodeBox,
    stateShapeNominalInk}

private func stateSketchCopy(value: Array<MermaidRoughDrawable>): Array<MermaidRoughDrawable> {
    return Array<MermaidRoughDrawable>(value.size,
        {i => MermaidRoughDrawable(value[i].outline.snapshot(), value[i].fill.snapshot(), value[i].solid)})
}

private func stateSketchKey(index: Int64, partIndex: Int64, part: StateShapePart, seed: Float64, angle: Float64,
    solid: Bool): String {
    let out = StringBuilder("${index}:${partIndex}:${seed.toBits()}:${angle.toBits()}:${solid}:")
    match (part.body) {
        case StateShapeBody.Rectangle(r) => out.append(
            "R:${r.x.toBits()}:${r.y.toBits()}:${r.width.toBits()}:${r.height.toBits()}:${r.rx.toBits()}:${r.ry.toBits()}")
        case StateShapeBody.Circle(c) => out.append("C:${c.cx.toBits()}:${c.cy.toBits()}:${c.radius.toBits()}")
        case StateShapeBody.Polygon(points, closed) =>
            out.append("P:${closed}:")
            for (p in points) {
                out.append("${p.x.toBits()},${p.y.toBits()};")
            }
    }
    return out.toString()
}

// One previous writer request. Pure numeric geometry only: no model, context,
// CSS work, facet, origin, callback or diagnostic object is retained.
protected class StateSketchMemo {
    private let mutex = Mutex()
    private let previous = HashMap<String, Array<MermaidRoughDrawable>>()
    protected func begin(seed: Float64): StateSketchRequest {
        let snapshot = HashMap<String, Array<MermaidRoughDrawable>>()
        synchronized(mutex) {
            for ((key, value) in previous) {
                snapshot[key] = stateSketchCopy(value)
            }
        }
        return StateSketchRequest(seed, snapshot)
    }
    protected func commit(request: StateSketchRequest): Unit {
        synchronized(mutex) {
            previous.clear()
            for ((key, value) in request.next) {
                previous[key] = stateSketchCopy(value)
            }
        }
    }
}

protected class StateSketchRequest {
    private let seed: Float64
    private let previous: HashMap<String, Array<MermaidRoughDrawable>>
    protected let next = HashMap<String, Array<MermaidRoughDrawable>>()
    internal StateSketchRequest(seed: Float64, previous: HashMap<String, Array<MermaidRoughDrawable>>) {
        this.seed = seed
        this.previous = previous
    }
    protected func parts(index: Int64, spec: StateShapeSpec): Array<MermaidRoughDrawable> {
        let all = ArrayList<MermaidRoughDrawable>()
        for (i in 0..spec.parts.size) {
            let part = spec.parts[i]
            let angle = if (spec.kind == StateLayoutKind.Start) {
                120.0
            } else {
                -41.0
            }
            let solid = spec.kind == StateLayoutKind.End && i > 0
            let key = stateSketchKey(index, i, part, seed, angle, solid)
            if (let Some(cached) <- next.get(key)) {
                for (value in cached) {
                    all.add(value)
                };
                continue
            }
            if (let Some(cached) <- previous.get(key)) {
                let copy = stateSketchCopy(cached);
                next[key] = copy
                for (value in copy) {
                    all.add(value)
                };
                continue
            }
            // State has the fixed positive hachureGap1.5. In that branch
            // strokeWidth changes used ink, never generated numeric ops.
            let rough = MermaidRoughShape(seed: seed, strokeWidth: 1.3, hachureAngle: angle, fillSolid: solid)
            let value = match (part.body) {
                case StateShapeBody.Rectangle(r) => rough.roundedRectangle(r.x, r.y, r.width, r.height, r.rx)
                case StateShapeBody.Circle(c) => rough.ellipse(c.cx, c.cy, 2.0 * c.radius, 2.0 * c.radius)
                case StateShapeBody.Polygon(points, closed) => rough.polygon(points, filled: true, closed: closed)
            }
            next[key] = [value]
            all.add(value)
        }
        return all.toArray()
    }
    protected func edge(index: Int64, path: MermaidCurvePath, strokeWidth: Float64): MermaidRoughDrawable {
        // SVG serialization is a lossless view of the already typed numeric
        // path; it is used only as a memo key, never parsed back into geometry.
        let key = "edge:${index}:${seed.toBits()}:" + path.svg()
        if (let Some(cached) <- next.get(key)) {
            return cached[0]
        }
        if (let Some(cached) <- previous.get(key)) {
            let copy = stateSketchCopy(cached);
            next[key] = copy
            return copy[0]
        }
        let value = MermaidRoughShape(seed: seed, roughness: 0.3, strokeWidth: strokeWidth).path(path)
        next[key] = [value]
        return value
    }
    protected func boxes(index: Int64, spec: StateShapeSpec): Array<(GraphNodeBox, GraphNodeBox)> {
        let values = parts(index, spec)
        return Array<(GraphNodeBox, GraphNodeBox)>(values.size, {
            i => (mermaidRoughCurveBounds(values[i].fill,
                    matrix: spec.parts[i].fillMatrix.getOrDefault({=> spec.parts[i].matrix})), mermaidRoughCurveBounds(
                    values[i].outline, matrix: spec.parts[i].matrix))
        })
    }
    protected func measure(index: Int64, spec: StateShapeSpec): GraphNodeBox {
        let rough = parts(index, spec)
        let nominal = stateShapeNominalInk(spec)
        var left = nominal.x;
        var top = nominal.y;
        var right = left + nominal.width;
        var bottom = top + nominal.height
        for (i in 0..rough.size) {
            let part = spec.parts[i]
            for (which in [0, 1]) {
                if ((which == 0 && !part.outlineVisible) || (which == 1 && !part.fillVisible)) {
                    continue
                }
                let path = if (which == 0) {
                    rough[i].outline
                } else {
                    rough[i].fill
                }
                let matrix = spec.group.then(if (which == 0) {
                    part.matrix
                } else {
                    part.fillMatrix.getOrDefault({=> part.matrix})
                })
                if (!path.finite) {
                    throw IllegalArgumentException("state.rough.numeric: Nonfinite numeric rough geometry")
                }
                if (path.commands.isEmpty()) {
                    continue
                }
                let local = path.bounds
                let stroke = if (which == 0) {
                    part.strokeWidth / 2.0
                } else {
                    part.fillStrokeWidth / 2.0
                }
                let b = matrix.bounds(local.x - stroke, local.y - stroke, local.width + 2.0 * stroke,
                    local.height + 2.0 * stroke)
                left = min(left, b[0])
                top = min(top, b[1])
                right = max(right, b[0] + b[2])
                bottom = max(bottom, b[1] + b[3])
            }
        }
        return GraphNodeBox(left, top, right - left, bottom - top)
    }
}
