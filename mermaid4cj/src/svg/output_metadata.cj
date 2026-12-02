package mermaid4cj.svg

import std.collection.{HashMap, HashSet}
import std.regex.Regex
import mermaid4cj.core.{MermaidRenderOptions, MermaidStyleElement, mermaidMetadataPlainText, mermaidMetadataLiteralText,
    mermaidJsNumberString, mermaidOutputMetadataPlan, mermaidOutputMetadataId, MermaidFontStyle, ThemePaints,
    mermaidCssColorText, mermaidResolvedFontFamily}
import mermaid4cj.core.{DiagramKind, MermaidThemeValue, mermaidThemePaints, mermaidThemeRoot}
import mermaid4cj.core.mermaidDecodeEntities
import mermaid4cj.svg.xml.XmlWriter

private let familyDescriptionIndent = Regex("\\n\\s+")

private func metadataTitle(options: MermaidRenderOptions): ?String {
    return mermaidOutputMetadataPlan(options)[0]
}

private func metadataDescription(options: MermaidRenderOptions): ?String {
    return mermaidOutputMetadataPlan(options)[1]
}

private func metadataField(value: ?String): String {
    return value.map({text => "some:${text.size}:" + text}).getOrDefault({=> "none"})
}

protected func mermaidSvgMetadataIdentity(options: MermaidRenderOptions): String {
    return metadataField(metadataTitle(options)) + metadataField(metadataDescription(options))
}

private func metadataId(prefix: String): String {
    return mermaidOutputMetadataId(prefix)
}

private func metadataSpace(ch: UInt8): Bool {
    return ch == b' ' || ch == b'\t' || ch == b'\r' || ch == b'\n'
}

private func metadataTagEnd(svg: String, start: Int64): ?Int64 {
    var quoteByte: UInt8 = 0
    for (at in start..svg.size) {
        let ch = svg[at]
        if (quoteByte != 0) {
            if (ch == quoteByte) {
                quoteByte = 0
            }
        } else if (ch == b'"' || ch == b'\'') {
            quoteByte = ch
        } else if (ch == b'>') {
            return Some(at)
        }
    }
    return None
}

private func metadataTagName(svg: String, start: Int64, end: Int64): String {
    var at = start + 1
    if (at < end && svg[at] == b'/') {
        at++
    }
    let first = at
    while (at < end && !metadataSpace(svg[at]) && svg[at] != b'/') {
        at++
    }
    return svg[first..at]
}
// Only attributes on the opening SVG tag are rewritten. All path/style/shape
// facts and node-level tooltip titles remain byte-for-byte untouched.
private func metadataRoot(opening: String): String {
    let out = StringBuilder()
    var copied: Int64 = 0
    var at: Int64 = 4
    while (at < opening.size - 1) {
        let whitespace = at
        while (at < opening.size - 1 && metadataSpace(opening[at])) {
            at++
        }
        let start = at
        while (at < opening.size - 1 && !metadataSpace(opening[at]) && opening[at] != b'=' && opening[at] != b'/') {
            at++
        }
        let name = opening[start..at].toAsciiLower()
        while (at < opening.size - 1 && metadataSpace(opening[at])) {
            at++
        }
        if (at < opening.size - 1 && opening[at] == b'=') {
            at++
            while (at < opening.size - 1 && metadataSpace(opening[at])) {
                at++
            }
            if (at < opening.size - 1 && (opening[at] == b'"' || opening[at] == b'\'')) {
                let quoteByte = opening[at];
                at++
                while (at < opening.size - 1 && opening[at] != quoteByte) {
                    at++
                }
                if (at < opening.size - 1) {
                    at++
                }
            } else {
                while (at < opening.size - 1 && !metadataSpace(opening[at])) {
                    at++
                }
            }
        }
        if (name == "aria-labelledby" || name == "aria-describedby") {
            out.append(opening[copied..whitespace]);
            copied = at
        }
        if (at == whitespace) {
            at++
        }
    }
    out.append(opening[copied..opening.size - 1])
    return out.toString()
}

private func metadataAppendText(out: StringBuilder, text: String): Unit {
    var copied: Int64 = 0
    while (let Some(at) <- text.indexOf(b'\r', copied)) {
        SvgEscaper.appendText(out, text[copied..at]);
        out.append("&#13;");
        copied = at + 1
    }
    SvgEscaper.appendText(out, text[copied..])
}

