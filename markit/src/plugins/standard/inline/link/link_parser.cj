package markit.plugins.standard.inline.link

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*

public class LinkParser <: StandardInlineFacetBase & InlineParser & StandardInlineChildConsumer {
    private var childFactory: ?() -> InlineEditingSession = None
    private let childCodec = NodeCodec()
    public LinkParser() { super("LinkPlugin", "standard.link.v1"); childCodec.register(LinkNodeCodec()) }
    public prop name: String { get() { return "LinkParser" } }
    public prop ownerPlugin: String { get() { return "LinkPlugin" } }
    public prop priority: Int64 { get() { return 300 } }
    public prop startBytes: Array<Byte> { get() { return [b'['] } }
    public prop hasEditingChildren: Bool { get() { return childFactory.isSome() } }
    public func configureEditingChildren(factory: () -> InlineEditingSession): Unit {
        if (childFactory.isSome()) { throw IllegalArgumentException("Link editing children already configured") }
        childFactory = Some(factory)
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(LinkNode(0, SourceSpan.empty(), "", "", ""))) { codec.register(LinkNodeCodec()) }
    }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'[' }
    public override func probeEnd(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchStandardInlineLink(read, slice, start, false).map({ syntax => syntax.end })
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchStandardInlineLink({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } },
            { a: Int64, b: Int64 => input[a..b] }, startByte, false)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let consumed = value.end - startByte; let runes = InlineUtils.countRunes(input, startByte, value.end)
        let body = InlineUtils.processEscapes(input, value.bodyStart, value.bodyEnd)
        let node = session.attachNode(LinkNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, consumed, 0, runes), body, value.url, InlineUtils.processEscapes(value.title)))
        let bodyRunes = InlineUtils.countRunes(input, value.bodyStart, value.bodyEnd)
        session.appendInlineChildrenRange(node, input, value.bodyStart, value.bodyEnd,
            InlineUtils.spanWithRunes(baseSpan, 1, value.bodyEnd - startByte, 1, 1 + bodyRunes))
        return Some(InlineParseResult(node, consumed, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchStandardInlineLink(read, { a: Int64, b: Int64 => context.view.sliceBytes(a, b) }, start, false)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let spelling = context.view.sliceBytes(value.bodyStart, value.bodyEnd)
        let node = context.block.session.attachNode(LinkNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, value.end),
            InlineUtils.processEscapes(spelling), value.url, InlineUtils.processEscapes(value.title)))
        standardInlineRaw(context, node, start, value.end)
        if (let Some(factory) <- childFactory) {
            return Some(standardInlineWithChildren(context, node, start, value.end, value.bodyStart, value.bodyEnd, factory, childCodec))
        }
        context.block.session.appendInlineChildren(node, spelling, standardInlineSpan(context, value.bodyStart, value.bodyEnd))
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }
}
public class LinkNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.link" } }
    public func accepts(node: Node): Bool { return node is LinkNode }
    public func createShallow(node: Node): Node {
        let value = (node as LinkNode).getOrThrow()
        return LinkNode(node.id, node.sourceSpan, value.content, value.url, value.title)
    }
}

public class ParsedDestination {
    public ParsedDestination(public let url: String, public let title: String, public let closeParen: Int64) {}
}
