package markit.plugins.gfm.inline.footnote

import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.{StandardBlockRecovery, StandardBlockRecoveryCarrier}

public class EditingFootnoteDefinitionNode <: FootnoteDefinitionNode & StandardBlockRecoveryCarrier {
    public EditingFootnoteDefinitionNode(id: Int64, span: SourceSpan, label: String, content: String, number: Int64, raw: String,
        private let recovery: StandardBlockRecovery) { super(id, span, label, content, number, raw) }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(recovery) } }
}
private class FootnoteReferenceCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.footnote-reference" } }
    public func accepts(node: Node): Bool { return node is FootnoteReferenceNode }
    public func createShallow(node: Node): Node {
        let value = (node as FootnoteReferenceNode).getOrThrow()
        let result = FootnoteReferenceNode(node.id, node.sourceSpan, value.footnoteId, value.footnoteNumber, node.rawContent())
        result.definitionLookup = value.definitionLookup
        return result
    }
}
private class FootnoteDefinitionCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.footnote-definition" } }
    public func accepts(node: Node): Bool { return node is FootnoteDefinitionNode }
    public func createShallow(node: Node): Node {
        let value = (node as FootnoteDefinitionNode).getOrThrow()
        if (let editing: EditingFootnoteDefinitionNode <- value) {
            return EditingFootnoteDefinitionNode(node.id, node.sourceSpan, value.footnoteId, value.content, value.footnoteNumber,
                node.rawContent(), editing.blockRecovery.getOrThrow())
        }
        return FootnoteDefinitionNode(node.id, node.sourceSpan, value.footnoteId, value.content, value.footnoteNumber, node.rawContent())
    }
}
public func registerFootnoteEditingCodecs(codec: NodeCodec): Unit {
    if (!codec.supports(FootnoteReferenceNode(0, SourceSpan.empty(), "", 0, ""))) { codec.register(FootnoteReferenceCodec()) }
    if (!codec.supports(FootnoteDefinitionNode(0, SourceSpan.empty(), "", "", 0, ""))) { codec.register(FootnoteDefinitionCodec()) }
}
