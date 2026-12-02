package mermaid4cj.parser

import std.collection.{ArrayList, HashMap}
import std.time.{DateTime, TimeZone}
import mermaid4cj.core.*

internal class MermaidNormalizedSource {
    let original: String
    var body = ""
    let segments = ArrayList<MermaidSourceSegment>()
    MermaidNormalizedSource(original: String) {
        this.original = original
        var start: Int64 = if (original.startsWith("\u{FEFF}")) {
            3
        } else {
            0
        }
        var i = start
        while (i < original.size) {
            if (original[i] == b'\r') {
                append(original[start..i], start, i)
                let end = if (i + 1 < original.size && original[i + 1] == b'\n') {
                    i + 2
                } else {
                    i + 1
                }
                append("\n", i, end);
                i = end
                start = i
            } else {
                i++
            }
        }
        append(original[start..], start, original.size)
    }
    func append(text: String, start: Int64, end: Int64): Unit {
        if (text.isEmpty()) {
            return
        }
        let offset = body.size;
        body += text
        segments.add(MermaidSourceSegment(offset, body.size, start, end))
    }
    func context(config: MermaidConfig, metadata: MermaidMetadata, diagnostics: Array<MermaidDiagnostic>, now: Int64,
        zone: String): MermaidSourceContext {
        return MermaidSourceContext(original, body, segments.toArray(), config, metadata, diagnostics, now, zone)
    }
    func originalSpan(start: Int64, end: Int64): MermaidSourceSpan {
        return context(MermaidConfig(), MermaidMetadata(), [], 0, "UTC").originalSpan(start, end)
    }
    func filtered(keep: Array<Bool>, config: MermaidConfig, metadata: MermaidMetadata,
        diagnostics: Array<MermaidDiagnostic>, now: Int64, zone: String): MermaidSourceContext {
        var result = "";
        let mapped = ArrayList<MermaidSourceSegment>()
        for (segment in segments) {
            var point = segment.bodyStart
            while (point < segment.bodyEnd) {
                if (!keep[point]) {
                    point++;
                    continue
                }
                let start = point
                while (point < segment.bodyEnd && keep[point]) {
                    point++
                }
                let offset = result.size;
                result += body[start..point]
                let originalStart = segment.originalStart + start - segment.bodyStart
                let originalEnd = if (point == segment.bodyEnd) {
                    segment.originalEnd
                } else {
                    segment.originalStart + point - segment.bodyStart
                }
                mapped.add(MermaidSourceSegment(offset, result.size, originalStart, originalEnd))
            }
        }
        return MermaidSourceContext(original, result, mapped.toArray(), config, metadata, diagnostics, now, zone)
    }
}

