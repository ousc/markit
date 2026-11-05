package markit_cli.worker.protocol

import std.collection.ArrayList

// Private protocol limits, not user configuration. Shared with the admission
// owner so the advertised bounds cannot drift from transport validation.
public class WorkerProtocolLimits {
    public static let maxHeaderBytes: Int64 = 8192
    public static let maxBodyBytes: Int64 = 16777216
    public static let maxPendingRequests: Int64 = 16
    public static let maxPendingBytes: Int64 = 33554432
    public static let targetChunkBytes: Int64 = 65536
}

// This leaf owns bytes only. The connection owner serializes writers;
// receive handles JSON/schema errors without throwing so
// another frame in this same read is not lost.
public class WorkerFrameReader {
    private let header = ArrayList<Byte>()
    private var body = Array<Byte>()
    private var expected: Int64 = -1
    private var used: Int64 = 0

    public func accept(bytes: Array<Byte>, receive: (String) -> Unit): Unit {
        for (byte in bytes) {
            if (expected < 0) {
                if (byte > 127) { throw IllegalArgumentException("E_HEADER_ASCII") }
                header.add(byte)
                if (header.size > WorkerProtocolLimits.maxHeaderBytes) {
                    throw IllegalArgumentException("E_HEADER_LIMIT")
                }
                let count = header.size
                if (count >= 4 && header[count - 4] == 13 && header[count - 3] == 10 &&
                    header[count - 2] == 13 && header[count - 1] == 10) {
                    let text = String.fromUtf8(header.toArray())
                    if (!text.startsWith("Content-Length: ")) { throw IllegalArgumentException("E_HEADER_LENGTH") }
                    let digits = text[16..text.size - 4]
                    if (digits.isEmpty()) { throw IllegalArgumentException("E_HEADER_LENGTH") }
                    var length: Int64 = 0
                    for (digit in digits) {
                        if (digit < b'0' || digit > b'9') { throw IllegalArgumentException("E_HEADER_LENGTH") }
                        // Reject before multiplication; even a very long
                        // decimal header cannot overflow the arithmetic.
                        let next = Int64(digit - b'0')
                        if (length > (WorkerProtocolLimits.maxBodyBytes - next) / 10) {
                            throw IllegalArgumentException("E_BODY_LIMIT")
                        }
                        length = length * 10 + next
                    }
                    if (length == 0) { throw IllegalArgumentException("E_HEADER_LENGTH") }
                    expected = length; used = 0
                    body = Array<Byte>(length, repeat: 0); header.clear()
                }
            } else {
                body[used] = byte; used += 1
                if (used == expected) {
                    let text = try { String.fromUtf8(body) }
                        catch (_: Exception) { throw IllegalArgumentException("E_UTF8") }
                    expected = -1; used = 0; body = Array<Byte>()
                    receive(text)
                }
            }
        }
    }

    public func finish(): Unit {
        if (expected >= 0 || !header.isEmpty()) { throw IllegalArgumentException("E_TRUNCATED_EOF") }
    }
}

private func writeWorkerBytes(bytes: Array<Byte>, write: (Array<Byte>) -> Int64): Unit {
    var offset: Int64 = 0
    while (offset < bytes.size) {
        let remaining = bytes.size - offset
        let count = write(bytes[offset..])
        if (count <= 0 || count > remaining) { throw IllegalArgumentException("E_PIPE_WRITE") }
        offset += count
    }
}

// The caller holds its single writer lock for the whole call. For a commit
// frame that lock also covers the canCommit check and reader cancel admission.
public func writeWorkerFrame(body: String, write: (Array<Byte>) -> Int64): Unit {
    if (body.isEmpty() || body.size > WorkerProtocolLimits.maxBodyBytes) {
        throw IllegalArgumentException("E_BODY_LIMIT")
    }
    let bytes = body.toArray()
    writeWorkerBytes("Content-Length: ${bytes.size}\r\n\r\n".toArray(), write)
    writeWorkerBytes(bytes, write)
}
