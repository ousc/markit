package markit.plugins.gfm.inline.footnote

import markit.core.inline.*
import markit.core.editing.*
import markit.core.block.BlockEditingContext
import markit.core.nodes.{NodeCodec, NodeExportProjection}
import markit.core.document.PersistentDocumentVersion
import markit.core.session.OwnedEffectSnapshot
import markit.plugins.standard.editing.*
import markit.core.session.ParseSession
import markit.core.source.SourceSpan

public class FootnoteReferenceParser <: StandardInlineFacetBase & InlineParser {
    public FootnoteReferenceParser() { super("FootnotePlugin", "gfm.footnote-reference.v1") }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit { registerFootnoteEditingCodecs(codec) }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'[' }
    public func captureExportProjection(tree: PersistentDocumentVersion, effects: OwnedEffectSnapshot,
        changedKeys: Array<String>, previous: ?NodeExportProjection, changedNodeIds: Array<Int64>): ?NodeExportProjection {
        return Some(FootnoteExportProjection.capture(tree, effects, changedKeys, previous))
    }
    public override func probeEnd(read: (Int64) -> ?Byte, _: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }; return matchEnd(read, start)
    }
    public prop name: String {
        get() {
            return "FootnoteReferenceParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "FootnotePlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 250
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'[']
        }
    }

    private func matchEnd(read: (Int64) -> ?Byte, start: Int64): ?Int64 {
        if (read(start) != Some(b'[') || read(start + 1) != Some(b'^')) { return None }
        var cursor = start + 2
        while (let Some(byte) <- read(cursor)) {
            if (byte == b']') { return if (cursor > start + 2) { Some(cursor + 1) } else { None } }
            if (byte == b'\r' || byte == b'\n') { return None }
            cursor += 1
        }
        return None
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let optional = matchEnd({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, startByte)
        if (optional.isNone()) { return None }; let end = optional.getOrThrow()
        let raw = input[startByte..end]; let label = input[startByte + 2..end - 1]
        let runes = InlineUtils.countRunes(input, startByte, end)
        let number = if (session.editingContext.isSome()) { 0 } else { session.symbolTables.get(FootnotePlugin.stateKey).addReference(label, baseSpan.startRune) }
        let node = session.attachNode(FootnoteReferenceNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, raw.size, 0, runes), label, number, raw))
        if (session.editingContext.isNone()) { node.definitionLookup = Some(session.symbolTables.get(FootnotePlugin.stateKey)) }
        if (let Some(context) <- session.editingContext) { contributeFootnoteCitation((context as BlockEditingContext).getOrThrow(), node) }
        return Some(InlineParseResult(node, raw.size, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let optional = matchEnd(read, start)
        if (optional.isNone()) { return None }; let end = optional.getOrThrow()
        let label = context.view.sliceBytes(start + 2, end - 1)
        context.readSemantic(footnoteDefinitionKey(label))
        let node = context.block.session.attachNode(FootnoteReferenceNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, end),
            label, 0, context.view.sliceBytes(start, end)))
        standardInlineRaw(context, node, start, end)
        contributeFootnoteCitation(context.block, node)
        return Some(InlineParseResult(node, end - start, context.view.runeOffsetAtByte(end) - context.view.runeOffsetAtByte(start)))
    }
}
public func contributeFootnoteCitation(context: BlockEditingContext, node: FootnoteReferenceNode): Unit {
    var label = ""; var anchor: ?SourceAnchor = None
    if (let Some(raw) <- context.readState("gfm.footnote.parent-definition")) {
        if (let scope: FootnoteDefinitionScope <- raw) { if (!scope.label.isEmpty()) { label = scope.label; anchor = Some(scope.anchor) } }
    }
    context.effects.add(OwnedSemanticEffect(node.id, footnoteReferenceKey(node.id),
        FootnoteCitation(node.footnoteId, SourceAnchor(context.source.identity, node.sourceSpan.startByte, affinity: AnchorAffinity.After),
            definitionLabel: label, definitionAnchor: anchor), node.sourceSpan.startByte))
}
