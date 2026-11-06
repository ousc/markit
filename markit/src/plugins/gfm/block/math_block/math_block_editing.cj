package markit.plugins.gfm.block.math_block

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.{SourceSpan, EditableRopeVersion}
import markit.plugins.standard.editing.*

class MathSyntaxState <: IncrementalStatePayload {
    public MathSyntaxState(public let start!: Int64 = -1, public let end!: Int64 = -1, public let structural!: Bool = false) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "gfm.math.v1" }
}
private class MathNewlineView <: InlineTextView {
    public MathNewlineView(private let identity: SourceVersionIdentity, private let begin: Int64, private let end: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "gfm.math.newline" } }
    public prop byteLength: Int64 { get() { return 1 } }
    public func readByte(index: Int64): Byte {
        if (index != 0) { throw IllegalArgumentException("Math newline index") }; return b'\n'
    }
    public func sliceBytes(start: Int64, finish: Int64): String {
        if (start < 0 || finish < start || finish > 1) { throw IllegalArgumentException("Math newline range") }
        return if (start == finish) { "" } else { "\n" }
    }
    public func runeOffsetAtByte(index: Int64): Int64 {
        if (index < 0 || index > 1) { throw IllegalArgumentException("Math newline boundary") }; return index
    }
    public func mapByte(index: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (index < 0 || index > 1) { return None }
        return Some(SourceAnchor(identity, if (index == 0) { begin } else { end }, affinity: affinity))
    }
}

