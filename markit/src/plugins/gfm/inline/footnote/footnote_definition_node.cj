package markit.plugins.gfm.inline.footnote

import seajson.JsonWriter
import markit.core.nodes.Node
import markit.core.source.SourceSpan

public open class FootnoteDefinitionNode <: Node {
    public let footnoteId: String
    public let content: String
    private let storedRaw: String
    private var projectedFootnoteNumber: Int64
    public prop footnoteNumber: Int64 { get() { return projectedFootnoteNumber } }
    public func applyFootnoteNumber(value: Int64): Unit { projectedFootnoteNumber = value }

    public FootnoteDefinitionNode(
        id: Int64,
        sourceSpan: SourceSpan,
        footnoteId: String,
        content: String,
        footnoteNumber: Int64,
        raw: String
    ) {
        super("FootnoteDefinition", id: id, sourceSpan: sourceSpan, literal: content)
        this.footnoteId = footnoteId
        this.content = content
        this.projectedFootnoteNumber = footnoteNumber
        this.storedRaw = raw
    }

    public override func rawContent(): String { return overriddenRawContent() ?? storedRaw }

    public override prop name: String {
        get() {
            return "FootnoteDefinitionNode"
        }
    }

    public override func toString(): String {
        let sb = StringBuilder()
        sb.append("${name} [footnoteId=${footnoteId}, footnoteNumber=${footnoteNumber}] (${rawContent()})")
        for (child in children) {
            let childStr = child.toString()
            for (line in childStr.split('\n')) {
                sb.append("\n  ")
                sb.append(line)
            }
        }
        return sb.toString()
    }

    protected override func writeJsonFields(w: JsonWriter): JsonWriter {
        w.name("footnoteId").value(footnoteId)
        w.name("content").value(content)
        w.name("footnoteNumber").value(footnoteNumber)
        return w
    }
}
