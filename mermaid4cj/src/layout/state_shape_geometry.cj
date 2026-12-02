package mermaid4cj.layout

import std.collection.ArrayList
import std.math.{abs, sqrt}
import mermaid4cj.core.{MermaidSvgRectGeometry, MermaidSvgCircleGeometry, MermaidAffineTransform,
    mermaidSvgShapeInverseRay}

// Numeric, request-only physical primitives. No CSS/source/model/config/work is
// captured here; the family SVG callback can prepare Rough ink without a
// layout->svg package dependency or a second topology pass.
protected enum StateShapeBody {
    Rectangle(MermaidSvgRectGeometry) | Circle(MermaidSvgCircleGeometry) | Polygon(Array<GraphPoint>, Bool)
}

protected class StateShapePart {
    protected StateShapePart(protected let body: StateShapeBody, protected let matrix: MermaidAffineTransform,
        protected let strokeWidth: Float64, protected let fill: Bool, protected let miterLimit!: Float64 = 4.0,
        protected let fillMatrix!: ?MermaidAffineTransform = None<MermaidAffineTransform>,
        protected let fillStrokeWidth!: Float64 = 1.5, protected let outlineVisible!: Bool = true,
        protected let fillVisible!: Bool = true) {}
}

protected class StateShapeSpec {
    protected StateShapeSpec(protected let kind: StateLayoutKind, protected let width: Float64,
        protected let height: Float64, protected let group: MermaidAffineTransform,
        protected let parts: Array<StateShapePart>, protected let labels: Array<GraphNodeBox>,
        protected let sketched!: Bool = false) {}
    protected prop anchor: GraphPoint {
        get() {
            return stateShapeLabelAnchor(kind, width, height, parts, transformed: false)
        }
    }
    protected prop labelAnchor: GraphPoint {
        get() {
            return stateShapeLabelAnchor(kind, width, height, parts)
        }
    }
}

protected struct StateShapeAllocation {
    protected StateShapeAllocation(protected let width: Float64, protected let height: Float64,
        protected let origin: GraphPoint) {}
}

private func stateShapeUnion(bounds: ArrayList<GraphNodeBox>, box: GraphNodeBox): Unit {
    if (box.width >= 0.0 && box.height >= 0.0) {
        bounds.add(box)
    }
}

protected func stateShapeLocalBox(body: StateShapeBody): GraphNodeBox {
    return match (body) {
        case StateShapeBody.Rectangle(r) => GraphNodeBox(r.x, r.y, r.width, r.height)
        case StateShapeBody.Circle(c) => GraphNodeBox(c.cx - c.radius, c.cy - c.radius, 2.0 * c.radius, 2.0 * c.radius)
        case StateShapeBody.Polygon(points, _) =>
            if (points.isEmpty()) {
                GraphNodeBox(0.0, 0.0, 0.0, 0.0)
            } else {
                var left = points[0].x;
                var top = points[0].y;
                var right = left;
                var bottom = top
                for (p in points) {
                    left = min(left, p.x)
                    top = min(top, p.y)
                    right = max(right, p.x)
                    bottom = max(bottom, p.y)
                }
                GraphNodeBox(left, top, right - left, bottom - top)
            }
    }
}

private func stateShapeTransformedBox(box: GraphNodeBox, matrix: MermaidAffineTransform): GraphNodeBox {
    let value = matrix.bounds(box.x, box.y, box.width, box.height)
    return GraphNodeBox(value[0], value[1], value[2], value[3])
}

protected func stateShapeNominalInk(spec: StateShapeSpec): GraphNodeBox {
    let boxes = ArrayList<GraphNodeBox>()
    for (part in spec.parts) {
        let b = stateShapeLocalBox(part.body)
        let extra = part.strokeWidth / 2.0 * match (part.body) {
            case StateShapeBody.Polygon(_, _) => max(1.0, part.miterLimit)
            case _ => 1.0
        }
        stateShapeUnion(boxes,
            stateShapeTransformedBox(GraphNodeBox(b.x - extra, b.y - extra, b.width + 2.0 * extra, b.height + 2.0 * extra),
                spec.group.then(part.matrix)))
    }
    for (label in spec.labels) {
        stateShapeUnion(boxes, stateShapeTransformedBox(label, spec.group))
    }
    if (boxes.isEmpty()) {
        return GraphNodeBox(0.0, 0.0, 0.0, 0.0)
    }
    var left = Float64.Inf;
    var top = Float64.Inf;
    var right = -Float64.Inf
    var bottom = -Float64.Inf
    for (box in boxes) {
        left = min(left, box.x)
        top = min(top, box.y)
        right = max(right, box.x + box.width)
        bottom = max(bottom, box.y + box.height)
    }
    return GraphNodeBox(left, top, right - left, bottom - top)
}

