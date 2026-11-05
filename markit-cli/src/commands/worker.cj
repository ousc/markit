package markit_cli.commands

import commandline.interfaces.{Command, CLI}
import commandline.macros.{Cmd, Opt}
import std.convert.Parsable
import std.env.getStdErr
import markit_kit.utils.KitHooks
import markit_cli.worker.{WorkerKitHookSink, runWorkerClient}

@Cmd[command: ["worker"], description: "Connect the persistent document preview worker to its editor"]
public class WorkerCommand {
    @Opt[["--client"], help: "Loopback TCP port opened by the editor", required: true]
    public var client: ?String = None
    public func execute(): Int {
        KitHooks.install(WorkerKitHookSink())
        try {
            let port = UInt16.parse(client ?? "")
            if (port == 0) { throw IllegalArgumentException("worker client port must be between 1 and 65535") }
            return runWorkerClient(RuntimePaths.assetsRoot(), port)
        } catch (error: Exception) {
            getStdErr().writeln(error.message)
            getStdErr().flush()
            return 2
        }
    }
}
