package mermaid4cj.parser

import std.collection.ArrayList
import mermaid4cj.core.*
import mermaid4cj.core.mermaidNormalizeHtmlFragment

internal func mindmapUtf16Length(text: String): Int64 {
    var count: Int64 = 0
    for (rune in text.runes()) {
        count += if (UInt32(rune) > 0xFFFF) {
            2
        } else {
            1
        }
    }
    return count
}

internal func mindmapShape(start: String, end: String): MindmapNodeShape {
    return match (start) {
        case "[" => MindmapNodeShape.Square
        case "(" =>
            if (end == ")") {
                MindmapNodeShape.Rounded
            } else {
                MindmapNodeShape.Cloud
            }
        case "((" => MindmapNodeShape.Circle
        case ")" => MindmapNodeShape.Cloud
        case "))" => MindmapNodeShape.Bang
        case "{{" => MindmapNodeShape.Hexagon
        case _ => MindmapNodeShape.Default
    }
}

internal class MindmapDbBuilder {
    let context: MermaidSourceContext
    let nodes = ArrayList<MindmapNode>()
    let messages = ArrayList<MermaidDiagnostic>()
    private let nodeWidth: Float64
    private let nodePadding: Float64
    private let preserveLinkTarget: Bool
    private let ancestors = ArrayList<Int64>()
    private var baseLevel: ?Int64 = None
    private var ordinal: Int64 = 0
    private var sourceOrder: Int64 = 0
    var failed = false
    MindmapDbBuilder(context: MermaidSourceContext) {
        this.context = context
        let config = context.config
        nodeWidth = config.mindmap.maxNodeWidth ?? 200.0
        nodePadding = config.mindmap.padding ?? 10.0
        let html = config.htmlLabels ?? config.flowchart.htmlLabels ?? true
        let security = config.securityLevel ?? "strict"
        preserveLinkTarget = html && (security == "strict" || security == "antiscript" || security == "sandbox")
    }
    func diagnostic(code: String, message: String, span: MermaidSourceSpan, error: Bool): Unit {
        messages.add(MermaidDiagnostic(code, message, span, if (error) {
            MermaidDiagnosticSeverity.Error
        } else {
            MermaidDiagnosticSeverity.Warning
        }))
        if (error) {
            failed = true
        }
    }
    func sanitize(text: String): String {
        return mermaidNormalizeHtmlFragment(text, preserveLinkTarget: preserveLinkTarget)
    }
    func addNode(rawLevel: Int64, rawId: String, rawLabel: String, shape: MindmapNodeShape,
        sourceSpan!: ?MermaidSourceSpan = None, idSpan!: ?MermaidSourceSpan = None,
        labelSpan!: ?MermaidSourceSpan = None, shapeSpan!: ?MermaidSourceSpan = None): Unit {
        let first = nodes.isEmpty()
        if (first) {
            baseLevel = Some(rawLevel)
        }
        let level = if (first) {
            0
        } else {
            rawLevel - baseLevel.getOrThrow()
        }
        let nodeOrdinal = ordinal;
        ordinal++
        let order = sourceOrder;
        sourceOrder++
        let parent = parentIndexAt(level)
        let label = sanitize(rawLabel)
        if (!first && parent < 0) {
            let message = "There can be only one mindmap root. No parent could be found for (\"${label}\")"
            if (let Some(origin) <- sourceSpan) {
                diagnostic("mindmap.root", message, origin, true)
            } else {
                throw IllegalArgumentException(message)
            }
            return
        }
        var padding = nodePadding
        match (shape) {
            case MindmapNodeShape.Square | MindmapNodeShape.Rounded | MindmapNodeShape.Hexagon => padding *= 2.0
            case _ => ()
        }
        while (!ancestors.isEmpty() && nodes[ancestors[ancestors.size - 1]].level >= level) {
            ancestors.remove(at: ancestors.size - 1)
        }
        nodes.add(
            MindmapNode(sanitize(rawId), label, level, parent, shape: shape, ordinal: Some(nodeOrdinal),
                sourceOrder: sourceSpan.map({_ => order}), width: nodeWidth, padding: padding, sourceSpan: sourceSpan,
                idSpan: idSpan, labelSpan: labelSpan, shapeSpan: shapeSpan))
        ancestors.add(nodes.size - 1)
    }
    func decorate(kind: MindmapDecorationKind, rawValue: String, span!: ?MermaidSourceSpan = None): Unit {
        let order = sourceOrder;
        sourceOrder++
        if (rawValue.isEmpty()) {
            return
        }
        let icon = match (kind) {
            case MindmapDecorationKind.Icon => true;
            case _ => false
        }
        if (nodes.isEmpty()) {
            let message = if (icon) {
                "Mindmap icon has no preceding node"
            } else {
                "Mindmap class has no preceding node"
            }
            if (let Some(origin) <- span) {
                diagnostic("mindmap.decoration", message, origin, true)
            } else {
                throw IllegalArgumentException(message)
            }
            return
        }
        let node = nodes[nodes.size - 1];
        let value = sanitize(rawValue)
        if (let Some(origin) <- span) {
            node.decorate(kind, value, origin, order)
        } else {
            if (icon) {
                node.setIcon(Some(value))
            } else {
                node.setClass(Some(value))
            }
        }
    }
    private func parentIndexAt(level: Int64): Int64 {
        var low: Int64 = 0;
        var high = ancestors.size
        while (low < high) {
            let middle = low + (high - low) / 2
            if (nodes[ancestors[middle]].level < level) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return if (low == 0) {
            -1
        } else {
            ancestors[low - 1]
        }
    }
    func getParent(level: Int64): ?MindmapNode {
        let index = parentIndexAt(level)
        return if (index < 0) {
            None<MindmapNode>
        } else {
            Some(nodes[index])
        }
    }
    func materialize(): MindmapDiagram {
        let diagram = MindmapDiagram(context.body, nodes: nodes)
        diagram.materializeSections()
        return diagram
    }
    private func addParsedNode(level: Int64, cell: MindmapGrammarCell): Unit {
        addNode(level, cell.nodeId, cell.nodeLabel, cell.shape, sourceSpan: Some(cell.span), idSpan: cell.idSpan,
            labelSpan: cell.labelSpan, shapeSpan: cell.shapeSpan)
    }
    func reduce(rule: Int64, c: Array<MindmapGrammarCell>, span: MermaidSourceSpan): MindmapGrammarCell {
        match (rule) {
            case 15 => addParsedNode(mindmapUtf16Length(c[0].text), c[1])
            case 16 => decorate(MindmapDecorationKind.Icon, c[1].text, span: Some(c[1].declarationSpan ?? c[1].span))
            case 17 => decorate(MindmapDecorationKind.Class, c[1].text, span: Some(c[1].declarationSpan ?? c[1].span))
            case 19 => addParsedNode(0, c[0])
            case 20 => decorate(MindmapDecorationKind.Icon, c[0].text, span: Some(c[0].declarationSpan ?? c[0].span))
            case 21 => decorate(MindmapDecorationKind.Class, c[0].text, span: Some(c[0].declarationSpan ?? c[0].span))
            case 25 => return MindmapGrammarCell(c[1].text, span, nodeId: c[1].text, nodeLabel: c[1].text,
                shape: mindmapShape(c[0].text, c[2].text), idSpan: Some(c[1].span), labelSpan: Some(c[1].span),
                shapeSpan: Some(span))
            case 26 => return MindmapGrammarCell(c[0].text, span, nodeId: c[0].text, nodeLabel: c[0].text,
                idSpan: Some(c[0].span), labelSpan: Some(c[0].span))
            case 27 => return MindmapGrammarCell(c[0].text, span, nodeId: c[0].text, nodeLabel: c[2].text,
                shape: mindmapShape(c[1].text, c[3].text), idSpan: Some(c[0].span), labelSpan: Some(c[2].span),
                shapeSpan: Some(span))
            case _ => ()
        }
        return if (c.isEmpty()) {
            MindmapGrammarCell("", span)
        } else {
            c[0]
        }
    }
    func finish(bodyParsed!: Bool = true): MindmapParseResult {
        let diagram = MindmapDiagram(context.body, nodes: nodes)
        return MindmapParseResult(diagram, context: Some(context.withEdgeCount(diagram.edgeCount)),
            bodyDiagnostics: messages.toArray(), bodyParsed: bodyParsed)
    }
}
