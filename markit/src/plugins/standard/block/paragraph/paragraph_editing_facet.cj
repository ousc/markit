package markit.plugins.standard.block.paragraph

import std.collection.{ArrayList, HashSet}
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*
import markit.plugins.standard.block.heading.takeHeadingPayloadUpdates

class ParagraphShellPayload <: SyntaxNodePayload {
    public prop codecId: String { get() { return "standard.paragraph.inline-owner" } }
    public func clonePayload(): SyntaxNodePayload { return this }
}
class ParagraphSyntaxState <: IncrementalStatePayload {
    public ParagraphSyntaxState(public let editStart!: Int64 = -1, public let editEnd!: Int64 = -1) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "standard.paragraph.v1" }
}

// Used by a mapped block provider after it has proved its prefixes unchanged.
// The old view already contains that provider's physical mapping. Only the
// actual inserted/deleted bytes are exported or counted on the ordinary path.
public func tryParseMappedParagraphUnit(context: BlockEditingContext, childRaw: RawSyntaxNode,
    editStart: Int64, editEnd: Int64, inlineFirstLineStart!: ?SourceAnchor = None): ?BlockUnitParseResult {
    let optional = childRaw.payload as ParagraphPayload
    if (optional.isNone()) { return None }; let old = optional.getOrThrow()
    // A list item's actual first-line builder invokes only inline grammar.
    // Its immutable content anchor establishes that scope; edits on later
    // physical lines retain the ordinary registered-block boundary check.
    let inlineFirstLine = if (let Some(origin) <- inlineFirstLineStart) {
        if (let Some(first) <- context.resolve(origin)) {
            editStart >= first && context.source.coordinateAtByte(first).getOrThrow().line ==
                context.source.coordinateAtByte(editStart).getOrThrow().line
        } else { false }
    } else { false }
    if (!inlineFirstLine && !old.boundary.proves(context, old.view, editStart)) { return None }
    let startAnchor = SourceAnchor(context.source.identity, editStart, affinity: AnchorAffinity.Before)
    let endAnchor = SourceAnchor(context.source.identity, editEnd, affinity: AnchorAffinity.After)
    let a = old.plan.literal.projectRaw(old.view, startAnchor, context)
    let b = old.plan.literal.projectRaw(old.view, endAnchor, context)
    if (a.isNone() || b.isNone()) { return None }
    let start = a.getOrThrow(); let end = b.getOrThrow()
    if (start < 0 || end < start || end > old.contentEnd) { return None }
    let inserted = RopeInlineTextView(context.source, editStart, editEnd)
    // Newlines change block/normalization boundaries and belong to the real
    // enclosing grammar, rather than this literal-coordinate proof.
    for (i in 0..inserted.byteLength) { if (inserted.readByte(i) == b'\n' || inserted.readByte(i) == b'\r') { return None } }
    for (i in start..end) { if (old.view.readByte(i) == b'\n') { return None } }
    let mapped = old.view.mapped.spliceBytes(start, end, [inserted], context.source.identity, old.view.mappingIdentity)
    let escapes = old.view.escapeCount - paragraphEscapeCount(old.view, start, end) +
        paragraphEscapeCount(inserted, 0, inserted.byteLength)
    let change = InlineEditChange(start, end, start + inserted.byteLength)
    var rawMapped: ?MappedInlineTextView = None
    if (let Some(raw) <- old.rawMappedView) {
        let rawStart = standardProjectMappedRaw(raw, startAnchor, context)
        let rawEnd = standardProjectMappedRaw(raw, endAnchor, context)
        if (rawStart.isNone() || rawEnd.isNone() || rawEnd.getOrThrow() < rawStart.getOrThrow()) { return None }
        rawMapped = Some(raw.spliceBytes(rawStart.getOrThrow(), rawEnd.getOrThrow(), [inserted], context.source.identity, raw.mappingIdentity))
    }
    let view = old.view.updated(mapped, escapes, change, context)
    context.enterOwner(childRaw.identity.nodeId, "ParagraphPlugin")
    let snapshot = withStandardParagraphRawProof(context, view, { => old.engine.prepare(old.snapshot, context, view, change) })
    let rawStart = context.resolve(childRaw.startAnchor).getOrThrow()
    let rawEnd = context.resolve(childRaw.endAnchor).getOrThrow()
    let span = SourceSpan(rawStart, rawEnd, context.source.coordinateAtByte(rawStart).getOrThrow().runeOffset,
        context.source.coordinateAtByte(rawEnd).getOrThrow().runeOffset)
    let payload = old.updated(view, context.source, snapshot, span, old.contentEnd + inserted.byteLength - (end - start), rawMappedView: rawMapped)
    let exit = ParagraphEditingFacet().checkpoint(context).getOrThrow()
    return Some(BlockUnitParseResult(Node("paragraph-payload-update"), exit,
        rawSplice: Some(snapshot.childrenEdit), payloadUpdates: [BlockPayloadUpdate(payload, childRaw.identity.nodeId)]))
}

