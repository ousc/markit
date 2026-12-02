package mermaid4cj.parser

import std.collection.{ArrayList, HashMap, HashSet}
import std.convert.*
import mermaid4cj.core.mermaidJsNumberString

// Transient JSON_SCHEMA values.  They never escape preprocessing/config decode.
internal class MermaidInputValue {
    var kind: Int64 = 0 // null/string/number/bool/map/sequence/alias
    var text = ""
    var flag = false
    var numeric: ?Float64 = None // parsed JSON_SCHEMA Number; original scalar span/text remain available
    var start: Int64 = 0
    var end: Int64 = 0
    let fields = HashMap<String, MermaidInputValue>()
    let items = ArrayList<MermaidInputValue>()
    var target: ?MermaidInputValue = None
    MermaidInputValue(kind!: Int64 = 0, text!: String = "", start!: Int64 = 0, end!: Int64 = 0) {
        this.kind = kind
        this.text = text
        this.start = start
        this.end = end
    }
}

internal class MermaidInputError {
    MermaidInputError(let message: String, let start: Int64, let end: Int64) {}
}

internal class MermaidInputLine {
    MermaidInputLine(let start: Int64, let end: Int64, let indent: Int64, let content: Int64) {}
}

internal class MermaidYamlReader {
    let source: String
    let lines = ArrayList<MermaidInputLine>()
    let anchors = HashMap<String, MermaidInputValue>()
    var error: ?MermaidInputError = None
    var line: Int64 = 0
    var pos: Int64 = 0
    var limit: Int64 = 0
    var depth: Int64 = 0
    var inlineIndent: Int64 = 0
    var allowContinuation = true
    MermaidYamlReader(source: String, baseIndent!: String = "") {
        this.source = source
        limit = source.size
        var start: Int64 = 0
        while (start < source.size) {
            var end = start
            while (end < source.size && source[end] != b'\n') {
                end++
            }
            let logicalStart = if (!baseIndent.isEmpty() && source[start..end].startsWith(baseIndent)) {
                start + baseIndent.size
            } else {
                start
            }
            var content = logicalStart
            while (content < end && source[content] == b' ') {
                content++
            }
            if (content < end && source[content] == b'\t') {
                fail("Tabs cannot indent YAML", content, content + 1)
            }
            lines.add(MermaidInputLine(logicalStart, end, content - logicalStart, content));
            start = end + 1
        }
    }
    func fail(message: String, start: Int64, end: Int64): Unit {
        var first = max(0, min(start, source.size));
        var last = max(first, min(end, source.size))
        while (first > 0 && first < source.size && (source[first] & 0xC0) == 0x80) {
            first--
        }
        while (last < source.size && (source[last] & 0xC0) == 0x80) {
            last++
        }
        if (error.isNone()) {
            error = Some(MermaidInputError(message, first, last))
        }
    }
    func emptyLine(index: Int64): Bool {
        let current = lines[index]
        return current.content == current.end || source[current.content] == b'#'
    }
    func skipLines(): Unit {
        while (line < lines.size && emptyLine(line)) {
            line++
        }
    }
    func parse(): MermaidInputValue {
        skipLines()
        if (line == lines.size) {
            return MermaidInputValue()
        }
        if (source[lines[line].content..lines[line].end].trimAscii() == "---") {
            line++;
            skipLines()
        }
        if (line == lines.size) {
            return MermaidInputValue()
        }
        let result = block(lines[line].indent)
        skipLines()
        if (line < lines.size && source[lines[line].content..lines[line].end].trimAscii() == "...") {
            line++;
            skipLines()
        }
        if (line < lines.size) {
            fail("Unexpected YAML content or multiple documents", lines[line].content, lines[line].end)
        }
        return result
    }
    func colonAt(start: Int64, end: Int64): ?Int64 {
        var i = start;
        var cssQuote: UInt8 = 0;
        var escaped = false;
        var nesting: Int64 = 0
        while (i < end) {
            let ch = source[i]
            if (cssQuote != 0) {
                if (escaped) {
                    escaped = false
                } else if (ch == b'\\' && cssQuote == b'"') {
                    escaped = true
                } else if (ch == cssQuote) {
                    if (cssQuote == b'\'' && i + 1 < end && source[i + 1] == b'\'') {
                        i++
                    } else {
                        cssQuote = 0
                    }
                }
            } else if (ch == b'"' || ch == b'\'') {
                cssQuote = ch
            } else if (ch == b'[' || ch == b'{') {
                nesting++
            } else if (ch == b']' || ch == b'}') {
                nesting--
            } else if (ch == b':' && nesting == 0 && (i + 1 == end || source[i + 1] == b' ' || source[i + 1] == b'\t')) {
                return Some(i)
            } else if (ch == b'#' && (i == start || source[i - 1] == b' ')) {
                return None
            }
            i++
        }
        return None
    }
    func sequenceLine(current: MermaidInputLine): Bool {
        return source[current.content] == b'-' && (current.content + 1 == current.end || source[current.content + 1] ==
            b' ')
    }
    func block(indent: Int64): MermaidInputValue {
        depth++
        if (depth > 256) {
            fail("YAML nesting exceeds 256", lines[line].start, lines[line].end);
            depth--;
            line = lines.size
            return MermaidInputValue()
        }
        let first = lines[line]
        let sequence = sequenceLine(first)
        let mapping = colonAt(first.content, first.end).isSome() || source[first.content..first.end].startsWith("? ")
        if (!sequence && !mapping) {
            line++
            let value = inlineValue(first.content, first.end, indent)
            depth--;
            return value
        }
        let result = MermaidInputValue(kind: if (sequence) {
            5
        } else {
            4
        }, start: first.content, end: first.end)
        while (line < lines.size && error.isNone()) {
            skipLines();
            if (line >= lines.size || lines[line].indent < indent) {
                break
            }
            let current = lines[line]
            let marker = source[current.content..current.end].trimAscii()
            if (current.indent == 0 && (marker == "..." || marker == "---")) {
                break
            }
            if (current.indent != indent) {
                fail("Unexpected YAML indentation", current.start, current.content);
                break
            }
            if (sequence) {
                if (!sequenceLine(current)) {
                    break
                }
                var start = current.content + 1
                while (start < current.end && source[start] == b' ') {
                    start++
                }
                line++
                if (start == current.end || source[start] == b'#') {
                    skipLines()
                    if (line < lines.size && lines[line].indent > indent) {
                        result.items.add(block(lines[line].indent))
                    } else {
                        result.items.add(MermaidInputValue(start: start, end: start))
                    }
                } else if (let Some(colon) <- colonAt(start, current.end)) {
                    let item = MermaidInputValue(kind: 4, start: start, end: current.end)
                    mappingEntry(item, start, colon, current.end, indent + 2)
                    skipLines()
                    if (line < lines.size && lines[line].indent > indent) {
                        let extra = block(lines[line].indent)
                        if (extra.kind != 4) {
                            fail("Sequence mapping continuation must be a mapping", extra.start, extra.end)
                        }
                        for ((name, value) in extra.fields) {
                            put(item, name, value)
                        }
                    }
                    result.items.add(item)
                } else {
                    result.items.add(inlineValue(start, current.end, indent))
                }
            } else {
                if (sequenceLine(current)) {
                    break
                }
                if (source[current.content..current.end].startsWith("? ")) {
                    line++;
                    let key = inlineValue(current.content + 2, current.end, indent, continuation: false);
                    skipLines()
                    var value = MermaidInputValue(start: current.end, end: current.end)
                    if (line < lines.size && lines[line].indent == indent && source[lines[line].content] == b':') {
                        let valueLine = lines[line];
                        line++;
                        value = mappingContent(valueLine.content + 1, valueLine.end, indent)
                    }
                    put(result, stringValue(key), value)
                } else if (let Some(colon) <- colonAt(current.content, current.end)) {
                    line++;
                    mappingEntry(result, current.content, colon, current.end, indent)
                } else {
                    fail("Expected a YAML mapping key", current.content, current.end);
                    break
                }
            }
            result.end = current.end
        }
        depth--;
        return result
    }
    func put(mapping: MermaidInputValue, name: String, value: MermaidInputValue): Unit {
        if (mapping.fields.contains(name)) {
            fail("Duplicate YAML mapping key: " + name, value.start, value.end)
        } else {
            mapping.fields[name] = value
        }
    }
    func mappingEntry(mapping: MermaidInputValue, start: Int64, colon: Int64, end: Int64, indent: Int64): Unit {
        let key = inlineValue(start, colon, indent, continuation: false)
        put(mapping, stringValue(key), mappingContent(colon + 1, end, indent))
    }
    func mappingContent(start: Int64, end: Int64, indent: Int64): MermaidInputValue {
        var valueStart = start
        while (valueStart < end && source[valueStart] == b' ') {
            valueStart++
        }
        var value = MermaidInputValue(start: valueStart, end: valueStart)
        if (valueStart == end || source[valueStart] == b'#') {
            skipLines()
            if (line < lines.size && lines[line].indent > indent) {
                value = block(lines[line].indent)
            } else if (line < lines.size && lines[line].indent == indent && sequenceLine(lines[line])) {
                value = block(indent)
            }
        } else {
            value = inlineValue(valueStart, end, indent)
        }
        return value
    }
    func inlineValue(start: Int64, end: Int64, indent: Int64, continuation!: Bool = true): MermaidInputValue {
        pos = start
        limit = end
        inlineIndent = indent
        allowContinuation = continuation
        while (pos < limit && source[pos] == b' ') {
            pos++
        }
        if (pos < limit && (source[pos] == b'|' || source[pos] == b'>')) {
            return blockScalar(indent)
        }
        // Flow/quoted values can continue across physical lines.
        let oldLine = line
        let value = node(false)
        if (pos > end) {
            while (line < lines.size && lines[line].end < pos) {
                line++
            }
            if (line < lines.size && pos > lines[line].start) {
                line++
            }
        }
        if (line < oldLine) {
            line = oldLine
        }
        limit = end
        if (pos > end) {
            var last = pos
            while (last < source.size && source[last] != b'\n') {
                last++
            }
            limit = last
        }
        while (pos < limit && (source[pos] == b' ' || source[pos] == b'\t')) {
            pos++
        }
        if (pos < limit && source[pos] != b'#') {
            fail("Unexpected characters after YAML value", pos, limit)
        }
        return value
    }
    func extendPlain(value: MermaidInputValue, indent: Int64): Unit {
        var blank: Int64 = 0;
        var extended = false
        while (line < lines.size) {
            if (emptyLine(line)) {
                blank++;
                line++;
                continue
            }
            let continuation = lines[line]
            if (continuation.indent <= indent || colonAt(continuation.content, continuation.end).isSome() ||
                sequenceLine(continuation)) {
                break
            }
            if (!extended) {
                value.kind = 1
                value.text = source[value.start..value.end].trimAscii()
                extended = true
            }
            value.text += if (blank == 0) {
                " "
            } else {
                mermaidInputNewlines(blank)
            }
            value.text += source[continuation.content..continuation.end].trimAscii()
            value.end = continuation.end
            line++;
            blank = 0
        }
    }
    func blockScalar(parentIndent: Int64): MermaidInputValue {
        let start = pos;
        let folded = source[pos] == b'>';
        pos++
        var chomping: UInt8 = 0;
        var explicitIndent: Int64 = 0
        while (pos < limit && source[pos] != b' ' && source[pos] != b'#') {
            let ch = source[pos]
            if (ch == b'+' || ch == b'-') {
                chomping = ch
            } else if (ch >= b'1' && ch <= b'9') {
                explicitIndent = Int64(ch - b'0')
            } else {
                fail("Invalid block scalar indicator", pos, pos + 1)
            }
            pos++
        }
        var contentIndent = if (explicitIndent > 0) {
            parentIndent + explicitIndent
        } else {
            -1
        }
        var probe = line
        while (probe < lines.size) {
            if (lines[probe].content < lines[probe].end) {
                if (lines[probe].indent <= parentIndent) {
                    break
                }
                if (contentIndent < 0) {
                    contentIndent = lines[probe].indent
                };
                break
            }
            probe++
        }
        if (contentIndent < 0) {
            contentIndent = parentIndent + 1
        }
        var text = "";
        var previousNonempty = false;
        var previousMore = false;
        var seen = false;
        var previousText = false;
        var end = limit
        while (line < lines.size) {
            let current = lines[line]
            let blank = current.content == current.end
            if (!blank && current.indent < contentIndent) {
                break
            }
            let content = if (blank) {
                ""
            } else {
                source[current.start + contentIndent..current.end]
            }
            let more = !blank && current.indent > contentIndent
            if (seen) {
                text += if (folded && !previousMore && !more && previousNonempty && !content.isEmpty()) {
                    " "
                } else if (folded && !previousMore && !more && !previousNonempty && !content.isEmpty() && previousText) {
                    ""
                } else {
                    "\n"
                }
            }
            if (!content.isEmpty()) {
                previousText = true
            }
            text += content
            previousNonempty = !content.isEmpty()
            previousMore = more
            seen = true
            end = current.end
            line++
        }
        if (seen) {
            text += "\n"
        }
        if (chomping != b'+') {
            while (text.endsWith("\n")) {
                text = text[0..text.size - 1]
            }
            if (chomping != b'-' && seen) {
                text += "\n"
            }
        }
        pos = limit
        return MermaidInputValue(kind: 1, text: text, start: start, end: end)
    }
    func whitespace(): Unit {
        while (pos < limit) {
            let ch = source[pos]
            if (ch == b' ' || ch == b'\t' || ch == b'\n' || ch == b'\r') {
                pos++
            } else if (ch == b'#') {
                while (pos < limit && source[pos] != b'\n') {
                    pos++
                }
            } else {
                break
            }
        }
    }
    func node(flow: Bool): MermaidInputValue {
        whitespace();
        let start = pos
        if (pos >= limit) {
            return MermaidInputValue(start: start, end: start)
        }
        depth++
        if (depth > 256) {
            fail("YAML nesting exceeds 256", start, start);
            depth--;
            pos = limit
            return MermaidInputValue()
        }
        var tag = "";
        var anchor: ?MermaidInputValue = None
        while (pos < limit && (source[pos] == b'&' || source[pos] == b'!')) {
            let marker = source[pos];
            pos++;
            let nameStart = pos
            while (pos < limit && source[pos] != b' ' && source[pos] != b'\t' && source[pos] != b'\n') {
                pos++
            }
            let name = source[nameStart..pos]
            if (marker == b'&') {
                let placeholder = MermaidInputValue(kind: 6, start: start, end: pos)
                anchors[name] = placeholder
                anchor = Some(placeholder)
            } else {
                tag = "!" + name
            }
            whitespace()
        }
        var value = MermaidInputValue(start: start, end: pos)
        if (pos < limit && source[pos] == b'*') {
            pos++;
            let nameStart = pos
            while (pos < limit && source[pos] != b' ' && source[pos] != b'\t' && source[pos] != b',' && source[pos] !=
                    b']' && source[pos] != b'}') {
                pos++
            }
            let name = source[nameStart..pos]
            value = MermaidInputValue(kind: 6, start: start, end: pos)
            if (let Some(found) <- anchors.get(name)) {
                value.target = Some(found)
            } else {
                fail("Unknown YAML alias: " + name, start, pos)
            }
        } else if (pos < limit && (source[pos] == b'[' || source[pos] == b'{')) {
            let mapping = source[pos] == b'{';
            let close = if (mapping) {
                b'}'
            } else {
                b']'
            }
            value = MermaidInputValue(kind: if (mapping) {
                4
            } else {
                5
            }, start: start)
            pos++;
            limit = source.size
            whitespace()
            while (pos < limit && source[pos] != close && error.isNone()) {
                if (mapping) {
                    if (source[pos] == b'?' && pos + 1 < limit && (source[pos + 1] == b' ' || source[pos + 1] == b'\n')) {
                        pos++;
                        whitespace()
                    }
                    let key = node(true);
                    whitespace()
                    if (pos < limit && source[pos] == b':') {
                        pos++;
                        put(value, stringValue(key), node(true))
                    } else if (pos < limit && (source[pos] == b',' || source[pos] == close)) {
                        put(value, stringValue(key), MermaidInputValue(start: key.end, end: key.end))
                    } else {
                        fail("Expected ':' in flow mapping", pos, pos);
                        break
                    }
                } else {
                    let item = node(true);
                    whitespace()
                    if (pos < limit && source[pos] == b':') {
                        pos++;
                        let pair = MermaidInputValue(kind: 4, start: item.start);
                        put(pair, stringValue(item), node(true));
                        pair.end = pos
                        value.items.add(pair)
                    } else {
                        value.items.add(item)
                    }
                }
                whitespace()
                if (pos < limit && source[pos] == b',') {
                    pos++;
                    whitespace()
                } else if (pos < limit && source[pos] != close) {
                    fail("Expected ',' or flow collection end", pos, pos + 1);
                    break
                }
            }
            if (pos < limit && source[pos] == close) {
                pos++
            } else {
                fail("Unclosed YAML flow collection", start, pos)
            }
            value.end = pos
        } else if (!flow && pos < limit && (source[pos] == b'|' || source[pos] == b'>')) {
            value = blockScalar(inlineIndent)
        } else if (pos < limit && (source[pos] == b'"' || source[pos] == b'\'')) {
            value = quoted()
        } else {
            let textStart = pos
            while (pos < limit) {
                let ch = source[pos]
                if (flow && (ch == b',' || ch == b']' || ch == b'}' || (ch == b':' && (pos + 1 >= limit ||
                    source[pos + 1] == b' ' || source[pos + 1] == b'\n' || source[pos + 1] == b'[' || source[pos + 1] ==
                    b'{')))) {
                    break
                }
                if (ch == b'#' && (pos == textStart || source[pos - 1] == b' ')) {
                    break
                }
                if (!flow && ch == b':' && pos + 1 < limit && (source[pos + 1] == b' ' || source[pos + 1] == b'\t')) {
                    fail("Unquoted mapping separator in plain scalar", pos, pos + 1)
                }
                pos++
            }
            value = scalar(source[textStart..pos].trimAscii(), textStart, pos)
            if ((anchor.isSome() || !tag.isEmpty()) && value.kind == 0 && textStart == pos) {
                skipLines()
                if (line < lines.size) {
                    value = block(lines[line].indent)
                }
            } else if (!flow && allowContinuation && textStart < pos) {
                extendPlain(value, inlineIndent)
            }
        }
        if (!tag.isEmpty()) {
            value = tagged(tag, value)
        }
        if (let Some(found) <- anchor) {
            found.target = Some(value)
        }
        depth--;
        return value
    }
    func quoted(): MermaidInputValue {
        let start = pos;
        let delimiter = source[pos];
        pos++;
        limit = source.size
        var text = "";
        var closed = false
        while (pos < limit && error.isNone()) {
            let ch = source[pos];
            pos++
            if (ch == delimiter) {
                if (delimiter == b'\'' && pos < limit && source[pos] == b'\'') {
                    text += "'"
                    pos++;
                    continue
                }
                closed = true
                break
            }
            if (ch == b'\\' && delimiter == b'"') {
                if (pos >= limit) {
                    break
                }
                let escaped = source[pos];
                pos++
                match (escaped) {
                    case b'0' => text += "\u{0}"
                    case b'a' => text += "\u{7}"
                    case b'b' => text += "\u{8}"
                    case b't' | b'\t' => text += "\t"
                    case b'n' => text += "\n"
                    case b'v' => text += "\u{b}"
                    case b'f' => text += "\u{c}"
                    case b'r' => text += "\r"
                    case b'e' => text += "\u{1b}"
                    case b' ' => text += " "
                    case b'"' => text += "\""
                    case b'/' => text += "/"
                    case b'\\' => text += "\\"
                    case b'N' => text += "\u{85}"
                    case b'_' => text += "\u{a0}"
                    case b'L' => text += "\u{2028}"
                    case b'P' => text += "\u{2029}"
                    case b'\n' => while (pos < limit && (source[pos] == b' ' || source[pos] == b'\t')) {
                        pos++
                    }
                    case b'x' | b'u' | b'U' =>
                        let count: Int64 = if (escaped == b'x') {
                            2
                        } else if (escaped == b'u') {
                            4
                        } else {
                            8
                        }
                        if (pos + count > limit) {
                            fail("Incomplete YAML Unicode escape", pos - 2, pos);
                            break
                        }
                        try {
                            var code = Int64.parse(source[pos..pos + count], radix: 16)
                            if (count == 4 && code >= 55296 && code <= 56319 && pos + count + 6 <= limit &&
                                source[pos + count..pos + count + 2] == "\\u") {
                                let low = Int64.parse(source[pos + count + 2..pos + count + 6], radix: 16)
                                if (low >= 56320 && low <= 57343) {
                                    code = 65536 + (code - 55296) * 1024 + low - 56320
                                    pos += 6
                                }
                            }
                            if (code < 0 || code > 1114111 || (code >= 55296 && code <= 57343)) {
                                fail("Invalid Unicode scalar", pos, pos + count)
                            } else {
                                text += Rune(UInt32(code)).toString()
                            }
                        } catch (_: Exception) {
                            fail("Invalid YAML Unicode escape", pos, pos + count)
                        }
                        pos += count
                    case _ => fail("Unknown YAML quoted escape", pos - 2, pos)
                }
            } else if (ch == b'\n') {
                var blank: Int64 = 0
                while (pos < limit && (source[pos] == b' ' || source[pos] == b'\t' || source[pos] == b'\n')) {
                    if (source[pos] == b'\n') {
                        blank++
                    };
                    pos++
                }
                text += if (blank == 0) {
                    " "
                } else {
                    mermaidInputNewlines(blank)
                }
            } else {
                let byteStart = pos - 1
                while (pos < limit && (source[pos] & 0xC0) == 0x80) {
                    pos++
                }
                text += source[byteStart..pos]
            }
        }
        if (!closed) {
            fail("Unclosed YAML quoted scalar", start, pos)
        }
        return MermaidInputValue(kind: 1, text: text, start: start, end: pos)
    }
    func scalar(text: String, start: Int64, end: Int64): MermaidInputValue {
        let lower = text.toAsciiLower()
        if (text.isEmpty() || text == "~" || text == "null" || text == "Null" || text == "NULL") {
            return MermaidInputValue(text: text, start: start, end: end)
        }
        if (text == "true" || text == "True" || text == "TRUE" || text == "false" || text == "False" || text == "FALSE") {
            let value = MermaidInputValue(kind: 3, text: text, start: start, end: end);
            value.flag = lower == "true"
            return value
        }
        if (let Some(number) <- mermaidInputTryNumber(text)) {
            var storage = text
            // Retain the existing small-radix stringValue compatibility while
            // numeric is the canonical number. No Int64 bound affects typing.
            var digits = text;
            var negative = false
            if (digits.startsWith("+") || digits.startsWith("-")) {
                negative = digits.startsWith("-")
                digits = digits[1..]
            }
            if (digits.startsWith("0x") || digits.startsWith("0o") || digits.startsWith("0b")) {
                let radix: Int64 = if (digits.startsWith("0x")) {
                    16
                } else if (digits.startsWith("0o")) {
                    8
                } else {
                    2
                }
                try {
                    let integer = Int64.parse(digits[2..], radix: radix);
                    storage = (if (negative) {
                        -integer
                    } else {
                        integer
                    }).toString()
                } catch (_: Exception) {
                    ()
                }
            }
            let result = MermaidInputValue(kind: 2, text: storage, start: start, end: end);
            result.numeric = Some(number)
            return result
        }
        return MermaidInputValue(kind: 1, text: text, start: start, end: end)
    }

