package markit_kit.workspace

import std.collection.{ArrayList, HashMap, HashSet}
import markit.plugins.toc.HeadingQuerySnapshot
import markit.plugins.standard.inline.link.{FileTree, HeadingInfo}

// One instance belongs to one project and target language. The shared Markdown
// resolver reads this view; changing one document touches only its slug buckets.
private class WorkspaceReadOwner {
    public WorkspaceReadOwner(public let documentId: String, public let nodeId: Int64, public let keys: HashSet<String>) {}
}
public class WorkspaceReadUpdate {
    public let nodeId: Int64
    private let values: Array<String>
    public prop keys: Array<String> { get() { return values.clone() } }
    public WorkspaceReadUpdate(nodeId: Int64, keys: Array<String>) { this.nodeId = nodeId; values = keys.clone() }
}
public class WorkspaceReaderInvalidation {
    public WorkspaceReaderInvalidation(public let documentId: String, public let nodeIds: Array<Int64>) {}
}
public class WorkspaceProjectIndex {
    private let order = ArrayList<String>()
    private let ranks = HashMap<String, Int64>()
    private let files = HashMap<String, Array<HeadingInfo>>()
    private let buckets = HashMap<String, Array<HeadingInfo>>()
    private let reverse = HashMap<String, HashSet<String>>()
    private let readers = HashMap<String, HashSet<String>>()
    private let owners = HashMap<String, WorkspaceReadOwner>()
    private let invalidated = HashSet<String>()
    private let invalidatedNodes = HashMap<String, HashSet<Int64>>()
    private var pendingNodes = HashMap<Int64, HashSet<String>>()
    private var activeNode: Int64 = -1
    private var replaceReads: Bool = true
    private var revisionValue: Int64 = 0
    private var filesRevision: Int64 = 0
    private var activeReader: ?String = None
    public prop revision: Int64 { get() { return revisionValue } }
    public prop fileRevision: Int64 { get() { return filesRevision } }
    public prop fileCount: Int64 { get() { return order.size } }
    public WorkspaceProjectIndex(paths: Array<String>) {
        for (path in paths) { addFile(path) }
    }
    public func addFile(path: String): Unit {
        if (ranks.contains(path)) { return }
        ranks[path] = order.size; order.add(path); files[path] = []
        revisionValue += 1; filesRevision += 1; invalidate("files")
    }
    public func replace(path: String, query: HeadingQuerySnapshot): Array<String> {
        let values = query.values
        let headings = Array<HeadingInfo>(values.size, { at =>
            let value = values[at]; HeadingInfo(value.text, value.anchorId, path, value.level)
        })
        return replaceHeadings(path, headings)
    }
    public func replaceHeadings(path: String, headings: Array<HeadingInfo>): Array<String> {
        addFile(path)
        let before = files.get(path).getOrThrow()
        var equal = before.size == headings.size
        if (equal) {
            for (at in 0..before.size) {
                let a = before[at]; let b = headings[at]
                if (a.text != b.text || a.slug != b.slug || a.level != b.level || a.filePath != b.filePath) { equal = false; break }
            }
        }
        if (equal) { return [] }
        let keys = HashSet<String>()
        for (heading in before) { keys.add(heading.slug) }
        for (heading in headings) { keys.add(heading.slug) }
        files[path] = headings.clone()
        let changed = ArrayList<String>()
        for (key in keys) {
            let result = ArrayList<HeadingInfo>()
            for (value in buckets.get(key) ?? []) { if (value.filePath != path) { result.add(value) } }
            for (value in headings) {
                if (value.slug != key) { continue }
                let rank = ranks.get(path).getOrThrow(); var at: Int64 = 0
                while (at < result.size && ranks.get(result[at].filePath).getOrThrow() <= rank) { at += 1 }
                result.add(value, at: at)
            }
            if (result.isEmpty()) { buckets.remove(key) } else { buckets[key] = result.toArray() }
            changed.add(key); invalidate("heading:${key}")
        }
        revisionValue += 1; return changed.toArray()
    }
    public func removeFile(path: String): Unit {
        if (!ranks.contains(path)) { return }
        replaceHeadings(path, [])
        let at = ranks.get(path).getOrThrow(); order.remove(at: at); ranks.remove(path); files.remove(path)
        for (index in at..order.size) { ranks[order[index]] = index }
        revisionValue += 1; filesRevision += 1; invalidate("files")
    }
    // Explicit Summary/file structure events can change first-winner order
    // without changing any file's already parsed heading contribution.
    public func reorderFiles(paths: Array<String>): Unit {
        if (paths.size != order.size) { throw IllegalArgumentException("Workspace index order must contain every file") }
        let seen = HashSet<String>(); var changed = false
        for (i in 0..paths.size) {
            if (!ranks.contains(paths[i]) || !seen.add(paths[i])) { throw IllegalArgumentException("Invalid workspace file order") }
            changed = changed || order[i] != paths[i]
        }
        if (!changed) { return }
        for (i in 0..paths.size) { order[i] = paths[i]; ranks[paths[i]] = i }
        let changedBuckets = ArrayList<(String, Array<HeadingInfo>)>()
        for ((slug, values) in buckets) {
            let sorted = ArrayList<HeadingInfo>()
            for (value in values) {
                var at: Int64 = 0
                while (at < sorted.size && ranks.get(sorted[at].filePath).getOrThrow() <= ranks.get(value.filePath).getOrThrow()) { at += 1 }
                sorted.add(value, at: at)
            }
            var same = sorted.size == values.size
            for (i in 0..values.size) { if (sorted[i].filePath != values[i].filePath) { same = false; break } }
            if (!same) { changedBuckets.add((slug, sorted.toArray())) }
        }
        for ((slug, values) in changedBuckets) { buckets[slug] = values; invalidate("heading:${slug}") }
        revisionValue += 1; filesRevision += 1; invalidate("files")
    }
    public func filePaths(): Array<String> { return order.toArray() }
    public func headings(slug: String): Array<HeadingInfo> {
        read("heading:${slug}"); return (buckets.get(slug) ?? []).clone()
    }
    public func beginRead(documentId: String, replaceExisting!: Bool = true): Unit {
        if (activeReader.isSome()) { throw IllegalStateException("Nested workspace link reader") }
        activeReader = Some(documentId); activeNode = -1; replaceReads = replaceExisting
        pendingNodes = HashMap<Int64, HashSet<String>>()
    }
    public func observeLink(nodeId: Int64): Unit {
        if (activeReader.isNone()) { return }
        activeNode = nodeId
        if (!pendingNodes.contains(nodeId)) { pendingNodes[nodeId] = HashSet<String>() }
    }
    public func read(key: String): Unit {
        if (activeReader.isNone()) { return }
        if (!pendingNodes.contains(activeNode)) { pendingNodes[activeNode] = HashSet<String>() }
        pendingNodes.get(activeNode).getOrThrow().add(key)
    }
    public func pendingReadUpdates(): Array<WorkspaceReadUpdate> {
        let result = ArrayList<WorkspaceReadUpdate>()
        for ((nodeId, keys) in pendingNodes) {
            let values = ArrayList<String>(); for (key in keys) { values.add(key) }
            result.add(WorkspaceReadUpdate(nodeId, values.toArray()))
        }
        return result.toArray()
    }
    public func applyReadUpdates(documentId: String, updates: Array<WorkspaceReadUpdate>, replaceExisting!: Bool = false): Unit {
        beginRead(documentId, replaceExisting: replaceExisting)
        var success = false
        try {
            for (update in updates) { observeLink(update.nodeId); for (key in update.keys) { read(key) } }
            success = true
        } finally { endRead(commit: success) }
    }
    private func ownerKey(documentId: String, nodeId: Int64): String { return "${documentId.size}:${documentId}:${nodeId}" }
    private func removeOwner(key: String): Unit {
        if (let Some(owner) <- owners.get(key)) {
            for (dependency in owner.keys) {
                if (let Some(values) <- reverse.get(dependency)) {
                    values.remove(key); if (values.isEmpty()) { reverse.remove(dependency) }
                }
            }
            if (let Some(values) <- readers.get(owner.documentId)) { values.remove(key) }
            owners.remove(key)
        }
    }
    public func endRead(commit!: Bool = true): Unit {
        if (let Some(documentId) <- activeReader) {
            if (commit) {
                if (replaceReads) { closeReader(documentId) }
                for ((nodeId, keys) in pendingNodes) {
                    let key = ownerKey(documentId, nodeId); removeOwner(key)
                    if (keys.isEmpty()) { continue }
                    owners[key] = WorkspaceReadOwner(documentId, nodeId, keys)
                    if (let Some(values) <- readers.get(documentId)) { values.add(key) }
                    else { let values = HashSet<String>(); values.add(key); readers[documentId] = values }
                    for (dependency in keys) {
                        if (let Some(values) <- reverse.get(dependency)) { values.add(key) }
                        else { let values = HashSet<String>(); values.add(key); reverse[dependency] = values }
                    }
                }
            }
        }
        activeReader = None; activeNode = -1; pendingNodes = HashMap<Int64, HashSet<String>>()
    }
    private func invalidate(key: String): Unit {
        if (let Some(values) <- reverse.get(key)) {
            for (entry in values) {
                let owner = owners.get(entry).getOrThrow(); invalidated.add(owner.documentId)
                if (let Some(nodes) <- invalidatedNodes.get(owner.documentId)) { nodes.add(owner.nodeId) }
                else { let nodes = HashSet<Int64>(); nodes.add(owner.nodeId); invalidatedNodes[owner.documentId] = nodes }
            }
        }
    }
    public func takeInvalidatedReaders(): Array<WorkspaceReaderInvalidation> {
        let result = ArrayList<WorkspaceReaderInvalidation>()
        for (id in invalidated) {
            let nodes = ArrayList<Int64>()
            if (let Some(values) <- invalidatedNodes.get(id)) { for (value in values) { nodes.add(value) } }
            result.add(WorkspaceReaderInvalidation(id, nodes.toArray()))
        }
        invalidated.clear(); invalidatedNodes.clear(); return result.toArray()
    }
    public func takeInvalidated(): Array<String> {
        let result = ArrayList<String>()
        for (value in takeInvalidatedReaders()) { result.add(value.documentId) }
        return result.toArray()
    }
    public func closeReader(documentId: String): Unit {
        let keys = ArrayList<String>()
        if (let Some(values) <- readers.get(documentId)) { for (key in values) { keys.add(key) } }
        for (key in keys) { removeOwner(key) }
        readers.remove(documentId); invalidated.remove(documentId); invalidatedNodes.remove(documentId)
    }
    public func pruneReaders(documentId: String, exists: (Int64) -> Bool): Unit {
        let removed = ArrayList<String>()
        if (let Some(values) <- readers.get(documentId)) {
            for (key in values) {
                let owner = owners.get(key).getOrThrow()
                if (owner.nodeId >= 0 && !exists(owner.nodeId)) { removed.add(key) }
            }
        }
        for (key in removed) { removeOwner(key) }
    }

}

