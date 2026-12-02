package mermaid4cj.core

import std.collection.{ArrayList, HashMap}
import std.convert.*

// Substitution preserves token boundaries without inventing CSS whitespace.
// For example var(--n)px remains Number+Identifier rather than a Dimension.
internal func mermaidCssSubstitute(text: String, variables: HashMap<String, String>, resolving!: Array<String> = [],
    preserveHostPaint!: Bool = false, usedVariables!: ?ArrayList<String> = None): ?String {
    if (resolving.size >= 64) {
        return None
    }
    let tokens = mermaidCssTokens(text);
    let out = StringBuilder();
    var copied: Int64 = 0;
    var i: Int64 = 0
    while (i < tokens.size) {
        let token = tokens[i]
        if (token.kind != MermaidCssTokenKind.Function || token.value.toAsciiLower() != "var") {
            i++;
            continue
        }
        var end = i + 1;
        var depth: Int64 = 1;
        var comma: Int64 = -1
        while (end < tokens.size && depth > 0) {
            let t = tokens[end]
            if (t.kind == MermaidCssTokenKind.Function || (t.kind == MermaidCssTokenKind.Delimiter && t.value == "(")) {
                depth++
            } else if (t.kind == MermaidCssTokenKind.Delimiter && t.value == ")") {
                depth--
            } else if (depth == 1 && comma < 0 && t.kind == MermaidCssTokenKind.Delimiter && t.value == ",") {
                comma = end
            }
            if (depth > 0) {
                end++
            }
        }
        if (end == tokens.size) {
            return None
        }
        var nameAt = i + 1
        while (nameAt < end && tokens[nameAt].kind == MermaidCssTokenKind.Whitespace) {
            nameAt++
        }
        if (nameAt >= end || tokens[nameAt].kind != MermaidCssTokenKind.Identifier ||
            !tokens[nameAt].value.startsWith("--") || tokens[nameAt].value.size <= 2) {
            return None
        }
        var next = nameAt + 1
        while (next < end && tokens[next].kind == MermaidCssTokenKind.Whitespace) {
            next++
        }
        if (next != end && next != comma) {
            return None
        }
        let name = tokens[nameAt].value
        if (let Some(used) <- usedVariables) {
            used.add(name)
        }
        if (preserveHostPaint && mermaidThemePaintVariable(name)) {
            out.append(text[copied..tokens[end].end]);
            copied = tokens[end].end
            i = end + 1
            continue
        }
        var value: ?String = None
        if (!resolving.contains(name)) {
            if (let Some(raw) <- variables.get(name)) {
                let path = ArrayList<String>();
                for (item in resolving) {
                    path.add(item)
                };
                path.add(name)
                value = mermaidCssSubstitute(raw, variables, resolving: path.toArray(),
                    preserveHostPaint: preserveHostPaint, usedVariables: usedVariables)
            }
        }
        if (value.isNone() && comma >= 0) {
            value = mermaidCssSubstitute(text[tokens[comma].end..tokens[end].start], variables, resolving: resolving,
                preserveHostPaint: preserveHostPaint, usedVariables: usedVariables)
        }
        if (value.isNone()) {
            return None
        }
        out.append(text[copied..token.start]);
        out.append("/**/");
        out.append(value.getOrThrow().trimAscii());
        out.append("/**/")
        copied = tokens[end].end
        i = end + 1
    }
    out.append(text[copied..]);
    return Some(out.toString())
}

