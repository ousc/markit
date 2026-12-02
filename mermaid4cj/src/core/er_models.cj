package mermaid4cj.core

import std.collection.ArrayList

public enum ErDirection {
    TB | BT | LR | RL
}

public enum ErCardinality {
    ZeroOrOne | ExactlyOne | ZeroOrMore | OneOrMore | MdParent
}

public enum ErLabelKind {
    Text | StringLabel | Markdown
}

public class ErAttribute {
    public let attributeType: String
    public let name: String
    public let keys: ArrayList<String>
    public let comment: String
    public let sourceSpan: ?MermaidSourceSpan
    public let typeSpan: ?MermaidSourceSpan
    public let nameSpan: ?MermaidSourceSpan
    public let commentSpan: ?MermaidSourceSpan
    public ErAttribute(attributeType: String, name: String, key!: String = "", comment!: String = "",
        keys!: ?ArrayList<String> = None, sourceSpan!: ?MermaidSourceSpan = None, typeSpan!: ?MermaidSourceSpan = None,
        nameSpan!: ?MermaidSourceSpan = None, commentSpan!: ?MermaidSourceSpan = None) {
        this.attributeType = attributeType
        this.name = name
        this.comment = comment
        this.keys = if (let Some(values) <- keys) {
            values
        } else {
            let values = ArrayList<String>();
            if (!key.isEmpty()) {
                values.add(key)
            };
            values
        }
        this.sourceSpan = sourceSpan
        this.typeSpan = typeSpan
        this.nameSpan = nameSpan
        this.commentSpan = commentSpan
    }
    // One effective key container; legacy constructor text remains verbatim as one entry.
    public prop key: String {
        get() {
            let text = StringBuilder();
            for (i in 0..keys.size) {
                if (i > 0) {
                    text.append(",")
                };
                text.append(keys[i])
            };
            return text.toString()
        }
    }
}

public class ErEntity {
    public let id: String
    public let dbId: String
    public var alias: String
    public let attributes: ArrayList<ErAttribute>
    public var cssClasses: String
    public let cssStyles: ArrayList<String>
    public let sourceSpan: ?MermaidSourceSpan
    public var aliasSpan: ?MermaidSourceSpan
    public ErEntity(id: String, label!: String = "", attributes!: ArrayList<ErAttribute> = ArrayList<ErAttribute>(),
        dbId!: ?String = None, cssClasses!: String = "default", cssStyles!: ArrayList<String> = ArrayList<String>(),
        sourceSpan!: ?MermaidSourceSpan = None, aliasSpan!: ?MermaidSourceSpan = None) {
        this.id = id
        this.dbId = dbId ?? id
        this.alias = label
        this.attributes = attributes
        this.cssClasses = cssClasses
        this.cssStyles = cssStyles
        this.sourceSpan = sourceSpan
        this.aliasSpan = aliasSpan
    }
    // The alias and public attribute/style containers remain the only effective facts.
    public prop label: String {
        get() {
            return if (alias.isEmpty()) {
                id
            } else {
                alias
            }
        }
    }
    public prop labelKind: ErLabelKind {
        get() {
            return ErLabelKind.Markdown
        }
    }
}

public class ErRelationship {
    public ErRelationship(
        public let source: String,
        public let target: String,
        public let label: String,
        public let sourceCardinality: ErCardinality,
        public let targetCardinality: ErCardinality,
        public let identifying: Bool,
        public let token: String,
        public let sourceDbId!: ?String = None,
        public let targetDbId!: ?String = None,
        public let sourceSpan!: ?MermaidSourceSpan = None,
        public let targetSpan!: ?MermaidSourceSpan = None,
        public let labelSpan!: ?MermaidSourceSpan = None,
        public let specificationSpan!: ?MermaidSourceSpan = None,
        public let statementSpan!: ?MermaidSourceSpan = None
    ) {}
    public prop entityA: String {
        get() {
            return sourceDbId ?? source
        }
    }
    public prop entityB: String {
        get() {
            return targetDbId ?? target
        }
    }
    public prop labelKind: ErLabelKind {
        get() {
            return ErLabelKind.Markdown
        }
    }
}

public class ErStyleDefinition {
    public ErStyleDefinition(public let id: String, public let styles!: ArrayList<String> = ArrayList<String>(),
        public let textStyles!: ArrayList<String> = ArrayList<String>(),
        public let sourceSpan!: ?MermaidSourceSpan = None) {}
}

public enum ErStyleTarget {
    EntityOrGroup | ClassDefinition
}

public class ErStyleDeclaration {
    public ErStyleDeclaration(public let target: ErStyleTarget, public let ids: Array<String>,
        public let declarations: Array<String>, public let sourceSpan: MermaidSourceSpan, public let order: Int64) {}
}

