package markit.plugins.commonmark.inline.entity_reference

import markit.core.inline.*
import markit.core.editing.*
import markit.core.nodes.{Node, NodeCodec, TypedNodeCodec}
import markit.plugins.standard.editing.*
import markit.core.session.ParseSession
import markit.core.source.SourceSpan

public class EntityReferenceParser <: StandardInlineFacetBase & InlineParser {
    public EntityReferenceParser() { super("EntityReferencePlugin", "commonmark.entity-reference.v1") }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(this) }
    public override func isOpeningByte(byte: Byte): Bool { return byte == b'&' }
    public override func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(EntityReferenceNode(0, SourceSpan.empty(), Named, "", ""))) { codec.register(EntityReferenceNodeCodec()) }
    }
    public override func probeEnd(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?Int64 {
        if (standardInlineEscaped(read, start)) { return None }
        return matchSyntax(read, slice, start).map({ value => value.end })
    }
    public prop name: String {
        get() {
            return "EntityReferenceParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "EntityReferencePlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 1500
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'&']
        }
    }

    private func matchSyntax(read: (Int64) -> ?Byte, slice: (Int64, Int64) -> String, start: Int64): ?EntityReferenceSyntax {
        if (read(start) != Some(b'&') || read(start + 3).isNone()) { return None }
        var end = start + 1
        while (end - start <= 32 && read(end).isSome() && read(end) != Some(b';')) { end += 1 }
        if (end - start > 32 || end == start + 1 || read(end) != Some(b';')) { return None }
        let finish = end + 1
        return classify(slice(start + 1, end)).map({ entityType => EntityReferenceSyntax(finish, entityType) })
    }
    public func tryParse(session: ParseSession, input: String, startByte: Int64, endByte: Int64, baseSpan: SourceSpan): ?InlineParseResult {
        let syntax = matchSyntax({ at: Int64 => if (at >= startByte && at < endByte) { Some(input[at]) } else { Option<Byte>.None } }, { first: Int64, last: Int64 => input[first..last] }, startByte)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let raw = input[startByte..value.end]
        let runes = InlineUtils.countRunes(input, startByte, value.end)
        let node = session.attachNode(EntityReferenceNode(session.allocateNodeId(),
            InlineUtils.spanWithRunes(baseSpan, 0, raw.size, 0, runes), value.entityType, input[startByte + 1..value.end - 1], raw))
        return Some(InlineParseResult(node, raw.size, runes))
    }
    public override func parseAttempt(context: InlineAttemptContext, start: Int64): ?InlineParseResult {
        let read = { at: Int64 => context.readByteOrEnd(at) }
        if (standardInlineEscaped(read, start)) { return None }
        let syntax = matchSyntax(read, { first: Int64, last: Int64 => context.view.sliceBytes(first, last) }, start)
        if (syntax.isNone()) { return None }; let value = syntax.getOrThrow()
        let raw = context.view.sliceBytes(start, value.end)
        let node = context.block.session.attachNode(EntityReferenceNode(context.block.session.allocateNodeId(),
            standardInlineSpan(context, start, value.end), value.entityType, context.view.sliceBytes(start + 1, value.end - 1), raw))
        standardInlineRaw(context, node, start, value.end)
        return Some(InlineParseResult(node, value.end - start, context.view.runeOffsetAtByte(value.end) - context.view.runeOffsetAtByte(start)))
    }

    private func classify(content: String): ?EntityType {
        if (isNamedEntity(content)) {
            return Some(Named)
        }
        if (content.size >= 2 && content[0] == b'#') {
            if (isDecimal(content[1..])) {
                return Some(Decimal)
            }
            if (content.size >= 3 && (content[1] == b'x' || content[1] == b'X') && isHex(content[2..])) {
                return Some(Hexadecimal)
            }
        }
        return None
    }

    private func isNamedEntity(value: String): Bool {
        return value == "amp" || value == "lt" || value == "gt" || value == "quot" ||
            value == "apos" || value == "nbsp" || value == "copy" || value == "reg" ||
            value == "trade" || value == "hellip" || value == "mdash" || value == "ndash" ||
            value == "lsquo" || value == "rsquo" || value == "ldquo" || value == "rdquo" ||
            value == "bull" || value == "middot" || value == "iexcl" || value == "cent" ||
            value == "pound" || value == "curren" || value == "yen" || value == "brvbar" ||
            value == "sect" || value == "uml" || value == "ordf" || value == "laquo" ||
            value == "not" || value == "shy" || value == "macr" || value == "deg" ||
            value == "plusmn" || value == "sup2" || value == "sup3" || value == "acute" ||
            value == "micro" || value == "para" || value == "cedil" || value == "sup1" ||
            value == "ordm" || value == "raquo" || value == "frac14" || value == "frac12" ||
            value == "frac34" || value == "iquest"
    }

    private func isDecimal(value: String): Bool {
        if (value.isEmpty()) {
            return false
        }
        for (byte in value) {
            if (byte < b'0' || byte > b'9') {
                return false
            }
        }
        return true
    }

    private func isHex(value: String): Bool {
        if (value.isEmpty()) {
            return false
        }
        for (byte in value) {
            if (!((byte >= b'0' && byte <= b'9') ||
                (byte >= b'a' && byte <= b'f') ||
                (byte >= b'A' && byte <= b'F'))) {
                return false
            }
        }
        return true
    }
}

private class EntityReferenceSyntax {
    public EntityReferenceSyntax(public let end: Int64, public let entityType: EntityType) {}
}
public class EntityReferenceNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "commonmark.entity-reference" } }
    public func accepts(node: Node): Bool { return node is EntityReferenceNode }
    public func createShallow(node: Node): Node {
        let value = (node as EntityReferenceNode).getOrThrow()
        return EntityReferenceNode(node.id, node.sourceSpan, value.entityType, value.entityValue, value.entityReference)
    }
}
