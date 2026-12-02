package mermaid4cj.core

import std.collection.{ArrayList, HashSet}

// Label messages are warnings, not grammar failures. The family owns the original label span.
public func mermaidLabelWarnings(parsed: MermaidParsedLabel, measured: MermaidMeasuredLabel, span: MermaidSourceSpan): Array<MermaidDiagnostic> {
    let result = ArrayList<MermaidDiagnostic>()
    let seen = HashSet<String>()
    for (message in parsed.diagnostics) {
        if (!seen.contains(message)) {
            seen.add(message);
            result.add(MermaidDiagnostic("label.parse", message, span, MermaidDiagnosticSeverity.Warning))
        }
    }
    for (message in measured.diagnostics) {
        if (!seen.contains(message)) {
            seen.add(message);
            result.add(MermaidDiagnostic("label.measure", message, span, MermaidDiagnosticSeverity.Warning))
        }
    }
    if (measured.overflow && !seen.contains("Label exceeds available width")) {
        result.add(
            MermaidDiagnostic("label.width-overflow", "Label exceeds available width; full ink is retained", span,
                MermaidDiagnosticSeverity.Warning))
    }
    return result.toArray()
}
