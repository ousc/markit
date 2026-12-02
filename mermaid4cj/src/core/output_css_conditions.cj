package mermaid4cj.core

import std.collection.ArrayList
import std.convert.*

internal func mermaidCssScopeFrames(scope: String): ?Array<String> {
    let result = ArrayList<String>();
    var at: Int64 = 0
    while (at < scope.size) {
        let start = at
        while (at < scope.size && scope[at] >= b'0' && scope[at] <= b'9') {
            at++
        }
        if (at == start || at >= scope.size || scope[at] != b':') {
            return None
        }
        var count: Int64 = 0
        try {
            count = Int64.parse(scope[start..at])
        } catch (_: Exception) {
            return None
        }
        at++
        if (count < 0 || count > scope.size - at) {
            return None
        }
        result.add(scope[at..at + count]);
        at += count
    }
    return Some(result.toArray())
}

internal func mermaidCssScopeSelector(frame: String, parent: String): String {
    let out = StringBuilder();
    var copied: Int64 = 0;
    var replaced = false
    for (token in mermaidCssTokens(frame)) {
        if (token.kind == MermaidCssTokenKind.Delimiter && token.value == "&") {
            out.append(frame[copied..token.start]);
            out.append(parent);
            copied = token.end
            replaced = true
        }
    }
    out.append(frame[copied..])
    return if (replaced) {
        out.toString()
    } else {
        parent + " " + frame
    }
}

internal func mermaidCssThemeSelector(scope: String, namespace: String, rootAllowed: Bool,
    allowExplicitSvgRoot!: Bool = false): String {
    let frames = mermaidCssScopeFrames(scope)
    if (frames.isNone()) {
        return ":unsupported-scope"
    }
    var selectors: Array<String> = [namespace]
    for (frame in frames.getOrThrow()) {
        if (mermaidCssScopeIsConditional(frame)) {
            continue
        }
        let next = ArrayList<String>()
        for (parent in selectors) {
            for (tokens in mermaidCssSelectorGroups(mermaidCssTokens(frame))) {
                if (tokens.isEmpty()) {
                    return ":invalid-scope"
                }
                let start = tokens[0].start;
                let end = tokens[tokens.size - 1].end
                let selector = frame[start..end].trimAscii()
                if (allowExplicitSvgRoot && rootAllowed && parent == namespace && selector == "svg") {
                    next.add(namespace)
                }
                next.add(mermaidCssScopeSelector(selector, parent))
            }
        }
        selectors = next.toArray()
    }
    let result = ArrayList<String>()
    for (selector in selectors) {
        if ((selector == namespace && rootAllowed) || selector.startsWith(namespace + " ") || selector.startsWith(
            namespace + ">")) {
            result.add(selector)
        } else {
            result.add(namespace + " " + selector)
        }
    }
    return String.join(result.toArray(), delimiter: ",")
}

internal func mermaidCssConditionAnd(left: ?Bool, right: ?Bool): ?Bool {
    if (left == Some(false) || right == Some(false)) {
        return Some(false)
    }
    if (left.isNone() || right.isNone()) {
        return None
    }
    return Some(true)
}

internal func mermaidCssConditionOr(left: ?Bool, right: ?Bool): ?Bool {
    if (left == Some(true) || right == Some(true)) {
        return Some(true)
    }
    if (left.isNone() || right.isNone()) {
        return None
    }
    return Some(false)
}
// The only viewport facts are the host's availableWidth and explicit scheme.
// A missing fact is not guessed from DOM, OS settings, or the palette's color.
internal func mermaidCssMediaFeature(source: String, width: ?Float64, dark: ?Bool): ?Bool {
    let tokens = mermaidCssTokens(source);
    let values = ArrayList<MermaidCssToken>()
    for (token in tokens) {
        if (token.kind != MermaidCssTokenKind.Whitespace) {
            values.add(token)
        }
    }
    if (values.size < 3 || values[0].kind != MermaidCssTokenKind.Identifier) {
        return None
    }
    let name = values[0].value.toAsciiLower()
    if (values[1].kind == MermaidCssTokenKind.Delimiter && values[1].value == ":") {
        let raw = source[values[2].start..values[values.size - 1].end]
        if (name == "prefers-color-scheme" && values.size == 3 && values[2].kind == MermaidCssTokenKind.Identifier) {
            let expected = values[2].value.toAsciiLower()
            if (expected != "dark" && expected != "light") {
                return Some(false)
            }
            return dark.map({fact => fact == (expected == "dark")})
        }
        if (["width", "min-width", "max-width"].contains(name)) {
            let reference = mermaidCssLength(raw)
            if (reference.isNone()) {
                return Some(false)
            }
            if (let Some(actual) <- width) {
                return Some(if (name == "min-width") {
                    actual >= reference.getOrThrow()
                } else if (name == "max-width") {
                    actual <= reference.getOrThrow()
                } else {
                    actual == reference.getOrThrow()
                })
            }
            return None
        }
    }
    return None
}

