package markit_cli.worker

import std.collection.{ArrayList, HashMap}
import std.sync.{Mutex, Condition}
import markit_cli.worker.protocol.{WorkerRequest, WorkerProtocolLimits}

internal class WorkerJob {
    public let request: WorkerRequest
    public var cancelled: Bool = false
    public var cancellation: String = "E_CANCELLED"
    public WorkerJob(request: WorkerRequest) { this.request = request }
}

// This lock is also the final commit gate. Reader admission never calls a
// WorkspaceSession: its only concurrent effects are queue/token mutations.
internal class WorkerScheduler {
    public let gate = Mutex()
    private let ready: Condition
    private let queue = ArrayList<WorkerJob>()
    private let pending = HashMap<String, WorkerJob>()
    private var bytes: Int64 = 0
    private var ended: Bool = false
    public WorkerScheduler() { ready = synchronized(gate) { gate.condition() } }
    public prop pendingCount: Int64 { get() { synchronized(gate) { return pending.size } } }
    public prop pendingBytes: Int64 { get() { synchronized(gate) { return bytes } } }
    public func admit(request: WorkerRequest): WorkerJob {
        synchronized(gate) {
            if (ended) { throw IllegalArgumentException("E_CANCELLED") }
            if (pending.contains(request.requestId)) { throw IllegalArgumentException("E_DUPLICATE_REQUEST") }
            if (request.method != "shutdown" && (pending.size >= WorkerProtocolLimits.maxPendingRequests || bytes + request.bodyByteLength > WorkerProtocolLimits.maxPendingBytes)) {
                throw IllegalArgumentException("E_BACKPRESSURE")
            }
            let job = WorkerJob(request)
            pending[request.requestId] = job; bytes += request.bodyByteLength; queue.add(job)
            ready.notifyAll(); return job
        }
    }
    public func hasPending(id: String): Bool { synchronized(gate) { return pending.contains(id) } }
    public func cancel(id: String, matches: (WorkerRequest) -> Bool): Bool {
        synchronized(gate) {
            if (let Some(job) <- pending.get(id)) {
                if (!matches(job.request)) { return false }
                job.cancelled = true; ready.notifyAll(); return true
            }; return false
        }
    }
    public func supersede(matches: (WorkerRequest) -> Bool): Unit {
        synchronized(gate) {
            for ((_, job) in pending) {
                if (matches(job.request)) { job.cancelled = true; job.cancellation = "E_SUPERSEDED" }
            }
        }
    }
    public func current(job: WorkerJob): Bool { synchronized(gate) { return !ended && !job.cancelled } }
    public func commit(job: WorkerJob, canCommit: () -> Bool, writeCommit: () -> Unit): Bool {
        synchronized(gate) {
            if (ended || job.cancelled || !canCommit()) { return false }
            // Cancel admission cannot cross this check/write linearization.
            writeCommit(); return true
        }
    }
    public func terminal(job: WorkerJob, writeResponse: () -> Unit): Unit {
        synchronized(gate) {
            if (!pending.contains(job.request.requestId)) { return }
            try { writeResponse() } finally {
                pending.remove(job.request.requestId); bytes -= job.request.bodyByteLength
            }
        }
    }
    public func next(): ?WorkerJob {
        synchronized(gate) {
            while (queue.isEmpty() && !ended) { ready.wait() }
            return if (queue.isEmpty()) { None } else { Some(queue.remove(at: 0)) }
        }
    }
    public func end(): Unit {
        synchronized(gate) {
            ended = true
            for ((_, job) in pending) { job.cancelled = true }
            ready.notifyAll()
        }
    }
}
