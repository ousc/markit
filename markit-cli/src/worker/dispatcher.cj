package markit_cli.worker

import std.collection.{ArrayList, HashMap}
import std.fs.Path
import std.sync.Mutex
import seajson.*
import markit.core.editing.{EditingTextEdit, EditingRange, EditingCoordinate}
import markit.core.render.writeSourceDamage
import markit.plugins.standard.pilot.PilotRenderTransaction
import markit_kit.workspace.{WorkspaceSession, WorkspaceDocument, WorkspaceFileEvent, WorkspacePaths}
import markit_kit.workspace.discovery.{DiscoveredProject, WorkspaceLanguageState}
import markit_cli.worker.protocol.{WorkerRequest, parseWorkerRequest, workerString, workerInt, WorkerProtocolLimits}

internal class WorkerDocument {
    public let uri: String
    public let projectId: String
    public let sessionId: String
    public let document: WorkspaceDocument
    public var renderVersion: Int64 = -1
    public var revision: Int64 = -1
    public var renderEpoch: Int64 = 0
    public var clientBase: ?Int64 = None
    public WorkerDocument(uri: String, projectId: String, sessionId: String, document: WorkspaceDocument) {
        this.uri = uri; this.projectId = projectId; this.sessionId = sessionId; this.document = document
    }
}

private func requestArray(v: JsonValue, key: String): Array<JsonValue> {
    return match (jsonField(v, key)) {
        case Some(JsonArrVal(items)) => items.toArray()
        case _ => throw IllegalArgumentException("E_REQUEST:${key}")
    }
}
private func optionalString(v: JsonValue, key: String): ?String {
    if (jsonField(v, key).isNone()) { return None }; return Some(workerString(v, key))
}
private func stringsJson(values: Array<String>): String {
    let out = StringBuilder(); out.append("[")
    for (i in 0..values.size) { if (i > 0) { out.append(",") }; out.append(jsonStringLiteral(values[i])) }
    out.append("]"); return out.toString()
}
private func projectJson(project: DiscoveredProject): String {
    return buildJsonObject({ w => w.name("projectId").value(project.key).name("id").value(project.id)
        .name("title").value(project.title).name("configPath").value(project.configPath)
        .name("workspaceRoot").value(project.workspaceRoot).name("languages").rawValue(stringsJson(project.languages)) })
}
private func projectsJson(projects: Array<DiscoveredProject>): String {
    let out = StringBuilder(); out.append("[")
    for (i in 0..projects.size) { if (i > 0) { out.append(",") }; out.append(projectJson(projects[i])) }
    out.append("]"); return out.toString()
}

