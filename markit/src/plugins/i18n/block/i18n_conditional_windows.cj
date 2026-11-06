package markit.plugins.i18n.block

import std.collection.{ArrayList, HashSet}
import markit.core.editing.{IncrementalStatePayload, SourceAnchor, AnchorAffinity}
import markit.core.nodes.{Node, RawSyntaxNode}

private class I18nConditionalWindow {
    public I18nConditionalWindow(public let owner: Int64, public let start: SourceAnchor, public let end: SourceAnchor) {}
}

// This index contains physical dependency ranges, not another syntax tree.
// Snapshots and in-flight ranges share an immutable root; only a structural
// conditional-region change replaces its metadata arrays.
public class I18nConditionalWindows <: IncrementalStatePayload {
    private let windows: Array<I18nConditionalWindow>
    private let maximumEnds: Array<SourceAnchor>
    private let signature: String
    public I18nConditionalWindows() { windows = []; maximumEnds = []; signature = "" }
    public init(root: RawSyntaxNode, resolve: (SourceAnchor) -> ?Int64) {
        let entries = ArrayList<I18nConditionalWindow>(); i18nRawWindows(root, entries)
        windows = entries.toArray(); maximumEnds = i18nWindowMaximums(windows, resolve)
        signature = i18nWindowSignature(windows)
    }
    private init(values: Array<I18nConditionalWindow>, resolve: (SourceAnchor) -> ?Int64) {
        windows = values; maximumEnds = i18nWindowMaximums(values, resolve); signature = i18nWindowSignature(values)
    }
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "i18n.conditional.windows.v1:${signature}" }
    public func ownerAt(start: Int64, end: Int64, resolve: (SourceAnchor) -> ?Int64): ?Int64 {
        var low: Int64 = 0; var high = windows.size
        while (low < high) {
            let middle = low + (high - low) / 2
            if (resolve(windows[middle].start).getOrThrow() <= end) { low = middle + 1 } else { high = middle }
        }
        let limit = low
        if (limit == 0 || resolve(maximumEnds[limit - 1]).getOrThrow() <= start) { return None }
        low = 0; high = limit
        while (low < high) {
            let middle = low + (high - low) / 2
            if (resolve(maximumEnds[middle]).getOrThrow() <= start) { low = middle + 1 } else { high = middle }
        }
        return Some(windows[low].owner)
    }
    public func changed(removed: Array<Int64>, inserted: Array<Node>, resolve: (SourceAnchor) -> ?Int64): I18nConditionalWindows {
        let gone = HashSet<Int64>(); for (id in removed) { gone.add(id) }
        let kept = ArrayList<I18nConditionalWindow>()
        for (window in windows) { if (!gone.contains(window.owner)) { kept.add(window) } }
        let added = ArrayList<I18nConditionalWindow>(); for (node in inserted) { i18nNodeWindows(node, added) }
        let merged = ArrayList<I18nConditionalWindow>(); var left: Int64 = 0; var right: Int64 = 0
        while (left < kept.size || right < added.size) {
            if (right == added.size || left < kept.size && resolve(kept[left].start).getOrThrow() <= resolve(added[right].start).getOrThrow()) {
                merged.add(kept[left]); left += 1
            } else { merged.add(added[right]); right += 1 }
        }
        return I18nConditionalWindows(merged.toArray(), resolve)
    }
}
private func i18nRawWindows(raw: RawSyntaxNode, result: ArrayList<I18nConditionalWindow>): Unit {
    if (let data: I18nBlockPayload <- raw.payload) {
        if (let Some(end) <- data.data.deepFallbackEnd) { result.add(I18nConditionalWindow(raw.identity.nodeId, data.data.deepPrefixStart ?? raw.startAnchor, end)) }
    }
    for (at in 0..raw.childCount) { i18nRawWindows(raw.childAt(at), result) }
}
private func i18nNodeWindows(node: Node, result: ArrayList<I18nConditionalWindow>): Unit {
    if (let Some(data) <- i18nBlockData(node)) {
        if (let Some(end) <- data.deepFallbackEnd) {
            let origin = if (data.deepPrefixStart.isSome()) { data.deepPrefixStart } else { data.raw.mapByte(0, AnchorAffinity.Before) }
            if (let Some(start) <- origin) {
                result.add(I18nConditionalWindow(node.id, start, end))
            }
        }
    }
    for (child in node.children) { i18nNodeWindows(child, result) }
}
private func i18nWindowMaximums(windows: Array<I18nConditionalWindow>, resolve: (SourceAnchor) -> ?Int64): Array<SourceAnchor> {
    let ends = ArrayList<SourceAnchor>()
    for (window in windows) {
        let last = if (ends.isEmpty()) { window.end } else { ends[ends.size - 1] }
        ends.add(if (resolve(window.end).getOrThrow() > resolve(last).getOrThrow()) { window.end } else { last })
    }
    return ends.toArray()
}
private func i18nWindowSignature(windows: Array<I18nConditionalWindow>): String {
    let out = StringBuilder()
    for (window in windows) {
        out.append("${window.owner}:${window.start.source.version}:${window.start.byteOffset}:${window.end.source.version}:${window.end.byteOffset};")
    }
    return out.toString()
}
