package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}

internal func classNextScalar(text: String, start: Int64): Int64 {
    if (start >= text.size) {
        return text.size
    }
    var end = start + 1
    while (end < text.size && (text[end] & 0xC0) == 0x80) {
        end++
    }
    return end
}

internal func classJsSpace(rune: Rune): Bool {
    return mermaidSourceJsWhitespace(UInt32(rune))
}

internal func classTrimJs(text: String): String {
    let runes = text.toRuneArray();
    var first: Int64 = 0;
    var last = runes.size
    while (first < last && classJsSpace(runes[first])) {
        first++
    }
    while (last > first && classJsSpace(runes[last - 1])) {
        last--
    }
    return String(runes[first..last])
}

internal struct ClassWireSegment {
    ClassWireSegment(let wireStart: Int64, let wireEnd: Int64, let bodyStart: Int64, let bodyEnd: Int64,
        let linear: Bool) {}
}

internal class ClassWireText {
    let body: String
    let wire: String
    let segments: Array<ClassWireSegment>
    ClassWireText(body: String, wire: String, segments: Array<ClassWireSegment>) {
        this.body = body
        this.wire = wire
        this.segments = segments
    }
    func bodyStart(offset: Int64): Int64 {
        if (offset >= wire.size) {
            return body.size
        }
        var low: Int64 = 0;
        var high = segments.size
        while (low < high) {
            let middle = low + (high - low) / 2
            if (segments[middle].wireEnd <= offset) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        if (low == segments.size) {
            return body.size
        }
        let part = segments[low]
        return if (part.linear) {
            part.bodyStart + offset - part.wireStart
        } else {
            part.bodyStart
        }
    }
    func bodyEnd(offset: Int64): Int64 {
        if (offset <= 0) {
            return 0
        }
        var low: Int64 = 0;
        var high = segments.size
        while (low < high) {
            let middle = low + (high - low) / 2
            if (segments[middle].wireEnd < offset) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        if (low == segments.size) {
            return body.size
        }
        let part = segments[low]
        return if (part.linear) {
            part.bodyStart + offset - part.wireStart
        } else {
            part.bodyEnd
        }
    }
}

internal class ClassWireBuilder {
    let body: String
    let out = StringBuilder()
    let segments = ArrayList<ClassWireSegment>()
    var length: Int64 = 0
    ClassWireBuilder(body: String) {
        this.body = body
    }
    func append(text: String, start: Int64, end: Int64, linear: Bool): Unit {
        if (text.isEmpty()) {
            return
        }
        let first = length;
        length += text.size
        out.append(text)
        if (linear && !segments.isEmpty()) {
            let previous = segments[segments.size - 1]
            if (previous.linear && previous.bodyEnd == start && previous.wireEnd == first) {
                segments[segments.size - 1] = ClassWireSegment(previous.wireStart, length, previous.bodyStart, end, true)
                return
            }
        }
        segments.add(ClassWireSegment(first, length, start, end, linear))
    }
    func copy(input: ClassWireText, start: Int64, end: Int64): Unit {
        if (end <= start) {
            return
        }
        var low: Int64 = 0;
        var high = input.segments.size
        while (low < high) {
            let middle = low + (high - low) / 2
            if (input.segments[middle].wireEnd <= start) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        while (low < input.segments.size && input.segments[low].wireStart < end) {
            let part = input.segments[low]
            let first = max(start, part.wireStart);
            let last = min(end, part.wireEnd)
            append(input.wire[first..last], input.bodyStart(first), input.bodyEnd(last), part.linear)
            low++
        }
    }
    func finish(): ClassWireText {
        return ClassWireText(body, out.toString(), segments.toArray())
    }
}

internal func classStripStyleTerminator(input: ClassWireText, pattern: String): ClassWireText {
    let regex = Regex(pattern, [RegexFlag.Unicode]);
    var matchResult = regex.find(input.wire)
    if (matchResult.isNone()) {
        return input
    }
    let builder = ClassWireBuilder(input.body)
    var search: Int64 = 0;
    var copied: Int64 = 0
    while (let Some(matchData) <- matchResult) {
        let position = matchData.matchPosition()
        let end = search + position.end
        if (end <= search || input.wire[end - 1] != b';') {
            throw IllegalStateException("Pinned style encoder invariant")
        }
        builder.copy(input, copied, end - 1)
        copied = end
        search = end
        if (search == input.wire.size) {
            break
        }
        matchResult = regex.find(input.wire[search..])
    }
    builder.copy(input, copied, input.wire.size);
    return builder.finish()
}

internal func classEncodeEntities(input: ClassWireText): ClassWireText {
    var builder: ?ClassWireBuilder = None
    var copied: Int64 = 0;
    var search: Int64 = 0
    while (search < input.wire.size) {
        if (let Some(first) <- input.wire.indexOf(b'#', search)) {
            var last = first + 1;
            var numeric = true
            while (last < input.wire.size) {
                let ch = input.wire[last]
                if (!((ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z') || (ch >= b'0' && ch <= b'9') || ch ==
                    b'_')) {
                    break
                }
                if (ch < b'0' || ch > b'9') {
                    numeric = false
                };
                last++
            }
            if (last > first + 1 && last < input.wire.size && input.wire[last] == b';') {
                let output = builder ?? ClassWireBuilder(input.body)
                builder = output
                output.copy(input, copied, first)
                let encoded = (if (numeric) {
                    "ﬂ°°"
                } else {
                    "ﬂ°"
                }) + input.wire[first + 1..last] + "¶ß"
                output.append(encoded, input.bodyStart(first), input.bodyEnd(last + 1), false)
                search = last + 1
                copied = search
            } else {
                search = first + 1
            }
        } else {
            break
        }
    }
    if (let Some(output) <- builder) {
        output.copy(input, copied, input.wire.size)
        return output.finish()
    }
    return input
}

internal func classMakeWire(body: String): ClassWireText {
    let base = ClassWireText(body, body, if (body.isEmpty()) {
        []
    } else {
        [ClassWireSegment(0, body.size, 0, body.size, true)]
    })
    // Actual cleanupComments().trimStart() is lexical transport. Keep the
    // shared prepared body and original source map untouched.
    var first: Int64 = 0
    while (first < body.size) {
        let next = classNextScalar(body, first)
        if (!classJsSpace(body[first..next].toRuneArray()[0])) {
            break
        }
        first = next
    }
    let cleaned = if (first == 0) {
        base
    } else {
        let trimmed = ClassWireBuilder(body)
        trimmed.copy(base, first, body.size)
        trimmed.finish()
    }
    // Exact utils.ts encodeEntities ordering: two style/classDef tail-semicolon passes,
    // then ASCII #word; substitution. This is lexical transport, never source identity.
    let line = "[^\\n\\r\u{2028}\u{2029}]*"
    let space = "\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}"
    let style = classStripStyleTerminator(cleaned, "style" + line + ":[^" + space + "]*#" + line + ";")
    let classes = classStripStyleTerminator(style, "classDef" + line + ":[^" + space + "]*#" + line + ";")
    let encoded = classEncodeEntities(classes);
    let final = ClassWireBuilder(body)
    final.copy(encoded, 0, encoded.wire.size);
    final.append("\n", body.size, body.size, false)
    return final.finish()
}