// Preserve the original logical anchor: translate must enlarge occupied space,
// not disappear when transformed ink is tight-fitted back onto its old centre.
protected func stateShapeAllocation(spec: StateShapeSpec, ink: GraphNodeBox): StateShapeAllocation {
    let anchor = spec.anchor
    let halfX = max(spec.width / 2.0, max(abs(ink.x - anchor.x), abs(ink.x + ink.width - anchor.x)))
    let halfY = max(spec.height / 2.0, max(abs(ink.y - anchor.y), abs(ink.y + ink.height - anchor.y)))
    return StateShapeAllocation(max(1.0, 2.0 * halfX), max(1.0, 2.0 * halfY),
        GraphPoint(halfX - anchor.x, halfY - anchor.y))
}

private func stateShapePoint(matrix: MermaidAffineTransform, p: GraphPoint): GraphPoint {
    let value = matrix.point(p.x, p.y);
    return GraphPoint(value[0], value[1])
}

protected func stateShapeLabelAnchor(kind: StateLayoutKind, width: Float64, height: Float64,
    parts: Array<StateShapePart>, transformed!: Bool = true): GraphPoint {
    if (kind == StateLayoutKind.State && !parts.isEmpty()) {
        let part = parts[0]
        if (let StateShapeBody.Rectangle(rect) <- part.body) {
            let center = GraphPoint(rect.x + rect.width / 2.0, rect.y + rect.height / 2.0)
            return if (transformed) { stateShapePoint(part.matrix, center) } else { center }
        }
    }
    return GraphPoint(width / 2.0, height / 2.0)
}

private func stateShapeUnitOutline(body: StateShapeBody, box: GraphNodeBox): GraphOutline {
    return match (body) {
        case StateShapeBody.Circle(_) => GraphOutline.Ellipse
        case StateShapeBody.Polygon(points, _) => GraphOutline.Polygon(Array<GraphPoint>(points.size, {
            i => GraphPoint(if (box.width == 0.0) {
                0.5
            } else {
                (points[i].x - box.x) / box.width
            }, if (box.height == 0.0) {
                0.5
            } else {
                (points[i].y - box.y) / box.height
            })
        }))
        case _ => GraphOutline.Rectangle
    }
}

private func stateShapeLocalPort(body: StateShapeBody, box: GraphNodeBox, port: GraphPort,
    aim: GraphPoint): GraphPoint {
    let clipped = graphPortPosition(GraphNodeBox(0.0, 0.0, 1.0, 1.0), stateShapeUnitOutline(body, box), port, aim)
    let point = GraphPoint(box.x + clipped.x * box.width, box.y + clipped.y * box.height)
    if (let StateShapeBody.Rectangle(rect) <- body) {
        let dx = (clipped.x - 0.5) * box.width
        let dy = (clipped.y - 0.5) * box.height
        let x = abs(dx)
        let y = abs(dy)
        let cornerX = box.width / 2.0 - rect.rx
        let cornerY = box.height / 2.0 - rect.ry
        if (rect.rx > 0.0 && rect.ry > 0.0 && x > cornerX && y > cornerY) {
            // The rectangular clip is outside the rounded corner. Walk back
            // along the same ray to the quarter ellipse in local space.
            var low = max(cornerX / x, cornerY / y)
            var high = 1.0
            for (_ in 0..40) {
                let middle = (low + high) / 2.0
                let ex = (x * middle - cornerX) / rect.rx
                let ey = (y * middle - cornerY) / rect.ry
                if (ex * ex + ey * ey > 1.0) {
                    high = middle
                } else {
                    low = middle
                }
            }
            return GraphPoint(box.x + box.width / 2.0 + dx * low, box.y + box.height / 2.0 + dy * low)
        }
    }
    return point
}

