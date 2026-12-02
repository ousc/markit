package markit_kit.utils

import markit.utils.TypstEscaper

// Rebase literal image paths produced by the existing Typst renderer. Markdown
// has already been parsed; quoted prose and comments are not path inputs.
public class TypstAssetPaths {
    public static func rebaseImages(content: String, sourcePage: String, mergedPage: String): String {
        let out = StringBuilder()
        var copied: Int64 = 0
        var at: Int64 = 0
        while (at < content.size) {
            if (content[at] == b'/' && at + 1 < content.size && content[at + 1] == b'/') {
                while (at < content.size && content[at] != b'\n') {
                    at++
                }
                continue
            }
            if (content[at] == b'/' && at + 1 < content.size && content[at + 1] == b'*') {
                at += 2
                var depth: Int64 = 1
                while (at < content.size && depth > 0) {
                    if (at + 1 < content.size && content[at] == b'/' && content[at + 1] == b'*') {
                        depth++;
                        at += 2
                    } else if (at + 1 < content.size && content[at] == b'*' && content[at + 1] == b'/') {
                        depth--;
                        at += 2
                    } else {
                        at++
                    }
                }
                continue
            }
            if (content[at] != b'"') {
                at++;
                continue
            }
            let start = at
            at++
            var escaped = false
            while (at < content.size) {
                if (escaped) {
                    escaped = false
                } else if (content[at] == b'\\') {
                    escaped = true
                } else if (content[at] == b'"') {
                    break
                }
                at++
            }
            if (at == content.size) {
                break
            }
            if (imageArgument(content, start)) {
                if (let Some(path) <- decodePath(content[start + 1..at])) {
                    if (PathUtils.isRelativeLocalPath(path)) {
                        let target = PathUtils.rebaseRelativeDocumentPath(path, sourcePage, mergedPage)
                        out.append(content[copied..start + 1])
                        out.append(TypstEscaper.escapeString(target))
                        copied = at
                    }
                }
            }
            at++
        }
        out.append(content[copied..])
        return out.toString()
    }
    private static func space(ch: UInt8): Bool {
        return ch == b' ' || ch == b'\t' || ch == b'\r' || ch == b'\n'
    }
    private static func name(ch: UInt8): Bool {
        return (ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z') || (ch >= b'0' && ch <= b'9') || ch == b'_' ||
            ch == b'-'
    }
    private static func imageArgument(content: String, quoteAt: Int64): Bool {
        var at = quoteAt - 1
        while (at >= 0 && space(content[at])) {
            at--
        }
        if (at < 0 || content[at] != b'(') {
            return false
        }
        at--
        while (at >= 0 && space(content[at])) {
            at--
        }
        let end = at + 1
        while (at >= 0 && name(content[at])) {
            at--
        }
        let functionName = content[at + 1..end]
        if (functionName != "image" && functionName != "markit-mermaid-image") {
            return false
        }
        while (at >= 0 && space(content[at])) {
            at--
        }
        if (at >= 0 && content[at] == b'#') {
            return functionName == "image" && unescapedHash(content, at)
        }
        // Generated figure calls take either a regular or a Mermaid image.
        // Ordinary prose image("...") and arbitrary nested functions are not calls here.
        if (at < 0 || content[at] != b'(') {
            return false
        }
        at--
        while (at >= 0 && space(content[at])) {
            at--
        }
        let figureEnd = at + 1
        while (at >= 0 && name(content[at])) {
            at--
        }
        if (content[at + 1..figureEnd] != "figure") {
            return false
        }
        while (at >= 0 && space(content[at])) {
            at--
        }
        return at >= 0 && content[at] == b'#' && unescapedHash(content, at)
    }
    private static func unescapedHash(content: String, at: Int64): Bool {
        var before = at - 1;
        var slashes: Int64 = 0
        while (before >= 0 && content[before] == b'\\') {
            slashes++;
            before--
        }
        return slashes % 2 == 0
    }
    private static func decodePath(text: String): ?String {
        let out = StringBuilder()
        var copied: Int64 = 0
        var at: Int64 = 0
        while (at < text.size) {
            if (text[at] != b'\\') {
                at++;
                continue
            }
            out.append(text[copied..at])
            if (at + 1 >= text.size) {
                return None
            }
            match (text[at + 1]) {
                case b'\\' => out.append("\\")
                case b'"' => out.append("\"")
                case b'n' => out.append("\n")
                case b'r' => out.append("\r")
                case b't' => out.append("\t")
                case _ => return None
            }
            at += 2
            copied = at
        }
        out.append(text[copied..])
        return Some(out.toString())
    }
}
