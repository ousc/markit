package markit.plugins.anchor

// Plugin-owned immutable identity lookup; old projections never mutate or keep
// a chain of earlier projections. Removing a subtree prunes its dead keys.
internal class AutoAnchorIndex<T> {
    internal AutoAnchorIndex(public let zero: ?AutoAnchorIndex<T>,
        public let one: ?AutoAnchorIndex<T>, public let value: ?T) {}
}
internal func autoAnchorGet<T>(root: ?AutoAnchorIndex<T>, id: Int64, bit!: Int64 = 62): ?T {
    if (root.isNone()) { return None }; let n = root.getOrThrow()
    if (bit < 0) { return n.value }
    return autoAnchorGet(if (((id >> bit) & 1) == 0) { n.zero } else { n.one }, id, bit: bit - 1)
}
internal func autoAnchorSet<T>(root: ?AutoAnchorIndex<T>, id: Int64, value: ?T,
    bit!: Int64 = 62): ?AutoAnchorIndex<T> {
    let n = root ?? AutoAnchorIndex<T>(None, None, None)
    var zero = n.zero; var one = n.one; var entry = n.value
    if (bit < 0) { entry = value }
    else if (((id >> bit) & 1) == 0) { zero = autoAnchorSet(zero, id, value, bit: bit - 1) }
    else { one = autoAnchorSet(one, id, value, bit: bit - 1) }
    if (zero.isNone() && one.isNone() && entry.isNone()) { return None }
    return Some(AutoAnchorIndex<T>(zero, one, entry))
}

internal class AutoAnchorSequence {
    public let count: Int64
    public let height: Int64
    private let value: ?AutoAnchorMemo
    private let left: ?AutoAnchorSequence
    private let right: ?AutoAnchorSequence
    internal AutoAnchorSequence(value: AutoAnchorMemo) {
        this.value = Some(value); left = None; right = None; count = 1; height = 1
    }
    private init(left: AutoAnchorSequence, right: AutoAnchorSequence) {
        value = None; this.left = Some(left); this.right = Some(right)
        count = left.count + right.count
        height = 1 + if (left.height > right.height) { left.height } else { right.height }
    }
    public func at(index: Int64): AutoAnchorMemo {
        if (index < 0 || index >= count) { throw IllegalArgumentException("Invalid anchor child checkpoint") }
        if (let Some(node) <- value) { return node }
        let l = left.getOrThrow()
        return if (index < l.count) { l.at(index) } else { right.getOrThrow().at(index - l.count) }
    }
    private static func balance(l: AutoAnchorSequence, r: AutoAnchorSequence): AutoAnchorSequence {
        if (l.height > r.height + 1) {
            let a = l.left.getOrThrow(); let b = l.right.getOrThrow()
            if (a.height >= b.height) { return AutoAnchorSequence(a, AutoAnchorSequence(b, r)) }
            return AutoAnchorSequence(AutoAnchorSequence(a, b.left.getOrThrow()), AutoAnchorSequence(b.right.getOrThrow(), r))
        }
        if (r.height > l.height + 1) {
            let a = r.left.getOrThrow(); let b = r.right.getOrThrow()
            if (b.height >= a.height) { return AutoAnchorSequence(AutoAnchorSequence(l, a), b) }
            return AutoAnchorSequence(AutoAnchorSequence(l, a.left.getOrThrow()), AutoAnchorSequence(a.right.getOrThrow(), b))
        }
        return AutoAnchorSequence(l, r)
    }
    public static func join(left: ?AutoAnchorSequence, right: ?AutoAnchorSequence): ?AutoAnchorSequence {
        if (left.isNone()) { return right }; if (right.isNone()) { return left }
        let l = left.getOrThrow(); let r = right.getOrThrow()
        if (l.height > r.height + 1) { return Some(balance(l.left.getOrThrow(), join(l.right, right).getOrThrow())) }
        if (r.height > l.height + 1) { return Some(balance(join(left, r.left).getOrThrow(), r.right.getOrThrow())) }
        return Some(AutoAnchorSequence(l, r))
    }
    public static func split(root: ?AutoAnchorSequence, index: Int64): (?AutoAnchorSequence, ?AutoAnchorSequence) {
        if (root.isNone()) { return (None, None) }
        let n = root.getOrThrow()
        if (index <= 0) { return (None, root) }; if (index >= n.count) { return (root, None) }
        let l = n.left.getOrThrow()
        if (index < l.count) {
            let (before, after) = split(n.left, index)
            return (before, join(after, n.right))
        }
        let (before, after) = split(n.right, index - l.count)
        return (join(n.left, before), after)
    }
}