private func metadataPlan(options: MermaidRenderOptions, fallbackTitle: ?String): (?String, ?String) {
    return mermaidOutputMetadataPlan(options, fallbackTitle: fallbackTitle)
}

// the renderer declares SVG sizing before its paint and font declarations.
internal func svgFitFirstStyle(style: String, sizing: String): String {
    return if (sizing.isEmpty()) { style } else { sizing + ";" + style }
}

internal class SvgDocumentTheme {
    SvgDocumentTheme(let paints: ThemePaints, let font: MermaidFontStyle, let responsive: Bool) {}
}

// The HTML envelope declares only aliases its children actually use. The
// body writer observes values as it writes them, so no XML rescan is needed.
internal class SvgDocument {
    let body: XmlWriter
    private let usedAliases: HashSet<String>
    private let output: StringBuilder
    private let options: MermaidRenderOptions
    private let classes: String
    private let viewBox: String
    private let width: String
    private let height: String
    private let diagram: ?String
    private let theme: ?SvgDocumentTheme
    private let scopeId: Bool

    prop usesAlignedTheme: Bool {
        get() {
            return theme.isSome()
        }
    }

    SvgDocument(
        output: StringBuilder,
        options: MermaidRenderOptions,
        classes: String,
        viewBox: String,
        width: String,
        height: String,
        style: String,
        diagram!: ?String = None,
        fallbackTitle!: ?String = None,
        alignedTheme!: ?SvgDocumentTheme = None,
        scopeId!: Bool = false
    ) {
        this.output = output
        this.options = options
        this.classes = classes
        this.viewBox = viewBox
        this.width = width
        this.height = height
        this.diagram = diagram
        this.scopeId = scopeId
        let aliases = HashSet<String>()
        usedAliases = aliases
        theme = if (let Some(candidate) <- alignedTheme && candidate.responsive && candidate.font.weight == 400 &&
            !candidate.font.italic && candidate.font.letterSpacing == 0.0) { alignedTheme } else { None<SvgDocumentTheme> }
        body = if (theme.isSome()) {
            newFragment(output, aliases, diagram==Some("swimlane"))
        } else {
            appendSvgDocumentStart(output, options, classes, viewBox, width, height, style, diagram: diagram,
                fallbackTitle: fallbackTitle)
        }
    }

    func fragment(output: StringBuilder): XmlWriter {
        return newFragment(output, usedAliases, diagram==Some("swimlane"))
    }

    private static func newFragment(output: StringBuilder, aliases: HashSet<String>, dropInvalid:Bool): XmlWriter {
        return XmlWriter(output, dropInvalid:dropInvalid,inspectAttribute: {value =>
            if (value.contains("var(--_")) {
                for (alias in ["r", "tw", "hw", "w"]) {
                    if (value.contains("var(--_" + alias + ")")) {
                        aliases.add(alias)
                    }
                }
            }
        })
    }

    func finish(): String {
        if (let Some(value) <- theme) {
            let result = StringBuilder()
            let rootStyle=svgAlignedRootStyle(value, usedAliases)
            let host=diagram.flatMap({name=>options.config.familySettings.get(name+".hostResponsive")})
            let style=if(let Some(MermaidThemeValue.Flag(false))<-host){rootStyle.replace("max-width:100%;height:auto;","")}else{rootStyle}
            let root = appendSvgDocumentStart(result, options, classes, viewBox, width, height,
                style, diagram: diagram, aligned: true, scopeId: scopeId)
            root.appendFragment(body)
            root.end()
            return result.toString()
        }
        body.end()
        return output.toString()
    }
}

