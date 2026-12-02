package mermaid4cj.core

// All dimensions are CSS pixels except lineHeight, which multiplies font size.
public class MermaidFontStyle {
    public MermaidFontStyle(
        public let family!: String = "Arial",
        public let size!: Float64 = 16.0,
        public let weight!: Int64 = 400,
        public let italic!: Bool = false,
        public let monospace!: Bool = false,
        public let lineHeight!: Float64 = 1.2,
        public let letterSpacing!: Float64 = 0.0,
        public let baselineShift!: Float64 = 0.0
    ) {}
}

public struct MermaidTextMetrics {
    public MermaidTextMetrics(
        public let width: Float64,
        public let ascent: Float64,
        public let descent: Float64,
        public let lineHeight: Float64,
        public let approximate!: Bool = false
    ) {}
}

// A drawing placement produced inside the same measurement pass. Its font has
// zero tracking because x already contains the author's signed tracking.
public class MermaidPositionedGlyph {
    public MermaidPositionedGlyph(public let text: String, public let x: Float64, public let advance: Float64,
        public let font: MermaidFontStyle, public let approximate: Bool) {}
}
