package mermaid4cj.core

import std.collection.{ArrayList, HashMap}
import std.deriving.*

@Derive[Equatable]
public enum MermaidLabelSyntax {
    Literal | Plain | Markdown
}

@Derive[Equatable]
public enum MermaidLabelRole {
    Node | Edge | Title | Member | Attribute | Key | Note | Axis
}

// Family grammar/DB chooses the role and explicit Markdown/plain distinction.
public class MermaidLabelProfile {
    public let backslashBreak: Bool
    public let syntax: MermaidLabelSyntax
    public let html: Bool
    internal var semanticOutput = false
    internal let markdownEscapes: Bool
    public MermaidLabelProfile(syntax: MermaidLabelSyntax, html!: Bool = true, backslashBreak!: ?Bool = None,
        markdownEscapes!: Bool = true) {
        this.syntax = syntax
        this.markdownEscapes = markdownEscapes
        this.html = html
        this.backslashBreak = backslashBreak.getOrDefault({=> syntax == MermaidLabelSyntax.Plain})
    }
    protected func withSemanticSpans(): MermaidLabelProfile {
        semanticOutput = true
        return this
    }
    public static func forKind(kind: DiagramKind, role!: MermaidLabelRole = MermaidLabelRole.Node,
        markdown!: ?Bool = None): MermaidLabelProfile {
        if ((match (kind) {
            case DiagramKind.Pie => true;
            case _ => false
        }) || role == MermaidLabelRole.Key) {
            return MermaidLabelProfile(MermaidLabelSyntax.Literal, html: false)
        }
        let rich = match (kind) {
            case DiagramKind.Mindmap | DiagramKind.State | DiagramKind.Er => true
            case DiagramKind.Class => role == MermaidLabelRole.Note || role == MermaidLabelRole.Edge
            case _ => false
        }
        let syntax = if (markdown.getOrDefault({=> rich})) {
            MermaidLabelSyntax.Markdown
        } else {
            MermaidLabelSyntax.Plain
        }
        let rowBreak = match (kind) {
            case DiagramKind.Flowchart | DiagramKind.Sequence => syntax == MermaidLabelSyntax.Plain;
            case DiagramKind.State => role == MermaidLabelRole.Edge;
            case _ => false
        }
        let memberLiteral = match (kind) {
            case DiagramKind.Class => role == MermaidLabelRole.Member;
            case _ => false
        }
        let profile = MermaidLabelProfile(syntax, html: !memberLiteral, backslashBreak: Some(rowBreak),
            markdownEscapes: match (kind) {
                case DiagramKind.Class => role != MermaidLabelRole.Note
                case _ => true
            })
        profile.semanticOutput = match (kind) {
            case DiagramKind.Mindmap => role == MermaidLabelRole.Node
            case _ => false
        }
        return profile
    }
}

public class MermaidLabelRun {
    public MermaidLabelRun(public let text: String, public let font: MermaidFontStyle,
        public let underline!: Bool = false, public let strike!: Bool = false, public let href!: ?String = None,
        public let color!: ?String = None) {}
}

public class MermaidParsedLabel {
    public MermaidParsedLabel(public let source: String, public let runs: Array<MermaidLabelRun>,
        public let diagnostics!: Array<String> = []) {}
    public func plainText(): String {
        let out = StringBuilder();
        for (run in runs) {
            out.append(run.text)
        };
        return out.toString()
    }
}

// These frame references live only for the same lex/style call. They are not
// stored in the parsed diagram or a second label AST. Selectors receive the
// actual flattened SVG leaf facets, never these source-markup ancestors.
protected class MermaidLabelStyleFrame {
    let key: Int64
    let tag: String
    let parent: ?MermaidLabelStyleFrame
    let rawStyle: String
    MermaidLabelStyleFrame(tag: String, parent: ?MermaidLabelStyleFrame, rawStyle: String, key!: Int64 = 0) {
        this.key = key
        this.tag = tag
        this.parent = parent
        this.rawStyle = rawStyle
    }
}

