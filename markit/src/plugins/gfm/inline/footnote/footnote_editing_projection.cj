package markit.plugins.gfm.inline.footnote

import std.collection.{ArrayList, HashSet}
import markit.core.editing.*
import markit.core.nodes.{Node, NodeExportProjection}
import markit.core.document.PersistentDocumentVersion
import markit.core.session.OwnedEffectSnapshot

public class FootnoteCitation <: OwnedEffectPayload {
    public FootnoteCitation(public let label: String, public let anchor: SourceAnchor,
        public let definitionLabel!: String = "", public let definitionAnchor!: ?SourceAnchor = None) {}
    public func cloneEffectPayload(): OwnedEffectPayload { return this }
}
public class FootnoteDefinitionContribution <: OwnedEffectPayload {
    public FootnoteDefinitionContribution(public let label: String, public let anchor: SourceAnchor) {}
    public func cloneEffectPayload(): OwnedEffectPayload { return this }
}
public func footnoteReferenceKey(id: Int64): String { return "gfm.footnote.reference:${id}" }
public func footnoteDefinitionKey(label: String): String { return "gfm.footnote.definition:" + label }
public func footnoteDefinitionNodeKey(id: Int64): String { return "gfm.footnote.definition-node:${id}" }

private class FootnoteOrderValue {
    public FootnoteOrderValue(public let ownerId: Int64, public let citation: FootnoteCitation) {}
}
private class FootnoteOrderNode {
    let value: FootnoteOrderValue
    let left: ?FootnoteOrderNode
    let right: ?FootnoteOrderNode
    let height: Int64
    let count: Int64
    FootnoteOrderNode(value: FootnoteOrderValue, left: ?FootnoteOrderNode, right: ?FootnoteOrderNode) {
        this.value = value; this.left = left; this.right = right
        let a = footnoteHeight(left); let b = footnoteHeight(right)
        height = 1 + if (a > b) { a } else { b }
        count = 1 + footnoteCount(left) + footnoteCount(right)
    }
}
private func footnoteHeight(node: ?FootnoteOrderNode): Int64 { return node.map({ value => value.height }) ?? 0 }
private func footnoteCount(node: ?FootnoteOrderNode): Int64 { return node.map({ value => value.count }) ?? 0 }
private func footnoteBalance(value: FootnoteOrderValue, left: ?FootnoteOrderNode, right: ?FootnoteOrderNode): FootnoteOrderNode {
    if (footnoteHeight(left) > footnoteHeight(right) + 1) {
        let l = left.getOrThrow()
        if (footnoteHeight(l.left) >= footnoteHeight(l.right)) { return FootnoteOrderNode(l.value, l.left, Some(FootnoteOrderNode(value, l.right, right))) }
        let m = l.right.getOrThrow()
        return FootnoteOrderNode(m.value, Some(FootnoteOrderNode(l.value, l.left, m.left)), Some(FootnoteOrderNode(value, m.right, right)))
    }
    if (footnoteHeight(right) > footnoteHeight(left) + 1) {
        let r = right.getOrThrow()
        if (footnoteHeight(r.right) >= footnoteHeight(r.left)) { return FootnoteOrderNode(r.value, Some(FootnoteOrderNode(value, left, r.left)), r.right) }
        let m = r.left.getOrThrow()
        return FootnoteOrderNode(m.value, Some(FootnoteOrderNode(value, left, m.left)), Some(FootnoteOrderNode(r.value, m.right, r.right)))
    }
    return FootnoteOrderNode(value, left, right)
}
private func footnoteBefore(a: FootnoteOrderValue, b: FootnoteOrderValue, tree: PersistentDocumentVersion): Bool {
    if (a.ownerId == b.ownerId) { return false }
    let x = tree.resolve(a.citation.anchor).getOrThrow(); let y = tree.resolve(b.citation.anchor).getOrThrow()
    return x < y || (x == y && a.ownerId < b.ownerId)
}
private func footnoteSet(node: ?FootnoteOrderNode, value: FootnoteOrderValue, tree: PersistentDocumentVersion): ?FootnoteOrderNode {
    if (let Some(n) <- node) {
        if (footnoteBefore(value, n.value, tree)) { return Some(footnoteBalance(n.value, footnoteSet(n.left, value, tree), n.right)) }
        if (footnoteBefore(n.value, value, tree)) { return Some(footnoteBalance(n.value, n.left, footnoteSet(n.right, value, tree))) }
        return Some(FootnoteOrderNode(value, n.left, n.right))
    }
    return Some(FootnoteOrderNode(value, None, None))
}
private func footnoteRemove(node: ?FootnoteOrderNode, value: FootnoteOrderValue, tree: PersistentDocumentVersion): ?FootnoteOrderNode {
    if (node.isNone()) { return None }; let n = node.getOrThrow()
    if (footnoteBefore(value, n.value, tree)) { return Some(footnoteBalance(n.value, footnoteRemove(n.left, value, tree), n.right)) }
    if (footnoteBefore(n.value, value, tree)) { return Some(footnoteBalance(n.value, n.left, footnoteRemove(n.right, value, tree))) }
    if (n.left.isNone()) { return n.right }; if (n.right.isNone()) { return n.left }
    var next = n.right.getOrThrow()
    while (next.left.isSome()) { next = next.left.getOrThrow() }
    return Some(footnoteBalance(next.value, n.left, footnoteRemove(n.right, next.value, tree)))
}
private func footnoteRank(node: ?FootnoteOrderNode, value: FootnoteOrderValue, tree: PersistentDocumentVersion): Int64 {
    if (node.isNone()) { return 0 }; let n = node.getOrThrow()
    if (footnoteBefore(n.value, value, tree)) { return footnoteCount(n.left) + 1 + footnoteRank(n.right, value, tree) }
    return footnoteRank(n.left, value, tree)
}
private func footnoteWinner(effects: OwnedEffectSnapshot, key: String): ?FootnoteOrderValue {
    if (let Some(effect) <- effects.winner(key)) {
        if (let value: FootnoteCitation <- effect.payload) { return Some(FootnoteOrderValue(effect.ownerId, value)) }
    }
    return None
}

