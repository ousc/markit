package markit.plugins.commonmark.block.html_block

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.RopeInlineTextView
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*
import markit.plugins.standard.block.paragraph.{ParagraphPayload, tryParseMappedParagraphUnit}
import markit.plugins.standard.block.heading.{restoreHeadingAwareSession, revokeHeadingContributions, takeHeadingPayloadUpdates}

public class HTMLBlockSyntaxState <: IncrementalStatePayload {
    public HTMLBlockSyntaxState(public let editStart!: Int64 = 0, public let editEnd!: Int64 = 0,
        public let suffix!: Bool = false) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "commonmark.htmlblock.closed.v1" }
}
public class HTMLBlockEditingFacet <: BlockEditingFacet {
    public HTMLBlockEditingFacet(private let config!: HtmlBlockConfig = HtmlBlockConfig()) {}
    public prop owner: String { get() { return "HTMLBlockPlugin" } }
    public prop grammarVersion: String { get() { return "htmlblock-v1" } }
    public prop preservesUntouchedChildEffects: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, HTMLBlockSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.syntaxContext == grammarVersion && saved.payload is HTMLBlockSyntaxState
    }
    public func rollbackEffects(context: IncrementalParserContext, _: IncrementalCheckpoint): Bool { return context.revokeOwnerEffects(owner) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.owner == owner && b.owner == owner && a.syntaxContext == grammarVersion && b.syntaxContext == grammarVersion
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func owns(node: RawSyntaxNode): Bool { return node.payload is HTMLBlockPayload }
    public func restoreSession(context: BlockEditingContext, unit: BlockRecoveryUnit): Bool { return restoreHeadingAwareSession(context, unit) }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let payload = (node.payload as HTMLBlockPayload).getOrThrow(); let saved = payload.data.recovery
        let first = context.resolve(node.startAnchor).getOrThrow(); let last = context.resolve(node.endAnchor).getOrThrow()
        var closed = true
        if (!htmlLocalBodyProves(context, payload, start, end)) {
            let lines = context.lines(first, last)
            closed = context.session.sandboxProbe({ =>
                if (lines.isEmpty()) { return false }
                let parser = HTMLBlockParser(config: config); context.session.beginLine(lines[0])
                let frame = parser.tryStart(context.session, lines[0].text)
                if (frame.isNone()) { return false }
                for (i in 1..lines.size) {
                    context.session.beginLine(lines[i])
                    let state = (frame.getOrThrow().state as HTMLBlockState).getOrThrow()
                    if (state.closed) { return true }
                    parser.continueBlock(context.session, frame.getOrThrow(), lines[i].text)
                }
                return (frame.getOrThrow().state as HTMLBlockState).getOrThrow().closed
            })
        }
        let syntax = IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            HTMLBlockSyntaxState(editStart: start, editEnd: end, suffix: !closed), syntaxContext: grammarVersion)
        return Some(BlockRecoveryUnit(owner, node.identity.nodeId, node.startAnchor,
            if (closed) { node.endAnchor } else { SourceAnchor(context.source.identity, context.source.byteLength, affinity: AnchorAffinity.After) },
            saved.session, saved.kernel, syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel), provider: Some(this)))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let tree = context.previous.getOrThrow(); let node = tree.raw(unit.nodeId).getOrThrow()
        let old = (node.payload as HTMLBlockPayload).getOrThrow(); let plan = (unit.syntax.payload as HTMLBlockSyntaxState).getOrThrow()
        if (htmlLocalBodyProves(context, old, plan.editStart, plan.editEnd)) {
            let a = standardProjectMappedRaw(old.data.raw, SourceAnchor(context.source.identity, plan.editStart, affinity: AnchorAffinity.Before), context).getOrThrow()
            let b = standardProjectMappedRaw(old.data.raw, SourceAnchor(context.source.identity, plan.editEnd, affinity: AnchorAffinity.After), context).getOrThrow()
            let inserted = RopeInlineTextView(context.source, plan.editStart, plan.editEnd)
            let raw = old.data.raw.spliceBytes(a, b, [inserted],
                context.source.identity, old.data.raw.mappingIdentity)
            let start = context.resolve(node.startAnchor).getOrThrow(); let end = context.resolve(node.endAnchor).getOrThrow()
            let span = SourceSpan(start, end, context.source.coordinateAtByte(start).getOrThrow().runeOffset,
                context.source.coordinateAtByte(end).getOrThrow().runeOffset)
            var angleDelta: Int64 = 0
            for (i in a..b) { if (old.data.raw.readByte(i) == b'<') { angleDelta -= 1 } }
            for (i in 0..inserted.byteLength) { if (inserted.readByte(i) == b'<') { angleDelta += 1 } }
            let bodyLines = old.data.bodyLines.changed(context, plan.editStart, plan.editEnd, angleDelta)
            let updates = ArrayList<BlockPayloadUpdate>(); updates.add(BlockPayloadUpdate(old.updated(raw, span, bodyLines: Some(bodyLines)), unit.nodeId))
            let shell = (old.materializeRenderShallow() as HTMLBlockNode).getOrThrow()
            if (shell.isContentProtected || !(shell.blockType == SafeBlockTag) || node.childCount == 0) {
                return BlockUnitParseResult(Node("htmlblock-raw-update"), checkpoint(context).getOrThrow(), payloadUpdates: updates.toArray())
            }
            let paragraph = htmlParagraphAt(context, node, plan.editStart, plan.editEnd)
            if (paragraph >= 0) {
                if (let Some(local) <- tryParseMappedParagraphUnit(context, tree.raw(paragraph).getOrThrow(), plan.editStart, plan.editEnd)) {
                    for (update in local.payloadUpdates) { updates.add(update) }
                    return BlockUnitParseResult(local.replacement, checkpoint(context).getOrThrow(), rawSplice: local.rawSplice,
                        payloadUpdates: updates.toArray(), reason: "HTMLBlock actual Markdown child window")
                }
            }
        }
        let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax; let first = parent.childPosition(unit.nodeId)
        let count = if (plan.suffix) { parent.childCount - first } else { 1 }
        for (i in first..first + count) { revokeHeadingContributions(context, parent.childAt(i)); revokeHTMLOwners(context, parent.childAt(i)) }
        let output = ArrayList<Node>(); kernel.setEmissionSink({ value: Node => output.add(value) })
        for (line in context.lines(context.resolve(unit.start).getOrThrow(), context.resolve(unit.end).getOrThrow())) { kernel.feed(line) }
        kernel.finish()
        return BlockUnitParseResult(Node("htmlblock-grammar-splice"), checkpoint(context).getOrThrow(),
            splice: Some(BlockChildrenEdit(parent.identity.nodeId, first, count, output.toArray())),
            payloadUpdates: takeHeadingPayloadUpdates(context), reason: "HTMLBlock marker/nesting transition")
    }
}
private func htmlLocalBodyProves(context: BlockEditingContext, payload: HTMLBlockPayload, start: Int64, end: Int64): Bool {
    let line = payload.data.bodyLines.covering(context, start, end)
    if (line.isNone()) { return false }
    let a = standardProjectMappedRaw(payload.data.raw, SourceAnchor(context.source.identity, start, affinity: AnchorAffinity.Before), context)
    let b = standardProjectMappedRaw(payload.data.raw, SourceAnchor(context.source.identity, end, affinity: AnchorAffinity.After), context)
    if (a.isNone() || b.isNone() || a.getOrThrow() > b.getOrThrow()) { return false }
    let inserted = RopeInlineTextView(context.source, start, end)
    var insertedAngle = false
    for (i in 0..inserted.byteLength) {
        let byte = inserted.readByte(i); if (byte == b'\r' || byte == b'\n') { return false }
        if (byte == b'<') { insertedAngle = true }
    }
    for (i in a.getOrThrow()..b.getOrThrow()) { if (payload.data.raw.readByte(i) == b'\n') { return false } }
    if (line.getOrThrow()[2] > 0 || insertedAngle) {
        let row = line.getOrThrow()
        let first = standardProjectMappedRaw(payload.data.raw, row[0], context)
        let last = standardProjectMappedRaw(payload.data.raw, row[1], context)
        if (first.isNone() || last.isNone() || first.getOrThrow() > a.getOrThrow() || last.getOrThrow() < b.getOrThrow()) { return false }
        let before = payload.data.raw.sliceBytes(first.getOrThrow(), last.getOrThrow())
        let after = payload.data.raw.sliceBytes(first.getOrThrow(), a.getOrThrow()) +
            inserted.sliceBytes(0, inserted.byteLength) + payload.data.raw.sliceBytes(b.getOrThrow(), last.getOrThrow())
        let shell = (payload.materializeRenderShallow() as HTMLBlockNode).getOrThrow()
        if (!HTMLBlockParser().sameNestingTransition(before, after, shell.tagName)) { return false }
    }
    let width = payload.data.endMarker.size
    let first = if (a.getOrThrow() > width) { a.getOrThrow() - width } else { 0 }
    let last = if (b.getOrThrow() + width < payload.data.raw.byteLength) { b.getOrThrow() + width } else { payload.data.raw.byteLength }
    if (!payload.data.endMarker.isEmpty()) {
        let marker = payload.data.endMarker
        if (htmlMarkerIn({ at: Int64 => payload.data.raw.readByte(at) }, first, last, marker)) { return false }
        let begin = a.getOrThrow(); let finish = b.getOrThrow()
        let delta = inserted.byteLength - (finish - begin)
        let read = { at: Int64 =>
            if (at < begin) { payload.data.raw.readByte(at) }
            else if (at < begin + inserted.byteLength) { inserted.readByte(at - begin) }
            else { payload.data.raw.readByte(at - delta) }
        }
        if (htmlMarkerIn(read, first, last + delta, marker)) { return false }
    }
    return true
}
private func htmlMarkerIn(read: (Int64) -> Byte, start: Int64, end: Int64, marker: String): Bool {
    var at = start
    while (at + marker.size <= end) {
        var i: Int64 = 0
        while (i < marker.size && read(at + i) == marker[i]) { i += 1 }
        if (i == marker.size) { return true }; at += 1
    }
    return false
}
private func htmlParagraphAt(context: BlockEditingContext, root: RawSyntaxNode, start: Int64, end: Int64): Int64 {
    for (child in root.overlappingChildren(start, end, { anchor => context.resolve(anchor) })) {
        if (child.payload is ParagraphPayload) { return child.identity.nodeId }
        if (child.payload is StandardMappedRecoveryCarrier) { continue }
        if (let typed: TypedSyntaxPayload <- child.payload) {
            if (typed.materializeShallow() is StandardMappedRecoveryCarrier) { continue }
        }
        let nested = htmlParagraphAt(context, child, start, end); if (nested >= 0) { return nested }
    }
    return -1
}
private func revokeHTMLOwners(context: BlockEditingContext, node: RawSyntaxNode): Unit {
    context.effects.revokeOwner(node.identity.nodeId)
    for (i in 0..node.childCount) { revokeHTMLOwners(context, node.childAt(i)) }
}
