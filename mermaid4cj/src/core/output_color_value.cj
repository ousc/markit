package mermaid4cj.core

import std.collection.{ArrayList, HashMap}

// These are the only upstream theme-variable colors consumed by the renderer’s
// current eight families. Other raw config values remain parser metadata.
protected func mermaidIsOutputColorKey(name: String): Bool {
    for (i in 1..9) {
        if (name == "pie${i}" || name == "cScale${i}") {
            return true
        }
    }
    return false
}

protected func mermaidOutputColorStatus(value: String): Int64 {
    let tokens = mermaidCssTokens(value)
    let stack = ArrayList<String>()
    var deferred = false
    var present = false
    for (index in 0..tokens.size) {
        let token = tokens[index]
        if (token.kind == MermaidCssTokenKind.Bad) {
            return -1
        }
        if (token.kind != MermaidCssTokenKind.Whitespace) {
            present = true
        }
        if (token.kind == MermaidCssTokenKind.Function) {
            let name = token.value.toAsciiLower()
            // An SVG paint URL is not a CSS color, including inside var fallback.
            if (name == "url") {
                return -1
            }
            if (name == "var") {
                var next = index + 1
                while (next < tokens.size && tokens[next].kind == MermaidCssTokenKind.Whitespace) {
                    next++
                }
                if (next >= tokens.size || tokens[next].kind != MermaidCssTokenKind.Identifier ||
                    !tokens[next].value.startsWith("--") || tokens[next].value.size <= 2) {
                    return -1
                }
                next++
                while (next < tokens.size && tokens[next].kind == MermaidCssTokenKind.Whitespace) {
                    next++
                }
                if (next >= tokens.size || tokens[next].kind != MermaidCssTokenKind.Delimiter ||
                    !(tokens[next].value == "," || tokens[next].value == ")")) {
                    return -1
                }
            }
            if (name == "var" || name == "device-cmyk") {
                deferred = true
            }
            stack.add("(")
        } else if (token.kind == MermaidCssTokenKind.Delimiter) {
            let ch = token.value
            if (ch == "(" || ch == "[" || ch == "{") {
                stack.add(ch)
            } else if (ch == ")" || ch == "]" || ch == "}") {
                if (stack.isEmpty()) {
                    return -1
                }
                let open = stack.remove(at: stack.size - 1)
                if (!((open == "(" && ch == ")") || (open == "[" && ch == "]") || (open == "{" && ch == "}"))) {
                    return -1
                }
            } else if ((ch == ";" || ch == "!") && stack.isEmpty()) {
                return -1
            }
        }
    }
    if (!present || !stack.isEmpty()) {
        return -1
    }
    let normalized = mermaidCssColorText(value)
    // These variables materialize SVG paint (fill/stroke), not only CSS <color>.
    if (normalized.trimAscii().toAsciiLower() == "none") {
        return 1
    }
    if (deferred) {
        return 0
    }
    let result = mermaidResolveStaticPaintColor(normalized)
    return if (!result.valid) {
        -1
    } else if (result.requiresFacts || result.rgba.isNone()) {
        0
    } else {
        1
    }
}

protected func mermaidOutputThemeColorStatus(value: MermaidThemeValue): Int64 {
    match (value) {
        case MermaidThemeValue.Text(text) => return mermaidOutputColorStatus(text)
        case _ => return -1
    }
}

// Serialize CSS tokens, not HTML entities. Comments are omitted without fusing
// tokens; quoted strings are re-emitted from decoded values, so an existing
// backslash cannot absorb a newly inserted escape. This is used for color values
// only here. Full stylesheet/font-family consumers must use the same token facts
// in their subsequent serializer gate, rather than relying on color validation.
protected func mermaidCssColorText(value: String): String {
    let tokens = mermaidCssTokens(value)
    let out = StringBuilder()
    var previous: ?MermaidCssToken = None
    var previousText = ""
    for (token in tokens) {
        if (token.kind == MermaidCssTokenKind.Whitespace) {
            out.append(" ");
            previous = None
            previousText = ""
            continue
        }
        let text = match (token.kind) {
            case MermaidCssTokenKind.Identifier => mermaidCssColorIdentifier(token.value)
            case MermaidCssTokenKind.Function => mermaidCssColorIdentifier(token.value) + "("
            case MermaidCssTokenKind.AtKeyword => "@" + mermaidCssColorIdentifier(token.value)
            case MermaidCssTokenKind.Hash => "#" + mermaidCssColorIdentifier(token.value, name: true)
            case MermaidCssTokenKind.Quoted => "\"" + mermaidCssColorString(token.value) + "\""
            case MermaidCssTokenKind.Dimension => mermaidCssColorDimension(value, token)
            case MermaidCssTokenKind.Number | MermaidCssTokenKind.Percentage => value[token.start..token.end]
            case _ => mermaidCssColorString(token.value)
        }
        if (let Some(left) <- previous) {
            let joined = mermaidCssTokens(previousText + text)
            if (joined.size != 2 || joined[0].kind != left.kind || joined[1].kind != token.kind || joined[0].value != left
                .value || joined[1].value != token.value) {
                out.append("/**/")
            }
        }
        out.append(text);
        previous = Some(token)
        previousText = text
    }
    return out.toString()
}

