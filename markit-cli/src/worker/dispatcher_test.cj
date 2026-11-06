package markit_cli.worker

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList
import std.sync.{Mutex, Condition, Barrier}
import std.fs.{Path, Directory, remove}
import std.env.getStdErr
import seajson.*
import markit_kit.utils.FileHandler
import markit_kit.workspace.WorkspacePaths
import markit_cli.worker.protocol.WorkerRequest

private class WorkerMessages {
    private let lock = Mutex()
    private let changed: Condition
    private let values = ArrayList<JsonValue>()
    private var trigger: String = ""
    private var target: ?WorkerDispatcher = None
    private var inputs: Array<String> = []
    public WorkerMessages() { changed = synchronized(lock) { lock.condition() } }
    public func append(body: String): Unit {
        let parsed = parseJson(body)
        var destination: ?WorkerDispatcher = None; var packets: Array<String> = []
        synchronized(lock) {
            values.add(parsed)
            if (!trigger.isEmpty() && jsonFieldString(parsed, "requestId") == Some(trigger) && jsonFieldString(parsed, "code") == Some("OK")) {
                destination = target; packets = inputs; trigger = ""; target = None; inputs = []
            }
            changed.notifyAll()
        }
        if (let Some(worker) <- destination) { for (packet in packets) { worker.receive(packet) } }
    }
    public func arm(id: String, worker: WorkerDispatcher, packets: Array<String>): Unit {
        synchronized(lock) { trigger = id; target = Some(worker); inputs = packets.clone() }
    }
    public func terminal(id: String): JsonValue {
        return synchronized(lock) {
            var result: ?JsonValue = None
            while (result.isNone()) {
                for (value in values) {
                    if (jsonFieldString(value, "requestId") == Some(id) && jsonFieldString(value, "type") == Some("response") &&
                        jsonFieldString(value, "code") != Some("QUEUED")) { result = Some(value); break }
                }
                if (result.isNone() && !changed.wait(timeout: 30 * Duration.second)) { throw IllegalStateException("Worker response timeout: ${id}") }
            }
            let response = result.getOrThrow()
            let code = jsonFieldString(response, "code") ?? ""
            if (code.startsWith("E_")) {
                let message = jsonFieldString(response, "message") ?? ""
                var end = min(512, message.size)
                while (end < message.size && (message[end] & 0xC0) == 0x80) { end -= 1 }
                getStdErr().writeln("Worker response requestId=${id}, code=${code}, message=" + message[..end])
                getStdErr().flush()
            }
            response
        }
    }
    public func transactions(): Int64 {
        synchronized(lock) {
            var count: Int64 = 0
            for (value in values) { if (jsonFieldString(value, "type") == Some("transaction")) { count += 1 } }
            return count
        }
    }
    public func commitCount(): Int64 {
        synchronized(lock) {
            var count: Int64 = 0
            for (value in values) { if (jsonFieldString(value, "phase") == Some("commit")) { count += 1 } }
            return count
        }
    }
}
private func workerPacket(id: String, method: String, fields!: String = "", epoch!: String = "test-epoch"): String {
    return "{\"protocolVersion\":1,\"workerEpoch\":" + jsonStringLiteral(epoch) + ",\"requestId\":" + jsonStringLiteral(id) +
        ",\"method\":" + jsonStringLiteral(method) + fields + "}"
}
private class WorkerFlag { public var value = false }

