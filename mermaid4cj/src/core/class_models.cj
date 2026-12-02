package mermaid4cj.core

import std.collection.ArrayList

public enum ClassRelationType {
    Inheritance | Composition | Aggregation | Association | Link | Dependency | Realization | DashedLink | Lollipop
}

// text is the visible semantic text. dbText is the fixed upstream escaped producer
// value; rawText is its sanitized input, not the author's original bytes.
public class ClassMember {
    private let manualText: String
    public let isMethod: Bool
    public let id: ?String
    public let visibility: String
    public let classifier: String
    public let parameters: ?String
    public let returnType: ?String
    public let rawText: String
    public let sourceSpan: ?MermaidSourceSpan
    public ClassMember(text: String, isMethod: Bool, id!: ?String = None, visibility!: String = "",
        classifier!: String = "", parameters!: ?String = None, returnType!: ?String = None, rawText!: ?String = None,
        sourceSpan!: ?MermaidSourceSpan = None) {
        this.manualText = text
        this.isMethod = isMethod
        this.id = id
        this.visibility = visibility
        this.classifier = classifier
        this.parameters = parameters
        this.returnType = returnType
        this.rawText = rawText ?? text
        this.sourceSpan = sourceSpan
    }
    public prop text: String {
        get() {
            if (let Some(name) <- id) {
                var result = visibility + classGenericTypes(name)
                if (isMethod) {
                    result += "(" + classGenericTypes(classMemberTrimJs(parameters ?? "")) + ")"
                    if (let Some(returns) <- returnType) {
                        if (!returns.isEmpty()) {
                            result += " : " + classGenericTypes(returns)
                        }
                    }
                }
                return classMemberTrimJs(result)
            };
            return manualText
        }
    }
    public prop displayText: String {
        get() {
            return text
        }
    }
    public prop dbText: String {
        get() {
            if (let Some(name) <- id) {
                var result = (if (visibility.isEmpty()) {
                    ""
                } else {
                    "\\" + visibility
                }) + classGenericTypes(name)
                if (isMethod) {
                    result += "(" + classGenericTypes(parameters ?? "") + ")"
                    if (let Some(returns) <- returnType) {
                        if (!returns.isEmpty()) {
                            result += " : " + classGenericTypes(returns)
                        }
                    }
                }
                result = classEscapeGenericText(result)
                if (result.startsWith("\\&lt;")) {
                    result = "~" + result[5..]
                }
                return result
            };
            return manualText
        }
    }
    public prop cssStyle: String {
        get() {
            return match (classifier) {
                case "*" => "font-style:italic;";
                case "$" => "text-decoration:underline;";
                case _ => ""
            }
        }
    }
}

public class ClassCallback {
    public ClassCallback(public let name: String, public let arguments: Array<String>,
        public let rawArguments!: ?String = None, public let sourceSpan!: ?MermaidSourceSpan = None) {}
}

public class ClassStyleDefinition {
    public let id: String
    public let styles: ArrayList<String>
    public let textStyles: ArrayList<String>
    public let sourceSpans: ArrayList<MermaidSourceSpan>
    public ClassStyleDefinition(id: String, styles!: ArrayList<String> = ArrayList<String>(),
        textStyles!: ArrayList<String> = ArrayList<String>(),
        sourceSpans!: ArrayList<MermaidSourceSpan> = ArrayList<MermaidSourceSpan>()) {
        this.id = id
        this.styles = styles
        this.textStyles = textStyles
        this.sourceSpans = sourceSpans
    }
}

