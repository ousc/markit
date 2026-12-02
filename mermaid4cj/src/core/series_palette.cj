package mermaid4cj.core

import std.collection.{HashMap, ArrayList}
import std.math.{pow, sqrt}

// Split Mermaid's xyChart palette at commas outside CSS color functions.
private func xySeriesColors(text: String): Array<String> {
    let items = ArrayList<String>()
    var start: Int64 = 0
    var depth: Int64 = 0
    for (i in 0..text.size) {
        if (text[i] == b'(') { depth++ }
        else if (text[i] == b')') { depth-- }
        else if (text[i] == b',' && depth == 0) {
            items.add(text[start..i].trimAscii())
            start = i + 1
        }
    }
    items.add(text[start..].trimAscii())
    return items.toArray()
}

// One request owns eight slots. No preset calculation or global palette cursor.
protected class SeriesPalette {
    private let colors: Array<String>
    private let fallbacks: Array<String>
    private let origins: Array<?MermaidConfigDeclaration>
    private let explicitSlots: Array<Bool>
    private let css: Bool
    private let facts: HashMap<String, String>
    private let currentColor: ?String
    protected SeriesPalette(options: MermaidRenderOptions, kind: DiagramKind, currentColor!: ?String = None) {
        this.currentColor = currentColor
        css = options.cssVariables
        facts = options.resolvedVariables
        let defaults = ["#4c78a8", "#f58518", "#54a24b", "#e45756", "#72b7b2", "#eeca3b", "#b279a2", "#9d755d"]
        colors = defaults.clone()
        fallbacks = defaults.clone()
        origins = Array<?MermaidConfigDeclaration>(8, {_ => None})
        explicitSlots = Array<Bool>(8, {_ => false})
        let prefix = match (kind) {
            case DiagramKind.Pie => "pie";
            case DiagramKind.Radar | DiagramKind.Mindmap | DiagramKind.Timeline => "cScale";
            case DiagramKind.GitGraph => "git";
            case _ => ""
        }
        let first = match (kind) {
            case DiagramKind.Radar | DiagramKind.Timeline | DiagramKind.GitGraph => 0
            case _ => 1
        }
        let values = options.config.themeVariables
        var chartColors = Array<String>()
        if (let DiagramKind.XyChart <- kind && let Some(vars) <- values &&
            let Some(MermaidThemeValue.Text(list)) <- vars.get("xyChart.plotColorPalette")) {
            chartColors = xySeriesColors(list)
        }
        for (i in 0..8) {
            var selected: ?String = None
            if (i < options.seriesColors.size) {
                selected = options.seriesColors[i]
            } else if (chartColors.size > 0) {
                selected = Some(chartColors[i % chartColors.size])
                origins[i] = options.configDeclaration("themeVariables.xyChart.plotColorPalette")
            } else if (!prefix.isEmpty()) {
                let key = prefix + "${i + first}"
                if (let Some(vars) <- values) {
                    if (let Some(MermaidThemeValue.Text(value)) <- vars.get(key)) {
                        selected = value
                    }
                }
                origins[i] = options.configDeclaration("themeVariables." + key)
            }
            if (let Some(value) <- selected) {
                if (mermaidSeriesColorValid(value)) {
                    colors[i] = classMemberTrimJs(value)
                    match (kind) {
                        case DiagramKind.Radar | DiagramKind.XyChart | DiagramKind.GitGraph | DiagramKind.Timeline => ()
                        case _ => fallbacks[i] = colors[i]
                    }
                    explicitSlots[i] = true
                }
            }
        }
    }
    protected prop rootProperties: HashMap<String, String> {
        get() {
            let result = HashMap<String, String>()
            for (i in 0..8) {
                if (explicitSlots[i]) {
                    result["--mmd-series-${i + 1}"] = colors[i]
                }
            }
            return result
        }
    }
    protected func declaration(index: Int64): ?MermaidConfigDeclaration {
        return origins[slot(index)]
    }
    protected func color(index: Int64, variables!: HashMap<String, String> = HashMap<String, String>()): String {
        let at = slot(index)
        let environment = facts.clone()
        for ((name, value) in variables) {
            environment[name] = value
        }
        if (css) {
            return "var(--mmd-series-${at + 1}," + mermaidCssColorText(fallbacks[at]) + ")"
        }
        return mermaidThemeLiteralPaint(environment.get("--mmd-series-${at + 1}") ?? colors[at], environment,
            facts: MermaidStaticColorFacts(currentColor: currentColor ?? environment.get("color")))
    }
    protected func ink(index: Int64, variables!: HashMap<String, String> = HashMap<String, String>()): ?String {
        let at = slot(index)
        if (!explicitSlots[at]) {
            return None
        }
        let environment = facts.clone()
        for ((name, value) in variables) {
            environment[name] = value
        }
        let value = environment.get("--mmd-series-${at + 1}") ?? colors[at]
        return mermaidContrastInk(value, css, environment, currentColor: currentColor)
    }
    private func slot(index: Int64): Int64 {
        return ((index % 8) + 8) % 8
    }
}

