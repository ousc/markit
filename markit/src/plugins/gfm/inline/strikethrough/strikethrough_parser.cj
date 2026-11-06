package markit.plugins.gfm.inline.strikethrough

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*

public class StrikethroughParser <: StandardInlineFacetBase & InlineParser & StandardInlineChildConsumer {
    private var childFactory: ?() -> InlineEditingSession = None
    private let childCodec = NodeCodec()
    public StrikethroughParser() { super("StrikethroughPlugin", "gfm.strikethrough.v1"); childCodec.register(StrikethroughNodeCodec()) }
    public prop name: String { get() { return "StrikethroughParser" } }
    public prop ownerPlugin: String { get() { return "StrikethroughPlugin" } }
    public prop priority: Int64 { get() { return 850 } }
    public prop startBytes: Array<Byte> { get() { return [b'~'] } }
    public prop hasEditingChildren: Bool { get() { return childFactory.isSome() } }
    public func configureEditingChildren(factory: () -> InlineEditingSession): Unit {
        if (childFactory.isSome()) { throw IllegalArgumentException("Strikethrough editing children already configured") }
        childFactory = Some(factory)
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(StrikethroughNode(0, SourceSpan.empty(), ""))) { codec.register(StrikethroughNodeCodec()) }
    }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'~' }
    public override func probeEnd(read: (Int64) -> ?Byte, _: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchStrikethrough(read, start).map({ syntax => syntax.end })
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchStrikethrough({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let consumed = value.end - startByte; let runes = InlineUtils.countRunes(input, startByte, value.end)
        let bodyRunes = InlineUtils.countRunes(input, value.bodyStart, value.bodyEnd)
        let node = session.attachNode(StrikethroughNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, consumed, 0, runes),
            InlineUtils.processEscapes(input, value.bodyStart, value.bodyEnd)))
        session.appendInlineChildrenRange(node, input, value.bodyStart, value.bodyEnd,
            InlineUtils.spanWithRunes(baseSpan, 2, value.bodyEnd - startByte, 2, 2 + bodyRunes))
        return Some(InlineParseResult(node, consumed, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchStrikethrough(read, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let spelling = context.view.sliceBytes(value.bodyStart, value.bodyEnd)
        let node = context.block.session.attachNode(StrikethroughNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, value.end),
            InlineUtils.processEscapes(spelling)))
        standardInlineRaw(context, node, start, value.end)
        if (let Some(factory) <- childFactory) {
            return Some(standardInlineWithChildren(context, node, start, value.end, value.bodyStart, value.bodyEnd, factory, childCodec))
        }
        context.block.session.appendInlineChildren(node, spelling, standardInlineSpan(context, value.bodyStart, value.bodyEnd))
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }
}
public class StrikethroughNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.strikethrough" } }
    public func accepts(node: Node): Bool { return node is StrikethroughNode }
    public func createShallow(node: Node): Node {
        let value = (node as StrikethroughNode).getOrThrow()
        return StrikethroughNode(node.id, node.sourceSpan, value.content)
    }
}

private class StrikethroughSyntax {
    public StrikethroughSyntax(public let end: Int64, public let bodyStart: Int64, public let bodyEnd: Int64) {}
}
private func matchStrikethrough(read: (Int64) -> ?Byte, start: Int64): ?StrikethroughSyntax {
    if (read(start) != Some(b'~') || read(start + 1) != Some(b'~') || read(start + 4).isNone()) { return None }
    var cursor = start + 2
    while (read(cursor).isSome() && read(cursor + 1).isSome()) {
        if (!standardInlineEscaped(read, cursor, boundary: start) && read(cursor) == Some(b'~') && read(cursor + 1) == Some(b'~')) {
            if (cursor <= start + 2) { return None }
            return Some(StrikethroughSyntax(cursor + 2, start + 2, cursor))
        }
        cursor += 1
    }
    return None
}
