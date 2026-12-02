package mermaid4cj

import std.collection.{ArrayList, HashMap}
import std.convert.*
import std.regex.Regex

// Quadrant text, point coordinate grammar and style validation from upstream.
internal class QuadrantWord {
    QuadrantWord(let text: String, let markdown!: Bool = false) {}
}

internal class QuadrantPoint {
    QuadrantPoint(let text: QuadrantWord, let cls: String, let x: Float64, let y: Float64,
        let styles: HashMap<String, String>) {}
}

internal class QuadrantModel {
    var title = ""
    let labels = Array<QuadrantWord>(4, {_ => QuadrantWord("")})
    let axes = Array<QuadrantWord>(4, {_ => QuadrantWord("")})
    let points = ArrayList<QuadrantPoint>()
    let classes = HashMap<String, HashMap<String, String>>()
}

private let quadHex = Regex("^#?(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})$")
private let quadRadius = Regex("^[0-9]+$")
private let quadPixels = Regex("^[0-9]+px$")
private let quadPointPattern = Regex(
    "^(.+?)\\s*:\\s*\\[\\s*(1|0(?:.[0-9]+)?)\\s*,\\s*(1|0(?:.[0-9]+)?)\\s*\\]\\s*(.*)$")
private let quadClassPattern = Regex("^(\\S+)\\s+(.+)$")

private func quadStyles(src: String): HashMap<String, String> {
    let result = HashMap<String, String>()
    if (src.isEmpty()) {
        return result
    }
    for (style in src.split(",", removeEmpty: false)) {
        let parts = style.split(":", removeEmpty: false)
        let key = parts[0].trimAscii()
        let value = if (parts.size > 1) {
            parts[1].trimAscii()
        } else {
            "undefined"
        }
        let err = match (key) {
            case "radius" =>
                if (quadRadius.find(value).isSome()) {
                    ""
                } else {
                    "number"
                }
            case "color" | "stroke-color" =>
                if (quadHex.find(value).isSome()) {
                    ""
                } else {
                    "hex code"
                }
            case "stroke-width" =>
                if (quadPixels.find(value).isSome()) {
                    ""
                } else {
                    "number of pixels (eg. 10px)"
                }
            case _ => throw IllegalArgumentException("style named " + key + " is not supported.")
        }
        if (!err.isEmpty()) {
            throw IllegalArgumentException("value for " + key + " " + value + " is invalid, please use a valid " + err)
        }
        result[key] = value
    }
    return result
}

private func quadWord(raw: String): QuadrantWord {
    let s = raw.trimAscii()
    if (s.isEmpty()) {
        throw IllegalArgumentException("Expected quadrant text")
    }
    if (s.size >= 2 && s.startsWith("\"") && s.endsWith("\"")) {
        let v = s[1..s.size - 1];
        let tick = String(r'\u{60}')
        if (v.size >= 2 && v.startsWith(tick) && v.endsWith(tick)) {
            return QuadrantWord(v[1..v.size - 1].trimAscii(), markdown: true)
        }
        return QuadrantWord(v.trimAscii())
    }
    if (s.contains("[") || s.contains("]") || s.contains(":") || s.contains("\"")) {
        throw IllegalArgumentException("Invalid quadrant text")
    }
    return QuadrantWord(s)
}

private func quadCoordinate(src: String): Float64 {
    if (let Some(n) <- Float64.tryParse(src)) {
        return n
    }
    if (src.toAsciiLower().startsWith("0x")) {
        if (let Some(n) <- Int64.tryParse(src[2..], radix: 16)) {
            return Float64(n)
        }
    }
    return Float64.NaN
}

// Jison accepts semicolons as statement terminators and %% comments outside strings.
// Whitespace is also allowed between the two coordinates, including a line break.
private func quadStatements(source: String): Array<String> {
    let result = ArrayList<String>()
    var start: Int64 = 0
    var i: Int64 = 0
    var inQuotes = false
    var point = false
    while (i < source.size) {
        let ch = source[i]
        if (ch == b'"') {
            inQuotes = !inQuotes
        }
        if (!inQuotes) {
            if (ch == b'[') {
                point = true
            }
            if (ch == b']') {
                point = false
            }
            if (ch == b'%' && i + 1 < source.size && source[i + 1] == b'%') {
                result.add(source[start..i])
                i = source.indexOf("\n", i) ?? source.size
                start = min(source.size, i + 1)
            } else if (!point && (ch == b';' || ch == b'\n')) {
                result.add(source[start..i]);
                start = i + 1
            }
        }
        i++
    }
    if (start < source.size) {
        result.add(source[start..])
    }
    return result.toArray()
}

internal func quadParse(source: String, title: String): QuadrantModel {
    let model = QuadrantModel();
    model.title = title
    var first = true
    for (raw in quadStatements(source)) {
        let line = raw.trimAscii()
        if (line.isEmpty()) {
            continue
        }
        let lower = line.toAsciiLower()
        if (first) {
            first = false
            if (lower != "quadrantchart") {
                throw IllegalArgumentException("Expected quadrantChart")
            }
            continue
        }
        if (lower.startsWith("title ")) {
            model.title = line[5..].trimAscii()
            continue
        }
        if (lower.startsWith("x-axis") || lower.startsWith("y-axis")) {
            let at = if (lower.startsWith("x")) {
                0
            } else {
                2
            }
            let words = line[6..].trimAscii()
            var quoted = false;
            var sep: Int64 = 0;
            var end: Int64 = 0
            while (sep < words.size) {
                if (words[sep] == b'"') {
                    quoted = !quoted
                }
                if (!quoted && words[sep] == b'-' && sep + 1 < words.size && words[sep + 1] == b'-') {
                    end = sep + 2
                    while (end < words.size && words[end] == b'-') {
                        end++
                    }
                    if (end < words.size && words[end] == b'>') {
                        end++;
                        break
                    }
                }
                sep++
            }
            let left = quadWord(words[..sep])
            if (sep < words.size && words[end..].trimAscii().isEmpty()) {
                model.axes[at] = QuadrantWord(left.text + " ⟶", markdown: left.markdown)
            } else {
                model.axes[at] = left
                if (sep < words.size) {
                    model.axes[at + 1] = quadWord(words[end..])
                }
            }
            continue
        }
        if (lower.startsWith("quadrant-") && line.size > 9 && line[9] >= b'1' && line[9] <= b'4') {
            model.labels[Int64(line[9] - b'1')] = quadWord(line[10..])
            continue
        }
        if (lower.startsWith("classdef ")) {
            let m = quadClassPattern.find(line[9..].trimAscii(), group: true).getOrThrow()
            model.classes[m.matchString(1)] = quadStyles(m.matchString(2))
            continue
        }
        let m = quadPointPattern.find(line, group: true).getOrThrow()
        let name = m.matchString(1).trimAscii().split(":::", removeEmpty: false)
        let cls = if (name.size > 1) {
            name[1]
        } else {
            ""
        }
        if (name.size > 2 || (!cls.isEmpty() && Regex("^[A-Za-z0-9_]+$").find(cls).isNone())) {
            throw IllegalArgumentException("Invalid quadrant point class")
        }
        model
            .points
            .add(
                QuadrantPoint(quadWord(name[0]), cls, quadCoordinate(m.matchString(2)), quadCoordinate(m.matchString(3)),
                    quadStyles(m.matchString(4))))
    }
    return model
}