private class FootnoteLabelBucket {
    let label: String
    let entries: ?FootnoteOrderNode
    let left: ?FootnoteLabelBucket
    let right: ?FootnoteLabelBucket
    let height: Int64
    FootnoteLabelBucket(label: String, entries: ?FootnoteOrderNode, left: ?FootnoteLabelBucket, right: ?FootnoteLabelBucket) {
        this.label = label; this.entries = entries; this.left = left; this.right = right
        let a = footnoteBucketHeight(left); let b = footnoteBucketHeight(right)
        height = 1 + if (a > b) { a } else { b }
    }
}
private func footnoteBucketHeight(node: ?FootnoteLabelBucket): Int64 { return node.map({ value => value.height }) ?? 0 }
private func footnoteBucketBalance(label: String, entries: ?FootnoteOrderNode,
    left: ?FootnoteLabelBucket, right: ?FootnoteLabelBucket): FootnoteLabelBucket {
    if (footnoteBucketHeight(left) > footnoteBucketHeight(right) + 1) {
        let l = left.getOrThrow()
        if (footnoteBucketHeight(l.left) >= footnoteBucketHeight(l.right)) { return FootnoteLabelBucket(l.label, l.entries, l.left, Some(FootnoteLabelBucket(label, entries, l.right, right))) }
        let m = l.right.getOrThrow()
        return FootnoteLabelBucket(m.label, m.entries, Some(FootnoteLabelBucket(l.label, l.entries, l.left, m.left)), Some(FootnoteLabelBucket(label, entries, m.right, right)))
    }
    if (footnoteBucketHeight(right) > footnoteBucketHeight(left) + 1) {
        let r = right.getOrThrow()
        if (footnoteBucketHeight(r.right) >= footnoteBucketHeight(r.left)) { return FootnoteLabelBucket(r.label, r.entries, Some(FootnoteLabelBucket(label, entries, left, r.left)), r.right) }
        let m = r.left.getOrThrow()
        return FootnoteLabelBucket(m.label, m.entries, Some(FootnoteLabelBucket(label, entries, left, m.left)), Some(FootnoteLabelBucket(r.label, r.entries, m.right, r.right)))
    }
    return FootnoteLabelBucket(label, entries, left, right)
}
private func footnoteBucket(node: ?FootnoteLabelBucket, label: String): ?FootnoteOrderNode {
    if (node.isNone()) { return None }; let n = node.getOrThrow()
    if (label == n.label) { return n.entries }
    return footnoteBucket(if (label < n.label) { n.left } else { n.right }, label)
}
private func footnoteBucketSet(node: ?FootnoteLabelBucket, label: String, entries: ?FootnoteOrderNode): ?FootnoteLabelBucket {
    if (node.isNone()) { return if (entries.isSome()) { Some(FootnoteLabelBucket(label, entries, None, None)) } else { None } }
    let n = node.getOrThrow()
    if (label < n.label) { return Some(footnoteBucketBalance(n.label, n.entries, footnoteBucketSet(n.left, label, entries), n.right)) }
    if (label > n.label) { return Some(footnoteBucketBalance(n.label, n.entries, n.left, footnoteBucketSet(n.right, label, entries))) }
    if (entries.isSome()) { return Some(FootnoteLabelBucket(label, entries, n.left, n.right)) }
    if (n.left.isNone()) { return n.right }; if (n.right.isNone()) { return n.left }
    var next = n.right.getOrThrow()
    while (next.left.isSome()) { next = next.left.getOrThrow() }
    return Some(footnoteBucketBalance(next.label, next.entries, n.left, footnoteBucketSet(n.right, next.label, None)))
}
private func footnoteCitationVisible(value: FootnoteOrderValue, effects: OwnedEffectSnapshot, tree: PersistentDocumentVersion): Bool {
    if (let Some(anchor) <- value.citation.definitionAnchor) {
        if (let Some(winner) <- effects.winner(footnoteDefinitionKey(value.citation.definitionLabel))) {
            if (let definition: FootnoteDefinitionContribution <- winner.payload) {
                return tree.resolve(anchor).getOrThrow() <= tree.resolve(definition.anchor).getOrThrow()
            }
        }
    }
    return true
}
private func footnoteFirstVisible(node: ?FootnoteOrderNode, effects: OwnedEffectSnapshot,
    tree: PersistentDocumentVersion): ?FootnoteOrderValue {
    if (node.isNone()) { return None }; let n = node.getOrThrow()
    if (let Some(first) <- footnoteFirstVisible(n.left, effects, tree)) { return Some(first) }
    if (footnoteCitationVisible(n.value, effects, tree)) { return Some(n.value) }
    return footnoteFirstVisible(n.right, effects, tree)
}
private func footnoteHasChangedDefinition(node: ?FootnoteOrderNode, labels: HashSet<String>): Bool {
    if (node.isNone()) { return false }; let n = node.getOrThrow()
    return labels.contains(n.value.citation.definitionLabel) || footnoteHasChangedDefinition(n.left, labels) || footnoteHasChangedDefinition(n.right, labels)
}
private func footnoteAffectedDefinitions(node: ?FootnoteLabelBucket, labels: HashSet<String>, affected: HashSet<String>): Unit {
    if (node.isNone()) { return }; let n = node.getOrThrow()
    if (footnoteHasChangedDefinition(n.entries, labels)) { affected.add(n.label) }
    footnoteAffectedDefinitions(n.left, labels, affected); footnoteAffectedDefinitions(n.right, labels, affected)
}

