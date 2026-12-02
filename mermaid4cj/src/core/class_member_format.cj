package mermaid4cj.core

import std.collection.ArrayList

protected func classMemberTrimJs(text: String): String {
    let runes = text.toRuneArray();
    var start: Int64 = 0;
    var end = runes.size
    while (start < end && classMemberJsSpace(UInt32(runes[start]))) {
        start++
    }
    while (end > start && classMemberJsSpace(UInt32(runes[end - 1]))) {
        end--
    }
    return String(runes[start..end])
}

private func classTildeCount(text: String): Int64 {
    var n: Int64 = 0;
    for (rune in text.runes()) {
        if (rune == r'~') {
            n++
        }
    };
    return n
}

private func classGenericSet(text: String): String {
    let count = classTildeCount(text);
    if (count <= 1) {
        return text
    }
    let chars = text.toRuneArray();
    let start: Int64 = if (count % 2 != 0 && chars[0] == r'~') {
        1
    } else {
        0
    }
    var left = start;
    var right = chars.size - 1
    while (left < right) {
        while (left < right && chars[left] != r'~') {
            left++
        };
        while (right > left && chars[right] != r'~') {
            right--
        }
        if (left < right) {
            chars[left] = r'<'
            chars[right] = r'>'
            left++;
            right--
        }
    };
    return String(chars)
}
// Fixed common.ts parseGenericTypes, including its comma-adjacent one-tilde rule.
protected func classGenericTypes(text: String): String {
    let parts = ArrayList<String>();
    var current = ""
    for (rune in text.runes()) {
        if (rune == r',') {
            parts.add(current);
            parts.add(",");
            current = ""
        } else {
            current += rune.toString()
        }
    };
    parts.add(current)
    let output = ArrayList<String>();
    var i: Int64 = 0
    while (i < parts.size) {
        var part = parts[i]
        if (part == "," && i > 0 && i + 1 < parts.size && classTildeCount(parts[i - 1]) == 1 &&
            classTildeCount(parts[i + 1]) == 1) {
            part = parts[i - 1] + "," + parts[i + 1]
            i++;
            output.remove(at: output.size - 1)
        }
        output.add(classGenericSet(part));
        i++
    };
    var result = "";
    for (part in output) {
        result += part
    };
    return result
}

protected func classEscapeGenericText(text: String): String {
    var result = "";
    for (rune in text.runes()) {
        result += if (rune == r'<') {
            "&lt;"
        } else if (rune == r'>') {
            "&gt;"
        } else {
            rune.toString()
        }
    };
    return result
}

protected func classDbMarker(marker: String): String {
    return match (marker) {
        case "inheritance" => "extension";
        case "association" => "dependency";
        case "" => "none";
        case _ => marker
    }
}

private func classMemberJsSpace(code: UInt32): Bool {
    return (code >= 0x09 && code <= 0x0D) || code == 0x20 || code == 0xA0 || code == 0x1680 || (code >= 0x2000 &&
        code <= 0x200A) || code == 0x2028 || code == 0x2029 || code == 0x202F || code == 0x205F || code == 0x3000 ||
        code == 0xFEFF
}
