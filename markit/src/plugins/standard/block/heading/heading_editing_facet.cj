package markit.plugins.standard.block.heading

import std.collection.{ArrayList, HashSet}
import markit.core.block.*
import markit.core.editing.*
import markit.core.nodes.{Node, RawSyntaxNode, TypedSyntaxPayload}
import markit.core.session.ParseSession
import markit.core.document.PersistentDocumentVersion
import markit.core.nodes.NodeExportProjection
import markit.core.session.OwnedEffectSnapshot
import markit.plugins.standard.editing.recoverStandardMappedAncestor

public class HeadingSyntaxState <: IncrementalStatePayload {
    public func clonePayload(): IncrementalStatePayload { return HeadingSyntaxState() }
    public func fingerprint(): String { return "standard.atx-heading.v1" }
}

public class HeadingContribution <: OwnedEffectPayload {
    public HeadingContribution(public let ownerId: Int64, public let order: Int64,
        public let text: String, public let level: Int64, public let closable: Bool,
        public let anchor!: ?SourceAnchor = None) {
        if (ownerId < 0 || order < 0 || level < 1 || level > 6) {
            throw IllegalArgumentException("Invalid heading contribution")
        }
    }
    public func cloneEffectPayload(): OwnedEffectPayload {
        return HeadingContribution(ownerId, order, text, level, closable, anchor: anchor)
    }
}

public func headingContributionKey(id: Int64): String { return "standard.heading.syntax:${id}" }

