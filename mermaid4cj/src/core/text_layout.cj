package mermaid4cj.core

import std.collection.{ArrayList, HashSet, HashMap}

public class MermaidMeasuredRun {
    public MermaidMeasuredRun(public let run: MermaidLabelRun, public let x: Float64,
        public let metrics: MermaidTextMetrics, public let glyphs!: Array<MermaidPositionedGlyph> = [],
        public let inkMinX!: Float64 = 0.0, public let inkMaxX!: Float64 = 0.0) {}
}

public class MermaidMeasuredLine {
    protected var semanticRuns: ?Array<MermaidLabelRun> = None
    public MermaidMeasuredLine(public let runs: Array<MermaidMeasuredRun>, public let width: Float64,
        public let baseline: Float64, public let ascent: Float64, public let descent: Float64) {}
}

public class MermaidMeasuredLabel {
    // Same-call drawing facts, not a diagram AST. Historical constructors and
    // Unkerned output retain a None plan and their existing serialization.
    protected var styledPlan: ?MermaidStyledTextPlan = None
    public MermaidMeasuredLabel(public let parsed: MermaidParsedLabel, public let lines: Array<MermaidMeasuredLine>,
        public let width: Float64, public let height: Float64, public let inkPadding: Float64,
        public let approximate: Bool, public let overflow: Bool, public let geometryIdentity: ?String,
        public let contentOffsetX!: Float64 = 0.0, public let diagnostics!: Array<String> = []) {}
}

// These clusters bound wrapping only; complex shaping requires a host measurer.
// Combining marks, variation selectors, modifiers, flag pairs and ZWJ chains stay together.
protected func mermaidGraphemes(text: String): Array<String> {
    let result = ArrayList<String>()
    var current = StringBuilder()
    var joined = false
    var regional = false
    for (r in text.runes()) {
        let code = UInt32(r)
        let continuation = (r == r'\n' && current.toString() == "\r") || mermaidZeroAdvance(code) || (code >= 0x1F3FB &&
            code <= 0x1F3FF) || joined || (regional && code >= 0x1F1E6 && code <= 0x1F1FF)
        if (!continuation && !current.toString().isEmpty()) {
            result.add(current.toString());
            current = StringBuilder()
        }
        current.append(r)
        joined = code == 0x200D
        if (code >= 0x1F1E6 && code <= 0x1F1FF) {
            regional = !regional
        } else if (!mermaidZeroAdvance(code)) {
            regional = false
        }
    }
    if (!current.toString().isEmpty()) {
        result.add(current.toString())
    }
    return result.toArray()
}

private class MermaidLineBuilder {
    let runs = ArrayList<MermaidMeasuredRun>()
    var width = 0.0
    var ascent = 0.0
    var descent = 0.0
    var step = 0.0
    func append(run: MermaidLabelRun, metrics: MermaidTextMetrics, glyphs!: Array<MermaidPositionedGlyph> = []): Unit {
        var minX = 0.0;
        var maxX = metrics.width
        for (glyph in glyphs) {
            minX = min(minX, glyph.x)
            maxX = max(maxX, glyph.x + glyph.advance)
        }
        runs.add(MermaidMeasuredRun(run, width, metrics, glyphs: glyphs, inkMinX: minX, inkMaxX: maxX));
        width += metrics.width
        ascent = max(ascent, metrics.ascent - run.font.baselineShift)
        descent = max(descent, metrics.descent + run.font.baselineShift)
        step = max(step, metrics.lineHeight)
    }
}

