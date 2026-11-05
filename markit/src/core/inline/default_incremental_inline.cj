package markit.core.inline

import std.collection.ArrayList
import markit.core.editing.*
import markit.core.source.SourceSpan

private let inlineFacetProbe = IncrementalParseRequest<?InlineEditingFacet>({ => None },
    { facet: IncrementalParserFacet => facet as InlineEditingFacet })

internal func declaredInlineImplementation(parser: InlineParser): ?InlineEditingFacet {
    return parser.parseIncremental(inlineFacetProbe)
}

private class DefaultInlineState <: IncrementalStatePayload {
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "original-inline-parser" }
}

internal class DefaultInlineImplementation <: InlineEditingFacet {
    public DefaultInlineImplementation(private let parser: InlineParser) {}
    public prop owner: String { get() { return parser.ownerPlugin } }
    public prop grammarVersion: String { get() { return "original:${parser.name}:${parser.priority}" } }
    public prop hasStateCodec: Bool { get() { return true } }
    public prop hasEffectRollback: Bool { get() { return true } }
    public prop hasReadEvidence: Bool { get() { return true } }
    public prop hasNodeCodec: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, DefaultInlineState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.payload is DefaultInlineState
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool { return restore(context, saved) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.owner == owner && b.owner == owner && a.payload is DefaultInlineState && b.payload is DefaultInlineState
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func leftContext(_: InlineAttemptContext, _: Int64): String { return grammarVersion }
    public func rightContext(_: InlineAttemptContext, _: Int64): String { return grammarVersion }
    public func parseAttempt(context: InlineAttemptContext, startByte: Int64): ?InlineParseResult {
        // This is the original parser invocation, including its complete input.
        // The observed view records the full read; no local proof is invented.
        let text = context.view.sliceBytes(0, context.view.byteLength)
        if (InlineUtils.isEscaped(text, startByte, 0)) { return None }
        let a = context.block.resolve(context.view.mapByte(startByte, AnchorAffinity.After).getOrThrow()).getOrThrow()
        let b = context.block.resolve(context.view.mapByte(context.view.byteLength, AnchorAffinity.Before).getOrThrow()).getOrThrow()
        let span = SourceSpan(a, b, context.block.source.coordinateAtByte(a).getOrThrow().runeOffset,
            context.block.source.coordinateAtByte(b).getOrThrow().runeOffset)
        return parser.tryParse(context.block.session, text, startByte, text.size, span)
    }
    public func recoverWindow(context: InlineRecoveryContext): ?InlineRecoveryWindow {
        var complete = !context.attempts.isEmpty()
        for (at in context.change.startByte..context.change.newEndByte) {
            if (parser.startBytes.contains(context.current.readByte(at))) { complete = true; break }
        }
        return Some(if (complete) {
            InlineRecoveryWindow(0, context.previous.byteLength, context.current.byteLength,
                "Original inline parser full input", grammarVersion)
        } else {
            InlineRecoveryWindow(context.change.startByte, context.change.oldEndByte, context.change.newEndByte,
                "No original parser candidate or observed read changed", grammarVersion)
        })
    }
}