internal func mermaidCssMedia(source: String, width: ?Float64, dark: ?Bool): ?Bool {
    let alternatives = mermaidCssSelectorGroups(mermaidCssTokens(source));
    var any: ?Bool = Some(false)
    for (group in alternatives) {
        var at: Int64 = 0;
        var current: ?Bool = Some(true);
        var invert = false;
        var needTerm = true
        while (at < group.size) {
            let token = group[at];
            at++
            if (token.kind == MermaidCssTokenKind.Whitespace) {
                continue
            }
            if (token.kind == MermaidCssTokenKind.Identifier) {
                let word = token.value.toAsciiLower()
                if (word == "not" && needTerm) {
                    invert = !invert
                    continue
                }
                if (word == "only" && needTerm) {
                    continue
                }
                if (word == "and" && !needTerm) {
                    needTerm = true
                    continue
                }
                if (needTerm && ["all", "screen", "print"].contains(word)) {
                    // Static output freezes the HTML consumer's screen rules;
                    // PDF consumes the same computed diagram, never @media print.
                    current = mermaidCssConditionAnd(current, Some(word != "print"))
                    needTerm = false
                    continue
                }
                current = mermaidCssConditionAnd(current, None)
                break
            }
            if (needTerm && token.kind == MermaidCssTokenKind.Delimiter && token.value == "(") {
                let start = token.end;
                var depth: Int64 = 1
                while (at < group.size && depth > 0) {
                    let next = group[at];
                    at++
                    if (next.kind == MermaidCssTokenKind.Function || (next.kind == MermaidCssTokenKind.Delimiter &&
                        next.value == "(")) {
                        depth++
                    } else if (next.kind == MermaidCssTokenKind.Delimiter && next.value == ")") {
                        depth--
                    }
                }
                if (depth != 0) {
                    current = Some(false)
                    break
                }
                current = mermaidCssConditionAnd(current,
                    mermaidCssMediaFeature(source[start..group[at - 1].start], width, dark))
                needTerm = false
                continue
            }
            current = mermaidCssConditionAnd(current, None)
            break
        }
        if (needTerm) {
            current = Some(false)
        }
        if (invert) {
            current = current.map({value => !value})
        }
        any = mermaidCssConditionOr(any, current)
    }
    return any
}

internal func mermaidCssScopeCondition(scope: String, width: ?Float64, dark: ?Bool): ?Bool {
    let frames = mermaidCssScopeFrames(scope)
    if (frames.isNone()) {
        return None
    }
    var result: ?Bool = Some(true)
    for (frame in frames.getOrThrow()) {
        if (!mermaidCssScopeIsConditional(frame)) {
            continue
        }
        let tokens = mermaidCssTokens(frame)
        var at: Int64 = 0
        while (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
            at++
        }
        if (at >= tokens.size || tokens[at].kind != MermaidCssTokenKind.AtKeyword) {
            return None
        }
        let name = tokens[at].value.toAsciiLower()
        if (name == "media") {
            result = mermaidCssConditionAnd(result, mermaidCssMedia(frame[tokens[at].end..], width, dark))
        } else {
            result = mermaidCssConditionAnd(result, None)
        }
    }
    return result
}

internal func mermaidCssScopeIsConditional(frame: String): Bool {
    for (token in mermaidCssTokens(frame)) {
        if (token.kind == MermaidCssTokenKind.Whitespace) {
            continue
        }
        return token.kind == MermaidCssTokenKind.AtKeyword
    };
    return false
}