public class MathBlockPayload <: MaterializableNodePayload & StandardBlockRecoveryCarrier {
    private let base: MathBlockNode
    public MathBlockPayload(base: MathBlockNode, public let source: EditableSourceVersion,
        public let view: MappedInlineTextView, public let text: PersistentTextPayload,
        public let recovery: StandardBlockRecovery, public let span: SourceSpan) {
        let shell = MathBlockNode(base.id, span, "", base.indentLevel)
        base.copyBaseTo(shell); shell.literal = ""; shell.setRawContent(""); this.base = shell
    }
    public prop codecId: String { get() { return "gfm.math.persistent.v1" } }
    public prop indentLevel: Int64 { get() { return base.indentLevel } }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(recovery) } }
    public func clonePayload(): SyntaxNodePayload { return this }
    public func references(): Array<Int64> { return [] }
    public func originalSpan(): ?SourceSpan { return Some(span) }
    public func restore(_: Node, references: Array<Node>): Unit {
        if (!references.isEmpty()) { throw IllegalArgumentException("Unexpected math references") }
    }
    public func materializeShallow(): Node {
        let content = text.materialize(); let node = MathBlockNode(base.id, span, content, base.indentLevel)
        base.copyBaseTo(node); node.literal = content; node.sourceSpan = span
        node.setRawContent(source.sliceBytes(span.startByte, span.endByte)); return node
    }
    public func updated(nextSource: EditableSourceVersion, nextView: MappedInlineTextView,
        nextText: PersistentTextPayload, nextSpan: SourceSpan): MathBlockPayload {
        return MathBlockPayload(base, nextSource, nextView, nextText, recovery, nextSpan)
    }
}
public class MathBlockNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.math.v1" } }
    public func accepts(node: Node): Bool { return node is MathBlockNode }
    public func rawContentFollowsSource(_: Node): Bool { return true }
    public func capturePayload(node: Node, _: SourceVersionIdentity): ?SyntaxNodePayload {
        if (let Some(payload) <- (node as MathBlockNode).getOrThrow().editingPayload) { return Some(payload) }; return None
    }
    public func createShallow(node: Node): Node {
        let value = (node as MathBlockNode).getOrThrow()
        return MathBlockNode(value.id, value.sourceSpan, value.content, value.indentLevel)
    }
}
public func registerMathBlockEditingCodecs(codec: NodeCodec): Unit { codec.register(MathBlockNodeCodec()) }
public func editingMathNode(state: MathBlockState, context: BlockEditingContext, id: Int64): MathBlockNode {
    let parts = ArrayList<InlineTextView>(); var text = PersistentTextPayload("")
    for (i in 0..state.contentLines.size) {
        let line = state.contentLines[i]; let begin = line.span.endByte - line.text.size
        parts.add(RopeInlineTextView(context.source, begin, line.span.endByte))
        text = text.concatenated(PersistentTextPayload(line.text))
        if (i + 1 < state.contentLines.size) {
            parts.add(MathNewlineView(context.source.identity, line.span.endByte, state.contentLines[i + 1].span.startByte))
            text = text.concatenated(PersistentTextPayload("\n"))
        }
    }
    let base = MathBlockNode(id, state.sourceSpan, "", state.indentLevel)
    let view = MappedInlineTextView(parts.toArray(), context.source.identity, "math:${id}")
    let payload = MathBlockPayload(base, context.source, view, text, state.editingRecovery.getOrThrow(), state.sourceSpan)
    return MathBlockNode(id, state.sourceSpan, "", state.indentLevel, editingPayload: Some(payload))
}
public class MathBlockEditingFacet <: BlockEditingFacet {
    public prop owner: String { get() { return "MathBlockPlugin" } }
    public prop grammarVersion: String { get() { return "gfm.math.v1" } }
    public prop preservesUntouchedChildEffects: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, MathSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.payload is MathSyntaxState
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool { return restore(context, saved) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool { return a.owner == owner && b.owner == owner }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func owns(node: RawSyntaxNode): Bool { return node.payload is MathBlockPayload }
    public func restoreSession(_: BlockEditingContext, _: BlockRecoveryUnit): Bool { return true }
    private func unit(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64, structural: Bool): BlockRecoveryUnit {
        let old = (node.payload as MathBlockPayload).getOrThrow(); let saved = old.recovery
        let syntax = IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            MathSyntaxState(start: start, end: end, structural: structural), syntaxContext: grammarVersion)
        return BlockRecoveryUnit(owner, node.identity.nodeId, node.startAnchor,
            if (structural) { SourceAnchor(context.source.identity, context.source.byteLength, affinity: AnchorAffinity.After) } else { node.endAnchor },
            saved.session, saved.kernel, syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel))
    }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let old = (node.payload as MathBlockPayload).getOrThrow(); let source = (context.source as EditableRopeVersion).getOrThrow()
        let a = standardProjectMappedRaw(old.view, SourceAnchor(source.identity, start, affinity: AnchorAffinity.Before), context)
        let b = standardProjectMappedRaw(old.view, SourceAnchor(source.identity, end, affinity: AnchorAffinity.After), context)
        var structural = a.isNone() || b.isNone()
        if (!structural) {
            for (i in start..end) { if (source.readByte(i) == b'\n' || source.readByte(i) == b'\r') { structural = true } }
            for (i in a.getOrThrow()..b.getOrThrow()) { if (old.view.readByte(i) == b'\n') { structural = true } }
            var prefix = source.byteAtLineColumn(source.coordinateAtByte(start).getOrThrow().line, 0).getOrThrow()
            var width: Int64 = 0
            while (prefix < source.byteLength && width <= 4) {
                let value = source.readByte(prefix)
                if (value == b' ') { width += 1; prefix += 1 }
                else if (value == b'\t') { width += 4; prefix += 1 } else { break }
            }
            if (prefix >= source.byteLength || width <= 4 && source.readByte(prefix) == b'$') { structural = true }
        }
        return Some(unit(context, node, start, end, structural))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let old = (context.previous.getOrThrow().raw(unit.nodeId).getOrThrow().payload as MathBlockPayload).getOrThrow()
        let state = (unit.syntax.payload as MathSyntaxState).getOrThrow()
        if (state.structural) {
            let allocationFloor = context.session.nextNodeId
            if (!context.session.restoreEditingCheckpoint(old.recovery.session, remapLine: Some({ line, pending =>
                context.remapRawLine(line, old.recovery.syntax.sourceVersion, pending) }))) { throw IllegalArgumentException("Math structural entry unavailable") }
            context.session.setNextNodeIdForEditing(allocationFloor); context.session.lineIndex.bindEditableSource(context.source)
            let output = ArrayList<Node>(); kernel.setEmissionSink({ node => output.add(node) })
            for (line in context.lines(context.resolve(unit.start).getOrThrow(), context.source.byteLength)) { kernel.feed(line) }
            kernel.finish()
            let parent = context.previous.getOrThrow().parentOf(unit.nodeId).getOrThrow().syntax; let at = parent.childPosition(unit.nodeId)
            return BlockUnitParseResult(Node("math-structural-suffix"), checkpoint(context).getOrThrow(),
                splice: Some(BlockChildrenEdit(parent.identity.nodeId, at, parent.childCount - at, output.toArray())))
        }
        let a = standardProjectMappedRaw(old.view, SourceAnchor(context.source.identity, state.start, affinity: AnchorAffinity.Before), context).getOrThrow()
        let b = standardProjectMappedRaw(old.view, SourceAnchor(context.source.identity, state.end, affinity: AnchorAffinity.After), context).getOrThrow()
        let inserted = context.source.sliceBytes(state.start, state.end)
        let view = old.view.spliceBytes(a, b, [RopeInlineTextView(context.source, state.start, state.end)], context.source.identity, old.view.mappingIdentity)
        let begin = context.resolve(unit.start).getOrThrow(); let finish = context.resolve(unit.end).getOrThrow()
        let span = SourceSpan(begin, finish, context.source.coordinateAtByte(begin).getOrThrow().runeOffset, context.source.coordinateAtByte(finish).getOrThrow().runeOffset)
        return BlockUnitParseResult(Node("math-local-expression"), checkpoint(context).getOrThrow(),
            payloadUpdates: [BlockPayloadUpdate(old.updated(context.source, view, old.text.splice(a, b, inserted), span), unit.nodeId)])
    }
}
