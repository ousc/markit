package mermaid4cj.core

import std.collection.ArrayList

// Each accepted unique label remains in first-insertion order, including zero
// and later-hidden slices. The array index supplies the palette slot before20
// visibility filtering. This is the only canonical slice container.
public class PieSlice {
    public PieSlice(public let label: String, public let value: Float64, public let span!: ?MermaidSourceSpan = None,
        public let labelSpan!: ?MermaidSourceSpan = None, public let valueSpan!: ?MermaidSourceSpan = None) {}
}

public class PieDiagram {
    public PieDiagram(public let source: String, public let title!: ?String = None, public let showData!: Bool = false,
        public let slices!: ArrayList<PieSlice> = ArrayList<PieSlice>()) {}
    public func withSource(source: String, titleFallback!: ?String = None): PieDiagram {
        return PieDiagram(source, title: title ?? titleFallback, showData: showData, slices: slices)
    }
}

public class PieParseResult {
    public let diagram: PieDiagram
    public let diagnostics: Array<String>
    public let context: MermaidSourceContext
    // False only when shared preparation prevented any grammar attempt. Manual results default true.
    protected let bodyParsed: Bool
    private let bodyMessages: Array<MermaidDiagnostic>
    private let legacyCount: Int64
    public PieParseResult(diagram: PieDiagram, diagnostics!: Array<String> = [], context!: ?MermaidSourceContext = None,
        bodyDiagnostics!: Array<MermaidDiagnostic> = [], bodyParsed!: Bool = true) {
        this.diagram = diagram
        this.bodyParsed = bodyParsed
        legacyCount = diagnostics.size
        bodyMessages = bodyDiagnostics.clone()
        let display = ArrayList<String>();
        for (message in diagnostics) {
            display.add(message)
        }
        for (message in bodyMessages) {
            if (match (message.severity) {
                case MermaidDiagnosticSeverity.Error => true;
                case _ => false
            }) {
                var found = false;
                for (previous in display) {
                    if (previous == message.message) {
                        found = true
                        break
                    }
                }
                if (!found) {
                    display.add(message.message)
                }
            }
        }
        this.diagnostics = display.toArray()
        let prepared = context ?? mermaidBodyContext(diagram.source)
        let merged = ArrayList<MermaidDiagnostic>();
        for (message in prepared.diagnostics) {
            merged.add(message)
        }
        for (message in bodyMessages) {
            var found = false
            for (previous in merged) {
                if (previous.code == message.code && previous.message == message.message && previous.span.startByte == message
                    .span
                    .startByte && previous.span.endByte == message.span.endByte && pieSameSeverity(previous.severity,
                    message.severity)) {
                    found = true
                    break
                }
            }
            if (!found) {
                merged.add(message)
            }
        }
        this.context = if (bodyMessages.isEmpty()) {
            prepared
        } else {
            prepared.withDiagnostics(merged.toArray())
        }
    }
    private func legacyInputMessages(): Array<String> {
        return Array<String>(legacyCount, {i => diagnostics[i]})
    }
    public func hasErrors(): Bool {
        return !diagnostics.isEmpty() || context.hasErrors()
    }
    public prop structuredDiagnostics: Array<MermaidDiagnostic> {
        get() {
            let merged = ArrayList<MermaidDiagnostic>()
            for (message in mermaidParserDiagnostics(context, legacyInputMessages())) {
                var found = false
                for (previous in merged) {
                    if (previous.code == message.code && previous.message == message.message &&
                        previous.span.startByte == message.span.startByte && previous.span.endByte == message
                        .span
                        .endByte && pieSameSeverity(previous.severity, message.severity)) {
                        found = true
                        break
                    }
                }
                if (!found) {
                    merged.add(message)
                }
            }
            return merged.toArray()
        }
    }
    public func rebind(context: MermaidSourceContext): PieParseResult {
        let rebound = context.withMetadata(this.context.metadata).withEdgeCount(0)
        return PieParseResult(diagram.withSource(rebound.body, titleFallback: rebound.metadata.title),
            diagnostics: legacyInputMessages(), context: Some(rebound), bodyDiagnostics: bodyMessages,
            bodyParsed: bodyParsed)
    }
}

internal func pieSameSeverity(a: MermaidDiagnosticSeverity, b: MermaidDiagnosticSeverity): Bool {
    return match (a) {
        case MermaidDiagnosticSeverity.Error => match (b) {
            case MermaidDiagnosticSeverity.Error => true;
            case _ => false
        }
        case MermaidDiagnosticSeverity.Warning => match (b) {
            case MermaidDiagnosticSeverity.Warning => true;
            case _ => false
        }
    }
}
