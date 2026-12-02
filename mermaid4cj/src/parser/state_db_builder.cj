package mermaid4cj.parser

import std.convert.Parsable
import std.collection.{ArrayList, HashMap}
import mermaid4cj.core.{MermaidSourceContext, MermaidSourceSpan, MermaidDiagnostic, MermaidDiagnosticSeverity,
    StateDescriptionValue, StateHeaderKind, StateIdentityKind, StateIdentityAllocator, StateDirection, StateNodeKind,
    StateNode, StateNodeFacts, StateDeclaration, StateDeclarationRole, StateDiagram, StateParseResult, StateScope,
    StateScopeMember, StateTransition, StateDirectionDeclaration, StateNote, StateStyleDefinition, StateStyleDeclaration,
    StateStyleTarget, StateClassAssignment, StateClick, StateClickTarget, StateFloatingNote, StateSourceDirective,
    StateSourceDirectiveKind, mermaidNormalizeHtmlFragment, stateBindSourceHints, stateIdentityKey,
    stateContextWithCurrentBudget}

internal class StateTranslateWork {
    StateTranslateWork(let scope: StateScope, let item: StateParsedStatement, let first: Bool) {}
}

internal class StateFlattenWork {
    StateFlattenWork(let scope: StateScope, let item: StateParsedStatement) {}
}

