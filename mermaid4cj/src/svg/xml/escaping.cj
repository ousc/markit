package mermaid4cj.svg.xml

protected func appendEscapedXml(out: StringBuilder, value: String, attribute: Bool,
    preserveWhitespace!: Bool = false, escapeApostrophe!: Bool = true, escapeQuotes!: Bool = false,
    dropInvalid!: Bool = false): Unit {
    for (r in value.runes()) {
        let code = UInt32(r)
        if ((code < 32 && code != 9 && code != 10 && code != 13) || code == 0xFFFE || code == 0xFFFF) {
            if (!dropInvalid) { out.append("\u{FFFD}") }
        } else if (dropInvalid && code == 127) {
            continue
        } else if (r == r'&') {
            out.append("&amp;")
        } else if (r == r'<') {
            out.append("&lt;")
        } else if (r == r'>') {
            out.append("&gt;")
        } else if ((attribute || escapeQuotes) && r == r'"') {
            out.append("&quot;")
        } else if (attribute && escapeApostrophe && r == r'\'') {
            out.append("&#39;")
        } else if (preserveWhitespace && r == r'\r') {
            out.append("&#13;")
        } else if (preserveWhitespace && attribute && r == r'\n') {
            out.append("&#10;")
        } else if (preserveWhitespace && attribute && r == r'\t') {
            out.append("&#9;")
        } else {
            out.append(r)
        }
    }
}