private func mermaidCssColorCode(code: UInt32): String {
    let digits = "0123456789abcdef"
    var rest = code
    var encoded = ""
    while (rest > 0) {
        let at = Int64(rest % 16);
        encoded = digits[at..at + 1] + encoded
        rest /= 16
    }
    if (encoded.isEmpty()) {
        encoded = "0"
    }
    return "\\" + encoded + " "
}

private func mermaidCssColorUnsafe(code: UInt32): Bool {
    return code == 0x3c || code == 0x3e || code == 0x26 || code < 32 || code == 127 || code % 0x10000 >= 0xfffe
}

private func mermaidCssColorString(value: String): String {
    let out = StringBuilder()
    for (point in value.runes()) {
        let code = UInt32(point)
        if (mermaidCssColorUnsafe(code)) {
            out.append(mermaidCssColorCode(code))
        } else if (code == 0x22 || code == 0x5c) {
            out.append("\\");
            out.append(point.toString())
        } else {
            out.append(point.toString())
        }
    }
    return out.toString()
}
// CSSOM identifier serialization; hash names allow an initial digit and preserve
// unrestricted color-hash spelling. Escaped punctuation must remain one token.
private func mermaidCssColorIdentifier(value: String, name!: Bool = false): String {
    let out = StringBuilder();
    var index: Int64 = 0
    for (point in value.runes()) {
        let code = UInt32(point)
        let digit = code >= 0x30 && code <= 0x39
        if (code == 0) {
            out.append("\u{fffd}")
        } else if (mermaidCssColorUnsafe(code) || (!name && digit && (index == 0 || (index == 1 && value.startsWith("-"))))) {
            out.append(mermaidCssColorCode(code))
        } else if (!name && value == "-") {
            out.append("\\-")
        } else if (code >= 128 || code == 0x2d || code == 0x5f || digit || (code >= 0x41 && code <= 0x5a) || (code >=
            0x61 && code <= 0x7a)) {
            out.append(point.toString())
        } else {
            out.append("\\");
            out.append(point.toString())
        }
        index++
    }
    return out.toString()
}

private func mermaidCssColorDimension(source: String, token: MermaidCssToken): String {
    let end = mermaidCssNumberEnd(source, token.start)
    let number = source[token.start..end]
    let unit = mermaidCssDecodeEscapes(source[end..token.end])
    // Do not let unit e2/e+2/e-2 merge with the number's exponent.
    if (unit.size > 1 && (unit[0] == b'e' || unit[0] == b'E') && ((unit[1] >= b'0' && unit[1] <= b'9') || (unit.size > 2 &&
        (unit[1] == b'+' || unit[1] == b'-') && unit[2] >= b'0' && unit[2] <= b'9'))) {
        return number + mermaidCssColorCode(UInt32(unit[0])) + mermaidCssColorIdentifier(unit[1..], name: true)
    }
    return number + mermaidCssColorIdentifier(unit)
}