public class WorkspaceFileTree <: FileTree {
    private var cachedRevision: Int64 = -1
    private var cachedFiles: Array<String> = []
    private let patterns = HashMap<String, (Int64, Array<String>)>()
    public WorkspaceFileTree(private let index: WorkspaceProjectIndex) { super([]) }
    public override func observeLink(nodeId: Int64): Unit { index.observeLink(nodeId) }
    public override func getFiles(): Array<String> {
        index.read("files")
        if (cachedRevision != index.fileRevision) {
            let files = ArrayList<String>()
            for (path in index.filePaths()) {
                files.add(path)
                if (path.endsWith(".html")) { files.add(path[..path.size - 5] + ".md") }
            }
            cachedFiles = files.toArray(); cachedRevision = index.fileRevision
        }
        return cachedFiles.clone()
    }
    public override func findHeadingsBySlug(slug: String): Array<HeadingInfo> { return index.headings(slug) }
    public override func hasHeading(slug: String): Bool { return !index.headings(slug).isEmpty() }
    public override func matchPattern(pattern: String): Array<String> {
        // Keep the original wildcard/normalization algorithm and order. This is
        // an explicit file-name query, never a disk scan or Markdown parse.
        index.read("files")
        if (let Some(cached) <- patterns.get(pattern)) {
            if (cached[0] == index.fileRevision) { return cached[1].clone() }
        }
        let result = super.matchPattern(pattern)
        patterns[pattern] = (index.fileRevision, result.clone())
        return result
    }
}
