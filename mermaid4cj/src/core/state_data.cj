package mermaid4cj.core

import std.collection.{ArrayList, HashMap}

public enum StateDataShape {
    Rect | RectWithTitle | Start | End | Group | Divider | Fork | Join | Choice | Note | NoteGroup
}

public enum StateDataType {
    Group | Node
}

public class StateDataNode {
    public StateDataNode(public let id: String, public let label: ?StateDescriptionValue,
        public let description: ?Array<String>, public let shape: ?StateDataShape, public let cssClasses: String,
        public let cssStyles: Array<String>, public let cssCompiledStyles: Array<String>, public let domId: String,
        public let direction: ?StateDirection, public let nodeType: ?StateDataType, public let isGroup: Bool,
        public let parentId: ?String, public let colorIndex: ?Int64, public let padding: ?Float64,
        public let rx: ?Float64, public let ry: ?Float64, public let look: String, public let labelType: ?String,
        public let position: ?String, public let centerLabel: ?Bool, public let wrappingWidth: ?Float64,
        public let minWidth: ?Float64, public let labelOrigins!: Array<?MermaidSourceSpan> = [],
        public let descriptionOrigins!: Array<?MermaidSourceSpan> = [], public let sourceNode!: ?StateNode = None,
        public let sourceNote!: ?StateNote = None) {}
}

public class StateDataEdge {
    public StateDataEdge(public let id: String, public let source: String, public let target: String,
        public let label: ?String, public let arrowhead: String, public let arrowTypeEnd: String,
        public let cssClasses: String, public let pattern: ?String, public let look: String,
        public let sourceTransition!: ?StateTransition = None, public let note!: ?StateNote = None) {}
}

public class StateDataView {
    public StateDataView(public let nodes: Array<StateDataNode>, public let edges: Array<StateDataEdge>,
        public let direction: StateDirection, public let diagnostics!: Array<MermaidDiagnostic> = [],
        public let unpositionedDiagnostics!: Array<(MermaidDiagnosticSeverity, String, String)> = []) {}
}

public class StateDbState {
    public StateDbState(public let id: String, public let kind: StateNodeKind, public let descriptions: Array<String>,
        public let document: ?StateScope, public let note: ?StateNote, public let classes: Array<String>,
        public let styles: Array<String>, public let textStyles: Array<String>,
        public let identityKind!: StateIdentityKind = StateIdentityKind.Author) {}
}

private func stateDataSpace(code: UInt32): Bool {
    return code == 0x09 || code == 0x0A || code == 0x0B || code == 0x0C || code == 0x0D || code == 0x20 || code == 0xA0 ||
        code == 0x1680 || (code >= 0x2000 && code <= 0x200A) || code == 0x2028 || code == 0x2029 || code == 0x202F ||
        code == 0x205F || code == 0x3000 || code == 0xFEFF
}

private func stateDataTrim(value: String): String {
    let runes = value.toRuneArray();
    var first: Int64 = 0;
    var last = runes.size
    while (first < last && stateDataSpace(UInt32(runes[first]))) {
        first++
    }
    while (last > first && stateDataSpace(UInt32(runes[last - 1]))) {
        last--
    }
    return String(runes[first..last])
}

private func stateDataSanitize(value: String, context: MermaidSourceContext): String {
    let config = context.config;
    let html = config.htmlLabels ?? config.flowchart.htmlLabels ?? true
    let security = config.securityLevel ?? "strict"
    return mermaidNormalizeHtmlFragment(value,
        preserveLinkTarget: html && (security == "strict" || security == "antiscript" || security == "sandbox"))
}

private func stateDataStrings(value: StateDescriptionValue): Array<String> {
    return match (value) {
        case StateDescriptionValue.Text(text) => [text];
        case StateDescriptionValue.Lines(lines) => lines
    }
}

private func stateDataTruthy(value: StateDescriptionValue): Bool {
    return match (value) {
        case StateDescriptionValue.Text(text) => !text.isEmpty()
        case StateDescriptionValue.Lines(_) => true
    }
}