public class ParagraphEditingFacet <: BlockEditingFacet {
    public prop owner: String { get() { return "ParagraphPlugin" } }
    public prop grammarVersion: String { get() { return "standard.paragraph.v1" } }
    public prop hasStateCodec: Bool { get() { return true } }
    public prop hasEffectRollback: Bool { get() { return true } }
    public prop hasReadEvidence: Bool { get() { return true } }
    public prop hasNodeCodec: Bool { get() { return true } }
    public prop preservesUntouchedChildEffects: Bool { get() { return true } }
    public prop preservesUnchangedSemanticReads: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            ParagraphSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.payload is ParagraphSyntaxState &&
            saved.syntaxContext == grammarVersion
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool { return restore(context, saved) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.owner == owner && b.owner == owner && a.syntaxContext == grammarVersion && b.syntaxContext == grammarVersion
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func owns(node: RawSyntaxNode): Bool { return node.payload is ParagraphPayload }
    public func restoreSession(_: BlockEditingContext, _: BlockRecoveryUnit): Bool {
        // Normal inline edits use the saved immutable child snapshot plus the
        // current transaction state, and never restore/copy old SourceLines.
        return true
    }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let payload = (node.payload as ParagraphPayload).getOrThrow()
        let syntax = IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            ParagraphSyntaxState(editStart: start, editEnd: end), syntaxContext: grammarVersion)
        return Some(BlockRecoveryUnit(owner, node.identity.nodeId, node.startAnchor, node.endAnchor,
            payload.recovery.session, payload.recovery.kernel, syntax,
            expectedExit: Some(payload.recovery.expectedExit), expectedKernel: Some(payload.recovery.expectedKernel)))
    }
    public func recoverGap(context: BlockEditingContext, start: Int64, end: Int64): ?BlockRecoveryUnit {
        let tree = context.previous.getOrThrow()
        var selected: ?RawSyntaxNode = None; var depth: Int64 = -1
        for (container in tree.nodesInByteRange(start, end)) {
            var low: Int64 = 0; var high = container.childCount
            while (low < high) {
                let middle = low + (high - low) / 2
                if (context.resolve(container.childAt(middle).startAnchor).getOrThrow() < start) { low = middle + 1 }
                else { high = middle }
            }
            if (low == 0) { continue }
            if (low < container.childCount) {
                let following = container.childAt(low)
                // A fully deleted owner has collapsed onto its successor.
                // Its own provider must revoke it, rather than interpreting
                // the preceding paragraph as damaged whitespace.
                if (context.resolve(following.startAnchor).getOrThrow() == start &&
                    context.resolve(following.endAnchor).getOrThrow() == start) { continue }
            }
            let preceding = container.childAt(low - 1)
            if (!(preceding.payload is ParagraphPayload) || context.resolve(preceding.endAnchor).getOrThrow() > start) { continue }
            if (low < container.childCount) {
                let followingStart = context.resolve(container.childAt(low).startAnchor).getOrThrow()
                let originalStart = tree.resolveAtVersion(container.childAt(low).startAnchor, context.baseSourceVersion).getOrThrow()
                let damageEnd = tree.resolveAtVersion(SourceAnchor(context.source.identity, end,
                    affinity: AnchorAffinity.After), context.baseSourceVersion).getOrThrow()
                let row = context.source.coordinateAtByte(followingStart).getOrThrow().line
                if (start >= followingStart && damageEnd > originalStart && row > 0) {
                    let separator = context.source.lineAt(row - 1).getOrThrow()
                    // Damage inside the following unit cannot change a
                    // preceding Paragraph across an untouched blank line.
                    if (separator.startByte >= context.resolve(preceding.endAnchor).getOrThrow() &&
                        separator.content.trimAscii().isEmpty()) { continue }
                }
            }
            let level = tree.pathTo(preceding.identity.nodeId).size
            if (level > depth) { selected = Some(preceding); depth = level }
        }
        if (selected.isNone()) { return None }
        let unit = recover(context, selected.getOrThrow(), start, end).getOrThrow()
        if (unit.owner != owner) { return Some(unit) }
        let limit = if (end > context.resolve(unit.end).getOrThrow()) { end } else { context.resolve(unit.end).getOrThrow() }
        return Some(BlockRecoveryUnit(owner, unit.nodeId, unit.start,
            SourceAnchor(context.source.identity, limit, affinity: AnchorAffinity.After), unit.session, unit.kernel, unit.syntax,
            expectedExit: unit.expectedExit, expectedKernel: unit.expectedKernel))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let state = (unit.syntax.payload as ParagraphSyntaxState).getOrThrow()
        let node = context.previous.getOrThrow().raw(unit.nodeId).getOrThrow()
        if (let Some(result) <- tryParseMappedParagraphUnit(context, node, state.editStart, state.editEnd)) { return result }
        let previous = (node.payload as ParagraphPayload).getOrThrow()
        let allocationFloor = context.session.nextNodeId
        if (!context.session.restoreEditingCheckpoint(previous.recovery.session,
            remapLine: Some({ line, pending => context.remapRawLine(line, previous.recovery.syntax.sourceVersion, pending) }))) {
            throw IllegalArgumentException("Paragraph structural recovery checkpoint unavailable")
        }
        context.session.setNextNodeIdForEditing(allocationFloor)
        context.session.lineIndex.bindEditableSource(context.source)
        let tree = context.previous.getOrThrow(); let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax
        let entryIndented = context.session.allowDeepIndentedBlockStart()
        let parsed = ArrayList<Node>(); kernel.setEmissionSink({ value: Node => parsed.add(value) })
        let start = context.resolve(unit.start).getOrThrow(); let end = context.resolve(unit.end).getOrThrow()
        let suffix = context.resolve(SourceAnchor(node.startAnchor.source, node.startAnchor.byteOffset,
            affinity: AnchorAffinity.After)).getOrThrow()
        let originalStart = tree.resolveAtVersion(node.startAnchor, context.baseSourceVersion).getOrThrow()
        let damageStart = tree.resolveAtVersion(SourceAnchor(context.source.identity, state.editStart,
            affinity: AnchorAffinity.Before), context.baseSourceVersion).getOrThrow()
        let damageEnd = tree.resolveAtVersion(SourceAnchor(context.source.identity, state.editEnd,
            affinity: AnchorAffinity.After), context.baseSourceVersion).getOrThrow()
        let prefixCandidate = parent.identity.nodeId == tree.root.identity.nodeId && unit.nestedContext.isEmpty() &&
            start == state.editStart && start < suffix && suffix == state.editEnd &&
            damageStart == originalStart && damageEnd == originalStart &&
            context.source.coordinateAtByte(suffix).getOrThrow().utf16Column == 0 && !previous.recovery.kernel.hasOpenFrame
        var prefixOnly = false
        let limit = if (state.editEnd > end) { state.editEnd } else { end }
        var consumed = start
        if (start < limit) {
            var lineIndex = context.source.coordinateAtByte(start).getOrThrow().line
            while (lineIndex < context.source.lineCount) {
                let line = context.session.lineIndex.lineAt(lineIndex)
                kernel.feed(line); lineIndex += 1
                // feed consumed the physical line ending as well. A blank
                // separator may close the pending unit exactly at the next
                // untouched owner's first byte.
                consumed = context.source.byteAtLineColumn(lineIndex, 0) ?? context.source.byteLength
                if (prefixCandidate && consumed == suffix && kernel.activeFrame.isNone() && context.session.pendingParagraphLines.isEmpty() &&
                    kernel.checkpoint().syntaxEquivalent(previous.recovery.kernel) &&
                    context.session.allowDeepIndentedBlockStart() == entryIndented) {
                    prefixOnly = true; break
                }
                if (consumed >= limit && kernel.activeFrame.isNone() && context.session.pendingParagraphLines.isEmpty()) { break }
            }
        }
        kernel.finish()
        let position = parent.childPosition(unit.nodeId); var count: Int64 = 1
        if (prefixOnly) {
            return BlockUnitParseResult(Node("paragraph-prefix-splice"), checkpoint(context).getOrThrow(),
                splice: Some(BlockChildrenEdit(parent.identity.nodeId, position, 0, parsed.toArray())),
                payloadUpdates: paragraphStructuralUpdates(context, parent, position, 0,
                    standardRetainedBoundaryUpdates(context, node, start, suffix)))
        }
        while (position + count < parent.childCount) {
            let following = parent.childAt(position + count)
            // At an insertion boundary, After addresses the old following
            // content rather than the inserted prefix before it.
            let a = context.resolve(SourceAnchor(following.startAnchor.source, following.startAnchor.byteOffset,
                affinity: AnchorAffinity.After)).getOrThrow()
            let b = context.resolve(following.endAnchor).getOrThrow()
            if (a < consumed || a == consumed && b == a && a <= limit) { count += 1 } else { break }
        }
        var anchors: Array<BlockPayloadUpdate> = []
        if (position + count < parent.childCount) {
            let following = parent.childAt(position + count)
            let after = context.resolve(SourceAnchor(following.startAnchor.source, following.startAnchor.byteOffset,
                affinity: AnchorAffinity.After)).getOrThrow()
            let before = context.resolve(following.startAnchor).getOrThrow()
            if (after == consumed && before < after) {
                anchors = standardRetainedBoundaryUpdates(context, following, before, after)
            }
        }
        return BlockUnitParseResult(Node("paragraph-structural-splice"), checkpoint(context).getOrThrow(),
            splice: Some(BlockChildrenEdit(parent.identity.nodeId, position, count, parsed.toArray())),
            payloadUpdates: paragraphStructuralUpdates(context, parent, position, count, anchors))
    }
    public func replaySemantic(context: BlockEditingContext, node: RawSyntaxNode): Unit {}
    public func replaySemanticResult(context: BlockEditingContext, node: RawSyntaxNode): ?BlockUnitParseResult {
        let old = (node.payload as ParagraphPayload).getOrThrow()
        let view = old.view.rebased(old.view.mapped.spliceBytes(0, 0, [], context.source.identity, old.view.mappingIdentity))
        context.enterOwner(node.identity.nodeId, owner)
        let snapshot = withStandardParagraphRawProof(context, view, { => old.engine.replaySemantic(old.snapshot, context, view, context.invalidatedKeys) })
        let start = context.resolve(node.startAnchor).getOrThrow(); let end = context.resolve(node.endAnchor).getOrThrow()
        let span = SourceSpan(start, end, context.source.coordinateAtByte(start).getOrThrow().runeOffset,
            context.source.coordinateAtByte(end).getOrThrow().runeOffset)
        let payload = old.updated(view, context.source, snapshot, span, old.contentEnd)
        return Some(BlockUnitParseResult(Node("paragraph-semantic-update"), checkpoint(context).getOrThrow(),
            rawSplice: Some(snapshot.childrenEdit), payloadUpdates: [BlockPayloadUpdate(payload, node.identity.nodeId)]))
    }
}

// Apply retained boundary wrappers before final semantic headers; discarded
// splice owners cannot receive updates after their syntax has been removed.
private func paragraphStructuralUpdates(context: BlockEditingContext, parent: RawSyntaxNode,
    position: Int64, count: Int64, anchors: Array<BlockPayloadUpdate>): Array<BlockPayloadUpdate> {
    let updates = ArrayList<BlockPayloadUpdate>()
    for (update in anchors) { updates.add(update) }
    let tree = context.previous.getOrThrow()
    for (update in takeHeadingPayloadUpdates(context)) {
        var cursor = Some(update.nodeId); let visited = HashSet<Int64>(); var removed = false
        while (let Some(id) <- cursor) {
            if (!visited.add(id)) { break }
            let path = tree.pathTo(id)
            for (at in 0..path.size) {
                if (path[at] == parent.identity.nodeId && at + 1 < path.size) {
                    let slot = parent.childPosition(path[at + 1])
                    if (slot >= position && slot < position + count) { removed = true }
                    break
                }
            }
            if (removed) { break }
            cursor = tree.auxiliaryOwnerId(id)
        }
        if (!removed) { updates.add(update) }
    }
    return updates.toArray()
}
