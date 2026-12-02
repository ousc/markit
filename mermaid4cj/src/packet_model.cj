package mermaid4cj

import mermaid4cj.core.*
import std.collection.ArrayList
import std.convert.*
import std.regex.Regex

internal class PacketField {
    PacketField(let start: Int64, let end: Int64, let label: String) {}
}

internal class PacketModel {
    PacketModel(var title: String) {}
    let fields = ArrayList<PacketField>()
    var accTitle: ?String = None
    var accDescription: ?String = None
}

private let packetWhitespace = Regex("[ \\t]+")
private func packetTrim(value: String): String {
    return packetWhitespace.replaceAll(value.trimAscii(), " ")
}

private class PacketReader {
    PacketReader(let source: String, let model: PacketModel) {}
    var pos: Int64 = 0
    var nextBit: Int64 = 0

    func spaces(): Unit {
        while (pos < source.size && (source[pos] == b' ' || source[pos] == b'\t' || source[pos] == b'\r')) { pos++ }
    }

    func has(token: String): Bool {
        if (pos + token.size > source.size) { return false }
        for (i in 0..token.size where source[pos+i] != token[i]) { return false }
        return true
    }

    func take(token: String): Bool {
        if (!has(token)) { return false }
        pos += token.size
        return true
    }

    func invalid(): Unit {
        throw IllegalArgumentException(chartParseMessage(source, pos, "", "", true))
    }

    func number(): Int64 {
        spaces()
        let start = pos
        while (pos < source.size && source[pos] >= b'0' && source[pos] <= b'9') { pos++ }
        if (pos == start || (pos - start > 1 && source[start] == b'0')) { invalid() }
        return Int64.tryParse(source[start..pos]) ?? throw IllegalArgumentException("Packet field exceeds the integer range.")
    }

    func quoted(): String {
        spaces()
        if (pos == source.size || (source[pos] != b'"' && source[pos] != b'\'')) { invalid() }
        let delimiter = source[pos]
        pos++
        var start = pos
        let out = StringBuilder()
        while (pos < source.size) {
            if (source[pos] == delimiter) {
                out.append(source[start..pos])
                pos++
                return out.toString()
            }
            if (source[pos] == b'\\') {
                out.append(source[start..pos])
                pos++
                if (pos == source.size) { break }
                let replacement = match (source[pos]) {
                    case b'n' => "\n"
                    case b'r' => "\r"
                    case b't' => "\t"
                    case b'b' => "\u{8}"
                    case b'f' => "\u{c}"
                    case b'v' => "\u{b}"
                    case b'0' => "\u{0}"
                    case _ => ""
                }
                if (!replacement.isEmpty()) {
                    out.append(replacement)
                    pos++
                }
                start = pos
                if (replacement.isEmpty() && pos < source.size) { pos++ }
            } else { pos++ }
        }
        invalid()
        return ""
    }

    func readField(): Unit {
        let relative = take("+")
        let value = number()
        spaces()
        let start = if (relative) { nextBit } else { value }
        var end = start
        if (relative) {
            if (value == 0) {
                throw IllegalArgumentException("Packet block ${start} is invalid. Cannot have a zero bit field.")
            }
            if (start > Int64.Max - value) { throw IllegalArgumentException("Packet field exceeds the integer range.") }
            end = start + value - 1
        } else if (take("-")) { end = number() }
        spaces()
        if (!take(":")) { invalid() }
        let label = mermaidDecodeEntities(quoted()).trimAscii()
        if (end < start) {
            throw IllegalArgumentException("Packet block ${start} - ${end} is invalid. End must be greater than start.")
        }
        if (start != nextBit) {
            throw IllegalArgumentException("Packet block ${start} - ${end} is not contiguous. It should start from ${nextBit}.")
        }
        if (end == Int64.Max) { throw IllegalArgumentException("Packet field exceeds the integer range.") }
        nextBit = end + 1
        model.fields.add(PacketField(start, end, label))
    }

    func restOfLine(): String {
        let end = source.indexOf("\n", pos) ?? source.size
        let line = source[pos..end]
        pos = end
        return packetTrim(line[..(line.indexOf("%%") ?? line.size)])
    }

    func parse(): PacketModel {
        var header = false
        while (pos < source.size) {
            spaces()
            if (pos >= source.size) { break }
            if (has("%%")) { restOfLine(); continue }
            if (take("\n")) { continue }
            if (!header) {
                if (!take("packet-beta") && !take("packet")) { invalid() }
                header = true
                continue
            }
            if (take("title")) {
                let value = restOfLine()
                if (!value.isEmpty()) { model.title = value }
                continue
            }
            if (take("accTitle")) {
                spaces()
                if (!take(":")) { invalid() }
                model.accTitle = restOfLine()
                continue
            }
            if (take("accDescr")) {
                spaces()
                if (take(":")) { model.accDescription = restOfLine(); continue }
                if (!take("{")) { invalid() }
                let end = source.indexOf("}", pos) ?? throw IllegalArgumentException("Expected closing brace")
                model.accDescription = source[pos..end].trimAscii()
                pos = end + 1
            } else { readField() }
            spaces()
            if (pos < source.size && !has("\n") && !has("%%")) { invalid() }
        }
        return model
    }
}

internal func parsePacket(context: MermaidSourceContext): PacketModel {
    return PacketReader(context.body, PacketModel(context.metadata.title ?? "")).parse()
}
