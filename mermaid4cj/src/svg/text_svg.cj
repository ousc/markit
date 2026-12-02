package mermaid4cj.svg

import mermaid4cj.core.*
import mermaid4cj.svg.xml.XmlWriter

internal func appendSvgCenteredLabel(out: XmlWriter, text: String, x: Float64, baseline: Float64,
    attributes!: (XmlWriter) -> Unit = {_ => ()}): Unit {
    out.start("text")
    attributes(out)
    out.attribute("x", svgRouteCoordinate(x))
    out.attribute("y", svgRouteCoordinate(baseline))
    out.attribute("text-anchor", "middle")
    out.text(text)
    out.end()
}

// Consumes measured runs; never parses labels or calls a measurer while writing.
public class MermaidSvgText {
    // Only opt in when callers do not rely on the per-atom SVG selector tree.
    public static func write(label: MermaidMeasuredLabel, x!: Float64 = 0.0, y!: Float64 = 0.0,
        color!: String = "#222222", compact!: Bool = false, inheritedFont!: ?MermaidComputedStyle = None): String {
        let buffer = StringBuilder()
        append(XmlWriter(buffer), label, x: x, y: y, color: color, compact: compact, inheritedFont: inheritedFont)
        return buffer.toString()
    }

    internal static func append(out: XmlWriter, label: MermaidMeasuredLabel, x!: Float64 = 0.0, y!: Float64 = 0.0,
        color!: String = "#222222", compact!: Bool = false, inheritedFont!: ?MermaidComputedStyle = None,
        idOverride!: ?String = None): Unit {
        if (let Some(plan) <- label.styledPlan) {
            if (x != plan.writeOriginX || y != plan.writeOriginY) {
                throw IllegalArgumentException(
                    "Styled label origin differs from its final placement; call placeStyled for the requested origin")
            }
            appendStyled(out, label, plan, x, y, color, compact, inheritedFont, idOverride)
            return
        }
        out.start("g")
        out.attribute("data-mermaid-label", "true")
        out.finishStart()
        for (line in label.lines) {
            out.start("text")
            out.attribute("xml:space", "preserve")
            out.attribute("font-kerning", "none")
            out.attribute("style", "font-kerning:none;font-variant-ligatures:none")
            out.attribute("fill", color)
            out.finishStart()
            for (piece in line.runs) {
                if (piece.glyphs.isEmpty()) {
                    appendGlyph(out, piece.run, piece.run.text, piece.run.font, x + label.contentOffsetX + piece.x,
                        y + label.inkPadding + line.baseline)
                } else {
                    for (glyph in piece.glyphs) {
                        appendGlyph(out, piece.run, glyph.text, glyph.font, x + label.contentOffsetX + piece.x + glyph.x,
                            y + label.inkPadding + line.baseline)
                    }
                }
            }
            out.end()
        }
        out.end()
    }
    private static func appendStyled(out: XmlWriter, label: MermaidMeasuredLabel, plan: MermaidStyledTextPlan,
        x: Float64, y: Float64, color: String, compact: Bool, inheritedFont: ?MermaidComputedStyle,
        idOverride: ?String): Unit {
        out.start("text")
        // Skip xml:space on simple uniform labels (single style, same as compact lines or atoms)
        // to match the renderer’s output which omits it on plain single-span labels.
        let simpleCompact = compact && (canWriteLines(plan, color) || canWriteCompact(plan, false))
        if (!simpleCompact) {
            out.attribute("xml:space", "preserve")
        }
        if (let Some(matrix) <- plan.transform) {
            out.attribute("transform",
                MermaidAffineTransform(a: matrix.a, b: matrix.b, c: matrix.c, d: matrix.d, e: matrix.e + x,
                    f: matrix.f + y).css())
        }
        let id = idOverride ?? plan.elementId
        if (!id.isEmpty()) {
            out.attribute("id", id)
        }
        if (!plan.elementClasses.isEmpty()) {
            out.attribute("class", String.join(plan.elementClasses, delimiter: " "))
        }
        let parent = if (compact) { inheritedFont } else { None<MermaidComputedStyle> }
        appendSvgElementPaint(out, mermaidStyledSvgCss(plan.rootStyle, color, root: true, inheritedFont: parent,
            cssBold: compact), compact,
            parentColor: parent.flatMap({style => style.readProperty("color")}))
        if (compact && canWriteLines(plan, color)) {
            appendLines(out, label, x + label.contentOffsetX, y + label.inkPadding)
            out.end()
            return
        }
        if (compact && canWriteCompact(plan, false)) {
            let atoms = plan.atoms
            let rootCss = mermaidStyledSvgCss(plan.rootStyle, color, root: true, cssBold: true)
            let atomCss = mermaidStyledSvgCss(atoms[0].style, color, inheritedFont: plan.rootStyle, cssBold: true)
            let sameStyle = rootCss == mermaidStyledSvgCss(atoms[0].style, color, cssBold: true)
            appendCompactAtoms(out, atoms, x + label.contentOffsetX, y + label.inkPadding, sameStyle, atomCss)
            out.end()
            return
        }
        out.finishStart()
        // Keep the measured selector tree, including trimmed slots and anchors.
        for (atom in plan.atoms) {
            let href = safeLink(atom.href)
            if (let Some(link) <- href) {
                out.start("a")
                out.attribute("href", link)
            }
            out.start("tspan")
            out.attribute("data-mermaid-atom", atom.index.toString())
            // Coordinates were materialized with logical anchor compensation
            // in the measurement pass, including ordinary Auto leaves.
            let localX = if (plan.transform.isSome()) { 0.0 } else { x }
            let localY = if (plan.transform.isSome()) { 0.0 } else { y }
            out.attribute("x", svgCoordinate(localX + label.contentOffsetX + atom.x, compact: compact))
            out.attribute("y", svgCoordinate(localY + label.inkPadding + atom.y, compact: compact))
            appendSvgElementPaint(out,
                mermaidStyledSvgCss(atom.style, color, positioned: atom.positioned,
                    emoji: mermaidEmojiCluster(atom.text),
                    inheritedFont: if (compact) { Some(plan.rootStyle) } else { None<MermaidComputedStyle> },
                    cssBold: compact), compact,
                parentColor: plan.rootStyle.readProperty("color"))
            out.text(atom.text)
            out.end()
            if (href.isSome()) {
                out.end()
            }
        }
        out.end()
    }