public class ErClassAssignment {
    public ErClassAssignment(public let ids: Array<String>, public let classes: Array<String>,
        public let sourceSpan: MermaidSourceSpan, public let order: Int64) {}
}

public class ErSubgraph {
    public ErSubgraph(public let id: String, public let title: String,
        public let members!: ArrayList<String> = ArrayList<String>(), public var direction!: ?ErDirection = None,
        public let classes!: ArrayList<String> = ArrayList<String>(),
        public let cssStyles!: ArrayList<String> = ArrayList<String>(),
        public let sourceSpan!: ?MermaidSourceSpan = None, public let titleSpan!: ?MermaidSourceSpan = None,
        public let declarationIndex!: Int64 = 0, public let labelKind!: ErLabelKind = ErLabelKind.Markdown) {}
}

public class ErDiagram {
    public ErDiagram(
        public let source: String,
        public let title!: ?String = None,
        public let direction!: ErDirection = ErDirection.TB,
        public let entities!: ArrayList<ErEntity> = ArrayList<ErEntity>(),
        public let relationships!: ArrayList<ErRelationship> = ArrayList<ErRelationship>(),
        public let subgraphs!: ArrayList<ErSubgraph> = ArrayList<ErSubgraph>(),
        public let classes!: ArrayList<ErStyleDefinition> = ArrayList<ErStyleDefinition>(),
        public let styleDeclarations!: ArrayList<ErStyleDeclaration> = ArrayList<ErStyleDeclaration>(),
        public let classAssignments!: ArrayList<ErClassAssignment> = ArrayList<ErClassAssignment>(),
        public let directionDeclared!: Bool = false
    ) {}
    public func withSource(value: String): ErDiagram {
        return ErDiagram(value, title: title, direction: direction, entities: entities, relationships: relationships,
            subgraphs: subgraphs, classes: classes, styleDeclarations: styleDeclarations,
            classAssignments: classAssignments, directionDeclared: directionDeclared)
    }
    public func parentOf(id: String): ?String {
        var parent: ?String = None
        var i = subgraphs.size
        while (i > 0) {
            i--;
            for (member in subgraphs[i].members) {
                if (member == id) {
                    parent = Some(subgraphs[i].id)
                }
            }
        }
        return parent
    }
    public func isVisibleEntity(entity: ErEntity): Bool {
        for (group in subgraphs) {
            if (group.id == entity.id) {
                return false
            }
        };
        return true
    }
    public func compiledDeclarations(classNames: Array<String>): Array<String> {
        let out = ArrayList<String>()
        for (name in classNames) {
            for (definition in classes) {
                if (definition.id == name) {
                    for (raw in definition.styles) {
                        out.add(erCompiledStyleTrim(raw))
                    }
                    for (raw in definition.textStyles) {
                        out.add(erCompiledStyleTrim(raw))
                    }
                    break
                }
            }
        }
        return out.toArray()
    }
}

public class ErParseResult {
    public let diagram: ErDiagram
    public let diagnostics: Array<String>
    public let context: MermaidSourceContext
    private let bodyMessages: Array<MermaidDiagnostic>
    private let legacyCount: Int64
    protected let bodyParsed: Bool
    public ErParseResult(diagram: ErDiagram, diagnostics!: Array<String> = [], context!: ?MermaidSourceContext = None,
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
                    .startByte && previous.span.endByte == message.span.endByte && erSameSeverity(previous.severity,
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
                        .endByte && erSameSeverity(previous.severity, message.severity)) {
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
    public func rebind(context: MermaidSourceContext): ErParseResult {
        let rebound = context.withMetadata(this.context.metadata).withEdgeCount(diagram.relationships.size)
        return ErParseResult(diagram.withSource(rebound.body), diagnostics: legacyInputMessages(),
            context: Some(rebound), bodyDiagnostics: bodyMessages, bodyParsed: bodyParsed)
    }
}

internal func erSameSeverity(a: MermaidDiagnosticSeverity, b: MermaidDiagnosticSeverity): Bool {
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

// JS String.trim used by ErDB.getCompiledStyles, without CSS interpretation.
private func erCompiledStyleTrim(value: String): String {
    let points = value.toRuneArray();
    var first: Int64 = 0;
    var last = points.size
    while (first < last && erCompiledStyleSpace(UInt32(points[first]))) {
        first++
    }
    while (last > first && erCompiledStyleSpace(UInt32(points[last - 1]))) {
        last--
    }
    return String(points[first..last])
}

private func erCompiledStyleSpace(value: UInt32): Bool {
    return value == 0x09 || value == 0x0A || value == 0x0B || value == 0x0C || value == 0x0D || value == 0x20 ||
        value == 0xA0 || value == 0x1680 || (value >= 0x2000 && value <= 0x200A) || value == 0x2028 || value == 0x2029 ||
        value == 0x202F || value == 0x205F || value == 0x3000 || value == 0xFEFF
}
