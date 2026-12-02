package mermaid4cj.core

import std.collection.{ArrayList, HashSet}

// These token/tree values are temporary fragment-parser implementation details.
// They never enter a diagram model, SourceContext or public parse result.
internal class FragmentAttribute {
    FragmentAttribute(let name: String, let value: String, let start: Int64, let end: Int64) {}
}

internal class FragmentToken {
    let kind: Int64
    let start: Int64
    let end: Int64
    let name: String
    let text: String
    let attributes: Array<FragmentAttribute>
    FragmentToken(kind: Int64, start: Int64, end: Int64, name!: String = "", text!: String = "",
        attributes!: Array<FragmentAttribute> = []) {
        this.kind = kind
        this.start = start
        this.end = end
        this.name = name
        this.text = text
        this.attributes = attributes
    }
}

private func fragmentAt(source: String, point: Int64, literal: String): Bool {
    if (literal.size > source.size - point) {
        return false
    }
    for (index in 0..literal.size) {
        if (source[point + index] != literal[index]) {
            return false
        }
    }
    return true
}

private func fragmentAsciiAlnum(byte: Byte): Bool {
    return (byte >= b'a' && byte <= b'z') || (byte >= b'A' && byte <= b'Z') || (byte >= b'0' && byte <= b'9')
}

private func fragmentDigit(byte: Byte, radix: Int64): Int64 {
    let value = if (byte >= b'0' && byte <= b'9') {
        Int64(byte - b'0')
    } else if (byte >= b'a' && byte <= b'f') {
        Int64(byte - b'a') + 10
    } else if (byte >= b'A' && byte <= b'F') {
        Int64(byte - b'A') + 10
    } else {
        -1
    }
    return if (value >= 0 && value < radix) {
        value
    } else {
        -1
    }
}
// One HTML-reference layer only. This never restores Mermaid wire markers.
internal func fragmentReferences(source: String, attribute!: Bool = false): String {
    let output = StringBuilder();
    var point: Int64 = 0;
    var copied: Int64 = 0
    while (point < source.size) {
        if (source[point] == 0) {
            output.append(source[copied..point]);
            output.append("\u{fffd}");
            point++;
            copied = point
            continue
        }
        if (source[point] != b'&') {
            point++;
            continue
        }
        let start = point;
        var end = point + 1;
        var replacement: ?String = None<String>
        if (end < source.size && source[end] == b'#') {
            end++;
            var radix: Int64 = 10
            if (end < source.size && (source[end] == b'x' || source[end] == b'X')) {
                radix = 16
                end++
            }
            let first = end;
            var scalar: Int64 = 0
            while (end < source.size) {
                let digit = fragmentDigit(source[end], radix)
                if (digit < 0) {
                    break
                }
                // Values outside Unicode all have the same U+FFFD mapping;
                // bound arithmetic before multiplying, never wrap Int64.
                if (scalar <= 0x110000) {
                    scalar = scalar * radix + digit
                }
                end++
            }
            if (end > first) {
                if (end < source.size && source[end] == b';') {
                    end++
                }
                replacement = Some(mermaidHtmlNumericReference(scalar))
            }
        } else {
            while (end < source.size && fragmentAsciiAlnum(source[end])) {
                end++
            }
            if (end > start + 1 && end < source.size && source[end] == b';') {
                replacement = mermaidHtmlEntityLookup(source[start + 1..end])
                if (replacement.isSome()) {
                    end++
                }
            }
            if (replacement.isNone()) {
                var candidateEnd = end
                while (candidateEnd > start + 1) {
                    let name = source[start + 1..candidateEnd]
                    if (mermaidHtmlLegacyEntityName(name)) {
                        let ambiguous = attribute && candidateEnd < source.size && (source[candidateEnd] == b'=' ||
                            fragmentAsciiAlnum(source[candidateEnd]))
                        if (!ambiguous) {
                            replacement = mermaidHtmlEntityLookup(name)
                            end = candidateEnd
                            break
                        }
                    }
                    candidateEnd--
                }
            }
        }
        if (let Some(value) <- replacement) {
            output.append(source[copied..start]);
            output.append(value);
            point = end
            copied = end
        } else {
            point = start + 1
        }
    }
    output.append(source[copied..]);
    return output.toString()
}

