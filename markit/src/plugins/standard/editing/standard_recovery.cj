package markit.plugins.standard.editing

import std.collection.{ArrayList, HashSet}
import markit.core.block.{BlockKernelCheckpoint, BlockRecoveryUnit, BlockParsingKernel, BlockEditingFacet, BlockEditingContext,
    ContinuationBlockDispatchTable, BlockDispatchTable, ParagraphBlockParser, BlockPayloadUpdate}
import markit.core.editing.{IncrementalCheckpoint, SourceAnchor, AnchorAffinity}
import markit.core.nodes.{RawSyntaxNode, MaterializableNodePayload}
import markit.core.session.ParseSessionCheckpoint
import markit.core.session.ParseSession

// A leaf/finished paragraph owns no continuation frame. This asks the shared
// kernel for its real closed-state checkpoint rather than constructing one.
public func standardClosedKernelCheckpoint(session: ParseSession): BlockKernelCheckpoint {
    return BlockParsingKernel(session, ContinuationBlockDispatchTable(), BlockDispatchTable(),
        ArrayList<ParagraphBlockParser>()).checkpoint()
}
// Leaf recovery starts after the preceding paragraph has its own tree owner.
// Capture this state in the existing sandbox without dropping live pending text.
private class StandardLeafCheckpointBox {
    public var value: ?ParseSessionCheckpoint = None
}
public func standardLeafSessionCheckpoint(session: ParseSession): ParseSessionCheckpoint {
    let saved = StandardLeafCheckpointBox()
    session.sandboxProbe({ =>
        session.clearPendingParagraph()
        saved.value = Some(session.checkpoint())
        return true
    })
    return saved.value.getOrThrow()
}

// The caller has proved a closed source prefix before unchanged old content.
// Retain its payload/children; only its Before-boundary lineage needs wrappers.
public func standardRetainedBoundaryUpdates(context: BlockEditingContext, node: RawSyntaxNode,
    before: Int64, after: Int64): Array<BlockPayloadUpdate> {
    let updates = ArrayList<BlockPayloadUpdate>()
    if (before < after) { reanchorRetainedBoundary(context, node, before, after, HashSet<Int64>(), updates) }
    return updates.toArray()
}
private func reanchorRetainedBoundary(context: BlockEditingContext, node: RawSyntaxNode,
    before: Int64, after: Int64, visited: HashSet<Int64>, updates: ArrayList<BlockPayloadUpdate>): Unit {
    if (context.resolve(node.startAnchor) != Some(before) || !visited.add(node.identity.nodeId)) { return }
    for (child in node.overlappingChildren(before, before, { anchor => context.resolve(anchor) })) {
        reanchorRetainedBoundary(context, child, before, after, visited, updates)
    }
    for (id in node.referenceIds()) {
        if (let Some(reference) <- context.previous.getOrThrow().raw(id)) {
            reanchorRetainedBoundary(context, reference, before, after, visited, updates)
        }
    }
    let end = context.resolve(node.endAnchor).getOrThrow()
    if (end < after) { throw IllegalArgumentException("Invalid retained source boundary") }
    updates.add(BlockPayloadUpdate(node.payload, node.identity.nodeId, anchors: Some((
        SourceAnchor(context.source.identity, after, affinity: AnchorAffinity.Before),
        SourceAnchor(context.source.identity, end, affinity: AnchorAffinity.After)))))
}

// Legacy typed nodes return None; an explicit editing subtype carries the
// immutable entry/exit evidence. The helper never recognizes plugin syntax.
public interface StandardBlockRecoveryCarrier {
    prop blockRecovery: ?StandardBlockRecovery
}
public interface StandardMappedRecoveryCarrier {
    prop mappedRecoveryProvider: BlockEditingFacet
}
public func recoverStandardMappedAncestor(context: BlockEditingContext, node: RawSyntaxNode,
    editStart: Int64, editEnd: Int64): ?BlockRecoveryUnit {
    if (context.previous.isNone()) { return None }
    let previous = context.previous.getOrThrow()
    var cursor = previous.parentOf(node.identity.nodeId)
    var selected: ?(BlockEditingFacet, RawSyntaxNode) = None
    while (let Some(parent) <- cursor) {
        if (let mapped: StandardMappedRecoveryCarrier <- parent.syntax.payload) {
            selected = Some((mapped.mappedRecoveryProvider, parent.syntax))
        } else if (let payload: MaterializableNodePayload <- parent.syntax.payload) {
            if (let mapped: StandardMappedRecoveryCarrier <- payload.materializeShallow()) {
                selected = Some((mapped.mappedRecoveryProvider, parent.syntax))
            }
        }
        cursor = parent.parent()
    }
    if (let Some((provider, owner)) <- selected) { return provider.recover(context, owner, editStart, editEnd) }
    return None
}

public class StandardBlockRecovery {
    public StandardBlockRecovery(public let session: ParseSessionCheckpoint,
        public let syntax: IncrementalCheckpoint, public let kernel: BlockKernelCheckpoint,
        public let expectedExit: IncrementalCheckpoint, public let expectedKernel: BlockKernelCheckpoint) {}

    public func unit(owner: String, node: RawSyntaxNode, mappingVersion!: Int64 = -1,
        nestedContext!: String = ""): BlockRecoveryUnit {
        return BlockRecoveryUnit(owner, node.identity.nodeId, node.startAnchor, node.endAnchor,
            session, kernel, syntax, expectedExit: Some(expectedExit), expectedKernel: Some(expectedKernel),
            mappingVersion: mappingVersion, nestedContext: nestedContext)
    }
}
