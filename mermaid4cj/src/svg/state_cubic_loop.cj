package mermaid4cj.svg

import std.math.{abs, sqrt}
import mermaid4cj.layout.{GraphPoint, StateLoopGeometry}

// reference state loop: one cubic, trimmed backward along its final tangent.
// Rough, author transforms and physical clipping remain the caller's pipeline.
protected func stateCubicLoopPath(loop: StateLoopGeometry, trim!: Float64 = 7.0): MermaidCurvePath {
    let dx = loop.target.x - loop.secondControl.x
    let dy = loop.target.y - loop.secondControl.y
    // Scale before normalizing, like Math.hypot: avoid squaring huge finite
    // coordinates. A collapsed tangent leaves the original target unchanged.
    let scale = max(abs(dx), abs(dy))
    let nx = if (scale > 0.0) {
        dx / scale
    } else {
        0.0
    }
    let ny = if (scale > 0.0) {
        dy / scale
    } else {
        0.0
    }
    let length = sqrt(nx * nx + ny * ny)
    let end = if (length > 0.0) {
        GraphPoint(loop.target.x - nx / length * trim, loop.target.y - ny / length * trim)
    } else {
        loop.target
    }
    let path = MermaidCurvePath()
    path.move(loop.source)
    path.cubic(loop.firstControl, loop.secondControl, end)
    return path
}