internal class FragmentTokenizer {
    let source: String
    var point: Int64 = 0
    var textElement = ""
    var referencesInText = true
    var allowCdata = false
    FragmentTokenizer(source: String) {
        this.source = source
    }
    func textMode(name: String, references: Bool): Unit {
        textElement = name
        referencesInText = references
    }
    func token(kind: Int64, start: Int64, name!: String = "", text!: String = "",
        attributes!: Array<FragmentAttribute> = []): FragmentToken {
        return FragmentToken(kind, start, point, name: name, text: text, attributes: attributes)
    }
    func next(): FragmentToken {
        if (point >= source.size) {
            return FragmentToken(0, point, point)
        }
        let start = point
        if (!textElement.isEmpty()) {
            while (point < source.size) {
                if (source[point] == b'<' && point + textElement.size + 2 <= source.size && source[point + 1] == b'/') {
                    var same = true
                    for (index in 0..textElement.size) {
                        var byte = source[point + 2 + index]
                        if (byte >= b'A' && byte <= b'Z') {
                            byte += 32
                        }
                        if (byte != textElement[index]) {
                            same = false
                            break
                        }
                    }
                    let end = point + 2 + textElement.size
                    if (same && (end == source.size || mermaidHtmlSpace(source[end]) || source[end] == b'/' ||
                        source[end] == b'>')) {
                        break
                    }
                }
                point++
            }
            let kind: Int64 = if (referencesInText) {
                1
            } else {
                5
            }
            textElement = ""
            if (point > start) {
                return token(kind, start, text: source[start..point])
            }
        }
        if (source[point] != b'<') {
            while (point < source.size && source[point] != b'<') {
                point++
            }
            return token(1, start, text: source[start..point])
        }
        if (allowCdata && fragmentAt(source, point, "<![CDATA[")) {
            point += 9
            let textStart = point
            while (point < source.size && !fragmentAt(source, point, "]]>")) {
                point++
            }
            let value = source[textStart..point]
            if (point < source.size) {
                point += 3
            }
            return token(5, start, text: value)
        }
        if (fragmentAt(source, point, "<!--")) {
            point += 4
            while (point < source.size && !fragmentAt(source, point, "-->")) {
                point++
            }
            if (point < source.size) {
                point += 3
            }
            return token(4, start)
        }
        if (point + 1 < source.size && (source[point + 1] == b'!' || source[point + 1] == b'?')) {
            while (point < source.size && source[point] != b'>') {
                point++
            }
            if (point < source.size) {
                point++
            }
            return token(4, start)
        }
        var nameStart = point + 1;
        var closing = false
        if (nameStart < source.size && source[nameStart] == b'/') {
            closing = true
            nameStart++
        }
        if (nameStart >= source.size || !mermaidHtmlNameStart(source[nameStart])) {
            point++;
            return token(1, start, text: "<")
        }
        point = nameStart
        // HTML tag names continue until the HTML tokenizer delimiter, not the
        // narrower06 display-consumer NameChar predicate. Unicode remains whole.
        while (point < source.size && !mermaidHtmlSpace(source[point]) && source[point] != b'/' && source[point] != b'>') {
            point++
        }
        let name = source[nameStart..point].toAsciiLower().replace("\u{0}", "\u{fffd}")
        let attributes = ArrayList<FragmentAttribute>();
        let names = HashSet<String>()
        var selfClosing = false
        while (point < source.size) {
            while (point < source.size && (mermaidHtmlSpace(source[point]) || source[point] == b'/')) {
                selfClosing = source[point] == b'/' && point + 1 < source.size && source[point + 1] == b'>'
                point++
            }
            if (point >= source.size) {
                break
            }
            if (source[point] == b'>') {
                point++
                return token(if (closing) {
                    3
                } else if (selfClosing) {
                    6
                } else {
                    2
                }, start, name: name, attributes: attributes.toArray())
            }
            let attributeStart = point
            while (point < source.size && !mermaidHtmlSpace(source[point]) && source[point] != b'/' && source[point] !=
                    b'>' && source[point] != b'=') {
                point++
            }
            if (attributeStart == point) {
                point++;
                continue
            }
            let attributeName = source[attributeStart..point].toAsciiLower().replace("\u{0}", "\u{fffd}")
            while (point < source.size && mermaidHtmlSpace(source[point])) {
                point++
            }
            var value = ""
            if (point < source.size && source[point] == b'=') {
                point++
                while (point < source.size && mermaidHtmlSpace(source[point])) {
                    point++
                }
                if (point < source.size && (source[point] == b'\'' || source[point] == b'"')) {
                    let quoteByte = source[point];
                    point++;
                    let valueStart = point
                    while (point < source.size && source[point] != quoteByte) {
                        point++
                    }
                    if (point >= source.size) {
                        break
                    }
                    value = source[valueStart..point]
                    point++
                } else {
                    let valueStart = point
                    while (point < source.size && !mermaidHtmlSpace(source[point]) && source[point] != b'>') {
                        point++
                    }
                    value = source[valueStart..point]
                }
            }
            if (!names.contains(attributeName)) {
                names.add(attributeName)
                attributes.add(
                    FragmentAttribute(attributeName, fragmentReferences(value, attribute: true), attributeStart, point))
            }
        }
        // EOF-in-tag discards the pending token; a bare '<' took the data path.
        return token(4, start)
    }
}

// One HTML reference layer for the existing literal legacy convenience only.
// This never restores Mermaid internal wire markers or interprets HTML markup.
protected func mermaidHtmlReferenceText(source: String): String {
    return fragmentReferences(source)
}
