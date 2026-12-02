package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.svg.{MermaidSvgText, SvgEscaper}

private class TextPipelineMeter <: MermaidTextMeasurer {
    var calls: Int64 = 0
    var seenBold = false
    public func cacheIdentity(): ?String { return Some("test-font-v1") }
    public func measureText(text: String): Float64 { return 9999.0 }
    public func countLines(_: String): Int64 { return 1 }
    public func measureText(text: String, font: MermaidFontStyle): MermaidTextMetrics {
        calls++; seenBold = seenBold || font.weight == 700
        var count = 0.0; for (_ in text.runes()) { count += 1.0 }
        return MermaidTextMetrics(count * font.size, font.size * 0.8, font.size * 0.2, font.size * font.lineHeight)
    }
}

@Test
@Tag[MermaidTextPipeline]
class MermaidTextPipelineTests {
    @TestCase
    func regularArialMeasuresExtendedGlyphAdvances() {
        let measurer = DefaultMermaidTextMeasurer()
        let font = MermaidFontStyle(family: "Arial", size: 16.0)
        @Expect(measurer.measureText("\u{0152}\u{0153}", font).width, 31.1015625)
        @Expect(measurer.measureText("\u{2122}\u{2026}", font).width, 32.0)
        @Expect(measurer.measureText("\u{2764}", font).width, 15.546875)
    }

