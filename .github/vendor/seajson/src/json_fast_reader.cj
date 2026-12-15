package seajson

import std.collection.ArrayList

// ============================================================================
// JsonFastReader - strict low-allocation parser lane
// ============================================================================
//
// This parser validates one complete JSON document without building JsonValue or
// JsonValueView trees. It is intended for parse-only / accept-reject workloads
// and benchmarked separately from the DOM/View APIs.

/// Lightweight result returned by `parseJsonFast`.
public class JsonFastParseResult {
    public let byteCount: Int64
    public let valueCount: Int64
    public let objectCount: Int64
    public let arrayCount: Int64
    public let stringCount: Int64
    public let numberCount: Int64

    public init(
        byteCount: Int64,
        valueCount: Int64,
        objectCount: Int64,
        arrayCount: Int64,
        stringCount: Int64,
        numberCount: Int64
    ) {
        this.byteCount = byteCount
        this.valueCount = valueCount
        this.objectCount = objectCount
        this.arrayCount = arrayCount
        this.stringCount = stringCount
        this.numberCount = numberCount
    }
}

/// Lazy JSON value representation used by the fast lane.
///
/// Strings and numbers are stored as views/spans until callers ask for an owned
/// value. Object keys are also views. Escaped strings fall back to an allocated
/// decoded string, while unescaped strings stay zero-copy.
public enum JsonFastValue {
    | JsonFastNull
    | JsonFastBoolVal(Bool)
    | JsonFastNumberVal(StringView)
    | JsonFastStrVal(StringView)
    | JsonFastArrVal(ArrayList<JsonFastValue>)
    | JsonFastObjVal(ArrayList<(StringView, JsonFastValue)>)
}

/// Strict fast parser that validates JSON without materializing a value tree.
public class JsonFastReader {
    private let src: String
    private var pos: Int64 = 0
    private var valueCount: Int64 = 0
    private var objectCount: Int64 = 0
    private var arrayCount: Int64 = 0
    private var stringCount: Int64 = 0
    private var numberCount: Int64 = 0

    public init(src: String) {
        this.src = src
    }

    /// Parse the entire input and return lightweight parse counters.
    public func read(): JsonFastParseResult {
        skipWhitespace()
        if (pos >= src.size) {
            fail(JsonErrEOF, "unexpected end of input")
        }
        skipValue()
        skipWhitespace()
        if (pos < src.size) {
            fail(JsonErrTrailing, "unexpected content after valid JSON")
        }
        JsonFastParseResult(
            src.size,
            valueCount,
            objectCount,
            arrayCount,
            stringCount,
            numberCount
        )
    }

    private func skipValue(): Unit {
        skipWhitespace()
        if (pos >= src.size) {
            fail(JsonErrEOF, "unexpected end of input")
        }
        valueCount += 1
        let ch = src[pos]
        if (ch == CH_LBRACE) {
            skipObject()
        } else if (ch == CH_LBRACKET) {
            skipArray()
        } else if (ch == CH_QUOTE) {
            skipString()
        } else if (ch == CH_t) {
            matchLiteral("true")
        } else if (ch == CH_f) {
            matchLiteral("false")
        } else if (ch == CH_n) {
            matchLiteral("null")
        } else if (ch == CH_MINUS || (ch >= CH_0 && ch <= CH_9)) {
            skipNumber()
        } else {
            fail(JsonErrSyntax, "unexpected character")
        }
    }

    private func skipObject(): Unit {
        objectCount += 1
        pos += 1
        skipWhitespace()
        if (pos < src.size && src[pos] == CH_RBRACE) {
            pos += 1
            return
        }
        while (true) {
            skipWhitespace()
            if (pos >= src.size || src[pos] != CH_QUOTE) {
                fail(JsonErrSyntax, "expected object key")
            }
            skipString()
            skipWhitespace()
            expectRaw(CH_COLON)
            skipValue()
            skipWhitespace()
            if (pos >= src.size) {
                fail(JsonErrEOF, "unterminated object")
            }
            if (src[pos] == CH_RBRACE) {
                pos += 1
                return
            }
            expectRaw(CH_COMMA)
        }
        fail(JsonErrOther, "unreachable object parser state")
    }

    private func skipArray(): Unit {
        arrayCount += 1
        pos += 1
        skipWhitespace()
        if (pos < src.size && src[pos] == CH_RBRACKET) {
            pos += 1
            return
        }
        while (true) {
            skipValue()
            skipWhitespace()
            if (pos >= src.size) {
                fail(JsonErrEOF, "unterminated array")
            }
            if (src[pos] == CH_RBRACKET) {
                pos += 1
                return
            }
            expectRaw(CH_COMMA)
        }
        fail(JsonErrOther, "unreachable array parser state")
    }

