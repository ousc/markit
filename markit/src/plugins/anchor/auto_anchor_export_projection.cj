package markit.plugins.anchor

import std.collection.{ArrayList, HashMap, HashSet}
import markit.core.document.PersistentDocumentVersion
import markit.core.nodes.{Node, NodeExportProjection, RawSyntaxNode, MaterializableNodePayload, PersistentTextPayload}
import markit.plugins.standard.editing.StandardRenderPayload
import markit.plugins.standard.block.fenced_code_block.FencePayload
import markit.plugins.i18n.I18nExportProjection
import markit.plugins.standard.block.heading.HeadingExportProjection

internal class AutoAnchorMetadata {
    internal AutoAnchorMetadata(public let targetId: Int64, public let sourceId: Int64,
        public let anchorId: ?String) {}
    public func same(other: AutoAnchorMetadata): Bool {
        return targetId == other.targetId && sourceId == other.sourceId && anchorId == other.anchorId
    }
}
internal class AutoAnchorMemo {
    internal AutoAnchorMemo(public let raw: RawSyntaxNode, public let parentKind: String,
        public let path: String, public let item: Bool, public let entry: AutoAnchorContinuation,
        public let exit: AutoAnchorContinuation, public let childrenEntry: AutoAnchorContinuation, public let children: ?AutoAnchorSequence,
        public let metadata: Array<AutoAnchorMetadata>) {}
}
private class AutoAnchorDamage {
    public var first: Int64
    public var last: Int64
    public AutoAnchorDamage(at: Int64) { first = at; last = at }
    public func add(at: Int64): Unit { if (at < first) { first = at }; if (at > last) { last = at } }
}

// Bound to this exact syntax/source version. It stores primitive anchor facts,
// immutable transfer checkpoints and persistent identity indexes, never a typed
// output graph or parser session. Source offsets are resolved only at export.
public class AutoAnchorExportProjection <: NodeExportProjection {
    public prop owner: String { get() { return "AutoAnchorPlugin" } }
    public let tree: PersistentDocumentVersion
    internal let records: ?AutoAnchorIndex<AutoAnchorMemo>
    internal let metadata: ?AutoAnchorIndex<AutoAnchorMetadata>
    internal let labels: ?AutoAnchorCounter
    internal let rootMemo: AutoAnchorMemo
    internal let configKey: String
    private let updates: Array<Int64>
    public prop metadataUpdates: Array<Int64> { get() { return updates.clone() } }
    public func renderingChanges(): Array<Int64> { return metadataUpdates }
    public let replayedNodes: Int64
    internal let language: ?I18nExportProjection
    internal AutoAnchorExportProjection(tree: PersistentDocumentVersion, configKey: String,
        records: ?AutoAnchorIndex<AutoAnchorMemo>, metadata: ?AutoAnchorIndex<AutoAnchorMetadata>,
        labels: ?AutoAnchorCounter, rootMemo: AutoAnchorMemo, updates: Array<Int64>, replayed: Int64) {
        this.tree = tree; this.configKey = configKey; this.records = records; this.metadata = metadata
        this.labels = labels; this.rootMemo = rootMemo; this.updates = updates.clone(); replayedNodes = replayed
        language = tree.exportProjection("I18nPlugin").flatMap({ value => value as I18nExportProjection })
    }
    public static func capture(tree: PersistentDocumentVersion, config: AutoAnchorConfig,
        previous: ?AutoAnchorExportProjection, changedNodeIds: Array<Int64>): AutoAnchorExportProjection {
        return AutoAnchorReplay(tree, config, previous, changedNodeIds).finish()
    }
    public func apply(node: Node): Unit {
        if (let Some(value) <- autoAnchorGet(metadata, node.id)) {
            if (let Some(label) <- value.anchorId) {
                node.setString("anchor.id", label); node.setString("anchor.auto", label); node.setBool("anchor.target", true)
            }
            if (let Some(raw) <- tree.raw(value.sourceId)) {
                let source = autoAnchorShallow(tree, raw, language)
                node.setInt("anchor.sourceStartByte", source.sourceSpan.startByte)
                node.setInt("anchor.sourceEndByte", source.sourceSpan.endByte)
            }
        }
    }
    public func project(root: Node): Unit {
        apply(root)
        for (child in root.children) { project(child) }
    }
}

