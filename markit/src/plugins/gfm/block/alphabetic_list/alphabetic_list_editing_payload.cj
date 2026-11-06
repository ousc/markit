package markit.plugins.gfm.block.alphabetic_list

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*
import markit.utils.TextRenderUtils

public class AlphabeticListEditingData {
    public AlphabeticListEditingData(public let raw: MappedInlineTextView,
        public let recovery: StandardBlockRecovery, public let provider: AlphabeticListEditingFacet,
        public let content!: ?MappedInlineTextView = None, public let contentStart!: ?SourceAnchor = None,
        public let inlineOnly!: Bool = false, public let looseItems!: Int64 = 0) {}
}
private func alphabeticListShell(node: Node, content: String, data: ?AlphabeticListEditingData): Node {
    if (let list: AlphabeticListNode <- node) {
        return AlphabeticListNode(list.id, list.sourceSpan, list.tight, list.baseIndent, list.startLetter, list.isUpperCase, list.delimiter, editingData: data)
    }
    let item = (node as AlphabeticListItemNode).getOrThrow()
    return AlphabeticListItemNode(item.id, item.sourceSpan, content, item.indentLevel, item.letter, item.delimiter,
        editingData: data)
}
public class AlphabeticListPayload <: MaterializableNodePayload & StandardBlockRecoveryCarrier & StandardMappedRecoveryCarrier & StandardRenderPayload {
    private let base: Node
    public AlphabeticListPayload(node: Node, public let data: AlphabeticListEditingData) {
        base = alphabeticListShell(node, "", None); node.copyBaseTo(base); base.literal = ""
    }
    public prop codecId: String { get() { return "gfm.alphabetic-list.v1" } }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(data.recovery) } }
    public prop mappedRecoveryProvider: BlockEditingFacet { get() { return data.provider } }
    public func clonePayload(): SyntaxNodePayload { return this }
    public func originalSpan(): ?SourceSpan { return Some(base.sourceSpan) }
    public func references(): Array<Int64> { return [] }
    public func materializeRenderShallow(): Node {
        let node = alphabeticListShell(base, "", Some(data)); base.copyBaseTo(node); node.literal = ""; return node
    }
    public func materializeShallow(): Node {
        let text = data.content.map({ view => view.sliceBytes(0, view.byteLength) }) ?? ""
        let node = alphabeticListShell(base, text, None); base.copyBaseTo(node); node.literal = text
        node.setRawContent(data.raw.sliceBytes(0, data.raw.byteLength)); return node
    }
    public func restore(node: Node, refs: Array<Node>): Unit {
        if (!refs.isEmpty()) { throw IllegalArgumentException("Unexpected AlphabeticList references") }
        // The actual legacy one-line builder attaches all inline nodes directly.
        // The persistent Paragraph remains intact; only the detached export unwraps.
        if (data.inlineOnly && node.children.size == 1 && node.children[0].kind == "Paragraph") {
            let paragraph = node.children[0]; let children = paragraph.children.toArray()
            node.children.clear()
            for (child in children) { child.parent = Some(node); node.children.add(child) }
        }
    }
    public func updated(data: AlphabeticListEditingData, span: SourceSpan, tight!: ?Bool = None): AlphabeticListPayload {
        var node = alphabeticListShell(base, "", None)
        if (let Some(value) <- tight) {
            let list = (base as AlphabeticListNode).getOrThrow()
            node = AlphabeticListNode(list.id, span, value, list.baseIndent, list.startLetter, list.isUpperCase, list.delimiter)
        }
        base.copyBaseTo(node); node.sourceSpan = span
        if (let Some(value) <- tight) { node.setBool("tight", value) }
        return AlphabeticListPayload(node, data)
    }
}
public class AlphabeticListEditingCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.alphabetic-list.v1" } }
    public func accepts(node: Node): Bool { return node is AlphabeticListNode || node is AlphabeticListItemNode }
    public func capturePayload(node: Node, _: SourceVersionIdentity): ?SyntaxNodePayload {
        let data = if (let list: AlphabeticListNode <- node) { list.editingData }
            else { (node as AlphabeticListItemNode).getOrThrow().editingData }
        return data.map({ value => (AlphabeticListPayload(node, value) as SyntaxNodePayload).getOrThrow() })
    }
    public func createShallow(node: Node): Node { return alphabeticListShell(node, node.literal, None) }
}
public func registerAlphabeticListEditingCodecs(codec: NodeCodec): Unit { codec.register(AlphabeticListEditingCodec()) }

// Canonical marker/newline spelling has a monotone physical relation, but does
// not claim that synthetic interior bytes spell physical source characters.
private class AlphabeticListRawToken <: InlineTextView {
    public AlphabeticListRawToken(private let identity: SourceVersionIdentity, private let text: String,
        private let first: Int64, private let last: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "alphabetic-list.token:${first}:${last}" } }
    public prop byteLength: Int64 { get() { return text.size } }
    public func readByte(at: Int64): Byte { return text[at] }
    public func sliceBytes(a: Int64, b: Int64): String { return text[a..b] }
    public func runeOffsetAtByte(at: Int64): Int64 {
        var count: Int64 = 0; for (_ in text[..at].runes()) { count += 1 }; return count
    }
    public func mapByte(at: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (at < 0 || at > byteLength) { return None }
        // Canonical marker spacing has only proved physical endpoints. Its
        // generated interior is not a caret/source-spelling correspondence.
        if (at != 0 && at != byteLength) { return None }
        return Some(SourceAnchor(identity, if (at == 0) { first } else { last }, affinity: affinity))
    }
}
public func alphabeticListRawView(context: BlockEditingContext, item: AlphabeticListItemData, last: Bool, id: Int64): MappedInlineTextView {
    let parts = ArrayList<InlineTextView>()
    let prefix = TextRenderUtils.indentSpaces(item.indent) + String.fromUtf8([item.letter, item.delimiter]) + " "
    let rawStart = item.firstLineSpan.endByte - item.leadingContent.size
    parts.add(AlphabeticListRawToken(context.source.identity, prefix, item.firstLineSpan.startByte, rawStart))
    parts.add(RopeInlineTextView(context.source, rawStart, item.firstLineSpan.endByte))
    var end = item.firstLineSpan.endByte
    for (line in item.continuationLines) {
        parts.add(AlphabeticListRawToken(context.source.identity, "\n", end, line.span.startByte))
        parts.add(RopeInlineTextView(context.source, line.span.endByte - line.text.size, line.span.endByte))
        end = line.span.endByte
    }
    if (!last || item.endsWithTerminator()) {
        let line = context.source.coordinateAtByte(end).getOrThrow().line
        parts.add(AlphabeticListRawToken(context.source.identity, "\n", end, context.source.byteAtLineColumn(line + 1, 0) ?? end))
    }
    return MappedInlineTextView(parts.toArray(), context.source.identity, "alphabetic-list.item:${id}")
}
