package mermaid4cj.svg

import mermaid4cj.core.{MermaidAffineTransform, mermaidJsNumberString}
import mermaid4cj.svg.xml.XmlWriter
import mermaid4cj.layout.{GraphNodeBox, GraphPoint, GraphRoute}
import std.collection.{ArrayList, HashMap}
import std.convert.*
import std.math.{abs, floor}
import std.regex.Regex

private let svgCoordinateToken = Regex("[+-]?(?:[0-9]+(?:\\.[0-9]*)?|\\.[0-9]+)(?:[eE][+-]?[0-9]+)?")

internal func svgIdentityTransform(matrix: MermaidAffineTransform): Bool {
    return matrix.a == 1.0 && matrix.b == 0.0 && matrix.c == 0.0 && matrix.d == 1.0 &&
        matrix.e == 0.0 && matrix.f == 0.0
}

internal func appendSvgTransform(out: XmlWriter, matrix: MermaidAffineTransform, omitIdentity: Bool): Unit {
    if (!omitIdentity || !svgIdentityTransform(matrix)) {
        out.attribute("transform", matrix.css())
    }
}

// Keep tiny nonzero lengths and exceptional values. Round only at output.
internal func svgCoordinate(value: Float64, compact!: Bool = true): String {
    let magnitude = abs(value)
    if (!compact || value.isNaN() || magnitude >= 1.0e10 || (magnitude > 0.0 && magnitude < 0.00005)) {
        return mermaidJsNumberString(value)
    }
    let scaled = Int64(floor(magnitude * 10000.0 + 0.5))
    let sign = if (value < 0.0) { "-" } else { "" }
    let whole = sign + (scaled / 10000).toString()
    let remainder = scaled % 10000
    if (remainder == 0) {
        return whole
    }
    let digits = (10000 + remainder).toString()
    var end = digits.size
    while (digits[end - 1] == b'0') {
        end--
    }
    return whole + "." + digits[1..end]
}

// the renderer rounds ordinary route coordinates to hundredths using JavaScript's
// half-toward-positive-infinity rule.
internal func svgRouteCoordinate(value: Float64): String {
    let scaled = value * 100.0
    let lower = floor(scaled)
    let rounded = if (scaled - lower < 0.5) { lower } else { lower + 1.0 }
    return mermaidJsNumberString(rounded / 100.0)
}

// Input is generated numeric geometry, with commands and separators already set.
internal func svgCoordinates(value: String, compact: Bool): String {
    if (!compact || (!value.contains(".") && !value.contains("e") && !value.contains("E"))) {
        return value
    }
    let out = StringBuilder()
    var from: Int64 = 0
    for (piece in svgCoordinateToken.lazyFindAll(value)) {
        let span = piece.matchPosition()
        let token = value[span.start..span.end]
        out.append(value[from..span.start])
        out.append(if (token.contains(".") || token.contains("e") || token.contains("E")) {
            svgCoordinate(Float64.parse(token))
        } else {
            token
        })
        from = span.end
    }
    out.append(value[from..])
    return out.toString()
}


// Local geometry for the renderer’s folded note. The two paths share the same corner.
internal func svgFoldedNotePaths(width: Float64, height: Float64): (String, String) {
    let halfWidth = svgRouteCoordinate(width / 2.0)
    let halfHeight = svgRouteCoordinate(height / 2.0)
    let fold = svgRouteCoordinate(width / 2.0 - 8.0)
    let corner = svgRouteCoordinate(8.0 - height / 2.0)
    return ("M-${halfWidth},-${halfHeight}H${fold}L${halfWidth},${corner}V${halfHeight}H-${halfWidth}Z",
        "M${fold},-${halfHeight}V${corner}H${halfWidth}")
}

internal func recordSvgGroupCrossing(crossings: HashMap<Int64, ArrayList<Float64>>, y: Float64, x: Float64): Unit {
    let row = Int64(floor(y + 0.5))
    let positions = crossings.get(row).getOrDefault({=> ArrayList<Float64>()})
    positions.add(x)
    crossings[row] = positions
}

internal func svgGroupTitleX(box: GraphNodeBox, width: Float64,
    crossings: HashMap<Int64, ArrayList<Float64>>): Float64 {
    let center = box.x + box.width / 2.0
    if (width == 0.0) { return center }
    let right = box.x + box.width
    let half = width / 2.0
    let candidates = [box.x + 14.0 + half, center, right - 14.0 - half]
    var best = candidates[0]
    var bestGap = -1.0
    if (let Some(positions) <- crossings.get(Int64(floor(box.y + 0.5)))) {
        for (x in candidates) {
            var gap = Float64.Max
            for (crossing in positions) {
                if (crossing > box.x && crossing < right) {
                    let distance = if (crossing < x) { x - crossing } else { crossing - x }
                    gap = min(gap, distance - half)
                }
            }
            if (gap >= 6.0) { return x }
            if (gap > bestGap + 0.5) {
                best = x
                bestGap = gap
            }
        }
    }
    return best
}

// A line at the top border can still strike a title when none of
// the available positions fits. Draw those labels above the edges.
internal func svgGroupTitleCrossed(box: GraphNodeBox, width: Float64, center: Float64,
    crossings: HashMap<Int64, ArrayList<Float64>>): Bool {
    if (width <= 0.0) { return false }
    if (let Some(positions) <- crossings.get(Int64(floor(box.y + 0.5)))) {
        for (x in positions) {
            if (x > box.x && x < box.x + box.width && abs(center - x) < width / 2.0 + 4.0) {
                return true
            }
        }
    }
    return false
}

// The layout envelope reserves space around a node with loops. Only route
// endpoints move to its painted border; lane and label positions stay put.
internal func svgInsetRoute(route: GraphRoute, sourceEnvelope: GraphNodeBox, targetEnvelope: GraphNodeBox,
    source: GraphNodeBox, target: GraphNodeBox): GraphRoute {
    let points = route.points
    if (points.size < 2) {
        return route
    }
    let last = points.size - 1
    let start = svgInsetEndpoint(points[0], sourceEnvelope, source)
    let end = svgInsetEndpoint(points[last], targetEnvelope, target)
    if (start.x == points[0].x && start.y == points[0].y && end.x == points[last].x && end.y == points[last].y) {
        return route
    }
    return GraphRoute(Array<GraphPoint>(points.size, {i =>
        if (i == 0) { start } else if (i == last) { end } else { points[i] }
    }), labelCenter: route.labelCenter, sourceLabelCenter: route.sourceLabelCenter,
        targetLabelCenter: route.targetLabelCenter, hops: route.hops, feedback: route.feedback)
}

private func svgInsetEndpoint(point: GraphPoint, envelope: GraphNodeBox, body: GraphNodeBox): GraphPoint {
    if (envelope.width == body.width && envelope.height == body.height) {
        return point
    }
    let dx = point.x - (envelope.x + envelope.width / 2.0)
    let dy = point.y - (envelope.y + envelope.height / 2.0)
    if (abs(abs(dy) - envelope.height / 2.0) < 0.5) {
        let x = max(body.x, min(body.x + body.width, point.x))
        return GraphPoint(x, if (dy < 0.0) { body.y } else { body.y + body.height })
    }
    if (abs(abs(dx) - envelope.width / 2.0) < 0.5) {
        let y = max(body.y, min(body.y + body.height, point.y))
        return GraphPoint(if (dx < 0.0) { body.x } else { body.x + body.width }, y)
    }
    return point
}