internal func autoAnchorShallow(tree: PersistentDocumentVersion, raw: RawSyntaxNode,
    language: ?I18nExportProjection): Node {
    let payload = raw.payload
    let node: Node = if (let shell: StandardRenderPayload <- payload) { shell.materializeRenderShallow() }
        else if (let fence: FencePayload <- payload) { fence.materializeRenderShell() }
        else if (let text: PersistentTextPayload <- payload) {
            text.materializeRenderShell(raw.identity.nodeId, tree.resolvedSpan(raw).getOrThrow())
        } else { (payload as MaterializableNodePayload).getOrThrow().materializeShallow() }
    node.sourceSpan = tree.resolvedSpan(raw).getOrThrow()
    return language.map({ value => value.projectedShallow(node) }) ?? node
}
private func autoAnchorConfigKey(config: AutoAnchorConfig): String {
    return "${config.list}:${config.code}:${config.math}:${config.table}:${config.block}"
}
private func autoAnchorTerminal(kind: String): Bool {
    // These registered leaf-block grammars contain only inline child units.
    // Their text payload is never read to discover anchor contributions.
    return kind == "Paragraph" || kind == "Text" || kind == "FencedCodeBlock" ||
        kind == "MathBlock" || kind == "Divider" || kind == "Table" || kind == "Heading"
}

