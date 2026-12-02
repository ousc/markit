package mermaid4cj.core

// Raw HTML lexical boundaries only: no entity or Mermaid-wire decoding.
protected func mermaidHtmlNameStart(ch: Byte): Bool {
    return (ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z')
}

protected func mermaidHtmlNameChar(ch: Byte): Bool {
    return mermaidHtmlNameStart(ch) || (ch >= b'0' && ch <= b'9') || ch == b'-' || ch == b':'
}

protected func mermaidHtmlSpace(ch: Byte): Bool {
    return ch == b' ' || ch == b'\t' || ch == b'\r' || ch == b'\n' || ch == 12
}

protected func mermaidHtmlTagEnd(source: String, from: Int64): ?Int64 {
    var quoteByte: Byte = 0
    for (at in from..source.size) {
        let ch = source[at]
        if (quoteByte != 0) {
            if (ch == quoteByte) {
                quoteByte = 0
            };
            continue
        }
        if (ch == b'\'' || ch == b'"') {
            quoteByte = ch
        } else if (ch == b'>') {
            return Some(at)
        }
    }
    return None
}
