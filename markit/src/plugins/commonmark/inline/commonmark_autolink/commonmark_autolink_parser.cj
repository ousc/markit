package markit.plugins.commonmark.inline.commonmark_autolink

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.plugins.standard.editing.*
import markit.core.session.ParseSession
import markit.core.source.SourceSpan

public class CommonMarkAutolinkParser <: StandardInlineFacetBase & InlineParser {
    public CommonMarkAutolinkParser() { super("CommonMarkAutolinkPlugin", "commonmark.commonmark-autolink.v1") }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'<' }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(CommonMarkAutolinkNode(0, SourceSpan.empty(), Url, "", "", ""))) { codec.register(CommonMarkAutolinkNodeCodec()) }
    }
    public override func probeEnd(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchSyntax(read, slice, start).map({ value => value.end })
    }
    public prop name: String {
        get() {
            return "CommonMarkAutolinkParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "CommonMarkAutolinkPlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 700
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'<']
        }
    }

    private func matchSyntax(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?CommonMarkAutolinkSyntax {
        if (read(start) != Some(b'<') || read(start + 3).isNone()) { return None }
        var end = start + 1
        while (let Some(byte) <- read(end)) {
            if (byte == b'>') { break }
            if (byte == b' ' || byte == b'\t' || byte == b'\n' || byte == b'\r' || byte == b'<') { return None }
            end += 1
        }
        if (read(end) != Some(b'>')) { return None }
        let finish = end + 1
        return parseContent(slice(start + 1, end)).map({ info => CommonMarkAutolinkSyntax(finish, info) })
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchSyntax({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, { first: Int64, last: Int64 => input[first..last] }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let raw = input[startByte..value.end]
        let runes = InlineUtils.countRunes(input, startByte, value.end)
        let node = session.attachNode(CommonMarkAutolinkNode(session.allocateNodeId(),
            InlineUtils.spanWithRunes(baseSpan, 0, raw.size, 0, runes), value.info.autolinkType, value.info.url, value.info.displayText, raw))
        return Some(InlineParseResult(node, raw.size, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchSyntax(read, { first: Int64, last: Int64 => context.view.sliceBytes(first, last) }, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let raw = context.view.sliceBytes(start, value.end)
        let node = context.block.session.attachNode(CommonMarkAutolinkNode(context.block.session.allocateNodeId(),
            standardInlineSpan(context, start, value.end), value.info.autolinkType, value.info.url, value.info.displayText, raw))
        standardInlineRaw(context, node, start, value.end)
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }

    private func parseContent(content: String): ?AutolinkInfo {
        if (isUri(content)) {
            return Some(AutolinkInfo(Url, content, content))
        }
        if (isEmail(content)) {
            return Some(AutolinkInfo(Email, "mailto:" + content, content))
        }
        return None
    }

    private func isUri(content: String): Bool {
        let colon = content.indexOf(b':')
        if (colon.isNone()) {
            return false
        }
        let colonPos = colon.getOrThrow()
        if (colonPos < 2 || colonPos > 32 || colonPos >= content.size - 1) {
            return false
        }
        let first = content[0]
        if (!isAsciiAlpha(first)) {
            return false
        }
        for (byte in content[1..colonPos]) {
            if (!(isAsciiAlpha(byte) || isAsciiDigit(byte) || byte == b'+' || byte == b'.' || byte == b'-')) {
                return false
            }
        }
        return true
    }

    private func isEmail(content: String): Bool {
        let at = content.indexOf(b'@')
        if (at.isNone()) {
            return false
        }
        let atPos = at.getOrThrow()
        if (atPos <= 0 || atPos >= content.size - 1) {
            return false
        }
        return isEmailLocal(content[0..atPos]) && isEmailDomain(content[atPos + 1..])
    }

    private func isEmailLocal(local: String): Bool {
        if (local.isEmpty()) {
            return false
        }
        for (byte in local) {
            if (!(isAsciiAlpha(byte) || isAsciiDigit(byte) ||
                byte == b'.' || byte == b'-' || byte == b'_' || byte == b'+' ||
                byte == b'!' || byte == b'#' || byte == b'$' || byte == b'%' ||
                byte == b'&' || byte == b'\'' || byte == b'*' || byte == b'/' ||
                byte == b'=' || byte == b'?' || byte == b'^' || byte == b'`' ||
                byte == b'{' || byte == b'|' || byte == b'}' || byte == b'~')) {
                return false
            }
        }
        return true
    }

    private func isEmailDomain(domain: String): Bool {
        if (domain.size < 3) {
            return false
        }
        var hasDot = false
        var previousDot = false
        for (i in 0..domain.size) {
            let byte = domain[i]
            if (byte == b'.') {
                if (i == 0 || i == domain.size - 1 || previousDot) {
                    return false
                }
                hasDot = true
                previousDot = true
                continue
            }
            previousDot = false
            if (!(isAsciiAlpha(byte) || isAsciiDigit(byte) || byte == b'-')) {
                return false
            }
        }
        return hasDot
    }

    private func isAsciiAlpha(byte: Byte): Bool {
        return (byte >= b'a' && byte <= b'z') || (byte >= b'A' && byte <= b'Z')
    }

    private func isAsciiDigit(byte: Byte): Bool {
        return byte >= b'0' && byte <= b'9'
    }
}

private class AutolinkInfo {
    public AutolinkInfo(public let autolinkType: AutolinkType, public let url: String, public let displayText: String) {}
}

private class CommonMarkAutolinkSyntax {
    public CommonMarkAutolinkSyntax(public let end: Int64, public let info: AutolinkInfo) {}
}
public class CommonMarkAutolinkNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "commonmark.commonmark-autolink" } }
    public func accepts(node: Node): Bool { return node is CommonMarkAutolinkNode }
    public func createShallow(node: Node): Node {
        let value = (node as CommonMarkAutolinkNode).getOrThrow()
        return CommonMarkAutolinkNode(node.id, node.sourceSpan, value.autolinkType, value.url, value.displayText, node.rawContent())
    }
}
