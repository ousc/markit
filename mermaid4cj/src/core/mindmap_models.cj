package mermaid4cj.core

import std.collection.ArrayList

public enum MindmapNodeShape {
    Default | Square | Rounded | Circle | Bang | Cloud | Hexagon
}
// Fixed MindmapDB.assignSections uses index % (svgDraw.MAX_SECTIONS - 1), MAX_SECTIONS=12.
private let mindmapDbSectionModulo: Int64 = 11

public enum MindmapDecorationKind {
    Icon | Class
}
// Source history only. It is never an alternative effective icon/class value.
public class MindmapDecoration {
    public MindmapDecoration(public let kind: MindmapDecorationKind, public let sourceSpan: MermaidSourceSpan,
        public let order: Int64) {}
}

public class MindmapNode {
    public let id: String
    public let label: String
    public let level: Int64
    public let parentIndex: Int64
    public let shape: MindmapNodeShape
    public let ordinal: ?Int64
    public let sourceOrder: ?Int64
    public var width: Float64
    public var padding: Float64
    public var section: ?Int64
    public var height: ?Float64
    public var x: ?Float64
    public var y: ?Float64
    public let sourceSpan: ?MermaidSourceSpan
    public let idSpan: ?MermaidSourceSpan
    public let labelSpan: ?MermaidSourceSpan
    public let shapeSpan: ?MermaidSourceSpan
    private var currentIcon: ?String
    private var currentClass: ?String
    private var iconBinding: ?MermaidSourceSpan = None
    private var classBinding: ?MermaidSourceSpan = None
    private let declarations = ArrayList<MindmapDecoration>()
    public init(id: String, label: String, level: Int64, parentIndex: Int64,
        shape!: MindmapNodeShape = MindmapNodeShape.Default, icon!: String = "", className!: String = "",
        ordinal!: ?Int64 = None, sourceOrder!: ?Int64 = None, width!: Float64 = 200.0, padding!: Float64 = 10.0,
        section!: ?Int64 = None, height!: ?Float64 = None, x!: ?Float64 = None, y!: ?Float64 = None,
        sourceSpan!: ?MermaidSourceSpan = None, idSpan!: ?MermaidSourceSpan = None,
        labelSpan!: ?MermaidSourceSpan = None, shapeSpan!: ?MermaidSourceSpan = None) {
        this.id = id
        this.label = label
        this.level = level
        this.parentIndex = parentIndex
        this.shape = shape
        this.ordinal = ordinal
        this.sourceOrder = sourceOrder
        this.width = width
        this.padding = padding
        this.section = section
        this.height = height
        this.x = x
        this.y = y
        this.sourceSpan = sourceSpan
        this.idSpan = idSpan
        this.labelSpan = labelSpan
        this.shapeSpan = shapeSpan
        currentIcon = if (icon.isEmpty()) {
            None<String>
        } else {
            Some(icon)
        }
        currentClass = if (className.isEmpty()) {
            None<String>
        } else {
            Some(className)
        }
    }
    public prop nodeId: String {
        get() {
            return id
        }
    }
    public prop icon: String {
        get() {
            return currentIcon ?? ""
        }
    }
    public prop className: String {
        get() {
            return currentClass ?? ""
        }
    }
    public prop iconValue: ?String {
        get() {
            return currentIcon
        }
    }
    public prop classValue: ?String {
        get() {
            return currentClass
        }
    }
    public prop iconSpan: ?MermaidSourceSpan {
        get() {
            return iconBinding
        }
    }
    public prop classSpan: ?MermaidSourceSpan {
        get() {
            return classBinding
        }
    }
    public prop decorations: Array<MindmapDecoration> {
        get() {
            return declarations.toArray()
        }
    }
    public prop isRoot: Bool {
        get() {
            return parentIndex < 0
        }
    }
    public func setIcon(value: ?String): Unit {
        currentIcon = value
        iconBinding = None
    }
    public func setClass(value: ?String): Unit {
        currentClass = value
        classBinding = None
    }
    protected func decorate(kind: MindmapDecorationKind, value: String, span: MermaidSourceSpan, order: Int64): Unit {
        declarations.add(MindmapDecoration(kind, span, order))
        match (kind) {
            case MindmapDecorationKind.Icon =>
                currentIcon = Some(value)
                iconBinding = Some(span)
            case MindmapDecorationKind.Class =>
                currentClass = Some(value)
                classBinding = Some(span)
        }
    }
}

public class MindmapDiagram {
    public MindmapDiagram(public let source: String,
        public let nodes!: ArrayList<MindmapNode> = ArrayList<MindmapNode>()) {}
    public func withSource(source: String): MindmapDiagram {
        return MindmapDiagram(source, nodes: nodes)
    }
    public func childrenOf(index: Int64): Array<MindmapNode> {
        let children = ArrayList<MindmapNode>()
        for (node in nodes) {
            if (node.parentIndex == index) {
                children.add(node)
            }
        }
        return children.toArray()
    }
    public prop edgeCount: Int64 {
        get() {
            var count: Int64 = 0;
            for (node in nodes) {
                if (node.parentIndex >= 0) {
                    count++
                }
            };
            return count
        }
    }
    // Explicit DB materialization has the same observable section side effect
    // as fixed getData(). No parallel tree or synchronized section cache exists.
    protected func materializeSections(): Unit {
        for (index in 0..nodes.size) {
            nodes[index].section = sectionOf(index)
        }
    }
    public func sectionOf(index: Int64): ?Int64 {
        if (index < 0 || index >= nodes.size || nodes[index].parentIndex < 0) {
            return None<Int64>
        }
        var child = index;
        var remaining = nodes.size
        while (remaining > 0) {
            let parent = nodes[child].parentIndex
            if (parent < 0 || parent >= nodes.size) {
                return None<Int64>
            }
            if (nodes[parent].parentIndex < 0) {
                var sibling: Int64 = 0
                for (at in 0..child) {
                    if (nodes[at].parentIndex == parent) {
                        sibling++
                    }
                }
                // Fixed MindmapDB.assignSections;svgDraw.ts MAX_SECTIONS=12.
                return Some(sibling % mindmapDbSectionModulo)
            }
            child = parent
            remaining--
        }
        return None<Int64>
    }
}

public class MindmapParseResult {
    public let diagram: MindmapDiagram
    public let diagnostics: Array<String>
    public let context: MermaidSourceContext
    private let bodyMessages: Array<MermaidDiagnostic>
    private let legacyCount: Int64
    protected let bodyParsed: Bool
    public MindmapParseResult(diagram: MindmapDiagram, diagnostics!: Array<String> = [],
        context!: ?MermaidSourceContext = None, bodyDiagnostics!: Array<MermaidDiagnostic> = [],
        bodyParsed!: Bool = true) {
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
                    .startByte && previous.span.endByte == message.span.endByte && mindmapSameSeverity(
                    previous.severity, message.severity)) {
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
                        .endByte && mindmapSameSeverity(previous.severity, message.severity)) {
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
    public func rebind(context: MermaidSourceContext): MindmapParseResult {
        let rebound = context.withMetadata(this.context.metadata).withEdgeCount(diagram.edgeCount)
        return MindmapParseResult(diagram.withSource(rebound.body), diagnostics: legacyInputMessages(),
            context: Some(rebound), bodyDiagnostics: bodyMessages, bodyParsed: bodyParsed)
    }
}

internal func mindmapSameSeverity(a: MermaidDiagnosticSeverity, b: MermaidDiagnosticSeverity): Bool {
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