public class HeadingEditingFacet <: BlockEditingFacet {
    public func captureExportProjection(tree: PersistentDocumentVersion, effects: OwnedEffectSnapshot,
        changedKeys: Array<String>, previous: ?NodeExportProjection, changedNodeIds: Array<Int64>): ?NodeExportProjection {
        return Some(captureHeadingExportProjection(tree, effects, changedKeys, previous))
    }
    public prop owner: String { get() { return "HeadingPlugin" } }
    public prop grammarVersion: String { get() { return "atx-v1" } }
    public prop hasStateCodec: Bool { get() { return true } }
    public prop hasEffectRollback: Bool { get() { return true } }
    public prop hasReadEvidence: Bool { get() { return true } }
    public prop hasNodeCodec: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            HeadingSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner &&
            saved.syntaxContext == grammarVersion && saved.payload is HeadingSyntaxState &&
            context.writeState(owner, saved.payload)
    }
    public func rollbackEffects(context: IncrementalParserContext, _: IncrementalCheckpoint): Bool {
        return context.revokeOwnerEffects(owner)
    }
    public func syntaxEquivalent(previous: IncrementalCheckpoint, current: IncrementalCheckpoint): Bool {
        return previous.owner == owner && current.owner == owner &&
            previous.syntaxContext == current.syntaxContext && previous.payload.fingerprint() == current.payload.fingerprint()
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func restoreSession(context: BlockEditingContext, unit: BlockRecoveryUnit): Bool {
        return restoreHeadingAwareSession(context, unit)
    }
    public func owns(node: RawSyntaxNode): Bool {
        if (let typed: TypedSyntaxPayload <- node.payload) {
            let heading = typed.materializeShallow()
            if (let editing: EditingHeadingNode <- heading) {
                return editing.blockRecovery.getOrThrow().syntax.owner == owner
            }
            return heading is HeadingNode
        }
        return false
    }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, editStart: Int64, editEnd: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, editStart, editEnd)) { return Some(mapped) }
        let heading = ((node.payload as TypedSyntaxPayload).getOrThrow().materializeShallow() as EditingHeadingNode).getOrThrow()
        let saved = heading.blockRecovery.getOrThrow()
        let currentStart = context.resolve(node.startAnchor).getOrThrow()
        let currentEnd = context.resolve(node.endAnchor).getOrThrow()
        // A wholly deleted leaf owns an empty source interval. Its old syntax
        // is removed directly; the surviving line at this position is reused.
        if (currentEnd == currentStart) {
            return Some(BlockRecoveryUnit(owner, node.identity.nodeId, node.startAnchor, node.endAnchor,
                saved.session, saved.kernel, saved.syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel)))
        }
        let coordinate = context.source.coordinateAtByte(currentStart).getOrThrow()
        let line = context.source.lineAt(coordinate.line).getOrThrow()
        // Legacy Heading spans omit indentation; grammar recovery owns the
        // complete physical line, including its up-to-three-space prefix.
        let start = SourceAnchor(context.source.identity, line.startByte, affinity: AnchorAffinity.Before)
        return Some(BlockRecoveryUnit(owner, node.identity.nodeId, start, node.endAnchor,
            saved.session, saved.kernel, saved.syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel)))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let start = context.resolve(unit.start).getOrThrow(); let end = context.resolve(unit.end).getOrThrow()
        if (start == end) { return removeDeletedHeadingRun(context, unit, start) }
        let state = context.session.symbolTables.get(HeadingPlugin.stateKey)
        state.bindCurrentOrderedIndex(context)
        let tree = context.previous.getOrThrow()
        let oldRaw = tree.raw(unit.nodeId).getOrThrow()
        let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax
        let first = parent.childPosition(unit.nodeId)
        // Replacing a range can clamp several old sibling anchors onto the
        // same new interval. The real kernel parses that whole interval, so
        // consume its fully covered old source units as one splice too.
        let oldEnd = tree.resolveAtVersion(SourceAnchor(context.source.identity, end,
            affinity: AnchorAffinity.After), context.baseSourceVersion).getOrThrow()
        var consumed: Int64 = 1
        while (first + consumed < parent.childCount) {
            let following = parent.childAt(first + consumed)
            let a = tree.resolveAtVersion(following.startAnchor, context.baseSourceVersion).getOrThrow()
            let b = tree.resolveAtVersion(following.endAnchor, context.baseSourceVersion).getOrThrow()
            if (a >= oldEnd || b > oldEnd) { break }
            consumed += 1
        }
        let removed = HashSet<Int64>(); removed.add(unit.nodeId)
        let old = ((oldRaw.payload as TypedSyntaxPayload).getOrThrow().materializeShallow() as HeadingNode).getOrThrow()
        state.beginOrderedChange(HeadingContribution(old.id, start, old.content, old.level,
            old.bool("closable") ?? false, anchor: Some(oldRaw.startAnchor)))
        if (consumed > 1) {
            let covered = ArrayList<Int64>()
            for (at in 1..consumed) { collectCoveredHeadingUnit(parent.childAt(first + at), covered) }
            state.revokeContributions(covered.toArray(),
                { anchor: SourceAnchor => tree.resolveAtVersion(anchor, context.baseSourceVersion) },
                { anchor: SourceAnchor => context.resolve(anchor) })
            for (id in covered) { removed.add(id); context.effects.revokeOwner(id) }
            state.publishOrderedIndex(context)
        }
        let parsed = ArrayList<Node>()
        kernel.setEmissionSink({ node: Node => parsed.add(node) })
        for (line in context.lines(start, end)) { kernel.feed(line) }
        kernel.finish()
        let finalState = context.session.symbolTables.get(HeadingPlugin.stateKey)
        finalState.finishOrderedChange({ anchor: SourceAnchor => context.resolve(anchor) })
        finalState.publishOrderedIndex(context)
        let updates = ArrayList<BlockPayloadUpdate>()
        for (update in takeHeadingPayloadUpdates(context)) {
            if (!removed.contains(update.nodeId)) { updates.add(update) }
        }
        let exit = checkpoint(context).getOrThrow()
        return BlockUnitParseResult(Node("heading-splice-placeholder"), exit, payloadUpdates: updates.toArray(),
            splice: Some(BlockChildrenEdit(parent.identity.nodeId, first, consumed, parsed.toArray())))
    }
    public func replaySemantic(context: BlockEditingContext, node: RawSyntaxNode): Unit {
        let heading = ((node.payload as TypedSyntaxPayload).getOrThrow().materializeShallow() as HeadingNode).getOrThrow()
        let order = context.resolve(node.startAnchor).getOrThrow()
        contribute(context, heading, order)
    }
    public func contribute(context: BlockEditingContext, heading: HeadingNode, order: Int64): Unit {
        let value = HeadingContribution(heading.id, order, heading.content, heading.level, heading.bool("closable") ?? false,
            anchor: Some(SourceAnchor(context.source.identity, order)))
        let state = context.session.symbolTables.get(HeadingPlugin.stateKey)
        if (state.contributionsDeferred) { return }
        state.bindCurrentOrderedIndex(context)
        let projection = state.acceptContribution(value, { anchor: SourceAnchor => context.resolve(anchor) },
            collect: context.previous.isSome())
        projection.applyTo(heading, includeNumberInHtml: state.includeNumberInHtml())
        state.publishOrderedIndex(context)
        context.effects.add(OwnedSemanticEffect(heading.id, headingContributionKey(heading.id),
            value, order))
    }
}

