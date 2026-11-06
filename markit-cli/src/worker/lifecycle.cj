package markit_cli.worker

import std.env.{getProcessId, getStdErr, getVariable}
import std.net.TcpSocket
import std.time.DateTime
import std.sync.{AtomicBool, AtomicInt64}
import markit_cli.worker.protocol.{WorkerFrameReader, writeWorkerFrame}

private func workerConnectionToken(): String {
    let token = getVariable("MARKIT_WORKER_TOKEN") ?? ""
    if (token.size != 64) { throw IllegalArgumentException("E_WORKER_TOKEN") }
    for (byte in token.toArray()) {
        if (!((byte >= b'0' && byte <= b'9') || (byte >= b'a' && byte <= b'f'))) {
            throw IllegalArgumentException("E_WORKER_TOKEN")
        }
    }
    return token
}

public func runWorkerClient(assets: String, port: UInt16): Int64 {
    let failed = AtomicInt64(0)
    let closing = AtomicBool(false)
    try {
        let token = workerConnectionToken()
        var result: Int64 = 2
        try (socket = TcpSocket("127.0.0.1", port)) {
            socket.connect(timeout: 5 * Duration.second)
            let writeBytes = { bytes: Array<Byte> => socket.write(bytes); bytes.size }
            writeWorkerFrame("{\"protocolVersion\":1,\"type\":\"worker-connect\",\"token\":\"${token}\"}", writeBytes)
            let epoch = "${getProcessId()}:${DateTime.now()}"
            let dispatcher = WorkerDispatcher(epoch, assets, { body => writeWorkerFrame(body, writeBytes) })
            let reading = spawn { =>
                try {
                    let reader = WorkerFrameReader()
                    let buffer = Array<Byte>(8192, repeat: 0)
                    while (!closing.load()) {
                        let count = socket.read(buffer)
                        if (closing.load()) { break }
                        if (count == 0) { reader.finish(); break }
                        reader.accept(buffer[..count], { body => dispatcher.receive(body) })
                    }
                } catch (error: Exception) {
                    if (!closing.load()) {
                        failed.store(2)
                        getStdErr().writeln(error.message)
                        getStdErr().flush()
                    }
                } finally { dispatcher.endInput() }
            }
            try { result = dispatcher.run() }
            finally {
                closing.store(true)
                socket.close()
                reading.get(2 * Duration.second)
            }
        }
        return if (result != 0) { result } else { failed.load() }
    } catch (error: Exception) {
        getStdErr().writeln(error.message)
        getStdErr().flush()
        return 2
    }
}
