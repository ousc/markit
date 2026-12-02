package mermaid4cj.core

public interface MermaidTextMeasurer {
    // Return a new identity whenever measurements change. Unknown/mutable
    // implementations default to no layout/output reuse; parsing is independent.
    func cacheIdentity(): ?String {
        return None
    }
    func shapingPolicy(): MermaidTextShaping {
        return MermaidTextShaping.Unkerned
    }
    // The request preserves the actual CSS numeric weight, independently of the
    // source-compatible Int64 FontStyle projection. Old hosts remain callable.
    func measureText(text: String, style: MermaidFontStyle, cssWeight: Float64, shaping: MermaidTextShaping): MermaidTextMetrics {
        mermaidValidateTypography(style, cssWeight)
        let measured = measureText(text, style)
        if (!measured.approximate && cssWeight == Float64(style.weight) && shaping == shapingPolicy()) {
            return measured
        }
        // Preserve the host's actual advance. Uncertain shaping/weight is an
        // approximation flag, not a fabricated advance used to position glyphs.
        // The measured-plan consumer reserves conservative ink separately.
        return MermaidTextMetrics(measured.width, measured.ascent, measured.descent, measured.lineHeight,
            approximate: true)
    }
    func measureText(text: String): Float64
    func countLines(text: String): Int64
    // Existing two-method implementations remain source-compatible. Hosts that
    // know the actual font can override this overload with precise metrics.
    func measureText(text: String, style: MermaidFontStyle): MermaidTextMetrics {
        mermaidValidateFont(style)
        let legacyWidth = measureText(text)
        let trackedWidth = legacyWidth * style.size / 16.0 + Float64(max(0, mermaidTextClusters(text))) * style
            .letterSpacing
        if (!mermaidFinite(legacyWidth) || legacyWidth < 0.0 || !mermaidFinite(trackedWidth) ||
            !mermaidFinite(style.size * style.lineHeight)) {
            throw IllegalArgumentException("Legacy measurer exceeds finite text geometry")
        }
        return MermaidTextMetrics(max(0.0, trackedWidth), style.size * 0.8, style.size * 0.2,
            style.size * style.lineHeight, approximate: true)
    }
}

public class DefaultMermaidTextMeasurer <: MermaidTextMeasurer {
    public DefaultMermaidTextMeasurer() {}
    public func cacheIdentity(): ?String {
        return Some("mermaid4cj.styled-font-facts.v5")
    }

    public func measureText(text: String, style: MermaidFontStyle): MermaidTextMetrics {
        return mermaidStyledTextMetrics(text, style)
    }

    public func measureText(text: String, style: MermaidFontStyle, cssWeight: Float64, shaping: MermaidTextShaping): MermaidTextMetrics {
        return mermaidRequestedTextMetrics(text, style, cssWeight, shaping)
    }

    public func measureText(text: String): Float64 {
        var width = 0.0
        for (r in text.runes()) {
            width += measureRune(r)
        }
        return width
    }

    public func countLines(text: String): Int64 {
        var lines: Int64 = 1
        var i: Int64 = 0
        while (i < text.size) {
            if (text[i] == b'\n') {
                lines++
            } else if (text[i] == b'\r') {
                lines++
                if (i + 1 < text.size && text[i + 1] == b'\n') {
                    i++
                }
            }
            i++
        }
        return lines
    }

    private func measureRune(r: Rune): Float64 {
        if (r == r' ' || r == r'\t') {
            return 4.0
        }
        if ((r >= r'\u{2E80}' && r <= r'\u{A4CF}') || (r >= r'\u{AC00}' && r <= r'\u{D7AF}') || (r >= r'\u{F900}' &&
            r <= r'\u{FAFF}') || (r >= r'\u{FE10}' && r <= r'\u{FE6F}') || (r >= r'\u{FF00}' && r <= r'\u{FFEF}')) {
            return 16.0
        }
        return 8.0
    }
}