    private func skipString(): Unit {
        stringCount += 1
        expectRaw(CH_QUOTE)
        while (pos < src.size) {
            let ch = src[pos]
            pos += 1
            if (ch == CH_QUOTE) {
                return
            }
            if (ch < 32) {
                fail(JsonErrSyntax, "unescaped control character in string")
            }
            if (ch == CH_BACKSLASH) {
                if (pos >= src.size) {
                    fail(JsonErrEOF, "unterminated escape in string")
                }
                let esc = src[pos]
                pos += 1
                if (esc == CH_QUOTE || esc == CH_BACKSLASH || esc == CH_SLASH ||
                    esc == CH_b || esc == CH_f || esc == CH_n || esc == CH_r || esc == CH_t) {
                    continue
                }
                if (esc == CH_u) {
                    skipFourHexDigits()
                    continue
                }
                fail(JsonErrSyntax, "invalid escape sequence")
            }
        }
        fail(JsonErrEOF, "unterminated string")
    }

    private func skipNumber(): Unit {
        numberCount += 1
        if (src[pos] == CH_MINUS) {
            pos += 1
            if (pos >= src.size) {
                fail(JsonErrEOF, "unterminated number")
            }
        }

        if (src[pos] == CH_0) {
            pos += 1
            if (pos < src.size && isDigit(src[pos])) {
                fail(JsonErrSyntax, "leading zero in number")
            }
        } else if (src[pos] >= CH_1 && src[pos] <= CH_9) {
            pos += 1
            while (pos < src.size && isDigit(src[pos])) {
                pos += 1
            }
        } else {
            fail(JsonErrSyntax, "expected digit")
        }

        if (pos < src.size && src[pos] == CH_DOT) {
            pos += 1
            readOneOrMoreDigits()
        }

        if (pos < src.size && (src[pos] == CH_E_LOWER || src[pos] == CH_E_UPPER)) {
            pos += 1
            if (pos < src.size && (src[pos] == CH_PLUS || src[pos] == CH_MINUS)) {
                pos += 1
            }
            readOneOrMoreDigits()
        }
    }

    private func readOneOrMoreDigits(): Unit {
        if (pos >= src.size || !isDigit(src[pos])) {
            fail(JsonErrSyntax, "expected digit")
        }
        while (pos < src.size && isDigit(src[pos])) {
            pos += 1
        }
    }

    private func matchLiteral(lit: String): Unit {
        let bytes = lit.toArray()
        if (pos + bytes.size > src.size) {
            fail(JsonErrEOF, "unexpected end of literal")
        }
        var i: Int64 = 0
        while (i < bytes.size) {
            if (src[pos + i] != bytes[i]) {
                fail(JsonErrSyntax, "invalid literal")
            }
            i += 1
        }
        pos += bytes.size
    }

    private func skipFourHexDigits(): Unit {
        if (pos + 4 > src.size) {
            fail(JsonErrEOF, "unterminated unicode escape")
        }
        var i: Int64 = 0
        while (i < 4) {
            if (!isHexDigit(src[pos + i])) {
                fail(JsonErrSyntax, "invalid hex digit in unicode escape")
            }
            i += 1
        }
        pos += 4
    }

    private func skipWhitespace(): Unit {
        while (pos < src.size) {
            let ch = src[pos]
            if (ch == CH_SPACE || ch == CH_TAB || ch == CH_NL || ch == CH_CR) {
                pos += 1
            } else {
                return
            }
        }
    }

    private func expectRaw(ch: UInt8): Unit {
        if (pos >= src.size) {
            fail(JsonErrEOF, "unexpected end of input")
        }
        if (src[pos] != ch) {
            fail(JsonErrSyntax, "expected character")
        }
        pos += 1
    }

    private func isDigit(ch: UInt8): Bool {
        ch >= CH_0 && ch <= CH_9
    }

    private func isHexDigit(ch: UInt8): Bool {
        (ch >= CH_0 && ch <= CH_9) ||
        (ch >= CH_a && ch <= CH_f) ||
        (ch >= CH_A && ch <= CH_F)
    }

    private func fail(kind: JsonErrorKind, message: String): Nothing {
        throw JsonDecodeError(kind, message, path: "", offset: pos, line: 0, column: 0)
    }
}

/// Strict fast parser that produces a lazy value tree.
public class JsonFastValueReader {
    private let src: String
    private var pos: Int64 = 0

    public init(src: String) {
        this.src = src
    }