private func collectCoveredHeadingUnit(node: RawSyntaxNode, ids: ArrayList<Int64>): Unit {
    ids.add(node.identity.nodeId)
    for (index in 0..node.childCount) { collectCoveredHeadingUnit(node.childAt(index), ids) }
}

private func isDeletedHeadingAt(context: BlockEditingContext, node: RawSyntaxNode, position: Int64): Bool {
    if (node.endAnchor.byteOffset <= node.startAnchor.byteOffset ||
        context.resolve(node.startAnchor) != Some(position) || context.resolve(node.endAnchor) != Some(position)) { return false }
    if (let typed: TypedSyntaxPayload <- node.payload) { return typed.materializeShallow() is HeadingNode }
    return false
}
private func removeDeletedHeadingRun(context: BlockEditingContext, unit: BlockRecoveryUnit, position: Int64): BlockUnitParseResult {
    let tree = context.previous.getOrThrow(); let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax
    var first = parent.childPosition(unit.nodeId); var last = first + 1
    while (first > 0 && isDeletedHeadingAt(context, parent.childAt(first - 1), position)) { first -= 1 }
    while (last < parent.childCount && isDeletedHeadingAt(context, parent.childAt(last), position)) { last += 1 }
    let removed = ArrayList<Int64>(); let removedOwners = HashSet<Int64>()
    for (i in first..last) {
        let id = parent.childAt(i).identity.nodeId; removed.add(id); removedOwners.add(id)
    }
    let state = context.session.symbolTables.get(HeadingPlugin.stateKey)
    state.bindCurrentOrderedIndex(context)
    state.revokeContributions(removed.toArray(),
        { anchor: SourceAnchor => tree.resolveAtVersion(anchor, context.baseSourceVersion) },
        { anchor: SourceAnchor => context.resolve(anchor) })
    state.publishOrderedIndex(context)
    let updates = ArrayList<BlockPayloadUpdate>()
    for (update in takeHeadingPayloadUpdates(context)) {
        if (!removedOwners.contains(update.nodeId)) { updates.add(update) }
    }
    return BlockUnitParseResult(Node("heading-deleted-run"), HeadingEditingFacet().checkpoint(context).getOrThrow(),
        splice: Some(BlockChildrenEdit(parent.identity.nodeId, first, last - first, [])), payloadUpdates: updates.toArray(),
        reason: "wholly deleted heading owners; reuse surviving source line")
}

public func closedHeadingKernel(session: ParseSession): BlockParsingKernel {
    return BlockParsingKernel(session, ContinuationBlockDispatchTable(), BlockDispatchTable(), ArrayList<ParagraphBlockParser>())
}
