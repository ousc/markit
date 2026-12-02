package mermaid4cj.core

// Half-open UTF-8 byte interval in the original source, including BOM/frontmatter.
public struct MermaidSourceSpan {
    public MermaidSourceSpan(public let startByte: Int64, public let endByte: Int64) {}
}

public enum MermaidDiagnosticSeverity {
    Warning | Error
}

public class MermaidDiagnostic {
    public MermaidDiagnostic(
        public let code: String,
        public let message: String,
        public let span: MermaidSourceSpan,
        public let severity: MermaidDiagnosticSeverity
    ) {}
}
