package mermaid4cj.core

import std.collection.ArrayList

protected func mermaidFinite(value: Float64): Bool {
    return !value.isNaN() && !value.isInf()
}

protected func mermaidValidateFont(style: MermaidFontStyle): Unit {
    if (!mermaidFinite(style.size) || style.size < 0.0 || !mermaidFinite(style.lineHeight) || style.lineHeight < 0.0 ||
        !mermaidFinite(style.letterSpacing) || !mermaidFinite(style.baselineShift) || style.weight < 1 || style.weight >
        1000) {
        throw IllegalArgumentException("Invalid Mermaid font metrics input")
    }
}

protected func mermaidPrimaryFont(family: String): String {
    return family.split(",")[0].trimAscii().replace("\"", "").replace("'", "").toAsciiLower()
}

public func mermaidResolvedFontFamily(style: MermaidFontStyle): String {
    let name = mermaidPrimaryFont(style.family)
    if (name.isEmpty()) {
        return "Arial"
    }
    if (name == "monospace" || (style.monospace && name == "arial")) {
        return "Courier New, monospace"
    }
    return style.family
}

protected func mermaidZeroAdvance(code: UInt32): Bool {
    return code == 0xAD || (code >= 0x300 && code <= 0x36F) || (code >= 0x1AB0 && code <= 0x1AFF) || (code >= 0x1DC0 &&
        code <= 0x1DFF) || (code >= 0x200B && code <= 0x200F) || (code >= 0x20D0 && code <= 0x20FF) || (code >= 0xFE00 &&
        code <= 0xFE0F) || (code >= 0xFE20 && code <= 0xFE2F) || (code >= 0xE0100 && code <= 0xE01EF) || code == 0xFEFF
}

protected func mermaidWide(code: UInt32): Bool {
    return (code >= 0x1100 && code <= 0x115F) || (code >= 0x2E80 && code <= 0xA4CF) || (code >= 0xAC00 && code <= 0xD7A3) ||
        (code >= 0xF900 && code <= 0xFAFF) || (code >= 0xFE30 && code <= 0xFE4F) || (code >= 0xFF00 && code <= 0xFF60) ||
        (code >= 0xFFE0 && code <= 0xFFE6) || code >= 0x10000
}

// This is a font-fact helper for the existing mindmap geometry, not a render mode.
// The exact shared Arial table is rounded at the same point as its former table.
protected func mermaidArialNaturalWidth(text: String): Float64 {
    let (advance, em, _, _) = mermaidFontFacts(0)
    var units: Int64 = 0
    for (r in text.runes()) {
        let code = UInt32(r)
        if (code < 32) {
            continue
        }
        if (code < 127) {
            units += Int64(Float64(advance[Int64(code) - 32]) * 1000.0 / em + 0.5)
        } else if (code == 0xAD || (code >= 0x300 && code <= 0x36F) || (code >= 0x200B && code <= 0x200F) || (code >=
            0xFE00 && code <= 0xFE0F) || code == 0xFEFF) {
            continue
        } else if (mermaidWide(code)) {
            units += 1000
        } else {
            units += 580
        }
    }
    return Float64(units) * 0.016
}

protected func mermaidTextClusters(text: String): Int64 {
    var count: Int64 = 0
    var joined = false
    var regional = false
    var previousEmoji = false
    for (cluster in mermaidGraphemes(text)) {
        let compact = mermaidCompactEmojiFamily(cluster)
        for (r in cluster.runes()) {
            let code = UInt32(r)
            if (code == 0x200D) {
                joined = previousEmoji && compact
                continue
            }
            if (mermaidZeroAdvance(code) || (code >= 0x1F3FB && code <= 0x1F3FF)) {
                continue
            }
            if (joined) {
                joined = false
                if (mermaidEmojiCode(code)) {
                    previousEmoji = true
                    continue
                }
            }
            if (code >= 0x1F1E6 && code <= 0x1F1FF) {
                if (regional) {
                    regional = false
                    continue
                }
                regional = true
            } else {
                regional = false
            }
            previousEmoji = mermaidEmojiCode(code)
            count++
        }
    }
    return count
}

@When[os == "Windows"]
private func mermaidUsesCjkSerif(primary: String, text: String): Bool {
    if (primary == "simsun" || primary == "宋体") {
        return true
    }
    if (primary == "serif") {
        for (r in text.runes()) {
            let code = UInt32(r)
            if ((code >= 0x3400 && code <= 0x9FFF) || (code >= 0x20000 && code <= 0x2FA1F)) {
                return true
            }
        }
    }
    return false
}

