package markit.plugins.standard.block.heading

import std.collection.ArrayList
import markit.core.document.PersistentDocumentVersion
import markit.core.editing.{SourceAnchor, SourceVersionIdentity}
import markit.core.nodes.{Node, NodeExportProjection}
import markit.core.session.OwnedEffectSnapshot

public class HeadingVisibilityRange {
    public HeadingVisibilityRange(public let parentId: Int64, public let start: Int64,
        public let end: Int64, public let visible: Bool) {}
}
private class HeadingVisibilityDamage {
    HeadingVisibilityDamage(public let parentId: Int64, public let position: Int64) {}
}

public class HeadingExportProjection <: NodeExportProjection {
    public prop owner: String { get() { return "HeadingPlugin" } }
    public let tree: PersistentDocumentVersion
    public let effects: OwnedEffectSnapshot
    public let scopes: HeadingScopeVisibilityIndex
    public let enabled: Bool
    private let ranges: Array<HeadingVisibilityRange>
    public prop visibilityRanges: Array<HeadingVisibilityRange> { get() { return ranges.clone() } }
    public HeadingExportProjection(tree: PersistentDocumentVersion, effects: OwnedEffectSnapshot,
        scopes: HeadingScopeVisibilityIndex, enabled: Bool, ranges: Array<HeadingVisibilityRange>) {
        this.tree = tree; this.effects = effects; this.scopes = scopes; this.enabled = enabled; this.ranges = ranges.clone()
    }
    public func visible(nodeId: Int64): Bool {
        if (!enabled) { return true }
        var cursor = tree.raw(nodeId)
        while (let Some(node) <- cursor) {
            let parent = tree.parentOf(node.identity.nodeId)
            if (parent.isNone()) { return true }
            let parentNode = parent.getOrThrow().syntax
            if (scopes.stateAt(parentNode.identity.nodeId, tree.resolve(node.startAnchor).getOrThrow(),
                { anchor: SourceAnchor => tree.resolve(anchor) }) != 0) { return false }
            cursor = Some(parentNode)
        }
        return true
    }
    // Full exports own a fresh typed graph. Reuse the legacy per-parent pass;
    // shallow pilot exports only need the logarithmic scope query above.
    public func project(root: Node): Unit {
        let shown = visible(root.id)
        if (let heading: EditingHeadingNode <- root) { heading.visible = shown }
        if (!shown) { root.setString("render", "false"); return }
        if (!root.children.isEmpty()) {
            let children = rewriteHeadingVisibility(root.children, enabled)
            root.children.clear()
            for (child in children) { root.addChild(child) }
        }
    }
}

private func visibilityFact(tree: PersistentDocumentVersion, value: HeadingContribution): ?HeadingVisibilityFact {
    let parent = tree.parentOf(value.ownerId)
    if (parent.isNone()) { return None }
    let anchor = value.anchor ?? SourceAnchor(SourceVersionIdentity(tree.documentId, tree.version), value.order)
    return Some(HeadingVisibilityFact(value.ownerId, parent.getOrThrow().syntax.identity.nodeId,
        value.level, value.closable, anchor))
}
private func visibilityContribution(effects: OwnedEffectSnapshot, key: String): ?HeadingContribution {
    if (let Some(effect) <- effects.winner(key)) { return effect.payload as HeadingContribution }
    return None
}
private func visibilityChildAt(tree: PersistentDocumentVersion, parentId: Int64, position: Int64): Int64 {
    let parent = tree.raw(parentId).getOrThrow(); var low: Int64 = 0; var high = parent.childCount
    while (low < high) {
        let middle = low + (high - low) / 2
        if (tree.resolve(parent.childAt(middle).startAnchor).getOrThrow() < position) { low = middle + 1 } else { high = middle }
    }
    if (low > 0 && tree.resolve(parent.childAt(low - 1).endAnchor).getOrThrow() >= position) { low -= 1 }
    return low
}
private func visibilityDamage(damages: ArrayList<HeadingVisibilityDamage>, fact: HeadingVisibilityFact,
    tree: PersistentDocumentVersion): Unit {
    if (tree.raw(fact.parentId).isNone()) { return }
    let position = tree.resolve(fact.anchor).getOrThrow()
    for (damage in damages) { if (damage.parentId == fact.parentId && damage.position == position) { return } }
    damages.add(HeadingVisibilityDamage(fact.parentId, position))
}
private func visibilityRanges(previous: HeadingExportProjection, tree: PersistentDocumentVersion,
    scopes: HeadingScopeVisibilityIndex, damages: ArrayList<HeadingVisibilityDamage>): Array<HeadingVisibilityRange> {
    let result = ArrayList<HeadingVisibilityRange>()
    let resolve = { anchor: SourceAnchor => tree.resolve(anchor) }
    for (damage in damages) {
        let parent = tree.raw(damage.parentId).getOrThrow()
        var start = visibilityChildAt(tree, damage.parentId, damage.position)
        var hidden = scopes.stateAt(damage.parentId, damage.position, resolve)
        var cursor = scopes.firstAtOrAfter(damage.parentId, damage.position, resolve)
        while (let Some(fact) <- cursor) {
            let position = resolve(fact.anchor).getOrThrow()
            let rank = parent.childPosition(fact.ownerId)
            // A stable successor with equal continuation closes this actual
            // visibility damage; later unrelated body nodes remain untouched.
            if (position > damage.position) {
                if (let Some(old) <- visibilityContribution(previous.effects, headingContributionKey(fact.ownerId))) {
                    if (let Some(oldFact) <- visibilityFact(previous.tree, old)) {
                        if (oldFact.parentId == fact.parentId && oldFact.level == fact.level && oldFact.closable == fact.closable &&
                            previous.scopes.stateAt(oldFact.parentId, previous.tree.resolve(oldFact.anchor).getOrThrow(),
                                { anchor: SourceAnchor => previous.tree.resolve(anchor) }) == scopes.stateAt(fact.parentId, position, resolve)) {
                            if (rank > start) { result.add(HeadingVisibilityRange(damage.parentId, start, rank, hidden == 0)) }
                            start = parent.childCount; break
                        }
                    }
                }
            }
            if (rank > start) { result.add(HeadingVisibilityRange(damage.parentId, start, rank, hidden == 0)) }
            start = rank; hidden = scopes.stateAt(damage.parentId, position, resolve)
            cursor = scopes.following(fact, resolve)
        }
        if (start < parent.childCount) { result.add(HeadingVisibilityRange(damage.parentId, start, parent.childCount, hidden == 0)) }
    }
    return result.toArray()
}