protected class MermaidLabelStyleFragment {
    let run: MermaidLabelRun
    let frame: MermaidLabelStyleFrame
    prop text: String {
        get() {
            return run.text
        }
    }
    MermaidLabelStyleFragment(run: MermaidLabelRun, frame: MermaidLabelStyleFrame) {
        this.run = run
        this.frame = frame
    }
}

private class MermaidInlineFrame {
    let sourceFrame: ?MermaidLabelStyleFrame
    let tag: String
    let font: MermaidFontStyle
    let underline: Bool
    let strike: Bool
    let href: ?String
    let color: ?String
    let variables: HashMap<String, String>
    MermaidInlineFrame(tag: String, font: MermaidFontStyle, underline: Bool, strike: Bool, href: ?String,
        color!: ?String = None, variables!: HashMap<String, String> = HashMap<String, String>(),
        sourceParent!: ?MermaidLabelStyleFrame = None, sourceStyle!: String = "", sourceKey!: Int64 = 0,
        captureSource!: Bool = false) {
        sourceFrame = if (captureSource || sourceParent.isSome()) {
            Some(MermaidLabelStyleFrame(tag, sourceParent, sourceStyle, key: sourceKey))
        } else {
            None
        }
        this.tag = tag
        this.font = font
        this.underline = underline
        this.strike = strike
        this.href = href
        this.color = color
        this.variables = variables
    }
}

protected func mermaidFontChange(font: MermaidFontStyle, weight!: ?Int64 = None, italic!: ?Bool = None,
    mono!: ?Bool = None, scale!: Float64 = 1.0, shift!: Float64 = 0.0): MermaidFontStyle {
    return MermaidFontStyle(family: if (mono.getOrDefault({=> false}) && !font.monospace) {
        "Courier New, monospace"
    } else {
        font.family
    }, size: font.size * scale, weight: weight.getOrDefault({=> font.weight}),
        italic: italic.getOrDefault({=> font.italic}), monospace: mono.getOrDefault({=> font.monospace}),
        lineHeight: font.lineHeight, letterSpacing: font.letterSpacing, baselineShift: font.baselineShift + shift)
}