    private static func canWriteCompact(plan: MermaidStyledTextPlan, allowEmpty: Bool): Bool {
        if (plan.atoms.isEmpty() || plan.transform.isSome()) {
            return false
        }
        let style = plan.atoms[0].style
        if (style.geometryIdentity.isEmpty() || style.paintIdentity.isEmpty() ||
            (style.readProperty("stroke") ?? "none") != "none" || (style.readProperty("opacity") ?? "1") != "1" ||
            (style.readProperty("fill-opacity") ?? "1") != "1" ||
            (style.readProperty("display") ?? "inline") == "none" ||
            hasDecoration(plan.rootStyle) || hasDecoration(style)) {
            return false
        }
        for (atom in plan.atoms) {
            if (atom.href.isSome() || atom.underline || atom.strike || atom.positioned ||
                !(isCompactCharacter(atom.text) || (allowEmpty && atom.text.isEmpty())) ||
                atom.style.geometryIdentity != style.geometryIdentity || atom.style.paintIdentity != style.paintIdentity) {
                return false
            }
        }
        return true
    }

    private static func canWriteLines(plan: MermaidStyledTextPlan, color: String): Bool {
        if (!canWriteCompact(plan, true) ||
            mermaidStyledSvgCss(plan.rootStyle, color, root: true) != mermaidStyledSvgCss(plan.atoms[0].style, color)) {
            return false
        }
        for (atom in plan.atoms) {
            if (atom.approximate || atom.style.font.letterSpacing != 0.0) {
                return false
            }
        }
        return true
    }

    private static func appendLines(out: XmlWriter, label: MermaidMeasuredLabel, x: Float64, y: Float64): Unit {
        let single = label.lines.size == 1
        if (!single) {
            out.finishStart()
        }
        for (line in label.lines) {
            if (!single) {
                out.start("tspan")
            }
            out.attribute("x", svgCoordinate(x))
            out.attribute("y", svgCoordinate(y + line.baseline))
            out.finishStart()
            for (run in line.runs) {
                out.text(run.run.text)
            }
            if (!single) {
                out.end()
            }
        }
    }

    private static func hasDecoration(style: MermaidComputedStyle): Bool {
        return (style.readProperty("text-decoration") ?? "none") != "none" ||
            (style.readProperty("text-decoration-line") ?? "none") != "none"
    }

    private static func isCompactCharacter(text: String): Bool {
        if (text.size == 1) {
            return text[0] >= b' ' && text[0] <= b'~'
        }
        if (text.size == 3) {
            for (rune in text.runes()) {
                let code = UInt32(rune)
                // Basic Han has one SVG position per rune, like printable ASCII.
                return code >= 0x4e00 && code <= 0x9fff
            }
        }
        return false
    }