// The executor alone owns Workspace/Document objects. The reader can only
// admit bounded work and mutate cancellation tokens through scheduler.gate.
public class WorkerDispatcher {
    public let workerEpoch: String
    private let assets: String
    private let output: (String) -> Unit
    private let writer = Mutex()
    private let scheduler = WorkerScheduler()
    private var workspace: ?WorkspaceSession = None
    private var workspaceId: String = ""
    private let documents = HashMap<String, WorkerDocument>()
    private var initialized: Bool = false
    private var generation: Int64 = 0
    private var nextSession: Int64 = 0
    private var stopping: Bool = false
    public WorkerDispatcher(workerEpoch: String, assets: String, output: (String) -> Unit) {
        this.workerEpoch = workerEpoch; this.assets = assets; this.output = output
    }
    public prop pendingCount: Int64 { get() { return scheduler.pendingCount } }
    public prop pendingBodyBytes: Int64 { get() { return scheduler.pendingBytes } }
    public func endInput(): Unit { scheduler.end() }
    private func send(body: String): Unit {
        try { synchronized(writer) { output(body) } }
        catch (error: Exception) { scheduler.end(); throw error }
    }
    private func response(request: WorkerRequest, code: String, record!: ?WorkerDocument = None,
        result!: String = "{}", message!: String = ""): String {
        return buildJsonObject({ w =>
            w.name("protocolVersion").value(1).name("type").value("response").name("workerEpoch").value(workerEpoch)
                .name("requestId").value(request.requestId).name("uri").value(jsonFieldString(request.params, "uri") ?? "")
                .name("code").value(code).name("workspaceId").value(workspaceId)
            if (let Some(value) <- record) {
                w.name("sessionId").value(value.sessionId).name("documentId").value(value.document.documentId)
                    .name("projectId").value(value.projectId).name("sourceVersion").value(value.document.sourceVersion)
                    .name("parseVersion").value(value.document.parseVersion).name("contextVersion").value(value.document.contextVersion)
                    .name("renderVersion").value(value.renderVersion)
            }
            if (!message.isEmpty()) { w.name("message").value(message) }
            w.name("result").rawValue(result)
        })
    }
    private func sameDocument(a: WorkerRequest, b: WorkerRequest): Bool {
        return jsonFieldString(a.params, "workspaceId") == jsonFieldString(b.params, "workspaceId") &&
            (a.method == "document/open" || b.method == "document/open" || jsonFieldString(a.params, "sessionId") == jsonFieldString(b.params, "sessionId")) &&
            jsonFieldString(a.params, "uri") == jsonFieldString(b.params, "uri")
    }
    private func isComputation(request: WorkerRequest): Bool {
        return request.method == "document/flush" || request.method == "resync" || request.method == "document/open"
    }
    public func receive(body: String): Unit {
        var parsed: ?WorkerRequest = None
        try {
            let request = parseWorkerRequest(body); parsed = Some(request)
            synchronized(scheduler.gate) {
                var knownMethod = false
                for (method in ["initialize", "workspace/open", "workspace/config", "workspace/language", "workspace/files", "workspace/close",
                    "document/open", "document/change", "document/flush", "document/close", "cancel", "resync", "shutdown"]) {
                    if (request.method == method) { knownMethod = true; break }
                }
                if (!knownMethod) { send(response(request, "E_METHOD")); return }
                if (request.workerEpoch != workerEpoch && !(request.method == "initialize" && request.workerEpoch.isEmpty())) {
                    send(response(request, "E_EPOCH")); return
                }
                if (!initialized && request.method != "initialize") { send(response(request, "E_REQUEST", message: "initialize first")); return }
                if (stopping) { send(response(request, "E_CANCELLED")); return }
                if (scheduler.hasPending(request.requestId)) { send(response(request, "E_DUPLICATE_REQUEST")); return }
                if (request.method == "cancel") {
                    currentWorkspace(request)
                    let target = workerString(request.params, "targetRequestId")
                    let uri = workerString(request.params, "uri")
                    let session = optionalString(request.params, "sessionId")
                    if (session.isSome()) { documentFor(request) }
                    let cancelled = scheduler.cancel(target, { pending =>
                        if (!isComputation(pending) || jsonFieldString(pending.params, "workspaceId") != Some(workspaceId) ||
                            jsonFieldString(pending.params, "uri") != Some(uri)) { return false }
                        return if (session.isSome()) { sameDocument(pending, request) } else { pending.method == "document/open" }
                    })
                    // Before open ACK there is intentionally no sessionId.
                    // Only that exact pending open request may be cancelled.
                    send(response(request, if (cancelled) { "CANCELLED" } else { "E_NOT_PENDING" },
                        result: buildJsonObject({ w => w.name("targetRequestId").value(target) })))
                    return
                }
                if (request.method == "document/change" || request.method == "document/flush" || request.method == "resync" || request.method == "document/close") {
                    documentFor(request) // Identity facts only; no source/view access on reader.
                }
                scheduler.admit(request)
                if (request.method == "document/flush") { send(response(request, "QUEUED")) }
                if (request.method == "document/change" || request.method == "document/flush" || request.method == "resync" || request.method == "document/close") {
                    scheduler.supersede({ old => old.requestId != request.requestId && isComputation(old) && sameDocument(old, request) })
                }
                // Config/language/files are accepted by the executor. Before
                // that actor turn the old view may still legitimately commit.
                if (request.method == "workspace/open" || request.method == "workspace/close" || request.method == "shutdown") {
                    scheduler.supersede({ old => old.requestId != request.requestId && isComputation(old) })
                }
                if (request.method == "shutdown") { stopping = true }
            }
        } catch (error: Exception) {
            if (let Some(request) <- parsed) { send(response(request, errorCode(error.message), message: error.message)) }
            else { send("{\"protocolVersion\":1,\"type\":\"response\",\"workerEpoch\":" + jsonStringLiteral(workerEpoch) +
                ",\"requestId\":\"\",\"uri\":\"\",\"code\":\"E_REQUEST\",\"message\":" + jsonStringLiteral(error.message) + "}") }
        }
    }
    private func errorCode(message: String): String {
        for (code in ["E_REQUEST", "E_METHOD", "E_EPOCH", "E_WORKSPACE", "E_SESSION", "E_ALREADY_OPEN", "E_NOT_OPEN",
            "E_DUPLICATE_REQUEST", "E_VERSION_RESYNC", "E_BACKPRESSURE", "E_NOT_PENDING", "E_CANCELLED", "E_SUPERSEDED"]) {
            if (message == code || message.startsWith(code + ":")) { return code }
        }; return "E_COMPUTE"
    }
    private func currentWorkspace(request: WorkerRequest): WorkspaceSession {
        if (workspace.isNone() || workerString(request.params, "workspaceId") != workspaceId) { throw IllegalArgumentException("E_WORKSPACE") }
        return workspace.getOrThrow()
    }
    private func documentFor(request: WorkerRequest): WorkerDocument {
        currentWorkspace(request)
        let record = documents.get(WorkspacePaths.key(workerString(request.params, "uri"))) ?? throw IllegalArgumentException("E_NOT_OPEN")
        if (record.sessionId != workerString(request.params, "sessionId")) { throw IllegalArgumentException("E_SESSION") }
        if (let Some(id) <- optionalString(request.params, "documentId")) {
            if (id != record.document.documentId) { throw IllegalArgumentException("E_SESSION") }
        }; return record
    }
    private func terminal(job: WorkerJob, code: String, record!: ?WorkerDocument = None, result!: String = "{}", message!: String = ""): Unit {
        scheduler.terminal(job, { => send(response(job.request, code, record: record, result: result, message: message)) })
    }
    public func run(): Int64 {
        var exitCode: Int64 = 0
        try {
            while (true) {
                let next = scheduler.next(); if (next.isNone()) { break }; let job = next.getOrThrow()
                if (job.cancelled) { terminal(job, job.cancellation); continue }
                try { execute(job) }
                catch (error: Exception) {
                    var record: ?WorkerDocument = None
                    if (let Some(uri) <- jsonFieldString(job.request.params, "uri")) { record = documents.get(WorkspacePaths.key(uri)) }
                    terminal(job, if (job.cancelled) { job.cancellation } else { errorCode(error.message) }, record: record, message: error.message)
                }
                if (job.request.method == "shutdown") { break }
            }
        } catch (_: Exception) { exitCode = 2 }
        finally {
            scheduler.end()
            if (let Some(value) <- workspace) { value.close() }
            synchronized(scheduler.gate) { workspace = None; documents.clear(); workspaceId = "" }
        }; return exitCode
    }
    private func invalidateComputations(ids: Array<String>): Unit {
        synchronized(scheduler.gate) {
            scheduler.supersede({ pending =>
                if (!isComputation(pending)) { return false }
                if (let Some(uri) <- jsonFieldString(pending.params, "uri")) {
                    if (let Some(record) <- documents.get(WorkspacePaths.key(uri))) {
                        for (id in ids) { if (id == record.document.documentId) { return true } }
                    }
                }; return false
            })
        }
    }
    private func ensureVersion(request: WorkerRequest, record: WorkerDocument): Unit {
        if (workerInt(request.params, "version") != record.document.sourceVersion) { throw IllegalArgumentException("E_VERSION_RESYNC") }
    }
    private func flushProject(projectId: String): Unit {
        let current = workspace.getOrThrow()
        for ((_, record) in documents) {
            if (record.projectId == projectId && record.document.sourceVersion != record.document.parseVersion) {
                let result = current.flush(record.document.documentId)
                if (!result.committed) { throw IllegalStateException(result.reason) }
            }
        }
    }
    private func execute(job: WorkerJob): Unit {
        let request = job.request; let v = request.params; let method = request.method
        if (method == "initialize") {
            synchronized(scheduler.gate) { initialized = true }
            terminal(job, "OK", result: "{\"protocolVersion\":1,\"maxHeaderBytes\":8192,\"maxBodyBytes\":16777216,\"maxPending\":16,\"maxPendingBytes\":33554432,\"methods\":[\"initialize\",\"workspace/open\",\"workspace/config\",\"workspace/language\",\"workspace/files\",\"workspace/close\",\"document/open\",\"document/change\",\"document/flush\",\"document/close\",\"cancel\",\"resync\",\"shutdown\"]}"); return
        }
        if (method == "workspace/open") {
            let roots = ArrayList<String>()
            for (item in requestArray(v, "roots")) {
                let path = match (item) { case JsonStrVal(value) => value; case _ => throw IllegalArgumentException("E_REQUEST:roots") }
                if (!Path(path).isAbsolute()) { throw IllegalArgumentException("E_REQUEST:absolute roots") }; roots.add(path)
            }
            if (roots.isEmpty()) { throw IllegalArgumentException("E_REQUEST:roots") }
            let candidate = WorkspaceSession(roots.toArray(), assetRoot: assets)
            let previous = workspace
            synchronized(scheduler.gate) { workspace = Some(candidate); generation += 1; workspaceId = "workspace-${generation}"; documents.clear() }
            if (let Some(old) <- previous) { old.close() }
            terminal(job, "OK", result: buildJsonObject({ w => w.name("workspaceId").value(workspaceId).name("projects").rawValue(projectsJson(candidate.projects)) })); return
        }
        if (method == "shutdown") { terminal(job, "OK"); return }
        let current = currentWorkspace(request)
        if (method == "workspace/close") {
            current.close(); synchronized(scheduler.gate) { workspace = None; documents.clear(); workspaceId = "" }
            terminal(job, "OK"); return
        }
        if (method == "workspace/config" || method == "workspace/language") {
            let project = workerString(v, "projectId"); flushProject(project)
            let ids = if (method == "workspace/config") { current.config(project, workerString(v, "configPath"), workerString(v, "content")) }
                else { current.setLanguage(project, workerString(v, "language")); current.takeInvalidatedDocuments() }
            invalidateComputations(ids)
            terminal(job, "OK", result: buildJsonObject({ w => w.name("invalidatedDocuments").rawValue(stringsJson(ids)).name("language").value(current.projectLanguage(project)) })); return
        }
        if (method == "workspace/files") {
            let events = ArrayList<WorkspaceFileEvent>()
            for (event in requestArray(v, "events")) {
                let version = workerInt(event, "version"); let kind = workerString(event, "kind")
                let oldUri = optionalString(event, "oldUri")
                if (version < 0 || (kind != "changed" && kind != "created" && kind != "deleted" && kind != "renamed") ||
                    (kind == "renamed" && oldUri.isNone())) { throw IllegalArgumentException("E_REQUEST:file event") }
                events.add(WorkspaceFileEvent(workerString(event, "uri"), version, kind: kind,
                    oldUri: oldUri, text: optionalString(event, "text")))
            }
            let ids = current.files(events.toArray()); invalidateComputations(ids)
            terminal(job, "OK", result: buildJsonObject({ w => w.name("invalidatedDocuments").rawValue(stringsJson(ids)) })); return
        }
        if (method == "document/open") {
            let uri = workerString(v, "uri"); let key = WorkspacePaths.key(uri)
            if (workerInt(v, "version") != 0) { throw IllegalArgumentException("E_REQUEST:open version") }
            if (documents.contains(key)) { throw IllegalArgumentException("E_ALREADY_OPEN") }
            let opened = current.open(uri, text: optionalString(v, "text"), projectKey: optionalString(v, "projectId"),
                isCurrent: { => scheduler.current(job) })
            if (opened.document.isNone()) {
                if (!scheduler.current(job)) { throw IllegalArgumentException(job.cancellation) }
                terminal(job, if (opened.requiresChoice) { "CHOICE" } else { "E_NOT_OPEN" },
                    result: buildJsonObject({ w => w.name("candidates").rawValue(projectsJson(opened.candidates)) })); return
            }
            let record = WorkerDocument(uri, opened.projectKey.getOrThrow(), "session-${nextSession + 1}", opened.document.getOrThrow())
            var acknowledged = false
            try {
                let language = current.projectLanguage(record.projectId)
                var saved = false
                for (project in current.projects) {
                    if (project.key == record.projectId) { saved = WorkspaceLanguageState.load(project).isSome(); break }
                }
                let hasSavedLanguage = saved
                synchronized(scheduler.gate) {
                    if (scheduler.current(job)) {
                        nextSession += 1; documents[key] = record
                        // Open acknowledges identities and accepted source only.
                        // Native/progressive display starts at document/flush.
                        terminal(job, "OK", record: Some(record), result: buildJsonObject({ w => w.name("documentId").value(record.document.documentId)
                            .name("sessionId").value(record.sessionId).name("projectId").value(record.projectId)
                            .name("language").value(language).name("hasSavedLanguage").value(hasSavedLanguage) }))
                        acknowledged = true
                    }
                }
            } finally {
                if (!acknowledged) {
                    synchronized(scheduler.gate) { documents.remove(key) }
                    current.closeDocument(record.document.documentId)
                }
            }
            if (!acknowledged) { throw IllegalArgumentException(job.cancellation) }; return
        }

        let record = documentFor(request)
        if (method == "document/change") {
            let base = workerInt(v, "baseVersion"); let next = workerInt(v, "newVersion")
            if (base != record.document.sourceVersion) { throw IllegalArgumentException("E_VERSION_RESYNC") }
            let values = requestArray(v, "edits")
            if (base < 0 || next != base + 1 || values.isEmpty() || values.size > 256) { throw IllegalArgumentException("E_REQUEST:edits/version") }
            let edits = ArrayList<EditingTextEdit>(); var end: Int64 = 0
            let source = record.document.session.source.current
            for (edit in values) {
                let start = workerInt(edit, "startUtf16"); let finish = workerInt(edit, "endUtf16")
                if (start < end || start < 0 || finish < start) { throw IllegalArgumentException("E_REQUEST:edit ranges") }
                if (source.byteAtCoordinate(start, EditingCoordinate.Utf16).isNone() || source.byteAtCoordinate(finish, EditingCoordinate.Utf16).isNone()) {
                    throw IllegalArgumentException("E_REQUEST:edit UTF16 endpoint")
                }
                edits.add(EditingTextEdit(EditingRange(start, finish, coordinate: EditingCoordinate.Utf16), workerString(edit, "text"))); end = finish
            }
            let accepted = current.change(record.document.documentId, base, edits.toArray())
            let damage = record.document.session.source.sourceDamage(base, accepted)
            terminal(job, "OK", record: Some(record), result: buildJsonObject({ w => writeSourceDamage(w, damage); w })); return
        }
        if (method == "document/flush" || method == "resync") {
            ensureVersion(request, record)
            if (method == "resync") {
                let base = workerInt(v, "lastRenderRevision")
                if (base < -1 || base > record.revision) { throw IllegalArgumentException("E_REQUEST:lastRenderRevision") }
                record.clientBase = Some(base); record.document.requestResync()
            }
            let result = current.flush(record.document.documentId)
            if (!result.committed) { throw IllegalStateException(result.reason) }
            publish(job, record)
            terminal(job, "COMMITTED", record: Some(record), result: buildJsonObject({ w => w.name("syntaxUnitsParsed").value(result.syntaxUnitsParsed)
                .name("semanticOwnersReplayed").value(result.semanticOwnersReplayed).name("renderRevision").value(record.revision) })); return
        }
        if (method == "document/close") {
            current.closeDocument(record.document.documentId); synchronized(scheduler.gate) { documents.remove(WorkspacePaths.key(record.uri)) }
            terminal(job, "OK"); return
        }
        throw IllegalArgumentException("E_METHOD")
    }
    private func publish(job: WorkerJob, record: WorkerDocument): Unit {
        let completed = record.document.publishTransactionsIfCurrent({ transaction, canCommit => publishTransaction(job, record, transaction, canCommit) },
            isCurrent: { => scheduler.current(job) })
        if (!completed) { throw IllegalArgumentException(if (job.cancelled) { job.cancellation } else { "E_COMPUTE" }) }
    }
    private func publishTransaction(job: WorkerJob, record: WorkerDocument, rendered: PilotRenderTransaction, canCommit: () -> Bool): Bool {
        if (!scheduler.current(job)) { return false }
        let transaction = rendered.json
        let revision = record.revision + 1
        let epoch = record.renderEpoch + (if (rendered.initialize && record.revision >= 0) { 1 } else { 0 })
        let id = "${record.sessionId}:${revision}"
        let common = ",\"protocolVersion\":1,\"type\":\"transaction\",\"workerEpoch\":" + jsonStringLiteral(workerEpoch) +
            ",\"workspaceId\":" + jsonStringLiteral(workspaceId) + ",\"sessionId\":" + jsonStringLiteral(record.sessionId) +
            ",\"uri\":" + jsonStringLiteral(record.uri) + ",\"documentId\":" + jsonStringLiteral(record.document.documentId) +
            ",\"requestId\":" + jsonStringLiteral(job.request.requestId) + ",\"transactionId\":" + jsonStringLiteral(id)
        let base = record.clientBase ?? record.revision
        send("{\"phase\":\"begin\"" + common + ",\"sourceVersion\":${record.document.sourceVersion},\"parseVersion\":${record.document.parseVersion}," +
            "\"contextVersion\":${record.document.contextVersion},\"renderEpoch\":${epoch},\"baseRenderRevision\":${base},\"targetRenderRevision\":${revision}," +
            "\"baseVersion\":${rendered.baseVersion},\"targetVersion\":${rendered.targetVersion}}")
        var start: Int64 = 0; var count: Int64 = 0
        while (start < transaction.size) {
            if (!scheduler.current(job)) { send("{\"phase\":\"abort\"" + common + ",\"code\":\"E_CANCELLED\"}"); return false }
            var end = min(start + WorkerProtocolLimits.targetChunkBytes, transaction.size)
            while (end < transaction.size && (transaction[end] & 0xC0) == 0x80) { end -= 1 }
            send("{\"phase\":\"patch\"" + common + ",\"chunkIndex\":${count},\"data\":" + jsonStringLiteral(transaction[start..end]) + "}")
            start = end; count += 1
        }
        let chunkCount = count
        let committed = scheduler.commit(job, canCommit, { =>
            send("{\"phase\":\"commit\"" + common + ",\"chunkCount\":${chunkCount}}")
            record.revision = revision; record.renderVersion = record.document.sourceVersion; record.renderEpoch = epoch; record.clientBase = None
        })
        if (!committed) { send("{\"phase\":\"abort\"" + common + ",\"code\":\"E_CANCELLED\"}") }
        return committed
    }
}