@When[os != "Windows"]
private func mermaidUsesCjkSerif(primary: String, _: String): Bool {
    return primary == "simsun" || primary == "宋体"
}

protected func mermaidStyledTextMetrics(text: String, style: MermaidFontStyle,
    placements!: ?ArrayList<MermaidPositionedGlyph> = None, autoKerning!: Bool = false, cssWeight!: ?Float64 = None,
    facts!: ?ArrayList<MermaidTextClusterFact> = None, extendedArial!: Bool = false): MermaidTextMetrics {
    mermaidValidateFont(style)
    let primary = mermaidPrimaryFont(mermaidResolvedFontFamily(style))
    let courier = primary == "courier new"
    // The Windows Han serif fallback uses halfwidth Latin cells. Keep the
    // generic family in the SVG and treat these host-dependent facts as estimates.
    let cjkSerif = mermaidUsesCjkSerif(primary, text)
    let known = primary == "arial" || courier
    let actualWeight = cssWeight.getOrDefault({=> Float64(style.weight)})
    let uncertainWeight = cssWeight.isSome() && actualWeight != 400.0 && actualWeight != 700.0
    let face = (if (courier) {
        4
    } else {
        0
    }) + (if (style.italic) {
        2
    } else {
        0
    }) + (if (actualWeight > 500.0) {
        1
    } else {
        0
    })
    let useCanvasArial = extendedArial && primary == "arial" && face == 0 && actualWeight == 400.0
    let (advance, em, fontAscent, fontDescent) = mermaidFontFacts(face)
    let otherFace = if (face % 2 == 0) {
        face + 1
    } else {
        face - 1
    }
    let (otherAdvance, _, otherAscent, otherDescent) = mermaidFontFacts(otherFace)
    var width = 0.0
    // Geometry follows actual the renderer canvas; SVG draw ink retains cross-space kern.
    var drawExtra = 0.0
    var previousCode: UInt32 = 0
    var widest = 0.0
    var clusters: Int64 = 0
    var approximate = !known || (actualWeight != 400.0 && actualWeight != 700.0)
    var fallback = !known
    var joined = false
    var regional = false
    var previousEmoji = false
    for (cluster in mermaidGraphemes(text)) {
        var clusterApproximate = !known || (actualWeight != 400.0 && actualWeight != 700.0)
        let startWidth = width
        let startDrawExtra = drawExtra
        var startPairShift = 0.0
        var startCanvasPair = 0.0
        var firstDrawable = true
        let startClusters = clusters
        let compact = mermaidCompactEmojiFamily(cluster)
        for (r in cluster.runes()) {
            let code = UInt32(r)
            if (r == r'\r' || r == r'\n') {
                widest = max(widest, width + max(0.0, Float64(clusters)) * style.letterSpacing)
                width = 0.0
                drawExtra = 0.0
                previousCode = 0
                clusters = 0
                joined = false
                regional = false
                previousEmoji = false
                continue
            }
            if (code == 0x200D) {
                clusterApproximate = true
                fallback = true
                joined = previousEmoji && compact && clusters > 0
                if (clusters == 0) {
                    width += style.size
                    clusters++
                }
                continue
            }
            if (code >= 0x1F3FB && code <= 0x1F3FF) {
                clusterApproximate = true
                fallback = true
                if (clusters == 0) {
                    width += style.size * 2.0
                    clusters++
                }
                continue
            }
            if (mermaidZeroAdvance(code)) {
                if (code != 0xAD) {
                    clusterApproximate = true
                    fallback = true
                    if (clusters == 0 && ((code >= 0x300 && code <= 0x36F) || (code >= 0x1AB0 && code <= 0x1AFF))) {
                        width += style.size
                        clusters++
                    }
                }
                continue
            }
            if (joined) {
                joined = false
                if (mermaidEmojiCode(code)) {
                    previousEmoji = true
                    continue
                }
            }
            if (code >= 0x1F1E6 && code <= 0x1F1FF) {
                clusterApproximate = true
                fallback = true
                if (regional) {
                    regional = false
                    continue
                }
                regional = true
            } else {
                regional = false
            }
            var units: Int64 = -1
            // Use proportional fallback advances for unmeasured fonts. The original
            // font and the separate conservative ink bounds are retained for drawing.
            if (code >= 32 && code < 127) {
                units = advance[Int64(code) - 32]
            } else if (code >= 160 && code < 256) {
                units = advance[Int64(code) - 160 + 95]
            } else if (primary == "arial" && face == 0 && actualWeight == 400.0) {
                if (useCanvasArial && ((code >= 0x400 && code < 0x530) || (code >= 0x2600 && code < 0x2700))) {
                    units = mermaidArialCanvasAdvance(code)
                }
                if (units < 0) { units = mermaidArialExtendedAdvance(code) }
                if (units >= 0) {
                    // The extended data does not include contextual kerning
                    // and fallback selection can depend on the host.
                    clusterApproximate = true
                    fallback = true
                }
            }
            if (units >= 0) {
                if (uncertainWeight) {
                    let index = if (code < 127) {
                        Int64(code) - 32
                    } else {
                        Int64(code) - 160 + 95
                    }
                    units = max(units, otherAdvance[index])
                }
                var pair = if (!cjkSerif && autoKerning && previousCode != 0) {
                    let adjustment = if (useCanvasArial && previousCode >= 0x400 && previousCode < 0x530 &&
                        code >= 0x400 && code < 0x530) {
                        mermaidArialCanvasKern(previousCode, code)
                    } else { mermaidFontKerning(face, previousCode, code) }
                    Float64(adjustment) * style.size / em
                } else {
                    0.0
                }
                if (!cjkSerif && uncertainWeight && autoKerning && previousCode != 0) {
                    pair = max(0.0, max(pair, Float64(mermaidFontKerning(otherFace, previousCode, code)) * style.size /
                        em))
                }
                let canvasPair = if (previousCode == 32 || code == 32) {
                    0.0
                } else {
                    pair
                }
                width += canvasPair
                drawExtra += pair - canvasPair
                if (firstDrawable) {
                    startPairShift = pair
                    startCanvasPair = canvasPair
                }
                firstDrawable = false
                previousCode = code
                let advancePx = Float64(units) * style.size / em
                let step = if (cjkSerif && (code < 127 || code == 160)) {
                    style.size / 2.0
                } else if (!known && code != 32 && code != 160) {
                    max(style.size * 0.28, advancePx)
                } else {
                    advancePx
                }
                if (step + pair + style.letterSpacing < 0.0) {
                    clusterApproximate = true
                }
                width += step
            } else {
                previousCode = 0
                firstDrawable = false
                clusterApproximate = true
                fallback = true
                width += style.size * if (r == r'\t') {
                    4.0 * Float64(advance[0]) / em
                } else if (code >= 0x1F000 && code <= 0x1FAFF) {
                    2.0
                } else if (mermaidWide(code) || (code >= 0x590 && code <= 0x8FF)) {
                    1.0
                } else {
                    0.58
                }
            }
            previousEmoji = mermaidEmojiCode(code)
            clusters++
        }
        if (let Some(advance) <- mermaidEmojiAdvance(cluster)) {
            width = startWidth + style.size * advance
            clusterApproximate = true
            fallback = true
        } else if (mermaidEmojiCluster(cluster) && width - startWidth < style.size * 2.0) {
            width = startWidth + style.size * 2.0
            clusterApproximate = true
            fallback = true
        }
        approximate = approximate || clusterApproximate
        if (!cluster.contains("\n") && !cluster.contains("\r")) {
            if (let Some(output) <- facts) {
                output.add(
                    MermaidTextClusterFact(cluster, max(0.0, width - startWidth - startCanvasPair), startCanvasPair,
                        startPairShift, clusters - startClusters, clusterApproximate))
            }
        }
        if (let Some(output) <- placements) {
            if (!cluster.contains("\n") && !cluster.contains("\r")) {
                let emoji = mermaidEmojiCluster(cluster)
                let glyphFont = MermaidFontStyle(family: if (emoji) {
                    mermaidEmojiFamily()
                } else {
                    style.family
                }, size: style.size, weight: style.weight, italic: style.italic, monospace: if (emoji) {
                    false
                } else {
                    style.monospace
                }, lineHeight: style.lineHeight, letterSpacing: 0.0, baselineShift: style.baselineShift)
                output.add(
                    MermaidPositionedGlyph(cluster,
                        startWidth + startDrawExtra + startPairShift + Float64(startClusters) * style.letterSpacing,
                        max(0.0, width + drawExtra - startWidth - startDrawExtra - startPairShift), glyphFont,
                        clusterApproximate || emoji))
            }
        }
    }
    width = max(0.0, max(widest, width + max(0.0, Float64(clusters)) * style.letterSpacing))
    let ascent = max((if (uncertainWeight) {
        max(fontAscent, otherAscent)
    } else {
        fontAscent
    }) / em, if (fallback) {
        1.1
    } else {
        0.0
    }) * style.size
    let descent = max((if (uncertainWeight) {
        max(fontDescent, otherDescent)
    } else {
        fontDescent
    }) / em, if (fallback) {
        0.35
    } else {
        0.0
    }) * style.size
    if (!mermaidFinite(width) || !mermaidFinite(ascent) || !mermaidFinite(descent) ||
        !mermaidFinite(style.size * style.lineHeight)) {
        throw IllegalArgumentException("Font input exceeds finite text geometry")
    }
    return MermaidTextMetrics(width, ascent, descent, style.size * style.lineHeight, approximate: approximate)
}

