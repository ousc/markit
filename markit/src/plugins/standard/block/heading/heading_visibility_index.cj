package markit.plugins.standard.block.heading

import markit.core.editing.SourceAnchor

// Visibility is local to a direct parent. Slug allocation and numbering keep
// their existing document order; neither body nodes nor strings enter here.
public class HeadingVisibilityFact {
    public HeadingVisibilityFact(public let ownerId: Int64, public let parentId: Int64,
        public let level: Int64, public let closable: Bool, public let anchor: SourceAnchor) {}
}
private class HeadingVisibilityBranch {
    let fact: HeadingVisibilityFact
    let left: ?HeadingVisibilityBranch
    let right: ?HeadingVisibilityBranch
    let height: Int64
    let exits: Array<Int64>
    HeadingVisibilityBranch(fact: HeadingVisibilityFact, left: ?HeadingVisibilityBranch,
        right: ?HeadingVisibilityBranch) {
        this.fact = fact; this.left = left; this.right = right
        let first = visibilityHeight(left); let second = visibilityHeight(right)
        height = 1 + if (first > second) { first } else { second }
        exits = Array<Int64>(7, { input =>
            let before = if (let Some(branch) <- left) { branch.exits[input] } else { input }
            let after = visibilityStep(before, fact)
            if (let Some(branch) <- right) { branch.exits[after] } else { after }
        })
    }
}
private func visibilityStep(hidden: Int64, fact: HeadingVisibilityFact): Int64 {
    let before = if (hidden > 0 && fact.level <= hidden) { 0 } else { hidden }
    return if (before == 0 && fact.closable) { fact.level } else { before }
}
private func visibilityHeight(branch: ?HeadingVisibilityBranch): Int64 {
    return if (let Some(value) <- branch) { value.height } else { 0 }
}
private func visibilityBalance(fact: HeadingVisibilityFact, left: ?HeadingVisibilityBranch,
    right: ?HeadingVisibilityBranch): HeadingVisibilityBranch {
    if (visibilityHeight(left) > visibilityHeight(right) + 1) {
        let child = left.getOrThrow()
        if (visibilityHeight(child.left) >= visibilityHeight(child.right)) {
            return HeadingVisibilityBranch(child.fact, child.left, Some(HeadingVisibilityBranch(fact, child.right, right)))
        }
        let middle = child.right.getOrThrow()
        return HeadingVisibilityBranch(middle.fact, Some(HeadingVisibilityBranch(child.fact, child.left, middle.left)),
            Some(HeadingVisibilityBranch(fact, middle.right, right)))
    }
    if (visibilityHeight(right) > visibilityHeight(left) + 1) {
        let child = right.getOrThrow()
        if (visibilityHeight(child.right) >= visibilityHeight(child.left)) {
            return HeadingVisibilityBranch(child.fact, Some(HeadingVisibilityBranch(fact, left, child.left)), child.right)
        }
        let middle = child.left.getOrThrow()
        return HeadingVisibilityBranch(middle.fact, Some(HeadingVisibilityBranch(fact, left, middle.left)),
            Some(HeadingVisibilityBranch(child.fact, middle.right, child.right)))
    }
    return HeadingVisibilityBranch(fact, left, right)
}
private func visibilityBefore(a: HeadingVisibilityFact, b: HeadingVisibilityFact,
    resolve: (SourceAnchor) -> ?Int64): Bool {
    if (a.ownerId == b.ownerId) { return false }
    let first = resolve(a.anchor).getOrThrow(); let second = resolve(b.anchor).getOrThrow()
    return first < second || first == second && a.ownerId < b.ownerId
}
private func visibilitySet(branch: ?HeadingVisibilityBranch, fact: HeadingVisibilityFact,
    resolve: (SourceAnchor) -> ?Int64): HeadingVisibilityBranch {
    if (let Some(value) <- branch) {
        if (visibilityBefore(fact, value.fact, resolve)) {
            return visibilityBalance(value.fact, Some(visibilitySet(value.left, fact, resolve)), value.right)
        }
        if (visibilityBefore(value.fact, fact, resolve)) {
            return visibilityBalance(value.fact, value.left, Some(visibilitySet(value.right, fact, resolve)))
        }
        return HeadingVisibilityBranch(fact, value.left, value.right)
    }
    return HeadingVisibilityBranch(fact, None, None)
}
private func visibilityRemove(branch: ?HeadingVisibilityBranch, fact: HeadingVisibilityFact,
    resolve: (SourceAnchor) -> ?Int64): ?HeadingVisibilityBranch {
    if (branch.isNone()) { return None }; let value = branch.getOrThrow()
    if (visibilityBefore(fact, value.fact, resolve)) {
        return Some(visibilityBalance(value.fact, visibilityRemove(value.left, fact, resolve), value.right))
    }
    if (visibilityBefore(value.fact, fact, resolve)) {
        return Some(visibilityBalance(value.fact, value.left, visibilityRemove(value.right, fact, resolve)))
    }
    if (value.left.isNone()) { return value.right }; if (value.right.isNone()) { return value.left }
    var next = value.right.getOrThrow()
    while (next.left.isSome()) { next = next.left.getOrThrow() }
    return Some(visibilityBalance(next.fact, value.left, visibilityRemove(value.right, next.fact, resolve)))
}
private class HeadingVisibilityScopes {
    let parentId: Int64
    let headings: ?HeadingVisibilityBranch
    let left: ?HeadingVisibilityScopes
    let right: ?HeadingVisibilityScopes
    let height: Int64
    HeadingVisibilityScopes(parentId: Int64, headings: ?HeadingVisibilityBranch,
        left: ?HeadingVisibilityScopes, right: ?HeadingVisibilityScopes) {
        this.parentId = parentId; this.headings = headings; this.left = left; this.right = right
        let first = visibilityScopesHeight(left); let second = visibilityScopesHeight(right)
        height = 1 + if (first > second) { first } else { second }
    }
}
private func visibilityScopesHeight(branch: ?HeadingVisibilityScopes): Int64 {
    return if (let Some(value) <- branch) { value.height } else { 0 }
}
private func visibilityScopesBalance(parentId: Int64, headings: ?HeadingVisibilityBranch,
    left: ?HeadingVisibilityScopes, right: ?HeadingVisibilityScopes): HeadingVisibilityScopes {
    if (visibilityScopesHeight(left) > visibilityScopesHeight(right) + 1) {
        let child = left.getOrThrow()
        if (visibilityScopesHeight(child.left) >= visibilityScopesHeight(child.right)) {
            return HeadingVisibilityScopes(child.parentId, child.headings, child.left,
                Some(HeadingVisibilityScopes(parentId, headings, child.right, right)))
        }
        let middle = child.right.getOrThrow()
        return HeadingVisibilityScopes(middle.parentId, middle.headings,
            Some(HeadingVisibilityScopes(child.parentId, child.headings, child.left, middle.left)),
            Some(HeadingVisibilityScopes(parentId, headings, middle.right, right)))
    }
    if (visibilityScopesHeight(right) > visibilityScopesHeight(left) + 1) {
        let child = right.getOrThrow()
        if (visibilityScopesHeight(child.right) >= visibilityScopesHeight(child.left)) {
            return HeadingVisibilityScopes(child.parentId, child.headings,
                Some(HeadingVisibilityScopes(parentId, headings, left, child.left)), child.right)
        }
        let middle = child.left.getOrThrow()
        return HeadingVisibilityScopes(middle.parentId, middle.headings,
            Some(HeadingVisibilityScopes(parentId, headings, left, middle.left)),
            Some(HeadingVisibilityScopes(child.parentId, child.headings, middle.right, child.right)))
    }
    return HeadingVisibilityScopes(parentId, headings, left, right)
}
private func visibilityScopeGet(branch: ?HeadingVisibilityScopes, parentId: Int64): ?HeadingVisibilityBranch {
    if (branch.isNone()) { return None }; let value = branch.getOrThrow()
    if (parentId == value.parentId) { return value.headings }
    return visibilityScopeGet(if (parentId < value.parentId) { value.left } else { value.right }, parentId)
}
private func visibilityScopeSet(branch: ?HeadingVisibilityScopes, parentId: Int64,
    headings: ?HeadingVisibilityBranch): ?HeadingVisibilityScopes {
    if (branch.isNone()) { return if (headings.isNone()) { None } else { Some(HeadingVisibilityScopes(parentId, headings, None, None)) } }
    let value = branch.getOrThrow()
    if (parentId < value.parentId) {
        return Some(visibilityScopesBalance(value.parentId, value.headings, visibilityScopeSet(value.left, parentId, headings), value.right))
    }
    if (parentId > value.parentId) {
        return Some(visibilityScopesBalance(value.parentId, value.headings, value.left, visibilityScopeSet(value.right, parentId, headings)))
    }
    if (headings.isSome()) { return Some(HeadingVisibilityScopes(parentId, headings, value.left, value.right)) }
    if (value.left.isNone()) { return value.right }; if (value.right.isNone()) { return value.left }
    var next = value.right.getOrThrow()
    while (next.left.isSome()) { next = next.left.getOrThrow() }
    return Some(visibilityScopesBalance(next.parentId, next.headings, value.left, visibilityScopeSet(value.right, next.parentId, None)))
}

