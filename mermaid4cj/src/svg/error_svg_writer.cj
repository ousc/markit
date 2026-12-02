package mermaid4cj.svg

import mermaid4cj.core.ThemeTokens
import mermaid4cj.core.{MermaidRenderOptions, MermaidLabelParser, MermaidLabelProfile, MermaidLabelSyntax,
    MermaidFontStyle, MermaidLabelLayout, DefaultMermaidTextMeasurer}

public class ErrorSvgWriter {
    public ErrorSvgWriter() {}

    public func write(title: String, message: String, options: MermaidRenderOptions): String {
        // Trusted error paint is independent of the request that failed.
        let theme = ThemeTokens().resolve(options.cssVariables)
        let requested = if (let Some(width) <- options.availableWidth) {
            if (width.isNaN() || width.isInf() || width <= 0.0) {
                520.0
            } else {
                min(520.0, width)
            }
        } else {
            520.0
        }
        let inset = min(24.0, max(1.0, requested * 0.1))
        let contentWidth = max(1.0, requested - 2.0 * inset)
        // Error UI has always used fixed Arial. Use trusted canonical metrics,
        // independent of a possibly broken host measurer that caused the error.
        let measurer = DefaultMermaidTextMeasurer()
        let profile = MermaidLabelProfile(MermaidLabelSyntax.Literal)
        // Reserve the existing06 worst approximate ink padding (half-em each
        // side) before wrap, so the final measured box still fits its content area.
        let titleLabel = MermaidLabelLayout.measure(
            MermaidLabelParser.parse(title, profile, font: MermaidFontStyle(size: 16.0, weight: 700)),
            measurer: measurer, availableWidth: Some(max(1.0, contentWidth - 16.0)))
        let messageLabel = MermaidLabelLayout.measure(
            MermaidLabelParser.parse(message, profile, font: MermaidFontStyle(size: 13.0)), measurer: measurer,
            availableWidth: Some(max(1.0, contentWidth - 13.0)))
        let width = max(requested, max(titleLabel.width, messageLabel.width) + 2.0 * inset)
        let messageY = inset + titleLabel.height + 12.0
        let height = max(120.0, messageY + messageLabel.height + inset)
        let out = StringBuilder(title.size + message.size + 1024)
        out.append("<svg xmlns=\"http://www.w3.org/2000/svg\" class=\"")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append(
            " mermaid4cj-error\" role=\"img\" viewBox=\"0 0 ${width} ${height}\" width=\"${width}\" height=\"${height}\"")
        if (width > requested) {
            out.append(" data-width-overflow=\"true\"")
        }
        out.append(" style=\"");
        SvgEscaper.appendAttribute(out, theme.rootStyle);
        out.append("\"><title>")
        SvgEscaper.appendText(out, title)
        out.append("</title><desc>")
        SvgEscaper.appendText(out, message)
        out.append("</desc><rect width=\"${width}\" height=\"${height}\" rx=\"6\" fill=\"")
        SvgEscaper.appendAttribute(out, theme.surfaceAlt)
        out.append("\" stroke=\"")
        SvgEscaper.appendAttribute(out, theme.critical)
        out.append("\"/>")
        out.append(MermaidSvgText.write(titleLabel, x: inset, y: inset, color: theme.foreground))
        out.append(MermaidSvgText.write(messageLabel, x: inset, y: messageY, color: theme.foreground))
        out.append("</svg>")
        return out.toString()
    }
}