public func captureHeadingExportProjection(tree: PersistentDocumentVersion, effects: OwnedEffectSnapshot,
    changedKeys: Array<String>, previous: ?NodeExportProjection): HeadingExportProjection {
    let old = previous.flatMap({ value => value as HeadingExportProjection })
    let ordered = headingIndexFor(effects)
    let enabled = if (let Some(index) <- ordered) { index.visibilityEnabled } else { false }
    let removed = ArrayList<HeadingVisibilityFact>(); let inserted = ArrayList<HeadingVisibilityFact>()
    let damages = ArrayList<HeadingVisibilityDamage>()
    if (let Some(before) <- old) {
        for (key in changedKeys) {
            let prior = visibilityContribution(before.effects, key)
            let current = visibilityContribution(effects, key)
            let priorFact = prior.flatMap({ value => visibilityFact(before.tree, value) })
            let currentFact = current.flatMap({ value => visibilityFact(tree, value) })
            if (priorFact.isSome() && currentFact.isSome()) {
                let first = priorFact.getOrThrow(); let second = currentFact.getOrThrow()
                if (first.ownerId == second.ownerId && first.parentId == second.parentId &&
                    first.level == second.level && first.closable == second.closable) { continue }
            }
            if (let Some(fact) <- priorFact) { removed.add(fact) }
            if (let Some(fact) <- currentFact) { inserted.add(fact) }
        }
    } else if (let Some(index) <- ordered) {
        for (i in 0..index.size) {
            if (let Some(fact) <- visibilityFact(tree, index.at(i).getOrThrow().contribution)) { inserted.add(fact) }
        }
    }
    // Reparsing a title can allocate a new owner while preserving precisely
    // the same scoped transition at the same physical boundary. Update its
    // identity in the persistent tree without invalidating any body range.
    let paired = Array<Bool>(inserted.size, repeat: false)
    for (prior in removed) {
        var matchAt: Int64 = -1
        for (i in 0..inserted.size) {
            let current = inserted[i]
            if (!paired[i] && prior.parentId == current.parentId && prior.level == current.level &&
                prior.closable == current.closable && tree.resolve(prior.anchor) == tree.resolve(current.anchor)) {
                matchAt = i; break
            }
        }
        if (matchAt >= 0) { paired[matchAt] = true } else { visibilityDamage(damages, prior, tree) }
    }
    for (i in 0..inserted.size) { if (!paired[i]) { visibilityDamage(damages, inserted[i], tree) } }
    let base = old.map({ value => value.scopes }) ?? HeadingScopeVisibilityIndex()
    let oldTree = old.map({ value => value.tree }) ?? tree
    let scopes = base.updated(removed.toArray(), inserted.toArray(),
        { anchor: SourceAnchor => oldTree.resolve(anchor) }, { anchor: SourceAnchor => tree.resolve(anchor) })
    let ranges: Array<HeadingVisibilityRange> = if (enabled && old.isSome()) {
        visibilityRanges(old.getOrThrow(), tree, scopes, damages)
    } else { [] }
    return HeadingExportProjection(tree, effects, scopes, enabled, ranges)
}