public class MermaidLabelLayout {
    public static let drawPolicy = "svg-font-facts-v5:kerning-none:ligatures-none:positioned-tracking-emoji"
    public static func prepareStyled(source: String, profile: MermaidLabelProfile, element: MermaidStyleElement,
        resolver: MermaidStyleResolver, measurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer(),
        inherited!: ?MermaidComputedStyle = None, availableWidth!: ?Float64 = None, fontRevision!: String = "",
        span!: ?MermaidSourceSpan = None, reuseGeometry!: ?MermaidMeasuredLabel = None,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None,
        inlineDeclarations!: ?Array<(String, ?MermaidSourceSpan)> = None): MermaidPreparedLabel {
        let capture = ArrayList<MermaidStyledPaintWork>()
        let geometry = mermaidMeasureStyledLabel(source, profile, element, resolver, measurer, inherited, availableWidth,
            fontRevision, span, reuseGeometry, capture: Some(capture),
            presentationDeclarations: presentationDeclarations, inlineDeclarations: inlineDeclarations)
        return MermaidPreparedLabel(geometry, capture[0])
    }
    // Keep the first already-wrapped line, including its original multi-line spacing.
    // The ordinary prepareStyled entry point and its ABI remain unchanged.
    public static func prepareStyledFirstLine(source: String, profile: MermaidLabelProfile,
        element: MermaidStyleElement, resolver: MermaidStyleResolver,
        measurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer(), inherited!: ?MermaidComputedStyle = None,
        availableWidth!: ?Float64 = None, fontRevision!: String = "", span!: ?MermaidSourceSpan = None,
        reuseGeometry!: ?MermaidMeasuredLabel = None,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None,
        inlineDeclarations!: ?Array<(String, ?MermaidSourceSpan)> = None): MermaidPreparedLabel {
        let capture = ArrayList<MermaidStyledPaintWork>()
        let geometry = mermaidMeasureStyledLabel(source, profile, element, resolver, measurer, inherited, availableWidth,
            fontRevision, span, reuseGeometry, capture: capture, firstLineOnly: true,
            presentationDeclarations: presentationDeclarations, inlineDeclarations: inlineDeclarations)
        return MermaidPreparedLabel(geometry, capture[0])
    }
    public static func placeStyled(prepared: MermaidPreparedLabel, finalElement: MermaidStyleElement, x!: Float64 = 0.0,
        y!: Float64 = 0.0, inherited!: ?MermaidComputedStyle = None): MermaidMeasuredLabel {
        return mermaidPlaceStyledLabel(prepared, finalElement, x, y, inherited)
    }
    public static func measureStyled(source: String, profile: MermaidLabelProfile, element: MermaidStyleElement,
        resolver: MermaidStyleResolver, measurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer(),
        inherited!: ?MermaidComputedStyle = None, availableWidth!: ?Float64 = None, fontRevision!: String = "",
        span!: ?MermaidSourceSpan = None, reuseGeometry!: ?MermaidMeasuredLabel = None,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None,
        inlineDeclarations!: ?Array<(String, ?MermaidSourceSpan)> = None): MermaidMeasuredLabel {
        let prepared = prepareStyled(source, profile, element, resolver, measurer: measurer, inherited: inherited,
            availableWidth: availableWidth, fontRevision: fontRevision, span: span, reuseGeometry: reuseGeometry,
            presentationDeclarations: presentationDeclarations, inlineDeclarations: inlineDeclarations)
        return placeStyled(prepared, element, inherited: inherited)
    }

