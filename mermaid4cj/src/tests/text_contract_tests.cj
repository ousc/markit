package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.{MermaidFontStyle, MermaidTextMeasurer, MermaidTextMetrics}

private class LegacyTextContractMeasurer <: MermaidTextMeasurer {
    public func measureText(text: String): Float64 { return Float64(text.size) * 10.0 }
    public func countLines(_: String): Int64 { return 1 }
}

private class StyledTextContractMeasurer <: MermaidTextMeasurer {
    public func cacheIdentity(): ?String { return Some("styled-contract-v1") }
    public func measureText(text: String): Float64 { return 0.0 }
    public func countLines(_: String): Int64 { return 1 }
    public func measureText(text: String, style: MermaidFontStyle): MermaidTextMetrics {
        return MermaidTextMetrics(Float64(text.size) * style.size, style.size * 0.75,
            style.size * 0.25, style.size * style.lineHeight)
    }
}

@Test
@Tag[MermaidTextContract]
class MermaidTextContractTests {
    @TestCase
    func legacyTwoMethodImplementationsAdaptWithoutRewritingTheClass() {
        let meter: MermaidTextMeasurer = LegacyTextContractMeasurer()
        let value = meter.measureText("ABC", MermaidFontStyle(size: 20.0, lineHeight: 1.5))
        @Expect(value.width, 37.5)
        @Expect(value.ascent, 16.0)
        @Expect(value.descent, 4.0)
        @Expect(value.lineHeight, 30.0)
        @Expect(value.approximate, true)
        @Expect(meter.cacheIdentity().isNone(), true)
        @Expect(meter.measureText("ABCD", MermaidFontStyle(letterSpacing: -20.0)).width, 0.0)
    }

    @TestCase
    func injectedStyledMethodDispatchesThroughTheExistingInterface() {
        let meter: MermaidTextMeasurer = StyledTextContractMeasurer()
        let style = MermaidFontStyle(family: "Custom", size: 18.0, weight: 700, italic: true,
            monospace: true, lineHeight: 1.4, letterSpacing: 0.5, baselineShift: -3.0)
        let value = meter.measureText("AB", style)
        @Expect(value.width, 36.0)
        @Expect(value.approximate, false)
        @Expect(style.family, "Custom")
        @Expect(style.weight, 700)
        @Expect(style.italic, true)
        @Expect(style.monospace, true)
        @Expect(style.letterSpacing, 0.5)
        @Expect(style.baselineShift, -3.0)
        @Expect(meter.cacheIdentity().getOrThrow(), "styled-contract-v1")
    }
}
