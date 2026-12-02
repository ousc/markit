package mermaid4cj.svg

import mermaid4cj.core.*
import mermaid4cj.svg.xml.XmlWriter
import std.collection.{ArrayList, HashMap}

private let svgPaintPropertyNames = ["font-family", "font-size", "font-weight", "font-style", "font-kerning",
    "font-variant-ligatures", "letter-spacing", "line-height", "baseline-shift", "text-anchor", "dominant-baseline",
    "alignment-baseline", "text-decoration", "text-decoration-line", "text-decoration-color", "fill", "fill-opacity",
    "stroke", "stroke-width", "stroke-opacity", "stroke-dasharray", "stroke-dashoffset", "stroke-linecap",
    "stroke-linejoin", "opacity", "visibility", "display", "paint-order", "color"]

// The root installs the private theme roles and any authored root declarations.
// Public token defaults normally belong to those roles' fallback arguments.
internal class SvgPaintScope {
    private let inherited = HashMap<String, String>()
    private let fallbacks = HashMap<String, String>()
    private let hasAuthorCss: Bool

    SvgPaintScope(root: MermaidComputedStyle, options: MermaidRenderOptions) {
        hasAuthorCss = (options.config.themeCSS ?? "") != ""
        let rootVariables = root.specifiedCustomProperties
        let hostVariables = options.resolvedVariables
        // A stylesheet can alter a private alias in the computed cascade
        // independently of the fixed root aliases emitted by ThemePaints.
        if (!hasAuthorCss) {
            for (name in ["--_bg", "--_fg", "--_m", "--_l", "--_s", "--_a", "--_b", "--_c"]) {
                if (let Some(value) <- root.readProperty(name) && !hostVariables.contains(name)) {
                    inherited[name] = value
                }
            }
        }
        if (options.cssVariables) {
            for ((name, _) in rootVariables) {
                if (let Some(value) <- root.readProperty(name)) {
                    inherited[name] = value
                }
            }
        }
        for ((name, value) in options.tokens.variables()) {
            if (!hostVariables.contains(name) && !rootVariables.contains(name)) {
                fallbacks[name] = value
            }
        }
    }

    func inheritsVariable(name: String, value: String): Bool {
        return inherited.get(name) == Some(value)
    }

    func isFallbackVariable(name: String, value: String): Bool {
        return fallbacks.get(name) == Some(value)
    }

    // A local stylesheet declaration may intentionally repeat the same font
    // as its parent and pin it there. Preserve that cascade when present.
    func canInheritFont(): Bool {
        return !hasAuthorCss
    }
}

private func svgPaintFontProperty(name: String): Bool {
    return name.startsWith("font-") || name == "letter-spacing" || name == "line-height"
}

private func svgPaintTextProperty(name: String): Bool {
    return svgPaintFontProperty(name) || name == "baseline-shift" || name == "text-anchor" ||
        name == "dominant-baseline" || name == "alignment-baseline" || name.startsWith("text-decoration")
}

private func svgPaintUsesFont(value: String): Bool {
    // Absolute px, percentages of the SVG viewport, and bare numbers do not
    // need the local font. Preserve font facts for relative units and live CSS.
    if (value == "none") {
        return false
    }
    for (c in value.runes()) {
        if ((c < r'0' || c > r'9') && c != r'.' && c != r'-' && c != r'+' && c != r',' && c != r'%' &&
            c != r' ' && c != r'\t' && c != r'p' && c != r'x') {
            return true
        }
    }
    return false
}

private func svgPaintReferences(name: String, references: ArrayList<String>): Bool {
    for (value in references) {
        if (value.contains(name)) {
            return true
        }
    }
    return false
}

private func appendSvgPaintProperty(out: StringBuilder, name: String, value: String): Unit {
    out.append(name)
    out.append(":")
    out.append(mermaidCssColorText(value))
    out.append(";")
}

private let svgPresentationProperties = ["fill", "fill-opacity", "stroke", "stroke-width", "stroke-opacity",
    "stroke-dasharray", "stroke-dashoffset", "stroke-linecap", "stroke-linejoin", "color", "opacity", "display",
    "visibility", "paint-order", "font-family", "font-size", "font-weight", "font-style", "letter-spacing",
    "baseline-shift", "text-anchor", "dominant-baseline", "alignment-baseline", "text-decoration"]

internal func svgDefaultPaint(name: String): ?String {
    return match (name) {
        case "fill" => Some("black")
        case "stroke" => Some("none")
        case "stroke-width" => Some("1")
        case _ => None
    }
}