    public static func geometryIdentity(parsed: MermaidParsedLabel, measurer: MermaidTextMeasurer,
        availableWidth!: ?Float64 = None, fontRevision!: String = ""): ?String {
        if (let Some(identity) <- measurer.cacheIdentity()) {
            let out = StringBuilder(drawPolicy + MermaidTextIdentity.field(mermaidEmojiFamily()))
            out.append(MermaidTextIdentity.field(identity));
            out.append(MermaidTextIdentity.field(fontRevision))
            out.append(if (let Some(width) <- availableWidth) {
                "width:${width.toBits()}"
            } else {
                "natural"
            })
            for (run in parsed.runs) {
                out.append(MermaidTextIdentity.field(run.text));
                out.append(MermaidTextIdentity.font(run.font))
            }
            return Some(out.toString())
        }
        return None
    }
    public static func measure(parsed: MermaidParsedLabel,
        measurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer(), availableWidth!: ?Float64 = None,
        fontRevision!: String = ""): MermaidMeasuredLabel {
        if (let Some(width) <- availableWidth) {
            if (!mermaidFinite(width) || width <= 0.0) {
                throw IllegalArgumentException("Label width must be finite and positive")
            }
        }
        let limit = availableWidth.getOrDefault({=> Float64.Inf})
        let lines = ArrayList<MermaidMeasuredLine>()
        var line = MermaidLineBuilder()
        var height = 0.0
        var widest = 0.0
        var approximate = false
        var overflow = false
        var italic = false
        var maxFont = 0.0
        var explicitBreak = false
        let diagnostics = ArrayList<String>()
        let warnedFamilies = HashSet<String>()
        for (run in parsed.runs) {
            if (measurer is DefaultMermaidTextMeasurer) {
                let family = mermaidPrimaryFont(mermaidResolvedFontFamily(run.font))
                if (family != "arial" && family != "courier new" && !warnedFamilies.contains(family)) {
                    warnedFamilies.add(family)
                    diagnostics.add(
                        mermaidTextApproximationWarning(
                            "Font '" + run.font.family +
                                "' has no canonical metrics; default layout uses a conservative2em-per-cluster heuristic. Supply a styled host measurer for accurate geometry.",
                            None<MermaidSourceSpan>))
                }
            }
            maxFont = max(maxFont, run.font.size)
            italic = italic || run.font.italic
            // Token boundaries do not change styles. Visible punctuation stays in source order.
            let clusters = mermaidGraphemes(run.text)
            var start: Int64 = 0
            while (start < clusters.size) {
                if (clusters[start] == "\n" || clusters[start] == "\r" || clusters[start] == "\r\n") {
                    let metrics = measurer.measureText("", run.font)
                    checked(metrics)
                    if (line.runs.isEmpty()) {
                        line.append(MermaidLabelRun("", run.font), metrics)
                    }
                    let boxHeight = max(line.step, line.ascent + line.descent)
                    let leading = max(0.0, boxHeight - line.ascent - line.descent) / 2.0
                    lines.add(
                        MermaidMeasuredLine(line.runs.toArray(), line.width, height + leading + line.ascent, line.ascent,
                            line.descent))
                    height += boxHeight
                    widest = max(widest, line.width)
                    line = MermaidLineBuilder()
                    explicitBreak = true
                    start++;
                    continue
                }
                var end = start + 1
                let first = clusters[start]
                // CJK wraps at cluster boundaries. Latin words retain preferred space/hyphen breaks.
                var firstCode: UInt32 = 0
                for (r in first.runes()) {
                    firstCode = UInt32(r)
                    break
                }
                if (first != " " && first != "\t" && !mermaidWide(firstCode)) {
                    while (end < clusters.size && clusters[end] != " " && clusters[end] != "\t" && clusters[end] != "\n" &&
                            clusters[end] != "\r") {
                        var code: UInt32 = 0;
                        for (r in clusters[end].runes()) {
                            code = UInt32(r)
                            break
                        }
                        if (mermaidWide(code)) {
                            break
                        }
                        end++
                        if (clusters[end - 1] == "-" || clusters[end - 1] == "/") {
                            break
                        }
                    }
                }
                if (mermaidWide(firstCode)) {
                    if ("（［｛《〈「『【〔〖〘〚“‘".contains(first) && end < clusters.size && clusters[end] != "\n") {
                        end++
                    }
                    while (end < clusters.size && "，。！？；：、）］｝》〉」』】〕〗〙〛”’".contains(clusters[end])) {
                        end++
                    }
                }
                var value = join(clusters, start, end)
                var tokenPlan = measureToken(value, run.font, measurer)
                var metrics = tokenPlan[0];
                checked(metrics)
                if (line.width + metrics.width > limit && !line.runs.isEmpty()) {
                    let boxHeight = max(line.step, line.ascent + line.descent)
                    let leading = max(0.0, boxHeight - line.ascent - line.descent) / 2.0
                    lines.add(
                        MermaidMeasuredLine(line.runs.toArray(), line.width, height + leading + line.ascent, line.ascent,
                            line.descent))
                    height += boxHeight
                    widest = max(widest, line.width)
                    line = MermaidLineBuilder()
                }
                if (metrics.width > limit && end - start > 1 && !mermaidWide(firstCode)) {
                    // Find a fitting prefix without splitting Unicode clusters.
                    var low = start + 1;
                    var high = end
                    while (low < high) {
                        let mid = low + (high - low + 1) / 2
                        let candidate = measurer.measureText(join(clusters, start, mid), run.font);
                        checked(candidate)
                        if (candidate.width <= limit) {
                            low = mid
                        } else {
                            high = mid - 1
                        }
                    }
                    end = low
                    value = join(clusters, start, end)
                    tokenPlan = measureToken(value, run.font, measurer)
                    metrics = tokenPlan[0]
                    checked(metrics)
                }
                let negativeInkUnknown = run.font.letterSpacing < 0.0 && (metrics.approximate ||
                    !(measurer is DefaultMermaidTextMeasurer))
                approximate = approximate || metrics.approximate || negativeInkUnknown
                overflow = overflow || metrics.width > limit
                line.append(
                    MermaidLabelRun(value, run.font, underline: run.underline, strike: run.strike, href: run.href,
                        color: run.color), metrics, glyphs: tokenPlan[1])
                explicitBreak = false
                start = end
            }
        }
        if (!line.runs.isEmpty() || explicitBreak) {
            if (line.runs.isEmpty() && !parsed.runs.isEmpty()) {
                let last = parsed.runs[parsed.runs.size - 1]
                line.append(MermaidLabelRun("", last.font), measurer.measureText("", last.font))
            }
            let boxHeight = max(line.step, line.ascent + line.descent)
            let leading = max(0.0, boxHeight - line.ascent - line.descent) / 2.0
            lines.add(
                MermaidMeasuredLine(line.runs.toArray(), line.width, height + leading + line.ascent, line.ascent,
                    line.descent))
            height += boxHeight
            widest = max(widest, line.width)
        }
        // Advance is distinct from ink. Italic overhangs and approximate fallback get room.
        let basePadding = if (lines.isEmpty()) {
            0.0
        } else if (approximate) {
            max(2.0, maxFont * 0.5)
        } else if (italic) {
            max(2.0, maxFont * 0.2)
        } else {
            1.0
        }
        var inkMinX = 0.0;
        var inkMaxX = widest
        for (measuredLine in lines) {
            for (piece in measuredLine.runs) {
                inkMinX = min(inkMinX, piece.x + piece.inkMinX)
                inkMaxX = max(inkMaxX, piece.x + piece.inkMaxX)
            }
        }
        let finalWidth = inkMaxX - inkMinX + 2.0 * basePadding
        let finalHeight = height + 2.0 * basePadding
        if (!mermaidFinite(finalWidth) || !mermaidFinite(finalHeight)) {
            throw IllegalArgumentException("Label bounds exceed finite geometry")
        }
        overflow = overflow || finalWidth > limit
        return MermaidMeasuredLabel(parsed, lines.toArray(), finalWidth, finalHeight, basePadding, approximate, overflow,
            geometryIdentity(parsed, measurer, availableWidth: availableWidth, fontRevision: fontRevision),
            contentOffsetX: basePadding - inkMinX, diagnostics: diagnostics.toArray())
    }
    private static func measureToken(text: String, font: MermaidFontStyle, measurer: MermaidTextMeasurer): (MermaidTextMetrics,
        Array<MermaidPositionedGlyph>) {
        if ((measurer is DefaultMermaidTextMeasurer) && (font.letterSpacing < 0.0 || mermaidEmojiCluster(text))) {
            let glyphs = ArrayList<MermaidPositionedGlyph>()
            let metrics = mermaidStyledTextMetrics(text, font, placements: Some(glyphs))
            return (metrics, glyphs.toArray())
        }
        if (font.letterSpacing < 0.0) {
            let glyphs = ArrayList<MermaidPositionedGlyph>()
            var pen = 0.0;
            var ascent = 0.0;
            var descent = 0.0;
            var lineHeight = 0.0
            for (cluster in mermaidGraphemes(text)) {
                let drawFont = MermaidFontStyle(family: font.family, size: font.size, weight: font.weight,
                    italic: font.italic, monospace: font.monospace, lineHeight: font.lineHeight, letterSpacing: 0.0,
                    baselineShift: font.baselineShift)
                let metrics = measurer.measureText(cluster, drawFont);
                checked(metrics)
                glyphs.add(MermaidPositionedGlyph(cluster, pen, metrics.width, drawFont, true))
                pen += metrics.width + font.letterSpacing
                ascent = max(ascent, metrics.ascent)
                descent = max(descent, metrics.descent)
                lineHeight = max(lineHeight, metrics.lineHeight)
            }
            return (MermaidTextMetrics(max(0.0, pen), ascent, descent, lineHeight, approximate: true), glyphs.toArray())
        }
        return (measurer.measureText(text, font), [])
    }
    private static func join(clusters: Array<String>, first: Int64, end: Int64): String {
        let out = StringBuilder();
        for (i in first..end) {
            out.append(clusters[i])
        };
        return out.toString()
    }
    private static func checked(metrics: MermaidTextMetrics): Unit {
        if (!mermaidFinite(metrics.width) || !mermaidFinite(metrics.ascent) || !mermaidFinite(metrics.descent) ||
            !mermaidFinite(metrics.lineHeight) || metrics.width < 0.0 || metrics.ascent < 0.0 || metrics.descent < 0.0 ||
            metrics.lineHeight < 0.0) {
            throw IllegalArgumentException("Text measurer returned invalid metrics")
        }
    }
}
