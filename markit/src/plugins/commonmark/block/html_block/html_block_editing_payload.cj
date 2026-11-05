package markit.plugins.commonmark.block.html_block

import std.collection.ArrayList
import markit.core.block.{BlockEditingContext, BlockEditingFacet}
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.{SourceSpan, SourceLine}
import markit.plugins.standard.editing.*

// The angle count selects the real per-line nesting proof only when needed.
// Immutable anchors and counts remain shared by ordinary text-only changes.
public class HTMLBodyLines {
    private let lines: Array<(SourceAnchor, SourceAnchor, Int64)>
    public HTMLBodyLines(source: SourceVersionIdentity, input: ArrayList<SourceLine>) {
        let output = ArrayList<(SourceAnchor, SourceAnchor, Int64)>()
        for (i in 1..input.size - 1) {
            let line = input[i]
            var angles: Int64 = 0
            for (byte in line.text) { if (byte == b'<') { angles += 1 } }
            output.add((SourceAnchor(source, line.span.startByte, affinity: AnchorAffinity.Before),
                SourceAnchor(source, line.span.endByte, affinity: AnchorAffinity.After), angles))
        }
        lines = output.toArray()
    }
    private init(lines: Array<(SourceAnchor, SourceAnchor, Int64)>) { this.lines = lines }
    private func lineIndex(context: BlockEditingContext, start: Int64, end: Int64): Int64 {
        var low: Int64 = 0; var high = lines.size
        while (low < high) {
            let mid = low + (high - low) / 2
            if (context.resolve(lines[mid][1]).getOrThrow() < start) { low = mid + 1 } else { high = mid }
        }
        return if (low < lines.size && context.resolve(lines[low][0]).getOrThrow() <= start &&
            context.resolve(lines[low][1]).getOrThrow() >= end) { low } else { -1 }
    }
    public func covering(context: BlockEditingContext, start: Int64, end: Int64): ?(SourceAnchor, SourceAnchor, Int64) {
        let index = lineIndex(context, start, end)
        return if (index >= 0) { Some(lines[index]) } else { None }
    }
    public func changed(context: BlockEditingContext, start: Int64, end: Int64, angleDelta: Int64): HTMLBodyLines {
        if (angleDelta == 0) { return this }
        let index = lineIndex(context, start, end)
        if (index < 0) { throw IllegalArgumentException("HTML body line update is outside its proven row") }
        let next = lines.clone(); let prior = next[index]
        next[index] = (prior[0], prior[1], prior[2] + angleDelta)
        return HTMLBodyLines(next)
    }
}
public class HTMLBlockEditingData {
    public HTMLBlockEditingData(public let raw: MappedInlineTextView, public let recovery: StandardBlockRecovery,
        public let endMarker: String, public let bodyLines: HTMLBodyLines, public let provider: HTMLBlockEditingFacet) {}
}
public func htmlBlockCopy(node: HTMLBlockNode, raw: String): HTMLBlockNode {
    return HTMLBlockNode(node.id, node.sourceSpan, raw, node.blockType, tagName: node.tagName,
        isSelfClosing: node.isSelfClosing, isContentProtected: node.isContentProtected, attributes: node.attributes.clone())
}
public class HTMLBlockPayload <: MaterializableNodePayload & StandardBlockRecoveryCarrier & StandardMappedRecoveryCarrier & StandardRenderPayload {
    private let base: HTMLBlockNode
    public HTMLBlockPayload(node: HTMLBlockNode, public let data: HTMLBlockEditingData) {
        base = htmlBlockCopy(node, ""); node.copyBaseTo(base); base.literal = ""
    }
    public prop codecId: String { get() { return "commonmark.htmlblock.v1" } }
    public func clonePayload(): SyntaxNodePayload { return this }
    public func references(): Array<Int64> { return [] }
    public func restore(_: Node, references: Array<Node>): Unit {
        if (!references.isEmpty()) { throw IllegalArgumentException("Unexpected HTMLBlock references") }
    }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(data.recovery) } }
    public prop mappedRecoveryProvider: BlockEditingFacet { get() { return data.provider } }
    public func originalSpan(): ?SourceSpan { return Some(base.sourceSpan) }
    public func materializeShallow(): Node {
        let raw = data.raw.sliceBytes(0, data.raw.byteLength)
        let node = htmlBlockCopy(base, raw); base.copyBaseTo(node); node.literal = raw; node.setRawContent(raw); return node
    }
    public func materializeRenderShallow(): Node {
        let node = htmlBlockCopy(base, ""); base.copyBaseTo(node); node.literal = ""; node.editingData = Some(data); return node
    }
    public func updated(raw: MappedInlineTextView, span: SourceSpan, bodyLines!: ?HTMLBodyLines = None): HTMLBlockPayload {
        let node = htmlBlockCopy(base, ""); base.copyBaseTo(node); node.sourceSpan = span
        return HTMLBlockPayload(node, HTMLBlockEditingData(raw, data.recovery, data.endMarker, bodyLines ?? data.bodyLines, data.provider))
    }
}
public class HTMLBlockNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "commonmark.htmlblock.v1" } }
    public func accepts(node: Node): Bool { return node is HTMLBlockNode }
    public func createShallow(node: Node): Node {
        let html = (node as HTMLBlockNode).getOrThrow()
        let copy = htmlBlockCopy(html, if (html.editingData.isSome()) { "" } else { html.literal })
        copy.editingData = html.editingData; return copy
    }
    public func capturePayload(node: Node, _: SourceVersionIdentity): ?SyntaxNodePayload {
        let html = (node as HTMLBlockNode).getOrThrow()
        if (let Some(data) <- html.editingData) { return Some(HTMLBlockPayload(html, data)) }; return None
    }
}
public func registerHTMLBlockEditingCodecs(codec: NodeCodec): Unit { codec.register(HTMLBlockNodeCodec()) }
