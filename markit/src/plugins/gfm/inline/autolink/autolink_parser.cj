package markit.plugins.gfm.inline.autolink

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.plugins.standard.editing.*
import markit.core.session.ParseSession
import markit.core.source.SourceSpan

public class AutolinkParser <: StandardInlineFacetBase & InlineParser {
    public AutolinkParser() { super("AutolinkPlugin", "gfm.autolink.v1") }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func isOpeningByte(byte: Byte): Bool { return InlineUtils.isAsciiAlphaNumeric(byte) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(AutolinkNode(0, SourceSpan.empty(), Url, "", "", ""))) { codec.register(AutolinkNodeCodec()) }
    }
    public override func probeEnd(read: (Int64) -> ?Byte, _: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchSyntax(read, start).map({ value => value.end })
    }
    public prop name: String {
        get() {
            return "AutolinkParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "AutolinkPlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 750
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [
                b'h', b'f',
                b'a', b'b', b'c', b'd', b'e', b'g', b'i', b'j', b'k', b'l', b'm',
                b'n', b'o', b'p', b'q', b'r', b's', b't', b'u', b'v', b'w', b'x',
                b'y', b'z',
                b'A', b'B', b'C', b'D', b'E', b'F', b'G', b'H', b'I', b'J', b'K',
                b'L', b'M', b'N', b'O', b'P', b'Q', b'R', b'S', b'T', b'U', b'V',
                b'W', b'X', b'Y', b'Z',
                b'0', b'1', b'2', b'3', b'4', b'5', b'6', b'7', b'8', b'9'
            ]
        }
    }

    private func hasPrefix(read: (Int64) -> ?Byte, start: Int64, prefix: String): Bool {
        for (i in 0..prefix.size) { if (read(start + i) != Some(prefix[i])) { return false } }
        return true
    }
    private func matchSyntax(read: (Int64) -> ?Byte, start: Int64): ?AutolinkSyntax {
        if (let Some(url) <- matchUrl(read, start)) { return Some(url) }
        return matchEmail(read, start)
    }
    private func matchUrl(read: (Int64) -> ?Byte, start: Int64): ?AutolinkSyntax {
        let protocol: Int64 = if (hasPrefix(read, start, "http://")) { 7 }
            else if (hasPrefix(read, start, "https://")) { 8 }
            else if (hasPrefix(read, start, "ftp://")) { 6 } else { return None }
        var end = start + protocol
        while (let Some(byte) <- read(end)) { if (!isValidUrlByte(byte)) { break }; end += 1 }
        while (end > start + protocol && isTrailingPunctuation(read(end - 1).getOrThrow())) { end -= 1 }
        if (end <= start + protocol) { return None }
        return Some(AutolinkSyntax(end, Url))
    }
    private func matchEmail(read: (Int64) -> ?Byte, start: Int64): ?AutolinkSyntax {
        var at: Int64 = -1
        var cursor = start
        while (let Some(byte) <- read(cursor)) {
            if (isEmailBoundary(byte)) { break }
            if (byte == b'@') { at = cursor; break }
            if (!isValidEmailLocalByte(byte)) { return None }
            cursor += 1
        }
        if (at <= start) { return None }
        var end = at + 1
        var hasDot = false; var previousDot = false
        while (let Some(byte) <- read(end)) {
            if (!isValidEmailDomainByte(byte)) { break }
            if (byte == b'.') {
                if (end == at + 1 || previousDot) { return None }
                hasDot = true; previousDot = true
            } else { previousDot = false }
            end += 1
        }
        while (end > at + 1 && isTrailingPunctuation(read(end - 1).getOrThrow())) { end -= 1 }
        if (!hasDot || end <= at + 1 || read(end - 1) == Some(b'.')) { return None }
        return Some(AutolinkSyntax(end, Email))
    }
    private func createNode(id: Int64, span: SourceSpan, value: AutolinkSyntax, raw: String): AutolinkNode {
        let url = match (value.autolinkType) { case Url => raw; case Email => "mailto:" + raw }
        return AutolinkNode(id, span, value.autolinkType, url, raw, raw)
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchSyntax({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let raw = input[startByte..value.end]; let runes = InlineUtils.countRunes(input, startByte, value.end)
        let node = session.attachNode(createNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, raw.size, 0, runes), value, raw))
        return Some(InlineParseResult(node, raw.size, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchSyntax(read, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let node = context.block.session.attachNode(createNode(context.block.session.allocateNodeId(), standardInlineSpan(context, start, value.end),
            value, context.view.sliceBytes(start, value.end)))
        standardInlineRaw(context, node, start, value.end)
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }

    private func isValidUrlByte(byte: Byte): Bool {
        return (byte >= b'a' && byte <= b'z') ||
            (byte >= b'A' && byte <= b'Z') ||
            (byte >= b'0' && byte <= b'9') ||
            byte == b'-' || byte == b'.' || byte == b'_' || byte == b'~' ||
            byte == b':' || byte == b'/' || byte == b'?' || byte == b'#' ||
            byte == b'[' || byte == b']' || byte == b'@' || byte == b'!' ||
            byte == b'$' || byte == b'&' || byte == b'\'' || byte == b'(' ||
            byte == b')' || byte == b'*' || byte == b'+' || byte == b',' ||
            byte == b';' || byte == b'=' || byte == b'%'
    }

    private func isValidEmailLocalByte(byte: Byte): Bool {
        return (byte >= b'a' && byte <= b'z') ||
            (byte >= b'A' && byte <= b'Z') ||
            (byte >= b'0' && byte <= b'9') ||
            byte == b'.' || byte == b'-' || byte == b'_' || byte == b'+'
    }

    private func isValidEmailDomainByte(byte: Byte): Bool {
        return (byte >= b'a' && byte <= b'z') ||
            (byte >= b'A' && byte <= b'Z') ||
            (byte >= b'0' && byte <= b'9') ||
            byte == b'.' || byte == b'-'
    }

    private func isTrailingPunctuation(byte: Byte): Bool {
        return byte == b'.' || byte == b',' || byte == b';' || byte == b':' ||
            byte == b'!' || byte == b'?' || byte == b')' || byte == b']' ||
            byte == b'}' || byte == b'\''
    }

    private func isEmailBoundary(byte: Byte): Bool {
        return byte == b' ' || byte == b'\t' || byte == b'\n' || byte == b'\r' ||
            byte == b'<' || byte == b'>' || byte == b'(' || byte == b')'
    }
}

extend AutolinkParser <: InlineInputRequirement {
    public prop requiredInputBytes: Array<Byte> { get() { return [b'@', b':'] } }
}

private class AutolinkSyntax {
    public AutolinkSyntax(public let end: Int64, public let autolinkType: AutolinkType) {}
}
public class AutolinkNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.autolink" } }
    public func accepts(node: Node): Bool { return node is AutolinkNode }
    public func createShallow(node: Node): Node {
        let value = (node as AutolinkNode).getOrThrow()
        return AutolinkNode(node.id, node.sourceSpan, value.autolinkType, value.url, value.displayText, node.rawContent())
    }
}
