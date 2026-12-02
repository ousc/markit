package mermaid4cj.core

import std.collection.ArrayList

public enum StateDirection {
    TB | BT | LR | RL
}

public enum StateHeaderKind {
    ClassicSpelling | V2Spelling
}

public enum StateIdentityKind {
    Author | Start(Int64) | End(Int64) | ConcurrentRegion(Int64, Int64)
}

public enum StateNodeKind {
    State | Start | End | Composite | Fork | Join | Choice | Divider
}

public enum StateDeclarationRole {
    Node | SourceEndpoint | TargetEndpoint | NoteAnchor | StyleCreated | ClickTarget | BareState
}

public enum StateDescriptionValue {
    Text(String) | Lines(Array<String>)
}

public enum StateNotePosition {
    Left | Right | SourceSpelling(String)
}

// A virtual root never shares author string identity with a state named "root".
public class StateScope {
    public StateScope(public let index: Int64, public let ownerId!: ?String = None,
        public let parentIndex!: ?Int64 = None, public let sourceSpan!: ?MermaidSourceSpan = None,
        public let generatedRegion!: Bool = false,
        public let ownerIdentityKind!: StateIdentityKind = StateIdentityKind.Author) {}
}

public class StateNote {
    private let originalText: String
    private let originalSourceSpan: ?MermaidSourceSpan
    private let originalTextSpan: ?MermaidSourceSpan
    public let position: StateNotePosition
    public var text: String
    public StateNote(position: StateNotePosition, text: String, sourceSpan!: ?MermaidSourceSpan = None,
        textSpan!: ?MermaidSourceSpan = None) {
        this.position = position
        this.text = text
        originalText = text
        originalSourceSpan = sourceSpan
        originalTextSpan = textSpan
    }
    public prop sourceSpan: ?MermaidSourceSpan {
        get() {
            return if (text == originalText) {
                originalSourceSpan
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
    public prop textSpan: ?MermaidSourceSpan {
        get() {
            return if (text == originalText) {
                originalTextSpan
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
}

// One source contribution, referenced by the node and flat scope-order table.
// It is not a nested raw-statement AST. Temporary parser documents do not escape.
public class StateDeclaration {
    private let originalDescriptionIdentity: String
    private let originalDescriptionSpan: ?MermaidSourceSpan
    private let originalDescriptionSpans: Array<MermaidSourceSpan>
    private let originalStatementSpan: ?MermaidSourceSpan
    private let originalNoteIdentity: String
    private let originalInlineClassesIdentity: String
    public let index: Int64
    public let id: String
    public let scope: StateScope
    public let role: StateDeclarationRole
    public let declaredKind: ?StateNodeKind
    public let identityKind: StateIdentityKind
    public var description: ?StateDescriptionValue
    public let childScope: ?StateScope
    public let start: ?Bool
    public let inlineClasses: Array<String>
    public var note: ?StateNote
    public let idSpan: ?MermaidSourceSpan
    public StateDeclaration(index: Int64, id: String, scope: StateScope,
        role!: StateDeclarationRole = StateDeclarationRole.Node,
        declaredKind!: ?StateNodeKind = Some(StateNodeKind.State),
        identityKind!: StateIdentityKind = StateIdentityKind.Author,
        description!: ?StateDescriptionValue = Some(StateDescriptionValue.Text("")), childScope!: ?StateScope = None,
        start!: ?Bool = None, inlineClasses!: Array<String> = [], note!: ?StateNote = None,
        idSpan!: ?MermaidSourceSpan = None, descriptionSpan!: ?MermaidSourceSpan = None,
        descriptionSpans!: Array<MermaidSourceSpan> = [], statementSpan!: ?MermaidSourceSpan = None) {
        this.index = index
        this.id = id
        this.scope = scope
        this.role = role
        this.declaredKind = declaredKind
        this.identityKind = identityKind
        this.description = description
        this.childScope = childScope
        this.start = start
        this.inlineClasses = inlineClasses
        this.note = note
        this.idSpan = idSpan
        originalDescriptionIdentity = stateDescriptionIdentity(description)
        originalDescriptionSpan = descriptionSpan
        originalDescriptionSpans = descriptionSpans.clone()
        originalStatementSpan = statementSpan
        originalNoteIdentity = stateNoteIdentity(note)
        originalInlineClassesIdentity = stateStringsIdentity(inlineClasses)
    }
    public prop descriptionSpan: ?MermaidSourceSpan {
        get() {
            return if (stateDescriptionIdentity(description) == originalDescriptionIdentity) {
                originalDescriptionSpan
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
    public prop descriptionSpans: Array<MermaidSourceSpan> {
        get() {
            return if (stateDescriptionIdentity(description) == originalDescriptionIdentity) {
                originalDescriptionSpans.clone()
            } else {
                Array<MermaidSourceSpan>()
            }
        }
    }
    public prop statementSpan: ?MermaidSourceSpan {
        get() {
            return if (stateDescriptionIdentity(description) == originalDescriptionIdentity &&
                stateNoteIdentity(note) == originalNoteIdentity && stateStringsIdentity(inlineClasses) ==
                originalInlineClassesIdentity) {
                originalStatementSpan
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
}

private func stateDescriptionIdentity(value: ?StateDescriptionValue): String {
    if (let Some(description) <- value) {
        return match (description) {
            case StateDescriptionValue.Text(text) => "t" + text.size.toString() + ":" + text
            case StateDescriptionValue.Lines(lines) =>
                let out = StringBuilder();
                out.append("l");
                for (text in lines) {
                    out.append(text.size.toString() + ":" + text)
                };
                out.toString()
        }
    };
    return "n"
}

private func stateNoteIdentity(value: ?StateNote): String {
    if (let Some(note) <- value) {
        return (match (note.position) {
            case StateNotePosition.Left => "l";
            case StateNotePosition.Right => "r";
            case StateNotePosition.SourceSpelling(value) => "s" + value.size.toString() + ":" + value
        }) + note.text.size.toString() + ":" + note.text
    };
    return "n"
}

public class StateNodeFacts {
    public StateNodeFacts(public let declarations!: ArrayList<StateDeclaration> = ArrayList<StateDeclaration>(),
        public let classes!: ArrayList<String> = ArrayList<String>(),
        public let styles!: ArrayList<String> = ArrayList<String>(),
        public let textStyles!: ArrayList<String> = ArrayList<String>(),
        public let identityKind!: StateIdentityKind = StateIdentityKind.Author, public var rootExtracted!: Bool = false,
        public let rootKind!: StateNodeKind = StateNodeKind.State, public var sourceSpan!: ?MermaidSourceSpan = None) {}
}

public class StateNode {
    public let id: String
    private let legacyLabel: String
    private let legacyKind: StateNodeKind
    private let legacyParent: ?String
    public let facts: ?StateNodeFacts
    public StateNode(id: String, label!: String = "", kind!: StateNodeKind = StateNodeKind.State,
        parentId!: ?String = None, facts!: ?StateNodeFacts = None) {
        this.id = id
        legacyLabel = label
        legacyKind = kind
        legacyParent = parentId
        this.facts = facts
    }
    public prop identityKind: StateIdentityKind {
        get() {
            return if (let Some(value) <- facts) {
                value.identityKind
            } else {
                StateIdentityKind.Author
            }
        }
    }
    // Legacy convenience only; the request-profile typed DB view owns rich display conversion.
    // Array-valued descriptions are read each time rather than copied to a second label field.
    public prop label: String {
        get() {
            if (let Some(value) <- facts) {
                for (declaration in value.declarations) {
                    if (let Some(description) <- declaration.description) {
                        match (description) {
                            case StateDescriptionValue.Text(text) =>
                                if (!text.isEmpty()) {
                                    return text
                                }
                            case StateDescriptionValue.Lines(lines) =>
                                if (!lines.isEmpty()) {
                                    return lines[0]
                                }
                        }
                    }
                }
            }
            return if (legacyLabel.isEmpty()) {
                id
            } else {
                legacyLabel
            }
        }
    }
    public prop kind: StateNodeKind {
        get() {
            if (let Some(value) <- facts) {
                for (declaration in value.declarations) {
                    if (declaration.childScope.isSome()) {
                        return StateNodeKind.Composite
                    }
                };
                for (declaration in value.declarations) {
                    if (let Some(start) <- declaration.start) {
                        return if (start) {
                            StateNodeKind.Start
                        } else {
                            StateNodeKind.End
                        }
                    }
                    if (let Some(kind) <- declaration.declaredKind) {
                        return kind
                    }
                }
            };
            return legacyKind
        }
    }
    public prop parentId: ?String {
        get() {
            if (let Some(value) <- facts) {
                if (!value.declarations.isEmpty()) {
                    return value.declarations[value.declarations.size - 1].scope.ownerId
                }
            }
            return legacyParent
        }
    }
}

public class StateTransition {
    public StateTransition(public let source: String, public let target: String, public let label!: String = "",
        public let scope!: ?StateScope = None, public let sourceDeclaration!: ?StateDeclaration = None,
        public let targetDeclaration!: ?StateDeclaration = None, public let index!: Int64 = 0,
        public let labelPresent!: Bool = false, public let sourceSpan!: ?MermaidSourceSpan = None,
        public let targetSpan!: ?MermaidSourceSpan = None, public let labelSpan!: ?MermaidSourceSpan = None,
        public let statementSpan!: ?MermaidSourceSpan = None) {}
}

public class StateDirectionDeclaration {
    public StateDirectionDeclaration(public let value: StateDirection, public let scope: StateScope,
        public let index: Int64, public let sourceSpan: MermaidSourceSpan) {}
}

public class StateStyleDefinition {
    private var originalIdentity: String
    private let originalSpan: ?MermaidSourceSpan
    public let id: String
    public let styles: ArrayList<String>
    public let textStyles: ArrayList<String>
    public let isDefault: Bool
    public StateStyleDefinition(id: String, styles!: ArrayList<String> = ArrayList<String>(),
        textStyles!: ArrayList<String> = ArrayList<String>(), isDefault!: Bool = false,
        sourceSpan!: ?MermaidSourceSpan = None) {
        this.id = id
        this.styles = styles
        this.textStyles = textStyles
        this.isDefault = isDefault
        originalSpan = sourceSpan
        originalIdentity = stateStringsIdentity(styles.toArray()) + stateStringsIdentity(textStyles.toArray())
    }
    protected func sealSourceOrigin(): Unit {
        originalIdentity = stateStringsIdentity(styles.toArray()) + stateStringsIdentity(textStyles.toArray())
    }
    public prop sourceSpan: ?MermaidSourceSpan {
        get() {
            return if (originalIdentity == stateStringsIdentity(styles.toArray()) + stateStringsIdentity(
                textStyles.toArray())) {
                originalSpan
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
}

public enum StateStyleTarget {
    Node | ClassDefinition
}

public class StateStyleDeclaration {
    private let originalIdentity: String
    private let originalSpan: MermaidSourceSpan
    public let target: StateStyleTarget
    public let ids: Array<String>
    public let declarations: Array<String>
    public let scope: StateScope
    public let index: Int64
    public let isDefault: Bool
    public StateStyleDeclaration(target: StateStyleTarget, ids: Array<String>, declarations: Array<String>,
        scope: StateScope, index: Int64, sourceSpan: MermaidSourceSpan, isDefault!: Bool = false) {
        this.target = target
        this.ids = ids
        this.declarations = declarations
        this.scope = scope
        this.index = index
        this.isDefault = isDefault
        originalIdentity = stateStringsIdentity(ids) + stateStringsIdentity(declarations)
        originalSpan = sourceSpan
    }
    public prop sourceSpan: ?MermaidSourceSpan {
        get() {
            return if (originalIdentity == stateStringsIdentity(ids) + stateStringsIdentity(declarations)) {
                Some(originalSpan)
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
}

public class StateClassAssignment {
    private let originalIdentity: String
    private let originalSpan: MermaidSourceSpan
    public let ids: Array<String>
    public let classes: Array<String>
    public let scope: StateScope
    public let index: Int64
    public StateClassAssignment(ids: Array<String>, classes: Array<String>, scope: StateScope, index: Int64,
        sourceSpan: MermaidSourceSpan) {
        this.ids = ids
        this.classes = classes
        this.scope = scope
        this.index = index
        originalSpan = sourceSpan
        originalIdentity = stateStringsIdentity(ids) + stateStringsIdentity(classes)
    }
    public prop sourceSpan: ?MermaidSourceSpan {
        get() {
            return if (originalIdentity == stateStringsIdentity(ids) + stateStringsIdentity(classes)) {
                Some(originalSpan)
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
}

private func stateStringsIdentity(values: Array<String>): String {
    let out = StringBuilder();
    out.append(values.size.toString() + ":")
    for (value in values) {
        out.append(value.size.toString() + ":" + value)
    }
    return out.toString()
}

public enum StateClickTarget {
    Declaration(StateDeclaration) | ManualId(String)
}

public class StateClick {
    private let originalUrl: String
    private let originalTooltip: String
    private let originalSourceSpan: ?MermaidSourceSpan
    private let originalUrlSpan: ?MermaidSourceSpan
    private let originalTooltipSpan: ?MermaidSourceSpan
    public let target: StateClickTarget
    public var rawUrl: String
    public var rawTooltip: String
    public let scope: StateScope
    public let index: Int64
    public StateClick(target: StateClickTarget, rawUrl: String, rawTooltip: String, scope: StateScope, index: Int64,
        sourceSpan!: ?MermaidSourceSpan = None, urlSpan!: ?MermaidSourceSpan = None,
        tooltipSpan!: ?MermaidSourceSpan = None) {
        this.target = target
        this.rawUrl = rawUrl
        this.rawTooltip = rawTooltip
        this.scope = scope
        this.index = index
        originalUrl = rawUrl
        originalTooltip = rawTooltip
        originalSourceSpan = sourceSpan
        originalUrlSpan = urlSpan
        originalTooltipSpan = tooltipSpan
    }
    public prop sourceSpan: ?MermaidSourceSpan {
        get() {
            return if (rawUrl == originalUrl && rawTooltip == originalTooltip) {
                originalSourceSpan
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
    public prop urlSpan: ?MermaidSourceSpan {
        get() {
            return if (rawUrl == originalUrl) {
                originalUrlSpan
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
    public prop tooltipSpan: ?MermaidSourceSpan {
        get() {
            return if (rawTooltip == originalTooltip) {
                originalTooltipSpan
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
    public prop id: String {
        get() {
            return match (target) {
                case StateClickTarget.Declaration(declaration) => declaration.id
                case StateClickTarget.ManualId(value) => value
            }
        }
    }
    public prop url: String {
        get() {
            return stateUnquoteClick(rawUrl)
        }
    }
    public prop tooltip: String {
        get() {
            return stateUnquoteClick(rawTooltip)
        }
    }
}

private func stateUnquoteClick(value: String): String {
    return if (value.size >= 2 && value[0] == b'"' && value[value.size - 1] == b'"') {
        value[1..value.size - 1]
    } else {
        value
    }
}

public class StateFloatingNote {
    private let originalText: String
    private let originalSourceSpan: MermaidSourceSpan
    private let originalTextSpan: MermaidSourceSpan
    public let id: String
    public var text: String
    public let scope: StateScope
    public let index: Int64
    public let idSpan: MermaidSourceSpan
    public StateFloatingNote(id: String, text: String, scope: StateScope, index: Int64, sourceSpan: MermaidSourceSpan,
        idSpan: MermaidSourceSpan, textSpan: MermaidSourceSpan) {
        this.id = id
        this.text = text
        this.scope = scope
        this.index = index
        this.idSpan = idSpan
        originalText = text
        originalSourceSpan = sourceSpan
        originalTextSpan = textSpan
    }
    public prop sourceSpan: ?MermaidSourceSpan {
        get() {
            return if (text == originalText) {
                Some(originalSourceSpan)
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
    public prop textSpan: ?MermaidSourceSpan {
        get() {
            return if (text == originalText) {
                Some(originalTextSpan)
            } else {
                None<MermaidSourceSpan>
            }
        }
    }
}

public enum StateSourceDirectiveKind {
    HideEmptyDescription | Scale(String, ?Float64) | ProducerText(String)
}

public class StateSourceDirective {
    public StateSourceDirective(public let kind: StateSourceDirectiveKind, public let scope: StateScope,
        public let index: Int64, public let sourceSpan: MermaidSourceSpan,
        public let valueSpan!: ?MermaidSourceSpan = None) {}
}

// Flat references preserve source scope/order without persisting the transient statement tree.
// Their objects are shared with the one canonical typed containers, not independent value copies.
public enum StateScopeMember {
    Declaration(StateDeclaration)
    | Transition(StateTransition)
    | Direction(StateDirectionDeclaration)
    | Style(StateStyleDeclaration)
    | ClassAssignment(StateClassAssignment)
    | Click(StateClick)
    | FloatingNote(StateFloatingNote)
    | Directive(StateSourceDirective)
}

public class StateDiagram {
    private let legacyDirection: StateDirection
    public let source: String
    public let headerKind: ?StateHeaderKind
    public let headerSpan: ?MermaidSourceSpan
    public let nodes: ArrayList<StateNode>
    public let transitions: ArrayList<StateTransition>
    public let scopes: ArrayList<StateScope>
    public let directions: ArrayList<StateDirectionDeclaration>
    public let classes: ArrayList<StateStyleDefinition>
    public let styleDeclarations: ArrayList<StateStyleDeclaration>
    public let classAssignments: ArrayList<StateClassAssignment>
    public let clicks: ArrayList<StateClick>
    public let floatingNotes: ArrayList<StateFloatingNote>
    public let sourceDirectives: ArrayList<StateSourceDirective>
    private let orderedSource: Array<StateScopeMember>
    private var parsedNodes: Array<StateNode>
    private var parsedTransitions: Array<StateTransition>
    private var parsedDeclarations: Array<Array<StateDeclaration>>
    public StateDiagram(source: String, direction!: StateDirection = StateDirection.TB,
        nodes!: ArrayList<StateNode> = ArrayList<StateNode>(),
        transitions!: ArrayList<StateTransition> = ArrayList<StateTransition>(),
        scopes!: ArrayList<StateScope> = ArrayList<StateScope>(),
        directions!: ArrayList<StateDirectionDeclaration> = ArrayList<StateDirectionDeclaration>(),
        classes!: ArrayList<StateStyleDefinition> = ArrayList<StateStyleDefinition>(),
        styleDeclarations!: ArrayList<StateStyleDeclaration> = ArrayList<StateStyleDeclaration>(),
        classAssignments!: ArrayList<StateClassAssignment> = ArrayList<StateClassAssignment>(),
        clicks!: ArrayList<StateClick> = ArrayList<StateClick>(),
        floatingNotes!: ArrayList<StateFloatingNote> = ArrayList<StateFloatingNote>(),
        sourceDirectives!: ArrayList<StateSourceDirective> = ArrayList<StateSourceDirective>(),
        sourceOrder!: Array<StateScopeMember> = [], headerKind!: ?StateHeaderKind = None,
        headerSpan!: ?MermaidSourceSpan = None) {
        this.source = source
        this.headerKind = headerKind
        this.headerSpan = headerSpan
        legacyDirection = direction
        this.nodes = nodes
        this.transitions = transitions
        this.scopes = scopes
        this.directions = directions
        this.classes = classes
        this.styleDeclarations = styleDeclarations
        this.classAssignments = classAssignments
        this.clicks = clicks
        this.floatingNotes = floatingNotes
        this.sourceDirectives = sourceDirectives
        orderedSource = sourceOrder.clone()
        let originalNodes = nodes.toArray()
        parsedNodes = originalNodes
        parsedTransitions = transitions.toArray()
        parsedDeclarations = Array<Array<StateDeclaration>>(originalNodes.size, {
            i => if (let Some(facts) <- originalNodes[i].facts) {
                facts.declarations.toArray()
            } else {
                Array<StateDeclaration>()
            }
        })
    }
    public prop direction: StateDirection {
        get() {
            for (value in directions) {
                if (value.scope.index == 0) {
                    return value.value
                }
            };
            return legacyDirection
        }
    }
    public func scopeDirection(scope: StateScope): StateDirection {
        var direction = if (scope.index == 0) {
            this.direction
        } else {
            StateDirection.TB
        }
        for (value in directions) {
            if (value.scope.index == scope.index) {
                direction = value.value
            }
        }
        return direction
    }
    public prop sourceOrder: Array<StateScopeMember> {
        get() {
            return orderedSource.clone()
        }
    }
    // Immutable original reference order is provenance, never a second value graph.
    // Any structural caller mutation makes derived views use the current public containers.
    protected func hasOriginalMemberOrder(): Bool {
        if (orderedSource.isEmpty()) {
            return false
        }
        if (nodes.size != parsedNodes.size || transitions.size != parsedTransitions.size) {
            return false
        }
        for (i in 0..nodes.size) {
            if (!refEq(nodes[i], parsedNodes[i])) {
                return false
            }
            if (let Some(facts) <- nodes[i].facts) {
                let expected = parsedDeclarations[i]
                if (facts.declarations.size != expected.size) {
                    return false
                }
                for (j in 0..expected.size) {
                    if (!refEq(facts.declarations[j], expected[j])) {
                        return false
                    }
                }
            } else if (!parsedDeclarations[i].isEmpty()) {
                return false
            }
        }
        for (i in 0..transitions.size) {
            if (!refEq(transitions[i], parsedTransitions[i])) {
                return false
            }
        }
        return true
    }
    public func data(context: MermaidSourceContext): StateDataView {
        return stateModelData(this, context)
    }
    public func rootStates(context: MermaidSourceContext): Array<StateDbState> {
        return stateModelRootStates(this, context)
    }
    public func withSource(source: String): StateDiagram {
        let rebound = StateDiagram(source, direction: legacyDirection, nodes: nodes, transitions: transitions,
            scopes: scopes, directions: directions, classes: classes, styleDeclarations: styleDeclarations,
            classAssignments: classAssignments, clicks: clicks, floatingNotes: floatingNotes,
            sourceDirectives: sourceDirectives, sourceOrder: orderedSource, headerKind: headerKind,
            headerSpan: headerSpan)
        rebound.parsedNodes = parsedNodes
        rebound.parsedTransitions = parsedTransitions
        rebound.parsedDeclarations = parsedDeclarations
        return rebound
    }
}

public class StateParseResult {
    public let diagram: StateDiagram
    public let diagnostics: Array<String>
    public let context: MermaidSourceContext
    private let bodyMessages: Array<MermaidDiagnostic>
    private let legacyCount: Int64
    protected let bodyParsed: Bool
    public StateParseResult(diagram: StateDiagram, diagnostics!: Array<String> = [],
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
                    .startByte && previous.span.endByte == message.span.endByte && stateSameSeverity(previous.severity,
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
                        .endByte && stateSameSeverity(previous.severity, message.severity)) {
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
    public func rebind(context: MermaidSourceContext): StateParseResult {
        let current = stateBindSourceHints(diagram, context).withMetadata(this.context.metadata)
        let data = diagram.data(current)
        let rebound = stateContextWithCurrentBudget(current, data)
        let messages = ArrayList<MermaidDiagnostic>()
        for (message in bodyMessages) {
            if (message.code != "source.max-edges") {
                messages.add(message)
            }
        }
        return StateParseResult(diagram.withSource(rebound.body), diagnostics: legacyInputMessages(),
            context: Some(rebound), bodyDiagnostics: messages.toArray(), bodyParsed: bodyParsed)
    }
}

internal func stateSameSeverity(a: MermaidDiagnosticSeverity, b: MermaidDiagnosticSeverity): Bool {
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

// Body intent is rebound into the one current immutable effective configuration.
protected func stateBindSourceHints(diagram: StateDiagram, context: MermaidSourceContext): MermaidSourceContext {
    var rebound = context
    for (directive in diagram.sourceDirectives) {
        if (directive.scope.index == 0) {
            match (directive.kind) {
                case StateSourceDirectiveKind.Scale(_, Some(width)) =>
                    if (let Some(span) <- directive.valueSpan) {
                        rebound = rebound.withStateWidthHint(width, span)
                    }
                case _ => ()
            }
        }
    }
    return rebound
}
