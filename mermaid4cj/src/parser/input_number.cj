package mermaid4cj.parser

import std.convert.*

// Fixed js-yaml4.3.0 JSON_SCHEMA int/float resolver and constructor semantics.
// This is numeric typing only; JS Number-to-String formatting is separate.
internal func mermaidInputTryNumber(raw: String): ?Float64 {
    if (raw == ".inf" || raw == ".Inf" || raw == ".INF" || raw == "+.inf" || raw == "+.Inf" || raw == "+.INF") {
        return Some(Float64.Inf)
    }
    if (raw == "-.inf" || raw == "-.Inf" || raw == "-.INF") {
        return Some(-Float64.Inf)
    }
    if (raw == ".nan" || raw == ".NaN" || raw == ".NAN") {
        return Some(Float64.NaN)
    }
    if (raw.isEmpty()) {
        return None
    }
    var start: Int64 = 0;
    var negative = false
    if (raw[0] == b'+' || raw[0] == b'-') {
        negative = raw[0] == b'-'
        start = 1
    }
    if (start == raw.size) {
        return None
    }
    let value = raw[start..]
    if (value.startsWith("0x") || value.startsWith("0o") || value.startsWith("0b")) {
        let shift: Int64 = if (value[1] == b'x') {
            4
        } else if (value[1] == b'o') {
            3
        } else {
            1
        }
        return mermaidInputRadixNumber(value[2..], shift, negative)
    }
    // Integers are resolved before floats. The exact spelling0 discards sign
    // in parseYamlInteger; other signed zero spellings preserve JS multiplication.
    var integer = true
    for (byte in value.toArray()) {
        if (byte < b'0' || byte > b'9') {
            integer = false
            break
        }
    }
    if (integer && value == "0") {
        return Some(0.0)
    }
    var pos = start;
    var digits: Int64 = 0
    while (pos < raw.size && raw[pos] >= b'0' && raw[pos] <= b'9') {
        pos++;
        digits++
    }
    if (digits == 0 && start != 0) {
        return None
    }
    if (pos < raw.size && raw[pos] == b'.') {
        pos++;
        var after: Int64 = 0
        while (pos < raw.size && raw[pos] >= b'0' && raw[pos] <= b'9') {
            pos++;
            after++
        }
        if (digits == 0 && after == 0) {
            return None
        }
    } else if (digits == 0) {
        return None
    }
    if (pos < raw.size && (raw[pos] == b'e' || raw[pos] == b'E')) {
        pos++;
        if (pos < raw.size && (raw[pos] == b'+' || raw[pos] == b'-')) {
            pos++
        }
        var exponentDigits: Int64 = 0
        while (pos < raw.size && raw[pos] >= b'0' && raw[pos] <= b'9') {
            pos++;
            exponentDigits++
        }
        if (exponentDigits == 0) {
            return None
        }
    }
    if (pos != raw.size) {
        return None
    }
    try {
        let number = Float64.parse(raw);
        return if (number.isNaN() || number.isInf()) {
            None
        } else {
            Some(number)
        }
    } catch (_: Exception) {
        return None
    }
}

private func mermaidInputRadixNumber(value: String, shift: Int64, negative: Bool): ?Float64 {
    if (value.isEmpty()) {
        return None
    }
    var prefix: UInt64 = 0;
    var count: Int64 = 0;
    var sticky = false;
    var started = false
    for (byte in value.toArray()) {
        let digit: Int64 = if (byte >= b'0' && byte <= b'9') {
            Int64(byte - b'0')
        } else if (byte >= b'a' && byte <= b'f') {
            Int64(byte - b'a') + 10
        } else if (byte >= b'A' && byte <= b'F') {
            Int64(byte - b'A') + 10
        } else {
            -1
        }
        if (digit < 0 || digit >= (1 << shift)) {
            return None
        }
        var bit = shift
        while (bit > 0) {
            bit--;
            let one = (digit & (1 << bit)) != 0
            if (!started && !one) {
                continue
            };
            started = true
            count++
            if (count <= 54) {
                prefix = (prefix << 1) | (if (one) {
                    1
                } else {
                    0
                })
            } else if (one) {
                sticky = true
            }
            if (count > 1024) {
                return None
            }
        }
    }
    var number: Float64 = 0.0
    if (count <= 53) {
        number = Float64(prefix)
    } else {
        var rounded = prefix >> 1
        if ((prefix & 1) != 0 && (sticky || (rounded & 1) != 0)) {
            rounded++
        }
        number = Float64(rounded)
        for (_ in 0..count - 53) {
            number *= 2.0
        }
    }
    if (number.isInf()) {
        return None
    }
    return Some(if (negative) {
        -number
    } else {
        number
    })
}

internal func mermaidInputNumber(value: MermaidInputValue): Float64 {
    if (value.kind != 2) {
        throw IllegalArgumentException("YAML numeric value required")
    }
    if (let Some(number) <- value.numeric) {
        return number
    }
    if (let Some(number) <- mermaidInputTryNumber(value.text)) {
        return number
    }
    throw IllegalStateException("Typed YAML number has an invalid scalar spelling")
}

internal func mermaidInputTruthy(raw: MermaidInputValue): Bool {
    var value = raw;
    var count: Int64 = 0
    while (value.kind == 6) {
        if (count >= 256) {
            return false
        };
        if (let Some(target) <- value.target) {
            value = target
        } else {
            return false
        };
        count++
    }
    return match (value.kind) {
        case 0 => false;
        case 1 => !value.text.isEmpty()
        case 2 =>
            let n = mermaidInputNumber(value);
            n != 0.0 && !n.isNaN();
        case 3 => value.flag;
        case _ => true
    }
}

internal func mermaidInputIsIntegerScalar(raw: String): Bool {
    var start: Int64 = 0;
    if (!raw.isEmpty() && (raw[0] == b'+' || raw[0] == b'-')) {
        start = 1
    }
    if (start >= raw.size) {
        return false
    };
    let text = raw[start..]
    if (text.startsWith("0x") || text.startsWith("0o") || text.startsWith("0b")) {
        return mermaidInputTryNumber(raw).isSome()
    }
    for (byte in text.toArray()) {
        if (byte < b'0' || byte > b'9') {
            return false
        }
    }
    return mermaidInputTryNumber(raw).isSome()
}