public class MermaidTextIdentity {
    public static func field(value: String): String {
        return "${value.size}:" + value
    }
    public static func font(style: MermaidFontStyle): String {
        return field(style.family) +
            ":${style.size.toBits()}:${style.weight}:${style.italic}:${style.monospace}:${style.lineHeight.toBits()}:${style.letterSpacing.toBits()}:${style.baselineShift.toBits()}"
    }
}

protected func mermaidEmojiCluster(text: String): Bool {
    for (r in text.runes()) {
        let code = UInt32(r)
        if ((code >= 0x1F000 && code <= 0x1FAFF) || code == 0xFE0F || code == 0x20E3) {
            return true
        }
    }
    return false
}

protected func mermaidEmojiCode(code: UInt32): Bool {
    return code >= 0x1F000 && code <= 0x1FAFF
}

@When[os == "Windows"]
private func mermaidEmojiAdvance(cluster: String): ?Float64 {
    // Use the common Segoe UI Emoji cell advance for a single glyph.
    // Unmeasured multi-symbol sequences retain the conservative fallback.
    if (cluster.size < 4) {
        return None<Float64>
    }
    let runes = cluster.toRuneArray()
    return if ((runes.size == 1 && mermaidEmojiCode(UInt32(runes[0]))) || mermaidCompactEmojiFamily(cluster)) {
        Some(2812.0 / 2048.0)
    } else {
        None<Float64>
    }
}

