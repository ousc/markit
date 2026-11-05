package markit.plugins.standard.inline.italic

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*
import markit.plugins.standard.inline.bold.matchStandardEmphasis

public class ItalicParser <: StandardInlineFacetBase & InlineParser & StandardInlineChildConsumer {
    private var childFactory: ?() -> InlineEditingSession = None
    private let childCodec = NodeCodec()
    public ItalicParser() { super("ItalicPlugin", "standard.italic.v1"); childCodec.register(ItalicNodeCodec()) }
    public prop name: String { get() { return "ItalicParser" } }
    public prop ownerPlugin: String { get() { return "ItalicPlugin" } }
    public prop priority: Int64 { get() { return 1000 } }
    public prop startBytes: Array<Byte> { get() { return [b'*', b'_'] } }
    public prop hasEditingChildren: Bool { get() { return childFactory.isSome() } }
    public func configureEditingChildren(factory: () -> InlineEditingSession): Unit {
        if (childFactory.isSome()) { throw IllegalArgumentException("Italic editing children already configured") }
        childFactory = Some(factory)
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(ItalicNode(0, SourceSpan.empty(), "", "*"))) { codec.register(ItalicNodeCodec()) }
    }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'*' || byte == b'_' }
    public override func probeEnd(read: (Int64) -> ?Byte, _: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchStandardEmphasis(read, start, 1).map({ syntax => syntax.end })
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchStandardEmphasis({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, startByte, 1)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let consumed = value.end - startByte; let runes = InlineUtils.countRunes(input, startByte, value.end)
        let bodyRunes = InlineUtils.countRunes(input, value.bodyStart, value.bodyEnd)
        let node = session.attachNode(ItalicNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, consumed, 0, runes),
            InlineUtils.processEscapes(input, value.bodyStart, value.bodyEnd), input[startByte..startByte + 1]))
        session.appendInlineChildrenRange(node, input, value.bodyStart, value.bodyEnd,
            InlineUtils.spanWithRunes(baseSpan, 1, value.bodyEnd - startByte, 1, 1 + bodyRunes))
        return Some(InlineParseResult(node, consumed, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchStandardEmphasis(read, start, 1)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let spelling = context.view.sliceBytes(value.bodyStart, value.bodyEnd)
        let node = context.block.session.attachNode(ItalicNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, value.end),
            InlineUtils.processEscapes(spelling), context.view.sliceBytes(start, start + 1)))
        standardInlineRaw(context, node, start, value.end)
        if (let Some(factory) <- childFactory) {
            return Some(standardInlineWithChildren(context, node, start, value.end, value.bodyStart, value.bodyEnd, factory, childCodec))
        }
        context.block.session.appendInlineChildren(node, spelling, standardInlineSpan(context, value.bodyStart, value.bodyEnd))
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }
}
public class ItalicNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.italic" } }
    public func accepts(node: Node): Bool { return node is ItalicNode }
    public func createShallow(node: Node): Node {
        let value = (node as ItalicNode).getOrThrow()
        return ItalicNode(node.id, node.sourceSpan, value.content, value.delimiter)
    }
}
