package mermaid4cj.parser

import mermaid4cj.core.DiagramKind

public class DiagramDetector {
    public static func detect(source: String): DiagramKind {
        return detectBody(MermaidSourcePreprocessor().prepare(source).body)
    }
    public static func detectBody(source: String): DiagramKind {
        for (line in source.lines()) {
            let trimmed = line.trimAscii()
            if (trimmed.isEmpty() || trimmed.startsWith("%%")) {
                continue
            }
            let lower = trimmed.toAsciiLower()
            if (lower.startsWith("graph ") || lower == "graph" ||
                lower.startsWith("flowchart ") || lower == "flowchart" ||
                lower.startsWith("flowchart-v2 ") || lower == "flowchart-v2" ||
                lower.startsWith("flowchart-elk ") || lower == "flowchart-elk" || isSwimlaneHeader(lower)) {
                return DiagramKind.Flowchart
            }
            if (lower.startsWith("sequencediagram")) {
                return DiagramKind.Sequence
            }
            if (lower.startsWith("mindmap")) {
                return DiagramKind.Mindmap
            }
            if (lower.startsWith("classdiagram")) {
                return DiagramKind.Class
            }
            if (lower.startsWith("statediagram")) {
                return DiagramKind.State
            }
            if (lower.startsWith("erdiagram")) {
                return DiagramKind.Er
            }
            if (lower.startsWith("pie")) {
                return DiagramKind.Pie
            }
            if (lower.startsWith("gantt")) {
                return DiagramKind.Gantt
            }
            if (trimmed.startsWith("requirement")) { return DiagramKind.Requirement }
            if (trimmed == "usecase-beta" || trimmed.startsWith("usecase-beta ") || trimmed.startsWith("usecase-beta\t")) { return DiagramKind.Usecase }
            if (trimmed.startsWith("treeView-beta")) { return DiagramKind.TreeView }
            if (trimmed.startsWith("sankey")) { return DiagramKind.Sankey }
            if (trimmed.startsWith("packet")) { return DiagramKind.Packet }
            if (trimmed.startsWith("radar-beta")) { return DiagramKind.Radar }
            if (trimmed.startsWith("treemap")) { return DiagramKind.Treemap }
            if (lower.startsWith("railroad-beta") || lower.startsWith("railroad-ebnf-beta") || lower.startsWith("railroad-abnf-beta") || lower.startsWith("railroad-peg-beta")) { return DiagramKind.Railroad }
            if (trimmed.startsWith("venn-beta")) { return DiagramKind.Venn }
            if (isMermaidKeyword(lower, "ishikawa")) { return DiagramKind.Ishikawa }
            if (isMermaidKeyword(trimmed, "agentflow-beta")) { return DiagramKind.Agentflow }
            if (trimmed.startsWith("architecture")) { return DiagramKind.Architecture }
            if (trimmed.startsWith("gitGraph")) { return DiagramKind.GitGraph }
            if (trimmed.startsWith("xychart")) { return DiagramKind.XyChart }
            if (trimmed.startsWith("timeline")) { return DiagramKind.Timeline }
            if (trimmed.startsWith("block")) { return DiagramKind.Block }
            if (trimmed.startsWith("kanban")) { return DiagramKind.Kanban }
            if (trimmed.startsWith("journey")) { return DiagramKind.Journey }
            if (trimmed.startsWith("quadrantChart")) { return DiagramKind.QuadrantChart }
            if (isMermaidKeyword(lower, "eventmodeling")) { return DiagramKind.Eventmodeling }
            if (isMermaidKeyword(lower, "wardley-beta")) { return DiagramKind.Wardley }
            if (isMermaidKeyword(lower, "cynefin-beta")) { return DiagramKind.Cynefin }
            if (isMermaidKeyword(lower, "info")) { return DiagramKind.Info }
            if (trimmed.startsWith("C4Context") || trimmed.startsWith("C4Container") ||
                trimmed.startsWith("C4Component") || trimmed.startsWith("C4Dynamic") || trimmed.startsWith("C4Deployment")) {
                return DiagramKind.C4
            }
            return DiagramKind.Unsupported
        }
        return DiagramKind.Unsupported
    }

    private static func isMermaidKeyword(line: String, keyword: String): Bool {
        if (!line.startsWith(keyword)) { return false }
        if (keyword.size == line.size) { return true }
        let c = line[keyword.size]
        return !((c >= b'a' && c <= b'z') || (c >= b'A' && c <= b'Z') || (c >= b'0' && c <= b'9') || c == b'_')
    }
    private static func isSwimlaneHeader(line: String): Bool {
        let keyword = "swimlane-beta"
        if (!line.startsWith(keyword)) { return false }
        if (line.size == keyword.size) { return true }
        let next = line[keyword.size]
        return next == b' ' || next == b'\t' || next == b';'
    }
}
