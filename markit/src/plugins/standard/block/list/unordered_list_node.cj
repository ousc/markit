package markit.plugins.standard.block.list

import seajson.JsonWriter
import markit.core.nodes.Node
import markit.core.source.SourceSpan

public class UnorderedListNode <: Node & EditingListCarrier {
    private var savedListData: ?ListEditingData = None
    public mut prop listData: ?ListEditingData {
        get() { return savedListData }
        set(value) { savedListData = value }
    }
    public override func rawContent(): String {
        if (let Some(data) <- listData) { return data.raw.sliceBytes(0, data.raw.byteLength) }
        return super.rawContent()
    }
    public let tight: Bool
    public let baseIndent: Int64

    public UnorderedListNode(
        id: Int64,
        sourceSpan: SourceSpan,
        tight: Bool,
        baseIndent: Int64
    ) {
        super("List", id: id, sourceSpan: sourceSpan)
        this.tight = tight
        this.baseIndent = baseIndent
        setBool("ordered", false)
        setBool("tight", tight)
        setInt("baseIndent", baseIndent)
    }

    public override prop name: String {
        get() {
            return "UnorderedListNode"
        }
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