internal class StateMaterializer {
    var context: MermaidSourceContext
    let root: ?ArrayList<StateParsedStatement>
    let earlyDirection: ?StateParsedDirection
    let header: ?StateHeaderKind
    let headerSpan: ?MermaidSourceSpan
    let diagnostics: ArrayList<MermaidDiagnostic>
    let nodes = ArrayList<StateNode>()
    let byId = HashMap<String, StateNode>()
    let transitions = ArrayList<StateTransition>()
    let scopes = ArrayList<StateScope>()
    let directions = ArrayList<StateDirectionDeclaration>()
    let classes = ArrayList<StateStyleDefinition>()
    let styleDeclarations = ArrayList<StateStyleDeclaration>()
    let classAssignments = ArrayList<StateClassAssignment>()
    let clicks = ArrayList<StateClick>()
    let floatingNotes = ArrayList<StateFloatingNote>()
    let sourceDirectives = ArrayList<StateSourceDirective>()
    let sourceOrder = ArrayList<StateScopeMember>()
    var nextIndex: Int64 = 0
    var regionCount: Int64 = 0
    var regionIdentityCount: Int64 = 0
    let identities = StateIdentityAllocator()
    let starts = HashMap<Int64, String>()
    let ends = HashMap<Int64, String>()
    StateMaterializer(context: MermaidSourceContext, root: ?ArrayList<StateParsedStatement>,
        earlyDirection: ?StateParsedDirection, diagnostics: ArrayList<MermaidDiagnostic>,
        header!: ?StateHeaderKind = None, headerSpan!: ?MermaidSourceSpan = None) {
        this.context = context
        this.header = header
        this.headerSpan = headerSpan
        this.root = root
        this.earlyDirection = earlyDirection
        this.diagnostics = diagnostics
        scopes.add(StateScope(0))
    }
    func sanitize(text: String): String {
        let config = context.config;
        let html = config.htmlLabels ?? config.flowchart.htmlLabels ?? true
        let security = config.securityLevel ?? "strict"
        return mermaidNormalizeHtmlFragment(text,
            preserveLinkTarget: html && (security == "strict" || security == "antiscript" || security == "sandbox"))
    }
    func ordinal(): Int64 {
        let result = nextIndex;
        nextIndex++;
        return result
    }
    func kind(value: ?StateNodeKind): StateNodeKind {
        return value ?? StateNodeKind.State
    }
    func ensureNode(id: String, root!: Bool = false, kind!: StateNodeKind = StateNodeKind.State,
        identity!: StateIdentityKind = StateIdentityKind.Author): StateNode {
        let key = stateIdentityKey(id, identity)
        if (let Some(node) <- byId.get(key)) {
            if (root) {
                node.facts.getOrThrow().rootExtracted = true
            };
            return node
        }
        let facts = StateNodeFacts(rootExtracted: root, rootKind: kind, identityKind: identity)
        let node = StateNode(id, facts: Some(facts));
        nodes.add(node);
        byId[key] = node
        return node
    }
    func appendClasses(node: StateNode, values: Array<String>): Unit {
        for (value in values) {
            node.facts.getOrThrow().classes.add(stateTrimJs(value))
        }
    }
    func extractNode(item: StateParsedNode): Unit {
        let node = ensureNode(stateTrimJs(item.id), root: true, kind: kind(item.kind), identity: item.identityKind)
        // Approved standalone inline-class correction: use the same assignment as relation endpoints.
        appendClasses(node, item.inlineClasses)
        if (let Some(note) <- item.note) {
            note.text = sanitize(note.text)
        }
    }
    func rootExtract(document: ArrayList<StateParsedStatement>): Unit {
        for (item in document) {
            match (item) {
                case StateParsedStatement.Node(value) => extractNode(value)
                case StateParsedStatement.Relation(value) =>
                    extractNode(value.first);
                    extractNode(value.second)
                case StateParsedStatement.Style(value) =>
                    if (value.classDefinition) {
                        var found: ?StateStyleDefinition = None
                        for (definition in classes) {
                            if (definition.id == value.id) {
                                found = Some(definition)
                                break
                            }
                        }
                        let definition = if (let Some(existing) <- found) {
                            existing
                        } else {
                            let created = StateStyleDefinition(value.id, isDefault: value.isDefault,
                                sourceSpan: Some(value.span));
                            classes.add(created);
                            created
                        }
                        if (!value.text.isEmpty()) {
                            for (raw in value.text.split(",")) {
                                var fixed = raw
                                if (let Some(at) <- fixed.indexOf(";")) {
                                    fixed = fixed[0..at] + fixed[at + 1..]
                                }
                                fixed = stateTrimJs(fixed)
                                if (raw.contains("color")) {
                                    var text = fixed
                                    if (let Some(at) <- text.indexOf("fill")) {
                                        text = text[0..at] + "bgFill" + text[at + 4..]
                                    }
                                    if (let Some(at) <- text.indexOf("color")) {
                                        text = text[0..at] + "fill" + text[at + 5..]
                                    }
                                    definition.textStyles.add(text)
                                }
                                definition.styles.add(fixed)
                            }
                        }
                    } else {
                        for (rawId in value.id.split(",")) {
                            let node = ensureNode(stateTrimJs(rawId), root: true);
                            let list = node.facts.getOrThrow().styles
                            list.clear();
                            for (raw in value.text.split(",")) {
                                list.add(stateTrimJs(raw.replace(";", "")))
                            }
                        }
                    }
                case StateParsedStatement.Classes(value) => for (rawId in value.id.split(",")) {
                    ensureNode(stateTrimJs(rawId), root: true).facts.getOrThrow().classes.add(value.classes)
                }
                case _ => ()
            }
        }
        for (definition in classes) {
            definition.sealSourceOrigin()
        }
    }
    func isDivider(node: StateParsedNode): Bool {
        return match (node.kind) {
            case Some(StateNodeKind.Divider) => true;
            case _ => false
        }
    }
    func collectAuthors(document: ArrayList<StateParsedStatement>): Unit {
        let work = ArrayList<StateParsedStatement>();
        for (item in document) {
            work.add(item)
        }
        while (!work.isEmpty()) {
            match (work.remove(at: work.size - 1)) {
                case StateParsedStatement.Node(node) =>
                    if (stateTrimJs(node.id) != "[*]" && !isDivider(node)) {
                        identities.reserve(stateTrimJs(node.id))
                    }
                    if (let Some(children) <- node.document) {
                        for (child in children) {
                            work.add(child)
                        }
                    }
                case StateParsedStatement.Relation(value) =>
                    work.add(StateParsedStatement.Node(value.first));
                    work.add(StateParsedStatement.Node(value.second))
                case StateParsedStatement.Style(value) =>
                    if (!value.classDefinition) {
                        for (id in value.id.split(",")) {
                            identities.reserve(stateTrimJs(id))
                        }
                    }
                case StateParsedStatement.Classes(value) => for (id in value.id.split(",")) {
                    identities.reserve(stateTrimJs(id))
                }
                case StateParsedStatement.Click(value) => identities.reserve(stateTrimJs(value.node.id))
                case _ => ()
            }
        }
    }
    func pseudoName(scope: StateScope, first: Bool): String {
        let names = if (first) {
            starts
        } else {
            ends
        }
        if (let Some(value) <- names.get(scope.index)) {
            return value
        }
        let preferred = (scope.ownerId ?? "root") + (if (first) {
            "_start"
        } else {
            "_end"
        })
        let value = identities.allocate(preferred);
        names[scope.index] = value
        return value
    }
    // One iterative transient tree walk assigns true document scopes. Synthetic
    // names are allocated per typed scope/role after all author references are reserved.
    func translate(document: ArrayList<StateParsedStatement>): Unit {
        collectAuthors(document)
        let work = ArrayList<StateTranslateWork>()
        var at = document.size;
        while (at > 0) {
            at--;
            work.add(StateTranslateWork(scopes[0], document[at], true))
        }
        while (!work.isEmpty()) {
            let entry = work.remove(at: work.size - 1)
            match (entry.item) {
                case StateParsedStatement.Relation(relation) =>
                    work.add(StateTranslateWork(entry.scope, StateParsedStatement.Node(relation.second), false))
                    work.add(StateTranslateWork(entry.scope, StateParsedStatement.Node(relation.first), true))
                case StateParsedStatement.Node(node) =>
                    if (stateTrimJs(node.id) == "[*]") {
                        node.id = pseudoName(entry.scope, entry.first)
                        node.start = Some(entry.first)
                        node.identityKind = if (entry.first) {
                            StateIdentityKind.Start(entry.scope.index)
                        } else {
                            StateIdentityKind.End(entry.scope.index)
                        }
                    } else if (isDivider(node)) {
                        node.id = identities.allocate(node.id)
                        regionIdentityCount++
                        node.identityKind = StateIdentityKind.ConcurrentRegion(entry.scope.index, regionIdentityCount)
                    } else {
                        node.id = stateTrimJs(node.id)
                    }
                    if (let Some(body) <- node.document) {
                        let child = StateScope(scopes.size, ownerId: Some(node.id), parentIndex: Some(entry.scope.index),
                            sourceSpan: Some(node.statementSpan), generatedRegion: isDivider(node),
                            ownerIdentityKind: node.identityKind)
                        node.assignedScope = Some(child)
                        scopes.add(child)
                        let regions = ArrayList<StateParsedStatement>();
                        var current = ArrayList<StateParsedStatement>()
                        for (item in body) {
                            let divider = match (item) {
                                case StateParsedStatement.Node(value) =>
                                    if (isDivider(value)) {
                                        Some(value)
                                    } else {
                                        None<StateParsedNode>
                                    };
                                case _ => None<StateParsedNode>
                            }
                            if (let Some(value) <- divider) {
                                let region = StateParsedNode(value.id, value.kind, value.idSpan, value.statementSpan,
                                    description: value.description, document: Some(current))
                                regions.add(StateParsedStatement.Node(region));
                                current = ArrayList<StateParsedStatement>()
                            } else {
                                current.add(item)
                            }
                        }
                        // Preserve the pinned trailing-empty-region condition exactly.
                        if (!regions.isEmpty() && !current.isEmpty()) {
                            regionCount++;
                            let point = MermaidSourceSpan(node.statementSpan.endByte, node.statementSpan.endByte)
                            let region = StateParsedNode("state-region-" + regionCount.toString(),
                                Some(StateNodeKind.Divider), point, point, description: None<StateDescriptionValue>,
                                document: Some(current))
                            regions.add(StateParsedStatement.Node(region));
                            node.document = Some(regions)
                        }
                        let children = node.document.getOrThrow();
                        var i = children.size
                        while (i > 0) {
                            i--;
                            work.add(StateTranslateWork(child, children[i], true))
                        }
                    }
                case StateParsedStatement.Click(value) =>
                    // Keep the fixed raw click declaration ID and its separate object identity.
                    // The parsed EDGE_STATE token supplies the target domain; it does not
                    // create a node or rewrite the raw getLinks key object.
                    if (value.node.pseudo) {
                        value.node.identityKind = StateIdentityKind.Start(entry.scope.index)
                    }
                case _ => ()
            }
        }
    }
    func declaration(item: StateParsedNode, scope: StateScope, role: StateDeclarationRole, register!: Bool = true): StateDeclaration {
        let child = item.assignedScope
        let note = if (let Some(value) <- item.note) {
            Some(StateNote(value.position, value.text, sourceSpan: Some(value.span), textSpan: Some(value.textSpan)))
        } else {
            None<StateNote>
        }
        let idSpan = match (item.kind) {
            case Some(StateNodeKind.Divider) => None<MermaidSourceSpan>;
            case _ => Some(item.idSpan)
        }
        let value = StateDeclaration(ordinal(), item.id, scope, role: role, declaredKind: item.kind,
            identityKind: item.identityKind, description: item.description, childScope: child, start: item.start,
            inlineClasses: item.inlineClasses, note: note, idSpan: idSpan, descriptionSpan: item.descriptionSpan,
            descriptionSpans: item.descriptionSpans, statementSpan: Some(item.statementSpan))
        if (register) {
            let node = ensureNode(item.id, identity: item.identityKind);
            let facts = node.facts.getOrThrow();
            facts.declarations.add(value)
            if (facts.sourceSpan.isNone()) {
                facts.sourceSpan = Some(item.statementSpan)
            }
        }
        return value
    }
    func pushChildren(work: ArrayList<StateFlattenWork>, item: StateParsedNode, value: StateDeclaration): Unit {
        if (let Some(document) <- item.document) {
            let scope = value.childScope.getOrThrow();
            var at = document.size
            while (at > 0) {
                at--;
                work.add(StateFlattenWork(scope, document[at]))
            }
        }
    }
    func flatten(document: ArrayList<StateParsedStatement>): Unit {
        let work = ArrayList<StateFlattenWork>();
        var at = document.size
        while (at > 0) {
            at--;
            work.add(StateFlattenWork(scopes[0], document[at]))
        }
        while (!work.isEmpty()) {
            let entry = work.remove(at: work.size - 1);
            let scope = entry.scope
            match (entry.item) {
                case StateParsedStatement.Node(item) =>
                    let role = if (item.bareDeclaration) {
                        StateDeclarationRole.BareState
                    } else if (item.note.isSome()) {
                        StateDeclarationRole.NoteAnchor
                    } else {
                        StateDeclarationRole.Node
                    }
                    let value = declaration(item, scope, role);
                    sourceOrder.add(StateScopeMember.Declaration(value));
                    pushChildren(work, item, value)
                case StateParsedStatement.Relation(item) =>
                    let order = ordinal();
                    let first = declaration(item.first, scope, StateDeclarationRole.SourceEndpoint)
                    let second = declaration(item.second, scope, StateDeclarationRole.TargetEndpoint)
                    let value = StateTransition(item.first.id, item.second.id, label: item.text ?? "",
                        scope: Some(scope), sourceDeclaration: Some(first), targetDeclaration: Some(second),
                        index: order, labelPresent: item.text.isSome(), sourceSpan: Some(item.first.idSpan),
                        targetSpan: Some(item.second.idSpan), labelSpan: item.labelSpan, statementSpan: Some(item.span))
                    transitions.add(value);
                    sourceOrder.add(StateScopeMember.Transition(value))
                case StateParsedStatement.Direction(item) =>
                    let value = StateDirectionDeclaration(item.value, scope, ordinal(), item.span)
                    directions.add(value);
                    sourceOrder.add(StateScopeMember.Direction(value))
                case StateParsedStatement.Style(item) =>
                    let target = if (item.classDefinition) {
                        StateStyleTarget.ClassDefinition
                    } else {
                        StateStyleTarget.Node
                    }
                    let value = StateStyleDeclaration(target, item.id.split(","), item.text.split(","), scope, ordinal(),
                        item.span, isDefault: item.isDefault)
                    styleDeclarations.add(value);
                    sourceOrder.add(StateScopeMember.Style(value))
                case StateParsedStatement.Classes(item) =>
                    let value = StateClassAssignment(item.id.split(","), [item.classes], scope, ordinal(), item.span)
                    classAssignments.add(value);
                    sourceOrder.add(StateScopeMember.ClassAssignment(value))
                case StateParsedStatement.Click(item) =>
                    let target = declaration(item.node, scope, StateDeclarationRole.ClickTarget, register: false)
                    let value = StateClick(StateClickTarget.Declaration(target), item.url, item.tooltip, scope,
                        ordinal(), sourceSpan: Some(item.span), urlSpan: Some(item.urlSpan),
                        tooltipSpan: item.tooltipSpan)
                    clicks.add(value);
                    sourceOrder.add(StateScopeMember.Click(value))
                case StateParsedStatement.Floating(item) =>
                    let value = StateFloatingNote(item.id, item.text, scope, ordinal(), item.span, item.idSpan,
                        item.textSpan)
                    floatingNotes.add(value);
                    sourceOrder.add(StateScopeMember.FloatingNote(value))
                case StateParsedStatement.Directive(item) =>
                    let value = match (item) {
                        case StateParsedDirective.HideEmpty(span) => StateSourceDirective(
                            StateSourceDirectiveKind.HideEmptyDescription, scope, ordinal(), span)
                        case StateParsedDirective.Scale(raw, valueSpan, span) =>
                            var number: ?Float64 = None
                            try {
                                let parsed = Float64.parse(raw);
                                if (!parsed.isNaN() && !parsed.isInf()) {
                                    number = Some(parsed)
                                }
                            } catch (_: Exception) {}
                            if (number.isNone()) {
                                diagnostics.add(
                                    MermaidDiagnostic("state.scale.value",
                                        "Scale width must be finite; natural width retained", valueSpan,
                                        MermaidDiagnosticSeverity.Warning))
                            }
                            StateSourceDirective(StateSourceDirectiveKind.Scale(raw, number), scope, ordinal(), span,
                                valueSpan: Some(valueSpan))
                    }
                    sourceDirectives.add(value);
                    sourceOrder.add(StateScopeMember.Directive(value))
                case StateParsedStatement.Primitive(text, span) =>
                    let value = StateSourceDirective(StateSourceDirectiveKind.ProducerText(text), scope, ordinal(), span)
                    sourceDirectives.add(value);
                    sourceOrder.add(StateScopeMember.Directive(value))
            }
        }
    }
    func finish(bodyParsed: Bool): StateParseResult {
        if (let Some(document) <- root) {
            translate(document);
            rootExtract(document);
            flatten(document)
        } else if (let Some(value) <- earlyDirection) {
            let direction = StateDirectionDeclaration(value.value, scopes[0], ordinal(), value.span)
            directions.add(direction);
            sourceOrder.add(StateScopeMember.Direction(direction))
        }
        let diagram = StateDiagram(context.body, nodes: nodes, transitions: transitions, scopes: scopes,
            directions: directions, classes: classes, styleDeclarations: styleDeclarations,
            classAssignments: classAssignments, clicks: clicks, floatingNotes: floatingNotes,
            sourceDirectives: sourceDirectives, sourceOrder: sourceOrder.toArray(), headerKind: header,
            headerSpan: headerSpan)
        let current = stateBindSourceHints(diagram, context)
        let data = diagram.data(current)
        let rebound = stateContextWithCurrentBudget(current, data)
        if (root.isSome()) {
            for (message in data.diagnostics) {
                if (message.code != "source.max-edges") {
                    diagnostics.add(message)
                }
            }
        }
        return StateParseResult(diagram, context: Some(rebound), bodyDiagnostics: diagnostics.toArray(),
            bodyParsed: bodyParsed)
    }
}