private func stateDataLength(value: StateDescriptionValue): Int64 {
    return match (value) {
        case StateDescriptionValue.Text(text) =>
            let size = text.toRuneArray();
            var n: Int64 = 0;
            for (rune in size) {
                n += if (UInt32(rune) > 0xFFFF) {
                    2
                } else {
                    1
                }
            };
            n;
        case StateDescriptionValue.Lines(lines) => lines.size
    }
}

private func stateDataDescription(value: StateDescriptionValue, context: MermaidSourceContext): StateDescriptionValue {
    return match (value) {
        case StateDescriptionValue.Text(text) => StateDescriptionValue.Text(stateDataSanitize(text, context))
        case StateDescriptionValue.Lines(lines) =>
            let out = ArrayList<String>();
            for (text in lines) {
                out.add(stateDataSanitize(text, context))
            };
            StateDescriptionValue.Lines(out.toArray())
    }
}

protected func stateNotePositionValue(value: StateNotePosition): String {
    return match (value) {
        case StateNotePosition.Left => "left of";
        case StateNotePosition.Right => "right of";
        case StateNotePosition.SourceSpelling(raw) => raw
    }
}

private func stateDataClassNames(node: StateNode): String {
    if (let Some(facts) <- node.facts) {
        let out = StringBuilder();
        for (i in 0..facts.classes.size) {
            if (i > 0) {
                out.append(" ")
            };
            out.append(facts.classes[i])
        };
        return out.toString()
    };
    return ""
}

private func stateDataShape(kind: ?StateNodeKind, start: ?Bool): ?StateDataShape {
    if (let Some(kind) <- kind) {
        return Some(match (kind) {
            case StateNodeKind.State =>
                if (let Some(value) <- start) {
                    if (value) {
                        StateDataShape.Start
                    } else {
                        StateDataShape.End
                    }
                } else {
                    StateDataShape.Rect
                }
            case StateNodeKind.Start => StateDataShape.Start;
            case StateNodeKind.End => StateDataShape.End
            case StateNodeKind.Composite => StateDataShape.Group;
            case StateNodeKind.Fork => StateDataShape.Fork
            case StateNodeKind.Join => StateDataShape.Join;
            case StateNodeKind.Choice => StateDataShape.Choice;
            case StateNodeKind.Divider => StateDataShape.Divider
        })
    };
    return None<StateDataShape>
}

// Transient computed data only: never retained in StateDiagram as a second graph.
private class StateDataRecord {
    let id: String
    var sourceNode: ?StateNode = None
    var sourceNote: ?StateNote = None
    var label: ?StateDescriptionValue
    var origins: Array<?MermaidSourceSpan> = []
    var descriptionOrigins: Array<?MermaidSourceSpan> = []
    var description: ?Array<String> = None
    var shape: ?StateDataShape
    var cssClasses: String
    var styles: Array<String>
    var compiled: Array<String> = []
    var domId: String = ""
    var direction: ?StateDirection = None
    var nodeType: ?StateDataType = None
    var parentId: ?String = None
    var colorIndex: ?Int64 = None
    var padding: ?Float64 = Some(8.0)
    var rx: ?Float64 = Some(10.0)
    var ry: ?Float64 = Some(10.0)
    var labelType: ?String = Some("markdown")
    var position: ?String = None
    var centerLabel: ?Bool = Some(true)
    var hasParent = false
    var hasDirection = true
    var hasColorIndex = true
    var hasRadii = true
    var hasLabelType = true
    var hasPosition = false
    var hasCenterLabel = true
    StateDataRecord(id: String, label: ?StateDescriptionValue, shape: ?StateDataShape, classes: String,
        styles: Array<String>) {
        this.id = id
        this.label = label
        this.shape = shape
        cssClasses = classes
        this.styles = styles
    }
}

private class StateDataState {
    let id: String
    var description: StateDescriptionValue
    var origins: Array<?MermaidSourceSpan> = []
    var shape: ?StateDataShape
    var nodeType: ?StateDataType = None
    var direction: ?StateDirection = None
    var colorIndex: ?Int64 = None
    var classes: String
    let styles: Array<String>
    StateDataState(id: String, description: StateDescriptionValue, shape: ?StateDataShape, classes: String,
        styles: Array<String>) {
        this.id = id
        this.description = description
        this.shape = shape
        this.classes = classes
        this.styles = styles
    }
}

