package mermaid4cj.core

import std.collection.{ArrayList, HashSet}

// Scope and values retain original comment/escape/priority bytes. Extra offsets
// are local stylesheet bytes; the caller maps them through its original source span.
internal class MermaidCssDeclaration {
    MermaidCssDeclaration(let scope: String, let name: String, let value: String, let startByte!: Int64 = 0,
        let endByte!: Int64 = 0, let originalSpan!: ?MermaidSourceSpan = None<MermaidSourceSpan>,
        let originalSpanKnown!: Bool = false) {}
    prop priorityStart: ?Int64 {
        get() {
            let significant = ArrayList<MermaidCssToken>()
            for (token in mermaidCssTokens(value)) {
                if (token.kind != MermaidCssTokenKind.Whitespace) {
                    significant.add(token)
                }
            }
            if (significant.size >= 2) {
                let mark = significant[significant.size - 2];
                let last = significant[significant.size - 1]
                if (mark.kind == MermaidCssTokenKind.Delimiter && mark.value == "!" && last.kind == MermaidCssTokenKind
                    .Identifier && last.value.toAsciiLower() == "important") {
                    return Some(mark.start)
                }
            }
            return None
        }
    }
    prop important: Bool {
        get() {
            return priorityStart.isSome()
        }
    }
    prop valueWithoutPriority: String {
        get() {
            return if (let Some(at) <- priorityStart) {
                value[..at].trimAscii()
            } else {
                value
            }
        }
    }
}

private func mermaidCssDeclaration(text: String, scope: String, start: Int64, end: Int64): ?MermaidCssDeclaration {
    let slice = text[start..end];
    let significant = ArrayList<MermaidCssToken>()
    for (token in mermaidCssTokens(slice)) {
        if (token.kind != MermaidCssTokenKind.Whitespace) {
            significant.add(token)
        }
    }
    if (significant.size < 2 || significant[0].kind != MermaidCssTokenKind.Identifier || significant[1].kind != MermaidCssTokenKind
        .Delimiter || significant[1].value != ":") {
        return None
    }
    let rawName = significant[0].value
    let name = if (rawName.startsWith("--")) {
        rawName
    } else {
        rawName.toAsciiLower()
    }
    return Some(
        MermaidCssDeclaration(scope, name, slice[significant[1].end..].trimAscii(),
            startByte: start + significant[0].start, endByte: end))
}

private func mermaidCssCustomDeclaration(tokens: Array<MermaidCssToken>, start: Int64, end: Int64): Bool {
    var at = start
    while (at < end && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
        at++
    }
    if (at >= end || tokens[at].kind != MermaidCssTokenKind.Identifier || !tokens[at].value.startsWith("--")) {
        return false
    }
    at++
    while (at < end && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
        at++
    }
    return at < end && tokens[at].kind == MermaidCssTokenKind.Delimiter && tokens[at].value == ":"
}

private func mermaidCssReadDeclarations(css: String, tokens: Array<MermaidCssToken>, from: Int64, frames: Array<String>,
    result: ArrayList<MermaidCssDeclaration>): Int64 {
    var at = from;
    var start = if (from < tokens.size) {
        tokens[from].start
    } else {
        css.size
    }
    var first = from;
    var parentheses: Int64 = 0;
    var brackets: Int64 = 0;
    var customBraces: Int64 = 0
    while (at < tokens.size) {
        let token = tokens[at];
        at++
        if (token.kind == MermaidCssTokenKind.Function) {
            parentheses++;
            continue
        }
        if (token.kind != MermaidCssTokenKind.Delimiter) {
            continue
        }
        let ch = token.value
        if (ch == "(") {
            parentheses++;
            continue
        }
        if (ch == ")") {
            parentheses = max(0, parentheses - 1)
            continue
        }
        if (ch == "[") {
            brackets++;
            continue
        }
        if (ch == "]") {
            brackets = max(0, brackets - 1)
            continue
        }
        if (parentheses != 0 || brackets != 0) {
            continue
        }
        if (ch == "{" && (customBraces > 0 || mermaidCssCustomDeclaration(tokens, first, at))) {
            customBraces++;
            continue
        }
        if (ch == "}" && customBraces > 0) {
            customBraces--;
            continue
        }
        if (customBraces > 0) {
            continue
        }
        if (ch == "{") {
            let nextFrames = ArrayList<String>();
            for (frame in frames) {
                nextFrames.add(frame)
            }
            nextFrames.add(css[start..token.start].trimAscii())
            at = mermaidCssReadDeclarations(css, tokens, at, nextFrames.toArray(), result)
            first = at
            start = if (at < tokens.size) {
                tokens[at].start
            } else {
                css.size
            }
        } else if (ch == ";" || ch == "}") {
            if (!frames.isEmpty()) {
                var scope = "";
                for (frame in frames) {
                    scope += mermaidConfigField(frame)
                }
                if (let Some(declaration) <- mermaidCssDeclaration(css, scope, start, token.start)) {
                    result.add(declaration)
                }
            }
            first = at
            start = token.end
            if (ch == "}") {
                return at
            }
        }
    }
    if (!frames.isEmpty() && parentheses == 0 && brackets == 0 && customBraces == 0 && start < css.size) {
        var scope = "";
        for (frame in frames) {
            scope += mermaidConfigField(frame)
        }
        if (let Some(declaration) <- mermaidCssDeclaration(css, scope, start, css.size)) {
            result.add(declaration)
        }
    }
    return at
}

