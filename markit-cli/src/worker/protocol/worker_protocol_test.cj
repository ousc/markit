package markit_cli.worker.protocol

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import seajson.*

private class WorkerTestSink {
    public let bytes = ArrayList<Byte>()
    private let limit: Int64
    public WorkerTestSink(limit!: Int64 = 2147483647) { this.limit = limit }
    public func write(input: Array<Byte>): Int64 {
        let count = if (input.size < limit) { input.size } else { limit }
        for (at in 0..count) { bytes.add(input[at]) }
        return count
    }
}
private func workerTestFrame(body: String): Array<Byte> {
    let sink = WorkerTestSink()
    writeWorkerFrame(body, { bytes => sink.write(bytes) })
    return sink.bytes.toArray()
}
private func workerTestJoined(first: Array<Byte>, second: Array<Byte>): Array<Byte> {
    return Array<Byte>(first.size + second.size, { at =>
        if (at < first.size) { first[at] } else { second[at - first.size] }
    })
}
private func workerTestError(action: () -> Unit): String {
    try { action(); return "" } catch (error: Exception) { return error.message }
}
private func workerTestRequest(extra!: String = ""): String {
    return "{\"protocolVersion\":1,\"requestId\":\"中文😀\",\"workerEpoch\":\"epoch\",\"method\":\"document/change\"" + extra + "}"
}

@Test
@Tag[WorkerProtocol, CLIWorker]
class WorkerProtocolTests {
    @TestCase
    func allFrameSplitPointsAndBytewiseUnicodeKeepStickyFrames() {
        let text = workerTestRequest(extra: ",\"uri\":\"file:///中😀.md\"")
        let first = workerTestFrame(text); let second = workerTestFrame("{}")
        let both = workerTestJoined(first, second)
        for (split in 0..=first.size) {
            let reader = WorkerFrameReader(); let received = ArrayList<String>()
            reader.accept(both[..split], { value => received.add(value) })
            reader.accept(both[split..], { value => received.add(value) }); reader.finish()
            @Expect(received.size, 2); @Expect(received[0], text); @Expect(received[1], "{}")
        }
        let byteReader = WorkerFrameReader(); let received = ArrayList<String>()
        for (byte in both) { byteReader.accept([byte], { value => received.add(value) }) }
        byteReader.finish()
        @Expect(received.size, 2); @Expect(received[0], text); @Expect(received[1], "{}")
        @Expect(String.fromUtf8(first[..first.size - text.size]), "Content-Length: ${text.size}\r\n\r\n")
    }

    @TestCase
    func sixteenMiBTransportAcceptsOneMiBSourceWithJsonOverhead() {
        let source = String.fromUtf8(Array<Byte>(1048576, repeat: b'x')) + "中😀"
        let body = workerTestRequest(extra: ",\"text\":" + jsonStringLiteral(source))
        @Expect(body.size > 1048576, true)
        let reader = WorkerFrameReader(); let received = ArrayList<String>()
        let frame = workerTestFrame(body)
        reader.accept(frame, { value => received.add(value) }); reader.finish()
        @Expect(received.size, 1); @Expect(received[0] == body, true)
        let request = parseWorkerRequest(received[0])
        @Expect(request.bodyByteLength, body.size)
        @Expect(workerString(request.params, "text") == source, true)
        @Expect(WorkerProtocolLimits.maxBodyBytes, 16777216)
        @Expect(WorkerProtocolLimits.maxPendingBytes, 33554432)
    }

    @TestCase
    func invalidHeaderLengthsLimitsAndTruncatedEofAreFatal() {
        let invalid = ["Content-Length: -1\r\n\r\n", "Content-Length: \r\n\r\n",
            "Content-Length: 0\r\n\r\n", "Content-Length: 2x\r\n\r\n",
            "Content-Length: 2\r\nContent-Length: 2\r\n\r\n",
            "Other: 2\r\n\r\n"]
        for (header in invalid) {
            @Expect(workerTestError({ => WorkerFrameReader().accept(header.toArray(), { _ => () }) }), "E_HEADER_LENGTH")
        }
        for (header in ["Content-Length: 16777217\r\n\r\n", "Content-Length: 999999999999999999999999\r\n\r\n"]) {
            @Expect(workerTestError({ => WorkerFrameReader().accept(header.toArray(), { _ => () }) }), "E_BODY_LIMIT")
        }
        @Expect(workerTestError({ => WorkerFrameReader().accept(Array<Byte>(8193, repeat: b'x'), { _ => () }) }), "E_HEADER_LIMIT")
        @Expect(workerTestError({ => WorkerFrameReader().accept([UInt8(255)], { _ => () }) }), "E_HEADER_ASCII")
        for (partial in ["Content-Len", "Content-Length: 4\r\n\r\n{}"]) {
            let reader = WorkerFrameReader(); reader.accept(partial.toArray(), { _ => () })
            @Expect(workerTestError({ => reader.finish() }), "E_TRUNCATED_EOF")
        }
        WorkerFrameReader().finish()
        let zeros = String.fromUtf8(Array<Byte>(8171, repeat: b'0'))
        let accepted = WorkerFrameReader(); let values = ArrayList<String>()
        accepted.accept(("Content-Length: " + zeros + "2\r\n\r\n{}").toArray(), { value => values.add(value) })
        accepted.finish(); @Expect(values.size, 1); @Expect(values[0], "{}")
    }

