package markit.plugins.anchor

// Immutable per-section list counts. Snapshots share untouched branches instead
// of cloning a growing HashMap for every list/item checkpoint.
internal class AutoAnchorCounter {
    internal AutoAnchorCounter(public let key: String, public let value: Int64,
        public let left: ?AutoAnchorCounter, public let right: ?AutoAnchorCounter) {
        height = 1 + maxHeight(left, right)
    }
    public let height: Int64
    private static func maxHeight(left: ?AutoAnchorCounter, right: ?AutoAnchorCounter): Int64 {
        let a = autoAnchorCounterHeight(left); let b = autoAnchorCounterHeight(right)
        return if (a > b) { a } else { b }
    }
}
private func autoAnchorCounterHeight(root: ?AutoAnchorCounter): Int64 {
    return root.map({ value => value.height }) ?? 0
}
internal func autoAnchorCounterGet(root: ?AutoAnchorCounter, key: String): Int64 {
    if (let Some(node) <- root) {
        if (key == node.key) { return node.value }
        return autoAnchorCounterGet(if (key < node.key) { node.left } else { node.right }, key)
    }; return 0
}
private func autoAnchorCounterBalance(key: String, value: Int64,
    left: ?AutoAnchorCounter, right: ?AutoAnchorCounter): AutoAnchorCounter {
    if (autoAnchorCounterHeight(left) > autoAnchorCounterHeight(right) + 1) {
        let l = left.getOrThrow()
        if (autoAnchorCounterHeight(l.left) >= autoAnchorCounterHeight(l.right)) {
            return AutoAnchorCounter(l.key, l.value, l.left, Some(AutoAnchorCounter(key, value, l.right, right)))
        }
        let m = l.right.getOrThrow()
        return AutoAnchorCounter(m.key, m.value, Some(AutoAnchorCounter(l.key, l.value, l.left, m.left)),
            Some(AutoAnchorCounter(key, value, m.right, right)))
    }
    if (autoAnchorCounterHeight(right) > autoAnchorCounterHeight(left) + 1) {
        let r = right.getOrThrow()
        if (autoAnchorCounterHeight(r.right) >= autoAnchorCounterHeight(r.left)) {
            return AutoAnchorCounter(r.key, r.value, Some(AutoAnchorCounter(key, value, left, r.left)), r.right)
        }
        let m = r.left.getOrThrow()
        return AutoAnchorCounter(m.key, m.value, Some(AutoAnchorCounter(key, value, left, m.left)),
            Some(AutoAnchorCounter(r.key, r.value, m.right, r.right)))
    }
    return AutoAnchorCounter(key, value, left, right)
}
internal func autoAnchorCounterSet(root: ?AutoAnchorCounter, key: String, value: Int64): ?AutoAnchorCounter {
    if (let Some(node) <- root) {
        if (key == node.key) {
            if (value == node.value) { return root }
            return Some(AutoAnchorCounter(key, value, node.left, node.right))
        }
        return Some(if (key < node.key) {
            autoAnchorCounterBalance(node.key, node.value, autoAnchorCounterSet(node.left, key, value), node.right)
        } else { autoAnchorCounterBalance(node.key, node.value, node.left, autoAnchorCounterSet(node.right, key, value)) })
    }; return Some(AutoAnchorCounter(key, value, None, None))
}
internal func autoAnchorCounterRemove(root: ?AutoAnchorCounter, key: String): ?AutoAnchorCounter {
    if (root.isNone()) { return None }; let n = root.getOrThrow()
    if (key < n.key) { return Some(autoAnchorCounterBalance(n.key, n.value, autoAnchorCounterRemove(n.left, key), n.right)) }
    if (key > n.key) { return Some(autoAnchorCounterBalance(n.key, n.value, n.left, autoAnchorCounterRemove(n.right, key))) }
    if (n.left.isNone()) { return n.right }; if (n.right.isNone()) { return n.left }
    var first = n.right.getOrThrow()
    while (let Some(next) <- first.left) { first = next }
    return Some(autoAnchorCounterBalance(first.key, first.value, n.left, autoAnchorCounterRemove(n.right, first.key)))
}
private func autoAnchorCountersEqual(a: ?AutoAnchorCounter, b: ?AutoAnchorCounter): Bool {
    if (a.isNone() || b.isNone()) { return a.isNone() && b.isNone() }
    let left = a.getOrThrow(); let right = b.getOrThrow()
    if (refEq(left, right)) { return true }
    return left.key == right.key && left.value == right.value &&
        autoAnchorCountersEqual(left.left, right.left) && autoAnchorCountersEqual(left.right, right.right)
}
internal class AutoAnchorContinuation {
    private let values: Array<Int64>
    public prop sections: Array<Int64> { get() { return values.clone() } }
    internal AutoAnchorContinuation(sections: Array<Int64>, public let prefix: String,
        public let code: Int64, public let math: Int64, public let table: Int64,
        public let block: Int64, public let lists: ?AutoAnchorCounter) { values = sections.clone() }
    public func same(other: AutoAnchorContinuation): Bool {
        if (prefix != other.prefix || code != other.code || math != other.math || table != other.table || block != other.block) { return false }
        for (i in 0..6) { if (values[i] != other.values[i]) { return false } }
        return autoAnchorCountersEqual(lists, other.lists)
    }
}
