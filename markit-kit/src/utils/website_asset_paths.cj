package markit_kit.utils

// Source paths are relative to the language input directory; output paths are
// relative to its published language directory. The prefix identifies the input
// subtree copied under the shared public directory, not an output route.
public class WebsiteAssetPaths {
    private static func space(ch: Byte): Bool {
        return ch == b' ' || ch == b'\t' || ch == b'\n' || ch == b'\r' || ch == 12
    }
    private static func name(ch: Byte): Bool {
        return (ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z') || (ch >= b'0' && ch <= b'9') || ch == b'-' ||
            ch == b':'
    }
    private static func pathUrl(path: String): String {
        let out = StringBuilder()
        let digits = "0123456789ABCDEF"
        for (ch in path.replace("\\", "/").toArray()) {
            if ((ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z') || (ch >= b'0' && ch <= b'9') || ch == b'/' ||
                ch == b'-' || ch == b'_' || ch == b'.' || ch == b'~') {
                out.append(String.fromUtf8([ch]))
            } else {
                out.append("%" + digits[Int64(ch) / 16..Int64(ch) / 16 + 1] + digits[Int64(ch) % 16..Int64(ch) % 16 + 1])
            }
        }
        return out.toString()
    }
    private static func urlParts(url: String): (String, String) {
        var at: Int64 = 0
        while (at < url.size) {
            // HtmlEscaper's apostrophe reference contains a # that is not a URL fragment.
            if (url[at] == b'&' && url[at..].startsWith("&#39;")) {
                at += 5
                continue
            }
            if (url[at] == b'?' || url[at] == b'#') {
                return (url[..at], url[at..])
            }
            at++
        }
        return (url, "")
    }
    private static func page(path: String): String {
        var value = path.replace("\\", "/")
        while (value.startsWith("./")) {
            value = value[2..]
        }
        return if (value.isEmpty()) {
            "index.html"
        } else {
            value
        }
    }
    public static func imageReference(url: String, sourcePage: String, outputPage: String, publicSourcePrefix: String): String {
        if (!PathUtils.isRelativeLocalPath(url)) {
            return url
        }
        var prefix = publicSourcePrefix.replace("\\", "/")
        while (prefix.startsWith("./")) {
            prefix = prefix[2..]
        }
        while (prefix.endsWith("/")) {
            prefix = prefix[..prefix.size - 1]
        }
        if (!prefix.isEmpty() && (!PathUtils.isRelativeLocalPath(prefix) || prefix.split("/").contains(".."))) {
            throw IllegalArgumentException("Public source prefix must stay within the project")
        }
        let origin = if (prefix.isEmpty()) {
            page(sourcePage)
        } else {
            prefix + "/" + page(sourcePage)
        }
        let (path, suffix) = urlParts(url)
        let resolved = PathUtils.resolveRelativeDocumentPath(pathUrl(origin), path)
        if (resolved == ".." || resolved.startsWith("../") || resolved.startsWith("/")) {
            return url
        }
        let publicRoot = if (outputPage.isEmpty()) {
            "public/"
        } else {
            "../public/"
        }
        return PathUtils.calculateRelativePath(pathUrl(page(outputPage)), publicRoot + resolved) + suffix
    }
    public static func linkReference(url: String, sourcePage: String, outputPage: String): String {
        if (!PathUtils.isRelativeLocalPath(url) || page(sourcePage) == page(outputPage)) {
            return url
        }
        let (path, suffix) = urlParts(url)
        return PathUtils.rebaseRelativeDocumentPath(path, pathUrl(page(sourcePage)), pathUrl(page(outputPage))) + suffix
    }
    // Project only real tag attributes in already-generated HTML. This does not
    // parse Markdown or construct another document/semantic tree.
    public static func rewrite(html: String, sourcePage: String, outputPage: String, publicSourcePrefix: String): String {
        let out = StringBuilder()
        let lower = html.toAsciiLower()
        var first: Int64 = 0
        var at: Int64 = 0
        while (at < html.size) {
            if (html[at] != b'<') {
                at++;
                continue
            }
            if (html[at..].startsWith("<!--")) {
                at = html.indexOf("-->", at + 4).getOrDefault({=> html.size - 3}) + 3
                continue
            }
            var stop = at + 1
            var quoteByte: Byte = 0
            while (stop < html.size) {
                let ch = html[stop]
                if (quoteByte != 0) {
                    if (ch == quoteByte) {
                        quoteByte = 0
                    }
                } else if (ch == b'\'' || ch == b'"') {
                    quoteByte = ch
                } else if (ch == b'>') {
                    break
                }
                stop++
            }
            if (stop >= html.size) {
                break
            }
            var tagEnd = at + 1
            while (tagEnd < stop && name(html[tagEnd])) {
                tagEnd++
            }
            let tag = lower[at + 1..tagEnd]
            if (tag == "script" || tag == "style" || tag == "textarea" || tag == "title") {
                var closing = stop + 1
                while (closing < html.size) {
                    if (let Some(found) <- lower.indexOf("</" + tag, closing)) {
                        let after = found + tag.size + 2
                        if (after >= html.size || space(html[after]) || html[after] == b'>' || html[after] == b'/') {
                            closing = found
                            break
                        }
                        closing = after
                    } else {
                        closing = html.size
                    }
                }
                at = closing
                continue
            }
            if ((tag != "img" && tag != "a") || (tagEnd < stop && !space(html[tagEnd]) && html[tagEnd] != b'/')) {
                at = stop + 1
                continue
            }
            var scan = tagEnd
            while (scan < stop) {
                while (scan < stop && (space(html[scan]) || html[scan] == b'/')) {
                    scan++
                }
                let keyStart = scan
                while (scan < stop && !space(html[scan]) && html[scan] != b'=' && html[scan] != b'/' && html[scan] !=
                        b'>') {
                    scan++
                }
                let key = lower[keyStart..scan]
                while (scan < stop && space(html[scan])) {
                    scan++
                }
                if (scan >= stop || html[scan] != b'=') {
                    if (scan == keyStart) {
                        scan++
                    };
                    continue
                }
                scan++
                while (scan < stop && space(html[scan])) {
                    scan++
                }
                if (scan >= stop) {
                    break
                }
                let delimiter: Byte = if (html[scan] == b'\'' || html[scan] == b'"') {
                    html[scan]
                } else {
                    0
                }
                if (delimiter != 0) {
                    scan++
                }
                let valueStart = scan
                while (scan < stop && (if (delimiter != 0) {
                        html[scan] != delimiter
                    } else {
                        !space(html[scan])
                    })) {
                    scan++
                }
                let value = html[valueStart..scan]
                let replacement = if (tag == "img" && key == "src") {
                    imageReference(value, sourcePage, outputPage, publicSourcePrefix)
                } else if (tag == "a" && key == "href") {
                    linkReference(value, sourcePage, outputPage)
                } else {
                    value
                }
                if (replacement != value) {
                    out.append(html[first..valueStart]);
                    out.append(replacement);
                    first = scan
                }
                if (delimiter != 0 && scan < stop) {
                    scan++
                }
            }
            at = stop + 1
        }
        out.append(html[first..])
        return out.toString()
    }
}
