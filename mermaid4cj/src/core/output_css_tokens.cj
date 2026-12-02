package mermaid4cj.core

import std.collection.ArrayList
import std.deriving.*

// One ephemeral CSS token stream for declarations, selectors, priorities and
// computed values. Comment gaps preserve token boundaries and are not whitespace.
// Original byte spans stay available for diagnostic/source fidelity.
@Derive[Equatable]
internal enum MermaidCssTokenKind {
    Identifier
    | Function
    | AtKeyword
    | Hash
    | Number
    | Dimension
    | Percentage
    | Quoted
    | Whitespace
    | Delimiter
    | Bad
}

internal class MermaidCssToken {
    MermaidCssToken(let kind: MermaidCssTokenKind, let value: String, let start: Int64, let end: Int64,
        let identifierHash!: Bool = false) {}
}

internal func mermaidCssTokenSpace(ch: UInt8): Bool {
    return ch == 32 || ch == 9 || ch == 10 || ch == 12 || ch == 13
}

internal func mermaidCssHex(ch: UInt8): Int64 {
    if (ch >= b'0' && ch <= b'9') {
        return Int64(ch - b'0')
    }
    if (ch >= b'a' && ch <= b'f') {
        return Int64(ch - b'a') + 10
    }
    if (ch >= b'A' && ch <= b'F') {
        return Int64(ch - b'A') + 10
    }
    return -1
}

internal func mermaidCssEscapeEnd(text: String, start: Int64): Int64 {
    if (start >= text.size || text[start] != b'\\' || start + 1 >= text.size) {
        return start
    }
    var at = start + 1
    if (text[at] == 10 || text[at] == 12 || text[at] == 13) {
        return start
    }
    var count: Int64 = 0
    while (at < text.size && count < 6 && mermaidCssHex(text[at]) >= 0) {
        at++;
        count++
    }
    if (count > 0) {
        if (at < text.size && mermaidCssTokenSpace(text[at])) {
            let wasCr = text[at] == 13;
            at++
            if (wasCr && at < text.size && text[at] == 10) {
                at++
            }
        }
        return at
    }
    // A non-ASCII escaped codepoint occupies one complete UTF-8 sequence.
    at++
    while (at < text.size && text[at] >= 0x80 && text[at] < 0xc0) {
        at++
    }
    return at
}

internal func mermaidCssDecodeEscapes(text: String): String {
    let out = StringBuilder();
    var at: Int64 = 0;
    var copied: Int64 = 0
    while (at < text.size) {
        if (text[at] != b'\\') {
            at++;
            continue
        }
        out.append(text[copied..at])
        if (at + 1 < text.size && (text[at + 1] == 10 || text[at + 1] == 12 || text[at + 1] == 13)) {
            at += 2
            if (text[at - 1] == 13 && at < text.size && text[at] == 10) {
                at++
            }
            copied = at
            continue
        }
        let end = mermaidCssEscapeEnd(text, at)
        if (end == at) {
            out.append("\u{fffd}");
            at++;
            copied = at
            continue
        }
        var point = at + 1;
        var value: Int64 = 0;
        var count: Int64 = 0
        while (point < end && count < 6 && mermaidCssHex(text[point]) >= 0) {
            value = value * 16 + mermaidCssHex(text[point])
            point++;
            count++
        }
        if (count > 0) {
            let scalar = if (value == 0 || value > 0x10ffff || (value >= 0xd800 && value <= 0xdfff)) {
                0xfffd
            } else {
                value
            }
            out.append(Rune(UInt32(scalar)).toString())
        } else {
            out.append(text[at + 1..end])
        }
        at = end
        copied = at
    }
    out.append(text[copied..]);
    return out.toString()
}

