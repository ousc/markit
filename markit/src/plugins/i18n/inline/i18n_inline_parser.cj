package markit.plugins.i18n.inline

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.i18n.nodes.{I18nInlineNode, UniversalInlineNode}
import markit.plugins.standard.editing.*

public class I18nInlineParser <: StandardInlineFacetBase & InlineParser & StandardInlineChildConsumer {
    private var childFactory: ?() -> InlineEditingSession = None
    private let childCodec = NodeCodec()
    public I18nInlineParser() { super("I18nPlugin", "i18n.inline.v1"); childCodec.register(I18nInlineNodeCodec()) }
    public prop name: String { get() { return "I18nInlineParser" } }
    public prop ownerPlugin: String { get() { return "I18nPlugin" } }
    public prop priority: Int64 { get() { return 450 } }
    public prop startBytes: Array<Byte> { get() { return [b':'] } }
    public prop hasEditingChildren: Bool { get() { return childFactory.isSome() } }
    public func configureEditingChildren(factory: () -> InlineEditingSession): Unit {
        if (childFactory.isSome()) { throw IllegalArgumentException("I18n inline children already configured") }
        childFactory = Some(factory)
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(UniversalInlineNode(0, SourceSpan.empty(), "", ""))) { codec.register(I18nInlineNodeCodec()) }
    }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b':' }
    public override func probeEnd(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchI18nInline(read, slice, start).map({ value => value.end })
    }
    private func createNode(session: ParseSession, span: SourceSpan, syntax: I18nInlineSyntax,
        content: String, raw: String): Node {
        return if (syntax.languageId.isEmpty()) {
            session.attachNode(UniversalInlineNode(session.allocateNodeId(), span, content, raw))
        } else {
            session.attachNode(I18nInlineNode(session.allocateNodeId(), span, syntax.languageId, content, raw))
        }
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let found = matchI18nInline({ at: Int64 =>
            if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None }
        }, { a: Int64, b: Int64 => input[a..b] }, startByte)
        if (found.isNone()) { return None }; let value = found.getOrThrow()
        let consumed = value.end - startByte; let runes = InlineUtils.countRunes(input, startByte, value.end)
        let content = input[value.bodyStart..value.bodyEnd]
        let node = createNode(session, InlineUtils.spanWithRunes(baseSpan, 0, consumed, 0, runes), value, content, input[startByte..value.end])
        if (!content.isEmpty()) {
            let firstRune = InlineUtils.countRunes(input, startByte, value.bodyStart)
            session.appendInlineChildrenRange(node, input, value.bodyStart, value.bodyEnd,
                InlineUtils.spanWithRunes(baseSpan, value.bodyStart - startByte, value.bodyEnd - startByte,
                    firstRune, firstRune + InlineUtils.countRunes(content)))
        }
        return Some(InlineParseResult(node, consumed, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let found = matchI18nInline(read, { a: Int64, b: Int64 => context.view.sliceBytes(a, b) }, start)
        if (found.isNone()) { return None }; let value = found.getOrThrow()
        let content = context.view.sliceBytes(value.bodyStart, value.bodyEnd)
        let raw = context.view.sliceBytes(start, value.end)
        let node = createNode(context.block.session, standardInlineSpan(context, start, value.end), value, content, raw)
        standardInlineRaw(context, node, start, value.end)
        if (!content.isEmpty()) {
            if (let Some(factory) <- childFactory) {
                return Some(standardInlineWithChildren(context, node, start, value.end, value.bodyStart, value.bodyEnd, factory, childCodec))
            }
            context.block.session.appendInlineChildren(node, content, standardInlineSpan(context, value.bodyStart, value.bodyEnd))
        }
        return Some(InlineParseResult(node, value.end - start,
            context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }
}

public class I18nInlineNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "i18n.inline" } }
    public func accepts(node: Node): Bool { return node is I18nInlineNode || node is UniversalInlineNode }
    public func createShallow(node: Node): Node {
        if (let value: I18nInlineNode <- node) {
            return I18nInlineNode(node.id, node.sourceSpan, value.languageId, value.content, value.originalSyntax)
        }
        let value = (node as UniversalInlineNode).getOrThrow()
        return UniversalInlineNode(node.id, node.sourceSpan, value.content, value.originalSyntax)
    }
}
