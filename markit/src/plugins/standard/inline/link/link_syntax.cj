package markit.plugins.standard.inline.link

import markit.plugins.standard.editing.standardInlineEscaped

public class StandardInlineLinkSyntax {
    public StandardInlineLinkSyntax(public let end: Int64, public let bodyStart: Int64, public let bodyEnd: Int64,
        public let url: String, public let title: String) {}
}
// Shared by the original Link/Image paths and their incremental attempts. The
// existing nested-label, quoted-title and first unquoted ')' rules are retained.
public func matchStandardInlineLink(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String,
    start: Int64, image: Bool): ?StandardInlineLinkSyntax {
    let opener = start + if (image) { 1 } else { 0 }
    if (image && read(start) != Some(b'!')) { return None }
    if (read(opener) != Some(b'[')) { return None }
    let bodyStart = opener + 1
    var cursor = bodyStart; var depth: Int64 = 0; var bodyEnd: Int64 = -1
    while (let Some(byte) <- read(cursor)) {
        if ((byte == b'[' || byte == b']') && !standardInlineEscaped(read, cursor, boundary: start)) {
            if (byte == b'[') { depth += 1 }
            else if (depth == 0) { bodyEnd = cursor; break }
            else { depth -= 1 }
        }
        cursor += 1
    }
    if (bodyEnd < 0 || read(bodyEnd + 1) != Some(b'(')) { return None }
    let destination = bodyEnd + 2
    cursor = destination
    var inQuotes = false; var quoteByte = b'"'; var titleStart: Int64 = -1; var titleEnd: Int64 = -1
    while (let Some(byte) <- read(cursor)) {
        if (standardInlineEscaped(read, cursor, boundary: start)) { cursor += 1; continue }
        if (!inQuotes && (byte == b'"' || byte == b'\'')) {
            inQuotes = true; quoteByte = byte; titleStart = cursor + 1; cursor += 1; continue
        }
        if (inQuotes && byte == quoteByte) { inQuotes = false; titleEnd = cursor; cursor += 1; continue }
        if (!inQuotes && byte == b')') {
            var url = slice(destination, cursor).trimAscii(); var title = ""
            if (titleStart >= 0 && titleEnd >= titleStart) {
                url = slice(destination, titleStart - 1).trimAscii(); title = slice(titleStart, titleEnd)
            }
            return Some(StandardInlineLinkSyntax(cursor + 1, bodyStart, bodyEnd, url, title))
        }
        cursor += 1
    }
    return None
}