internal func mermaidCssNameStart(ch: UInt8): Bool {
    return ch >= 0x80 || (ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z') || ch == b'_'
}

internal func mermaidCssNameChar(ch: UInt8): Bool {
    return mermaidCssNameStart(ch) || (ch >= b'0' && ch <= b'9') || ch == b'-'
}

internal func mermaidCssStartsName(text: String, at: Int64): Bool {
    if (at >= text.size) {
        return false
    }
    let ch = text[at]
    if (mermaidCssNameStart(ch)) {
        return true
    }
    if (ch == b'\\') {
        return mermaidCssEscapeEnd(text, at) > at
    }
    if (ch != b'-' || at + 1 >= text.size) {
        return false
    }
    return text[at + 1] == b'-' || mermaidCssNameStart(text[at + 1]) || (text[at + 1] == b'\\' &&
        mermaidCssEscapeEnd(text, at + 1) > at + 1)
}

internal func mermaidCssNameEnd(text: String, start: Int64): Int64 {
    var at = start
    while (at < text.size) {
        if (mermaidCssNameChar(text[at])) {
            at++;
            continue
        }
        if (text[at] == b'\\') {
            let end = mermaidCssEscapeEnd(text, at)
            if (end > at) {
                at = end
                continue
            }
        }
        break
    }
    return at
}

internal func mermaidCssNumberEnd(text: String, start: Int64): Int64 {
    var at = start
    if (at < text.size && (text[at] == b'+' || text[at] == b'-')) {
        at++
    }
    var digits: Int64 = 0
    while (at < text.size && text[at] >= b'0' && text[at] <= b'9') {
        at++;
        digits++
    }
    if (at + 1 < text.size && text[at] == b'.' && text[at + 1] >= b'0' && text[at + 1] <= b'9') {
        at++
        while (at < text.size && text[at] >= b'0' && text[at] <= b'9') {
            at++;
            digits++
        }
    }
    if (digits == 0) {
        return start
    }
    if (at < text.size && (text[at] == b'e' || text[at] == b'E')) {
        var end = at + 1
        if (end < text.size && (text[end] == b'+' || text[end] == b'-')) {
            end++
        }
        let first = end
        while (end < text.size && text[end] >= b'0' && text[end] <= b'9') {
            end++
        }
        if (end > first) {
            at = end
        }
    }
    return at
}

internal func mermaidCssTokens(text: String): Array<MermaidCssToken> {
    let result = ArrayList<MermaidCssToken>();
    var at: Int64 = 0
    while (at < text.size) {
        let start = at;
        let ch = text[at]
        if (ch == b'/' && at + 1 < text.size && text[at + 1] == b'*') {
            if (let Some(end) <- text.indexOf("*/", at + 2)) {
                at = end + 2
            } else {
                at = text.size
            }
            continue
        }
        if (mermaidCssTokenSpace(ch)) {
            at++
            while (at < text.size && mermaidCssTokenSpace(text[at])) {
                at++
            }
            result.add(MermaidCssToken(MermaidCssTokenKind.Whitespace, text[start..at], start, at));
            continue
        }
        if (ch == b'"' || ch == b'\'') {
            let delimiter = ch;
            at++;
            let inside = at;
            var bad = false
            while (at < text.size && text[at] != delimiter) {
                if (text[at] == 10 || text[at] == 12 || text[at] == 13) {
                    bad = true
                    break
                }
                if (text[at] == b'\\') {
                    let end = mermaidCssEscapeEnd(text, at)
                    if (end > at) {
                        at = end
                        continue
                    }
                    // Escaped newline continues a CSS string without a character.
                    if (at + 1 < text.size && mermaidCssTokenSpace(text[at + 1])) {
                        at += 2
                        if (text[at - 1] == 13 && at < text.size && text[at] == 10) {
                            at++
                        }
                        continue
                    }
                }
                at++
            }
            let end = at
            if (at >= text.size || bad) {
                result.add(MermaidCssToken(MermaidCssTokenKind.Bad, text[start..at], start, at));
                continue
            }
            at++
            result.add(MermaidCssToken(MermaidCssTokenKind.Quoted, mermaidCssDecodeEscapes(text[inside..end]), start, at));
            continue
        }
        let numeric = mermaidCssNumberEnd(text, at)
        if (numeric > at) {
            at = numeric
            if (mermaidCssStartsName(text, at)) {
                at = mermaidCssNameEnd(text, at)
                result.add(
                    MermaidCssToken(MermaidCssTokenKind.Dimension, mermaidCssDecodeEscapes(text[start..at]), start, at))
            } else if (at < text.size && text[at] == b'%') {
                at++;
                result.add(MermaidCssToken(MermaidCssTokenKind.Percentage, text[start..at], start, at))
            } else {
                result.add(MermaidCssToken(MermaidCssTokenKind.Number, text[start..at], start, at))
            }
            continue
        }
        if (ch == b'@' && mermaidCssStartsName(text, at + 1)) {
            at = mermaidCssNameEnd(text, at + 1)
            result.add(
                MermaidCssToken(MermaidCssTokenKind.AtKeyword, mermaidCssDecodeEscapes(text[start + 1..at]), start, at))
            continue
        }
        if (ch == b'#' && at + 1 < text.size && (mermaidCssNameChar(text[at + 1]) || text[at + 1] == b'\\')) {
            at = mermaidCssNameEnd(text, at + 1)
            result.add(
                MermaidCssToken(MermaidCssTokenKind.Hash, mermaidCssDecodeEscapes(text[start + 1..at]), start, at,
                    identifierHash: mermaidCssStartsName(text, start + 1)));
            continue
        }
        if (mermaidCssStartsName(text, at)) {
            at = mermaidCssNameEnd(text, at)
            let name = mermaidCssDecodeEscapes(text[start..at])
            if (at < text.size && text[at] == b'(') {
                at++;
                result.add(MermaidCssToken(MermaidCssTokenKind.Function, name, start, at))
            } else {
                result.add(MermaidCssToken(MermaidCssTokenKind.Identifier, name, start, at))
            }
            continue
        }
        at++
        result.add(MermaidCssToken(MermaidCssTokenKind.Delimiter, text[start..at], start, at))
    }
    return result.toArray()
}

// A value serializer preserves lexical separation without turning comments into
// CSS whitespace indiscriminately. Selectors consume tokens directly instead.
internal func mermaidCssValueTokens(source: String, tokens: Array<MermaidCssToken>): String {
    let out = StringBuilder();
    var previous: ?MermaidCssToken = None
    for (token in tokens) {
        if (token.kind == MermaidCssTokenKind.Whitespace) {
            out.append(source[token.start..token.end]);
            previous = None
            continue
        }
        let raw = source[token.start..token.end]
        if (let Some(left) <- previous) {
            let joined = source[left.start..left.end] + raw
            let checked = mermaidCssTokens(joined)
            if (checked.size != 2 || checked[0].kind != left.kind || checked[1].kind != token.kind ||
                checked[0].value != left.value || checked[1].value != token.value) {
                out.append(" ")
            }
        }
        out.append(raw);
        previous = Some(token)
    }
    return out.toString()
}

// Only one identifier is a CSS keyword. Comments do not fuse adjacent tokens:
// bold/**/ is bold, while bo/**/ld is two identifiers and is not a keyword.
internal func mermaidCssKeyword(source: String): ?String {
    var keyword: ?String = None
    for (token in mermaidCssTokens(source)) {
        if (token.kind == MermaidCssTokenKind.Whitespace) {
            continue
        }
        if (token.kind != MermaidCssTokenKind.Identifier || keyword.isSome()) {
            return None
        }
        keyword = Some(token.value.toAsciiLower())
    };
    return keyword
}