private func svgAlignedRootStyle(theme: SvgDocumentTheme, aliases: HashSet<String>): String {
    let out = StringBuilder("max-width:100%;height:auto")
    let palette = HashMap<String, String>()
    for (entry in theme.paints.rootStyle.split(";")) {
        if (entry.startsWith("--mmd-series-")) {
            let end = entry.indexOf(":").getOrThrow()
            palette[entry[..end]] = entry
        } else if (!entry.isEmpty()) {
            out.append(";")
            out.append(entry)
        }
    }
    if (aliases.contains("r")) {
        out.append(";--_r:var(--mmd-radius,4px)")
    }
    for ((alias, name) in [("tw", "title"), ("hw", "heading"), ("w", "bold")]) {
        if (aliases.contains(alias)) {
            out.append(";--_${alias}:var(--mmd-${name}-weight,bold)")
        }
    }
    let family = mermaidCssColorText(mermaidResolvedFontFamily(theme.font))
    let size = mermaidJsNumberString(theme.font.size)
    out.append(";--_fm:var(--mmd-font-mono,monospace);font:${size}px sans-serif;letter-spacing:normal;" +
        "word-spacing:normal;text-transform:none;direction:ltr;font-family:var(--mmd-font,${family})")
    for (i in 1..=8) {
        if (let Some(entry) <- palette.get("--mmd-series-${i}")) {
            out.append(";")
            out.append(entry)
        }
    }
    return out.toString()
}

protected func familySvgDocument(options: MermaidRenderOptions, kind: DiagramKind, name: String,
    width: Float64, height: Float64, content: String): String {
    let tokens = MermaidSvgTokenTable()
    // All family fragments use the same public palette vocabulary. Keep the
    // fallback aliases stable even when a renderer was authored before the
    // shared token table existed.
    let normalizedContent = content
        .replace("var(--mermaid4cj-series-1)", tokens.series(1))
        .replace("var(--mermaid4cj-series-2)", tokens.series(2))
        .replace("var(--mermaid4cj-series-3)", tokens.series(3))
        .replace("var(--mermaid4cj-series-4)", tokens.series(4))
        .replace("var(--mermaid4cj-series-5)", tokens.series(5))
        .replace("var(--mermaid4cj-series-6)", tokens.series(6))
        .replace("var(--mermaid4cj-series-7)", tokens.series(7))
        .replace("var(--mermaid4cj-series-8)", tokens.series(8))
    let w = mermaidJsNumberString(width)
    let h = mermaidJsNumberString(height)
    let paints = mermaidThemePaints(options, kind)
    let font = mermaidThemeRoot(options, kind).font
    let aliases = HashSet<String>()
    for (alias in ["r", "tw", "hw", "w"]) {
        if (content.contains("var(--_" + alias + ")")) { aliases.add(alias) }
    }
    let style = if (options.cssVariables) {
        let rootStyle=svgAlignedRootStyle(SvgDocumentTheme(paints, font, true), aliases)
        let settings=options.config.familySettings
        let responsive=if(let Some(host)<-settings.get(name+".hostResponsive")){Some(host)}else{settings.get(name+".useMaxWidth")}
        if(let Some(MermaidThemeValue.Flag(false)) <- responsive){
            rootStyle.replace("max-width:100%;height:auto;","")
        }else{rootStyle}
    } else {
        "font-family:" + mermaidCssColorText(mermaidResolvedFontFamily(font)) + ";font-size:" +
            mermaidJsNumberString(font.size) + "px;color:" + paints.foreground
    }
    let result = StringBuilder()
    let writer = appendSvgDocumentStart(result, options, options.classPrefix + " " + tokens.familyClass("mermaid4cj", name),
        "0 0 " + w + " " + h, w, h, style, diagram: Some(name), aligned: options.cssVariables)
    result.append(normalizedContent)
    writer.end()
    return result.toString()
}

private func svgAlignedId(prefix: String): String {
    if (prefix.isEmpty()) {
        return metadataId(prefix)
    }
    for (ch in prefix.toArray()) {
        if (!((ch >= b'A' && ch <= b'Z') || (ch >= b'a' && ch <= b'z') || (ch >= b'0' && ch <= b'9') ||
            ch == b'-' || ch == b'_' || ch == b'.' || ch == b':')) {
            return metadataId(prefix)
        }
    }
    return prefix
}

