package markit.tests.unit

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import markit.core.editing.*

private class ExecutionStatePayload <: IncrementalStatePayload {
    public func clonePayload(): IncrementalStatePayload { return ExecutionStatePayload() }
    public func fingerprint(): String { return "initial" }
}
private class ExecutionStateContext <: IncrementalParserContext {
    public ExecutionStateContext(private let savedDocumentId: String) {}
    public prop documentId: String { get() { return savedDocumentId } }
    private var state: ?IncrementalStatePayload = None
    public var revocations: Int64 = 0
    public prop sourceVersion: Int64 { get() { return 3 } }
    public func readState(_: String): ?IncrementalStatePayload { return state }
    public func writeState(_: String, value: IncrementalStatePayload): Bool { state = Some(value.clonePayload()); return true }
    public func revokeOwnerEffects(_: String): Bool { revocations += 1; return true }
}
private class ExecutionStateFacet <: IncrementalParserFacet {
    public prop owner: String { get() { return "execution-state-test" } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            context.readState(owner) ?? ExecutionStatePayload(), syntaxContext: context.documentId))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        if (saved.documentId != context.documentId || saved.owner != owner || saved.sourceVersion != context.sourceVersion ||
            saved.syntaxContext != context.documentId) { return false }
        return context.writeState(owner, saved.payload)
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        if (saved.documentId != context.documentId || saved.owner != owner || saved.sourceVersion != context.sourceVersion) { return false }
        return context.revokeOwnerEffects(owner)
    }
    public func syntaxEquivalent(first: IncrementalCheckpoint, second: IncrementalCheckpoint): Bool {
        return first.documentId == second.documentId && first.owner == second.owner && first.syntaxContext == second.syntaxContext &&
            first.payload.fingerprint() == second.payload.fingerprint()
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
}

@Test
@Tag[EditingContracts]
class EditingExecutionStateTests {
    @TestCase
    func checkpointsAndRollbackRemainBoundToTheirActualDocument() {
        let facet = ExecutionStateFacet()
        let first = ExecutionStateContext("first-document"); let second = ExecutionStateContext("second-document")
        let saved = facet.checkpoint(first).getOrThrow()
        @Expect(facet.restore(second, saved), false)
        @Expect(facet.rollbackEffects(second, saved), false)
        @Expect(second.readState(facet.owner).isNone(), true)
        @Expect(second.revocations, 0)
        @Expect(facet.restore(first, saved), true)
        @Expect(first.readState(facet.owner).getOrThrow().fingerprint(), "initial")
        @Expect(facet.rollbackEffects(first, saved), true)
        @Expect(first.revocations, 1)
    }
    @TestCase
    func versionStateStartsBeforeAnySourceParseOrRenderPublication() {
        let versions = EditingVersionState("document")
        @Expect(versions.sourceVersion, 0)
        @Expect(versions.parseVersion, 0)
        @Expect(versions.renderVersion, 0)
    }
}
