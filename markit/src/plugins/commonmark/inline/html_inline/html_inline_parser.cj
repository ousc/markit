package markit.plugins.commonmark.inline.html_inline

import std.collection.HashMap
import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec, NodeExportProjection}
import markit.core.document.PersistentDocumentVersion
import markit.core.session.OwnedEffectSnapshot
import markit.plugins.standard.editing.*
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.commonmark.{HtmlAttributeUtils, asciiLower}

public class HTMLInlineParser <: StandardInlineFacetBase & InlineParser & StandardInlineChildConsumer {
    private var childFactory: ?() -> InlineEditingSession = None
    private let childCodec = NodeCodec()
    public HTMLInlineParser(public let pairingEnabled!: Bool = true) {
        super("HTMLInlinePlugin", "commonmark.html-inline.v1"); childCodec.register(HTMLInlineNodeCodec())
    }
    public prop hasEditingChildren: Bool { get() { return childFactory.isSome() } }
    public func configureEditingChildren(factory: () -> InlineEditingSession): Unit {
        if (childFactory.isSome()) { throw IllegalArgumentException("HTML inline children already configured") }
        childFactory = Some(factory)
    }
    public func captureExportProjection(_: PersistentDocumentVersion, _: OwnedEffectSnapshot,
        _: Array<String>, _: ?NodeExportProjection, changedNodeIds: Array<Int64>): ?NodeExportProjection {
        return Some(HTMLInlineExportProjection(pairingEnabled))
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'<' }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(HTMLInlineNode(0, SourceSpan.empty(), "", OpeningTag, ""))) { codec.register(HTMLInlineNodeCodec()) }
    }
    public override func probeEnd(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchSyntax(read, slice, start).map({ value => value.end })
    }
    public prop name: String {
        get() {
            return "HTMLInlineParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "HTMLInlinePlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 800
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'<']
        }
    }

    private func matchSyntax(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?HTMLInlineSyntax {
        if (read(start) != Some(b'<') || read(start + 2).isNone()) { return None }
        var cursor = start + 1
        while (let Some(byte) <- read(cursor)) {
            if (byte == b'"' || byte == b'\'') {
                let quoteByte = byte
                cursor += 1
                while (read(cursor).isSome() && read(cursor) != Some(quoteByte)) { cursor += 1 }
            } else if (byte == b'>') {
                let info = parseTag(slice(start + 1, cursor))
                if (info.isNone() || !isSafeInlineTag(info.getOrThrow().tagName)) { return None }
                return Some(HTMLInlineSyntax(cursor + 1, info.getOrThrow()))
            }
            cursor += 1
        }
        return None
    }
    private func createNode(id: Int64, span: SourceSpan, value: HTMLInlineSyntax, raw: String): HTMLInlineNode {
        let info = value.info
        let tagType = if (info.isClosing) { ClosingTag }
            else if (info.isSelfClosing || isImplicitSelfClosing(info.tagName)) { SelfClosing }
            else { OpeningTag }
        return HTMLInlineNode(id, span, info.tagName, tagType, raw,
            isContentProtected: isContentProtectedTag(info.tagName), attributes: info.attributes, attributesStr: info.attributesStr)
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchSyntax({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } },
            { first: Int64, last: Int64 => input[first..last] }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let raw = input[startByte..value.end]
        let runes = InlineUtils.countRunes(input, startByte, value.end)
        let node = session.attachNode(createNode(session.allocateNodeId(), InlineUtils.spanWithRunes(baseSpan, 0, raw.size, 0, runes), value, raw))
        return Some(InlineParseResult(node, raw.size, runes))
    }
    private func findClosing(context: InlineAttemptContext, opening: HTMLInlineSyntax): ?HTMLInlinePairBounds {
        if (!pairingEnabled || opening.info.isClosing || opening.info.isSelfClosing || isImplicitSelfClosing(opening.info.tagName)) { return None }
        if (let Some(state) <- context.block.readState("commonmark.html-inline.probe")) {
            if (let active: HTMLInlinePairProbe <- state) { if (active.enabled) { return None } }
        }
        let previous = context.block.readState("commonmark.html-inline.probe") ?? HTMLInlinePairProbe(false)
        let result = HTMLInlinePairBounds()
        context.block.writeState("commonmark.html-inline.probe", HTMLInlinePairProbe(true))
        try {
            childFactory.getOrThrow()().probeUntil(context.block, context.view, opening.end, context.endByte, context.semanticOwner,
                { candidate: Node, end: Int64 =>
                    if (let tag: HTMLInlineNode <- candidate) {
                        if (tag.tagName == opening.info.tagName) {
                            if (tag.isOpeningTag()) { result.depth += 1 }
                            else if (tag.isClosingTag()) {
                                if (result.depth == 0) { result.start = end - tag.literal.size; result.end = end; return true }
                                result.depth -= 1
                            }
                        }
                    }
                    return false
                }, observeRead: Some({ key: String => context.readSemantic(key); () }))
        } finally { context.block.writeState("commonmark.html-inline.probe", previous) }
        return if (result.end >= 0) { Some(result) } else { None }
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchSyntax(read, { first: Int64, last: Int64 => context.view.sliceBytes(first, last) }, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let pair = findClosing(context, value)
        if (let Some(bounds) <- pair) {
            let info = value.info
            let node = context.block.session.attachNode(HTMLInlineNode(context.block.session.allocateNodeId(),
                standardInlineSpan(context, start, bounds.end), info.tagName, Container, context.view.sliceBytes(start, bounds.end),
                isContentProtected: isContentProtectedTag(info.tagName), attributes: info.attributes, attributesStr: info.attributesStr))
            standardInlineRaw(context, node, start, bounds.end)
            if (node.isContentProtected) {
                if (value.end < bounds.start) {
                    let text = context.block.session.createTextNode("", standardInlineSpan(context, value.end, bounds.start))
                    standardInlineRaw(context, text, value.end, bounds.start)
                    text.literal = text.rawContent()
                    node.addChild(text)
                }
                return Some(InlineParseResult(node, bounds.end - start,
                    context.view.runeOffsetAtByte(bounds.end) - context.view.runeOffsetAtByte(start)))
            }
            return Some(standardInlineWithChildren(context, node, start, bounds.end, value.end, bounds.start, childFactory.getOrThrow(), childCodec))
        }
        let node = context.block.session.attachNode(createNode(context.block.session.allocateNodeId(),
            standardInlineSpan(context, start, value.end), value, context.view.sliceBytes(start, value.end)))
        standardInlineRaw(context, node, start, value.end)
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }

    public override func recoverWindow(context: InlineRecoveryContext): ?InlineRecoveryWindow {
        if (context.block.isNone()) { return None }
        let block = context.block.getOrThrow()
        var start = context.change.startByte; var oldEnd = context.change.oldEndByte
        let delta = context.change.newEndByte - oldEnd
        for (attempt in context.attempts) {
            if (attempt.parserOwner != owner) { continue }
            if (attempt.startByte < start) { start = attempt.startByte }
            if (attempt.readStart < start) { start = attempt.readStart }
            if (attempt.endByte > oldEnd) { oldEnd = attempt.endByte }
            if (attempt.readEnd > oldEnd) { oldEnd = attempt.readEnd }
        }
        var newEnd = oldEnd + delta
        var cursor = standardInlineWindowStart(context.current, start)
        while (cursor < context.current.byteLength && (cursor < newEnd || cursor == context.change.newEndByte)) {
            if (context.current.readByte(cursor) == b'<') {
                let at = cursor
                let attempt = InlineAttemptContext(context.current, at, block, 0, 0)
                let finish = HTMLInlinePairBounds()
                block.session.sandboxProbe({ =>
                    let read = { offset: Int64 => attempt.readByteOrEnd(offset) }
                    if (!standardInlineEscaped(read, at)) {
                        if (let Some(tag) <- matchSyntax(read, { a: Int64, b: Int64 => attempt.view.sliceBytes(a, b) }, at)) {
                            finish.end = tag.end
                            if (let Some(pair) <- findClosing(attempt, tag)) { finish.end = pair.end }
                        }
                    }
                    return true
                })
                let evidence = attempt.evidence()
                if (evidence.readStart < start) { start = evidence.readStart }
                if (evidence.readEnd > newEnd) { newEnd = evidence.readEnd }
                if (finish.end > newEnd) { newEnd = finish.end }
                if (finish.end > cursor) { cursor = finish.end; continue }
            }
            cursor += 1
        }
        start = standardInlineWindowStart(context.previous, start)
        newEnd = standardInlineWindowEnd(context.current, newEnd)
        if (newEnd - delta > oldEnd) { oldEnd = newEnd - delta }
        if (oldEnd > context.previous.byteLength || newEnd > context.current.byteLength) { return None }
        return Some(InlineRecoveryWindow(start, oldEnd, newEnd, "actual HTML sibling grammar and pairing reads", grammarVersion))
    }

    private func parseTag(content: String): ?ParsedInlineTag {
        if (content.isEmpty()) {
            return None
        }
        var cursor: Int64 = 0
        var isClosing = false
        if (content[0] == b'/') {
            isClosing = true
            cursor = 1
        }
        if (cursor >= content.size || isSpace(content[cursor])) {
            return None
        }
        let tagStart = cursor
        while (cursor < content.size && isTagNameByte(content[cursor])) {
            cursor += 1
        }
        if (cursor == tagStart) {
            return None
        }
        let tagName = asciiLower(content[tagStart..cursor])
        while (cursor < content.size && isSpace(content[cursor])) {
            cursor += 1
        }
        var isSelfClosing = false
        var attrEnd = content.size
        if (attrEnd > cursor && content[attrEnd - 1] == b'/') {
            isSelfClosing = true
            attrEnd -= 1
        }
        let attributesStr = if (attrEnd > cursor) { content[cursor..attrEnd].trimAscii() } else { "" }
        return Some(ParsedInlineTag(
            tagName,
            isClosing,
            isSelfClosing,
            HtmlAttributeUtils.parse(attributesStr),
            attributesStr
        ))
    }

    public static func isSafeInlineTag(tagName: String): Bool {
        return tagName == "span" || tagName == "em" || tagName == "strong" || tagName == "a" ||
            tagName == "kbd" || tagName == "samp" || tagName == "var" || tagName == "mark" ||
            tagName == "small" || tagName == "sub" || tagName == "sup" || tagName == "ins" ||
            tagName == "del" || tagName == "abbr" || tagName == "cite" || tagName == "dfn" ||
            tagName == "time" || tagName == "data" || tagName == "q" || tagName == "b" ||
            tagName == "i" || tagName == "u" || tagName == "s" || tagName == "bdi" ||
            tagName == "bdo" || tagName == "ruby" || tagName == "rt" || tagName == "rp" ||
            tagName == "wbr" || tagName == "picture" || tagName == "font" || tagName == "center" ||
            tagName == "big" || tagName == "tt" || tagName == "strike" || tagName == "br" ||
            tagName == "code" || tagName == "img"
    }

    public static func isContentProtectedTag(tagName: String): Bool {
        return tagName == "code"
    }

    private func isImplicitSelfClosing(tagName: String): Bool {
        return tagName == "br" || tagName == "wbr" || tagName == "img"
    }

    private func isSpace(byte: Byte): Bool {
        return byte == b' ' || byte == b'\t' || byte == b'\n' || byte == b'\r'
    }

    private func isTagNameByte(byte: Byte): Bool {
        return (byte >= b'a' && byte <= b'z') ||
            (byte >= b'A' && byte <= b'Z') ||
            (byte >= b'0' && byte <= b'9') ||
            byte == b'-'
    }
}

private class ParsedInlineTag {
    public ParsedInlineTag(
        public let tagName: String,
        public let isClosing: Bool,
        public let isSelfClosing: Bool,
        public let attributes: HashMap<String, String>,
        public let attributesStr: String
    ) {}
}

private class HTMLInlineSyntax {
    public HTMLInlineSyntax(public let end: Int64, public let info: ParsedInlineTag) {}
}
public class HTMLInlineNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "commonmark.html-inline" } }
    public func accepts(node: Node): Bool { return node is HTMLInlineNode }
    public func createShallow(node: Node): Node {
        let value = (node as HTMLInlineNode).getOrThrow()
        let attributes = HashMap<String, String>()
        for ((key, item) in value.attributes) { attributes[key] = item }
        return HTMLInlineNode(node.id, node.sourceSpan, value.tagName, value.tagType, node.rawContent(),
            isContentProtected: value.isContentProtected, attributes: attributes, attributesStr: value.attributesStr)
    }
}

private class HTMLInlinePairProbe <: IncrementalStatePayload {
    public HTMLInlinePairProbe(public let enabled: Bool) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "html-pair-probe:${enabled}" }
}
private class HTMLInlinePairBounds {
    public var depth: Int64 = 0
    public var start: Int64 = -1
    public var end: Int64 = -1
}
private class HTMLInlineExportProjection <: NodeExportProjection {
    public HTMLInlineExportProjection(private let pairingEnabled: Bool) {}
    public prop owner: String { get() { return "HTMLInlinePlugin" } }
    public func project(root: Node): Unit { HTMLInlineSemantics.apply(root, pairingEnabled) }
}