// Write the envelope before the diagram so its accessibility elements do not
// require a scan of the generated paths, labels and tooltips.
private func appendSvgDocumentStart(out: StringBuilder, options: MermaidRenderOptions, classes: String,
    viewBox: String, width: String, height: String, style: String, diagram!: ?String = None,
    fallbackTitle!: ?String = None, aligned!: Bool = false, scopeId!: Bool = false): XmlWriter {
    let writer = XmlWriter(out,dropInvalid:diagram==Some("swimlane"))
    let tokens = MermaidSvgTokenTable()
    writer.start("svg")
    writer.attribute("xmlns", "http://www.w3.org/2000/svg")
    writer.attribute("class", classes)
    writer.attribute(tokens.attributeName("viewBox"), viewBox)
    writer.attribute(tokens.attributeName("width"), width)
    writer.attribute(tokens.attributeName("height"), height)
    writer.attribute(tokens.attributeName("style"), style)
    if (aligned) {
        writer.attribute("fill", "var(--_fg)")
        if (scopeId) { writer.identifier("id", options.idPrefix) }
    } else {
        writer.attribute("id", options.idPrefix)
    }
    if (let Some(kind) <- diagram) {
        writer.attribute("role", "graphics-document document")
        writer.attribute("aria-roledescription", kind)
    } else {
        writer.attribute("role", "img")
    }
    let (title, description) = if (aligned && !scopeId && diagram != Some("class") && diagram != Some("flowchart") &&
        diagram != Some("sequence")) {
        let context = options.sourceContext
        let accTitle = if (let Some(ctx) <- context) { ctx.metadata.accTitle } else { None<String> }
        let lane=diagram==Some("swimlane")
        let titleVal: ?String = if (let Some(t) <- accTitle) {
            Some(if(lane){mermaidDecodeEntities(t)}else{mermaidMetadataPlainText(t)})
        } else {
            options.callerTitle()
        }
        let description = if(lane){context.flatMap({ctx=>ctx.metadata.accDescription.map({t=>mermaidDecodeEntities(t)})})}else{metadataDescription(options)}
        let dedent = match (diagram) {
            case Some("usecase") | Some("xychart") | Some("quadrantChart") | Some("timeline") | Some("journey") | Some("c4") => true
            case _ => false
        }
        (titleVal, if (dedent) {
            description.map({value => familyDescriptionIndent.replaceAll(value, "\n")})
        } else { description })
    } else {
        metadataPlan(options, fallbackTitle)
    }
    if (title.isSome() || description.isSome()) {
        let id = if (aligned) { svgAlignedId(options.idPrefix) } else { metadataId(options.idPrefix) }
        let descriptionId = id + "-description"
        if (title.isSome()) {
            writer.attribute("aria-labelledby", id + "-title")
        }
        if (description.isSome()) {
            writer.attribute("aria-describedby", descriptionId)
        }
        appendSvgMetadataElements(writer, id, title, description, descriptionId: descriptionId)
    }
    writer.finishStart()
    return writer
}

private func appendSvgMetadataElements(writer: XmlWriter, id: String, title: ?String, description: ?String,
    descriptionId!: ?String = None): Unit {
    if (let Some(text) <- title) {
        writer.start("title")
        writer.attribute("id", id + "-title")
        writer.text(text)
        writer.end()
    }
    if (let Some(text) <- description) {
        writer.start("desc")
        writer.attribute("id", descriptionId ?? id + "-description")
        writer.text(text)
        writer.end()
    }
}

