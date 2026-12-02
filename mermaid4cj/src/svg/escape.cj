package mermaid4cj.svg

import mermaid4cj.svg.xml.appendEscapedXml

internal func svgRootLink(href: String): String {
    let lower = href.toAsciiLower()
    let start = if (lower.startsWith("https://")) { 8 } else if (lower.startsWith("http://")) { 7 } else { 0 }
    if (start > 0 && href.size > start) {
        let authority = href[start..]
        if (!authority.contains("/") && !authority.contains("\\") && !authority.contains("?") && !authority.contains("#")) {
            return href + "/"
        }
    }
    return href
}

public class SvgEscaper {
    public static func appendText(out: StringBuilder, text: String): Unit {
        appendEscapedXml(out, text, false)
    }
    public static func appendTextRange(out: StringBuilder, source: String, start: Int64, end: Int64): Unit {
        appendEscapedXml(out, source[start..end], false)
    }
    public static func appendAttribute(out: StringBuilder, text: String): Unit {
        appendEscapedXml(out, text, true)
    }
    public static func text(text: String): String {
        let out = StringBuilder(max(1, text.size));
        appendText(out, text);
        return out.toString()
    }
    public static func attribute(text: String): String {
        let out = StringBuilder(max(1, text.size));
        appendAttribute(out, text);
        return out.toString()
    }
}