    public func read(): JsonFastValue {
        skipWhitespace()
        if (pos >= src.size) {
            fail(JsonErrEOF, "unexpected end of input")
        }
        let value = readValue()
        skipWhitespace()
        if (pos < src.size) {
            fail(JsonErrTrailing, "unexpected content after valid JSON")
        }
        value
    }

    private func readValue(): JsonFastValue {
        skipWhitespace()
        if (pos >= src.size) {
            fail(JsonErrEOF, "unexpected end of input")
        }
        let ch = src[pos]
        if (ch == CH_LBRACE) {
            readObject()
        } else if (ch == CH_LBRACKET) {
            readArray()
        } else if (ch == CH_QUOTE) {
            JsonFastStrVal(readStringView())
        } else if (ch == CH_t) {
            matchLiteral("true")
            JsonFastBoolVal(true)
        } else if (ch == CH_f) {
            matchLiteral("false")
            JsonFastBoolVal(false)
        } else if (ch == CH_n) {
            matchLiteral("null")
            JsonFastNull
        } else if (ch == CH_MINUS || (ch >= CH_0 && ch <= CH_9)) {
            JsonFastNumberVal(readNumberView())
        } else {
            fail(JsonErrSyntax, "unexpected character")
        }
    }

    private func readObject(): JsonFastValue {
        expectRaw(CH_LBRACE)
        let entries = ArrayList<(StringView, JsonFastValue)>()
        skipWhitespace()
        if (pos < src.size && src[pos] == CH_RBRACE) {
            pos += 1
            return JsonFastObjVal(entries)
        }
        while (true) {
            skipWhitespace()
            if (pos >= src.size || src[pos] != CH_QUOTE) {
                fail(JsonErrSyntax, "expected object key")
            }
            let key = readStringView()
            skipWhitespace()
            expectRaw(CH_COLON)
            let value = readValue()
            entries.add((key, value))
            skipWhitespace()
            if (pos >= src.size) {
                fail(JsonErrEOF, "unterminated object")
            }
            if (src[pos] == CH_RBRACE) {
                pos += 1
                return JsonFastObjVal(entries)
            }
            expectRaw(CH_COMMA)
        }
        fail(JsonErrOther, "unreachable object parser state")
    }

    private func readArray(): JsonFastValue {
        expectRaw(CH_LBRACKET)
        let items = ArrayList<JsonFastValue>()
        skipWhitespace()
        if (pos < src.size && src[pos] == CH_RBRACKET) {
            pos += 1
            return JsonFastArrVal(items)
        }
        while (true) {
            items.add(readValue())
            skipWhitespace()
            if (pos >= src.size) {
                fail(JsonErrEOF, "unterminated array")
            }
            if (src[pos] == CH_RBRACKET) {
                pos += 1
                return JsonFastArrVal(items)
            }
            expectRaw(CH_COMMA)
        }
        fail(JsonErrOther, "unreachable array parser state")
    }

    private func readStringView(): StringView {
        expectRaw(CH_QUOTE)
        let start = pos
        var needsEscape = false
        while (pos < src.size) {
            let ch = src[pos]
            if (ch == CH_QUOTE) {
                if (!needsEscape) {
                    let value = StringView(src, start, pos - start)
                    pos += 1
                    return value
                }
                break
            }
            if (ch < 32) {
                fail(JsonErrSyntax, "unescaped control character in string")
            }
            if (ch == CH_BACKSLASH) {
                needsEscape = true
            }
            pos += 1
        }

        pos = start
        let buf = ArrayList<UInt8>()
        while (pos < src.size) {
            let ch = src[pos]
            pos += 1
            if (ch == CH_QUOTE) {
                let decoded = String.fromUtf8(buf.toArray())
                return StringView(decoded, 0, decoded.size)
            }
            if (ch == CH_BACKSLASH) {
                if (pos >= src.size) {
                    fail(JsonErrEOF, "unterminated escape in string")
                }
                let esc = src[pos]
                pos += 1
                if (esc == CH_QUOTE) { buf.add(CH_QUOTE) }
                else if (esc == CH_BACKSLASH) { buf.add(CH_BACKSLASH) }
                else if (esc == CH_SLASH) { buf.add(CH_SLASH) }
                else if (esc == CH_b) { buf.add(8) }
                else if (esc == CH_f) { buf.add(12) }
                else if (esc == CH_n) { buf.add(CH_NL) }
                else if (esc == CH_r) { buf.add(CH_CR) }
                else if (esc == CH_t) { buf.add(CH_TAB) }
                else if (esc == CH_u) { appendUnicodeEscape(buf) }
                else { fail(JsonErrSyntax, "invalid escape sequence") }
            } else {
                if (ch < 32) {
                    fail(JsonErrSyntax, "unescaped control character in string")
                }
                buf.add(ch)
            }
        }
        fail(JsonErrEOF, "unterminated string")
    }

