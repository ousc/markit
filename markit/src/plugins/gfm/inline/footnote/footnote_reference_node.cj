package markit.plugins.gfm.inline.footnote

import seajson.JsonWriter
import markit.core.nodes.Node
import markit.core.source.SourceSpan

public interface FootnoteDefinitionLookup {
    func definitionFor(label: String): ?FootnoteDefinitionNode
}

public class FootnoteReferenceNode <: Node {
    public var definitionLookup: ?FootnoteDefinitionLookup = None
    public func definition(): ?FootnoteDefinitionNode {
        return definitionLookup.flatMap({ lookup => lookup.definitionFor(footnoteId) })
    }
    public let footnoteId: String
    private var projectedFootnoteNumber: Int64
    public prop footnoteNumber: Int64 { get() { return projectedFootnoteNumber } }
    public func applyFootnoteNumber(value: Int64): Unit { projectedFootnoteNumber = value }

    public FootnoteReferenceNode(
        id: Int64,
        sourceSpan: SourceSpan,
        footnoteId: String,
        footnoteNumber: Int64,
        raw: String
    ) {
        super("FootnoteReference", id: id, sourceSpan: sourceSpan, literal: raw)
        this.footnoteId = footnoteId
        this.projectedFootnoteNumber = footnoteNumber
        setRawContent(raw)
    }

    public override prop name: String {
        get() {
            return "FootnoteReferenceNode"
        }
    }

    public override func toString(): String {
        return "${name} [footnoteId=${footnoteId}, footnoteNumber=${footnoteNumber}] (${rawContent()})"
    }

    protected override func writeJsonFields(w: JsonWriter): JsonWriter {
        w.name("footnoteId").value(footnoteId)
        w.name("footnoteNumber").value(footnoteNumber)
        return w
    }
}