// A collapsed affine ellipse is a point or a segment, not a reset rectangle.
// Project the aim onto that actual degenerate boundary; callers have already
// emitted the winning-transform declaration warning through Core.
private func stateShapeCollapsed(body: StateShapeBody, matrix: MermaidAffineTransform, aim: GraphPoint): GraphPoint {
    let box = stateShapeLocalBox(body)
    let center = stateShapePoint(matrix, GraphPoint(box.x + box.width / 2.0, box.y + box.height / 2.0))
    var ux = matrix.a * box.width;
    var uy = matrix.b * box.width
    let vx = matrix.c * box.height;
    let vy = matrix.d * box.height
    if (vx * vx + vy * vy > ux * ux + uy * uy) {
        ux = vx
        uy = vy
    }
    let norm = sqrt(ux * ux + uy * uy)
    if (norm == 0.0 || norm.isNaN() || norm.isInf()) {
        return center
    }
    ux /= norm
    uy /= norm
    var lo = 0.0;
    var hi = 0.0
    match (body) {
        case StateShapeBody.Circle(c) =>
            let first = (matrix.a * ux + matrix.b * uy) * c.radius
            let second = (matrix.c * ux + matrix.d * uy) * c.radius
            let radius = sqrt(first * first + second * second);
            lo = -radius
            hi = radius
        case _ =>
            let points = match (body) {
                case StateShapeBody.Polygon(values, _) => values
                case _ => [GraphPoint(box.x, box.y), GraphPoint(box.x + box.width, box.y),
                    GraphPoint(box.x + box.width, box.y + box.height), GraphPoint(box.x, box.y + box.height)]
            }
            lo = Float64.Inf
            hi = -Float64.Inf
            for (p in points) {
                let q = stateShapePoint(matrix, p);
                let t = (q.x - center.x) * ux + (q.y - center.y) * uy;
                lo = min(lo, t)
                hi = max(hi, t)
            }
    }
    let t = max(lo, min(hi, (aim.x - center.x) * ux + (aim.y - center.y) * uy))
    return GraphPoint(center.x + t * ux, center.y + t * uy)
}

// This is only a final attachment operation on the original07 route. Inverse
// the ray into the exact primitive, use the existing07 clip, forward it back.
protected func stateShapePort(spec: StateShapeSpec, origin: GraphPoint, aim: GraphPoint,
    port!: GraphPort = GraphPort(GraphSide.Auto)): GraphPoint {
    if (spec.parts.isEmpty()) {
        return GraphPoint(origin.x + spec.width / 2.0, origin.y + spec.height / 2.0)
    }
    let part = spec.parts[0];
    let primitive = stateShapeLocalBox(part.body)
    // the renderer StateEnd reserves18 but draws17: the attachment stays on the
    // visible outer-ring stroke envelope, not the circle's centreline.
    let rim = if (spec.kind == StateLayoutKind.End && part.outlineVisible && !spec.sketched) {
        part.strokeWidth / 2.0
    } else {
        0.0
    }
    let box = GraphNodeBox(primitive.x - rim, primitive.y - rim, primitive.width + 2.0 * rim, primitive.height + 2.0 *
        rim)
    let matrix = MermaidAffineTransform(e: origin.x, f: origin.y).then(spec.group).then(part.matrix)
    let center = stateShapePoint(matrix, GraphPoint(box.x + box.width / 2.0, box.y + box.height / 2.0))
    if (match (port.side) {
        case GraphSide.Auto => false;
        case _ => true
    }) {
        return stateShapePoint(matrix, stateShapeLocalPort(part.body, box, port, GraphPoint(0.5, 0.5)))
    }
    if (let Some(ray) <- mermaidSvgShapeInverseRay(matrix, box.width, box.height, aim.x - center.x, aim.y - center.y)) {
        return stateShapePoint(matrix,
            stateShapeLocalPort(part.body, box, GraphPort(GraphSide.Auto), GraphPoint(0.5 + ray[0], 0.5 + ray[1])))
    }
    return stateShapeCollapsed(part.body, matrix, aim)
}

// Ancestor header attachment is an interior semantic port, not the outer
// rectangle ray. Apply its existing physical group transform exactly once.
private func stateShapeOuterBoundary(box: GraphNodeBox, point: GraphPoint): Bool {
    return graphAbs(point.x - box.x) < 0.01 || graphAbs(point.x - box.x - box.width) < 0.01 ||
        graphAbs(point.y - box.y) < 0.01 || graphAbs(point.y - box.y - box.height) < 0.01
}

private func stateShapeHeldHeader(spec: StateShapeSpec, origin: GraphPoint, box: GraphNodeBox, point: GraphPoint): GraphPoint {
    let nearX = graphAbs(point.x - box.x) < 0.01
    let farX = graphAbs(point.x - box.x - box.width) < 0.01
    let farY = graphAbs(point.y - box.y - box.height) < 0.01
    let x = if (nearX) {
        0.0
    } else if (farX) {
        spec.width
    } else {
        point.x - origin.x
    }
    let y = if (farY) {
        spec.height
    } else {
        point.y - box.y
    }
    return stateShapePoint(MermaidAffineTransform(e: origin.x, f: origin.y).then(spec.group), GraphPoint(x, y))
}

