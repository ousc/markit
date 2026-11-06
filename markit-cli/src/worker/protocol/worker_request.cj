package markit_cli.worker.protocol

import std.collection.HashSet
import seajson.*

public class WorkerRequest {
    public let requestId: String
    public let workerEpoch: String
    public let method: String
    public let bodyByteLength: Int64
    // Internal alias of the complete flat request. There is no wire params
    // envelope and this value must not be mutated by the dispatch owner.
    public let params: JsonValue
    public WorkerRequest(requestId: String, workerEpoch: String, method: String,
        bodyByteLength: Int64, params: JsonValue) {
        this.requestId = requestId; this.workerEpoch = workerEpoch; this.method = method
        this.bodyByteLength = bodyByteLength; this.params = params
    }
}

public func workerString(value: JsonValue, key: String): String {
    return jsonFieldString(value, key) ?? throw IllegalArgumentException("E_REQUEST:${key}")
}

public func workerInt(value: JsonValue, key: String): Int64 {
    let number = match (jsonField(value, key)) {
        case Some(JsonIntVal(integer)) => integer
        case _ => throw IllegalArgumentException("E_REQUEST:${key}")
    }
    // All clients can represent every accepted source position/version exactly.
    // Per-method validation supplies nonnegative and explicit -1 rules.
    if (number < -9007199254740991 || number > 9007199254740991) {
        throw IllegalArgumentException("E_REQUEST:${key}")
    }
    return number
}

private func validateWorkerFields(value: JsonValue): Unit {
    match (value) {
        case JsonObjVal(fields) =>
            let names = HashSet<String>()
            for ((name, child) in fields) {
                if (!names.add(name)) { throw IllegalArgumentException("E_REQUEST:duplicate") }
                validateWorkerFields(child)
            }
        case JsonArrVal(items) => for (child in items) { validateWorkerFields(child) }
        case _ => ()
    }
}

public func parseWorkerRequest(body: String): WorkerRequest {
    if (body.isEmpty() || body.size > WorkerProtocolLimits.maxBodyBytes) {
        throw IllegalArgumentException("E_REQUEST:body")
    }
    let value = try { parseJson(body) }
        catch (_: Exception) { throw IllegalArgumentException("E_REQUEST:json") }
    match (value) {
        case JsonObjVal(_) => ()
        case _ => throw IllegalArgumentException("E_REQUEST:object")
    }
    validateWorkerFields(value)
    if (workerInt(value, "protocolVersion") != 1) { throw IllegalArgumentException("E_REQUEST:protocolVersion") }
    let requestId = workerString(value, "requestId")
    let epoch = workerString(value, "workerEpoch")
    let method = workerString(value, "method")
    if (requestId.isEmpty() || method.isEmpty() || (epoch.isEmpty() && method != "initialize")) {
        throw IllegalArgumentException("E_REQUEST:identity")
    }
    return WorkerRequest(requestId, epoch, method, body.size, value)
}
