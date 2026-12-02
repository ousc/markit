package mermaid4cj.core

import std.deriving.*
import std.collection.ArrayList

@Derive[Equatable]
public enum MermaidTextShaping {
    Unkerned | Auto
}

// A single canonical glyph pass emits measurement and placement facts together.
// No run is remeasured later to guess per-cluster advances.
protected class MermaidTextClusterFact {
    let text: String
    let advance: Float64
    let canvasKern: Float64
    let drawKern: Float64
    let trackingCount: Int64
    let approximate: Bool
    MermaidTextClusterFact(text: String, advance: Float64, canvasKern: Float64, drawKern: Float64, trackingCount: Int64,
        approximate: Bool) {
        this.text = text
        this.advance = advance
        this.canvasKern = canvasKern
        this.drawKern = drawKern
        this.trackingCount = trackingCount
        this.approximate = approximate
    }
}

protected func mermaidValidateTypography(style: MermaidFontStyle, cssWeight: Float64): Unit {
    mermaidValidateFont(style)
    if (!mermaidFinite(cssWeight) || cssWeight < 1.0 || cssWeight > 1000.0) {
        throw IllegalArgumentException("Invalid Mermaid CSS font weight")
    }
}

protected func mermaidRequestedTextMetrics(text: String, style: MermaidFontStyle, cssWeight: Float64,
    shaping: MermaidTextShaping, placements!: ?ArrayList<MermaidPositionedGlyph> = None,
    facts!: ?ArrayList<MermaidTextClusterFact> = None, extendedArial!: Bool = false): MermaidTextMetrics {
    mermaidValidateTypography(style, cssWeight)
    return mermaidStyledTextMetrics(text, style, placements: placements, autoKerning: shaping == MermaidTextShaping.Auto,
        cssWeight: Some(cssWeight), facts: facts, extendedArial: extendedArial)
}

protected class MermaidAutoTextMeasurer <: MermaidTextMeasurer {
    public MermaidAutoTextMeasurer(let extendedArial!: Bool = false) {}
    private let compatibility = DefaultMermaidTextMeasurer()
    public func cacheIdentity(): ?String {
        return Some(if (extendedArial) { "mermaid4cj.font-facts.auto-kern.arial-extended.v3" } else {
            "mermaid4cj.font-facts.auto-kern.v3"
        })
    }
    public func shapingPolicy(): MermaidTextShaping {
        return MermaidTextShaping.Auto
    }
    public func measureText(text: String): Float64 {
        return compatibility.measureText(text)
    }
    public func countLines(text: String): Int64 {
        return compatibility.countLines(text)
    }
    public func measureText(text: String, style: MermaidFontStyle): MermaidTextMetrics {
        return mermaidRequestedTextMetrics(text, style, Float64(style.weight), MermaidTextShaping.Auto,
            extendedArial: extendedArial)
    }
    public func measureText(text: String, style: MermaidFontStyle, cssWeight: Float64, shaping: MermaidTextShaping): MermaidTextMetrics {
        return mermaidRequestedTextMetrics(text, style, cssWeight, shaping, extendedArial: extendedArial)
    }
}

// New family consumers opt into the reference-default workflow. Historical06
// entrypoints keep Unkerned; a custom host is never silently replaced.
protected func mermaidDefaultTextMeasurer(host: MermaidTextMeasurer, extendedArial!: Bool = false): MermaidTextMeasurer {
    if (host is DefaultMermaidTextMeasurer) {
        return MermaidAutoTextMeasurer(extendedArial: extendedArial)
    }
    return host
}

internal func mermaidUsesExtendedArial(measurer: MermaidTextMeasurer): Bool {
    return if (let auto: MermaidAutoTextMeasurer <- measurer) { auto.extendedArial } else { false }
}