public class MermaidLabelParser {
    public static func parse(source: String, profile: MermaidLabelProfile, font!: MermaidFontStyle = MermaidFontStyle()): MermaidParsedLabel {
        return parseCore(source, profile, font, None)
    }
    protected static func parseStyled(source: String, profile: MermaidLabelProfile, font: MermaidFontStyle,
        project: (String, Array<MermaidLabelStyleFragment>, Array<String>) -> MermaidParsedLabel): MermaidParsedLabel {
        return parseCore(source, profile, font, Some(project))
    }
    private static func parseCore(source: String, profile: MermaidLabelProfile, font: MermaidFontStyle,
        project: ?((String, Array<MermaidLabelStyleFragment>, Array<String>) -> MermaidParsedLabel)): MermaidParsedLabel {
        let record: ?ArrayList<MermaidLabelStyleFragment> = if (project.isSome()) {
            Some(ArrayList<MermaidLabelStyleFragment>())
        } else {
            None
        }
        mermaidValidateFont(font)
        if (profile.syntax == MermaidLabelSyntax.Literal) {
            if (let Some(resolve) <- project) {
                return resolve(source,
                    [MermaidLabelStyleFragment(MermaidLabelRun(source, font), MermaidLabelStyleFrame("", None, ""))], [])
            }
            return MermaidParsedLabel(source, [MermaidLabelRun(source, font)])
        }
        let frames = ArrayList<MermaidInlineFrame>()
        frames.add(MermaidInlineFrame("", font, false, false, None, captureSource: project.isSome()))
        let runs = ArrayList<MermaidLabelRun>()
        let diagnostics = ArrayList<String>()
        var at: Int64 = 0
        var start: Int64 = 0
        while (at < source.size) {
            let top = frames[frames.size - 1]
            // Missing math providers preserve the whole expression visibly, without
            // feeding TeX backslashes, emphasis or tags through the label lexer.
            if (top.tag != "`" && source[at] == b'$' && at + 1 < source.size && source[at + 1] == b'$') {
                if (let Some(end) <- source.indexOf("$$", at + 2)) {
                    emit(record, runs, source[start..at], top)
                    emit(record, runs, source[at..end + 2], top, decode: false)
                    diagnostics.add("Math provider unavailable; original TeX retained")
                    at = end + 2
                    start = at
                    continue
                }
            }
            if (profile.backslashBreak && top.tag != "`" && source[at] == b'\\' && at + 1 < source.size &&
                source[at + 1] == b'n') {
                emit(record, runs, source[start..at], top)
                emit(record, runs, "\n", top, decode: false)
                at += 2
                start = at
                continue
            }
            // Escaping consumes one ASCII punctuation, leaving UTF-8 slices intact.
            if (profile.syntax == MermaidLabelSyntax.Markdown && profile.markdownEscapes && top.tag != "`" && source[at] == b'\\' && at + 1 < source
                .size && markdownEscape(source[at + 1])) {
                emit(record, runs, source[start..at], top)
                emit(record, runs, source[at + 1..at + 2], top, decode: false)
                at += 2
                start = at
                continue
            }
            if (profile.syntax == MermaidLabelSyntax.Markdown && source[at] == b'`') {
                var count: Int64 = 1
                while (at + count < source.size && source[at + count] == b'`') {
                    count++
                }
                if (let Some(end) <- codeSpanEnd(source, at + count, count)) {
                    emit(record, runs, source[start..at], top)
                    emit(record, runs, source[at..end + count], top, decode: false)
                    diagnostics.add("Unsupported Markdown code span retained literally")
                    at = end + count
                    start = at
                    continue
                }
                at += count
                continue
            }
            if (source[at] == b'\r' || source[at] == b'\n') {
                emit(record, runs, source[start..at], top, decode: top.tag != "`")
                emit(record, runs, "\n", top, decode: false)
                if (source[at] == b'\r' && at + 1 < source.size && source[at + 1] == b'\n') {
                    at++
                }
                at++;
                start = at
                continue
            }
            if (profile.html && top.tag != "`" && source[at] == b'<') {
                if (let Some(close) <- mermaidHtmlTagEnd(source, at + 1)) {
                    let raw = source[at + 1..close]
                    let closing = raw.startsWith("/")
                    let body = if (closing) {
                        raw[1..]
                    } else {
                        raw
                    }
                    if (body.isEmpty() || !mermaidHtmlNameStart(body[0])) {
                        at++;
                        continue
                    }
                    var tagEnd: Int64 = 0
                    while (tagEnd < body.size && ((body[tagEnd] >= b'A' && body[tagEnd] <= b'Z') || (body[tagEnd] >= b'a' &&
                            body[tagEnd] <= b'z'))) {
                        tagEnd++
                    }
                    if (tagEnd < body.size && !mermaidHtmlSpace(body[tagEnd]) && body[tagEnd] != b'/') {
                        at++;
                        continue
                    }
                    let tag = body[..tagEnd].toAsciiLower()
                    let breakTag = tag == "br" || tag == "p" || tag == "div" || tag == "li" || tag == "ul" || tag == "ol"
                    let inlineTag = tag == "b" || tag == "strong" || tag == "i" || tag == "em" || tag == "cite" ||
                        tag == "dfn" || tag == "var" || tag == "code" || tag == "kbd" || tag == "samp" || tag == "tt" ||
                        tag == "sub" || tag == "sup" || tag == "u" || tag == "ins" || tag == "s" || tag == "del" ||
                        tag == "a" || tag == "span"
                    if (breakTag || inlineTag) {
                        emit(record, runs, source[start..at], top)
                        if (breakTag) {
                            if (tag == "br" || (!runs.isEmpty() && !runs[runs.size - 1].text.endsWith("\n"))) {
                                emit(record, runs, "\n", top, decode: false)
                            }
                        } else if (closing) {
                            if (frames.size > 1 && frames[frames.size - 1].tag == tag) {
                                frames.remove(at: frames.size - 1)
                            } else {
                                diagnostics.add("Unmatched closing label tag: " + tag)
                            }
                        } else {
                            var next = top.font
                            if (tag == "b" || tag == "strong") {
                                next = mermaidFontChange(next, weight: Some(700))
                            }
                            if (tag == "i" || tag == "em" || tag == "cite" || tag == "dfn" || tag == "var") {
                                next = mermaidFontChange(next, italic: Some(true))
                            }
                            if (tag == "code" || tag == "kbd" || tag == "samp" || tag == "tt") {
                                next = mermaidFontChange(next, mono: Some(true))
                            }
                            if (tag == "sub") {
                                next = mermaidFontChange(next, scale: 0.75, shift: next.size * 0.2)
                            }
                            if (tag == "sup") {
                                next = mermaidFontChange(next, scale: 0.75, shift: -next.size * 0.35)
                            }
                            let rawStyle = mermaidLabelAttribute(body, "style").getOrDefault({=> ""})
                            let declarations: Array<MermaidCssDeclaration> = if (project.isNone()) {
                                mermaidInlineDeclarationsFromCss(rawStyle)
                            } else {
                                []
                            }
                            let variables = if (project.isNone()) {
                                mermaidInlineVariables(declarations, top.variables)
                            } else {
                                top.variables
                            }
                            if (project.isNone()) {
                                next = mermaidInlineFontStyle(declarations, next, top.font, variables, diagnostics)
                            }
                            let color = if (project.isNone()) {
                                mermaidInlinePaint(declarations, top.color, diagnostics)
                            } else {
                                top.color
                            }
                            let decoration = mermaidInlineDecoration(declarations)
                            let href = if (tag == "a") {
                                safeHref(body, diagnostics)
                            } else {
                                top.href
                            }
                            frames.add(
                                MermaidInlineFrame(tag, next,
                                    top.underline || tag == "u" || tag == "ins" || decoration.contains("underline"),
                                    top.strike || tag == "s" || tag == "del" || decoration.contains("line-through"),
                                    href, color: color, variables: variables, sourceParent: top.sourceFrame,
                                    sourceStyle: rawStyle, sourceKey: at + 1))
                        }
                        at = close + 1
                        start = at
                        continue
                    }
                    diagnostics.add("Literal unsupported label tag: " + tag)
                }
            }
            if (profile.syntax == MermaidLabelSyntax.Markdown) {
                var token = if (source[at] == b'*') {
                    if (at + 2 < source.size && source[at + 1] == b'*' && source[at + 2] == b'*') {
                        "***"
                    } else if (at + 1 < source.size && source[at + 1] == b'*') {
                        "**"
                    } else {
                        "*"
                    }
                } else if (source[at] == b'_') {
                    if (at + 2 < source.size && source[at + 1] == b'_' && source[at + 2] == b'_') {
                        "___"
                    } else if (at + 1 < source.size && source[at + 1] == b'_') {
                        "__"
                    } else {
                        "_"
                    }
                } else {
                    ""
                }
                let inCode = top.tag == "`"
                if (!token.isEmpty() && (top.tag == "*" || top.tag == "**" || top.tag == "***" || top.tag == "_" ||
                    top.tag == "__" || top.tag == "___") && source[at..].startsWith(top.tag)) {
                    token = top.tag
                }
                if (!token.isEmpty()) {
                    let closing = top.tag == token
                    let flanking = mermaidMarkdownFlanking(source, at, token)
                    let canOpen = flanking[0];
                    let canClose = flanking[1]
                    if ((closing && (inCode || canClose)) || (!closing && canOpen && closingMarker(source,
                        at + token.size, token))) {
                        emit(record, runs, source[start..at], top, decode: !inCode)
                        if (closing) {
                            frames.remove(at: frames.size - 1)
                        } else {
                            let next = if (token == "***" || token == "___") {
                                mermaidFontChange(top.font, weight: Some(700), italic: Some(true))
                            } else if (token == "**" || token == "__") {
                                mermaidFontChange(top.font, weight: Some(700))
                            } else if (token == "`") {
                                mermaidFontChange(top.font, mono: Some(true))
                            } else {
                                mermaidFontChange(top.font, italic: Some(true))
                            }
                            frames.add(
                                MermaidInlineFrame(token, next, top.underline, top.strike, top.href, color: top.color,
                                    variables: top.variables, sourceParent: top.sourceFrame, sourceKey: at + 1))
                        }
                        at += token.size
                        start = at
                        continue
                    }
                }
            }
            at++
        }
        emit(record, runs, source[start..], frames[frames.size - 1], decode: frames[frames.size - 1].tag != "`")
        if (frames.size > 1) {
            diagnostics.add("Unclosed label markup retained through end of label")
        }
        if (let Some(resolve) <- project) {
            return resolve(source, record.getOrThrow().toArray(), diagnostics.toArray())
        }
        return MermaidParsedLabel(source, runs.toArray(), diagnostics: diagnostics.toArray())
    }
    private static func markdownSpace(ch: Byte): Bool {
        return ch == b' ' || ch == b'\t' || ch == b'\n' || ch == b'\r'
    }
    private static func codeSpanEnd(source: String, from: Int64, count: Int64): ?Int64 {
        var at = from
        while (at < source.size) {
            if (source[at] != b'`') {
                at++;
                continue
            }
            var length: Int64 = 1
            while (at + length < source.size && source[at + length] == b'`') {
                length++
            }
            if (length == count) {
                return Some(at)
            }
            at += length
        }
        return None
    }
    private static func closingMarker(source: String, from: Int64, marker: String): Bool {
        var scan = from
        while (scan < source.size) {
            if (source[scan] == b'\\') {
                scan += 2
                continue
            }
            if (source[scan] == b'`') {
                var count: Int64 = 1
                while (scan + count < source.size && source[scan + count] == b'`') {
                    count++
                }
                if (let Some(end) <- codeSpanEnd(source, scan + count, count)) {
                    scan = end + count
                    continue
                }
                scan += count
                continue
            }
            if (source[scan] == b'<') {
                if (let Some(end) <- mermaidHtmlTagEnd(source, scan + 1)) {
                    scan = end + 1
                    continue
                }
            }
            if (source[scan] == b'$' && scan + 1 < source.size && source[scan + 1] == b'$') {
                if (let Some(end) <- source.indexOf("$$", scan + 2)) {
                    scan = end + 2
                    continue
                }
            }
            if (source[scan] == marker[0] && source[scan..].startsWith(marker) && mermaidMarkdownFlanking(source, scan,
                marker)[1]) {
                return true
            }
            scan++
        }
        return false
    }
    private static func markdownEscape(ch: Byte): Bool {
        return (ch >= 33 && ch <= 47) || (ch >= 58 && ch <= 64) || (ch >= 91 && ch <= 96) || (ch >= 123 && ch <= 126)
    }
    private static func asciiWord(ch: Byte): Bool {
        return (ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z') || (ch >= b'0' && ch <= b'9')
    }
    private static func emit(record: ?ArrayList<MermaidLabelStyleFragment>, runs: ArrayList<MermaidLabelRun>,
        text: String, frame: MermaidInlineFrame, decode!: Bool = true): Unit {
        if (text.isEmpty()) {
            return
        }
        let plain = if (decode) {
            mermaidDecodeEntities(text)
        } else {
            text
        }
        let run = MermaidLabelRun(plain, frame.font, underline: frame.underline, strike: frame.strike, href: frame.href,
            color: frame.color)
        runs.add(run)
        if (let Some(output) <- record) {
            output.add(MermaidLabelStyleFragment(run, frame.sourceFrame.getOrThrow()))
        }
    }
    private static func safeHref(body: String, diagnostics: ArrayList<String>): ?String {
        if (let Some(raw) <- mermaidLabelAttribute(body, "href")) {
            if (let Some(value) <- mermaidSafeHref(raw)) {
                return Some(value)
            }
            diagnostics.add("Unsafe label link omitted")
        }
        return None
    }
}