private class StateDataBuilder {
    let diagram: StateDiagram
    let context: MermaidSourceContext
    let records = ArrayList<StateDataRecord>()
    let states = HashMap<String, StateDataState>()
    let identities: StateIdentityView
    let recordById = HashMap<String, StateDataRecord>()
    let scopedDirections = HashMap<Int64, StateDirection>()
    let alternates = HashMap<Int64, Bool>()
    let edges = ArrayList<StateDataEdge>()
    let visitedDeclarations = ArrayList<StateDeclaration>()
    let visitedTransitions = ArrayList<StateTransition>()
    let colors = HashMap<String, ?Int64>()
    let diagnostics = ArrayList<MermaidDiagnostic>()
    let unpositioned = ArrayList<(MermaidDiagnosticSeverity, String, String)>()
    let auxiliaryIds: StateIdentityAllocator
    let noteGroups = HashMap<String, String>()
    let look: String
    var count: Int64 = 0
    var nextColor: Int64 = 0
    StateDataBuilder(diagram: StateDiagram, context: MermaidSourceContext) {
        this.diagram = diagram
        this.context = context
        look = context.config.state.look ?? context.config.look ?? "classic"
        identities = StateIdentityView(diagram)
        auxiliaryIds = identities.allocator
        for (value in diagram.directions) {
            scopedDirections[value.scope.index] = value.value
        }
        alternates[0] = false
        for (scope in diagram.scopes) {
            if (scope.index != 0) {
                alternates[scope.index] = !(if (let Some(parent) <- scope.parentIndex) {
                    alternates.get(parent) ?? false
                } else {
                    false
                })
            }
        }
    }
    func report(code: String, message: String, span: ?MermaidSourceSpan, error: Bool): Unit {
        let severity = if (error) {
            MermaidDiagnosticSeverity.Error
        } else {
            MermaidDiagnosticSeverity.Warning
        }
        if (let Some(origin) <- span) {
            diagnostics.add(MermaidDiagnostic(code, message, origin, severity))
        } else {
            unpositioned.add((severity, code, message))
        }
    }
    func findNode(declaration: StateDeclaration): ?StateNode {
        return identities.find(declaration.id, declaration.identityKind)
    }
    func registered(declaration: StateDeclaration): Bool {
        if (let Some(node) <- findNode(declaration)) {
            if (let Some(facts) <- node.facts) {
                for (current in facts.declarations) {
                    if (refEq(current, declaration)) {
                        return true
                    }
                }
            }
        }
        return false
    }
    func registered(transition: StateTransition): Bool {
        for (current in diagram.transitions) {
            if (refEq(current, transition)) {
                return true
            }
        };
        return false
    }
    func already(declaration: StateDeclaration): Bool {
        for (current in visitedDeclarations) {
            if (refEq(current, declaration)) {
                return true
            }
        };
        return false
    }
    func already(transition: StateTransition): Bool {
        for (current in visitedTransitions) {
            if (refEq(current, transition)) {
                return true
            }
        };
        return false
    }
    func compile(names: String): Array<String> {
        let out = ArrayList<String>();
        for (name in names.split(" ")) {
            for (definition in diagram.classes) {
                if (definition.id == name) {
                    for (value in definition.styles) {
                        out.add(value)
                    };
                    break
                }
            }
        };
        return out.toArray()
    }
    func insert(value: StateDataRecord): Unit {
        if (value.id.isEmpty() || value.id == "</join></fork>" || value.id == "</choice>") {
            return
        }
        value.compiled = compile(value.cssClasses)
        if (let Some(current) <- recordById.get(value.id)) {
            current.label = value.label
            current.sourceNode = value.sourceNode
            current.sourceNote = value.sourceNote
            current.origins = value.origins
            current.shape = value.shape
            current.cssClasses = value.cssClasses
            current.styles = value.styles
            current.compiled = value.compiled
            current.domId = value.domId
            current.nodeType = value.nodeType
            current.padding = value.padding
            if (value.hasDirection) {
                current.direction = value.direction
            };
            if (value.hasParent) {
                current.parentId = value.parentId
            }
            if (value.hasColorIndex) {
                current.colorIndex = value.colorIndex
            };
            if (value.hasRadii) {
                current.rx = value.rx
                current.ry = value.ry
            }
            if (value.hasLabelType) {
                current.labelType = value.labelType
            };
            if (value.hasPosition) {
                current.position = value.position
            }
            if (value.hasCenterLabel) {
                current.centerLabel = value.centerLabel
            };
            return
        };
        records.add(value);
        recordById[value.id] = value
    }
    func scopeOwner(scope: StateScope): ?String {
        return identities.owner(scope)
    }
    func domId(id: String, suffix!: String = ""): String {
        return "state-" + id + (if (suffix.isEmpty()) {
            ""
        } else {
            "----" + suffix
        }) + "-" + count.toString()
    }
    func color(id: String, divider: Bool, parent: ?String, userStyled: Bool): ?Int64 {
        if (divider) {
            if (let Some(parent) <- parent) {
                if (colors.contains(parent)) {
                    let inherited = colors[parent];
                    colors[id] = inherited
                    return inherited
                }
            }
        }
        let slot = nextColor;
        nextColor++;
        let value = if (userStyled) {
            None<Int64>
        } else {
            Some(slot)
        };
        colors[id] = value
        return value
    }
    func alternate(scope: StateScope): Bool {
        return alternates.get(scope.index) ?? false
    }
    func visit(node: StateNode, declaration: StateDeclaration): Unit {
        visitedDeclarations.add(declaration)
        let id = identities.display(node);
        let classNames = stateDataClassNames(node)
        let style = if (let Some(facts) <- node.facts) {
            facts.styles.toArray()
        } else {
            Array<String>()
        }
        let userStyled = !stateDataTrim(classNames).isEmpty() || !style.isEmpty()
        let state = if (let Some(found) <- states.get(id)) {
            found
        } else {
            let created = StateDataState(id, StateDescriptionValue.Text(stateDataSanitize(id, context)),
                stateDataShape(declaration.declaredKind, declaration.start), classNames + " statediagram-state", style)
            created.origins = [declaration.idSpan]
            states[id] = created
            created
        }
        if (let Some(value) <- declaration.description) {
            if (stateDataTruthy(value)) {
                let previous = state.description
                let added = ArrayList<?MermaidSourceSpan>();
                let sourceOrigins = declaration.descriptionSpans
                let supplied = stateDataStrings(value)
                for (i in 0..supplied.size) {
                    added.add(if (i < sourceOrigins.size) {
                        Some(sourceOrigins[i])
                    } else if (supplied.size == 1) {
                        declaration.descriptionSpan
                    } else {
                        None<MermaidSourceSpan>
                    })
                }
                match (previous) {
                    case StateDescriptionValue.Lines(lines) =>
                        let merged = ArrayList<String>();
                        for (text in lines) {
                            merged.add(text)
                        };
                        for (text in stateDataStrings(value)) {
                            merged.add(text)
                        }
                        let origins = ArrayList<?MermaidSourceSpan>();
                        for (origin in state.origins) {
                            origins.add(origin)
                        };
                        for (origin in added) {
                            origins.add(origin)
                        };
                        state.origins = origins.toArray()
                        state.shape = Some(StateDataShape.RectWithTitle)
                        state.description = StateDescriptionValue.Lines(merged.toArray())
                    case StateDescriptionValue.Text(text) =>
                        if (!text.isEmpty()) {
                            let merged = ArrayList<String>();
                            if (text != node.id) {
                                merged.add(text)
                            };
                            for (text in stateDataStrings(value)) {
                                merged.add(text)
                            }
                            let origins = ArrayList<?MermaidSourceSpan>();
                            if (text != node.id) {
                                for (origin in state.origins) {
                                    origins.add(origin)
                                }
                            };
                            for (origin in added) {
                                origins.add(origin)
                            };
                            state.origins = origins.toArray()
                            state.shape = Some(StateDataShape.RectWithTitle)
                            state.description = StateDescriptionValue.Lines(merged.toArray())
                        } else {
                            state.shape = Some(StateDataShape.Rect)
                            state.description = value
                            state.origins = added.toArray()
                        }
                }
                state.description = stateDataDescription(state.description, context)
            }
        }
        if (stateDataLength(state.description) == 1) {
            if (let Some(StateDataShape.RectWithTitle) <- state.shape) {
                state.shape = Some(if (state.nodeType.isSome()) {
                    StateDataShape.Group
                } else {
                    StateDataShape.Rect
                })
            }
        }
        if (state.nodeType.isNone()) {
            if (let Some(child) <- declaration.childScope) {
                state.nodeType = Some(StateDataType.Group)
                state.direction = Some(scopedDirections.get(child.index) ?? StateDirection.TB)
                let divider = match (declaration.declaredKind) {
                    case Some(StateNodeKind.Divider) => true;
                    case _ => false
                }
                state.shape = Some(if (divider) {
                    StateDataShape.Divider
                } else {
                    StateDataShape.Group
                })
                state.colorIndex = color(id, divider, scopeOwner(declaration.scope), userStyled)
                state.classes += " statediagram-cluster " + (if (alternate(declaration.scope)) {
                    "statediagram-cluster-alt"
                } else {
                    ""
                })
            }
        }
        let label = if (let Some(StateDataShape.Divider) <- state.shape) {
            StateDescriptionValue.Text("")
        } else {
            state.description
        }
        let data = StateDataRecord(id, Some(label), state.shape, state.classes, state.styles)
        data.origins = state.origins
        data.sourceNode = Some(node)
        data.direction = state.direction
        data.domId = domId(id)
        data.nodeType = state.nodeType
        data.colorIndex = state.colorIndex
        if (let Some(parent) <- scopeOwner(declaration.scope)) {
            data.parentId = Some(parent)
            data.hasParent = true
        }
        if (let Some(note) <- declaration.note) {
            let position = stateNotePositionValue(note.position)
            let noteId = auxiliaryIds.allocate(id + "----note-" + count.toString())
            let parentId = if (let Some(value) <- noteGroups.get(id)) {
                value
            } else {
                let value = auxiliaryIds.allocate(id + "----parent");
                noteGroups[id] = value
                value
            }
            let label = Some(StateDescriptionValue.Text(note.text))
            let noteData = StateDataRecord(noteId, label, Some(StateDataShape.Note), "statediagram-note", [])
            noteData.origins = [note.textSpan]
            noteData.sourceNode = Some(node)
            noteData.sourceNote = Some(note)
            noteData.domId = domId(id, suffix: "note")
            noteData.nodeType = Some(StateDataType.Node)
            noteData.padding = context.config.flowchart.padding
            noteData.position = Some(position)
            noteData.hasPosition = true
            noteData.parentId = Some(parentId)
            noteData.hasParent = true
            noteData.hasDirection = false
            noteData.hasColorIndex = false
            noteData.hasRadii = false
            noteData.rx = None
            noteData.ry = None
            noteData.hasCenterLabel = false
            noteData.centerLabel = None
            let parent = StateDataRecord(parentId, label, Some(StateDataShape.NoteGroup), state.classes, [])
            parent.origins = [note.textSpan]
            parent.sourceNode = Some(node)
            parent.sourceNote = Some(note)
            parent.domId = domId(id, suffix: "parent")
            parent.nodeType = Some(StateDataType.Group)
            parent.padding = Some(16.0)
            parent.position = Some(position)
            parent.hasPosition = true
            parent.hasDirection = false
            parent.hasColorIndex = false
            parent.hasRadii = false
            parent.rx = None
            parent.ry = None
            parent.hasLabelType = false
            parent.labelType = None
            parent.hasCenterLabel = false
            parent.centerLabel = None
            count++;
            insert(parent);
            insert(noteData);
            insert(data)
            let first = if (position == "left of") {
                noteId
            } else {
                id
            };
            let second = if (position == "left of") {
                id
            } else {
                noteId
            }
            edges.add(
                StateDataEdge(first + "-" + second, first, second, None<String>, "none", "", "transition note-edge",
                    Some("dashed"), look, note: Some(note)))
        } else {
            insert(data)
        }
    }
    func transition(value: StateTransition, visitEndpoints!: Bool = true): Unit {
        visitedTransitions.add(value)
        if (visitEndpoints) {
            if (let Some(first) <- value.sourceDeclaration) {
                if (registered(first)) {
                    if (let Some(node) <- findNode(first)) {
                        visit(node, first)
                    }
                }
            }
            if (let Some(second) <- value.targetDeclaration) {
                if (registered(second)) {
                    if (let Some(node) <- findNode(second)) {
                        visit(node, second)
                    }
                }
            }
        }
        let source = identities.resolve(value.source, value.sourceDeclaration)
        let target = identities.resolve(value.target, value.targetDeclaration)
        if (let Some(first) <- source) {
            if (let Some(second) <- target) {
                edges.add(
                    StateDataEdge("edge" + count.toString(), identities.display(first), identities.display(second),
                        Some(stateDataSanitize(value.label, context)), "normal", if (look == "neo") {
                            "arrow_barb_neo"
                        } else {
                            "arrow_barb"
                        }, "transition", None<String>, look, sourceTransition: Some(value)))
                count++;
                return
            }
        }
        report("state.edge.endpoint", "Transition endpoint has no unambiguous current State identity",
            value.statementSpan, false)
    }
    func finish(): StateDataView {
        let original = diagram.hasOriginalMemberOrder()
        if (original) {
            for (member in diagram.sourceOrder) {
                match (member) {
                    case StateScopeMember.Declaration(value) =>
                        if (registered(value)) {
                            if (let Some(node) <- findNode(value)) {
                                visit(node, value)
                            }
                        }
                    case StateScopeMember.Transition(value) =>
                        if (registered(value)) {
                            transition(value)
                        }
                    case _ => ()
                }
            }
        }
        for (node in diagram.nodes) {
            if (let Some(facts) <- node.facts) {
                for (declaration in facts.declarations) {
                    if (!original || !already(declaration)) {
                        visit(node, declaration)
                    }
                }
                if (facts.declarations.isEmpty() && !facts.rootExtracted) {
                    manual(node)
                }
            } else {
                manual(node)
            }
        }
        for (value in diagram.transitions) {
            if (!original || !already(value)) {
                transition(value, visitEndpoints: original)
            }
        }
        return finishRecords()
    }
    func manual(node: StateNode): Unit {
        let scope = StateScope(-1, ownerId: node.parentId)
        let child = match (node.kind) {
            case StateNodeKind.Composite => Some(
                StateScope(-2, ownerId: Some(node.id), ownerIdentityKind: node.identityKind));
            case _ => None<StateScope>
        }
        let value = StateDeclaration(-1, node.id, scope, declaredKind: Some(node.kind), identityKind: node.identityKind,
            description: Some(StateDescriptionValue.Text(node.label)), childScope: child)
        visit(node, value)
    }
    func finishRecords(): StateDataView {
        // The original producer finalizes arrays in order and throws on the first
        // multi-description group, leaving an observable stable partial scene.
        for (value in records) {
            if (let Some(StateDescriptionValue.Lines(lines)) <- value.label) {
                let rest = if (lines.size > 0) {
                    Array<String>(lines.size - 1, {i => lines[i + 1]})
                } else {
                    Array<String>()
                };
                value.description = Some(rest)
                let origins = ArrayList<?MermaidSourceSpan>();
                for (i in 1..value.origins.size) {
                    origins.add(value.origins[i])
                };
                value.descriptionOrigins = origins.toArray()
                if ((match (value.nodeType) {
                    case Some(StateDataType.Group) => true;
                    case _ => false
                }) && !rest.isEmpty()) {
                    let span = if (value.origins.size > 1) {
                        value.origins[1]
                    } else {
                        None<MermaidSourceSpan>
                    }
                    report("state.group.description",
                        "Group nodes can only have label. Remove the additional description for node [" + value.id + "]",
                        span, true);
                    break
                }
                value.label = if (lines.isEmpty()) {
                    None<StateDescriptionValue>
                } else {
                    Some(StateDescriptionValue.Text(lines[0]))
                }
                value.origins = if (value.origins.isEmpty()) {
                    Array<?MermaidSourceSpan>()
                } else {
                    [value.origins[0]]
                }
            }
        }
        let output = ArrayList<StateDataNode>();
        let config = context.config
        for (value in records) {
            let group = match (value.nodeType) {
                case Some(StateDataType.Group) => true;
                case _ => false
            }
            output.add(
                StateDataNode(value.id, value.label, value.description, value.shape, value.cssClasses, value.styles,
                    value.compiled, value.domId, value.direction, value.nodeType, group, value.parentId,
                    value.colorIndex, value.padding, value.rx, value.ry, look, value.labelType, value.position,
                    value.centerLabel, config.state.wrappingWidth, if (group) {
                        None<Float64>
                    } else {
                        config.state.minNodeWidth
                    }, labelOrigins: value.origins, descriptionOrigins: value.descriptionOrigins,
                    sourceNode: value.sourceNode, sourceNote: value.sourceNote))
        }
        // Budget the same current edges returned by this materialization. A
        // changed/manual edge without an origin is an unpositioned error.
        let limit = config.maxEdges ?? 500
        if (edges.size > limit) {
            var budgetSpan: ?MermaidSourceSpan = None<MermaidSourceSpan>
            var allPositioned = true
            for (edge in edges) {
                let origin = if (let Some(transition) <- edge.sourceTransition) {
                    transition.statementSpan
                } else {
                    edge.note.flatMap({note => note.sourceSpan})
                }
                if (let Some(span) <- origin) {
                    budgetSpan = if (let Some(previous) <- budgetSpan) {
                        Some(
                            MermaidSourceSpan(min(previous.startByte, span.startByte),
                                max(previous.endByte, span.endByte)))
                    } else {
                        Some(span)
                    }
                } else {
                    allPositioned = false
                }
            }
            if (!allPositioned) {
                budgetSpan = None<MermaidSourceSpan>
            }
            report("source.max-edges", "Graph contains ${edges.size} edges; host maximum is ${limit}", budgetSpan, true)
        }
        let root = if (diagram.scopes.isEmpty()) {
            StateScope(0)
        } else {
            diagram.scopes[0]
        }
        return StateDataView(output.toArray(), edges.toArray(), diagram.scopeDirection(root),
            diagnostics: diagnostics.toArray(), unpositionedDiagnostics: unpositioned.toArray())
    }
}

