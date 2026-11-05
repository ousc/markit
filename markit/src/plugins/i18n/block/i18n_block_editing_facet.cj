package markit.plugins.i18n.block

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.{RopeInlineTextView, MappedInlineTextView}
import markit.core.nodes.*
import markit.core.document.PersistentDocumentVersion
import markit.core.session.OwnedEffectSnapshot
import markit.core.source.SourceSpan
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.standard.editing.*
import markit.plugins.standard.block.paragraph.{ParagraphPayload, tryParseMappedParagraphUnit}
import markit.plugins.standard.block.heading.{restoreHeadingAwareSession, revokeHeadingContributions, takeHeadingPayloadUpdates}

public class I18nBlockSyntaxState <: IncrementalStatePayload {
    public I18nBlockSyntaxState(public let start!: Int64 = 0, public let end!: Int64 = 0,
        public let suffix!: Bool = false) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "i18n.block.closed.v1" }
}
public class I18nBlockEditingFacet <: BlockEditingFacet {
    public I18nBlockEditingFacet(private let config!: I18nConfig = I18nConfig(),
        private let projectionFactory!: ?(PersistentDocumentVersion, ?NodeExportProjection, Array<Int64>) -> NodeExportProjection = None) {}
    public prop owner: String { get() { return "I18nPlugin" } }
    public prop grammarVersion: String { get() { return "i18n.block.v1" } }
    public prop preservesUntouchedChildEffects: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            I18nBlockSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.syntaxContext == grammarVersion && saved.payload is I18nBlockSyntaxState
    }
    public func rollbackEffects(context: IncrementalParserContext, _: IncrementalCheckpoint): Bool { return context.revokeOwnerEffects(owner) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.owner == owner && b.owner == owner && a.syntaxContext == grammarVersion && b.syntaxContext == grammarVersion
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func captureExportProjection(tree: PersistentDocumentVersion, _: OwnedEffectSnapshot,
        _: Array<String>, previous: ?NodeExportProjection, changedNodeIds: Array<Int64>): ?NodeExportProjection {
        return projectionFactory.map({ factory => factory(tree, previous, changedNodeIds) })
    }
    public func owns(node: RawSyntaxNode): Bool { return node.payload is I18nBlockPayload }
    public func restoreSession(context: BlockEditingContext, unit: BlockRecoveryUnit): Bool { return restoreHeadingAwareSession(context, unit) }
    public func recoverGap(context: BlockEditingContext, start: Int64, end: Int64): ?BlockRecoveryUnit {
        let tree = context.previous.getOrThrow()
        if (let Some(windows) <- currentI18nWindows(context)) {
            if (let Some(id) <- windows.ownerAt(start, end, { anchor: SourceAnchor => context.resolve(anchor) })) {
                if (let Some(node) <- tree.raw(id)) { return recover(context, node, start, end) }
            }
        }
        return None
    }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let payload = (node.payload as I18nBlockPayload).getOrThrow(); let saved = payload.data.recovery
        let begin = payload.data.deepPrefixStart ?? node.startAnchor
        let first = context.resolve(begin).getOrThrow()
        var finish = payload.data.deepFallbackEnd ?? node.endAnchor
        var last = context.resolve(finish).getOrThrow()
        if (end > last) {
            var rounded = end
            let position = context.source.coordinateAtByte(end).getOrThrow()
            if (position.line < 0) { rounded = end + 1 }
            else {
                let line = context.source.lineAt(position.line).getOrThrow()
                if (line.startByte != end) { rounded = line.startByte + line.content.size + line.lineEnding.size }
            }
            finish = SourceAnchor(context.source.identity, rounded, affinity: AnchorAffinity.After); last = rounded
        }
        var closed = true
        if (first != last && !i18nLocalBody(context, payload, start, end)) {
            let probeEnd = last
            let opening = context.resolve(node.startAnchor).getOrThrow()
            closed = context.session.sandboxProbe({ =>
                let lines = context.lines(opening, probeEnd)
                if (lines.isEmpty()) { return false }
                let parser = I18nBlockParser(config: config); context.session.beginLine(lines[0])
                let frame = parser.tryStart(context.session, lines[0].text)
                if (frame.isNone()) { return false }
                for (i in 1..lines.size) {
                    context.session.beginLine(lines[i]); parser.continueBlock(context.session, frame.getOrThrow(), lines[i].text)
                    if ((frame.getOrThrow().state as I18nBlockState).getOrThrow().closed) { return true }
                }
                return false
            })
        }
        let syntax = IncrementalCheckpoint(context.documentId, owner, saved.syntax.sourceVersion,
            I18nBlockSyntaxState(start: start, end: end, suffix: !closed), syntaxContext: grammarVersion)
        return Some(BlockRecoveryUnit(owner, node.identity.nodeId, begin,
            if (closed) { finish } else { SourceAnchor(context.source.identity, context.source.byteLength, affinity: AnchorAffinity.After) },
            saved.session, saved.kernel, syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel), provider: Some(this)))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let tree = context.previous.getOrThrow(); let node = tree.raw(unit.nodeId).getOrThrow()
        let old = (node.payload as I18nBlockPayload).getOrThrow(); let plan = (unit.syntax.payload as I18nBlockSyntaxState).getOrThrow()
        let firstByte = context.resolve(unit.start).getOrThrow(); let lastByte = context.resolve(unit.end).getOrThrow()
        if (firstByte < lastByte && i18nLocalBody(context, old, plan.start, plan.end)) {
            let paragraph = i18nParagraphAt(context, node, plan.start, plan.end)
            if (paragraph >= 0) {
                if (let Some(local) <- tryParseMappedParagraphUnit(context, tree.raw(paragraph).getOrThrow(), plan.start, plan.end)) {
                    let raw = i18nSpliceView(context, old.data.raw, plan.start, plan.end)
                    let body = i18nSpliceView(context, old.data.body, plan.start, plan.end)
                    let span = SourceSpan(firstByte, lastByte, context.source.coordinateAtByte(firstByte).getOrThrow().runeOffset,
                        context.source.coordinateAtByte(lastByte).getOrThrow().runeOffset)
                    let updates = ArrayList<BlockPayloadUpdate>(); updates.add(BlockPayloadUpdate(old.updated(raw, body, span), unit.nodeId))
                    for (update in local.payloadUpdates) { updates.add(update) }
                    return BlockUnitParseResult(local.replacement, checkpoint(context).getOrThrow(),
                        rawSplice: local.rawSplice, payloadUpdates: updates.toArray(), reason: "I18n actual mapped paragraph window")
                }
            }
        }
        let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax; var first = parent.childPosition(unit.nodeId)
        if (old.data.deepPrefixStart.isSome()) {
            while (first > 0 && context.resolve(parent.childAt(first - 1).startAnchor).getOrThrow() >= firstByte) { first -= 1 }
        }
        var count: Int64 = 1
        if (plan.suffix) { count = parent.childCount - first }
        else {
            while (first + count < parent.childCount &&
                context.resolve(parent.childAt(first + count).startAnchor).getOrThrow() < lastByte) { count += 1 }
        }
        for (i in first..first + count) { revokeHeadingContributions(context, parent.childAt(i)); i18nRevokeOwners(context, parent.childAt(i)) }
        let output = ArrayList<Node>(); kernel.setEmissionSink({ value: Node => output.add(value) })
        if (firstByte < lastByte) { for (line in context.lines(firstByte, lastByte)) { kernel.feed(line) } }
        kernel.finish()
        var required = lastByte
        for (value in output) {
            if (let Some(data) <- i18nBlockData(value)) {
                if (let Some(anchor) <- data.deepFallbackEnd) {
                    let end = context.resolve(anchor).getOrThrow(); if (end > required) { required = end }
                }
            }
        }
        if (required > lastByte) {
            context.writeState("i18n.recovery.end", I18nRecoveryEnd(required))
            return BlockUnitParseResult(Node("i18n-window-expansion"), checkpoint(context).getOrThrow(),
                converged: false, reason: "I18n actual conditional grammar window extended")
        }
        let updates = ArrayList<BlockPayloadUpdate>()
        for (update in takeHeadingPayloadUpdates(context)) {
            var current = update.nodeId; var cursor = tree.parentOf(current); var survives = true
            while (let Some(ancestor) <- cursor) {
                if (ancestor.syntax.identity.nodeId == parent.identity.nodeId) {
                    let position = parent.childPosition(current); survives = position < first || position >= first + count; break
                }
                current = ancestor.syntax.identity.nodeId; cursor = ancestor.parent()
            }
            if (survives) { updates.add(update) }
        }
        let windows = currentI18nWindows(context) ?? I18nConditionalWindows()
        let firstChanged = first
        let removed = Array<Int64>(count, { at => parent.childAt(firstChanged + at).identity.nodeId })
        context.writeState("i18n.conditional.index", windows.changed(removed, output.toArray(),
            { anchor: SourceAnchor => context.resolve(anchor) }))
        return BlockUnitParseResult(Node("i18n-grammar-splice"), checkpoint(context).getOrThrow(),
            splice: Some(BlockChildrenEdit(parent.identity.nodeId, first, count, output.toArray())),
            payloadUpdates: updates.toArray(), reason: "I18n original marker/closing grammar transition")
    }
    public func expandRecovery(context: BlockEditingContext, unit: BlockRecoveryUnit, _: String): ?BlockRecoveryUnit {
        if (let Some(value) <- context.readState("i18n.recovery.end")) {
            if (let next: I18nRecoveryEnd <- value) {
                if (next.endByte > context.resolve(unit.end).getOrThrow()) {
                    return Some(BlockRecoveryUnit(unit.owner, unit.nodeId, unit.start,
                        SourceAnchor(context.source.identity, next.endByte, affinity: AnchorAffinity.After),
                        unit.session, unit.kernel, unit.syntax, mappingVersion: unit.mappingVersion,
                        nestedContext: unit.nestedContext, expectedExit: unit.expectedExit,
                        expectedKernel: unit.expectedKernel, provider: Some(this)))
                }
            }
        }
        return None
    }
}
private func currentI18nWindows(context: BlockEditingContext): ?I18nConditionalWindows {
    if (let Some(payload) <- context.readState("i18n.conditional.index")) {
        if (let windows: I18nConditionalWindows <- payload) { return Some(windows) }
    }
    if (let Some(projection) <- context.baseExportProjection("I18nPlugin")) {
        if (let lookup: I18nConditionalRecoveryLookup <- projection) { return Some(lookup.conditionalWindows) }
    }
    return None
}
private class I18nRecoveryEnd <: IncrementalStatePayload {
    public I18nRecoveryEnd(public let endByte: Int64) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "i18n.recovery.end:${endByte}" }
}
private func i18nLocalBody(context: BlockEditingContext, payload: I18nBlockPayload, start: Int64, end: Int64): Bool {
    // Both real grammar alternatives belong to this physical source region.
    // Recompute this conditional region when its own source changes; ordinary
    // nonconditional translation paragraphs keep the existing local path.
    if (payload.data.hasDeepFallback) { return false }
    let a = standardProjectMappedRaw(payload.data.body, SourceAnchor(context.source.identity, start, affinity: AnchorAffinity.Before), context)
    let b = standardProjectMappedRaw(payload.data.body, SourceAnchor(context.source.identity, end, affinity: AnchorAffinity.After), context)
    if (a.isNone() || b.isNone() || a.getOrThrow() > b.getOrThrow()) { return false }
    for (i in a.getOrThrow()..b.getOrThrow()) {
        let byte = payload.data.body.readByte(i); if (byte == b':' || byte == b'\n' || byte == b'\r') { return false }
    }
    let inserted = RopeInlineTextView(context.source, start, end)
    for (i in 0..inserted.byteLength) {
        let byte = inserted.readByte(i); if (byte == b':' || byte == b'\n' || byte == b'\r') { return false }
    }
    return true
}
private func i18nSpliceView(context: BlockEditingContext, view: MappedInlineTextView,
    start: Int64, end: Int64): MappedInlineTextView {
    let a = standardProjectMappedRaw(view, SourceAnchor(context.source.identity, start, affinity: AnchorAffinity.Before), context).getOrThrow()
    let b = standardProjectMappedRaw(view, SourceAnchor(context.source.identity, end, affinity: AnchorAffinity.After), context).getOrThrow()
    return view.spliceBytes(a, b, [RopeInlineTextView(context.source, start, end)], context.source.identity, view.mappingIdentity)
}
private func i18nParagraphAt(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): Int64 {
    for (child in node.overlappingChildren(start, end, { anchor => context.resolve(anchor) })) {
        if (child.payload is ParagraphPayload) { return child.identity.nodeId }
        if (child.payload is StandardMappedRecoveryCarrier) { continue }
        if (let typed: TypedSyntaxPayload <- child.payload) { if (typed.materializeShallow() is StandardMappedRecoveryCarrier) { continue } }
        let found = i18nParagraphAt(context, child, start, end); if (found >= 0) { return found }
    }
    return -1
}
private func i18nRevokeOwners(context: BlockEditingContext, node: RawSyntaxNode): Unit {
    context.effects.revokeOwner(node.identity.nodeId)
    for (i in 0..node.childCount) { i18nRevokeOwners(context, node.childAt(i)) }
}
