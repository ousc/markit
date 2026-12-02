package mermaid4cj.core

import std.collection.{ArrayList, HashMap}
import std.time.{DateTime, TimeZone}

public class MermaidMetadata {
    public MermaidMetadata(public let title!: ?String = None, public let accTitle!: ?String = None,
        public let accDescription!: ?String = None, public let titleSpan!: ?MermaidSourceSpan = None,
        public let accTitleSpan!: ?MermaidSourceSpan = None, public let accDescriptionSpan!: ?MermaidSourceSpan = None) {}
}
// A family may finish body metadata after shared extraction. Original source
// position, rather than stage order, decides which declaration is effective.
private func mermaidMetadataUpdateWins(previous: ?String, previousSpan: ?MermaidSourceSpan, incoming: ?String,
    incomingSpan: ?MermaidSourceSpan): Bool {
    if (incoming.isNone()) {
        return false
    }
    if (previous.isNone()) {
        return true
    }
    if (let Some(next) <- incomingSpan) {
        if (let Some(old) <- previousSpan) {
            return next.startByte >= old.startByte
        }
        return true
    }
    return previousSpan.isNone()
}

public struct MermaidSourceSegment {
    public MermaidSourceSegment(public let bodyStart: Int64, public let bodyEnd: Int64, public let originalStart: Int64,
        public let originalEnd: Int64) {}
}

