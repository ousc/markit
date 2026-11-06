package markit.plugins.standard.inline.hard_break

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*

private class HardBreakSyntax {
    public HardBreakSyntax(public let end: Int64, public let kind: BreakType) {}
}
private func matchHardBreak(read: (Int64) -> ?Byte, start: Int64): ?HardBreakSyntax {
    if (read(start) == Some(b'\\')) {
        var end = start + 1
        while (read(end) == Some(b' ')) { end += 1 }
        if (read(end) == Some(b'\n')) { return Some(HardBreakSyntax(end + 1, BreakType.Backslash)) }
    } else if (read(start) == Some(b' ')) {
        var spaces: Int64 = 0
        while (read(start + spaces) == Some(b' ')) { spaces += 1 }
        if (spaces == 2 && read(start + spaces) == Some(b'\n')) { return Some(HardBreakSyntax(start + spaces + 1, BreakType.TwoSpaces)) }
    }
    return None
}
public class HardBreakParser <: StandardInlineFacetBase & InlineParser {
    public HardBreakParser() { super("HardBreakPlugin", "standard.hard-break.v1") }
    public prop name: String { get() { return "HardBreakParser" } }
    public prop ownerPlugin: String { get() { return "HardBreakPlugin" } }
    public prop priority: Int64 { get() { return 5 } }
    public prop startBytes: Array<Byte> { get() { return [b'\\', b' '] } }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(HardBreakNode(0, SourceSpan.empty(), BreakType.TwoSpaces))) { codec.register(HardBreakNodeCodec()) }
    }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'\\' || byte == b' ' }
    public override func probeEnd(read: (Int64) -> ?Byte, _: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchHardBreak(read, start).map({ syntax => syntax.end })
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchHardBreak({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow(); let consumed = value.end - startByte
        let node = session.attachNode(HardBreakNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, consumed, 0, consumed), value.kind))
        return Some(InlineParseResult(node, consumed, consumed))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchHardBreak(read, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let node = context.block.session.attachNode(HardBreakNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, value.end), value.kind))
        standardInlineRaw(context, node, start, value.end)
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }
}
public class HardBreakNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.hard-break" } }
    public func accepts(node: Node): Bool { return node is HardBreakNode }
    public func createShallow(node: Node): Node { return HardBreakNode(node.id, node.sourceSpan, (node as HardBreakNode).getOrThrow().breakType) }
}
