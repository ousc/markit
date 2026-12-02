package mermaid4cj.svg

import mermaid4cj.svg.xml.XmlWriter

import std.collection.ArrayList
import mermaid4cj.core.*

private func mermaidMarkerSetting(options: MermaidRenderOptions, kind: DiagramKind): (Bool, String) {
    let config = options.config
    let scoped = match (kind) {
        case DiagramKind.Flowchart => (config.flowchart.arrowMarkerAbsolute, "flowchart.arrowMarkerAbsolute")
        case DiagramKind.Sequence => (config.sequence.arrowMarkerAbsolute, "sequence.arrowMarkerAbsolute")
        case DiagramKind.Class => (config.classDiagram.arrowMarkerAbsolute, "class.arrowMarkerAbsolute")
        case DiagramKind.State => (config.state.arrowMarkerAbsolute, "state.arrowMarkerAbsolute")
        case _ => (None<Bool>, "arrowMarkerAbsolute")
    }
    return if (let Some(value) <- scoped[0]) {
        (value, scoped[1])
    } else {
        (config.arrowMarkerAbsolute ?? false, "arrowMarkerAbsolute")
    }
}

internal func svgUseInlineEndpoints(options: MermaidRenderOptions, kind: DiagramKind): Bool {
    return options.cssVariables && !mermaidMarkerSetting(options, kind)[0]
}

private func mermaidMarkerAsciiLetter(b: Byte): Bool {
    return (b >= 65 && b <= 90) || (b >= 97 && b <= 122)
}

private func mermaidMarkerBase(options: MermaidRenderOptions): ?String {
    if (let Some(raw) <- options.baseUri) {
        let bytes = raw.toArray()
        if (bytes.isEmpty() || !mermaidMarkerAsciiLetter(bytes[0])) {
            return None<String>
        }
        var colon: Int64 = -1
        for (i in 0..bytes.size) {
            let b = bytes[i]
            if (b <= 32 || b == 127) {
                return None<String>
            }
            if (colon < 0) {
                if (b == 58) {
                    colon = i
                } else if (!(mermaidMarkerAsciiLetter(b) || (i > 0 && b >= 48 && b <= 57) || (i > 0 && (b == 43 || b ==
                    45 || b == 46)))) {
                    return None<String>
                }
            }
        }
        if (colon <= 0) {
            return None<String>
        }
        let scheme = raw[0..colon].toAsciiLower()
        if (["javascript", "vbscript", "data"].contains(scheme)) {
            return None<String>
        }
        for (i in 0..bytes.size) {
            if (bytes[i] == 35) {
                return Some(raw[0..i])
            }
        }
        return Some(raw)
    }
    return None<String>
}

private func mermaidMarkerFragment(id: String): String {
    let out = StringBuilder();
    let hex = "0123456789ABCDEF"
    for (byte in id.toArray()) {
        if (mermaidMarkerAsciiLetter(byte) || (byte >= 48 && byte <= 57) || byte == 45 || byte == 46 || byte == 95 ||
            byte == 126) {
            out.append(Rune(byte))
        } else {
            out.append("%");
            out.append(hex[Int64(byte / 16)..Int64(byte / 16) + 1]);
            out.append(hex[Int64(byte % 16)..Int64(byte % 16) + 1])
        }
    }
    return out.toString()
}

private func mermaidMarkerCssUrl(uri: String): String {
    let out = StringBuilder();
    out.append("url(\"")
    for (rune in uri.runes()) {
        if (rune == r'"' || rune == r'\\') {
            out.append("\\")
        }
        out.append(rune)
    }
    out.append("\")");
    return out.toString()
}

// These diagnostics are also consumed at the shared renderer envelope so a
// missing host URI is reported once even for writers not yet using this helper.
protected func mermaidSvgMarkerWarnings(options: MermaidRenderOptions, kind: DiagramKind): Array<String> {
    let setting = mermaidMarkerSetting(options, kind)
    if (!setting[0] || mermaidMarkerBase(options).isSome()) {
        return []
    }
    let text = "Absolute marker references require an absolute host baseUri; relocatable fragment references are retained"
    if (let Some(span) <- options.configDeclaration(setting[1]).flatMap({value => value.span})) {
        if (let Some(context) <- options.sourceContext) {
            let diagnostic = MermaidDiagnostic("render.marker-base", text, span, MermaidDiagnosticSeverity.Warning)
            let messages = ArrayList<String>()
            for (message in context.withDiagnostics([diagnostic]).formattedDiagnostics([])) {
                if (message.startsWith("warning render.marker-base ")) {
                    messages.add(message)
                }
            }
            return messages.toArray()
        }
    }
    return ["warning render.marker-base: " + text]
}

protected func mermaidSvgMarkerReference(markerId: String, options: MermaidRenderOptions, kind: DiagramKind): String {
    let fragment = "#" + mermaidMarkerFragment(markerId)
    if (mermaidMarkerSetting(options, kind)[0]) {
        if (let Some(base) <- mermaidMarkerBase(options)) {
            return mermaidMarkerCssUrl(base + fragment)
        }
    }
    // Familiar url(#id) remains exact for simple identifiers. Quoting makes
    // hostile author prefixes safe even before SVG attribute serialization.
    return "url(" + fragment + ")"
}


protected func beginSvgMarker(xml: XmlWriter, id: String, viewBox: String, refX: String, refY: String,
    size: String, orient!: String = "auto-start-reverse"): Unit {
    xml.start("marker")
    xml.identifier("id", id)
    xml.attribute("viewBox", viewBox)
    xml.attribute("refX", refX)
    xml.attribute("refY", refY)
    xml.attribute("markerWidth", size)
    xml.attribute("markerHeight", size)
    xml.attribute("orient", orient)
}