@When[os != "Windows"]
private func mermaidEmojiAdvance(_: String): ?Float64 {
    return None<Float64>
}

@When[os == "macOS"]
protected func mermaidEmojiFamily(): String {
    return "Apple Color Emoji"
}

@When[os == "Windows"]
protected func mermaidEmojiFamily(): String {
    return "Segoe UI Emoji"
}

@When[os != "macOS" && os != "Windows"]
protected func mermaidEmojiFamily(): String {
    return "Noto Color Emoji"
}

// Only the legacy family forms actually supported by the recorded Mac font are
// compacted. Unknown ZWJ combinations retain every base's conservative advance.
@When[os == "macOS"]
private func mermaidCompactEmojiFamily(text: String): Bool {
    let parts = text.split("\u{200D}")
    let man = "\u{1F468}";
    let woman = "\u{1F469}";
    let boy = "\u{1F466}";
    let girl = "\u{1F467}"
    if (parts.size < 2 || parts.size > 4 || (parts[0] != man && parts[0] != woman)) {
        return false
    }
    if (parts.size == 2) {
        return parts[1] == boy || parts[1] == girl
    }
    let twoParents = (parts[0] == man && (parts[1] == man || parts[1] == woman)) || (parts[0] == woman && parts[1] ==
        woman)
    if (parts.size == 3 && twoParents) {
        return parts[2] == boy || parts[2] == girl
    }
    let child = if (twoParents) {
        2
    } else {
        1
    }
    if (parts.size != child + 2) {
        return false
    }
    return (parts[child] == boy && parts[child + 1] == boy) || (parts[child] == girl && (parts[child + 1] == girl ||
        parts[child + 1] == boy))
}

@When[os == "Windows"]
private func mermaidCompactEmojiFamily(text: String): Bool {
    return text == "\u{1F469}\u{200D}\u{1F4BB}" || text == "\u{1F468}\u{200D}\u{1F4BB}"
}

@When[os != "macOS" && os != "Windows"]
private func mermaidCompactEmojiFamily(_: String): Bool {
    return false
}
