package markit.plugins.gfm.inline.relaxed_emphasis

import markit.core.inline.*
import markit.core.editing.*
import markit.plugins.standard.editing.*
import markit.plugins.standard.inline.bold.{matchStandardEmphasis, StandardEmphasisSyntax, BoldNodeCodec}
import markit.plugins.standard.inline.italic.ItalicNodeCodec
import markit.core.nodes.{Node, NodeCodec}
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.standard.inline.bold.BoldNode
import markit.plugins.standard.inline.italic.ItalicNode

public class RelaxedEmphasisParser <: StandardInlineFacetBase & InlineParser & StandardInlineChildConsumer {
    private var childFactory: ?() -> InlineEditingSession = None
    private let childCodec = NodeCodec()
    public RelaxedEmphasisParser() {
        super("RelaxedEmphasisPlugin", "gfm.relaxed-emphasis.v1")
        childCodec.register(BoldNodeCodec()); childCodec.register(ItalicNodeCodec())
    }
    public prop hasEditingChildren: Bool { get() { return childFactory.isSome() } }
    public func configureEditingChildren(factory: () -> InlineEditingSession): Unit {
        if (childFactory.isSome()) { throw IllegalArgumentException("Relaxed emphasis editing children already configured") }
        childFactory = Some(factory)
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'_' }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(BoldNode(0, SourceSpan.empty(), "", "__"))) { codec.register(BoldNodeCodec()) }
        if (!codec.supports(ItalicNode(0, SourceSpan.empty(), "", "_"))) { codec.register(ItalicNodeCodec()) }
    }
    private func matchSyntax(read: (Int64) -> ?Byte, start: Int64): ?StandardEmphasisSyntax {
        if (read(start) != Some(b'_') || read(start + 2).isNone()) { return None }
        return matchStandardEmphasis(read, start, if (read(start + 1) == Some(b'_')) { 2 } else { 1 })
    }
    public override func probeEnd(read: (Int64) -> ?Byte, _: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchSyntax(read, start).map({ value => value.end })
    }
    public prop name: String {
        get() {
            return "RelaxedEmphasisParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "RelaxedEmphasisPlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 880
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'_']
        }
    }

    private func createNode(id: Int64, span: SourceSpan, content: String, width: Int64): Node {
        return if (width == 2) { BoldNode(id, span, content, "__") } else { ItalicNode(id, span, content, "_") }
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchSyntax({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let width = value.bodyStart - startByte
        let consumed = value.end - startByte; let runes = InlineUtils.countRunes(input, startByte, value.end)
        let bodyRunes = InlineUtils.countRunes(input, value.bodyStart, value.bodyEnd)
        let node = session.attachNode(createNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, consumed, 0, runes),
            InlineUtils.processEscapes(input, value.bodyStart, value.bodyEnd), width))
        session.appendInlineChildrenRange(node, input, value.bodyStart, value.bodyEnd,
            InlineUtils.spanWithRunes(baseSpan, width, value.bodyEnd - startByte, width, width + bodyRunes))
        return Some(InlineParseResult(node, consumed, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchSyntax(read, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let spelling = context.view.sliceBytes(value.bodyStart, value.bodyEnd)
        let node = context.block.session.attachNode(createNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, value.end),
            InlineUtils.processEscapes(spelling), value.bodyStart - start))
        standardInlineRaw(context, node, start, value.end)
        if (let Some(factory) <- childFactory) {
            return Some(standardInlineWithChildren(context, node, start, value.end, value.bodyStart, value.bodyEnd, factory, childCodec))
        }
        context.block.session.appendInlineChildren(node, spelling, standardInlineSpan(context, value.bodyStart, value.bodyEnd))
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }
}