public class HeadingScopeVisibilityIndex {
    private let scopes: ?HeadingVisibilityScopes
    public init() { scopes = None }
    private init(scopes: ?HeadingVisibilityScopes) { this.scopes = scopes }
    // Remove in the old coordinate system before applying the new resolver.
    // Deletion can collapse formerly ordered anchors to the same new offset.
    public func updated(removed: Array<HeadingVisibilityFact>, inserted: Array<HeadingVisibilityFact>,
        oldResolve: (SourceAnchor) -> ?Int64, resolve: (SourceAnchor) -> ?Int64): HeadingScopeVisibilityIndex {
        var next = scopes
        for (fact in removed) {
            next = visibilityScopeSet(next, fact.parentId, visibilityRemove(visibilityScopeGet(next, fact.parentId), fact, oldResolve))
        }
        for (fact in inserted) {
            next = visibilityScopeSet(next, fact.parentId, Some(visibilitySet(visibilityScopeGet(next, fact.parentId), fact, resolve)))
        }
        return HeadingScopeVisibilityIndex(next)
    }
    public func stateAt(parentId: Int64, position: Int64, resolve: (SourceAnchor) -> ?Int64): Int64 {
        var cursor = visibilityScopeGet(scopes, parentId); var hidden: Int64 = 0
        while (let Some(branch) <- cursor) {
            if (resolve(branch.fact.anchor).getOrThrow() <= position) {
                if (let Some(left) <- branch.left) { hidden = left.exits[hidden] }
                hidden = visibilityStep(hidden, branch.fact); cursor = branch.right
            } else { cursor = branch.left }
        }
        return hidden
    }
    public func firstAtOrAfter(parentId: Int64, position: Int64,
        resolve: (SourceAnchor) -> ?Int64): ?HeadingVisibilityFact {
        var cursor = visibilityScopeGet(scopes, parentId); var result: ?HeadingVisibilityFact = None
        while (let Some(branch) <- cursor) {
            if (resolve(branch.fact.anchor).getOrThrow() >= position) { result = Some(branch.fact); cursor = branch.left }
            else { cursor = branch.right }
        }
        return result
    }
    public func following(fact: HeadingVisibilityFact, resolve: (SourceAnchor) -> ?Int64): ?HeadingVisibilityFact {
        var cursor = visibilityScopeGet(scopes, fact.parentId); var result: ?HeadingVisibilityFact = None
        while (let Some(branch) <- cursor) {
            if (visibilityBefore(fact, branch.fact, resolve)) { result = Some(branch.fact); cursor = branch.left }
            else { cursor = branch.right }
        }
        return result
    }
}
