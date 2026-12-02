// Cloud contour adapted from existing the renderer-derived Mindmap geometry.
// Copyright (c) 2026 kepano. MIT License.
package mermaid4cj.layout

import std.math.{sqrt, atan2, cos, sin}

// The existing cloud consists of four unrotated, short, positive-sweep SVG
// elliptical arcs and the bottom closing segment. Both drawing and clipping
// consume this one contour; there is no nominal-box inset approximation.
internal class MindmapCloudArc {
    let sx: Float64
    let sy: Float64
    let ex: Float64
    let ey: Float64
    let rx: Float64
    let ry: Float64
    MindmapCloudArc(sx: Float64, sy: Float64, ex: Float64, ey: Float64, rx: Float64, ry: Float64) {
        this.sx = sx
        this.sy = sy
        this.ex = ex
        this.ey = ey
        this.rx = rx
        this.ry = ry
    }
    func ellipse(): (Float64, Float64, Float64, Float64) {
        let hx = (sx - ex) / 2.0;
        let hy = (sy - ey) / 2.0
        let lambda = (hx / rx) * (hx / rx) + (hy / ry) * (hy / ry)
        // SVG expands radii when the original ellipse cannot join its endpoints.
        let scale = if (lambda > 1.0) {
            sqrt(lambda)
        } else {
            1.0
        }
        let erx = rx * scale;
        let ery = ry * scale
        let normalized = (hx / erx) * (hx / erx) + (hy / ery) * (hy / ery)
        let coefficient = sqrt(max(0.0, (1.0 - normalized) / normalized))
        // large-arc=0 and sweep=1 select this center sign.
        let cx = (sx + ex) / 2.0 + coefficient * erx * hy / ery
        let cy = (sy + ey) / 2.0 - coefficient * ery * hx / erx
        return (cx, cy, erx, ery)
    }
    func ray(dx: Float64, dy: Float64): ?Float64 {
        let (cx, cy, erx, ery) = ellipse()
        let vx = dx / erx;
        let vy = dy / ery;
        let nx = cx / erx;
        let ny = cy / ery
        let a = vx * vx + vy * vy;
        let b = -2.0 * (nx * vx + ny * vy);
        let c = nx * nx + ny * ny - 1.0
        let discriminant = b * b - 4.0 * a * c
        if (discriminant < 0.0) {
            return None
        }
        let delta = sqrt(max(0.0, discriminant));
        var nearest = Float64.Inf
        for (distance in [(-b - delta) / (2.0 * a), (-b + delta) / (2.0 * a)]) {
            if (distance < 0.0 || distance >= nearest) {
                continue
            }
            let ux = (sx - cx) / erx;
            let uy = (sy - cy) / ery
            let exn = (ex - cx) / erx;
            let eyn = (ey - cy) / ery
            let px = (distance * dx - cx) / erx;
            let py = (distance * dy - cy) / ery
            // Positive-sweep short arcs occupy both of these oriented halfplanes.
            if (ux * py - uy * px >= -0.000000001 && px * eyn - py * exn >= -0.000000001) {
                nearest = distance
            }
        }
        return if (nearest < Float64.Inf) {
            Some(nearest)
        } else {
            None
        }
    }
}

internal func mindmapCloudArcs(width: Float64, height: Float64): Array<MindmapCloudArc> {
    let w = width / 2.0;
    let h = height / 2.0;
    let r = h * 0.55
    return [MindmapCloudArc(-w + r, h, -w + r * 0.6, -h * 0.1, r, r),
        MindmapCloudArc(-w + r * 0.6, -h * 0.1, -w * 0.1, -h * 0.72, w * 0.42, h * 0.7),
        MindmapCloudArc(-w * 0.1, -h * 0.72, w * 0.62, -h * 0.42, w * 0.4, h * 0.62),
        MindmapCloudArc(w * 0.62, -h * 0.42, w - r, h, r * 1.05, r * 1.05)]
}

protected func mindmapCloudContour(width: Float64, height: Float64): Array<GraphPoint> {
    let arcs = mindmapCloudArcs(width, height)
    let segments = 8
    return Array<GraphPoint>(arcs.size * segments + 1, {i =>
        let arcIndex = min(i / segments, arcs.size - 1)
        let arc = arcs[arcIndex]
        let (cx, cy, rx, ry) = arc.ellipse()
        let start = atan2((arc.sy - cy) / ry, (arc.sx - cx) / rx)
        let end = atan2((arc.ey - cy) / ry, (arc.ex - cx) / rx)
        let sweep = if (end < start) { end - start + 6.283185307179586 } else { end - start }
        let angle = start + sweep * Float64(i - arcIndex * segments) / Float64(segments)
        GraphPoint(cx + rx * cos(angle), cy + ry * sin(angle))
    })
}

protected func mindmapCloudPath(width: Float64, height: Float64): String {
    let arcs = mindmapCloudArcs(width, height);
    let out = StringBuilder()
    out.append("M ${arcs[0].sx},${arcs[0].sy}")
    for (arc in arcs) {
        out.append(" A ${arc.rx},${arc.ry} 0 0 1 ${arc.ex},${arc.ey}")
    }
    out.append(" Z");
    return out.toString()
}

protected func mindmapCloudBoundary(width: Float64, height: Float64, dx: Float64, dy: Float64): AnchorPoint {
    if (!(width > 0.0 && width < Float64.Inf && height > 0.0 && height < Float64.Inf)) {
        throw IllegalArgumentException("Cloud boundary requires finite positive dimensions")
    }
    let ax = if (dx < 0.0) {
        -dx
    } else {
        dx
    };
    let ay = if (dy < 0.0) {
        -dy
    } else {
        dy
    };
    let largest = max(ax, ay)
    if (!(largest > 0.0 && largest < Float64.Inf)) {
        throw IllegalArgumentException("Cloud boundary requires a finite nonzero direction")
    }
    let nx = dx / largest;
    let ny = dy / largest;
    let length = sqrt(nx * nx + ny * ny)
    let x = nx / length;
    let y = ny / length;
    let arcs = mindmapCloudArcs(width, height);
    var nearest = Float64.Inf
    for (arc in arcs) {
        if (let Some(distance) <- arc.ray(x, y)) {
            nearest = min(nearest, distance)
        }
    }
    if (y > 0.0) {
        let distance = arcs[0].sy / y;
        let at = distance * x
        let first = arcs[0].sx;
        let last = arcs[arcs.size - 1].ex
        if (at >= min(first, last) - 0.000000001 && at <= max(first, last) + 0.000000001) {
            nearest = min(nearest, distance)
        }
    }
    if (!(nearest < Float64.Inf)) {
        throw IllegalStateException("Cloud ray did not meet its closed contour")
    }
    return AnchorPoint(nearest * x, nearest * y)
}
