package markit.plugins.gfm.block.task_list

import seajson.JsonWriter
import markit.core.nodes.Node
import markit.core.source.SourceSpan

public class TaskListNode <: Node {
    public let tight: Bool
    public let baseIndent: Int64

    public TaskListNode(
        id: Int64,
        sourceSpan: SourceSpan,
        tight: Bool,
        baseIndent: Int64,
        public let editingData!: ?TaskListEditingData = None
    ) {
        super("TaskList", id: id, sourceSpan: sourceSpan)
        this.tight = tight
        this.baseIndent = baseIndent
        setBool("tight", tight)
        setInt("baseIndent", baseIndent)
    }

    public override prop name: String {
        get() {
            return "TaskListNode"
        }
    }

    public override func rawContent(): String {
        if (let Some(data) <- editingData) { return data.raw.sliceBytes(0, data.raw.byteLength) }
        return super.rawContent()
    }

    public override func toString(): String {
        let sb = StringBuilder()
        sb.append("${name} [tight=${tight}, baseIndent=${baseIndent}] (${rawContent()})\n")
        for (child in children) {
            sb.append("  ")
            sb.append(child.toString().replace("\n", "\n  "))
        }
        return sb.toString()
    }

    protected override func writeJsonFields(w: JsonWriter): JsonWriter {
        w.name("tight").value(tight)
        w.name("baseIndent").value(baseIndent)
        return w
    }
}
