package mermaid4cj.core

import std.collection.ArrayList

internal func mermaidStyleHasVariables(value: String): Bool {
    for (token in mermaidCssTokens(value)) {
        if (token.kind == MermaidCssTokenKind.Function && token.value.toAsciiLower() == "var") {
            return true
        }
    }
    return false
}

internal func mermaidStyleVariableSyntax(value: String): Bool {
    let tokens = mermaidCssTokens(value)
    for (i in 0..tokens.size) {
        let token = tokens[i]
        if (token.kind == MermaidCssTokenKind.Bad) {
            return false
        }
        if (token.kind != MermaidCssTokenKind.Function || token.value.toAsciiLower() != "var") {
            continue
        }
        var at = i + 1
        while (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
            at++
        }
        if (at >= tokens.size || tokens[at].kind != MermaidCssTokenKind.Identifier || !tokens[at]
            .value
            .startsWith("--") || tokens[at].value.size <= 2) {
            return false
        }
        at++
        while (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
            at++
        }
        if (at >= tokens.size || tokens[at].kind != MermaidCssTokenKind.Delimiter || (tokens[at].value != "," &&
            tokens[at].value != ")")) {
            return false
        }
    }
    return true
}

internal func mermaidStyleIsMath(value: String): Bool {
    for (token in mermaidCssTokens(value)) {
        if (token.kind == MermaidCssTokenKind.Whitespace) {
            continue
        }
        return token.kind == MermaidCssTokenKind.Function && ["calc", "min", "max", "clamp"].contains(
            token.value.toAsciiLower())
    }
    return false
}

internal func mermaidStyleFontFamily(value: String): ?String {
    let tokens = mermaidCssTokens(value);
    var names: Int64 = 0;
    var quoted = false
    for (token in tokens) {
        if (token.kind == MermaidCssTokenKind.Whitespace) {
            continue
        }
        if (token.kind == MermaidCssTokenKind.Delimiter && token.value == ",") {
            if (names == 0) {
                return None
            }
            names = 0
            quoted = false
            continue
        }
        if (token.kind == MermaidCssTokenKind.Quoted && names == 0 && !quoted) {
            names++;
            quoted = true
        } else if (token.kind == MermaidCssTokenKind.Identifier && !quoted &&
            !["inherit", "initial", "unset", "revert", "revert-layer", "default"].contains(token.value.toAsciiLower())) {
            names++
        } else {
            return None
        }
    }
    if (names == 0) {
        return None
    }
    return Some(mermaidCssColorText(value))
}

