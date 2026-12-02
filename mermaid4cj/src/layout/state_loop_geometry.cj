package mermaid4cj.layout

// Numeric drawing geometry only. target is the untrimmed marker tip.
// No model, source context, style facet or callback is retained.
protected class StateLoopGeometry {
    protected StateLoopGeometry(protected let source: GraphPoint, protected let firstControl: GraphPoint,
        protected let secondControl: GraphPoint, protected let target: GraphPoint, protected let labelCenter: GraphPoint) {}
}

private func stateLoopPoint(center: GraphPoint, out: Float64, horizontal: Bool, dx: Float64, dy: Float64): GraphPoint {
    return if (horizontal) {
        GraphPoint(center.x - dy, center.y + out + dx)
    } else {
        GraphPoint(center.x + out + dx, center.y + dy)
    }
}

// reference state/render.ts597-629. The adapter supplies the actual
// owner box center, already in physical SVG coordinates with padding once.
// ordinal is the original transition order among this owner's self-loops.
protected func stateCubicLoopGeometry(center: GraphPoint, width: Float64, height: Float64, horizontal: Bool,
    ordinal: Int64, total: Int64, totalLabelHeight: Float64, labelAbove: Float64, labelHeight: Float64,
    labelWidth: Float64): StateLoopGeometry {
    let out = (if (horizontal) {
        height
    } else {
        width
    }) / 2.0
    let breadth = if (horizontal) {
        width
    } else {
        height
    }
    let spread = max(min(breadth / 2.0 - 4.0, 8.0 + Float64(ordinal) * 6.0), 2.0)
    let reach = 26.0 + Float64(ordinal) * 8.0
    let furthest = 26.0 + Float64(total - 1) * 8.0
    let below = labelAbove + labelHeight / 2.0
    let measuredLabelWidth = if (labelWidth > 0.0) {
        labelWidth + 12.0
    } else {
        0.0
    }
    let labelCenter = if (horizontal) {
        GraphPoint(center.x, center.y + out + furthest * 0.75 + 4.0 + below)
    } else {
        GraphPoint(center.x + out + furthest + 4.0 + measuredLabelWidth / 2.0, center.y - totalLabelHeight / 2.0 + below)
    }
    return StateLoopGeometry(stateLoopPoint(center, out, horizontal, 0.0, -spread),
        stateLoopPoint(center, out, horizontal, reach, -2.0 * spread),
        stateLoopPoint(center, out, horizontal, reach, 2.0 * spread), stateLoopPoint(center, out, horizontal, 0.0,
            spread), labelCenter)
}