public class ClassDef {
    public let id: String
    public var label: String
    public var namespaceId: ?String
    public let genericType: ?String
    public let members: ArrayList<ClassMember>
    public let annotations: ArrayList<String>
    private var labelProducer: Bool
    public var cssClasses: String
    public let styles: ArrayList<String>
    public var link: ?String
    public var linkTarget: ?String
    public var tooltip: ?String
    public var haveCallback: ?Bool
    public let callbacks: ArrayList<ClassCallback>
    public let sourceSpans: ArrayList<MermaidSourceSpan>
    public ClassDef(id: String, label!: String = "", annotation!: ?String = None, namespaceId!: ?String = None,
        genericType!: ?String = None, members!: ArrayList<ClassMember> = ArrayList<ClassMember>(),
        annotations!: ArrayList<String> = ArrayList<String>(), cssClasses!: String = "default",
        styles!: ArrayList<String> = ArrayList<String>(), link!: ?String = None, linkTarget!: ?String = None,
        tooltip!: ?String = None, haveCallback!: ?Bool = None,
        callbacks!: ArrayList<ClassCallback> = ArrayList<ClassCallback>(),
        sourceSpans!: ArrayList<MermaidSourceSpan> = ArrayList<MermaidSourceSpan>()) {
        this.id = id
        this.label = if (label.isEmpty()) {
            id
        } else {
            label
        };
        this.namespaceId = namespaceId
        this.genericType = genericType
        this.members = members
        this.annotations = annotations
        if (let Some(value) <- annotation) {
            this.annotations.add(value)
        }
        this.labelProducer = !label.isEmpty()
        this.cssClasses = cssClasses
        this.styles = styles
        this.link = link
        this.linkTarget = linkTarget
        this.tooltip = tooltip
        this.haveCallback = haveCallback
        this.callbacks = callbacks
        this.sourceSpans = sourceSpans
    }
    protected func assignLabel(value: String): Unit {
        label = value
        labelProducer = true
    }
    public prop dbText: String {
        get() {
            return label + (if (genericType.isSome() && !genericType.getOrThrow().isEmpty()) {
                if (labelProducer) {
                    "<" + genericType.getOrThrow() + ">"
                } else {
                    "&lt;" + genericType.getOrThrow() + "&gt;"
                }
            } else {
                ""
            })
        }
    }
    public prop annotation: ?String {
        get() {
            return if (annotations.isEmpty()) {
                None<String>
            } else {
                Some(annotations[0])
            }
        }
    }
    public prop dbType: String {
        get() {
            return genericType ?? ""
        }
    }
    public prop genericDisplayType: String {
        get() {
            return classGenericTypes(genericType ?? "")
        }
    }
    public prop attributes: Array<ClassMember> {
        get() {
            let result = ArrayList<ClassMember>();
            for (item in members) {
                if (!item.isMethod) {
                    result.add(item)
                }
            };
            return result.toArray()
        }
    }
    public prop methods: Array<ClassMember> {
        get() {
            let result = ArrayList<ClassMember>();
            for (item in members) {
                if (item.isMethod) {
                    result.add(item)
                }
            };
            return result.toArray()
        }
    }
}

public class ClassNamespace {
    public let id: String
    public var label: String
    public var parentId: ?String
    public var explicit: Bool
    public let classIds: ArrayList<String>
    public let noteIds: ArrayList<String>
    public let childIds: ArrayList<String>
    public let sourceSpans: ArrayList<MermaidSourceSpan>
    public ClassNamespace(id: String, label!: String = "", parentId!: ?String = None, explicit!: Bool = true,
        classIds!: ArrayList<String> = ArrayList<String>(), noteIds!: ArrayList<String> = ArrayList<String>(),
        childIds!: ArrayList<String> = ArrayList<String>(),
        sourceSpans!: ArrayList<MermaidSourceSpan> = ArrayList<MermaidSourceSpan>()) {
        this.id = id
        this.label = if (label.isEmpty()) {
            id
        } else {
            label
        };
        this.parentId = parentId
        this.explicit = explicit
        this.classIds = classIds
        this.noteIds = noteIds
        this.childIds = childIds
        this.sourceSpans = sourceSpans
    }
}

