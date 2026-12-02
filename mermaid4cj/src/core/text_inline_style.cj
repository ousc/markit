package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}
import std.convert.*

protected func mermaidLabelAttribute(body: String, wanted: String): ?String {
    var at: Int64 = 0
    while (at < body.size) {
        while (at < body.size && (body[at] == b' ' || body[at] == b'\t' || body[at] == b'\n' || body[at] == b'\r')) {
            at++
        }
        let start = at
        while (at < body.size && body[at] != b'=' && body[at] != b' ' && body[at] != b'\t' && body[at] != b'\n' &&
                body[at] != b'\r') {
            at++
        }
        let name = body[start..at].toAsciiLower()
        while (at < body.size && (body[at] == b' ' || body[at] == b'\t')) {
            at++
        }
        if (at >= body.size || body[at] != b'=') {
            if (at == start) {
                at++
            };
            continue
        }
        at++
        while (at < body.size && (body[at] == b' ' || body[at] == b'\t')) {
            at++
        }
        if (at >= body.size) {
            return None
        }
        let quoted = body[at] == b'\'' || body[at] == b'"'
        let delimiter = body[at]
        if (quoted) {
            at++
        }
        let valueStart = at
        while (at < body.size && (if (quoted) {
                body[at] != delimiter
            } else {
                body[at] != b' ' && body[at] != b'\t'
            })) {
            at++
        }
        let value = body[valueStart..at]
        if (name == wanted) {
            return Some(mermaidDecodeEntities(value))
        }
        if (quoted && at < body.size) {
            at++
        }
    }
    return None
}

