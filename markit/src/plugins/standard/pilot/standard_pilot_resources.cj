package markit.plugins.standard.pilot

import std.collection.{ArrayList, HashMap, HashSet}
import seajson.JsonWriter
import markit.core.document.PersistentDocumentVersion
import markit.core.incremental.EditingDocumentSnapshot
import markit.core.nodes.{Node, RawSyntaxNode}
import markit.core.editing.LogicalTextSplice
import markit.core.render.RenderRegistry
import markit.plugins.standard.block.fenced_code_block.*

private class CodeUnitResources {
    let payload: FencePayload
    let service: FencedCodeLineService
    let writer: FencedCodeWireRenderer
    CodeUnitResources(payload: FencePayload, service: FencedCodeLineService, writer: FencedCodeWireRenderer) {
        this.payload = payload; this.service = service; this.writer = writer
    }
}
private class CodeUnitChange {
    let id: Int64
    let before: CodeUnitResources
    let update: FencedCodeLineServiceUpdate
    CodeUnitChange(id: Int64, before: CodeUnitResources, update: FencedCodeLineServiceUpdate) {
        this.id = id; this.before = before; this.update = update
    }
}
// Caller-owned current-document resource state, not another syntax tree.
// A render stages only touched units. Publication installs them atomically;
// cancellation releases staged entries while pure content caches may remain.
public class StandardPilotResources {
    private let units = HashMap<Int64, CodeUnitResources>()
    private let pending = HashMap<Int64, CodeUnitResources>()
    private let changes = ArrayList<CodeUnitChange>()
    private let dirtyUnits = HashSet<Int64>()
    private let removed = HashSet<Int64>()
    private let ids = HashMap<String, Int64>()
    private let allocated = ArrayList<String>()
    private var nextId: Int64 = -2
    private var document: String = ""
    private var version: Int64 = -1
    private var active: Bool = false
    private var config: String
    private var grammar: String
    private var revision: Int64 = 0
    private var capturedRevision: Int64 = 0
    private var acceptedRevision: Int64 = -1
    private var tokenWork: Int64 = 0
    private var bodyWork: Int64 = 0
    private var acceptedTokens: Int64 = 0
    private var acceptedWriters: Int64 = 0
    public prop lastTokenizeCalls: Int64 { get() { return acceptedTokens } }
    public prop lastLineWriterCalls: Int64 { get() { return acceptedWriters } }
    public StandardPilotResources(configRevision!: String = "initial", grammarRevision!: String = "initial") {
        config = configRevision; grammar = grammarRevision
    }
    public prop configurationRevision: Int64 { get() { return revision } }
    public func setRevisions(configRevision: String, grammarRevision: String): Unit {
        if (active) { throw IllegalArgumentException("Resource configuration changed during rendering") }
        if (configRevision != config || grammarRevision != grammar) {
            config = configRevision; grammar = grammarRevision; revision += 1
        }
    }
    private func key(unit: Int64, group: Int64, line: Int64, part: String): String {
        return "${unit}/${group}/${line}/${part}"
    }
    private func wireId(unit: Int64, group: Int64, line: Int64, part: String): Int64 {
        let name = key(unit, group, line, part)
        if (let Some(value) <- ids.get(name)) { return value }
        if (nextId < -9007199254740990) { throw IllegalArgumentException("Resource wire identity exhausted") }
        let value = nextId; nextId -= 2; ids[name] = value; allocated.add(name); return value
    }
    private func writer(id: Int64, payload: FencePayload, service: FencedCodeLineService,
        tree!: ?PersistentDocumentVersion = None): FencedCodeWireRenderer {
        return FencedCodeWireRenderer(id, payload, service, { group, line, part => wireId(id, group, line, part) }, sourceTree: tree)
    }
    private func state(id: Int64): ?CodeUnitResources {
        if (let Some(value) <- pending.get(id)) { return Some(value) }; return units.get(id)
    }
    private func handles(payload: FencePayload): Bool {
        if (payload.rendersPlainLiteral) { return false }
        let node = payload.materializeRenderShell()
        if (node.string("mermaid4cj.html").isSome() || node.string("codehl.html.dual").isSome() ||
            node.string("codehl.html.light").isSome() || node.string("codehl.html.dark").isSome()) { return false }
        if (payload.config.enableMermaid && payload.language.trimAscii().toAsciiLower() == "mermaid") {
            return payload.config.enableGroup && fencedCodeInitialLineGroups(payload).isSome()
        }
        return true
    }
    private func put(id: Int64, payload: FencePayload, update: FencedCodeLineServiceUpdate): Unit {
        let before = state(id).getOrThrow()
        pending[id] = CodeUnitResources(payload, update.nextService, writer(id, payload, update.nextService))
        changes.add(CodeUnitChange(id, before, update)); dirtyUnits.add(id)
        tokenWork += update.tokenizeCalls; bodyWork += update.writerCalls
    }
    private func forgetRow(unit: Int64, group: Int64, line: Int64): Unit {
        for (part in ["plain", "light", "dark"]) {
            for (suffix in ["row", "body"]) { ids.remove(key(unit, group, line, "${part}.${suffix}")) }
        }
    }
    private func forgetUnit(id: Int64, unit: CodeUnitResources): Unit {
        for (group in unit.service.groups) {
            for (part in ["plain", "light", "dark"]) { ids.remove(key(id, group.groupId, 0, "${part}.group")) }
            for (i in 0..group.lineCount) { forgetRow(id, group.groupId, group.tokens.line(i).id) }
        }
    }
    internal func begin(snapshot: EditingDocumentSnapshot, previous: ?EditingDocumentSnapshot): Unit {
        if (active || !document.isEmpty() && document != snapshot.tree.documentId ||
            previous.isSome() && version != previous.getOrThrow().tree.version ||
            previous.isNone() && version >= 0 && version != snapshot.tree.version) {
            throw IllegalArgumentException("Resource state requires its current document/render version")
        }
        active = true; capturedRevision = revision
        let damage = HashMap<Int64, ArrayList<LogicalTextSplice>>()
        if (previous.isSome() && (previous.getOrThrow().tree.version != snapshot.tree.version ||
            snapshot.patchBaseVersion == snapshot.tree.version)) {
        for (patch in snapshot.patches) {
            for (splice in patch.textSplices) {
                if (!damage.contains(splice.nodeId)) { damage[splice.nodeId] = ArrayList<LogicalTextSplice>() }
                damage[splice.nodeId].add(splice)
            }
            if (let Some(captured) <- patch.replacement) {
                let record = snapshot.tree.raw(captured.identity.nodeId) ?? captured
                if (let payload: FencePayload <- record.payload) {
                    let id = record.identity.nodeId; let old = state(id)
                    if (old.isNone()) { continue }
                    if (!handles(payload)) { removed.add(id); continue }
                    if (let Some(edits) <- damage.get(id)) {
                        for (edit in edits) { put(id, payload, state(id).getOrThrow().service.applyText(payload, edit.startByte, edit.endByte, edit.inserted)) }
                        damage.remove(id)
                    } else if (!refEq(old.getOrThrow().payload, payload)) {
                        if (!old.getOrThrow().payload.text.sharesTextRoot(payload.text)) {
                            throw IllegalArgumentException("Code resources require the actual logical damage window")
                        } else { put(id, payload, old.getOrThrow().service.reconfigure(payload, config, grammar)) }
                    }
                }
            }
            if (let Some(base) <- previous) {
                if (patch.replacement.isNone() && patch.deleteCount > 0) {
                    if (let Some(parent) <- base.tree.raw(patch.parentId)) {
                        let end = if (patch.start + patch.deleteCount < parent.childCount) { patch.start + patch.deleteCount } else { parent.childCount }
                        let stack = ArrayList<RawSyntaxNode>()
                        for (i in patch.start..end) { stack.add(parent.childAt(i)) }
                        while (!stack.isEmpty()) {
                            let node = stack.remove(at: stack.size - 1)
                            if (node.payload is FencePayload && snapshot.tree.raw(node.identity.nodeId).isNone()) { removed.add(node.identity.nodeId) }
                            for (i in 0..node.childCount) { stack.add(node.childAt(i)) }
                        }
                    }
                }
            }
        }
        }
        // An actual resource revision is a broad style/grammar invalidation,
        // unlike ordinary edits which never iterate the untouched unit table.
        if (acceptedRevision != revision) {
        for ((id, old) in units) {
            if (old.service.configRevision != config || old.service.grammarRevision != grammar) {
                if (let Some(raw) <- snapshot.tree.raw(id)) {
                    if (let payload: FencePayload <- raw.payload) { if (!dirtyUnits.contains(id) && handles(payload)) {
                        put(id, payload, old.service.reconfigure(payload, config, grammar))
                    } }
                }
            }
        }
        }
    }
    internal func updated(id: Int64): Bool { return dirtyUnits.contains(id) }
    internal func writeRecord(w: JsonWriter, record: RawSyntaxNode, tree: PersistentDocumentVersion,
        registry: RenderRegistry, previous: ?PersistentDocumentVersion, includeChildren: Bool): Bool {
        let optional = record.payload as FencePayload
        if (optional.isNone()) { return false }; let payload = optional.getOrThrow()
        if (!handles(payload)) { return false }
        let id = record.identity.nodeId
        if (state(id).isNone()) {
            let service = FencedCodeLineService.create(payload, config, grammar)
            pending[id] = CodeUnitResources(payload, service, writer(id, payload, service))
        }
        let node = payload.materializeRenderShell()
        if (let Some(span) <- tree.resolvedSpan(record)) { node.sourceSpan = span }; tree.applyExportProjections(node)
        let output = writer(id, payload, state(id).getOrThrow().service, tree: Some(tree))
        if (includeChildren && units.contains(id) && previous.flatMap({ old => old.raw(id) }).isSome()) {
            // A target view may change wrapper metadata while the token rows
            // remain installed. Refresh its shell and retain their identities.
            output.writeTemplate(w, node, registry); return true
        }
        if (includeChildren || !units.contains(id)) { output.writeInitial(w, node, registry) }
        else { output.writeTemplate(w, node, registry) }
        return true
    }
    internal func writeChanges(w: JsonWriter, tree: PersistentDocumentVersion, registry: RenderRegistry): Unit {
        for (change in changes) {
            if (removed.contains(change.id)) { continue }
            if (let Some(record) <- tree.raw(change.id)) {
                let payload = (record.payload as FencePayload).getOrThrow(); let node = payload.materializeRenderShell()
                if (let Some(span) <- tree.resolvedSpan(record)) { node.sourceSpan = span }; tree.applyExportProjections(node)
                writer(change.id, change.before.payload, change.before.service, tree: Some(tree)).writeChanges(w, change.update, node, registry)
            }
        }
    }
    internal func commit(snapshot: EditingDocumentSnapshot): Unit {
        if (!active || capturedRevision != revision) { throw IllegalArgumentException("Obsolete resource render") }
        for (id in removed) {
            if (let Some(unit) <- units.get(id)) { forgetUnit(id, unit); units.remove(id) }
        }
        for ((id, unit) in pending) { if (!removed.contains(id)) { units[id] = unit } }
        for (change in changes) {
            if (change.update.regroup) {
                let live = HashSet<Int64>()
                for (group in change.update.nextService.groups) { live.add(group.groupId) }
                for (group in change.before.service.groups) {
                    if (!live.contains(group.groupId)) {
                        for (part in ["plain", "light", "dark"]) { ids.remove(key(change.id, group.groupId, 0, "${part}.group")) }
                        for (i in 0..group.lineCount) { forgetRow(change.id, group.groupId, group.tokens.line(i).id) }
                    }
                }
            }
            for (splice in change.update.rowSplices) {
                var oldGroup: ?FencedCodeServiceGroup = None
                for (group in change.before.service.groups) { if (group.groupId == splice.groupId) { oldGroup = Some(group); break } }
                if (oldGroup.isNone()) { continue }
                let old = oldGroup.getOrThrow(); let inserted = splice.rows
                for (i in splice.start..splice.start + splice.deleteCount) {
                    let oldId = old.tokens.line(i).id; var reused = false
                    for (row in inserted) { if (row.lineId == oldId) { reused = true; break } }
                    if (!reused) { forgetRow(change.id, splice.groupId, oldId) }
                }
            }
        }
        document = snapshot.tree.documentId; version = snapshot.tree.version; acceptedRevision = revision
        acceptedTokens = tokenWork; acceptedWriters = bodyWork; clear()
    }
    internal func rollback(): Unit {
        for (name in allocated) { ids.remove(name) }; clear()
    }
    private func clear(): Unit {
        pending.clear(); changes.clear(); dirtyUnits.clear(); removed.clear(); allocated.clear(); tokenWork = 0; bodyWork = 0; active = false
    }
    public func close(): Unit {
        if (active) { throw IllegalArgumentException("Resource render is active") }
        units.clear(); ids.clear(); document = ""; version = -1
    }
}