    @TestCase
    func familyProfilesRetainLiteralAndMarkdownBoundaries() {
        let source = "**A**<Br />B &amp; &#x4E2D;"
        for (kind in [DiagramKind.Flowchart, DiagramKind.Sequence, DiagramKind.Gantt]) {
            let plain = MermaidLabelParser.parse(source, MermaidLabelProfile.forKind(kind, role: MermaidLabelRole.Member))
            @Expect(plain.plainText(), "**A**\nB & 中")
            @Expect(plain.runs[0].font.weight, 400)
        }
        for (kind in [DiagramKind.Er, DiagramKind.State, DiagramKind.Mindmap]) {
            let rich = MermaidLabelParser.parse(source, MermaidLabelProfile.forKind(kind))
            @Expect(rich.plainText(), "A\nB & 中")
            @Expect(rich.runs[0].font.weight, 700)
        }
        @Expect(MermaidLabelParser.parse(source, MermaidLabelProfile.forKind(DiagramKind.Pie)).plainText(), source)
        let member = MermaidLabelProfile.forKind(DiagramKind.Class, role: MermaidLabelRole.Member)
        @Expect(MermaidLabelParser.parse("List<i> List<br> **literal**", member).plainText(), "List<i> List<br> **literal**")
        @Expect(member.html, false)
        @Expect(MermaidLabelParser.parse("**PK**", MermaidLabelProfile.forKind(DiagramKind.Er, role: MermaidLabelRole.Key)).plainText(), "**PK**")
        @Expect(MermaidLabelParser.parse("**N**", MermaidLabelProfile.forKind(DiagramKind.Class, role: MermaidLabelRole.Note)).plainText(), "N")
    }
    @TestCase
    func lexerPreservesEscapesGenericMembersAndDecodedTagsAsText() {
        let p = MermaidLabelProfile(MermaidLabelSyntax.Markdown)
        let label = MermaidLabelParser.parse("\\*literal\\* ***both*** List<T> &lt;b&gt; #35; &NotEqualTilde;", p)
        @Expect(label.plainText(), "*literal* both List<T> <b> # ≂\u{338}")
        var sawBoth = false
        for (run in label.runs) { if (run.text == "both") { sawBoth = run.font.weight == 700 && run.font.italic } }
        @Expect(sawBoth, true)
        @Expect(label.diagnostics.isEmpty(), false)
        @Expect(MermaidLabelParser.parse("`<b> &amp; **x**`", p).plainText(), "`<b> &amp; **x**`")
        @Expect(MermaidLabelParser.parse("a_b_c _yes_", p).plainText(), "a_b_c yes")
        @Expect(MermaidLabelParser.parse("* spaced *", p).plainText(), "* spaced *")
        @Expect(MermaidLabelParser.parse("**bold *italic***", p).plainText(), "bold italic")
        @Expect(MermaidLabelParser.parse("<b title='1>0'>A</b>", p).plainText(), "A")
        for (source in ["a < b > c", "a </ b> c", "<b1>x</b1>", "<strong-foo>x</strong-foo>", "<b?x>x</b?x>"]) {
            @Expect(MermaidLabelParser.parse(source, p).plainText(), source)
        }
        @Expect(MermaidLabelParser.parse("A\\nB", p).plainText(), "A\\nB")
        @Expect(MermaidLabelParser.parse("A\\nB", MermaidLabelProfile.forKind(DiagramKind.Sequence)).plainText(), "A\nB")
        @Expect(MermaidLabelParser.parse("A\\nB", MermaidLabelProfile.forKind(DiagramKind.Pie)).plainText(), "A\\nB")
        @Expect(MermaidLabelParser.parse("A\\nB", MermaidLabelProfile.forKind(DiagramKind.Class, role: MermaidLabelRole.Member)).plainText(), "A\\nB")
        @Expect(MermaidLabelParser.parse("$$\\nabla **x**$$", p).plainText(), "$$\\nabla **x**$$")
        @Expect(MermaidLabelParser.parse("\\theta \\alpha", p).plainText(), "\\theta \\alpha")
        @Expect(MermaidLabelParser.parse("&amp;lt; &#0; &#xD800; &unknown;", p).plainText(), "&lt; &#0; &#xD800; &unknown;")
        @Expect(MermaidLabelParser.parse("ﬂ°amp¶ß ﬂ°°35¶ß", p).plainText(), "& #")
    }
    @TestCase
    func nestedStylesCarryMeasuredFontAndSubSupBaselines() {
        let p = MermaidLabelProfile(MermaidLabelSyntax.Plain)
        let label = MermaidLabelParser.parse("<strong>A<em>B</em></strong><code>C</code><sub>D</sub><sup>E</sup>", p)
        @Expect(label.plainText(), "ABCDE")
        @Expect(label.runs[0].font.weight, 700)
        @Expect(label.runs[1].font.italic, true)
        @Expect(label.runs[1].font.weight, 700)
        @Expect(label.runs[2].font.monospace, true)
        let mono = MermaidLabelParser.parse("<code>Code</code>", p, font: MermaidFontStyle(family: "Times New Roman"))
        @Expect(mermaidResolvedFontFamily(mono.runs[0].font), "Courier New, monospace")
        let overrideMono = MermaidLabelParser.parse("<code style='font-family:Arial'>WWW</code>", p)
        @Expect(overrideMono.runs[0].font.monospace, false)
        @Expect(mermaidResolvedFontFamily(overrideMono.runs[0].font), "Arial")
        @Expect(label.runs[3].font.size, 12.0)
        @Expect(label.runs[3].font.baselineShift, 3.2)
        @Expect(label.runs[4].font.baselineShift, -5.6)
        let styled = MermaidLabelParser.parse("<span style=\"font-size:20px;font-weight:700;font-style:italic;font-family:Courier New;line-height:1.5;letter-spacing:.5px;vertical-align:2px;color:red\">x</span>", p)
        @Expect(styled.runs[0].font.size, 20.0)
        @Expect(styled.runs[0].font.letterSpacing, 0.5)
        @Expect(styled.runs[0].font.lineHeight, 1.5)
        @Expect(styled.runs[0].font.baselineShift, -2.0)
        @Expect(styled.runs[0].color.getOrThrow(), "red")
        let unsupported = MermaidLabelParser.parse("<span style=\"font-kerning:auto\">To</span>", p)
        @Expect(unsupported.diagnostics.size, 1)
    }
    @TestCase
    func measuredPipelineUsesInjectedStyleAndWriterNeverMeasures() {
        let meter = TextPipelineMeter()
        let parsed = MermaidLabelParser.parse("**AB** CD", MermaidLabelProfile(MermaidLabelSyntax.Markdown), font: MermaidFontStyle(size: 20.0))
        let natural = MermaidLabelLayout.measure(parsed, measurer: meter)
        @Expect(natural.lines[0].width, 100.0)
        @Expect(meter.seenBold, true)
        let calls = meter.calls
        let svg = MermaidSvgText.standalone(natural)
        @Expect(meter.calls, calls)
        @Expect(svg.contains("font-weight=\"700\""), true)
        @Expect(svg.contains("font-kerning=\"none\""), true)
        @Expect(svg.contains("style=\"font-kerning:none;font-variant-ligatures:none\""), true)
        @Expect(svg.contains("foreignObject"), false)
        let narrow = MermaidLabelLayout.measure(parsed, measurer: meter, availableWidth: Some(35.0))
        @Expect(narrow.lines.size > natural.lines.size, true)
        for (line in narrow.lines) { @Expect(line.width <= 35.0, true) }
    }
    @TestCase
    func exactFontKeysDistinguishSubMicroPixelWidthsAndFontsAndRevision() {
        let parsed = MermaidLabelParser.parse("A", MermaidLabelProfile(MermaidLabelSyntax.Plain))
        let meter = TextPipelineMeter()
        let first = MermaidLabelLayout.geometryIdentity(parsed, meter, availableWidth: Some(100.0000001), fontRevision: "one").getOrThrow()
        let next = MermaidLabelLayout.geometryIdentity(parsed, meter, availableWidth: Some(100.0000002), fontRevision: "one").getOrThrow()
        @Expect(first != next, true)
        @Expect(first != MermaidLabelLayout.geometryIdentity(parsed, meter, availableWidth: Some(100.0000001), fontRevision: "two").getOrThrow(), true)
        @Expect(MermaidTextIdentity.font(MermaidFontStyle(size: 16.0000001)) != MermaidTextIdentity.font(MermaidFontStyle(size: 16.0000002)), true)
        let red = MermaidLabelParser.parse("<span style=\"color:red\">A</span>", MermaidLabelProfile(MermaidLabelSyntax.Plain))
        let blue = MermaidLabelParser.parse("<span style=\"color:blue\">A</span>", MermaidLabelProfile(MermaidLabelSyntax.Plain))
        @Expect(MermaidLabelLayout.geometryIdentity(red, meter).getOrThrow(), MermaidLabelLayout.geometryIdentity(blue, meter).getOrThrow())
    }
    @TestCase
    func UnicodeClustersAndEmptyExplicitLinesAreNotLost() {
        let p = MermaidLabelProfile(MermaidLabelSyntax.Plain)
        let parsed = MermaidLabelParser.parse("a\u{301}👩\u{200D}👩\u{200D}👧\u{200D}👦🇨🇳👍🏽", p)
        let label = MermaidLabelLayout.measure(parsed, availableWidth: Some(1.0))
        @Expect(label.lines.size, 4)
        @Expect(label.overflow, true)
        @Expect(label.lines[0].runs[0].run.text, "a\u{301}")
        @Expect(label.lines[1].runs[0].run.text, "👩\u{200D}👩\u{200D}👧\u{200D}👦")
        @Expect(label.lines[2].runs[0].run.text, "🇨🇳")
        @Expect(label.lines[3].runs[0].run.text, "👍🏽")
        @Expect(MermaidLabelLayout.measure(MermaidLabelParser.parse("", p)).width, 0.0)
        @Expect(MermaidLabelLayout.measure(MermaidLabelParser.parse("a\r\n\r\nb\n", p)).lines.size, 4)
    }
    @TestCase
    func cssFontMatchingAndEmptySvgHaveConcreteBoundaries() {
        let meter = DefaultMermaidTextMeasurer()
        for (weight in [400, 500]) {
            @Expect(meter.measureText("ABC xyz", MermaidFontStyle(weight: weight)).width, 61.34375)
        }
        for (weight in [501, 550, 600, 700]) {
            @Expect(meter.measureText("ABC xyz", MermaidFontStyle(weight: weight)).width, 64.90625)
        }
        let empty = MermaidLabelLayout.measure(MermaidLabelParser.parse("", MermaidLabelProfile(MermaidLabelSyntax.Plain)))
        @Expect(MermaidSvgText.standalone(empty).contains("<svg"), true)
        @Expect(SvgEscaper.attribute(""), "")
    }
    @TestCase
    func officialInlineDelimiterControlsPreserveArithmeticUnicodeAndRawCodeSpans() {
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Markdown)
        for (source in ["2 * 3 * 4", "* spaced *", "中文_变量_中文", "foo_bar_baz", "a_中_b", "中_文_中", "*word *", "** a **",
            "``code ` inner``", "```code `` and ` inner```", "``unmatched`", "`unmatched", "` a `", "`` ` ``"]) {
            @Expect(MermaidLabelParser.parse(source, profile).plainText(), source)
        }
        @Expect(MermaidLabelParser.parse("中文**粗体**中文", profile).plainText(), "中文粗体中文")
        @Expect(MermaidLabelParser.parse("中文 _变量_ 中文", profile).plainText(), "中文 变量 中文")
        @Expect(MermaidLabelParser.parse("。_变量_。", profile).plainText(), "。变量。")
        @Expect(MermaidLabelParser.parse("a*b*c", profile).plainText(), "abc")
        @Expect(MermaidLabelParser.parse("中*文*中", profile).plainText(), "中文中")
        @Expect(MermaidLabelParser.parse("*unmatched `*`", profile).plainText(), "*unmatched `*`")
    }
    @TestCase
    func inlineCssSharesUnitAndWeightResolutionWithCorrectInheritance() {
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Plain)
        let label = MermaidLabelParser.parse("<span style='--Gap:2px;font-size:2em;font-size:calc(1em + var(--Gap));line-height:calc(1em + 4px);letter-spacing:var(--Gap)'>X</span>", profile, font: MermaidFontStyle(size: 10.0))
        @Expect(label.runs[0].font.size, 12.0)
        @Expect(label.runs[0].font.lineHeight, 16.0 / 12.0)
        @Expect(label.runs[0].font.letterSpacing, 2.0)
        let twice = MermaidLabelParser.parse("<span style='font-size:2em;font-size:2em'>X</span>", profile, font: MermaidFontStyle(size: 10.0))
        @Expect(twice.runs[0].font.size, 20.0)
        let priority = MermaidLabelParser.parse("<span style='font-size:20px!important;font-size:40px'>X</span>", profile)
        @Expect(priority.runs[0].font.size, 20.0)
        let nested = MermaidLabelParser.parse("<span style='--SIZE:24px'><b style='font-size:var(--SIZE);font-weight:bolder'>X</b></span>", profile)
        @Expect(nested.runs[0].font.size, 24.0)
        @Expect(nested.runs[0].font.weight, 700)
        let rem = MermaidLabelParser.parse("<span style='font-size:1.5rem'>X</span>", profile)
        @Expect(rem.runs[0].font.size, 24.0)
    }
    @TestCase
    func positionedTrackingAndEmojiPlansRetainSourceStylesAndAllCharacters() {
        let font = MermaidFontStyle(letterSpacing: -20.0)
        let parsed = MermaidLabelParser.parse("ABCD", MermaidLabelProfile(MermaidLabelSyntax.Plain), font: font)
        let label = MermaidLabelLayout.measure(parsed)
        let piece = label.lines[0].runs[0]
        @Expect(piece.metrics.width, 0.0)
        @Expect(piece.glyphs.size, 4)
        @Expect(piece.glyphs[1].x < piece.glyphs[0].x, true)
        @Expect(piece.glyphs[1].font.letterSpacing, 0.0)
        @Expect(piece.run.font.letterSpacing, -20.0)
        @Expect(piece.inkMinX < 0.0 && piece.inkMaxX > 0.0, true)
        let meter = DefaultMermaidTextMeasurer()
        let zwj = meter.measureText("a\u{200D}b", MermaidFontStyle())
        @Expect(zwj.width, meter.measureText("ab", MermaidFontStyle()).width)
        @Expect(zwj.approximate, true)
        let unknownEmoji = meter.measureText("😀\u{200D}😁\u{200D}😂\u{200D}😃\u{200D}😄", MermaidFontStyle())
        // Real Chrome control is80px at16px font; unknown joins must not budget32.
        @Expect(unknownEmoji.width >= 80.0, true)
        @Expect(unknownEmoji.approximate, true)
        let unknown = MermaidLabelLayout.measure(MermaidLabelParser.parse("iiiiiiiiiiiiiiiiiiii", MermaidLabelProfile(MermaidLabelSyntax.Plain),
            font: MermaidFontStyle(family: "Times New Roman")))
        @Expect(unknown.width >= 88.90625, true)
        @Expect(unknown.approximate, true)
        @Expect(unknown.diagnostics.size, 1)
        @Expect(unknown.diagnostics[0].contains("styled host measurer"), true)
        let keycap = MermaidLabelLayout.measure(MermaidLabelParser.parse("1\u{FE0F}\u{20E3}", MermaidLabelProfile(MermaidLabelSyntax.Plain)))
        @Expect(keycap.lines[0].runs[0].glyphs.size, 1)
        @Expect(keycap.lines[0].runs[0].glyphs[0].font.family.contains("Emoji"), true)
        @Expect(keycap.approximate, true)
        let host = TextPipelineMeter()
        let custom = MermaidLabelLayout.measure(MermaidLabelParser.parse("ABCD", MermaidLabelProfile(MermaidLabelSyntax.Plain),
            font: MermaidFontStyle(size: 20.0, letterSpacing: -30.0)), measurer: host)
        @Expect(custom.lines[0].runs[0].glyphs.size, 4)
        @Expect(host.calls, 4)
        let calls = host.calls
        MermaidSvgText.standalone(custom)
        @Expect(host.calls, calls)
    }
    @TestCase
    func safeSvgEscapesLiteralMarkupAndNeverExecutesLinkOrScript() {
        let p = MermaidLabelProfile(MermaidLabelSyntax.Plain)
        let parsed = MermaidLabelParser.parse("<script>alert(1)</script><a href='javascript:bad()'>bad</a><a href='https://example.org/?a=1&amp;b=2'>ok</a>", p)
        let svg = MermaidSvgText.standalone(MermaidLabelLayout.measure(parsed))
        @Expect(svg.contains("<script>"), false)
        @Expect(svg.contains("&lt;script&gt;"), true)
        @Expect(svg.contains("javascript:"), false)
        @Expect(svg.contains("href=\"https://example.org/?a=1&amp;b=2\""), true)
        @Expect(SvgEscaper.text("a\u{0}b\u{FFFE}c"), "a\u{FFFD}b\u{FFFD}c")
    }
}