internal class MermaidCssTokenLengthReader {
    let source: String
    let tokens: Array<MermaidCssToken>
    let parent: Float64
    let root: Float64
    let percent: ?Float64
    let angles: Bool
    var at: Int64 = 0
    var depth: Int64 = 0
    var valid = true
    MermaidCssTokenLengthReader(source: String, parent: Float64, root: Float64, percent: ?Float64, angles!: Bool = false) {
        this.angles = angles
        this.source = source
        tokens = mermaidCssTokens(source)
        this.parent = parent
        this.root = root
        this.percent = percent
    }
    func spaces(): Bool {
        let before = at
        while (at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Whitespace) {
            at++
        }
        return before != at
    }
    func delimiter(value: String): Bool {
        return at < tokens.size && tokens[at].kind == MermaidCssTokenKind.Delimiter && tokens[at].value == value
    }
    func read(): ?MermaidCssQuantity {
        spaces();
        let result = factor();
        spaces()
        if (!valid || at != tokens.size || !mermaidFinite(result.value)) {
            return None
        }
        return Some(result)
    }
    func sum(): MermaidCssQuantity {
        var value = product()
        while (valid) {
            let before = at;
            let gap = spaces()
            if (!delimiter("+") && !delimiter("-")) {
                at = before
                break
            }
            let operation = tokens[at].value;
            at++
            if (!gap || at >= tokens.size || tokens[at].kind != MermaidCssTokenKind.Whitespace) {
                valid = false
                break
            }
            spaces();
            let right = product()
            if (value.dimension != right.dimension) {
                valid = false
                break
            }
            value = MermaidCssQuantity(if (operation == "+") {
                value.value + right.value
            } else {
                value.value - right.value
            }, value.dimension)
        }
        return value
    }
    func product(): MermaidCssQuantity {
        var value = factor()
        while (valid) {
            let before = at;
            spaces()
            if (!delimiter("*") && !delimiter("/")) {
                at = before
                break
            }
            let operation = tokens[at].value;
            at++;
            spaces();
            let right = factor()
            if (operation == "*") {
                if (value.dimension != 0 && right.dimension != 0) {
                    valid = false
                    break
                }
                value = MermaidCssQuantity(value.value * right.value, value.dimension + right.dimension)
            } else {
                if (right.dimension != 0 || right.value == 0.0) {
                    valid = false
                    break
                }
                value = MermaidCssQuantity(value.value / right.value, value.dimension)
            }
        }
        return value
    }
    func factor(): MermaidCssQuantity {
        spaces();
        depth++
        if (depth > 64 || at >= tokens.size) {
            valid = false
            depth--;
            return MermaidCssQuantity(0.0, 0)
        }
        let token = tokens[at];
        at++
        var value = MermaidCssQuantity(0.0, 0)
        if (token.kind == MermaidCssTokenKind.Function) {
            let name = token.value.toAsciiLower()
            if (name == "calc") {
                value = sum()
                spaces()
            } else if (name == "min" || name == "max" || name == "clamp") {
                let values = ArrayList<MermaidCssQuantity>();
                values.add(sum());
                spaces()
                while (delimiter(",") && valid) {
                    at++;
                    values.add(sum());
                    spaces()
                }
                if ((name == "clamp" && values.size != 3) || values.isEmpty()) {
                    valid = false
                }
                value = values[0]
                for (item in values) {
                    if (item.dimension != value.dimension) {
                        valid = false
                    }
                }
                if (name == "clamp" && values.size == 3) {
                    value = MermaidCssQuantity(max(values[0].value, min(values[1].value, values[2].value)),
                        value.dimension)
                } else {
                    for (item in values) {
                        value = MermaidCssQuantity(if (name == "min") {
                            min(value.value, item.value)
                        } else {
                            max(value.value, item.value)
                        }, value.dimension)
                    }
                }
            } else {
                valid = false
            }
            if (delimiter(")")) {
                at++
            } else {
                valid = false
            }
        } else if (token.kind == MermaidCssTokenKind.Delimiter && token.value == "(") {
            value = sum()
            spaces()
            if (delimiter(")")) {
                at++
            } else {
                valid = false
            }
        } else if (token.kind == MermaidCssTokenKind.Number || token.kind == MermaidCssTokenKind.Dimension ||
            token.kind == MermaidCssTokenKind.Percentage) {
            try {
                let numberEnd = mermaidCssNumberEnd(source, token.start)
                let number = Float64.parse(source[token.start..numberEnd])
                let unit = mermaidCssDecodeEscapes(source[numberEnd..token.end]).toAsciiLower()
                var factor = 1.0;
                var dimension: Int64 = 1
                match (unit) {
                    case "" => dimension = 0
                    case "deg" =>
                        if (angles) {
                            factor = 3.141592653589793 / 180.0
                            dimension = 2
                        } else {
                            valid = false
                        }
                    case "rad" =>
                        if (angles) {
                            dimension = 2
                        } else {
                            valid = false
                        }
                    case "grad" =>
                        if (angles) {
                            factor = 3.141592653589793 / 200.0
                            dimension = 2
                        } else {
                            valid = false
                        }
                    case "turn" =>
                        if (angles) {
                            factor = 6.283185307179586
                            dimension = 2
                        } else {
                            valid = false
                        }
                    case "px" => ()
                    case "pt" => factor = 96.0 / 72.0
                    case "pc" => factor = 16.0
                    case "in" => factor = 96.0
                    case "cm" => factor = 96.0 / 2.54
                    case "mm" => factor = 96.0 / 25.4
                    case "q" => factor = 96.0 / 101.6
                    case "em" => factor = parent
                    case "rem" => factor = root
                    case "%" =>
                        if (let Some(base) <- percent) {
                            factor = base / 100.0
                        } else {
                            valid = false
                        }
                    case _ => valid = false
                }
                value = MermaidCssQuantity(number * factor, dimension)
            } catch (_: Exception) {
                valid = false
            }
        } else {
            valid = false
        }
        depth--;
        return value
    }
}
