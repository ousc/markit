package markit_kit.workspace

import std.collection.{ArrayList, HashMap}
import markit.plugins.standard.block.heading.HeadingNumberingConfig
import markit_kit.scanners.HeadingStateScanner
import std.fs.Path

private func sameWorkspaceCounters(a: Array<Int64>, b: Array<Int64>): Bool {
    if (a.size != b.size) { return false }
    for (i in 0..a.size) { if (a[i] != b[i]) { return false } }; return true
}
public class WorkspaceNumberingOrder {
    private let order = ArrayList<String>()
    private let positions = HashMap<String, Int64>()
    private let documents = HashMap<String, WorkspaceDocument>()
    private let paths = HashMap<String, String>()
    private let levels = HashMap<String, Array<Int64>>()
    private let entries = HashMap<String, Array<Int64>>()
    private let exits = HashMap<String, Array<Int64>>()
    private let defaults: Array<Int64>
    private let numbering: HeadingNumberingConfig
    private let resetFor: String
    public var lastReducedFiles: Int64 = 0
    public WorkspaceNumberingOrder(numbering: HeadingNumberingConfig, resetFor: String) {
        this.numbering = numbering; this.resetFor = resetFor
        let starts = numbering.startFrom; defaults = Array<Int64>(6, { i => starts[i] - 1 })
    }
    public func initialForNext(path: String): Array<Int64> {
        if (order.isEmpty() || resetFor == "always") { return defaults.clone() }
        let last = order[order.size - 1]
        if (resetFor == "directory" && directory(paths.get(last).getOrThrow()) != directory(path)) { return defaults.clone() }
        return exits.get(last).getOrThrow().clone()
    }
    public func append(document: WorkspaceDocument, initial: Array<Int64>, sourcePath!: String = ""): Unit {
        appendHeadings(document.documentId, if (sourcePath.isEmpty()) { document.filePath } else { sourcePath },
            visibleLevels(document), initial)
        documents[document.documentId] = document
    }
    internal func appendHeadings(id: String, path: String, headings: Array<Int64>, initial: Array<Int64>): Unit {
        if (positions.contains(id)) { throw IllegalArgumentException("Duplicate workspace document order owner") }
        positions[id] = order.size; order.add(id); paths[id] = path
        levels[id] = headings; entries[id] = initial.clone(); exits[id] = reduce(id, initial)
    }
    internal func updateHeadings(id: String, headings: Array<Int64>): Array<String> {
        levels[id] = headings
        let at = positions.get(id).getOrThrow()
        return recompute(at, at)
    }
    public func attach(document: WorkspaceDocument): Unit {
        if (!positions.contains(document.documentId)) { throw IllegalArgumentException("Unknown workspace order owner") }
        documents[document.documentId] = document; levels[document.documentId] = visibleLevels(document)
    }
    public func detach(documentId: String): Unit { documents.remove(documentId) }
    public func contains(documentId: String): Bool { return positions.contains(documentId) }
    public func output(documentId: String): Array<Int64> { return exits.get(documentId).getOrThrow().clone() }
    public func input(documentId: String): Array<Int64> { return entries.get(documentId).getOrThrow().clone() }
    private func directory(path: String): String { return Path(path.replace("\\", "/")).parent.toString().replace("\\", "/") }
    private func visibleLevels(document: WorkspaceDocument): Array<Int64> {
        let headings = document.headings.values; return Array<Int64>(headings.size, { i => headings[i].level })
    }
    private func reduce(documentId: String, initial: Array<Int64>): Array<Int64> {
        return HeadingStateScanner.reduceHeadingLevels(initial, levels.get(documentId).getOrThrow(), numbering)
    }
    public func update(documentId: String): Array<String> {
        if (let Some(document) <- documents.get(documentId)) { levels[documentId] = visibleLevels(document) }
        return recompute(positions.get(documentId).getOrThrow(), positions.get(documentId).getOrThrow())
    }
    public func remove(documentId: String): Array<String> {
        if (!positions.contains(documentId)) { return [] }
        let at = positions.get(documentId).getOrThrow(); order.remove(at: at)
        positions.remove(documentId); documents.remove(documentId); paths.remove(documentId); levels.remove(documentId)
        entries.remove(documentId); exits.remove(documentId)
        for (i in at..order.size) { positions[order[i]] = i }
        return if (at < order.size) { recompute(at, at) } else { Array<String>() }
    }
    public func reorder(documentIds: Array<String>): Array<String> {
        if (documentIds.size != order.size) { throw IllegalArgumentException("Workspace order must contain its exact file owners") }
        let seen = HashMap<String, Bool>(); var first = order.size; var last: Int64 = -1
        for (i in 0..documentIds.size) {
            let id = documentIds[i]
            if (!positions.contains(id) || seen.contains(id)) { throw IllegalArgumentException("Invalid workspace order owner") }
            seen[id] = true
            if (order[i] != id) { if (i < first) { first = i }; last = i }
        }
        for (i in 0..documentIds.size) { order[i] = documentIds[i]; positions[documentIds[i]] = i }
        return if (last < 0) { Array<String>() } else { recompute(first, last) }
    }
    private func recompute(begin: Int64, through: Int64): Array<String> {
        lastReducedFiles = 0
        let changed = ArrayList<String>()
        var state = if (begin == 0) { defaults.clone() } else { exits.get(order[begin - 1]).getOrThrow().clone() }
        for (i in begin..order.size) {
            let id = order[i]
            let reset = resetFor == "always" || (resetFor == "directory" &&
                (i == 0 || directory(paths.get(order[i - 1]).getOrThrow()) != directory(paths.get(id).getOrThrow())))
            let incoming = if (reset) { defaults.clone() } else { state }
            if (!sameWorkspaceCounters(entries.get(id).getOrThrow(), incoming)) {
                if (let Some(document) <- documents.get(id)) { document.setCounters(incoming); changed.add(id) }
            }
            let outgoing = reduce(id, incoming); lastReducedFiles += 1
            let same = sameWorkspaceCounters(exits.get(id).getOrThrow(), outgoing)
            entries[id] = incoming.clone(); exits[id] = outgoing.clone(); state = outgoing
            if (i >= through && (same || resetFor == "always")) { break }
        }
        return changed.toArray()
    }
}