public class MermaidSourceContext {
    public let original: String
    public let body: String
    private let segments: Array<MermaidSourceSegment>
    private let effective: MermaidConfig
    private let messages: Array<MermaidDiagnostic>
    private let declarations: HashMap<String, MermaidConfigDeclaration>
    private let input: MermaidParseOptions
    public let metadata: MermaidMetadata
    public let nowMillis: Int64
    public let timeZone: String
    public MermaidSourceContext(original: String, body: String, sourceSegments: Array<MermaidSourceSegment>,
        config: MermaidConfig, metadata: MermaidMetadata, diagnostics: Array<MermaidDiagnostic>, nowMillis: Int64,
        timeZone: String,
        configDeclarations!: HashMap<String, MermaidConfigDeclaration> = HashMap<String, MermaidConfigDeclaration>(),
        parseOptions!: ?MermaidParseOptions = None) {
        this.original = original
        this.body = body
        segments = sourceSegments.clone()
        effective = config.snapshot()
        this.metadata = metadata
        messages = diagnostics.clone()
        this.nowMillis = nowMillis
        this.timeZone = timeZone
        declarations = configDeclarations.clone()
        input = parseOptions ?? MermaidParseOptions()
    }
    public prop siteConfig: MermaidConfig {
        get() {
            return input.config
        }
    }
    internal prop siteFontSize: ?Float64 {
        get() {
            return input.fontSize
        }
    }
    public func isExplicit(path: String): Bool {
        return declarations.contains(path)
    }
    public func declaration(path: String): ?MermaidConfigDeclaration {
        return declarations.get(path)
    }
    public func geometryIdentity(): String {
        return effective.geometryIdentity() + mermaidDeclarationKey(declarations, effective, true)
    }
    public func paintIdentity(): String {
        return effective.paintIdentity() + mermaidDeclarationKey(declarations, effective, false)
    }
    public func diagnosticIdentity(): String {
        var key = ""
        for (message in messages) {
            let severity = match (message.severity) {
                case MermaidDiagnosticSeverity.Warning => "w";
                case _ => "e"
            }
            key += mermaidConfigField(message.code) + mermaidConfigField(message.message) +
                "${message.span.startByte}:${message.span.endByte}:" + severity
        }
        return key
    }
    // The State scale declaration is a low-priority source width suggestion.
    // Accepted explicit config wins; derived Body hints can be rebound/replaced.
    protected func withStateWidthHint(value: Float64, span: MermaidSourceSpan): MermaidSourceContext {
        if (value.isNaN() || value.isInf()) {
            return this
        }
        var replacesBody = false
        if (let Some(previous) <- declarations.get("state.useWidth")) {
            replacesBody = match (previous.origin) {
                case MermaidConfigOrigin.Body => true;
                case _ => false
            }
        }
        // Only a current finite value is an accepted explicit/manual width.
        // A raw public constructor can have an empty or inconsistent origin map;
        // preserve finite caller values, but let None/NaN/Inf accept this fallback.
        if (!replacesBody) {
            if (let Some(previous) <- effective.state.useWidth) {
                if (!previous.isNaN() && !previous.isInf()) {
                    return this
                }
            }
        }
        let resolved = effective.snapshot()
        resolved.state.useWidth = Some(value)
        let origins = declarations.clone()
        origins["state.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Body, "scale WIDTH", span: Some(span))
        return MermaidSourceContext(original, body, segments, resolved, metadata, messages, nowMillis, timeZone,
            configDeclarations: origins, parseOptions: Some(input))
    }
    public func withDiagnostics(diagnostics: Array<MermaidDiagnostic>): MermaidSourceContext {
        return MermaidSourceContext(original, body, segments, effective, metadata, diagnostics, nowMillis, timeZone,
            configDeclarations: declarations, parseOptions: Some(input))
    }
    public func withMetadata(metadata: MermaidMetadata): MermaidSourceContext {
        let titleWins = mermaidMetadataUpdateWins(this.metadata.title, this.metadata.titleSpan, metadata.title,
            metadata.titleSpan)
        let accTitleWins = mermaidMetadataUpdateWins(this.metadata.accTitle, this.metadata.accTitleSpan,
            metadata.accTitle, metadata.accTitleSpan)
        let descriptionWins = mermaidMetadataUpdateWins(this.metadata.accDescription, this.metadata.accDescriptionSpan,
            metadata.accDescription, metadata.accDescriptionSpan)
        let merged = MermaidMetadata(title: if (titleWins) {
            metadata.title
        } else {
            this.metadata.title
        }, accTitle: if (accTitleWins) {
            metadata.accTitle
        } else {
            this.metadata.accTitle
        }, accDescription: if (descriptionWins) {
            metadata.accDescription
        } else {
            this.metadata.accDescription
        }, titleSpan: if (titleWins) {
            metadata.titleSpan
        } else {
            this.metadata.titleSpan
        }, accTitleSpan: if (accTitleWins) {
            metadata.accTitleSpan
        } else {
            this.metadata.accTitleSpan
        }, accDescriptionSpan: if (descriptionWins) {
            metadata.accDescriptionSpan
        } else {
            this.metadata.accDescriptionSpan
        })
        return MermaidSourceContext(original, body, segments, effective, merged, messages, nowMillis, timeZone,
            configDeclarations: declarations, parseOptions: Some(input))
    }
    public prop config: MermaidConfig {
        get() {
            return effective.snapshot()
        }
    }
    public prop sourceSegments: Array<MermaidSourceSegment> {
        get() {
            return segments.clone()
        }
    }
    public prop diagnostics: Array<MermaidDiagnostic> {
        get() {
            return messages.clone()
        }
    }
    public func hasErrors(): Bool {
        for (message in messages) {
            if (match (message.severity) {
                case MermaidDiagnosticSeverity.Error => true;
                case _ => false
            }) {
                return true
            }
        };
        return false
    }
    public func originalPoint(bodyOffset: Int64): Int64 {
        if (bodyOffset < 0 || bodyOffset > body.size) {
            throw IllegalArgumentException("body offset")
        }
        if (bodyOffset == body.size) {
            return original.size
        }
        for (segment in segments) {
            if (segment.bodyStart <= bodyOffset && bodyOffset < segment.bodyEnd) {
                return segment.originalStart + bodyOffset - segment.bodyStart
            }
        }
        throw IllegalArgumentException("source map gap")
    }
    public func originalSpan(start: Int64, end: Int64): MermaidSourceSpan {
        if (start < 0 || end < start || end > body.size) {
            throw IllegalArgumentException("body span")
        }
        let originalStart = originalPoint(start)
        if (start == end) {
            return MermaidSourceSpan(originalStart, originalStart)
        }
        if (end == body.size) {
            return MermaidSourceSpan(originalStart, original.size)
        }
        for (segment in segments) {
            if (segment.bodyStart < end && end <= segment.bodyEnd) {
                let originalEnd = if (end == segment.bodyEnd) {
                    segment.originalEnd
                } else {
                    segment.originalStart + end - segment.bodyStart
                }
                return MermaidSourceSpan(originalStart, originalEnd)
            }
        }
        throw IllegalArgumentException("source map gap")
    }
    public func firstError(parserMessages: Array<String>): String {
        for (message in messages) {
            if (match (message.severity) {
                case MermaidDiagnosticSeverity.Error => true;
                case _ => false
            }) {
                return formatDiagnostic(message)
            }
        }
        return if (parserMessages.isEmpty()) {
            "Mermaid parse error"
        } else {
            parserMessages[0]
        }
    }
    public func formattedDiagnostics(parserMessages: Array<String>): Array<String> {
        let result = ArrayList<String>()
        for (message in messages) {
            appendDiagnostic(result, formatDiagnostic(message))
        }
        for (message in parserMessages) {
            if (message == "Unsupported Mermaid diagram kind" || message.startsWith("error ") || message.startsWith(
                "warning ")) {
                appendDiagnostic(result, message)
            } else {
                for (typed in mermaidParserDiagnostics(this, [message])) {
                    if (typed.code == "syntax.body") {
                        appendDiagnostic(result, formatDiagnostic(typed))
                    }
                }
            }
        }
        return result.toArray()
    }
    private func appendDiagnostic(result: ArrayList<String>, value: String): Unit {
        for (previous in result) {
            if (previous == value) {
                return
            }
        };
        result.add(value)
    }
    public func withEdgeCount(count: Int64): MermaidSourceContext {
        let limit = effective.maxEdges ?? 500
        if (count <= limit) {
            return this
        }
        let result = ArrayList<MermaidDiagnostic>();
        for (message in messages) {
            result.add(message)
        }
        result.add(
            MermaidDiagnostic("source.max-edges", "Graph contains ${count} edges; host maximum is ${limit}",
                originalSpan(0, body.size), MermaidDiagnosticSeverity.Error))
        return MermaidSourceContext(original, body, segments, effective, metadata, result.toArray(), nowMillis, timeZone,
            configDeclarations: declarations, parseOptions: Some(input))
    }
    private func formatDiagnostic(message: MermaidDiagnostic): String {
        var line: Int64 = 1;
        var column: Int64 = 1;
        var point: Int64 = 0
        while (point < message.span.startByte && point < original.size) {
            if (original[point] == b'\n') {
                line++;
                column = 1
            } else if (!(point < 3 && original.startsWith("\u{FEFF}")) && (original[point] & 0xC0) != 0x80) {
                column++
            }
            point++
        }
        let severity = match (message.severity) {
            case MermaidDiagnosticSeverity.Warning => "warning";
            case _ => "error"
        }
        return severity + " " + message.code +
            " [bytes ${message.span.startByte}..${message.span.endByte}; line ${line}, column ${column}]: " + message
            .message
    }
    // The body/config semantic portion is reusable independently of a request
    // clock. A family consumer must use its parsed factual clock dependencies.
    public func semanticBaseIdentity(): String {
        return mermaidConfigField(body) + effective.semanticIdentity()
    }
    public func semanticIdentity(kind: DiagramKind): String {
        let clock = if (match (kind) {
            case DiagramKind.Gantt => true;
            case _ => false
        }) {
            ":${nowMillis}:" + mermaidConfigField(timeZone)
        } else {
            ""
        }
        return semanticBaseIdentity() + clock
    }
}

public class MermaidParseOptions {
    private let values: MermaidConfig
    public let nowMillis: ?Int64
    public let timeZone: ?String
    public MermaidParseOptions(config!: MermaidConfig = MermaidConfig(), nowMillis!: ?Int64 = None,
        timeZone!: ?String = None) {
        values = config.snapshot()
        this.nowMillis = nowMillis
        this.timeZone = timeZone
    }
    public prop config: MermaidConfig {
        get() {
            return values.snapshot()
        }
    }
    internal prop fontSize: ?Float64 {
        get() {
            return values.fontSize
        }
    }
}

public func mermaidParserDiagnostics(context: MermaidSourceContext, parserMessages: Array<String>): Array<MermaidDiagnostic> {
    let messages = ArrayList<MermaidDiagnostic>();
    for (message in context.diagnostics) {
        messages.add(message)
    }
    for (message in parserMessages) {
        var start: Int64 = 0;
        var end: Int64 = context.body.size
        // Legacy parsers report Line N; preserve the line's original UTF-8 span.
        if (message.startsWith("Line ")) {
            var index: Int64 = 5;
            var target: Int64 = 0
            while (index < message.size && message[index] >= b'0' && message[index] <= b'9') {
                target = target * 10 + Int64(message[index] - b'0')
                index++
            }
            var current: Int64 = 1;
            var point: Int64 = 0
            while (point < context.body.size && current < target) {
                if (context.body[point] == b'\n') {
                    current++
                };
                point++
            }
            start = point
            while (point < context.body.size && context.body[point] != b'\n') {
                point++
            };
            end = point
        }
        messages.add(
            MermaidDiagnostic("syntax.body", message, context.originalSpan(start, end), MermaidDiagnosticSeverity.Error))
    }
    return messages.toArray()
}

public func mermaidBodyContext(body: String): MermaidSourceContext {
    let segments: Array<MermaidSourceSegment> = if (body.isEmpty()) {
        []
    } else {
        [MermaidSourceSegment(0, body.size, 0, body.size)]
    }
    return MermaidSourceContext(body, body, segments, MermaidConfig.defaults(), MermaidMetadata(), [],
        DateTime.now().toUnixTimeStamp().toMilliseconds(), TimeZone.Local.toString())
}