protected func mermaidContrastInk(value: String, css: Bool, environment: HashMap<String, String>,
    currentColor!: ?String = None, opacity!: Float64 = 1.0): ?String {
    let lower = value.trimAscii().toAsciiLower()
    // the renderer only computes contrast for these traditional concrete colors.
    if (lower.contains("var(") || (!(lower.startsWith("#") || lower.startsWith("rgb(") || lower.startsWith("rgba(") ||
        lower.startsWith("hsl(") || lower.startsWith("hsla(")) && !mermaidOutputNamedColor(lower).isSome())) {
        return None
    }
    if (let Some(color) <- mermaidParseOutputColor(value)) {
        if (color.alpha * opacity < 0.5) {
            return None
        }
        let luminance = 0.2126 * mermaidContrastLinear(color.red) + 0.7152 * mermaidContrastLinear(color.green) +
            0.0722 * mermaidContrastLinear(color.blue)
        let even = sqrt(1.05 * (mermaidContrastLinear(31.0) + 0.05)) - 0.05
        let light = luminance > even
        let name = if (light) {
            "--mmd-fg-on-light"
        } else {
            "--mmd-fg-on-dark"
        }
        let fallback = if (light) {
            "#1f1f1f"
        } else {
            "#fff"
        }
        return if (css) {
            "var(" + name + "," + fallback + ")"
        } else {
            mermaidThemeLiteralPaint(environment.get(name) ?? fallback, environment,
                facts: MermaidStaticColorFacts(currentColor: currentColor ?? environment.get("color")))
        }
    }
    return None
}

private func mermaidContrastLinear(value: Float64): Float64 {
    let channel = value / 255.0
    return if (channel <= 0.04045) {
        channel / 12.92
    } else {
        pow((channel + 0.055) / 1.055, 2.4)
    }
}

protected func mermaidSeriesColorValid(value: String): Bool {
    let text = classMemberTrimJs(value)
    if (text.isEmpty() || text.toRuneArray().size > 200) {
        return false
    }
    let syntax = StringBuilder()
    let punctuation: Array<UInt32> = [95, 35, 37, 46, 44, 43, 45, 47, 40, 41]
    for (rune in text.runes()) {
        if (mermaidStyledSpace(rune.toString())) {
            syntax.append(" ");
            continue
        }
        let ch = UInt32(rune)
        if (!((ch >= 97 && ch <= 122) || (ch >= 65 && ch <= 90) || (ch >= 48 && ch <= 57) || punctuation.contains(ch))) {
            return false
        }
        syntax.append(rune)
    }
    if (!text.contains("(")) {
        let lower = text.toAsciiLower()
        return mermaidColorHex(lower).isSome() || mermaidOutputNamedColor(lower).isSome() || lower == "transparent" ||
            lower == "currentcolor"
    }
    let functions = ["rgb", "rgba", "hsl", "hsla", "hwb", "lab", "lch", "oklab", "oklch", "color", "color-mix",
        "light-dark", "var"]
    let tokens = mermaidCssTokens(syntax.toString())
    var depth: Int64 = 0
    var previous: ?MermaidCssToken = None
    for (i in 0..tokens.size) {
        let token = tokens[i]
        if (token.kind == MermaidCssTokenKind.Function) {
            depth++
            if (!functions.contains(token.value.toAsciiLower())) {
                return false
            }
            if (token.value.toAsciiLower() == "var") {
                var next = i + 1
                while (next < tokens.size && tokens[next].kind == MermaidCssTokenKind.Whitespace) {
                    next++
                }
                if (next >= tokens.size || tokens[next].kind != MermaidCssTokenKind.Identifier ||
                    !tokens[next].value.startsWith("--mmd-")) {
                    return false
                }
            }
        } else if (token.kind == MermaidCssTokenKind.Delimiter && token.value == "(") {
            depth++
            if (let Some(name) <- previous) {
                if (name.kind != MermaidCssTokenKind.Identifier || !functions.contains(name.value.toAsciiLower())) {
                    return false
                }
            } else {
                return false
            }
        } else if (token.kind == MermaidCssTokenKind.Delimiter && token.value == ")") {
            depth--;
            if (depth < 0) {
                return false
            }
        }
        if (token.kind != MermaidCssTokenKind.Whitespace) {
            previous = token
        }
    }
    return depth == 0
}
