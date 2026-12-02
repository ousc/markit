package markit.plugins.standard.block.indented_code_block

import std.collection.ArrayList
import markit.core.nodes.*
import markit.core.block.*
import markit.core.editing.*
import markit.plugins.standard.editing.recoverStandardMappedAncestor

class IndentedCodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.indented-code.v1" } }
    public func accepts(node: Node): Bool { return node.kind == "IndentedCodeBlock" }
    public func rawContentFollowsSource(_: Node): Bool { return true }
    public func createShallow(node: Node): Node {
        return Node(node.kind, id: node.id, sourceSpan: node.sourceSpan, literal: node.literal)
    }
}

class IndentedCodeSyntax <: IncrementalStatePayload {
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "standard.indented-code.v1" }
}

class IndentedCodeFacet <: BlockEditingFacet {
    public prop owner: String { get() { return "IndentedCodeBlockPlugin" } }
    public prop grammarVersion: String { get() { return "standard.indented-code.v1" } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, IndentedCodeSyntax(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.payload is IndentedCodeSyntax
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool { return restore(context, saved) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.owner == owner && b.owner == owner && a.documentId == b.documentId
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func owns(node: RawSyntaxNode): Bool {
        if (let value: MaterializableNodePayload <- node.payload) { return value.materializedKind == Some("IndentedCodeBlock") }
        return false
    }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        // A change in indentation can absorb adjoining paragraphs or split this block.
        // Containers can provide their mapped unit. Top-level edits replay the document.
        return recoverStandardMappedAncestor(context, node, start, end)
    }
    public func parseUnit(_: BlockEditingContext, _: BlockRecoveryUnit, _: BlockParsingKernel): BlockUnitParseResult {
        throw IllegalStateException("Mapped recovery is parsed by its container")
    }
}
