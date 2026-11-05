package markit.plugins.standard.inline.inline_code

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*

private class InlineCodeSyntax {
    public InlineCodeSyntax(public let end: Int64, public let bodyStart: Int64, public let bodyEnd: Int64, public let fence: Int64) {}
}
private func matchInlineCode(read: (Int64) -> ?Byte, start: Int64): ?InlineCodeSyntax {
    if (read(start) != Some(b'`')) { return None }
    var fence: Int64 = 0
    while (read(start + fence) == Some(b'`')) { fence += 1 }
    var cursor = start + fence
    while (read(cursor).isSome()) {
        var run: Int64 = 0
        while (read(cursor + run) == Some(b'`')) { run += 1 }
        if (run == fence) { return Some(InlineCodeSyntax(cursor + fence, start + fence, cursor, fence)) }
        cursor += if (run > 0) { run } else { 1 }
    }
    return None
}
public class InlineCodeParser <: StandardInlineFacetBase & InlineParser {
    public InlineCodeParser() { super("InlineCodePlugin", "standard.inline-code.v1") }
    public prop name: String { get() { return "InlineCodeParser" } }
    public prop ownerPlugin: String { get() { return "InlineCodePlugin" } }
    public prop priority: Int64 { get() { return 100 } }
    public prop startBytes: Array<Byte> { get() { return [b'`'] } }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(InlineCodeNode(0, SourceSpan.empty(), "", 1))) { codec.register(InlineCodeNodeCodec()) }
    }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'`' }
    public override func probeEnd(read: (Int64) -> ?Byte, _: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchInlineCode(read, start).map({ syntax => syntax.end })
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchInlineCode({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let consumed = value.end - startByte; let runes = InlineUtils.countRunes(input, startByte, value.end)
        let content = normalizeCodeSpan(InlineUtils.processEscapes(input, value.bodyStart, value.bodyEnd))
        let node = session.attachNode(InlineCodeNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, consumed, 0, runes), content, value.fence))
        return Some(InlineParseResult(node, consumed, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchInlineCode(read, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let content = normalizeCodeSpan(InlineUtils.processEscapes(context.view.sliceBytes(value.bodyStart, value.bodyEnd)))
        let node = context.block.session.attachNode(InlineCodeNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, value.end), content, value.fence))
        standardInlineRaw(context, node, start, value.end)
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }
    private func normalizeCodeSpan(content: String): String {
        if (!content.contains("\n") && !content.contains("\r")) {
            return content
        }

        let sb = StringBuilder()
        var index: Int64 = 0
        var pendingSpace = false
        while (index < content.size) {
            if (content[index] == b'\r') {
                pendingSpace = true
                index += 1
                if (index < content.size && content[index] == b'\n') {
                    index += 1
                }
                continue
            }
            if (content[index] == b'\n') {
                pendingSpace = true
                index += 1
                continue
            }
            if (pendingSpace) {
                sb.append(" ")
                pendingSpace = false
            }
            let width = InlineUtils.nextRuneByteSize(content, index)
            if (width == 0) {
                break
            }
            sb.append(content[index..index + width])
            index += width
        }
        return sb.toString()
    }
}
public class InlineCodeNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.inline-code" } }
    public func accepts(node: Node): Bool { return node is InlineCodeNode }
    public func createShallow(node: Node): Node {
        let value = (node as InlineCodeNode).getOrThrow()
        return InlineCodeNode(node.id, node.sourceSpan, value.content, value.fenceLength)
    }
}
