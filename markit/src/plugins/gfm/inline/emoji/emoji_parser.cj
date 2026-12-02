package markit.plugins.gfm.inline.emoji

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.plugins.standard.editing.*
import markit.core.session.ParseSession
import markit.core.source.SourceSpan

public class EmojiParser <: StandardInlineFacetBase & InlineParser {
    public EmojiParser() { super("EmojiPlugin", "gfm.emoji.v1") }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b':' }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(EmojiNode(0, SourceSpan.empty(), "", ""))) { codec.register(EmojiNodeCodec()) }
    }
    public override func probeEnd(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchSyntax(read, slice, start).map({ value => value.end })
    }
    public prop name: String {
        get() {
            return "EmojiParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "EmojiPlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 1500
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b':']
        }
    }

    private func matchSyntax(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?EmojiSyntax {
        if (read(start) != Some(b':')) { return None }
        var end = start + 1
        while (let Some(ch) <- read(end)) {
            if (ch == b':') {
                let next = end + 1
                return emojiAliases.get(slice(start + 1, end)).map({ glyph => EmojiSyntax(next, glyph) })
            }
            if (!(ch >= b'a' && ch <= b'z' || ch >= b'0' && ch <= b'9' || ch == b'_' || ch == b'+' || ch == b'-') || end - start > 40) { break }
            end += 1
        }
        return None
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let read = { at: Int64 => if (at >= 0 && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }
        if (standardInlineEscaped(read, startByte)) { return None }
        let syntax = matchSyntax(read, { first: Int64, last: Int64 => input[first..last] }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let raw = input[startByte..value.end]
        let runes = InlineUtils.countRunes(input, startByte, value.end)
        let node = session.attachNode(EmojiNode(session.allocateNodeId(),
            InlineUtils.spanWithRunes(baseSpan, 0, raw.size, 0, runes), value.glyph, raw))
        return Some(InlineParseResult(node, raw.size, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchSyntax(read, { first: Int64, last: Int64 => context.view.sliceBytes(first, last) }, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let raw = context.view.sliceBytes(start, value.end)
        let node = context.block.session.attachNode(EmojiNode(context.block.session.allocateNodeId(),
            standardInlineSpan(context, start, value.end), value.glyph, raw))
        standardInlineRaw(context, node, start, value.end)
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }

}

private class EmojiSyntax {
    public EmojiSyntax(public let end: Int64, public let glyph: String) {}
}
public class EmojiNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.emoji" } }
    public func accepts(node: Node): Bool { return node is EmojiNode }
    public func createShallow(node: Node): Node {
        let value = (node as EmojiNode).getOrThrow()
        return EmojiNode(node.id, node.sourceSpan, value.glyph, value.literal)
    }
}