public class MermaidSourcePreprocessor {
    public MermaidSourcePreprocessor() {}
    public func prepare(source: String, options!: MermaidParseOptions = MermaidParseOptions()): MermaidSourceContext {
        let normalized = MermaidNormalizedSource(source)
        let body = normalized.body
        let keep = Array<Bool>(body.size, repeat: true)
        let diagnostics = ArrayList<MermaidDiagnostic>()
        let now = options.nowMillis ?? DateTime.now().toUnixTimeStamp().toMilliseconds()
        var zone = options.timeZone ?? TimeZone.Local.toString()
        if (options.timeZone.isSome()) {
            try {
                zone = TimeZone.load(zone).toString()
            } catch (_: Exception) {
                diagnostics.add(
                    MermaidDiagnostic("source.time-zone", "Unknown host timeZone: " + zone, MermaidSourceSpan(0, 0),
                        MermaidDiagnosticSeverity.Error));
                zone = TimeZone.Local.toString()
            }
        }
        let site = mermaidValidatedHostConfig(options.config, diagnostics)
        let declarations = mermaidHostConfigDeclarations(site)
        mermaidApplyAppearanceDeclarations(site, declarations)
        var config = mergeMermaidConfig(MermaidConfig.defaults(), site)
        let secure = config.secure ?? ["secure", "securityLevel", "startOnLoad", "maxTextSize", "suppressErrorRendering",
            "maxEdges"]
        let limit = config.maxTextSize ?? 50000.0
        if (!limit.isNaN() && !limit.isInf() && limit >= 0.0 && Float64(source.size) > limit) {
            diagnostics.add(
                MermaidDiagnostic("source.max-text-size", "Source exceeds host maxTextSize",
                    MermaidSourceSpan(0, source.size), MermaidDiagnosticSeverity.Error))
        }
        var title: ?String = None;
        var accTitle: ?String = None;
        var accDescription: ?String = None
        var titleSpan: ?MermaidSourceSpan = None;
        var accTitleSpan: ?MermaidSourceSpan = None;
        var accDescriptionSpan: ?MermaidSourceSpan = None
        var first: Int64 = 0
        while (first < body.size && (body[first] == b' ' || body[first] == b'\t')) {
            first++
        }
        var frontEnd: Int64 = 0
        if (first < body.size && body[first..lineEnd(body, first)].trimAscii() == "---") {
            let frontIndent = body[0..first]
            let content = min(body.size, lineEnd(body, first) + 1)
            var point = content;
            var closed = false
            while (point < body.size) {
                let end = lineEnd(body, point)
                if (end < body.size && body[point..end].startsWith(frontIndent + "---") &&
                    body[point + frontIndent.size + 3..end].trimAscii().isEmpty()) {
                    let reader = MermaidYamlReader(body[content..point], baseIndent: frontIndent)
                    let value = reader.parse()
                    if (let Some(error) <- reader.error) {
                        diagnostics.add(
                            MermaidDiagnostic("source.yaml", error.message,
                                normalized.originalSpan(content + error.start, content + error.end),
                                MermaidDiagnosticSeverity.Error))
                    } else if (value.kind == 4) {
                        if (let Some(entry) <- value.fields.get("title")) {
                            title = truthyString(reader, entry)
                            if (title.isSome()) {
                                titleSpan = Some(normalized.originalSpan(content + entry.start, content + entry.end))
                            }
                        }
                        let layer = MermaidConfig()
                        if (let Some(entry) <- value.fields.get("config")) {
                            let decoded = MermaidConfigDecoder(diagnostics,
                                {start, finish => normalized.originalSpan(content + start, content + finish)}, secure,
                                declarations: declarations, origin: MermaidConfigOrigin.Frontmatter).decode(entry)
                            layer.overlay(decoded)
                        }
                        if (let Some(entry) <- value.fields.get("displayMode")) {
                            if (let Some(mode) <- truthyString(reader, entry)) {
                                if (mode == "compact") {
                                    layer.gantt.displayMode = Some(mode)
                                    declarations["gantt.displayMode"] = MermaidConfigDeclaration(
                                        MermaidConfigOrigin.Frontmatter, "displayMode",
                                        span: Some(normalized.originalSpan(content + entry.start, content + entry.end)))
                                } else if (!mode.isEmpty()) {
                                    diagnostics.add(
                                        MermaidDiagnostic("config.value",
                                            "Invalid frontmatter displayMode; lower layer retained",
                                            normalized.originalSpan(content + entry.start, content + entry.end),
                                            MermaidDiagnosticSeverity.Warning))
                                }
                            }
                        }
                        mermaidApplyAppearanceDeclarations(layer, declarations)
                        config = mergeMermaidConfig(config, layer)
                    }
                    frontEnd = min(body.size, end + 1)
                    remove(keep, 0, frontEnd);
                    closed = true
                    break
                }
                point = end + 1
            }
            if (!closed) {
                diagnostics.add(
                    MermaidDiagnostic("source.yaml", "Unclosed YAML frontmatter",
                        normalized.originalSpan(first, body.size), MermaidDiagnosticSeverity.Error))
                remove(keep, 0, body.size)
            }
        }
        let lexical = mermaidSourceLexicalFacts(body, frontEnd)
        let protection = lexical.protectedBytes
        var point = frontEnd
        var wrapCount: Int64 = 0;
        var wrapEnabled = false;
        var wrapStart: Int64 = 0;
        var wrapEnd: Int64 = 0;
        var initIndex: Int64 = 0
        while (point + 3 <= body.size) {
            if (protection[point] || body[point] != b'%' || body[point + 1] != b'%' || body[point + 2] != b'{') {
                point++;
                continue
            }
            let start = point;
            point += 3
            let content = point
            var cssQuote: UInt8 = 0;
            var escaped = false;
            var closed = false
            while (point + 3 <= body.size) {
                let ch = body[point]
                if (cssQuote != 0) {
                    if (escaped) {
                        escaped = false
                    } else if (ch == b'\\') {
                        escaped = true
                    } else if (ch == cssQuote) {
                        cssQuote = 0
                    }
                } else if (ch == b'"' || ch == b'\'') {
                    cssQuote = ch
                } else if (body[point] == b'}' && body[point + 1] == b'%' && body[point + 2] == b'%') {
                    closed = true
                    break
                }
                point++
            }
            if (!closed) {
                diagnostics.add(
                    MermaidDiagnostic("source.directive", "Unclosed Mermaid directive",
                        normalized.originalSpan(start, body.size), MermaidDiagnosticSeverity.Error));
                remove(keep, start, body.size);
                break
            }
            let raw = body[content..point].trimAscii()
            let nameEnd = raw.indexOf(":") ?? raw.size
            let name = raw[0..nameEnd].trimAscii().toAsciiLower()
            if (name == "init" || name == "initialize") {
                var payload = content
                while (payload < point && body[payload] != b':') {
                    payload++
                }
                if (payload < point) {
                    payload++
                }
                initIndex++
                let directiveIndex = initIndex
                let payloadStart = payload
                let reader = MermaidYamlReader(body[payloadStart..point]);
                let value = reader.parse()
                if (let Some(error) <- reader.error) {
                    diagnostics.add(
                        MermaidDiagnostic("source.directive", error.message,
                            normalized.originalSpan(payload + error.start, payload + error.end),
                            MermaidDiagnosticSeverity.Error))
                } else {
                    if (value.kind == 4) {
                        if (let Some(legacy) <- value.fields.get("config")) {
                            let detected = DiagramDetector.detectBody(body[frontEnd..])
                            let key = match (detected) {
                                case DiagramKind.Flowchart => "flowchart";
                                case DiagramKind.Sequence => "sequence";
                                case DiagramKind.Class => "class";
                                case DiagramKind.Er => "er";
                                case DiagramKind.Gantt => "gantt";
                                case DiagramKind.Pie => "pie";
                                case DiagramKind.Mindmap => "mindmap";
                                case DiagramKind.State => "state";
                                case _ => ""
                            }
                            if (!key.isEmpty()) {
                                value.fields[key] = legacy
                                value.fields.remove("config")
                            }
                        }
                    }
                    let layer = MermaidConfigDecoder(diagnostics,
                        {begin, finish => normalized.originalSpan(payloadStart + begin, payloadStart + finish)}, secure,
                        declarations: declarations, origin: MermaidConfigOrigin.Init(directiveIndex)).decode(value)
                    mermaidApplyAppearanceDeclarations(layer, declarations)
                    config = mergeMermaidConfig(config, layer)
                }
            } else if (name == "wrap" || name == "nowrap") {
                wrapCount++;
                if (name == "wrap" || !wrapEnabled) {
                    wrapStart = start
                    wrapEnd = point + 3
                };
                if (name == "wrap") {
                    wrapEnabled = true
                }
            } else {
                diagnostics.add(
                    MermaidDiagnostic("source.directive-unknown", "Unknown directive retained in source: " + name,
                        normalized.originalSpan(start, point + 3), MermaidDiagnosticSeverity.Warning))
            }
            remove(keep, start, point + 3);
            point += 3
        }
        // Official processDirectives applies wrap detection after all init directives.
        // One nowrap alone does not replace init.wrap; an array uses any(type==wrap).
        if (wrapCount > 1 || wrapEnabled) {
            let layer = MermaidConfig();
            layer.wrap = Some(wrapEnabled)
            declarations["wrap"] = MermaidConfigDeclaration(MermaidConfigOrigin.Wrap, "wrap",
                span: Some(normalized.originalSpan(wrapStart, wrapEnd)))
            config = mergeMermaidConfig(config, layer)
        }
        // Accessibility metadata is shared syntax and never a diagram node.
        let metadataBody = normalized.filtered(keep, config, MermaidMetadata(), [], now, zone).body
        let sharedMetadata = match (DiagramDetector.detectBody(metadataBody)) {
            case DiagramKind.Mindmap | DiagramKind.Sequence | DiagramKind.Flowchart | DiagramKind.Pie
                | DiagramKind.Gantt | DiagramKind.Class | DiagramKind.Er | DiagramKind.State => false;
            case _ => true
        }
        point = frontEnd
        while (point < body.size) {
            let end = lineEnd(body, point)
            let text = body[point..end].trimAscii()
            if (sharedMetadata && point < keep.size && keep[point] && !protection[point]) {
                let colon = text.indexOf(":")
                let metadataName = if (let Some(offset) <- colon) {
                    text[0..offset].trimAscii().toAsciiLower()
                } else {
                    ""
                }
                if (metadataName == "acctitle") {
                    accTitle = Some(text[colon.getOrThrow() + 1..].trimAscii())
                    accTitleSpan = Some(normalized.originalSpan(point, end))
                    remove(keep, point, end)
                } else if (metadataName == "accdescr") {
                    accDescription = Some(text[colon.getOrThrow() + 1..].trimAscii())
                    accDescriptionSpan = Some(normalized.originalSpan(point, end))
                    remove(keep, point, end)
                } else if (text.contains("{") && text[0..text.indexOf("{").getOrThrow()].trimAscii().toAsciiLower() ==
                    "accdescr") {
                    let brace = text.indexOf("{").getOrThrow();
                    var finish = end
                    while (finish < body.size && body[point..finish].indexOf("}").isNone()) {
                        finish = min(body.size, lineEnd(body, finish + 1))
                    }
                    if (let Some(close) <- body[point..finish].indexOf("}")) {
                        let rawStart = point + (body[point..end].indexOf("{") ?? brace) + 1
                        accDescription = Some(body[rawStart..point + close].trimAscii())
                        accDescriptionSpan = Some(normalized.originalSpan(point, point + close + 1))
                        remove(keep, point, point + close + 1)
                    } else {
                        diagnostics.add(
                            MermaidDiagnostic("source.metadata", "Unclosed accDescr block",
                                normalized.originalSpan(point, finish), MermaidDiagnosticSeverity.Error));
                        remove(keep, point, finish)
                    }
                }
            }
            point = end + 1
        }
        // Init/directive consumption precedes this filter. No original source
        // rescan and no public flag; each ready family consumes its frozen facts.
        match (DiagramDetector.detectBody(metadataBody)) {
            case DiagramKind.Flowchart => for (comment in lexical.commentLines) {
                remove(keep, comment.start, comment.end)
            }
            case DiagramKind.Sequence | DiagramKind.Pie | DiagramKind.Gantt | DiagramKind.Class | DiagramKind.Er
                | DiagramKind.Mindmap | DiagramKind.State => for (comment in lexical.pinnedCommentLines) {
                remove(keep, comment.start, comment.end)
            }
            case _ => ()
        }
        let prepared = normalized.filtered(keep, config,
            MermaidMetadata(title: title, accTitle: accTitle, accDescription: accDescription, titleSpan: titleSpan,
                accTitleSpan: accTitleSpan, accDescriptionSpan: accDescriptionSpan), diagnostics.toArray(), now, zone)
        return MermaidSourceContext(prepared.original, prepared.body, prepared.sourceSegments, config, prepared.metadata,
            prepared.diagnostics, now, zone, configDeclarations: declarations, parseOptions: Some(options))
    }
    private func lineEnd(source: String, start: Int64): Int64 {
        var end = min(start, source.size);
        while (end < source.size && source[end] != b'\n') {
            end++
        };
        return end
    }
    private func remove(keep: Array<Bool>, start: Int64, end: Int64): Unit {
        var i = start;
        while (i < end) {
            keep[i] = false
            i++
        }
    }
    private func truthyString(reader: MermaidYamlReader, raw: MermaidInputValue): ?String {
        var value = raw;
        var count: Int64 = 0
        while (value.kind == 6 && count < 256) {
            if (let Some(target) <- value.target) {
                value = target
            } else {
                return None
            };
            count++
        }
        if (count == 256 || !mermaidInputTruthy(value)) {
            return None
        }
        return Some(reader.stringValue(value))
    }
}
