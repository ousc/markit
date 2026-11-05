package markit.plugins.i18n.inline

// Both parser entry points consume this same byte matcher. Delimiters are ASCII;
// other UTF-8 bytes remain untouched inside the returned original slices.
public class I18nInlineSyntax {
    public I18nInlineSyntax(public let languageId: String, public let bodyStart: Int64,
        public let bodyEnd: Int64, public let end: Int64) {}
}

public func matchI18nInline(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String,
    start: Int64): ?I18nInlineSyntax {
    if (read(start) != Some(b':')) { return None }
    var cursor = start + 1
    while (let Some(byte) <- read(cursor)) {
        if (byte == b'{') { break }
        if (byte == b'\n' || byte == b'\r' || byte == b':') { return None }
        cursor += 1
    }
    if (read(cursor) != Some(b'{')) { return None }
    let language = slice(start + 1, cursor); let bodyStart = cursor + 1
    cursor = bodyStart; var depth: Int64 = 1
    while (let Some(byte) <- read(cursor)) {
        if (byte == b'\n' || byte == b'\r') { return None }
        if ((byte == b'{' || byte == b'}') && !i18nBraceEscaped(read, cursor, start)) {
            if (byte == b'{') { depth += 1 } else { depth -= 1 }
            if (depth == 0) {
                if (read(cursor + 1) != Some(b':')) { return None }
                return Some(I18nInlineSyntax(language, bodyStart, cursor, cursor + 2))
            }
        }
        cursor += 1
    }
    return None
}

private func i18nBraceEscaped(read: (Int64) -> ?Byte, at: Int64, start: Int64): Bool {
    var cursor = at; var count: Int64 = 0
    while (cursor > start && read(cursor - 1) == Some(b'\\')) { cursor -= 1; count += 1 }
    return count % 2 == 1
}
