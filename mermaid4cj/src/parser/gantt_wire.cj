package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}

internal func ganttNextScalar(text: String, start: Int64): Int64 {
    if (start >= text.size) {
        return text.size
    }
    var end = start + 1
    while (end < text.size && (text[end] & 0xC0) == 0x80) {
        end++
    }
    return end
}

internal func ganttJsSpace(rune: Rune): Bool {
    return mermaidSourceJsWhitespace(UInt32(rune))
}

internal func ganttTrimJs(text: String): String {
    let runes = text.toRuneArray();
    var first: Int64 = 0;
    var last = runes.size
    while (first < last && ganttJsSpace(runes[first])) {
        first++
    }
    while (last > first && ganttJsSpace(runes[last - 1])) {
        last--
    }
    return String(runes[first..last])
}

internal struct GanttWireSegment {
    GanttWireSegment(let wireStart: Int64, let wireEnd: Int64, let bodyStart: Int64, let bodyEnd: Int64,
        let linear: Bool) {}
}

internal class GanttWireText {
    let body: String
    let wire: String
    let segments: Array<GanttWireSegment>
    GanttWireText(body: String, wire: String, segments: Array<GanttWireSegment>) {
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

internal class GanttWireBuilder {
    let body: String
    let out = StringBuilder()
    let segments = ArrayList<GanttWireSegment>()
    var length: Int64 = 0
    GanttWireBuilder(body: String) {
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
                segments[segments.size - 1] = GanttWireSegment(previous.wireStart, length, previous.bodyStart, end, true)
                return
            }
        }
        segments.add(GanttWireSegment(first, length, start, end, linear))
    }
    func copy(input: GanttWireText, start: Int64, end: Int64): Unit {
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
    func finish(): GanttWireText {
        return GanttWireText(body, out.toString(), segments.toArray())
    }
}

internal func ganttStripStyleTerminator(input: GanttWireText, pattern: String): GanttWireText {
    let regex = Regex(pattern, [RegexFlag.Unicode]);
    let builder = GanttWireBuilder(input.body)
    var search: Int64 = 0;
    var copied: Int64 = 0
    while (search < input.wire.size) {
        if (let Some(matchData) <- regex.find(input.wire[search..])) {
            let position = matchData.matchPosition();
            let end = search + position.end
            if (end <= search || input.wire[end - 1] != b';') {
                throw IllegalStateException("Pinned style encoder invariant")
            }
            builder.copy(input, copied, end - 1);
            copied = end
            search = end
        } else {
            break
        }
    }
    builder.copy(input, copied, input.wire.size);
    return builder.finish()
}

internal func ganttEncodeEntities(input: GanttWireText): GanttWireText {
    let builder = GanttWireBuilder(input.body);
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
                builder.copy(input, copied, first)
                let encoded = (if (numeric) {
                    "ﬂ°°"
                } else {
                    "ﬂ°"
                }) + input.wire[first + 1..last] + "¶ß"
                builder.append(encoded, input.bodyStart(first), input.bodyEnd(last + 1), false)
                search = last + 1
                copied = search
            } else {
                search = first + 1
            }
        } else {
            break
        }
    }
    builder.copy(input, copied, input.wire.size);
    return builder.finish()
}

internal func ganttMakeWire(body: String): GanttWireText {
    let base = GanttWireText(body, body, if (body.isEmpty()) {
        []
    } else {
        [GanttWireSegment(0, body.size, 0, body.size, true)]
    })
    // Actual cleanupComments().trimStart() is lexical transport. Keep the
    // shared prepared body and original source map untouched.
    var first: Int64 = 0
    while (first < body.size) {
        let next = ganttNextScalar(body, first)
        if (!ganttJsSpace(body[first..next].toRuneArray()[0])) {
            break
        }
        first = next
    }
    let cleanedBuilder = GanttWireBuilder(body)
    cleanedBuilder.copy(base, first, body.size)
    let cleaned = cleanedBuilder.finish()
    // Exact utils.ts encodeEntities ordering: two style/classDef tail-semicolon passes,
    // then ASCII #word; substitution. This is lexical transport, never source identity.
    let line = "[^\\n\\r\u{2028}\u{2029}]*"
    let space = "\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}"
    let style = ganttStripStyleTerminator(cleaned, "style" + line + ":[^" + space + "]*#" + line + ";")
    let classes = ganttStripStyleTerminator(style, "classDef" + line + ":[^" + space + "]*#" + line + ";")
    let encoded = ganttEncodeEntities(classes);
    let final = GanttWireBuilder(body)
    final.copy(encoded, 0, encoded.wire.size);
    final.append("\n", body.size, body.size, false)
    return final.finish()
}