private class AutoAnchorReplay {
    private let tree: PersistentDocumentVersion
    private let config: AutoAnchorConfig
    private let previous: ?AutoAnchorExportProjection
    private let language: ?I18nExportProjection
    private let heading: ?HeadingExportProjection
    private let transfer: AutoAnchorPostProcessor
    private let changedSourceIds: Array<Int64>
    private let selectionChanged: Bool
    private let key: String
    private var records: ?AutoAnchorIndex<AutoAnchorMemo>
    private var metadata: ?AutoAnchorIndex<AutoAnchorMetadata>
    private var labels: ?AutoAnchorCounter
    private let dirty = HashSet<Int64>()
    private let damages = HashMap<Int64, AutoAnchorDamage>()
    private let updated = HashSet<Int64>()
    private let updates = ArrayList<Int64>()
    private var replayed: Int64 = 0
    public AutoAnchorReplay(tree: PersistentDocumentVersion, config: AutoAnchorConfig,
        previous: ?AutoAnchorExportProjection, changedIds: Array<Int64>) {
        this.tree = tree; this.config = config; key = autoAnchorConfigKey(config)
        this.previous = previous
        language = tree.exportProjection("I18nPlugin").flatMap({ value => value as I18nExportProjection })
        heading = tree.exportProjection("HeadingPlugin").flatMap({ value => value as HeadingExportProjection })
        transfer = AutoAnchorPostProcessor(config)
        changedSourceIds = changedIds.clone()
        selectionChanged = if (let Some(old) <- previous) {
            if (language.isSome() && old.language.isSome()) {
                !language.getOrThrow().sharesHeadingSelection(old.language.getOrThrow())
            } else { language.isSome() != old.language.isSome() }
        } else { false }
        records = previous.map({ value => value.records }) ?? None
        metadata = previous.map({ value => value.metadata }) ?? None
        labels = previous.map({ value => value.labels }) ?? None
        for (id in changedIds) {
            mark(tree, language, id)
            if (let Some(old) <- previous) { mark(old.tree, old.language, id) }
        }
        if (let Some(current) <- language) {
            for (id in current.changedDisplayParents) { dirty.add(id); mark(tree, language, id) }
            for (id in current.metadataUpdates) { mark(tree, language, id) }
        }
        if (let Some(current) <- heading) {
            for (range in current.visibilityRanges) {
                if (let Some(parentRaw) <- tree.raw(range.parentId)) {
                    for (at in range.start..range.end) { mark(tree, language, parentRaw.childAt(at).identity.nodeId) }
                }
            }
        }
    }
    private func parent(view: PersistentDocumentVersion, projection: ?I18nExportProjection, id: Int64): ?Int64 {
        if (projection.map({ value => !value.hasDisplayNode(id) }) == Some(true)) { return None }
        let selected = projection.flatMap({ value => value.displayParent(id) })
        if (selected.isSome()) { return selected }
        return view.parentOf(id).map({ value => value.syntax.identity.nodeId })
    }
    private func childPosition(view: PersistentDocumentVersion, projection: ?I18nExportProjection,
        parentId: Int64, childId: Int64): ?Int64 {
        if (let Some(selected) <- projection.flatMap({ value => value.displayChildren(parentId) })) {
            for (i in 0..selected.size) { if (selected[i] == childId) { return Some(i) } }; return None
        }
        if (let Some(raw) <- view.raw(parentId)) {
            if (raw.containsChild(childId)) { return Some(raw.childPosition(childId)) }
        }; return None
    }
    private func mark(view: PersistentDocumentVersion, projection: ?I18nExportProjection, id: Int64): Unit {
        if (view.raw(id).isNone()) { return }
        var cursor = id
        while (true) {
            dirty.add(cursor)
            if (let Some(owner) <- parent(view, projection, cursor)) {
                if (let Some(at) <- childPosition(view, projection, owner, cursor)) {
                    if (let Some(damage) <- damages.get(owner)) { damage.add(at) }
                    else { damages[owner] = AutoAnchorDamage(at) }
                }
                cursor = owner
            } else { break }
        }
    }
    private func changed(id: Int64): Unit { if (updated.add(id)) { updates.add(id) } }
    private func publish(value: AutoAnchorMetadata): Unit {
        let old = autoAnchorGet(metadata, value.targetId)
        if (old.isNone() || !old.getOrThrow().same(value)) { changed(value.targetId) }
        metadata = autoAnchorSet(metadata, value.targetId, Some(value))
    }
    private func remove(old: AutoAnchorMemo, force!: Bool = false): Unit {
        let id = old.raw.identity.nodeId
        // Reparented live owners are replayed at their new location. Removing
        // their old parent must not erase an already staged new owner record.
        if (!force && tree.raw(id).isSome() && language.map({ value => value.hasDisplayNode(id) }) != Some(false)) { return }
        for (value in old.metadata) {
            metadata = autoAnchorSet(metadata, value.targetId, Option<AutoAnchorMetadata>.None); changed(value.targetId)
        }
        records = autoAnchorSet(records, old.raw.identity.nodeId, Option<AutoAnchorMemo>.None)
        if (let Some(children) <- old.children) { for (i in 0..children.count) { remove(children.at(i), force: force) } }
    }
    private func rawChildren(raw: RawSyntaxNode): ?Array<Int64> {
        return language.flatMap({ value => value.displayChildren(raw.identity.nodeId) })
    }
    private func childAt(raw: RawSyntaxNode, selected: ?Array<Int64>, at: Int64): RawSyntaxNode {
        return if (let Some(ids) <- selected) { tree.raw(ids[at]).getOrThrow() } else { raw.childAt(at) }
    }
    private func addOwn(node: Node, sourceId: Int64, output: ArrayList<AutoAnchorMetadata>): Unit {
        if (node.int("anchor.sourceStartByte").isSome()) {
            let value = AutoAnchorMetadata(node.id, sourceId, node.string("anchor.auto"))
            output.add(value); publish(value)
        }
    }
    private func walk(raw: RawSyntaxNode, parentKind: String, path: String, item: Bool): AutoAnchorMemo {
        let id = raw.identity.nodeId; let entry = transfer.captureState()
        let old = autoAnchorGet(records, id)
        if (let Some(cached) <- old) {
            if (!dirty.contains(id) && cached.parentKind == parentKind && cached.path == path && cached.item == item &&
                cached.entry.same(entry) && refEq(cached.raw, raw) && previous.map({ value => value.configKey == key }) == Some(true)) {
                transfer.restoreState(cached.exit); return cached
            }
        }
        replayed += 1
        if (heading.map({ value => !value.visible(id) }) == Some(true)) {
            if (let Some(cached) <- old) { remove(cached, force: true) }
            let result = AutoAnchorMemo(raw, parentKind, path, item, entry, entry, entry, None, [])
            records = autoAnchorSet(records, id, Some(result)); return result
        }
        let node = autoAnchorShallow(tree, raw, language)
        let own = ArrayList<AutoAnchorMetadata>()
        var childrenPath = path; var list = false
        if (item) {
            if (config.list) { transfer.setAnchor(node, "${transfer.sectionPrefix()}-${path}") }
        } else if (node.kind == "Heading" && config.anyEnabled()) {
            transfer.enterHeading(node); transfer.setSourceRange(node, node)
        } else if (transfer.isListNode(node)) {
            let kind = transfer.listKind(node); let index = transfer.nextListIndex(kind, path)
            childrenPath = if (path.isEmpty()) { "${kind}-${index}" } else { "${path}-${kind}-${index}" }
            list = true
        } else {
            if (config.table && node.kind == "Table") {
                let selected = rawChildren(raw); let count = selected.map({ ids => ids.size }) ?? raw.childCount
                for (at in 0..count) {
                    let rowRaw = childAt(raw, selected, at); let cells = rawChildren(rowRaw)
                    if ((cells.map({ ids => ids.size }) ?? rowRaw.childCount) > 0) {
                        let cellRaw = childAt(rowRaw, cells, 0)
                        let row = autoAnchorShallow(tree, rowRaw, language)
                        let cell = autoAnchorShallow(tree, cellRaw, language)
                        row.addChild(cell); node.addChild(row); break
                    }
                }
            }
            transfer.processBlock(node, parentKind)
            if (node.kind == "Table" && !node.children.isEmpty()) {
                addOwn(node.children[0].children[0], id, own)
            }
        }
        addOwn(node, id, own)
        let childrenEntry = transfer.captureState()
        var sequence: ?AutoAnchorSequence = None
        if (!autoAnchorTerminal(node.kind) || item) {
            let selected = rawChildren(raw); let count = selected.map({ ids => ids.size }) ?? raw.childCount
            let before = old.flatMap({ value => value.children })
            let damage = damages.get(id)
            var at: Int64 = 0
            if (before.isSome() && damage.isSome() && old.getOrThrow().entry.same(entry) &&
                old.getOrThrow().childrenEntry.same(childrenEntry) &&
                old.getOrThrow().parentKind == parentKind && old.getOrThrow().path == path && old.getOrThrow().item == item &&
                previous.map({ value => value.configKey == key }) == Some(true)) {
                at = damage.getOrThrow().first
                if (at > count) { at = count }; if (at > before.getOrThrow().count) { at = before.getOrThrow().count }
                sequence = AutoAnchorSequence.split(before, at)[0]
                if (at > 0) { transfer.restoreState(before.getOrThrow().at(at - 1).exit) }
            }
            while (at < count) {
                let child = childAt(raw, selected, at)
                let childPath = if (list) { "${childrenPath}.${at + 1}" } else { childrenPath }
                let saved = autoAnchorGet(records, child.identity.nodeId)
                if (before.isSome() && damage.isSome() && at > damage.getOrThrow().last && saved.isSome()) {
                    let cached = saved.getOrThrow()
                    let oldAt = previous.flatMap({ value => childPosition(value.tree, value.language, id, child.identity.nodeId) })
                    if (oldAt.isSome() && count - at == before.getOrThrow().count - oldAt.getOrThrow() &&
                        !dirty.contains(child.identity.nodeId) && refEq(cached.raw, child) && cached.path == childPath &&
                        cached.parentKind == node.kind && cached.item == list && cached.entry.same(transfer.captureState())) {
                        sequence = AutoAnchorSequence.join(sequence, AutoAnchorSequence.split(before, oldAt.getOrThrow())[1])
                        transfer.restoreState(old.getOrThrow().exit); at = count; break
                    }
                }
                let record = walk(child, node.kind, childPath, list)
                sequence = AutoAnchorSequence.join(sequence, Some(AutoAnchorSequence(record)))
                at += 1
            }
            if (let Some(children) <- before) {
                // Only genuinely removed/reparented child owners are revoked.
                // Ordinary body edits use the damage interval, not this scan.
                let first = damage.map({ value => value.first }) ?? 0
                let last = damage.map({ value => value.last + 1 }) ?? children.count
                // A pure multi-child deletion may report only the replaced
                // boundary owner. Include its actual removed-width delta.
                let removedWidth = if (children.count > count) { children.count - count } else { 0 }
                let upper = last + removedWidth
                let end = if (upper > children.count) { children.count } else { upper }
                if (count != children.count || damage.isSome() || selected.isSome()) {
                    for (i in first..end) {
                        let child = children.at(i); let childId = child.raw.identity.nodeId
                        if (parent(tree, language, childId) != Some(id) || tree.raw(childId).isNone()) { remove(child) }
                    }
                }
            }
        }
        if (let Some(cached) <- old) {
            for (value in cached.metadata) {
                var retained = false
                for (current in own) { if (current.targetId == value.targetId) { retained = true; break } }
                if (!retained) { metadata = autoAnchorSet(metadata, value.targetId, Option<AutoAnchorMetadata>.None); changed(value.targetId) }
            }
        }
        let result = AutoAnchorMemo(raw, parentKind, path, item, entry, transfer.captureState(), childrenEntry, sequence, own.toArray())
        records = autoAnchorSet(records, id, Some(result)); return result
    }
    private func sourceGeometryChanged(): Bool {
        if (previous.isNone()) { return false }
        let old = previous.getOrThrow()
        if (selectionChanged) { return true }
        if (tree.version == old.tree.version) { return false }
        if (changedSourceIds.isEmpty()) { return true }
        for (id in changedSourceIds) {
            if (let Some(raw) <- old.tree.raw(id)) {
                let before = old.tree.resolvedSpan(raw); let after = tree.resolvedSpan(raw)
                if (before.isSome() && after.isSome()) {
                    let a = before.getOrThrow(); let b = after.getOrThrow()
                    if (a.startByte != b.startByte || a.endByte != b.endByte) { return true }
                } else { return true }
            }
        }
        return false
    }
    private func coordinateUpdates(record: AutoAnchorMemo, old: AutoAnchorExportProjection): Unit {
        let id = record.raw.identity.nodeId
        if (!selectionChanged && !dirty.contains(id)) {
            if (let Some(cached) <- autoAnchorGet(old.records, id)) {
                if (refEq(cached.raw, record.raw)) {
                    let a = old.tree.resolvedSpan(cached.raw); let b = tree.resolvedSpan(record.raw)
                    if (a.isSome() && b.isSome() && a.getOrThrow().startByte == b.getOrThrow().startByte &&
                        a.getOrThrow().endByte == b.getOrThrow().endByte) { return }
                }
            }
        }
        for (value in record.metadata) {
            if (let Some(before) <- autoAnchorGet(old.metadata, value.targetId)) {
                let a = old.tree.raw(before.sourceId); let b = tree.raw(value.sourceId)
                if (a.isSome() && b.isSome()) {
                    let first = autoAnchorShallow(old.tree, a.getOrThrow(), old.language).sourceSpan
                    let last = autoAnchorShallow(tree, b.getOrThrow(), language).sourceSpan
                    if (first.startByte != last.startByte || first.endByte != last.endByte) { changed(value.targetId) }
                }
            }
        }
        if (let Some(children) <- record.children) {
            for (at in 0..children.count) { coordinateUpdates(children.at(at), old) }
        }
    }
    public func finish(): AutoAnchorExportProjection {
        let root = walk((tree.root as RawSyntaxNode).getOrThrow(), "", "", false)
        // Revoke all old labels before checking replacements, so a legitimate
        // ordered renumber cannot conflict with a not-yet-updated old owner.
        if (let Some(old) <- previous) {
            for (id in updates) {
                if (let Some(value) <- autoAnchorGet(old.metadata, id)) {
                    if (let Some(label) <- value.anchorId) { labels = autoAnchorCounterRemove(labels, label) }
                }
            }
        }
        for (id in updates) {
            if (let Some(value) <- autoAnchorGet(metadata, id)) {
                if (let Some(label) <- value.anchorId) {
                    let owner = autoAnchorCounterGet(labels, label)
                    if (owner != 0 && owner != id + 1) { throw IllegalArgumentException("Duplicate auto anchor id: ${label}") }
                    labels = autoAnchorCounterSet(labels, label, id + 1)
                }
            }
        }
        // Actual source-coordinate propagation changes only affected metadata
        // IDs. It never reruns transfer, tokenization, body writers or parsing.
        if (sourceGeometryChanged()) {
            if (let Some(old) <- previous) { coordinateUpdates(root, old) }
        }
        return AutoAnchorExportProjection(tree, key, records, metadata, labels, root, updates.toArray(), replayed)
    }
}