    private func readNumberView(): StringView {
        let start = pos
        if (src[pos] == CH_MINUS) {
            pos += 1
            if (pos >= src.size) {
                fail(JsonErrEOF, "unterminated number")
            }
        }

        if (src[pos] == CH_0) {
            pos += 1
            if (pos < src.size && isDigit(src[pos])) {
                fail(JsonErrSyntax, "leading zero in number")
            }
        } else if (src[pos] >= CH_1 && src[pos] <= CH_9) {
            pos += 1
            while (pos < src.size && isDigit(src[pos])) {
                pos += 1
            }
        } else {
            fail(JsonErrSyntax, "expected digit")
        }

        if (pos < src.size && src[pos] == CH_DOT) {
            pos += 1
            readOneOrMoreDigits()
        }

        if (pos < src.size && (src[pos] == CH_E_LOWER || src[pos] == CH_E_UPPER)) {
            pos += 1
            if (pos < src.size && (src[pos] == CH_PLUS || src[pos] == CH_MINUS)) {
                pos += 1
            }
            readOneOrMoreDigits()
        }
        StringView(src, start, pos - start)
    }

    private func appendUnicodeEscape(buf: ArrayList<UInt8>): Unit {
        let codePoint = readUnicodeCodePoint()
        appendUtf8(buf, codePoint)
    }

    private func readUnicodeCodePoint(): Int64 {
        if (pos + 4 > src.size) {
            fail(JsonErrEOF, "unterminated unicode escape")
        }
        var hex: Int64 = 0
        var i: Int64 = 0
        while (i < 4) {
            let digit = hexDigit(src[pos])
            if (digit < 0) {
                fail(JsonErrSyntax, "invalid hex digit in unicode escape")
            }
            hex = hex * 16 + digit
            pos += 1
            i += 1
        }
        if (hex >= 0xD800 && hex <= 0xDBFF) {
            if (pos + 6 <= src.size && src[pos] == CH_BACKSLASH && src[pos + 1] == CH_u) {
                pos += 2
                var lowHex: Int64 = 0
                var j: Int64 = 0
                while (j < 4) {
                    let digit = hexDigit(src[pos])
                    if (digit < 0) {
                        fail(JsonErrSyntax, "invalid hex digit in low surrogate")
                    }
                    lowHex = lowHex * 16 + digit
                    pos += 1
                    j += 1
                }
                if (lowHex >= 0xDC00 && lowHex <= 0xDFFF) {
                    return 0x10000 + (hex - 0xD800) * 0x400 + (lowHex - 0xDC00)
                }
                return 0xFFFD
            }
            return 0xFFFD
        }
        hex
    }

    private func appendUtf8(buf: ArrayList<UInt8>, cp: Int64): Unit {
        if (cp < 0x80) {
            buf.add(UInt8(cp))
        } else if (cp < 0x800) {
            buf.add(UInt8(0xC0 | (cp >> 6)))
            buf.add(UInt8(0x80 | (cp & 0x3F)))
        } else if (cp < 0x10000) {
            buf.add(UInt8(0xE0 | (cp >> 12)))
            buf.add(UInt8(0x80 | ((cp >> 6) & 0x3F)))
            buf.add(UInt8(0x80 | (cp & 0x3F)))
        } else {
            buf.add(UInt8(0xF0 | (cp >> 18)))
            buf.add(UInt8(0x80 | ((cp >> 12) & 0x3F)))
            buf.add(UInt8(0x80 | ((cp >> 6) & 0x3F)))
            buf.add(UInt8(0x80 | (cp & 0x3F)))
        }
    }

    private func readOneOrMoreDigits(): Unit {
        if (pos >= src.size || !isDigit(src[pos])) {
            fail(JsonErrSyntax, "expected digit")
        }
        while (pos < src.size && isDigit(src[pos])) {
            pos += 1
        }
    }

    private func matchLiteral(lit: String): Unit {
        let bytes = lit.toArray()
        if (pos + bytes.size > src.size) {
            fail(JsonErrEOF, "unexpected end of literal")
        }
        var i: Int64 = 0
        while (i < bytes.size) {
            if (src[pos + i] != bytes[i]) {
                fail(JsonErrSyntax, "invalid literal")
            }
            i += 1
        }
        pos += bytes.size
    }

