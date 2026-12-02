package mermaid4cj.layout

import mermaid4cj.core.MermaidMeasuredLabel
import std.math.floor

// the renderer sizes ordinary labels from advance widths. Keep the larger measured
// bounds when shaping is approximate or a run can overhang its advance.
protected func mermaidLabelAdvanceWidth(label: MermaidMeasuredLabel): Float64 {
    if (label.approximate || label.parsed.runs.iterator().any({run => run.font.italic})) {
        return label.width
    }
    var advance = 0.0
    for (line in label.lines) { advance = max(advance, line.width) }
    return advance
}

// the renderer uses a shorter line step for wrapped labels than for a single line.
protected func mermaidMeasuredLabelGeometry(label: MermaidMeasuredLabel, fontSize: Float64,
    advanceOnly!: Bool = false): MermaidMeasuredLabel {
    if (label.lines.isEmpty()) { return label }
    let step = floor(fontSize * (if (label.lines.size > 1) { 1.3 } else { 1.5 }) + 0.5)
    let height = if (label.parsed.plainText().isEmpty()) { 0.0 } else { step * Float64(label.lines.size) }
    var width = 0.0
    if (advanceOnly) {
        for (line in label.lines) { width = max(width, line.width) }
    } else { width = mermaidLabelAdvanceWidth(label) }
    return MermaidMeasuredLabel(label.parsed, label.lines, width,
        height, 0.0, label.approximate, label.overflow, label.geometryIdentity)
}
