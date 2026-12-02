package mermaid4cj.svg

import mermaid4cj.core.{DiagramKind, MermaidFontStyle, MermaidRenderOptions, SequenceMessage, ThemePaints,
    mermaidJsNumberString, mermaidDefaultTextMeasurer, mermaidThemeRoot}
import mermaid4cj.svg.xml.XmlWriter
import std.math.round

private let sequenceNumberBadgeHeight = 16.0

private func sequenceNumberBadgeFont(options: MermaidRenderOptions): MermaidFontStyle {
    let root = mermaidThemeRoot(options, DiagramKind.Sequence).font
    return MermaidFontStyle(family: root.family, size: round(root.size * 0.75))
}

internal func sequenceNumberBadgeWidth(message: SequenceMessage, options: MermaidRenderOptions, compact: Bool): Float64 {
    if (compact && let Some(number) <- message.number) {
        let measurer = mermaidDefaultTextMeasurer(options.textMeasurer)
        let advance = measurer.measureText(mermaidJsNumberString(number), sequenceNumberBadgeFont(options)).width
        return max(sequenceNumberBadgeHeight, advance + 8.0)
    }
    return 0.0
}

internal func appendSequenceNumberBadge(xml: XmlWriter, message: SequenceMessage, options: MermaidRenderOptions,
    theme: ThemePaints, centerX: Float64, centerY: Float64, width: Float64): Unit {
    if (width <= 0.0) { return }
    if (let Some(number) <- message.number) {
        let size = sequenceNumberBadgeFont(options).size
        xml.start("g")
        xml.attribute("class", "sequence-number")
        xml.start("rect")
        xml.attribute("x", svgRouteCoordinate(centerX - width / 2.0))
        xml.attribute("y", svgRouteCoordinate(centerY - sequenceNumberBadgeHeight / 2.0))
        xml.attribute("width", svgRouteCoordinate(width))
        xml.attribute("height", svgRouteCoordinate(sequenceNumberBadgeHeight))
        xml.attribute("rx", svgRouteCoordinate(sequenceNumberBadgeHeight / 2.0))
        xml.attribute("fill", theme.line)
        xml.attribute("stroke", "none")
        xml.end()
        xml.start("text")
        xml.attribute("x", svgRouteCoordinate(centerX))
        xml.attribute("y", svgRouteCoordinate(centerY + size * 0.35))
        xml.attribute("text-anchor", "middle")
        xml.attribute("font-size", svgRouteCoordinate(size))
        xml.attribute("fill", theme.background)
        xml.attribute("stroke", "none")
        xml.text(mermaidJsNumberString(number))
        xml.end()
        xml.end()
    }
}