internal func mermaidCssDeclarations(css: String): Array<MermaidCssDeclaration> {
    let result = ArrayList<MermaidCssDeclaration>()
    let source = mermaidCssWithoutLineComments(css)
    mermaidCssReadDeclarations(source, mermaidCssTokens(source), 0, [], result)
    return result.toArray()
}

private func mermaidCssWithoutLineComments(css: String): String {
    if (!css.contains("//")) {
        return css
    }
    let out = StringBuilder(css.size)
    var copied: Int64 = 0
    for (token in mermaidCssTokens(css)) {
        let start = token.start
        if (start < copied || token.kind != MermaidCssTokenKind.Delimiter || token.value != "/" ||
            start + 1 >= css.size || css[start + 1] != b'/') {
            continue
        }
        var before = start
        while (before > 0 && (css[before - 1] == b' ' || css[before - 1] == 9)) {
            before--
        }
        if (before > 0 && css[before - 1] != 10 && css[before - 1] != 13) {
            continue
        }
        out.append(css[copied..start])
        copied = start
        while (copied < css.size && css[copied] != 10 && css[copied] != 13) {
            out.append(" ")
            copied++
        }
    }
    out.append(css[copied..])
    return out.toString()
}

internal func mermaidCssVariables(value: String): Array<String> {
    let result = ArrayList<String>();
    let tokens = mermaidCssTokens(value)
    for (i in 0..tokens.size) {
        if (tokens[i].kind != MermaidCssTokenKind.Function || tokens[i].value.toAsciiLower() != "var") {
            continue
        }
        var at = i + 1
        while (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
            at++
        }
        if (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Identifier && tokens[at].value.startsWith("--") &&
            tokens[at].value.size > 2) {
            result.add(tokens[at].value)
        }
    }
    return result.toArray()
}

internal func mermaidCssGeometryKey(css: String): String {
    let declarations = mermaidCssDeclarations(css)
    let dependencies = HashSet<String>()
    for (declaration in declarations) {
        if (!declaration.name.startsWith("--") && mermaidStyleGeometry(declaration.name)) {
            for (name in mermaidCssVariables(declaration.value)) {
                dependencies.add(name)
            }
        }
    }
    // Close over custom-property references, including fallback var() expressions.
    var changed = true
    while (changed) {
        changed = false
        for (declaration in declarations) {
            if (dependencies.contains(declaration.name)) {
                for (name in mermaidCssVariables(declaration.value)) {
                    if (!dependencies.contains(name)) {
                        dependencies.add(name);
                        changed = true
                    }
                }
            }
        }
    }
    var key = ""
    for (declaration in declarations) {
        if ((!declaration.name.startsWith("--") && mermaidStyleGeometry(declaration.name)) || dependencies.contains(
            declaration.name)) {
            key += mermaidConfigField(declaration.scope) + mermaidConfigField(declaration.name) + mermaidConfigField(
                declaration.value)
        }
    }
    return key
}

internal func mermaidCssAsciiAt(text: String, start: Int64, keyword: String): Bool {
    if (start < 0 || start + keyword.size > text.size) {
        return false
    }
    var i: Int64 = 0
    while (i < keyword.size) {
        let ch = text[start + i];
        let lower = if (ch >= b'A' && ch <= b'Z') {
            ch + 32
        } else {
            ch
        };
        if (lower != keyword[i]) {
            return false
        };
        i++
    }
    return true
}