public class FootnoteNumberUpdate {
    public FootnoteNumberUpdate(public let nodeId: Int64, public let number: Int64) {}
}
public class FootnoteDefinitionVisibilityUpdate {
    public FootnoteDefinitionVisibilityUpdate(public let nodeId: Int64, public let visible: Bool) {}
}
private class FootnoteDefinitionHeader {
    let nodeId: Int64
    let value: FootnoteDefinitionContribution
    FootnoteDefinitionHeader(nodeId: Int64, value: FootnoteDefinitionContribution) { this.nodeId = nodeId; this.value = value }
}
private class FootnoteDefinitionHeaders {
    let zero: ?FootnoteDefinitionHeaders
    let one: ?FootnoteDefinitionHeaders
    let value: ?FootnoteDefinitionHeader
    FootnoteDefinitionHeaders(zero: ?FootnoteDefinitionHeaders, one: ?FootnoteDefinitionHeaders, value: ?FootnoteDefinitionHeader) {
        this.zero = zero; this.one = one; this.value = value
    }
}
private func footnoteDefinitionHeader(node: ?FootnoteDefinitionHeaders, id: Int64, bit!: Int64 = 62): ?FootnoteDefinitionHeader {
    if (node.isNone()) { return None }; let n = node.getOrThrow()
    if (bit < 0) { return n.value }
    return footnoteDefinitionHeader(if (((id >> bit) & 1) == 0) { n.zero } else { n.one }, id, bit: bit - 1)
}
private func footnoteDefinitionHeaderSet(node: ?FootnoteDefinitionHeaders, id: Int64,
    value: ?FootnoteDefinitionHeader, bit!: Int64 = 62): ?FootnoteDefinitionHeaders {
    let n = node ?? FootnoteDefinitionHeaders(None, None, None)
    var zero = n.zero; var one = n.one; var current = n.value
    if (bit < 0) { current = value }
    else if (((id >> bit) & 1) == 0) { zero = footnoteDefinitionHeaderSet(zero, id, value, bit: bit - 1) }
    else { one = footnoteDefinitionHeaderSet(one, id, value, bit: bit - 1) }
    if (zero.isNone() && one.isNone() && current.isNone()) { return None }
    return Some(FootnoteDefinitionHeaders(zero, one, current))
}
private func footnoteDefinitionHeaderEffect(effects: OwnedEffectSnapshot, key: String): ?FootnoteDefinitionHeader {
    if (let Some(effect) <- effects.winner(key)) {
        if (let value: FootnoteDefinitionContribution <- effect.payload) { return Some(FootnoteDefinitionHeader(effect.ownerId, value)) }
    }
    return None
}

