package markit.plugins.i18n.block

import markit.core.block.BlockEditingFacet
import markit.core.editing.{SourceVersionIdentity, SyntaxNodePayload}
import markit.core.inline.MappedInlineTextView
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.i18n.nodes.{I18nBlockNode, UniversalBlockNode, I18nBlockEditingData}
import markit.plugins.i18n.inline.I18nInlineNodeCodec
import markit.plugins.standard.editing.*

// Kept in the block package to avoid a block -> plugin-root import cycle.
// The immutable I18n projection supplies only source-window ownership here.
public interface I18nConditionalRecoveryLookup {
    prop conditionalWindows: I18nConditionalWindows
}

private func i18nBlockCopy(node: Node, content: String): Node {
    return if (let value: I18nBlockNode <- node) {
        I18nBlockNode(node.id, node.sourceSpan, value.languageId, content)
    } else { UniversalBlockNode(node.id, node.sourceSpan, content) }
}
public func i18nBlockData(node: Node): ?I18nBlockEditingData {
    if (let value: I18nBlockNode <- node) { return value.editingData }
    if (let value: UniversalBlockNode <- node) { return value.editingData }
    return None
}
public func setI18nBlockData(node: Node, data: I18nBlockEditingData): Unit {
    if (let value: I18nBlockNode <- node) { value.editingData = Some(data) }
    else if (let value: UniversalBlockNode <- node) { value.editingData = Some(data) }
    else { throw IllegalArgumentException("Expected actual I18n block node") }
}
public func i18nBlockFallback(node: Node): Array<Node> {
    if (let value: I18nBlockNode <- node) { return value.editingFallbackNodes.clone() }
    if (let value: UniversalBlockNode <- node) { return value.editingFallbackNodes.clone() }
    return []
}
public func setI18nBlockFallback(node: Node, nodes: Array<Node>): Unit {
    if (let value: I18nBlockNode <- node) { value.editingFallbackNodes = nodes.clone() }
    else if (let value: UniversalBlockNode <- node) { value.editingFallbackNodes = nodes.clone() }
    else { throw IllegalArgumentException("Expected actual I18n block node") }
}
public func i18nBlockPrimary(node: Node): Array<Node> {
    if (let value: I18nBlockNode <- node) { return value.editingPrimaryNodes.clone() }
    if (let value: UniversalBlockNode <- node) { return value.editingPrimaryNodes.clone() }
    return []
}
public func setI18nBlockPrimary(node: Node, nodes: Array<Node>): Unit {
    if (let value: I18nBlockNode <- node) { value.editingPrimaryNodes = nodes.clone() }
    else if (let value: UniversalBlockNode <- node) { value.editingPrimaryNodes = nodes.clone() }
    else { throw IllegalArgumentException("Expected actual I18n block node") }
}

public class I18nBlockPayload <: MaterializableNodePayload & StandardBlockRecoveryCarrier & StandardMappedRecoveryCarrier & StandardRenderPayload {
    private let base: Node
    public I18nBlockPayload(node: Node, public let data: I18nBlockEditingData) {
        base = i18nBlockCopy(node, ""); node.copyBaseTo(base); base.literal = ""
    }
    public prop codecId: String { get() { return "i18n.block.view.v1" } }
    public func clonePayload(): SyntaxNodePayload { return this }
    public func references(): Array<Int64> {
        let fallback = data.deepFallbackIds; let primary = data.deepPrimaryIds
        return Array<Int64>(fallback.size + primary.size, { at => if (at < fallback.size) { fallback[at] } else { primary[at - fallback.size] } })
    }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(data.recovery) } }
    public prop mappedRecoveryProvider: BlockEditingFacet { get() { return data.provider } }
    public func originalSpan(): ?SourceSpan { return Some(base.sourceSpan) }
    public func restore(target: Node, references: Array<Node>): Unit {
        let count = data.deepFallbackIds.size
        if (references.size != count + data.deepPrimaryIds.size) { throw IllegalArgumentException("Unexpected I18n block references") }
        setI18nBlockData(target, data)
        setI18nBlockFallback(target, Array<Node>(count, { at => references[at] }))
        setI18nBlockPrimary(target, Array<Node>(references.size - count, { at => references[count + at] }))
    }
    public func materializeShallow(): Node {
        let content = data.body.sliceBytes(0, data.body.byteLength)
        let node = i18nBlockCopy(base, content); base.copyBaseTo(node); node.literal = content
        node.setRawContent(data.raw.sliceBytes(0, data.raw.byteLength)); return node
    }
    public func materializeRenderShallow(): Node {
        let node = i18nBlockCopy(base, ""); base.copyBaseTo(node); node.literal = ""
        setI18nBlockData(node, data); return node
    }
    public func updated(raw: MappedInlineTextView, body: MappedInlineTextView, span: SourceSpan): I18nBlockPayload {
        let node = i18nBlockCopy(base, ""); base.copyBaseTo(node); node.sourceSpan = span
        return I18nBlockPayload(node, I18nBlockEditingData(raw, body, data.recovery, data.provider,
            deepFallbackIds: data.deepFallbackIds, deepFallbackEnd: data.deepFallbackEnd,
            deepPrimaryIds: data.deepPrimaryIds, deepPrefixStart: data.deepPrefixStart, deepPrefixEnd: data.deepPrefixEnd))
    }
}

public class I18nBlockNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "i18n.block" } }
    public func accepts(node: Node): Bool { return node is I18nBlockNode || node is UniversalBlockNode }
    public func createShallow(node: Node): Node {
        if (let Some(data) <- i18nBlockData(node)) {
            let copy = i18nBlockCopy(node, ""); setI18nBlockData(copy, data); return copy
        }
        let content = if (let value: I18nBlockNode <- node) { value.content }
            else { (node as UniversalBlockNode).getOrThrow().content }
        return i18nBlockCopy(node, content)
    }
    public func capturePayload(node: Node, _: SourceVersionIdentity): ?SyntaxNodePayload {
        if (let Some(data) <- i18nBlockData(node)) { return Some(I18nBlockPayload(node, data)) }
        return None
    }
    public func additionalReferences(node: Node): Array<Node> {
        let fallback = i18nBlockFallback(node); let primary = i18nBlockPrimary(node)
        return Array<Node>(fallback.size + primary.size, { at => if (at < fallback.size) { fallback[at] } else { primary[at - fallback.size] } })
    }
    public func restoreReferences(target: Node, references: Array<Node>): Unit {
        let count = i18nBlockData(target).map({ data => data.deepFallbackIds.size }) ?? references.size
        if (count > references.size) { throw IllegalArgumentException("Unexpected I18n block references") }
        setI18nBlockFallback(target, Array<Node>(count, { at => references[at] }))
        setI18nBlockPrimary(target, Array<Node>(references.size - count, { at => references[count + at] }))
    }
}
public func registerI18nEditingCodecs(codec: NodeCodec): Unit {
    codec.register(I18nBlockNodeCodec()); codec.register(I18nInlineNodeCodec())
}
