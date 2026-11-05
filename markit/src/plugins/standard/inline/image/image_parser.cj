package markit.plugins.standard.inline.image

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*
import markit.plugins.standard.inline.link.matchStandardInlineLink

public class ImageParser <: StandardInlineFacetBase & InlineParser {
    public ImageParser() { super("ImagePlugin", "standard.image.v1") }
    public prop name: String { get() { return "ImageParser" } }
    public prop ownerPlugin: String { get() { return "ImagePlugin" } }
    public prop priority: Int64 { get() { return 500 } }
    public prop startBytes: Array<Byte> { get() { return [b'!'] } }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(ImageNode(0, SourceSpan.empty(), "", "", ""))) { codec.register(ImageNodeCodec()) }
    }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'!' }
    public override func probeEnd(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchStandardInlineLink(read, slice, start, true).map({ syntax => syntax.end })
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchStandardInlineLink({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } },
            { a: Int64, b: Int64 => input[a..b] }, startByte, true)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let consumed = value.end - startByte; let runes = InlineUtils.countRunes(input, startByte, value.end)
        let body = InlineUtils.processEscapes(input, value.bodyStart, value.bodyEnd)
        let node = session.attachNode(ImageNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, consumed, 0, runes), body, value.url, InlineUtils.processEscapes(value.title)))
        return Some(InlineParseResult(node, consumed, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchStandardInlineLink(read, { a: Int64, b: Int64 => context.view.sliceBytes(a, b) }, start, true)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let spelling = context.view.sliceBytes(value.bodyStart, value.bodyEnd)
        let node = context.block.session.attachNode(ImageNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, value.end),
            InlineUtils.processEscapes(spelling), value.url, InlineUtils.processEscapes(value.title)))
        standardInlineRaw(context, node, start, value.end)
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }
}
public class ImageNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.image" } }
    public func accepts(node: Node): Bool { return node is ImageNode }
    public func createShallow(node: Node): Node {
        let value = (node as ImageNode).getOrThrow()
        return ImageNode(node.id, node.sourceSpan, value.alt, value.src, value.title)
    }
}