public class ClassRelation {
    public let source: String
    public let target: String
    public let token: String
    public let relationType: ClassRelationType
    public let startMarker: String
    public let endMarker: String
    public let dashed: Bool
    public let startCardinality: String
    public let endCardinality: String
    public let sourceSpan: ?MermaidSourceSpan
    public let title: ?String
    public ClassRelation(source: String, target: String, token: String, relationType: ClassRelationType,
        label!: String = "", startMarker!: String = "", endMarker!: String = "", dashed!: Bool = false,
        startCardinality!: String = "none", endCardinality!: String = "none", sourceSpan!: ?MermaidSourceSpan = None,
        title!: ?String = None) {
        this.source = source
        this.target = target
        this.token = token
        this.relationType = relationType
        this.startMarker = startMarker
        this.endMarker = endMarker
        this.dashed = dashed
        this.startCardinality = startCardinality
        this.endCardinality = endCardinality
        this.sourceSpan = sourceSpan
        this.title = if (title.isSome()) {
            title
        } else {
            if (label.isEmpty()) {
                None<String>
            } else {
                Some(label)
            }
        }
    }
    public prop label: String {
        get() {
            return title ?? ""
        }
    }
    public prop dbStartMarker: String {
        get() {
            return classDbMarker(startMarker)
        }
    }
    public prop dbEndMarker: String {
        get() {
            return classDbMarker(endMarker)
        }
    }
}

public class ClassInterface {
    public ClassInterface(public let id: String, public let label: String, public let classId: String,
        public let sourceSpan!: ?MermaidSourceSpan = None) {}
}

public class ClassNote {
    public var namespaceId: ?String
    public let text: String
    public let classId: ?String
    public let id: ?String
    public let index: ?Int64
    public let sourceSpan: ?MermaidSourceSpan
    public ClassNote(text: String, classId!: ?String = None, id!: ?String = None, index!: ?Int64 = None,
        namespaceId!: ?String = None, sourceSpan!: ?MermaidSourceSpan = None) {
        this.text = text
        this.classId = classId
        this.id = id
        this.index = index
        this.namespaceId = namespaceId
        this.sourceSpan = sourceSpan
    }
}

public class ClassDiagram {
    public ClassDiagram(public let source: String, public let title!: ?String = None,
        public let classes!: ArrayList<ClassDef> = ArrayList<ClassDef>(),
        public let relations!: ArrayList<ClassRelation> = ArrayList<ClassRelation>(),
        public let namespaces!: ArrayList<ClassNamespace> = ArrayList<ClassNamespace>(),
        public let notes!: ArrayList<ClassNote> = ArrayList<ClassNote>(), public let direction!: String = "TB",
        public let interfaces!: ArrayList<ClassInterface> = ArrayList<ClassInterface>(),
        public let styleDefinitions!: ArrayList<ClassStyleDefinition> = ArrayList<ClassStyleDefinition>()) {}
    public prop edgeCount: Int64 {
        get() {
            var count = relations.size
            for (note in notes) {
                if (let Some(id) <- note.classId) {
                    for (node in classes) {
                        if (node.id == id) {
                            count++;
                            break
                        }
                    }
                }
            }
            return count
        }
    }
}

public class ClassParseResult {
    public let diagram: ClassDiagram
    public let diagnostics: Array<String>
    public let context: MermaidSourceContext
    private let bodyMessages: Array<MermaidDiagnostic>
    private let legacyCount: Int64
    protected let bodyParsed: Bool
    public ClassParseResult(diagram: ClassDiagram, diagnostics!: Array<String> = [],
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
                    .startByte && previous.span.endByte == message.span.endByte && classSameSeverity(previous.severity,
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
                        .endByte && classSameSeverity(previous.severity, message.severity)) {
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
    public func rebind(context: MermaidSourceContext): ClassParseResult {
        let rebound = context.withMetadata(this.context.metadata).withEdgeCount(diagram.edgeCount)
        return ClassParseResult(diagram, diagnostics: legacyInputMessages(), context: Some(rebound),
            bodyDiagnostics: bodyMessages, bodyParsed: bodyParsed)
    }
}

internal func classSameSeverity(a: MermaidDiagnosticSeverity, b: MermaidDiagnosticSeverity): Bool {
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
