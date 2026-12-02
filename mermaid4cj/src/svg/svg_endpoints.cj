package mermaid4cj.svg

import mermaid4cj.layout.GraphPoint
import mermaid4cj.svg.xml.XmlWriter
import std.math.sqrt

// the renderer draws an endpoint in the local frame of its route.
internal func svgEndpointTrim(kind: String): Float64 {
    return match (kind) {
        case "point" => 7.0
        case "circle" => 8.0
        case "cross" => 4.0
        case "inheritance" => 12.0
        case "aggregation" | "composition" => 16.0
        case "lollipop" => 10.0
        case _ => 0.0
    }
}

internal func svgTrimEndpoint(tip: GraphPoint, neighbor: GraphPoint, amount: Float64): GraphPoint {
    let dx = neighbor.x - tip.x
    let dy = neighbor.y - tip.y
    let length = sqrt(dx * dx + dy * dy)
    if (length <= 0.0) { return tip }
    let fraction = min(0.49, amount / length)
    return GraphPoint(tip.x + dx * fraction, tip.y + dy * fraction)
}

internal func appendSvgEndpoint(out: XmlWriter, kind: String, tip: GraphPoint, neighbor: GraphPoint,
    color: String, background: String, inheritClassPaint!: Bool = false, inheritCrossPaint!: Bool = false,
    circleStroke!: ?String = None): Unit {
    if (kind.isEmpty()) { return }
    let dx = tip.x - neighbor.x
    let dy = tip.y - neighbor.y
    let length = sqrt(dx * dx + dy * dy)
    if (length <= 0.0) { return }
    let ux = dx / length
    let uy = dy / length
    let point = {back: Float64, side: Float64 =>
        svgRouteCoordinate(tip.x - ux * back - uy * side) + "," +
        svgRouteCoordinate(tip.y - uy * back + ux * side)
    }
    if (kind == "circle" || kind == "lollipop") {
        let offset = if (kind == "circle") { 4.0 } else { 5.0 }
        out.start("circle")
        out.attribute("class", "edge-marker")
        out.attribute("cx", svgRouteCoordinate(tip.x - ux * offset))
        out.attribute("cy", svgRouteCoordinate(tip.y - uy * offset))
        out.attribute("r", if (kind == "circle") { "3.5" } else { "5" })
        if (kind == "circle") {
            out.attribute("fill", color)
            if (let Some(stroke) <- circleStroke) { out.attribute("stroke", stroke) }
        } else if (!inheritClassPaint) {
            out.attribute("fill", background)
            out.attribute("stroke", color)
        }
        out.end()
        return
    }
    let path = match (kind) {
        case "point" => "M" + point(0.0, 0.0) + "L" + point(8.0, 3.36) + "L" + point(8.0, -3.36) + "Z"
        case "cross" => "M" + point(7.5, -3.5) + "L" + point(0.5, 3.5) +
            "M" + point(7.5, 3.5) + "L" + point(0.5, -3.5)
        case "inheritance" => "M" + point(0.0, 0.0) + "L" + point(12.0, 6.0) + "L" + point(12.0, -6.0) + "Z"
        case "aggregation" | "composition" => "M" + point(0.0, 0.0) + "L" + point(8.0, 5.0) +
            "L" + point(16.0, 0.0) + "L" + point(8.0, -5.0) + "Z"
        case _ => return
    }
    out.start("path")
    out.attribute("class", "edge-marker")
    out.attribute("d", path)
    if (kind == "cross" && inheritCrossPaint) {
        out.end()
        return
    }
    let classShape = kind == "inheritance" || kind == "aggregation" || kind == "composition"
    if (classShape && inheritClassPaint) {
        out.attribute("stroke-linejoin", "round")
        if (kind == "composition") { out.attribute("fill", color) }
    } else {
        out.attribute("fill", if (kind == "cross") { "none" } else if (kind == "point" || kind == "composition") {
            color
        } else { background })
        out.attribute("stroke", if (kind == "point") { "none" } else { color })
        if (classShape) { out.attribute("stroke-linejoin", "round") }
    }
    out.end()
}