    @TestCase
    func invalidUtf8IsRejectedOnlyAfterTheCompleteBody() {
        let reader = WorkerFrameReader(); let received = ArrayList<String>()
        reader.accept("Content-Length: 2\r\n\r\n".toArray(), { value => received.add(value) })
        reader.accept([UInt8(195)], { value => received.add(value) })
        @Expect(received.size, 0)
        @Expect(workerTestError({ => reader.accept([b'('], { value => received.add(value) }) }), "E_UTF8")
        @Expect(received.size, 0)
    }

    @TestCase
    func flatRequestTypesDuplicateFieldsAndSafeIntegersAreValidated() {
        let body = workerTestRequest(extra: ",\"baseVersion\":9,\"future\":{\"value\":true}")
        let request = parseWorkerRequest(body)
        @Expect(request.requestId, "中文😀"); @Expect(request.workerEpoch, "epoch")
        @Expect(request.method, "document/change"); @Expect(request.bodyByteLength, body.size)
        @Expect(workerInt(request.params, "baseVersion"), 9)
        @Expect(workerString(request.params, "method"), "document/change")
        let bootstrap = parseWorkerRequest("{\"protocolVersion\":1,\"requestId\":\"i\",\"workerEpoch\":\"\",\"method\":\"initialize\"}")
        @Expect(bootstrap.workerEpoch, "")
        for (extra in [",\"requestId\":\"duplicate\"", ",\"future\":[{\"n\":1,\"n\":2}]"]) {
            @Expect(workerTestError({ => parseWorkerRequest(workerTestRequest(extra: extra)) }), "E_REQUEST:duplicate")
        }
        for (bad in ["[]", "{", "{\"protocolVersion\":1}",
            "{\"protocolVersion\":1.0,\"requestId\":\"a\",\"workerEpoch\":\"e\",\"method\":\"initialize\"}",
            "{\"protocolVersion\":2,\"requestId\":\"a\",\"workerEpoch\":\"e\",\"method\":\"initialize\"}",
            "{\"protocolVersion\":1,\"requestId\":\"\",\"workerEpoch\":\"e\",\"method\":\"initialize\"}",
            "{\"protocolVersion\":1,\"requestId\":\"a\",\"workerEpoch\":\"\",\"method\":\"document/flush\"}"]) {
            @Expect(workerTestError({ => parseWorkerRequest(bad) }).startsWith("E_REQUEST:"), true)
        }
        for (integer in ["9007199254740992", "-9007199254740992", "1.5", "true", "\"1\""]) {
            let value = parseJson("{\"v\":" + integer + "}")
            @Expect(workerTestError({ => workerInt(value, "v") }), "E_REQUEST:v")
        }
        @Expect(workerInt(parseJson("{\"v\":9007199254740991}"), "v"), 9007199254740991)
    }

    @TestCase
    func schemaErrorDoesNotLoseTheNextStickyFrameAndPartialWritesFinish() {
        let body = workerTestRequest()
        let input = workerTestJoined(workerTestFrame("{"), workerTestFrame(body))
        let requests = ArrayList<WorkerRequest>(); let errors = ArrayList<String>()
        let reader = WorkerFrameReader()
        reader.accept(input, { value =>
            try { requests.add(parseWorkerRequest(value)) }
            catch (error: Exception) { errors.add(error.message) }
        }); reader.finish()
        @Expect(errors.size, 1); @Expect(errors[0], "E_REQUEST:json")
        @Expect(requests.size, 1); @Expect(requests[0].requestId, "中文😀")
        let sink = WorkerTestSink(limit: 3)
        writeWorkerFrame(body, { bytes => sink.write(bytes) })
        let written = ArrayList<String>(); let verify = WorkerFrameReader()
        verify.accept(sink.bytes.toArray(), { value => written.add(value) }); verify.finish()
        @Expect(written.size, 1); @Expect(written[0], body)
        @Expect(workerTestError({ => writeWorkerFrame(body, { _ => 0 }) }), "E_PIPE_WRITE")
        @Expect(workerTestError({ => writeWorkerFrame(body, { bytes => bytes.size + 1 }) }), "E_PIPE_WRITE")
        @Expect(workerTestError({ => writeWorkerFrame("", { bytes => bytes.size }) }), "E_BODY_LIMIT")
    }
}