protected func mermaidSvgMetadata(svg: String, options: MermaidRenderOptions, fallbackTitle!: ?String = None): String {
    let (title, description) = metadataPlan(options, fallbackTitle)
    if (!svg.startsWith("<svg") || (title.isNone() && description.isNone())) {
        return svg
    }
    let openingEnd = metadataTagEnd(svg, 4)
    if (openingEnd.isNone()) {
        return svg
    }
    let end = openingEnd.getOrThrow()
    let id = metadataId(options.idPrefix)
    let out = StringBuilder(svg.size + 192)
    out.append(metadataRoot(svg[..end + 1]))
    if (title.isSome()) {
        out.append(" aria-labelledby=\"${id}-title\"")
    }
    if (description.isSome()) {
        out.append(" aria-describedby=\"${id}-description\"")
    }
    out.append(">")
    if (let Some(text) <- title) {
        out.append("<title id=\"${id}-title\">");
        metadataAppendText(out, text);
        out.append("</title>")
    }
    if (let Some(text) <- description) {
        out.append("<desc id=\"${id}-description\">");
        metadataAppendText(out, text);
        out.append("</desc>")
    }
    var copied = end + 1
    var at = copied
    var depth: Int64 = 1
    while (let Some(start) <- svg.indexOf("<", at)) {
        if (svg[start..].startsWith("<!--")) {
            if (let Some(stop) <- svg.indexOf("-->", start + 4)) {
                at = stop + 3
                continue
            }
            break
        }
        if (svg[start..].startsWith("<![CDATA[")) {
            if (let Some(stop) <- svg.indexOf("]]>", start + 9)) {
                at = stop + 3
                continue
            }
            break
        }
        let tagEnd = metadataTagEnd(svg, start + 1)
        if (tagEnd.isNone()) {
            break
        }
        let stop = tagEnd.getOrThrow()
        let name = metadataTagName(svg, start, stop)
        let closing = svg[start + 1] == b'/'
        if (depth == 1 && !closing && (name == "title" || name == "desc")) {
            if (svg[start..stop].trimAscii().endsWith("/")) {
                out.append(svg[copied..start]);
                at = stop + 1
                copied = at
                continue
            }
            if (let Some(close) <- svg.indexOf("</" + name + ">", stop + 1)) {
                out.append(svg[copied..start]);
                at = close + name.size + 3
                copied = at
                continue
            }
        }
        if (!closing && name == "style") {
            if (let Some(close) <- svg.indexOf("</style>", stop + 1)) {
                at = close + 8
                continue
            }
            break
        }
        if (closing) {
            depth--
        } else if (!svg[start..stop].trimAscii().endsWith("/") && !name.startsWith("!") && !name.startsWith("?")) {
            depth++
        }
        at = stop + 1
        if (depth == 0) {
            break
        }
    }
    out.append(svg[copied..])
    return out.toString()
}

// The standalone styled adapter always has a plain label-title fallback. Its
// presence is therefore known before the one label parse/measurement pass.
protected func mermaidSvgStandaloneElement(options: MermaidRenderOptions, width: Float64, height: Float64): MermaidStyleElement {
    let widthText = mermaidJsNumberString(width);
    let heightText = mermaidJsNumberString(height)
    let id = metadataId(options.idPrefix)
    let (titleText, descriptionText) = metadataPlan(options, Some("Mermaid label"))
    let count: Int64 = 1 + (if (titleText.isSome()) {
        1
    } else {
        0
    }) + (if (descriptionText.isSome()) {
        1
    } else {
        0
    })
    let attributes = HashMap<String, String>()
    attributes["xmlns"] = "http://www.w3.org/2000/svg"
    attributes["width"] = widthText
    attributes["height"] = heightText
    attributes["viewBox"] = "0 0 " + widthText + " " + heightText
    attributes["role"] = "img"
    if (titleText.isSome()) {
        attributes["aria-labelledby"] = id + "-title"
    }
    if (descriptionText.isSome()) {
        attributes["aria-describedby"] = id + "-description"
    }
    let root = MermaidStyleElement("svg", id: options.idPrefix, attributes: attributes)
    var previous: ?MermaidStyleElement = None
    var index: Int64 = 0
    if (titleText.isSome()) {
        index++
        previous = Some(MermaidStyleElement("title", id: id + "-title", parent: root, index: index, count: count))
    }
    if (descriptionText.isSome()) {
        index++
        previous = Some(
            MermaidStyleElement("desc", id: id + "-description", parent: root, previousSibling: previous, index: index,
                count: count))
    }
    return MermaidStyleElement("text", parent: root, previousSibling: previous, index: index + 1, count: count)
}

internal class SvgDocumentLayer {
    let writer: XmlWriter
    private let buffer: ?StringBuilder

    init(svg: SvgDocument, enabled: Bool) {
        buffer = if (enabled) { Some(StringBuilder()) } else { None }
        writer = if (let Some(out) <- buffer) { svg.fragment(out) } else { svg.body }
    }

    func append(parent: XmlWriter, name: String, attributes: Array<(String, String)>, always!: Bool = false): Unit {
        if (!always && (buffer.map({out => out.size}) ?? 0) == 0) { return }
        parent.start("g")
        parent.attribute("class", name)
        for ((key, value) in attributes) { parent.attribute(key, value) }
        parent.appendFragment(writer)
        parent.end()
    }
}

internal let svgThemeRoundedStyle = "rx:var(--_r)"