    private static func appendCompactAtoms(out: XmlWriter, atoms: Array<MermaidStyledTextAtom>, x: Float64,
        y: Float64, sameStyle: Bool, atomCss: String): Unit {
        // SVG coordinate lists keep each glyph at its measured anchor and baseline.
        let first = atoms[0]
        var sameBaseline = true
        for (i in 1..atoms.size) {
            if (atoms[i].y != first.y) {
                sameBaseline = false
                break
            }
        }
        let useSpan = !sameBaseline || !sameStyle
        if (useSpan) {
            out.start("tspan")
        }
        let xValues = StringBuilder()
        xValues.append(svgCoordinate(x + first.x))
        for (i in 1..atoms.size) {
            xValues.append(" ")
            xValues.append(svgCoordinate(x + atoms[i].x))
        }
        out.attribute("x", xValues.toString())
        let yValues = StringBuilder()
        yValues.append(svgCoordinate(y + first.y))
        if (!sameBaseline) {
            for (i in 1..atoms.size) {
                yValues.append(" ")
                yValues.append(svgCoordinate(y + atoms[i].y))
            }
        }
        out.attribute("y", yValues.toString())
        if (useSpan) {
            appendSvgElementPaint(out, atomCss, true)
        }
        for (atom in atoms) {
            out.text(atom.text)
        }
        if (useSpan) {
            out.end()
        }
    }

    private static func appendGlyph(out: XmlWriter, run: MermaidLabelRun, text: String, font: MermaidFontStyle,
        x: Float64, y: Float64): Unit {
        let link = safeLink(run.href)
        if (let Some(href) <- link) {
            out.start("a")
            out.attribute("href", href)
        }
        out.start("tspan")
        out.attribute("x", "${x}")
        out.attribute("y", "${y + font.baselineShift}")
        out.attribute("font-family", mermaidResolvedFontFamily(font))
        out.attribute("font-size", "${font.size}")
        out.attribute("font-weight", "${font.weight}")
        out.attribute("font-style", if (font.italic) { "italic" } else { "normal" })
        out.attribute("letter-spacing", "${font.letterSpacing}")
        if (let Some(paint) <- run.color) {
            // Parser colors are literal names/hex; callers' direct runs are checked too.
            if (let Some(safe) <- mermaidLabelColor(paint)) {
                out.attribute("fill", safe)
            }
        }
        if (run.underline || run.strike) {
            let underline = if (run.underline) { "underline " } else { "" }
            let strike = if (run.strike) { "line-through" } else { "" }
            out.attribute("text-decoration", underline + strike)
        }
        out.text(text)
        out.end()
        if (link.isSome()) {
            out.end()
        }
    }
    private static func safeLink(value: ?String): ?String {
        if (let Some(raw) <- value) {
            return mermaidSafeHref(raw)
        }
        return None
    }
    public static func standaloneElement(options: MermaidRenderOptions, width!: Float64, height!: Float64): MermaidStyleElement {
        if (!mermaidFinite(width) || !mermaidFinite(height) || width <= 0.0 || height <= 0.0) {
            throw IllegalArgumentException("Standalone SVG viewport must be finite and positive")
        }
        return mermaidSvgStandaloneElement(options, width, height)
    }
    public static func standalone(label: MermaidMeasuredLabel, options: MermaidRenderOptions, width!: Float64,
        height!: Float64, x!: Float64 = 0.0, y!: Float64 = 0.0, color!: String = "#222222"): String {
        // Validate the same explicit viewport facts used by standaloneElement.
        let physical = standaloneElement(options, width: width, height: height)
        if (let Some(plan) <- label.styledPlan) {
            if (plan.elementIndex != physical.index || plan.elementCount != physical.count) {
                throw IllegalArgumentException(
                    "Standalone metadata topology differs from the prepared/placed text root")
            }
        }
        let out = StringBuilder()
        let svg = XmlWriter(out)
        svg.start("svg")
        svg.attribute("id", options.idPrefix)
        let w = mermaidJsNumberString(width)
        let h = mermaidJsNumberString(height)
        appendStandaloneAttributes(svg, w, h)
        append(svg, label, x: x, y: y, color: color)
        svg.end()
        let plain = label.parsed.plainText()
        return mermaidSvgMetadata(out.toString(), options,
            fallbackTitle: Some(if (plain.trimAscii().isEmpty()) {
                "Mermaid label"
            } else {
                plain
            }))
    }
    public static func standalone(label: MermaidMeasuredLabel, color!: String = "#222222"): String {
        let width = max(1.0, label.width);
        let height = max(1.0, label.height)
        let out = StringBuilder()
        let svg = XmlWriter(out)
        svg.start("svg")
        appendStandaloneAttributes(svg, "${width}", "${height}")
        svg.start("title")
        svg.text(label.parsed.plainText())
        svg.end()
        append(svg, label, color: color)
        svg.end()
        return out.toString()
    }

    private static func appendStandaloneAttributes(svg: XmlWriter, width: String, height: String): Unit {
        svg.attribute("xmlns", "http://www.w3.org/2000/svg")
        svg.attribute("width", width)
        svg.attribute("height", height)
        svg.attribute("viewBox", "0 0 ${width} ${height}")
        svg.attribute("role", "img")
    }
}
