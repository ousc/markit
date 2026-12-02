package mermaid4cj.core

import std.collection.HashMap

protected func mermaidStyledSvgCss(style: MermaidComputedStyle, color: String, positioned!: Bool = false,
    emoji!: Bool = false, root!: Bool = false, inheritedFont!: ?MermaidComputedStyle = None,
    cssBold!: Bool = false): String {
    let out = StringBuilder()
    for (name in ["font-family", "font-size", "font-weight", "font-style", "font-kerning", "font-variant-ligatures",
        "letter-spacing", "line-height", "baseline-shift", "text-anchor", "dominant-baseline", "alignment-baseline",
        "text-decoration", "text-decoration-line", "text-decoration-color", "fill", "fill-opacity", "stroke",
        "stroke-width", "stroke-opacity", "stroke-dasharray", "stroke-dashoffset", "stroke-linecap", "stroke-linejoin",
        "opacity", "visibility", "display", "paint-order", "color"]) {
        if (let Some(value) <- style.readProperty(name)) {
            if (mermaidSvgFontProperty(name) && inheritedFont.flatMap({parent => parent.readProperty(name)}) == Some(value)) {
                continue
            }
            // In the fixed SVG consumer alignment-baseline does not move
            // a root text element. Materialize that used behavior instead
            // of allowing static backends to apply it to the root glyphs.
            if (root && name == "alignment-baseline") {
                continue
            }
            if (positioned && (name == "letter-spacing" || name == "font-kerning" || name == "font-variant-ligatures")) {
                continue
            }
            if (emoji && name == "font-family") {
                continue
            }
            // In CSS/aligned mode, replace bold numeric weight with CSS variable so the
            // root usedAliases scan detects --_w and writes the alias into the root style.
            let emitValue = if (cssBold && name == "font-weight" &&
                (value == "700" || value == "bold" || value == "bolder")) {
                "var(--_w)"
            } else {
                mermaidCssColorText(value)
            }
            out.append(name);
            out.append(":");
            out.append(emitValue);
            out.append(";")
        }
    }
    if (style.readProperty("fill").isNone()) {
        out.append("fill:");
        out.append(mermaidCssColorText(color));
        out.append(";")
    }
    if (positioned) {
        out.append("letter-spacing:0px;font-kerning:none;font-variant-ligatures:none;")
    }
    if (emoji) {
        out.append("font-family:");
        out.append(mermaidCssColorText(mermaidEmojiFamily()));
        out.append(";")
    }
    return out.toString()
}

protected func mermaidSvgFontProperty(name: String): Bool {
    return name.startsWith("font-") || name == "letter-spacing" || name == "line-height"
}

protected func mermaidSvgFontCss(style: MermaidComputedStyle): String {
    let out = StringBuilder()
    for (name in ["font-family", "font-size", "font-weight", "font-style", "font-kerning", "font-variant-ligatures",
        "letter-spacing", "line-height"]) {
        if (let Some(value) <- style.readProperty(name)) {
            out.append(name + ":" + mermaidCssColorText(value) + ";")
        }
    }
    return out.toString()
}

// Only facts actually emitted by MermaidSvgText's root text element enter the
// selector facet. Caller shape/container attributes belong to its real parent.
protected func mermaidStyledPhysicalRootAttributes(): HashMap<String, String> {
    let attributes = HashMap<String, String>()
    attributes["xml:space"] = "preserve"
    attributes["style"] = ""
    return attributes
}