// The projections above already materialize computed values. Move simple
// declarations onto SVG attributes only when the caller's cascade permits it.
internal func appendSvgElementPaint(out: XmlWriter, css: String, compact: Bool,
    existing!: (String) -> ?String = {_ => None}, parentColor!: ?String = None,
    inherited!: (String) -> ?String = {_ => None}): Unit {
    if (css.isEmpty()) {
        return
    }
    if (!compact || css.contains("\"") || css.contains("'") || css.contains("\\") || css.contains("!") ||
        css.contains("/*") || css.contains("{") || css.contains("}")) {
        out.attribute("style", css)
        return
    }
    let names = ArrayList<String>()
    let values = HashMap<String, String>()
    for (declaration in css.split(";")) {
        if (declaration.isEmpty()) {
            continue
        }
        var depth = 0
        for (c in declaration.runes()) {
            if (c == r'(') {
                depth++
            } else if (c == r')') {
                depth--
            }
        }
        if (let Some(at) <- declaration.indexOf(":") && at > 0 && depth == 0) {
            let name = declaration[..at]
            if (!values.contains(name)) {
                names.add(name)
            }
            values[name] = declaration[at + 1..]
        } else {
            out.attribute("style", css)
            return
        }
    }
    let remaining = StringBuilder()
    for (name in names) {
        let value = values[name]
        let prior = existing(name)
        if (prior == Some(value) || (name == "color" && parentColor == Some(value)) ||
            (prior.isNone() && ["fill", "stroke", "stroke-width", "stroke-dasharray", "stroke-linejoin",
                "stroke-linecap", "text-anchor"].contains(name) && inherited(name) == Some(value)) ||
            (name == "baseline-shift" && value == "0px")) {
            continue
        }
        if (prior.isNone() && svgPresentationProperties.contains(name)) {
            out.attribute(name, value)
        } else {
            remaining.append(name + ":" + value + ";")
        }
    }
    let remainingCss = remaining.toString()
    if (!remainingCss.isEmpty()) {
        out.attribute("style", remainingCss)
    }
}

// Serialize selected paint once from the existing computed facts. Use leaf
// only for shapes with no text descendants, and inheritedFont only for an
// actual emitted ancestor that already supplies these font facts.
internal func compactSvgPaintCss(style: MermaidComputedStyle, fallbackFill: String,
    scope!: ?SvgPaintScope = None, leaf!: Bool = false, inheritedFont!: ?MermaidComputedStyle = None,
    overrides!: ?HashMap<String, String> = None, custom!: Bool = true): String {
    let read = {name: String =>
        if (let Some(value) <- overrides.flatMap({values => values.get(name)})) {
            Some(value)
        } else {
            style.readProperty(name)
        }
    }
    let omitText = leaf && !svgPaintUsesFont(read("stroke-width") ?? "1") &&
        !svgPaintUsesFont(read("stroke-dasharray") ?? "none") && !svgPaintUsesFont(read("stroke-dashoffset") ?? "0")
    let parentFont = if (scope.map({v => v.canInheritFont()}) ?? false) { inheritedFont } else { None<MermaidComputedStyle> }
    let out = StringBuilder()
    let publicReferences = ArrayList<String>()
    for (name in svgPaintPropertyNames) {
        if (omitText && svgPaintTextProperty(name)) {
            continue
        }
        if (let Some(value) <- read(name)) {
            if (svgPaintFontProperty(name) && parentFont.flatMap({v => v.readProperty(name)}) == Some(value)) {
                continue
            }
            appendSvgPaintProperty(out, name, value)
            if (custom && value.contains("--mmd-")) {
                publicReferences.add(value)
            }
        }
    }
    if (read("fill").isNone()) {
        appendSvgPaintProperty(out, "fill", fallbackFill)
        if (custom && fallbackFill.contains("--mmd-")) {
            publicReferences.add(fallbackFill)
        }
    }
    if (custom) {
        let own = style.specifiedCustomProperties
        let properties = style.properties
        for ((name, value) in properties) {
            if (name.startsWith("--") && value.contains("--mmd-") &&
                (own.contains(name) || !(scope.map({root => root.inheritsVariable(name, value)}) ?? false))) {
                publicReferences.add(value)
            }
        }
        for ((name, value) in properties) {
            if (!name.startsWith("--")) {
                continue
            }
            if (let Some(root) <- scope && !own.contains(name)) {
                if (root.inheritsVariable(name, value)) {
                    continue
                }
                if (root.isFallbackVariable(name, value) && !svgPaintReferences(name, publicReferences)) {
                    continue
                }
            }
            appendSvgPaintProperty(out, mermaidCssIdentifier(name), value)
        }
    }
    return out.toString()
}