// Input diagnostics use the actual configuration declaration when it exists.
// Host values and explicit palette arrays have no author byte coordinates.
protected func mermaidThemeInputDiagnostics(options: MermaidRenderOptions, kind: DiagramKind): (Array<MermaidDiagnostic>,
    Array<String>) {
    let positioned = ArrayList<MermaidDiagnostic>()
    let unpositioned = ArrayList<String>()
    let seen = HashMap<String, Bool>()
    let append = {
        path: String, code: String, message: String, declaration: ?MermaidConfigDeclaration =>
            let declaredPath = declaration.map({item => item.declaredPath}).getOrDefault({=> path})
            let span = declaration.flatMap({item => item.span})
            let key = code + declaredPath + span
                .map({value => "${value.startByte}:${value.endByte}"})
                .getOrDefault({=> "host"})
            if (!seen.contains(key)) {
                seen[key] = true
                if (let Some(original) <- span) {
                    positioned.add(MermaidDiagnostic(code, message, original, MermaidDiagnosticSeverity.Warning))
                } else {
                    unpositioned.add("warning " + code + ": " + message)
                }
            }
    }
    let family = match (kind) {
        case DiagramKind.Flowchart => "flowchart";
        case DiagramKind.Sequence => "sequence"
        case DiagramKind.Class => "class";
        case DiagramKind.Er => "er";
        case DiagramKind.Gantt => "gantt"
        case DiagramKind.Pie => "pie";
        case DiagramKind.Mindmap => "mindmap";
        case DiagramKind.State => "state"
        case _ => ""
    }
    for (path in ["theme", family + ".theme"]) {
        if (let Some(origin) <- options.configDeclaration(path)) {
            append(path, "theme.preset-unused",
                "Named presets are not theme inputs; use theme tokens, series colors or author CSS", origin)
        }
    }
    let prefix = match (kind) {
        case DiagramKind.Pie => "pie";
        case DiagramKind.Mindmap => "cScale";
        case _ => ""
    }
    if (let Some(variables) <- options.config.themeVariables) {
        for ((name, value) in variables) {
            let path = "themeVariables." + name
            var at: Int64 = -1
            if (!prefix.isEmpty()) {
                for (i in 1..9) {
                    if (name == prefix + "${i}") {
                        at = i - 1
                    }
                }
            }
            if (at < 0) {
                append(path, "theme.variable-unused", path + " is retained as metadata and is not an appearance input",
                    options.configDeclaration(path))
            } else if (at >= options.seriesColors.size) {
                let accepted = match (value) {
                    case MermaidThemeValue.Text(text) => mermaidSeriesColorValid(text);
                    case _ => false
                }
                if (!accepted) {
                    append(path, "theme.series-ignored", "Rejected series color " + path + "; the default slot is used",
                        options.configDeclaration(path))
                }
            }
        }
    }
    for (i in 0..min(8, options.seriesColors.size)) {
        if (!mermaidSeriesColorValid(options.seriesColors[i])) {
            let path = "seriesColors[${i}]"
            append(path, "theme.series-ignored", "Rejected series color " + path + "; the default slot is used",
                None<MermaidConfigDeclaration>)
        }
    }
    return (positioned.toArray(), unpositioned.toArray())
}

// Shared CSSOM identifier serialization; color, selector namespaces and custom
// names consume the same token facts and escaping algorithm.
protected func mermaidCssIdentifier(value: String): String {
    return mermaidCssColorIdentifier(value)
}

// Canonical substitution is shared with typography/cascade;this is not another
// var parser or host lookup. Absent explicit host facts remain unresolved.
protected func mermaidResolveOutputPaint(value: String, variables!: HashMap<String, String> = HashMap<String, String>(),
    facts!: MermaidStaticColorFacts = MermaidStaticColorFacts()): MermaidStaticColorResult {
    if (mermaidOutputColorStatus(value) < 0) {
        return MermaidStaticColorResult(None<String>, false, false, "Invalid selected paint syntax")
    }
    if (let Some(expanded) <- mermaidCssSubstitute(value, variables)) {
        let resolved = mermaidResolveStaticPaintColor(expanded, facts: facts)
        if (let Some(rgba) <- resolved.rgba) {
            // Raw metadata may contain nonfinite facts;selected literal paint may
            // not. Reuse the canonical lexer around the sole formatter's output.
            for (token in mermaidCssTokens(rgba)) {
                if (token.kind == MermaidCssTokenKind.Identifier && ["nan", "infinity"].contains(
                    token.value.toAsciiLower())) {
                    return MermaidStaticColorResult(None<String>, false, false,
                        "Static paint projection has no finite channel representation")
                }
            }
        }
        return resolved
    }
    return MermaidStaticColorResult(None<String>, true, true, "Missing or cyclic CSS variable facts")
}

internal func mermaidOutputOrdinaryPaint(value: String): Bool {
    for (token in mermaidCssTokens(value)) {
        if (token.kind == MermaidCssTokenKind.Function &&
            !["rgb", "rgba", "hsl", "hsla"].contains(token.value.toAsciiLower())) {
            return false
        }
        if (token.kind == MermaidCssTokenKind.Identifier &&
            !mermaidOutputNamedColor(token.value.toAsciiLower()).isSome() && token.value.toAsciiLower() != "none") {
            return false
        }
    }
    return true
}