internal func mermaidStyleSpecifiedValid(name: String, value: String): Bool {
    let text = mermaidCssKeyword(value).getOrDefault({=> ""})
    if (["inherit", "initial", "unset", "revert", "revert-layer"].contains(text)) {
        return true
    }
    if (name.startsWith("--")) {
        return true
    }
    if (!mermaidStyleVariableSyntax(value)) {
        return false
    }
    if (["fill", "stroke", "color", "background-color", "text-decoration-color"].contains(name)) {
        if (text == "none") {
            return name == "fill" || name == "stroke"
        }
        return mermaidIsCssColorSyntax(value)
    }
    if (mermaidStyleHasVariables(value)) {
        return true
    }
    if (name == "font-family") {
        return mermaidStyleFontFamily(value).isSome()
    }
    if (name == "font-style") {
        if (["normal", "italic", "oblique"].contains(text)) {
            return true
        }
        let tokens = mermaidCssTokens(value)
        if (!tokens.isEmpty() && tokens[0].kind == MermaidCssTokenKind.Identifier && tokens[0].value.toAsciiLower() ==
            "oblique") {
            if (let Some(angle) <- mermaidCssTransformAngle(value[tokens[0].end..])) {
                return angle >= -1.5707963267948966 && angle <= 1.5707963267948966
            }
        }
        return false
    }
    if (name == "font-kerning") {
        return ["auto", "normal", "none"].contains(text)
    }
    if (name == "font-weight") {
        if (["normal", "bold", "bolder", "lighter"].contains(text)) {
            return true
        }
        if (let Some(q) <- MermaidCssTokenLengthReader(value, 16.0, 16.0, None).read()) {
            return q.dimension == 0 && q.value >= 1.0 && q.value <= 1000.0
        }
        return false
    }
    if (name == "font-size" || name == "line-height" || name == "letter-spacing" || name == "baseline-shift") {
        if (name == "font-size" &&
            ["xx-small", "x-small", "small", "medium", "large", "x-large", "xx-large", "xxx-large", "smaller", "larger"]
            .contains(text)) {
            return true
        }
        if ((name == "line-height" || name == "letter-spacing") && text == "normal") {
            return true
        }
        if (name == "baseline-shift" && ["baseline", "sub", "super"].contains(text)) {
            return true
        }
        if (let Some(q) <- MermaidCssTokenLengthReader(value, 16.0, 16.0, Some(16.0)).read()) {
            let dimension = q.dimension == 1 || (q.dimension == 0 && (name == "line-height" || (q.value == 0.0 &&
                !mermaidStyleIsMath(value))))
            return dimension && (name == "letter-spacing" || name == "baseline-shift" || q.value >= 0.0 ||
                mermaidStyleIsMath(value))
        }
        return false
    }
    if (name == "dominant-baseline") {
        return ["auto", "use-script", "no-change", "reset-size", "ideographic", "alphabetic", "hanging", "mathematical",
            "central", "middle", "text-after-edge", "text-before-edge"].contains(text)
    }
    if (name == "alignment-baseline") {
        return ["auto", "baseline", "before-edge", "text-before-edge", "middle", "central", "after-edge",
            "text-after-edge", "ideographic", "alphabetic", "hanging", "mathematical"].contains(text)
    }
    if (name == "text-anchor") {
        return ["start", "middle", "end"].contains(text)
    }
    if (name == "stroke-linecap") {
        return ["butt", "round", "square"].contains(text)
    }
    if (name == "stroke-linejoin") {
        return ["miter", "miter-clip", "round", "bevel", "arcs"].contains(text)
    }
    if (name == "font-variant-ligatures") {
        return ["normal", "none", "common-ligatures", "no-common-ligatures", "discretionary-ligatures",
            "no-discretionary-ligatures", "historical-ligatures", "no-historical-ligatures", "contextual",
            "no-contextual"].contains(text)
    }
    if (let Some(valid) <- mermaidSvgGeometrySpecified(name, value)) {
        return valid
    }
    return true
}

internal func mermaidStyleKnownProperty(name: String): Bool {
    return name.startsWith("--") ||
        ["fill", "stroke", "color", "fill-opacity", "stroke-opacity", "opacity", "stroke-width", "stroke-dasharray",
        "stroke-dashoffset", "stroke-linecap", "stroke-linejoin", "stroke-miterlimit", "paint-order", "fill-rule",
        "clip-rule", "font-family", "font-size", "font-weight", "font-style", "font-kerning", "font-variant-ligatures",
        "line-height", "letter-spacing", "text-anchor", "baseline-shift", "dominant-baseline", "alignment-baseline",
        "text-decoration", "text-decoration-line", "text-decoration-color", "padding", "padding-top", "padding-right",
        "padding-bottom", "padding-left", "width", "height", "min-width", "min-height", "max-width", "max-height", "x",
        "y", "dx", "dy", "rx", "ry", "r", "cx", "cy", "transform", "transform-origin", "transform-box", "display",
        "visibility", "background-color"].contains(name)
}

internal func mermaidStyleCanonicalValue(name: String, value: String): String {
    if (name.startsWith("--")) {
        return value
    }
    if (let Some(keyword) <- mermaidCssKeyword(value)) {
        if (["inherit", "initial", "unset", "revert", "revert-layer"].contains(keyword) || (mermaidStyleKnownProperty(
            name) && name != "font-family")) {
            return keyword
        }
    }
    return mermaidCssColorText(value)
}

internal func mermaidStyleFontKind(value: String): String {
    for (token in mermaidCssTokens(value)) {
        if (token.kind == MermaidCssTokenKind.Whitespace) {
            continue
        }
        return if (token.kind == MermaidCssTokenKind.Identifier) {
            token.value.toAsciiLower()
        } else {
            ""
        }
    };
    return ""
}

internal func mermaidStyleFontWithFamily(font: MermaidFontStyle, family: String): MermaidFontStyle {
    return MermaidFontStyle(family: family, size: font.size, weight: font.weight, italic: font.italic,
        monospace: font.monospace, lineHeight: font.lineHeight, letterSpacing: font.letterSpacing,
        baselineShift: font.baselineShift)
}
