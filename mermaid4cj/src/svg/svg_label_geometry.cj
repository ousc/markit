package mermaid4cj.svg

import mermaid4cj.core.MermaidMeasuredLabel
import mermaid4cj.layout.mermaidMeasuredLabelGeometry

// Shared line metrics for the compact label writer's centered baseline.
internal func svgMeasuredLabelGeometry(label: MermaidMeasuredLabel, fontSize: Float64): MermaidMeasuredLabel {
    return mermaidMeasuredLabelGeometry(label, fontSize)
}