    func tagged(tag: String, value: MermaidInputValue): MermaidInputValue {
        var name = tag
        if (name.startsWith("!<tag:yaml.org,2002:") && name.endsWith(">")) {
            name = "!!" + name[20..name.size - 1]
        }
        var resolvedValue = value
        if (value.kind == 1 && name != "!!str" && name != "!!map" && name != "!!seq") {
            resolvedValue = scalar(value.text, value.start, value.end)
        }
        match (name) {
            case "!" | "!!str" =>
                if (value.kind == 4 || value.kind == 5) {
                    if (name == "!!str") {
                        fail("String tag requires a scalar", value.start, value.end)
                    };
                    return value
                }
                let text = if (value.kind == 1) {
                    value.text
                } else {
                    source[value.start..value.end].trimAscii()
                }
                return MermaidInputValue(kind: 1, text: text, start: value.start, end: value.end)
            case "!!null" =>
                if (resolvedValue.kind != 0) {
                    fail("Invalid !!null scalar", value.start, value.end)
                }
            case "!!bool" =>
                if (resolvedValue.kind != 3) {
                    fail("Invalid !!bool scalar", value.start, value.end)
                }
            case "!!int" | "!!float" =>
                if (resolvedValue.kind != 2) {
                    fail("Invalid numeric YAML tag", value.start, value.end)
                } else if (name == "!!float") {
                    let lexical = if (value.kind == 1) {
                        value.text
                    } else {
                        source[value.start..value.end].trimAscii()
                    }
                    let unsigned = if (lexical.startsWith("+") || lexical.startsWith("-")) {
                        lexical[1..]
                    } else {
                        lexical
                    }
                    if (unsigned.startsWith("0x") || unsigned.startsWith("0o") || unsigned.startsWith("0b")) {
                        fail("Invalid !!float scalar", value.start, value.end)
                    }
                } else if (name == "!!int") {
                    let lexical = if (value.kind == 1) {
                        value.text
                    } else {
                        source[value.start..value.end].trimAscii()
                    }
                    if (!mermaidInputIsIntegerScalar(lexical)) {
                        fail("Invalid !!int scalar", value.start, value.end)
                    }
                }
            case "!!map" =>
                if (value.kind != 4) {
                    fail("Invalid !!map value", value.start, value.end)
                }
            case "!!seq" =>
                if (value.kind != 5) {
                    fail("Invalid !!seq value", value.start, value.end)
                }
            case _ => fail("Unknown YAML tag: " + tag, value.start, value.end)
        }
        return resolvedValue
    }
    func stringValue(value: MermaidInputValue): String {
        return scalarString(value, ArrayList<MermaidInputValue>())
    }
    func scalarString(value: MermaidInputValue, ancestors: ArrayList<MermaidInputValue>): String {
        if (value.kind == 0) {
            return "null"
        }
        if (value.kind == 2) {
            return mermaidJsNumberString(mermaidInputNumber(value))
        }
        if (value.kind == 3) {
            return value.flag.toString()
        }
        if (value.kind == 4) {
            return "[object Object]"
        }
        if (value.kind == 5 || value.kind == 6) {
            for (previous in ancestors) {
                if (refEq(previous, value)) {
                    return ""
                }
            }
            ancestors.add(value)
            var result = ""
            if (value.kind == 6) {
                if (let Some(target) <- value.target) {
                    result = scalarString(target, ancestors)
                }
            } else {
                var first = true
                for (item in value.items) {
                    if (!first) {
                        result += ","
                    };
                    first = false
                    if (item.kind != 0) {
                        result += scalarString(item, ancestors)
                    }
                }
            }
            ancestors.remove(at: ancestors.size - 1);
            return result
        }
        return value.text
    }
}

internal func mermaidInputNewlines(count: Int64): String {
    var text = "";
    var i: Int64 = 0;
    while (i < count) {
        text += "\n"
        i++
    };
    return text
}
