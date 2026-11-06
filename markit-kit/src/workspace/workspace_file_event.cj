package markit_kit.workspace

// This version belongs to the filesystem notification stream, not to the
// independently acknowledged sourceVersion of an open editor document.
public class WorkspaceFileEvent {
    public let uri: String
    public let version: Int64
    public let kind: String
    public let oldUri: ?String
    public let text: ?String
    public WorkspaceFileEvent(uri: String, version: Int64, kind!: String = "changed",
        oldUri!: ?String = None, text!: ?String = None) {
        if (version < 0) { throw IllegalArgumentException("File event version must be nonnegative") }
        if (kind != "changed" && kind != "created" && kind != "deleted" && kind != "renamed") {
            throw IllegalArgumentException("Unknown workspace file event kind")
        }
        if (kind == "renamed" && oldUri.isNone()) { throw IllegalArgumentException("Rename requires its old URI") }
        this.uri = uri; this.version = version; this.kind = kind; this.oldUri = oldUri; this.text = text
    }
}