    private func skipWhitespace(): Unit {
        while (pos < src.size) {
            let ch = src[pos]
            if (ch == CH_SPACE || ch == CH_TAB || ch == CH_NL || ch == CH_CR) {
                pos += 1
            } else {
                return
            }
        }
    }

    private func expectRaw(ch: UInt8): Unit {
        if (pos >= src.size) {
            fail(JsonErrEOF, "unexpected end of input")
        }
        if (src[pos] != ch) {
            fail(JsonErrSyntax, "expected character")
        }
        pos += 1
    }

    private func isDigit(ch: UInt8): Bool {
        ch >= CH_0 && ch <= CH_9
    }

    private func hexDigit(ch: UInt8): Int64 {
        if (ch >= CH_0 && ch <= CH_9) { Int64(ch) - Int64(CH_0) }
        else if (ch >= CH_a && ch <= CH_f) { Int64(ch) - Int64(CH_a) + 10 }
        else if (ch >= CH_A && ch <= CH_F) { Int64(ch) - Int64(CH_A) + 10 }
        else { -1 }
    }

    private func fail(kind: JsonErrorKind, message: String): Nothing {
        throw JsonDecodeError(kind, message, path: "", offset: pos, line: 0, column: 0)
    }
}

/// Parse a JSON document through the fast validation/counting lane.
public func parseJsonFast(json: String): JsonFastParseResult {
    JsonFastReader(json).read()
}

/// Parse a JSON document into a lazy fast value tree.
public func parseJsonFastValue(json: String): JsonFastValue {
    JsonFastValueReader(json).read()
}

/// Return true when the input is a complete strict JSON document.
public func validateJsonFast(json: String): Bool {
    try {
        let _ = parseJsonFast(json)
        true
    } catch (_) {
        false
    }
}

/// Try to parse through the fast lane, returning None on failure.
public func tryParseJsonFast(json: String): ?JsonFastParseResult {
    try {
        Some(parseJsonFast(json))
    } catch (_) {
        None
    }
}

/// Try to parse into a lazy fast value tree, returning None on failure.
public func tryParseJsonFastValue(json: String): ?JsonFastValue {
    try {
        Some(parseJsonFastValue(json))
    } catch (_) {
        None
    }
}

/// Return a field from a fast object value.
public func jsonFastField(v: JsonFastValue, key: String): ?JsonFastValue {
    match (v) {
        case JsonFastObjVal(entries) =>
            var i: Int64 = 0
            while (i < entries.size) {
                let (keyView, value) = entries[i]
                if (keyView.equals(key)) {
                    return Some(value)
                }
                i += 1
            }
            None
        case _ => None
    }
}

/// ASCII-only field lookup helper for the fast lane.
///
/// This is the safe boundary that a later unsafe key fast path must preserve:
/// non-ASCII query keys are rejected here instead of falling into unchecked
/// byte tricks.
public func jsonFastFieldAscii(v: JsonFastValue, key: String): ?JsonFastValue {
    if (!isAsciiString(key)) {
        return None
    }
    jsonFastField(v, key)
}

public func jsonFastAsStringView(v: JsonFastValue): ?StringView {
    match (v) {
        case JsonFastStrVal(view) => Some(view)
        case _ => None
    }
}

public func jsonFastAsInt(v: JsonFastValue): ?Int64 {
    match (v) {
        case JsonFastNumberVal(view) => Some(parseFastIntView(view))
        case _ => None
    }
}

public func jsonFastAsBool(v: JsonFastValue): ?Bool {
    match (v) {
        case JsonFastBoolVal(value) => Some(value)
        case _ => None
    }
}

public func jsonFastArraySize(v: JsonFastValue): Int64 {
    match (v) {
        case JsonFastArrVal(items) => items.size
        case _ => 0
    }
}

public func jsonFastObjectSize(v: JsonFastValue): Int64 {
    match (v) {
        case JsonFastObjVal(entries) => entries.size
        case _ => 0
    }
}

func isAsciiString(value: String): Bool {
    var i: Int64 = 0
    while (i < value.size) {
        if (value[i] > 127) {
            return false
        }
        i += 1
    }
    true
}

func parseFastIntView(view: StringView): Int64 {
    var i: Int64 = 0
    var neg = false
    if (view.size() > 0 && view.get(0) == CH_MINUS) {
        neg = true
        i = 1
    }
    var n: Int64 = 0
    while (i < view.size()) {
        let ch = view.get(i)
        if (ch < CH_0 || ch > CH_9) {
            return 0
        }
        n = n * 10 + (Int64(ch) - Int64(CH_0))
        i += 1
    }
    if (neg) { -n } else { n }
}