protected func stateShapeClipRoutes(nodes: Array<StateShapeSpec>, origins: Array<GraphPoint>, edges: Array<GraphEdge>,
    geometry: GraphLayoutResult, clip!: (Int64, StateShapeSpec, GraphPoint, GraphPoint, GraphPort) -> GraphPoint = {
        _, spec, origin, aim, port => stateShapePort(spec, origin, aim, port: port)
    }, heldEndpoints!: Array<(Bool, Bool)> = []): GraphLayoutResult {
    let routes = Array<GraphRoute>(
        geometry.routes.size,
        {
            i =>
                let old = geometry.routes[i];
                let points = old.points.clone()
                if (points.size >= 2) {
                    // Preserve the actual07 chosen attachment when the first/last
                    // segment is a smooth S rather than an outward stub.
                    let firstAim = points[0];
                    let lastAim = points[points.size - 1]
                    if (i < heldEndpoints.size && heldEndpoints[i][0] &&
                        !stateShapeOuterBoundary(geometry.nodes[edges[i].source], firstAim)) {
                        points[0] = stateShapeHeldHeader(nodes[edges[i].source], origins[edges[i].source],
                            geometry.nodes[edges[i].source], firstAim)
                    } else {
                        points[0] = clip(edges[i].source, nodes[edges[i].source], origins[edges[i].source], firstAim,
                            edges[i].sourcePort)
                    }
                    if (i < heldEndpoints.size && heldEndpoints[i][1] &&
                        !stateShapeOuterBoundary(geometry.nodes[edges[i].target], lastAim)) {
                        points[points.size - 1] = stateShapeHeldHeader(nodes[edges[i].target], origins[edges[i].target],
                            geometry.nodes[edges[i].target], lastAim)
                    } else {
                        points[points.size - 1] = clip(edges[i].target, nodes[edges[i].target], origins[edges[i].target],
                            lastAim, edges[i].targetPort)
                    }
                }
                GraphRoute(points, labelCenter: old.labelCenter, sourceLabelCenter: old.sourceLabelCenter,
                    targetLabelCenter: old.targetLabelCenter, hops: old.hops.clone(), feedback: old.feedback)
        }
    )
    return GraphLayoutResult(geometry.nodes.clone(), routes, geometry.bounds, diagnostics: geometry.diagnostics.clone(),
        ranks: geometry.ranks.clone(), effectiveDirection: geometry.effectiveDirection,
        effectiveLayout: geometry.effectiveLayout, statistics: geometry.statistics)
}

// the renderer lays out ordinary rectangular states on their geometry and paints
// their outlines afterward. Transformed shapes and special nodes still need
// their ink envelope, including the end ring and hand-drawn shapes.
protected func stateShapeLayoutSpec(spec: StateShapeSpec): StateShapeSpec {
    if (spec.sketched || spec.kind == StateLayoutKind.End) {
        return spec
    }
    let rectangular = (spec.kind == StateLayoutKind.State || spec.kind == StateLayoutKind.Described) &&
        stateShapeIdentity(spec.group) && spec.parts.iterator().all({part =>
            stateShapeIdentity(part.matrix) && match (part.body) {
                case StateShapeBody.Rectangle(_) => true
                case _ => false
            }
        })
    let parts = Array<StateShapePart>(
        spec.parts.size,
        {
            i =>
                let part = spec.parts[i]
                let strokeWidth = if (rectangular) { 0.0 } else { max(0.0, part.strokeWidth - 1.0) }
                StateShapePart(part.body, part.matrix, strokeWidth, part.fill,
                    miterLimit: part.miterLimit, fillMatrix: part.fillMatrix, fillStrokeWidth: part.fillStrokeWidth,
                    outlineVisible: part.outlineVisible, fillVisible: part.fillVisible)
        }
    )
    return StateShapeSpec(spec.kind, spec.width, spec.height, spec.group, parts, spec.labels, sketched: spec.sketched)
}

private func stateShapeIdentity(matrix: MermaidAffineTransform): Bool {
    return matrix.a == 1.0 && matrix.b == 0.0 && matrix.c == 0.0 && matrix.d == 1.0 &&
        matrix.e == 0.0 && matrix.f == 0.0
}
