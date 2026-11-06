package markit.plugins.gfm.inline.inline_math

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.plugins.standard.editing.*
import markit.core.session.ParseSession
import markit.core.source.SourceSpan

public class InlineMathParser <: StandardInlineFacetBase & InlineParser {
    public InlineMathParser() { super("InlineMathPlugin", "gfm.inline-math.v1") }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'$' }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(InlineMathNode(0, SourceSpan.empty(), "", ""))) { codec.register(InlineMathNodeCodec()) }
    }
    public override func probeEnd(read: (Int64) -> ?Byte, _: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchEnd(read, start)
    }
    public prop name: String {
        get() {
            return "InlineMathParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "InlineMathPlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 650
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'$']
        }
    }

    private func matchEnd(read: (Int64) -> ?Byte, start: Int64): ?Int64 {
        if (read(start) != Some(b'$')) { return None }
        var cursor = start + 1
        while (let Some(byte) <- read(cursor)) {
            if (byte == b'\n' || byte == b'\r') { return None }
            if (byte == b'$' && !standardInlineEscaped(read, cursor, boundary: start)) { return Some(cursor + 1) }
            cursor += 1
        }
        return None
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let optional = matchEnd({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, startByte)
        if (optional.isNone()) { return None }; let end = optional.getOrThrow()
        let raw = input[startByte..end]; let runes = InlineUtils.countRunes(input, startByte, end)
        let node = session.attachNode(InlineMathNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, raw.size, 0, runes), input[startByte + 1..end - 1], raw))
        return Some(InlineParseResult(node, raw.size, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let optional = matchEnd(read, start)
        if (optional.isNone()) { return None }; let end = optional.getOrThrow()
        let node = context.block.session.attachNode(InlineMathNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, end),
            context.view.sliceBytes(start + 1, end - 1), context.view.sliceBytes(start, end)))
        standardInlineRaw(context, node, start, end)
        return Some(InlineParseResult(node, end - start, context.view.runeOffsetAtByte(end) - context.view.runeOffsetAtByte(start)))
    }
}
public class InlineMathNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.inline-math" } }
    public func accepts(node: Node): Bool { return node is InlineMathNode }
    public func createShallow(node: Node): Node {
        let value = (node as InlineMathNode).getOrThrow()
        return InlineMathNode(node.id, node.sourceSpan, value.content, node.rawContent())
    }
}
