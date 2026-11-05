package markit.plugins.standard.inline.bold

import markit.core.inline.InlineUtils
import markit.plugins.standard.editing.standardInlineEscaped

public class StandardEmphasisSyntax {
    public StandardEmphasisSyntax(public let end: Int64, public let bodyStart: Int64, public let bodyEnd: Int64) {}
}
// The two real Standard emphasis grammars share only their identical delimiter
// scan. Width retains their existing opening/closing competition and semantics.
public func matchStandardEmphasis(read: (Int64) -> ?Byte, start: Int64, width: Int64): ?StandardEmphasisSyntax {
    let opening = read(start)
    if (opening.isNone()) { return None }; let marker = opening.getOrThrow()
    if (marker != b'*' && marker != b'_') { return None }
    if (width == 2) { if (read(start + 1) != Some(marker)) { return None } }
    else if (read(start + 1) == Some(marker)) { return None }
    let first = read(start + width)
    if (first.isNone() || InlineUtils.isWhitespace(first.getOrThrow())) { return None }
    var cursor = start + width
    while (let Some(byte) <- read(cursor)) {
        if (byte == marker && !standardInlineEscaped(read, cursor, boundary: start) &&
            (width == 1 || read(cursor + 1) == Some(marker)) &&
            !InlineUtils.isWhitespace(read(cursor - 1).getOrThrow())) {
            let after = read(cursor + width)
            if (!(marker == b'_' && after.isSome() && InlineUtils.isAsciiAlphaNumeric(after.getOrThrow()))) {
                if (cursor > start + width) { return Some(StandardEmphasisSyntax(cursor + width, start + width, cursor)) }
                return None
            }
        }
        cursor += 1
    }
    return None
}