// Citation headers are indexed by label and source order. Hidden duplicate
// definition bodies keep syntax facts, but do not allocate visible numbers.
public class FootnoteExportProjection <: NodeExportProjection & FootnoteDefinitionLookup {
    private let order: ?FootnoteOrderNode
    private let buckets: ?FootnoteLabelBucket
    private let tree: PersistentDocumentVersion
    private let effects: OwnedEffectSnapshot
    private let definitions: ?FootnoteDefinitionHeaders
    private let definitionOrder: ?FootnoteLabelBucket
    private var changedNumbers: Array<FootnoteNumberUpdate> = []
    private var changedVisibility: Array<FootnoteDefinitionVisibilityUpdate> = []
    public prop numberUpdates: Array<FootnoteNumberUpdate> { get() { return changedNumbers.clone() } }
    public prop visibilityUpdates: Array<FootnoteDefinitionVisibilityUpdate> { get() { return changedVisibility.clone() } }
    private init(order: ?FootnoteOrderNode, buckets: ?FootnoteLabelBucket, definitions: ?FootnoteDefinitionHeaders, definitionOrder: ?FootnoteLabelBucket,
        tree: PersistentDocumentVersion, effects: OwnedEffectSnapshot) {
        this.order = order; this.buckets = buckets; this.definitions = definitions; this.definitionOrder = definitionOrder; this.tree = tree; this.effects = effects
    }
    public prop owner: String { get() { return "FootnotePlugin" } }
    public static func capture(tree: PersistentDocumentVersion, effects: OwnedEffectSnapshot,
        changedKeys: Array<String>, previous: ?NodeExportProjection): FootnoteExportProjection {
        let saved = previous.flatMap({ value => value as FootnoteExportProjection })
        var order = saved.flatMap({ value => value.order }); var buckets = saved.flatMap({ value => value.buckets })
        var definitions = saved.flatMap({ value => value.definitions })
        var definitionOrder = saved.flatMap({ value => value.definitionOrder })
        let affected = HashSet<String>(); let possibleDefinitions = HashSet<String>()
        let changedHeaders = HashSet<Int64>()
        // Remove obsolete candidates with their actual previous order before
        // inserting current candidates. A deletion can clamp old anchors into
        // one point, so mixing the two source domains would reorder ties.
        if (let Some(oldProjection) <- saved) {
            for (key in changedKeys) {
                if (key.startsWith("gfm.footnote.reference:")) {
                    if (let Some(old) <- footnoteWinner(oldProjection.effects, key)) {
                        let label = old.citation.label; affected.add(label)
                        buckets = footnoteBucketSet(buckets, label, footnoteRemove(footnoteBucket(buckets, label), old, oldProjection.tree))
                    }
                } else if (key.startsWith("gfm.footnote.definition-node:")) {
                    if (let Some(old) <- footnoteDefinitionHeaderEffect(oldProjection.effects, key)) {
                        let value = FootnoteOrderValue(old.nodeId, FootnoteCitation(old.value.label, old.value.anchor))
                        definitionOrder = footnoteBucketSet(definitionOrder, old.value.label,
                            footnoteRemove(footnoteBucket(definitionOrder, old.value.label), value, oldProjection.tree))
                        definitions = footnoteDefinitionHeaderSet(definitions, old.nodeId, None); possibleDefinitions.add(old.value.label); changedHeaders.add(old.nodeId)
                    }
                }
            }
        }
        for (key in changedKeys) {
            if (key.startsWith("gfm.footnote.reference:")) {
                if (let Some(current) <- footnoteWinner(effects, key)) {
                    let label = current.citation.label; affected.add(label)
                    buckets = footnoteBucketSet(buckets, label, footnoteSet(footnoteBucket(buckets, label), current, tree))
                }
            } else if (key.startsWith("gfm.footnote.definition-node:")) {
                if (let Some(current) <- footnoteDefinitionHeaderEffect(effects, key)) {
                    let value = FootnoteOrderValue(current.nodeId, FootnoteCitation(current.value.label, current.value.anchor))
                    definitionOrder = footnoteBucketSet(definitionOrder, current.value.label,
                        footnoteSet(footnoteBucket(definitionOrder, current.value.label), value, tree))
                    definitions = footnoteDefinitionHeaderSet(definitions, current.nodeId, Some(current)); possibleDefinitions.add(current.value.label); changedHeaders.add(current.nodeId)
                }
            } else if (key.startsWith("gfm.footnote.definition:")) { possibleDefinitions.add(key["gfm.footnote.definition:".size..]) }
        }
        let changedDefinitions = HashSet<String>()
        for (label in possibleDefinitions) {
            let before = saved.flatMap({ value => value.effects.winner(footnoteDefinitionKey(label)) })
            let current = effects.winner(footnoteDefinitionKey(label))
            var changed = before.isNone() != current.isNone()
            if (before.isSome() && current.isSome()) {
                let old = (before.getOrThrow().payload as FootnoteDefinitionContribution).getOrThrow()
                let next = (current.getOrThrow().payload as FootnoteDefinitionContribution).getOrThrow()
                changed = before.getOrThrow().ownerId != current.getOrThrow().ownerId ||
                    tree.resolve(old.anchor).getOrThrow() != tree.resolve(next.anchor).getOrThrow()
            }
            if (changed) { changedDefinitions.add(label) }
        }
        if (!changedDefinitions.isEmpty()) { footnoteAffectedDefinitions(buckets, changedDefinitions, affected) }
        var numbersMayChange = false
        if (let Some(oldProjection) <- saved) {
            for (label in affected) {
                if (let Some(old) <- oldProjection.first(label)) { order = footnoteRemove(order, old, oldProjection.tree) }
            }
        }
        for (label in affected) {
            let old = saved.flatMap({ value => value.first(label) })
            let current = footnoteFirstVisible(footnoteBucket(buckets, label), effects, tree)
            if (old.isNone() != current.isNone()) { numbersMayChange = true }
            if (let Some(value) <- current) {
                order = footnoteSet(order, value, tree)
                if (let Some(before) <- old) {
                    if (saved.getOrThrow().tree.resolve(before.citation.anchor).getOrThrow() != tree.resolve(value.citation.anchor).getOrThrow()) { numbersMayChange = true }
                }
            }
        }
        let next = FootnoteExportProjection(order, buckets, definitions, definitionOrder, tree, effects)
        if (let Some(oldProjection) <- saved) {
            let numbers = ArrayList<FootnoteNumberUpdate>()
            if (numbersMayChange) {
                next.collectNumberChanges(buckets, oldProjection, numbers)
                next.collectDefinitionNumberChanges(definitions, oldProjection, numbers)
            }
            let visibility = ArrayList<FootnoteDefinitionVisibilityUpdate>()
            if (!changedDefinitions.isEmpty()) {
                next.collectVisibilityChanges(definitions, oldProjection, changedDefinitions, visibility)
            }
            for (id in changedHeaders) {
                if (let Some(header) <- footnoteDefinitionHeader(definitions, id)) {
                    if (!changedDefinitions.contains(header.value.label)) { next.collectVisibilityChange(header, oldProjection, visibility) }
                    if (!numbersMayChange) { next.collectDefinitionNumberChange(header, oldProjection, numbers) }
                }
            }
            next.changedNumbers = numbers.toArray(); next.changedVisibility = visibility.toArray()
        }
        return next
    }
    private func first(label: String): ?FootnoteOrderValue { return footnoteFirstVisible(footnoteBucket(buckets, label), effects, tree) }
    public func numberFor(label: String): Int64 {
        if (let Some(value) <- first(label)) { return footnoteRank(order, value, tree) + 1 }
        return 0
    }
    // Keep the first visible definition, including the legacy empty-body
    // case before the nonempty semantic winner. The label/order index avoids
    // root DFS and binds the lookup to this immutable source/effects version.
    public func definitionFor(label: String): ?FootnoteDefinitionNode {
        if (let Some(entries) <- footnoteBucket(definitionOrder, label)) {
            var first = entries
            while (let Some(left) <- first.left) { first = left }
            if (tree.raw(first.value.ownerId).isSome()) {
                return tree.materializeLegacy(nodeId: Some(first.value.ownerId)) as FootnoteDefinitionNode
            }
        }
        return None
    }
    public func definitionVisible(nodeId: Int64): Bool {
        if (let Some(header) <- footnoteDefinitionHeader(definitions, nodeId)) {
            if (let Some(winner) <- effects.winner(footnoteDefinitionKey(header.value.label))) {
                if (let value: FootnoteDefinitionContribution <- winner.payload) {
                    return tree.resolve(header.value.anchor).getOrThrow() <= tree.resolve(value.anchor).getOrThrow()
                }
            }
        }
        return true
    }
    private func collectNumberMembers(node: ?FootnoteOrderNode, number: Int64, previous: FootnoteExportProjection,
        output: ArrayList<FootnoteNumberUpdate>): Unit {
        if (node.isNone()) { return }; let n = node.getOrThrow()
        collectNumberMembers(n.left, number, previous, output)
        if (previous.tree.raw(n.value.ownerId).isSome() && tree.raw(n.value.ownerId).isSome() && footnoteCitationVisible(n.value, effects, tree)) {
            output.add(FootnoteNumberUpdate(n.value.ownerId, number))
        }
        collectNumberMembers(n.right, number, previous, output)
    }
    private func collectNumberChanges(node: ?FootnoteLabelBucket, previous: FootnoteExportProjection,
        output: ArrayList<FootnoteNumberUpdate>): Unit {
        if (node.isNone()) { return }; let n = node.getOrThrow()
        let number = numberFor(n.label)
        if (number != previous.numberFor(n.label)) { collectNumberMembers(n.entries, number, previous, output) }
        collectNumberChanges(n.left, previous, output); collectNumberChanges(n.right, previous, output)
    }
    private func definitionNumber(header: FootnoteDefinitionHeader): Int64 {
        if (let Some(first) <- first(header.value.label)) {
            if (tree.resolve(first.citation.anchor).getOrThrow() < tree.resolve(header.value.anchor).getOrThrow()) {
                return numberFor(header.value.label)
            }
        }
        return 0
    }
    private func collectDefinitionNumberChange(header: FootnoteDefinitionHeader, previous: FootnoteExportProjection,
        output: ArrayList<FootnoteNumberUpdate>): Unit {
        if (let Some(old) <- footnoteDefinitionHeader(previous.definitions, header.nodeId)) {
            let number = definitionNumber(header)
            if (tree.raw(header.nodeId).isSome() && definitionVisible(header.nodeId) && number != previous.definitionNumber(old)) {
                output.add(FootnoteNumberUpdate(header.nodeId, number))
            }
        }
    }
    private func collectDefinitionNumberChanges(node: ?FootnoteDefinitionHeaders, previous: FootnoteExportProjection,
        output: ArrayList<FootnoteNumberUpdate>): Unit {
        if (node.isNone()) { return }; let n = node.getOrThrow()
        if (let Some(header) <- n.value) { collectDefinitionNumberChange(header, previous, output) }
        collectDefinitionNumberChanges(n.zero, previous, output); collectDefinitionNumberChanges(n.one, previous, output)
    }
    private func collectVisibilityChange(header: FootnoteDefinitionHeader, previous: FootnoteExportProjection,
        output: ArrayList<FootnoteDefinitionVisibilityUpdate>): Unit {
        let visible = definitionVisible(header.nodeId)
        let old = footnoteDefinitionHeader(previous.definitions, header.nodeId)
        if ((old.isSome() && visible != previous.definitionVisible(header.nodeId)) || (old.isNone() && !visible)) {
            output.add(FootnoteDefinitionVisibilityUpdate(header.nodeId, visible))
        }
    }
    private func collectVisibilityChanges(node: ?FootnoteDefinitionHeaders, previous: FootnoteExportProjection,
        labels: HashSet<String>, output: ArrayList<FootnoteDefinitionVisibilityUpdate>): Unit {
        if (node.isNone()) { return }; let n = node.getOrThrow()
        if (let Some(header) <- n.value) {
            if (labels.contains(header.value.label)) { collectVisibilityChange(header, previous, output) }
        }
        collectVisibilityChanges(n.zero, previous, labels, output); collectVisibilityChanges(n.one, previous, labels, output)
    }
    public func project(root: Node): Unit {
        if (let reference: FootnoteReferenceNode <- root) {
            reference.applyFootnoteNumber(numberFor(reference.footnoteId))
            reference.definitionLookup = Some(this)
        }
        if (let definition: FootnoteDefinitionNode <- root) {
            var number: Int64 = 0
            if (let Some(first) <- first(definition.footnoteId)) {
                if (tree.resolve(first.citation.anchor).getOrThrow() < definition.sourceSpan.startByte) { number = numberFor(definition.footnoteId) }
            }
            definition.applyFootnoteNumber(number)
        }
        let retained = ArrayList<Node>(); var changed = false
        for (child in root.children) {
            if (let definition: FootnoteDefinitionNode <- child) {
                if (let Some(winner) <- effects.winner(footnoteDefinitionKey(definition.footnoteId))) {
                    if (let value: FootnoteDefinitionContribution <- winner.payload) {
                        if (definition.sourceSpan.startByte > tree.resolve(value.anchor).getOrThrow()) { changed = true; continue }
                    }
                }
            }
            project(child); retained.add(child)
        }
        if (changed) { root.children.clear(); for (child in retained) { root.addChild(child) } }
    }
}

public class FootnoteDefinitionScope <: IncrementalStatePayload {
    public FootnoteDefinitionScope(public let label: String, public let anchor: SourceAnchor) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "footnote-definition:${label}:${anchor.byteOffset}" }
}