@Test
@Tag[WorkerDispatch]
class WorkerDispatcherTests {
    @TestCase
    func actualWorkspaceAckHasNoRenderAndCloseReopenRejectsOldSession() {
        let root = WorkspacePaths.filePath(Directory.createTemp(Path(".")).toString())
        FileHandler.writeFileContent(root + "/markit.json", "{\"format\":\"website\",\"codeBlock\":{\"enabled\":false},\"i18n\":{\"default\":\"en\",\"target\":\"en\"},\"summary\":[{\"file\":\"markit.md\",\"showDrafts\":false}]}")
        FileHandler.writeFileContent(root + "/markit.md", "- [:{Page}:](page.md)\n")
        FileHandler.writeFileContent(root + "/page.md", "# H\n\nhello😀")
        FileHandler.writeFileContent(root + "/other/markit.json", "{\"format\":\"website\",\"codeBlock\":{\"enabled\":false},\"i18n\":{\"default\":\"en\",\"target\":\"en\"},\"summary\":[{\"file\":\"markit.md\",\"showDrafts\":false}]}")
        FileHandler.writeFileContent(root + "/other/markit.md", "- [:{Other}:](other.md)\n")
        FileHandler.writeFileContent(root + "/other/other.md", "# Other")
        let messages = WorkerMessages(); let worker = WorkerDispatcher("test-epoch", "", { body => messages.append(body) })
        let running = spawn { => worker.run() }
        try {
            worker.receive(workerPacket("init", "initialize", epoch: ""))
            @Expect(jsonFieldString(messages.terminal("init"), "code"), Some("OK"))
            worker.receive(workerPacket("workspace", "workspace/open", fields: ",\"roots\":[" + jsonStringLiteral(root) + "]"))
            let openedWorkspace = messages.terminal("workspace")
            let workspace = jsonFieldString(jsonField(openedWorkspace, "result").getOrThrow(), "workspaceId").getOrThrow()
            let scope = ",\"workspaceId\":" + jsonStringLiteral(workspace)
            var otherProject = ""
            match (jsonField(jsonField(openedWorkspace, "result").getOrThrow(), "projects")) {
                case Some(JsonArrVal(projects)) => for (project in projects) {
                    if (let Some(configPath) <- jsonFieldString(project, "configPath")) {
                        if (WorkspacePaths.key(configPath) == WorkspacePaths.key(root + "/other/markit.json")) { otherProject = jsonFieldString(project, "projectId").getOrThrow() }
                    }
                }
                case _ => ()
            }
            @Expect(otherProject.isEmpty(), false)
            let uri = root + "/page.md"
            worker.receive(workerPacket("open", "document/open", fields: scope + ",\"uri\":" + jsonStringLiteral(uri) + ",\"version\":0"))
            let opened = messages.terminal("open"); @Expect(jsonFieldString(opened, "code"), Some("OK"))
            let session = jsonFieldString(opened, "sessionId").getOrThrow()
            let identity = scope + ",\"uri\":" + jsonStringLiteral(uri) + ",\"sessionId\":" + jsonStringLiteral(session)
            @Expect(jsonFieldInt(opened, "renderVersion"), Some(-1)); @Expect(messages.transactions(), 0)
            worker.receive(workerPacket("initial-flush", "document/flush", fields: identity + ",\"version\":0"))
            @Expect(jsonFieldString(messages.terminal("initial-flush"), "code"), Some("COMMITTED"))
            let frames = messages.transactions(); @Expect(messages.commitCount() > 0, true)
            // A surrogate split and an out-of-document endpoint are request
            // errors. Both reject the whole batch before accepting source.
            worker.receive(workerPacket("half-surrogate", "document/change", fields: identity + ",\"baseVersion\":0,\"newVersion\":1,\"edits\":[{\"startUtf16\":11,\"endUtf16\":11,\"text\":\"X\"}]"))
            let split = messages.terminal("half-surrogate")
            @Expect(jsonFieldString(split, "code"), Some("E_REQUEST")); @Expect(jsonFieldInt(split, "sourceVersion"), Some(0))
            @Expect(jsonFieldInt(split, "parseVersion"), Some(0)); @Expect(messages.transactions(), frames)
            worker.receive(workerPacket("outside-endpoint", "document/change", fields: identity + ",\"baseVersion\":0,\"newVersion\":1,\"edits\":[{\"startUtf16\":999,\"endUtf16\":999,\"text\":\"X\"}]"))
            let outside = messages.terminal("outside-endpoint")
            @Expect(jsonFieldString(outside, "code"), Some("E_REQUEST")); @Expect(jsonFieldInt(outside, "sourceVersion"), Some(0))
            worker.receive(workerPacket("bad-event", "workspace/files", fields: scope + ",\"events\":[{\"uri\":" + jsonStringLiteral(uri) + ",\"version\":-1,\"kind\":\"changed\"}]"))
            @Expect(jsonFieldString(messages.terminal("bad-event"), "code"), Some("E_REQUEST")); @Expect(messages.transactions(), frames)
            worker.receive(workerPacket("change", "document/change", fields: identity + ",\"baseVersion\":0,\"newVersion\":1,\"edits\":[{\"startUtf16\":10,\"endUtf16\":12,\"text\":\"中\"}]"))
            let ack = messages.terminal("change")
            @Expect(jsonFieldString(ack, "code"), Some("OK")); @Expect(jsonFieldInt(ack, "sourceVersion"), Some(1))
            @Expect(jsonFieldInt(ack, "parseVersion"), Some(0)); @Expect(messages.transactions(), frames)
            worker.receive(workerPacket("flush", "document/flush", fields: identity + ",\"version\":1"))
            @Expect(jsonFieldString(messages.terminal("flush"), "code"), Some("COMMITTED"))
            worker.receive(workerPacket("stale", "document/change", fields: identity + ",\"baseVersion\":0,\"newVersion\":1,\"edits\":[{\"startUtf16\":0,\"endUtf16\":0,\"text\":\"bad\"}]"))
            @Expect(jsonFieldString(messages.terminal("stale"), "code"), Some("E_VERSION_RESYNC"))
            // Admit unrelated project work while a flush is queued, before
            // its executor turn. It must not predict a global invalidation.
            messages.arm("second-change", worker, [
                workerPacket("second-flush", "document/flush", fields: identity + ",\"version\":2"),
                workerPacket("other-files", "workspace/files", fields: scope + ",\"events\":[{\"uri\":" + jsonStringLiteral(root + "/other/other.md") + ",\"version\":1,\"kind\":\"changed\",\"text\":\"# Updated other\"}]"),
                workerPacket("other-language", "workspace/language", fields: scope + ",\"projectId\":" + jsonStringLiteral(otherProject) + ",\"language\":\"zh\"")
            ])
            worker.receive(workerPacket("second-change", "document/change", fields: identity + ",\"baseVersion\":1,\"newVersion\":2,\"edits\":[{\"startUtf16\":5,\"endUtf16\":6,\"text\":\"h\"}]"))
            @Expect(jsonFieldInt(messages.terminal("second-change"), "sourceVersion"), Some(2))
            @Expect(jsonFieldString(messages.terminal("second-flush"), "code"), Some("COMMITTED"))
            @Expect(jsonFieldString(messages.terminal("other-files"), "code"), Some("OK"))
            @Expect(jsonFieldString(messages.terminal("other-language"), "code"), Some("OK"))
            worker.receive(workerPacket("reset", "resync", fields: identity + ",\"version\":2,\"lastRenderRevision\":-1"))
            @Expect(jsonFieldString(messages.terminal("reset"), "code"), Some("COMMITTED"))
            // Pending open may be cancelled before it has any sessionId.
            // A subsequent actual open of that URI must not find an orphan.
            messages.arm("close", worker, [
                workerPacket("cancelled-open", "document/open", fields: scope + ",\"uri\":" + jsonStringLiteral(uri) + ",\"version\":0"),
                workerPacket("cancel-open", "cancel", fields: scope + ",\"uri\":" + jsonStringLiteral(uri) + ",\"targetRequestId\":\"cancelled-open\"")
            ])
            worker.receive(workerPacket("close", "document/close", fields: identity))
            @Expect(jsonFieldString(messages.terminal("close"), "code"), Some("OK"))
            @Expect(jsonFieldString(messages.terminal("cancel-open"), "code"), Some("CANCELLED"))
            @Expect(jsonFieldString(messages.terminal("cancelled-open"), "code"), Some("E_CANCELLED"))
            worker.receive(workerPacket("reopen", "document/open", fields: scope + ",\"uri\":" + jsonStringLiteral(uri) + ",\"version\":0,\"text\":\"# H\\n\\nhello中\""))
            let reopened = messages.terminal("reopen"); @Expect(jsonFieldString(reopened, "code"), Some("OK"))
            @Expect(jsonFieldString(reopened, "sessionId") != Some(session), true)
            worker.receive(workerPacket("old-session", "document/flush", fields: identity + ",\"version\":1"))
            @Expect(jsonFieldString(messages.terminal("old-session"), "code"), Some("E_SESSION"))
            worker.receive(workerPacket("shutdown", "shutdown"))
            @Expect(jsonFieldString(messages.terminal("shutdown"), "code"), Some("OK")); @Expect(running.get(), 0)
        } finally { worker.endInput(); running.get(); remove(Path(root), recursive: true) }
    }
    @TestCase
    func queueBoundsDuplicateIdsAndSourceJobsAreNotCoalesced() {
        let queue = WorkerScheduler()
        for (i in 0..16) { queue.admit(WorkerRequest("${i}", "epoch", "document/change", 16, parseJson("{}"))) }
        var limited = false
        try { queue.admit(WorkerRequest("overflow", "epoch", "document/change", 16, parseJson("{}"))) }
        catch (error: IllegalArgumentException) { limited = error.message == "E_BACKPRESSURE" }
        @Expect(limited, true); @Expect(queue.pendingCount, 16); @Expect(queue.pendingBytes, 256)
        var duplicate = false
        try { queue.admit(WorkerRequest("0", "epoch", "document/change", 16, parseJson("{}"))) }
        catch (error: IllegalArgumentException) { duplicate = error.message == "E_DUPLICATE_REQUEST" }
        @Expect(duplicate, true)
        queue.supersede({ request => request.method == "document/flush" })
        for (i in 0..16) { let job = queue.next().getOrThrow(); @Expect(job.request.requestId, "${i}"); @Expect(job.cancelled, false); queue.terminal(job, { => () }) }
        @Expect(queue.pendingCount, 0); @Expect(queue.pendingBytes, 0)
        let bytes = WorkerScheduler()
        bytes.admit(WorkerRequest("a", "epoch", "document/change", 16777216, parseJson("{}")))
        bytes.admit(WorkerRequest("b", "epoch", "document/change", 16777216, parseJson("{}")))
        var byteLimited = false
        try { bytes.admit(WorkerRequest("c", "epoch", "document/change", 1, parseJson("{}"))) }
        catch (error: IllegalArgumentException) { byteLimited = error.message == "E_BACKPRESSURE" }
        @Expect(byteLimited, true); bytes.end(); queue.end()
    }
    @TestCase
    func cancellationAndFinalCommitUseTheSameGate() {
        let queue = WorkerScheduler()
        let job = queue.admit(WorkerRequest("render", "epoch", "document/flush", 1, parseJson("{}")))
        @Expect(queue.cancel("render", { _ => true }), true)
        let denied = WorkerFlag()
        @Expect(queue.commit(job, { => true }, { => denied.value = true }), false); @Expect(denied.value, false)
        queue.terminal(job, { => () })
        let winner = queue.admit(WorkerRequest("winner", "epoch", "document/flush", 1, parseJson("{}")))
        let entered = Barrier(2); let release = Barrier(2); let written = WorkerFlag()
        let committing = spawn { => queue.commit(winner, { => true }, { => entered.wait(timeout: 5 * Duration.second); release.wait(timeout: 5 * Duration.second); written.value = true }) }
        entered.wait(timeout: 5 * Duration.second)
        let cancelling = spawn { => queue.cancel("winner", { _ => true }) }
        release.wait(timeout: 5 * Duration.second)
        @Expect(committing.get(), true); @Expect(cancelling.get(), true); @Expect(written.value, true)
        @Expect(queue.current(winner), false); queue.end()
    }
}
