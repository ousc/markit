package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}

internal func mindmapNextScalar(text: String, start: Int64): Int64 {
    if (start >= text.size) {
        return text.size
    }
    var end = start + 1
    while (end < text.size && (text[end] & 0xC0) == 0x80) {
        end++
    }
    return end
}

internal func mindmapJsSpace(rune: Rune): Bool {
    return mermaidSourceJsWhitespace(UInt32(rune))
}

internal func mindmapTrimJs(text: String): String {
    let runes = text.toRuneArray();
    var first: Int64 = 0;
    var last = runes.size
    while (first < last && mindmapJsSpace(runes[first])) {
        first++
    }
    while (last > first && mindmapJsSpace(runes[last - 1])) {
        last--
    }
    return String(runes[first..last])
}

internal struct MindmapWireSegment {
    MindmapWireSegment(let wireStart: Int64, let wireEnd: Int64, let bodyStart: Int64, let bodyEnd: Int64,
        let linear: Bool) {}
}

internal class MindmapWireText {
    let body: String
    let wire: String
    let segments: Array<MindmapWireSegment>
    MindmapWireText(body: String, wire: String, segments: Array<MindmapWireSegment>) {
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

internal class MindmapWireBuilder {
    let body: String
    let out = StringBuilder()
    let segments = ArrayList<MindmapWireSegment>()
    var length: Int64 = 0
    MindmapWireBuilder(body: String) {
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
                segments[segments.size - 1] = MindmapWireSegment(previous.wireStart, length, previous.bodyStart, end,
                    true)
                return
            }
        }
        segments.add(MindmapWireSegment(first, length, start, end, linear))
    }
    func copy(input: MindmapWireText, start: Int64, end: Int64): Unit {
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
    func finish(): MindmapWireText {
        return MindmapWireText(body, out.toString(), segments.toArray())
    }
}

internal func mindmapStripStyleTerminator(input: MindmapWireText, pattern: String): MindmapWireText {
    let regex = Regex(pattern, [RegexFlag.Unicode]);
    let builder = MindmapWireBuilder(input.body)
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

internal func mindmapEncodeEntities(input: MindmapWireText): MindmapWireText {
    let builder = MindmapWireBuilder(input.body);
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

// Fixed preprocess.cleanupText ASCII tag/attribute quote normalization.
// This changes only lexical transport; each replaced quote maps to its author byte.
internal func mindmapNormalizeHtmlQuotes(input: MindmapWireText): MindmapWireText {
    let tags = Regex("<[A-Za-z0-9_]+[^>]*>", [RegexFlag.Unicode])
    let attributes = Regex("=\"[^\"]*\"", [RegexFlag.Unicode])
    let builder = MindmapWireBuilder(input.body)
    var at: Int64 = 0;
    var copied: Int64 = 0
    while (at < input.wire.size) {
        if (let Some(tag) <- tags.find(input.wire[at..])) {
            let position = tag.matchPosition();
            let start = at + position.start;
            let end = at + position.end
            let value = input.wire[start..end];
            var inside: Int64 = 0
            while (inside < value.size) {
                if (let Some(attribute) <- attributes.find(value[inside..])) {
                    let range = attribute.matchPosition()
                    let first = start + inside + range.start + 1;
                    let last = start + inside + range.end - 1
                    builder.copy(input, copied, first)
                    builder.append("'", input.bodyStart(first), input.bodyEnd(first + 1), false)
                    builder.copy(input, first + 1, last)
                    builder.append("'", input.bodyStart(last), input.bodyEnd(last + 1), false)
                    copied = last + 1
                    inside += range.end
                } else {
                    break
                }
            }
            at = end
        } else {
            break
        }
    }
    builder.copy(input, copied, input.wire.size)
    return builder.finish()
}

internal func mindmapMakeWire(body: String): MindmapWireText {
    let unnormalized = MindmapWireText(body, body, if (body.isEmpty()) {
        []
    } else {
        [MindmapWireSegment(0, body.size, 0, body.size, true)]
    })
    let base = mindmapNormalizeHtmlQuotes(unnormalized)
    // Actual cleanupComments().trimStart() is lexical transport. Keep the
    // shared prepared body and original source map untouched.
    var first: Int64 = 0
    while (first < body.size) {
        let next = mindmapNextScalar(body, first)
        if (!mindmapJsSpace(body[first..next].toRuneArray()[0])) {
            break
        }
        first = next
    }
    let cleanedBuilder = MindmapWireBuilder(body)
    cleanedBuilder.copy(base, first, body.size)
    let cleaned = cleanedBuilder.finish()
    // Exact utils.ts encodeEntities ordering: two style/classDef tail-semicolon passes,
    // then ASCII #word; substitution. This is lexical transport, never source identity.
    let line = "[^\\n\\r\u{2028}\u{2029}]*"
    let space = "\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200A}\u{2028}\u{2029}\u{202F}\u{205F}\u{3000}\u{FEFF}"
    let style = mindmapStripStyleTerminator(cleaned, "style" + line + ":[^" + space + "]*#" + line + ";")
    let classes = mindmapStripStyleTerminator(style, "classDef" + line + ":[^" + space + "]*#" + line + ";")
    let encoded = mindmapEncodeEntities(classes);
    let final = MindmapWireBuilder(body)
    final.copy(encoded, 0, encoded.wire.size);
    final.append("\n", body.size, body.size, false)
    return final.finish()
}
