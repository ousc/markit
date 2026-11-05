package markit.plugins.standard.block.list

import markit.core.editing.*
import markit.core.block.BlockEditingFacet
import markit.core.inline.MappedInlineTextView
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*

public class ListEditingData {
    public ListEditingData(public let raw: MappedInlineTextView,
        public let recovery: StandardBlockRecovery, public let provider: ListEditingFacet,
        public let inlineOnly!: Bool = false, public let contentStart!: ?SourceAnchor = None,
        public let contentEnd!: ?SourceAnchor = None, public let content!: ?MappedInlineTextView = None,
        public let looseItems!: Int64 = 0) {}
}
public interface EditingListCarrier {
    mut prop listData: ?ListEditingData
}
public func listShallow(node: Node, content: String, data: ?ListEditingData): Node {
    var result: Node
    if (let value: OrderedListNode <- node) {
        result = OrderedListNode(node.id, node.sourceSpan, value.tight, value.baseIndent, value.startNumber, value.delimiter)
    } else if (let value: UnorderedListNode <- node) {
        result = UnorderedListNode(node.id, node.sourceSpan, value.tight, value.baseIndent)
    } else if (let value: OrderedListItemNode <- node) {
        result = OrderedListItemNode(node.id, node.sourceSpan, content, value.indentLevel, value.number, value.delimiter)
    } else {
        let value = (node as UnorderedListItemNode).getOrThrow()
        result = UnorderedListItemNode(node.id, node.sourceSpan, content, value.indentLevel, value.marker)
    }
    var carrier = (result as EditingListCarrier).getOrThrow()
    carrier.listData = data
    return result
}
public class ListPayload <: MaterializableNodePayload & StandardBlockRecoveryCarrier & StandardMappedRecoveryCarrier & StandardRenderPayload {
    private let base: Node
    public ListPayload(node: Node, public let data: ListEditingData, public let content: ?MappedInlineTextView) {
        base = listShallow(node, "", None); node.copyBaseTo(base); base.literal = ""
    }
    public prop codecId: String { get() { return "standard.list.v1" } }
    public func clonePayload(): SyntaxNodePayload { return this }
    public func references(): Array<Int64> { return [] }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(data.recovery) } }
    public prop mappedRecoveryProvider: BlockEditingFacet { get() { return data.provider } }
    public func originalSpan(): ?SourceSpan { return Some(base.sourceSpan) }
    public func materializeRenderShallow(): Node {
        let node = listShallow(base, "", Some(data)); base.copyBaseTo(node); node.literal = ""; return node
    }
    public func materializeShallow(): Node {
        let node = listShallow(base, text(), None); base.copyBaseTo(node); node.literal = text()
        node.setRawContent(data.raw.sliceBytes(0, data.raw.byteLength)); return node
    }
    public func restore(node: Node, references: Array<Node>): Unit {
        if (!references.isEmpty()) { throw IllegalArgumentException("Unexpected List references") }
        // The persistent paragraph is the real inline owner. The original
        // single-line grammar exports a sole Text directly under its item.
        if (data.inlineOnly && node.children.size == 1) {
            let paragraph = node.children[0]
            if (paragraph.kind == "Paragraph" && paragraph.children.size == 1 && paragraph.children[0] is TextNode) {
                let text = paragraph.children[0]; node.children.clear(); text.parent = Some(node); node.children.add(text)
            }
        }
    }
    private func text(): String { return if (let Some(view) <- content) { view.sliceBytes(0, view.byteLength) } else { "" } }
    public func updated(next: ListEditingData, span: SourceSpan, content: ?MappedInlineTextView,
        tight!: ?Bool = None): ListPayload {
        var node = listShallow(base, "", None)
        if (let Some(value) <- tight) {
            if (let ordered: OrderedListNode <- base) {
                node = OrderedListNode(base.id, span, value, ordered.baseIndent, ordered.startNumber, ordered.delimiter)
            } else if (let unordered: UnorderedListNode <- base) { node = UnorderedListNode(base.id, span, value, unordered.baseIndent) }
        }
        base.copyBaseTo(node); node.sourceSpan = span
        if (let Some(value) <- tight) { node.setBool("tight", value) }
        return ListPayload(node, next, content)
    }
}

public class ListNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.list.v1" } }
    public func accepts(node: Node): Bool {
        return node is OrderedListNode || node is UnorderedListNode || node is OrderedListItemNode || node is UnorderedListItemNode
    }
    public func createShallow(node: Node): Node {
        let data = if (let editing: EditingListCarrier <- node) { editing.listData } else { Option<ListEditingData>.None }
        let content = if (let value: OrderedListItemNode <- node) { value.content }
            else if (let value: UnorderedListItemNode <- node) { value.content } else { "" }
        return listShallow(node, content, data)
    }
    public func capturePayload(node: Node, _: SourceVersionIdentity): ?SyntaxNodePayload {
        if (let editing: EditingListCarrier <- node) {
            if (let Some(data) <- editing.listData) { return Some(ListPayload(node, data, data.content)) }
        }
        return None
    }
}
public func registerListEditingCodecs(codec: NodeCodec): Unit { codec.register(ListNodeCodec()) }