protected func stateModelData(diagram: StateDiagram, context: MermaidSourceContext): StateDataView {
    return StateDataBuilder(diagram, context).finish()
}

protected func stateModelRootStates(diagram: StateDiagram, context: MermaidSourceContext): Array<StateDbState> {
    let output = ArrayList<StateDbState>()
    for (node in diagram.nodes) {
        if (let Some(facts) <- node.facts) {
            if (facts.rootExtracted) {
                let descriptions = ArrayList<String>();
                var child: ?StateScope = None;
                var note: ?StateNote = None
                for (declaration in facts.declarations) {
                    if (declaration.scope.index == 0) {
                        if (child.isNone()) {
                            child = declaration.childScope
                        }
                        if (declaration.note.isSome()) {
                            note = declaration.note
                        }
                        if (let Some(value) <- declaration.description) {
                            if (stateDataTruthy(value)) {
                                for (text in stateDataStrings(value)) {
                                    let trimmed = stateDataTrim(text);
                                    let fixed = if (trimmed.startsWith(":")) {
                                        stateDataTrim(trimmed[1..])
                                    } else {
                                        trimmed
                                    }
                                    descriptions.add(stateDataSanitize(fixed, context))
                                }
                            }
                        }
                    }
                }
                output.add(
                    StateDbState(node.id, facts.rootKind, descriptions.toArray(), child, note, facts.classes.toArray(),
                        facts.styles.toArray(), facts.textStyles.toArray(), identityKind: node.identityKind))
            }
        } else {
            let descriptions = if (node.label == node.id) {
                Array<String>()
            } else {
                [node.label]
            }
            output.add(StateDbState(node.id, node.kind, descriptions, None<StateScope>, None<StateNote>, [], [], []))
        }
    }
    return output.toArray()
}

// Replace an earlier source/caller edge budget using one current data view.
// No temporary graph is retained in the context or the parse result.
protected func stateContextWithCurrentBudget(context: MermaidSourceContext, data: StateDataView): MermaidSourceContext {
    let messages = ArrayList<MermaidDiagnostic>()
    for (message in context.diagnostics) {
        if (message.code != "source.max-edges") {
            messages.add(message)
        }
    }
    for (message in data.diagnostics) {
        if (message.code == "source.max-edges") {
            messages.add(message)
        }
    }
    return context.withDiagnostics(messages.toArray())
}
