package markit_cli.worker

import std.env.getStdErr
import markit_kit.utils.{KitHookSink, KitLogLevel, KitProgressEvent}

public class WorkerKitHookSink <: KitHookSink {
    public func log(_level: KitLogLevel, message: String): Unit { getStdErr().writeln(message); getStdErr().flush() }
    public func write(message: String): Unit { getStdErr().write(message); getStdErr().flush() }
    public func newLine(): Unit { getStdErr().writeln(""); getStdErr().flush() }
    public func color(message: String, _style: String): String { return message }
    public func progress(_event: KitProgressEvent): Unit {}
    public func hasActiveTransientLine(): Bool { return false }
    public func dismissTransientLine(): Unit {}
}