protected func mermaidLabelColor(value: String): ?String {
    let color = value.trimAscii()
    if (color.isEmpty()) {
        return None
    }
    // Literal named and hexadecimal colors only: never URLs or CSS declarations.
    for (ch in color.toArray()) {
        if (!((ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z') || (ch >= b'0' && ch <= b'9') || ch == b'#')) {
            return None
        }
    }
    return Some(color)
}

// Reuse05's quote/parenthesis-aware CSS parser and one unit/weight resolver.
internal func mermaidInlineDeclarations(body: String): Array<MermaidCssDeclaration> {
    return mermaidInlineDeclarationsFromCss(mermaidLabelAttribute(body, "style").getOrDefault({=> ""}))
}

internal func mermaidInlineDeclarationsFromCss(css: String): Array<MermaidCssDeclaration> {
    let values = HashMap<String, String>();
    let important = HashSet<String>();
    let order = ArrayList<String>()
    for (item in mermaidCssDeclarations(".mmd-inline{" + css + "}")) {
        if (item.scope != mermaidConfigField(".mmd-inline")) {
            continue
        }
        var value = item.value.trimAscii()
        let priority = value.toAsciiLower().endsWith("!important")
        if (priority) {
            value = value[..value.size - 10].trimAscii()
        }
        if (!priority && important.contains(item.name)) {
            continue
        }
        if (!values.contains(item.name)) {
            order.add(item.name)
        }
        values[item.name] = value
        if (priority) {
            important.add(item.name)
        }
    }
    let result = ArrayList<MermaidCssDeclaration>()
    for (name in order) {
        result.add(MermaidCssDeclaration("", name, values.get(name).getOrThrow()))
    }
    return result.toArray()
}

internal func mermaidInlineVariables(declarations: Array<MermaidCssDeclaration>, inherited: HashMap<String, String>): HashMap<String,
    String> {
    let result = inherited.clone()
    for (item in declarations) {
        if (item.name.startsWith("--")) {
            result[item.name] = item.value
        }
    }
    return result
}

private func mermaidLabelLength(value: String, size: Float64, variables: HashMap<String, String>): ?Float64 {
    return mermaidCssLength(value, parentFontSize: size, rootFontSize: 16.0, percentBase: Some(size),
        variables: variables)
}

internal func mermaidInlineFontStyle(declarations: Array<MermaidCssDeclaration>, original: MermaidFontStyle,
    inherited: MermaidFontStyle, variables: HashMap<String, String>, diagnostics: ArrayList<String>): MermaidFontStyle {
    var family = original.family;
    var size = original.size;
    var weight = original.weight
    var italic = original.italic;
    var mono = original.monospace
    var lineHeight = original.lineHeight;
    var letterSpacing = original.letterSpacing;
    var shift = original.baselineShift
    // CSS relative font sizes use the inherited font, not earlier duplicate declarations.
    for (item in declarations) {
        if (item.name == "font-size") {
            if (let Some(n) <- mermaidLabelLength(item.value, inherited.size, variables)) {
                if (mermaidFinite(n) && n >= 0.0) {
                    size = n
                } else {
                    diagnostics.add("Invalid inline label style: font-size:" + item.value)
                }
            } else {
                diagnostics.add("Unresolved inline label style: font-size:" + item.value)
            }
        }
    }
    for (item in declarations) {
        let name = item.name;
        let raw = item.value;
        let value = raw.toAsciiLower()
        if (name.startsWith("--")) {
            continue
        }
        var valid = true
        match (name) {
            case "font-size" => ()
            case "font-family" =>
                if (value.contains("var(")) {
                    valid = false
                } else {
                    family = raw
                    let selected = mermaidPrimaryFont(raw)
                    mono = selected == "monospace" || selected == "courier new"
                }
            case "font-weight" =>
                if (let Some(n) <- mermaidCssFontWeight(MermaidCssNumber.Text(raw), parentWeight: inherited.weight)) {
                    weight = n
                } else {
                    valid = false
                }
            case "font-style" =>
                if (value == "italic" || value == "oblique") {
                    italic = true
                } else if (value == "normal") {
                    italic = false
                } else {
                    valid = false
                }
            case "line-height" =>
                if (value == "normal") {
                    lineHeight = 1.2
                } else if (let Some(n) <- Float64.tryParse(raw)) {
                    if (mermaidFinite(n) && n >= 0.0) {
                        lineHeight = n
                    } else {
                        valid = false
                    }
                } else if (let Some(n) <- mermaidLabelLength(raw, size, variables)) {
                    if (mermaidFinite(n) && n >= 0.0) {
                        lineHeight = if (size > 0.0) {
                            n / size
                        } else {
                            0.0
                        }
                    } else {
                        valid = false
                    }
                } else {
                    valid = false
                }
            case "letter-spacing" =>
                if (value == "normal") {
                    letterSpacing = 0.0
                } else if (let Some(n) <- mermaidLabelLength(raw, size, variables)) {
                    if (mermaidFinite(n)) {
                        letterSpacing = n
                    } else {
                        valid = false
                    }
                } else {
                    valid = false
                }
            case "vertical-align" =>
                if (value == "sub") {
                    shift += size * 0.2
                    size *= 0.75
                } else if (value == "super") {
                    shift -= size * 0.35
                    size *= 0.75
                } else if (value != "baseline") {
                    if (let Some(n) <- mermaidLabelLength(raw, size, variables)) {
                        if (mermaidFinite(n)) {
                            shift -= n
                        } else {
                            valid = false
                        }
                    } else {
                        valid = false
                    }
                }
            case "color" | "fill" | "text-decoration" => ()
            case _ => diagnostics.add("Unsupported inline label style retained in source: " + name)
        }
        if (!valid) {
            diagnostics.add("Invalid or unresolved inline label style: " + name + ":" + raw)
        }
    }
    if (mermaidPrimaryFont(family) == "monospace") {
        mono = true
    }
    return MermaidFontStyle(family: family, size: size, weight: weight, italic: italic, monospace: mono,
        lineHeight: lineHeight, letterSpacing: letterSpacing, baselineShift: shift)
}

internal func mermaidInlinePaint(declarations: Array<MermaidCssDeclaration>, original: ?String,
    diagnostics: ArrayList<String>): ?String {
    var color = original
    for (item in declarations) {
        if (item.name == "color" || item.name == "fill") {
            let candidate = mermaidLabelColor(item.value)
            if (candidate.isSome()) {
                color = candidate
            } else {
                diagnostics.add("Unsupported inline label color retained in source")
            }
        }
    }
    return color
}

internal func mermaidInlineDecoration(declarations: Array<MermaidCssDeclaration>): String {
    for (item in declarations) {
        if (item.name == "text-decoration") {
            return item.value.toAsciiLower()
        }
    }
    return ""
}
