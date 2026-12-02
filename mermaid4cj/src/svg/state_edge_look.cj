package mermaid4cj.svg

import std.math.{atan, atan2, cos, sin, abs, sqrt}
import mermaid4cj.core.{StateDataEdge, MermaidRenderOptions, ThemePaints}
import mermaid4cj.layout.{GraphRoute, GraphPoint}
import mermaid4cj.svg.xml.XmlWriter

// Fixed Mermaid12.1 lineWithOffset.ts / applyMarkerOffsetsToPoints. State's
// only nonzero end offset is arrow_barb_neo=5.5. This is a drawing view of the
// already clipped07 route, never a mutation of graph/source transition facts.
protected func stateEdgeLookRoute(route: GraphRoute, edge: StateDataEdge, elk: Bool): GraphRoute {
    if (edge.arrowTypeEnd != "arrow_barb_neo" || route.points.size < 2) {
        return route
    }
    let points = route.points.clone();
    let first = points[0];
    let last = points[points.size - 1]
    let before = points[points.size - 2]
    if (elk) {
        let angle = atan2(last.y - before.y, last.x - before.x)
        points[points.size - 1] = GraphPoint(last.x - 5.5 * cos(angle), last.y - 5.5 * sin(angle))
    } else {
        let dx = before.x - last.x;
        let dy = before.y - last.y;
        let angle = atan(dy / dx)
        for (i in 0..points.size) {
            let p = route.points[i]
            var x = if (i == points.size - 1) {
                5.5 * cos(angle) * if (dx >= 0.0) {
                    1.0
                } else {
                    -1.0
                }
            } else {
                0.0
            }
            var y = if (i == points.size - 1) {
                5.5 * abs(sin(angle)) * if (dy >= 0.0) {
                    1.0
                } else {
                    -1.0
                }
            } else {
                0.0
            }
            let distanceX = abs(p.x - last.x);
            let distanceY = abs(p.y - last.y)
            if (distanceX < 5.5 && distanceX > 0.0 && distanceY < 5.5) {
                x -= (6.5 - distanceX) * if (first.x < last.x) {
                    1.0
                } else {
                    -1.0
                }
            }
            if (distanceY < 5.5 && distanceY > 0.0 && distanceX < 5.5) {
                y -= (6.5 - distanceY) * if (first.y < last.y) {
                    1.0
                } else {
                    -1.0
                }
            }
            points[i] = GraphPoint(p.x + x, p.y + y)
        }
    }
    return GraphRoute(points, labelCenter: route.labelCenter, sourceLabelCenter: route.sourceLabelCenter,
        targetLabelCenter: route.targetLabelCenter, hops: route.hops.clone(), feedback: route.feedback)
}

protected func stateEdgeMarkerId(edge: StateDataEdge, index: Int64, stroke: String, theme: ThemePaints,
    options: MermaidRenderOptions, useCompactMarker!: Bool = false): String {
    let base = options.idPrefix + "-state-arrow" + if (useCompactMarker) {
        "-mermaid4cj"
    } else {
        ""
    }
    return if (edge.arrowTypeEnd == "arrow_barb_neo" || stroke != theme.line) {
        base + "-${index}"
    } else {
        base
    }
}

protected func stateAppendArrowMarker(out: XmlWriter, id: String, color: String, neo: Bool, useCompactMarker!: Bool = false): Unit {
    out.start("marker")
    out.attribute("id", id)
    if (neo) {
        out.attribute("refX", "17")
        out.attribute("refY", "7")
        out.attribute("markerWidth", "20")
        out.attribute("markerHeight", "14")
    } else {
        out.attribute("viewBox", "0 0 10 10")
        out.attribute("refX", if (useCompactMarker) { "1.25" } else { "10" })
        out.attribute("refY", "5")
        out.attribute("markerWidth", "8")
        out.attribute("markerHeight", "8")
    }
    out.attribute("orient", "auto")
    out.attribute("markerUnits", "userSpaceOnUse")
    out.start("path")
    out.attribute("d", if (neo) { "M19 7L11 14L13 7L11 0Z" } else { "M0 0.8L10 5L0 9.2Z" })
    out.attribute("fill", color)
    out.end()
    out.end()
}

// the renderer svg/edges.ts places the triangle at the physical tip. The ordinary
// State route already trims by seven pixels, so use its final tangent to
// recover that tip without applying the SVG marker transform a second time.
internal func stateInlineArrow(path: MermaidCurvePath): ?String {
    let commands = path.commands
    if (commands.size < 2) {
        return None
    }
    let penultimate = commands[commands.size - 2]
    let tail = match (commands[commands.size - 1]) {
        case MermaidCurveCommand.Line(end) => stateCurveCommandEnd(penultimate).map({prev => (prev, end)})
        case MermaidCurveCommand.Cubic(_, control, end) => Some((control, end))
        case MermaidCurveCommand.Quadratic(control, end) => Some((control, end))
        case _ => None<(GraphPoint, GraphPoint)>
    }
    if (let Some((previous, end)) <- tail) {
        let dx = end.x - previous.x
        let dy = end.y - previous.y
        let length = sqrt(dx * dx + dy * dy)
        if (length <= 0.0 || length.isInf()) {
            return None
        }
        let ux = dx / length
        let uy = dy / length
        let x = end.x + ux * 7.0
        let y = end.y + uy * 7.0
        let bx = x - ux * 8.0
        let by = y - uy * 8.0
        let pair = {px: Float64, py: Float64 => svgRouteCoordinate(px) + "," + svgRouteCoordinate(py)}
        return Some("M" + pair(x, y) + "L" + pair(bx - uy * 3.36, by + ux * 3.36) +
            "L" + pair(bx + uy * 3.36, by - ux * 3.36) + "Z")
    }
    return None
}

private func stateCurveCommandEnd(command: MermaidCurveCommand): ?GraphPoint {
    return match (command) {
        case MermaidCurveCommand.Move(point) => Some(point)
        case MermaidCurveCommand.Line(point) => Some(point)
        case MermaidCurveCommand.Cubic(_, _, point) => Some(point)
        case MermaidCurveCommand.Quadratic(_, point) => Some(point)
        case _ => None
    }
}
