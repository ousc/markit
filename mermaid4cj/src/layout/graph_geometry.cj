package mermaid4cj.layout

import std.math.{atan2, cos, sin}

internal func graphMax(a: Float64, b: Float64): Float64 {
    return if (a > b) {
        a
    } else {
        b
    }
}

internal func graphMin(a: Float64, b: Float64): Float64 {
    return if (a < b) {
        a
    } else {
        b
    }
}

internal func graphAbs(a: Float64): Float64 {
    return if (a < 0.0) {
        -a
    } else {
        a
    }
}

internal func graphHorizontal(direction: GraphDirection): Bool {
    match (direction) {
        case GraphDirection.LR | GraphDirection.RL => true
        case _ => false
    }
}

// Preconditions: finite box/aim and nonnegative extents; layout validates these.
// Unit-box polygon vertices are in boundary order. A concave ray uses its last
// exit so the outward continuation starts outside the actual outline.
public func graphOutlineIntersection(box: GraphNodeBox, outline: GraphOutline, aim: GraphPoint): GraphPoint {
    let cx = box.x + box.width / 2.0
    let cy = box.y + box.height / 2.0
    var dx = aim.x - cx
    var dy = aim.y - cy
    var magnitude = graphMax(graphAbs(dx), graphAbs(dy))
    if (magnitude == 0.0) {
        dx = 1.0
        dy = 0.0
        magnitude = 1.0
    }
    dx /= magnitude
    dy /= magnitude
    let halfWidth = box.width / 2.0
    let halfHeight = box.height / 2.0
    if (halfWidth <= 0.0 || halfHeight <= 0.0) {
        return GraphPoint(cx, cy)
    }
    match (outline) {
        case GraphOutline.Ellipse =>
            let angle = atan2(dy * halfWidth, dx * halfHeight)
            return GraphPoint(cx + halfWidth * cos(angle), cy + halfHeight * sin(angle))
        case GraphOutline.Polygon(points) =>
            var rx = dx * box.height
            var ry = dy * box.width
            let scale = graphMax(graphAbs(rx), graphAbs(ry))
            if (scale > 0.0) {
                rx /= scale
                ry /= scale
            }
            var furthest = -1.0
            for (i in 0..points.size) {
                let a = points[i]
                let b = points[if (i + 1 < points.size) {
                        i + 1
                    } else {
                        0
                    }]
                let sx = b.x - a.x
                let sy = b.y - a.y
                let denominator = rx * sy - ry * sx
                if (graphAbs(denominator) <= 1.0e-14) {
                    continue
                }
                let ax = a.x - 0.5
                let ay = a.y - 0.5
                let t = (ax * sy - ay * sx) / denominator
                let u = (ax * ry - ay * rx) / denominator
                if (t >= 0.0 && u >= -1.0e-12 && u <= 1.0 + 1.0e-12 && t > furthest) {
                    furthest = t
                }
            }
            if (furthest >= 0.0) {
                return GraphPoint(box.x + (0.5 + furthest * rx) * box.width, box.y + (0.5 + furthest * ry) * box.height)
            }
        case _ => ()
    }
    let tx = if (dx == 0.0) {
        1.0e308
    } else {
        halfWidth / graphAbs(dx)
    }
    let ty = if (dy == 0.0) {
        1.0e308
    } else {
        halfHeight / graphAbs(dy)
    }
    let distance = graphMin(tx, ty)
    return GraphPoint(cx + dx * distance, cy + dy * distance)
}

public func graphPortPosition(box: GraphNodeBox, outline: GraphOutline, port: GraphPort, peer: GraphPoint): GraphPoint {
    let aim = match (port.side) {
        case GraphSide.Auto => peer
        case GraphSide.Top => GraphPoint(box.x + box.width * port.offset, box.y)
        case GraphSide.Bottom => GraphPoint(box.x + box.width * port.offset, box.y + box.height)
        case GraphSide.Left => GraphPoint(box.x, box.y + box.height * port.offset)
        case GraphSide.Right => GraphPoint(box.x + box.width, box.y + box.height * port.offset)
    }
    return graphOutlineIntersection(box, outline, aim)
}

internal func graphBoxesOverlap(a: GraphNodeBox, b: GraphNodeBox, clearance!: Float64 = 0.0): Bool {
    return a.x < b.x + b.width + clearance && a.x + a.width + clearance > b.x && a.y < b.y + b.height + clearance &&
        a.y + a.height + clearance > b.y
}
