package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}

// Ephemeral allocation only. Author names are collected before allocating any
// synthetic identity; neither an author ID nor its case is changed.
protected class StateIdentityAllocator {
    private let reserved = HashSet<String>()
    private let nextSuffix = HashMap<String, Int64>()
    protected StateIdentityAllocator() {}
    protected func reserve(value: String): Unit {
        reserved.add(value)
    }
    protected func allocate(preferred: String): String {
        if (!reserved.contains(preferred)) {
            reserved.add(preferred);
            return preferred
        }
        var suffix = nextSuffix.get(preferred) ?? 1
        while (true) {
            let value = preferred + "-" + suffix.toString();
            suffix++
            if (!reserved.contains(value)) {
                reserved.add(value);
                nextSuffix[preferred] = suffix
                return value
            }
        }
        throw IllegalStateException("Unreachable State synthetic identity allocation")
    }
}

// Framed keys separate author strings from every synthetic domain. No author
// spelling, including a string that resembles one of these frames, is reserved.
protected func stateIdentityKey(id: String, kind: StateIdentityKind): String {
    return match (kind) {
        case StateIdentityKind.Author => "a:" + id.size.toString() + ":" + id
        case StateIdentityKind.Start(scope) => "s:" + scope.toString()
        case StateIdentityKind.End(scope) => "e:" + scope.toString()
        case StateIdentityKind.ConcurrentRegion(scope, index) => "r:" + scope.toString() + ":" + index.toString()
    }
}

// Per-request view of the current canonical containers. It is not retained by
// the diagram: late caller additions participate in reservation and resolution.
protected class StateIdentityView {
    private let nodes = HashMap<String, StateNode>()
    private let displayIds = HashMap<String, String>()
    protected let allocator = StateIdentityAllocator()
    private let ordered: Array<StateNode>
    protected StateIdentityView(diagram: StateDiagram) {
        ordered = diagram.nodes.toArray()
        for (node in ordered) {
            match (node.identityKind) {
                case StateIdentityKind.Author => allocator.reserve(node.id);
                case _ => ()
            }
        }
        for (node in ordered) {
            let key = stateIdentityKey(node.id, node.identityKind)
            if (!nodes.contains(key)) {
                nodes[key] = node
                displayIds[key] = match (node.identityKind) {
                    case StateIdentityKind.Author => node.id;
                    case _ => allocator.allocate(node.id)
                }
            }
        }
    }
    protected func find(id: String, kind: StateIdentityKind): ?StateNode {
        return nodes.get(stateIdentityKey(id, kind))
    }
    protected func display(node: StateNode): String {
        return displayIds.get(stateIdentityKey(node.id, node.identityKind)) ?? node.id
    }
    protected func resolve(id: String, declaration: ?StateDeclaration): ?StateNode {
        if (let Some(value) <- declaration) {
            return find(value.id, value.identityKind)
        }
        // Legacy String-only endpoints always prefer the author domain. A unique
        // old synthetic spelling remains compatible; ambiguous spellings fail.
        if (let Some(author) <- find(id, StateIdentityKind.Author)) {
            return Some(author)
        }
        var found: ?StateNode = None
        for (node in ordered) {
            if (node.id == id) {
                if (found.isSome()) {
                    return None<StateNode>
                };
                found = Some(node)
            }
        }
        return found
    }
    protected func owner(scope: StateScope): ?String {
        if (let Some(id) <- scope.ownerId) {
            if (let Some(node) <- find(id, scope.ownerIdentityKind)) {
                return Some(display(node))
            }
        }
        return None<String>
    }
}

// The legacy writer requires String IDs. This call-local DTO uses only safe
// ordinal drawing keys; canonical author IDs and typed origin remain references.
// It is never cached or stored back in StateDiagram.
protected class StateLegacyDrawingView {
    protected let diagram: StateDiagram
    private let origins: HashMap<String, StateNode>
    protected StateLegacyDrawingView(diagram: StateDiagram, origins: HashMap<String, StateNode>) {
        this.diagram = diagram
        this.origins = origins
    }
    protected func sourceNode(drawingId: String): ?StateNode {
        return origins.get(drawingId)
    }
    protected func authorId(drawingId: String): ?String {
        if (let Some(node) <- origins.get(drawingId)) {
            match (node.identityKind) {
                case StateIdentityKind.Author => return Some(node.id);
                case _ => ()
            }
        }
        return None<String>
    }
}

protected func stateLegacyDrawingDiagram(diagram: StateDiagram): StateLegacyDrawingView {
    let identities = StateIdentityView(diagram)
    let drawingIds = HashMap<String, String>();
    let origins = HashMap<String, StateNode>()
    let nodes = ArrayList<StateNode>();
    let transitions = ArrayList<StateTransition>()
    for (node in diagram.nodes) {
        let key = stateIdentityKey(node.id, node.identityKind)
        if (!drawingIds.contains(key)) {
            let id = "state-node-" + drawingIds.size.toString();
            drawingIds[key] = id
            origins[id] = node
        }
    }
    for (node in diagram.nodes) {
        let key = stateIdentityKey(node.id, node.identityKind);
        let id = drawingIds[key]
        var parent: ?String = None
        if (let Some(facts) <- node.facts) {
            if (!facts.declarations.isEmpty()) {
                let scope = facts.declarations[facts.declarations.size - 1].scope
                if (let Some(owner) <- scope.ownerId) {
                    parent = drawingIds.get(stateIdentityKey(owner, scope.ownerIdentityKind))
                }
            }
        } else if (let Some(owner) <- node.parentId) {
            if (let Some(target) <- identities.resolve(owner, None<StateDeclaration>)) {
                parent = drawingIds.get(stateIdentityKey(target.id, target.identityKind))
            }
        }
        nodes.add(StateNode(id, label: node.label, kind: node.kind, parentId: parent))
    }
    for (edge in diagram.transitions) {
        if (let Some(first) <- identities.resolve(edge.source, edge.sourceDeclaration)) {
            if (let Some(second) <- identities.resolve(edge.target, edge.targetDeclaration)) {
                let source = drawingIds[stateIdentityKey(first.id, first.identityKind)]
                let target = drawingIds[stateIdentityKey(second.id, second.identityKind)]
                transitions.add(
                    StateTransition(source, target, label: edge.label, labelPresent: edge.labelPresent,
                        sourceSpan: edge.sourceSpan, targetSpan: edge.targetSpan, labelSpan: edge.labelSpan,
                        statementSpan: edge.statementSpan))
            }
        }
    }
    return StateLegacyDrawingView(
        StateDiagram(diagram.source, direction: diagram.direction, nodes: nodes, transitions: transitions), origins)
}
