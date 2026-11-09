package markit.plugins.standard.block.fenced_code_block

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.{SourceSpan, EditableRopeVersion}
import markit.plugins.standard.editing.*

class FenceSyntaxState <: IncrementalStatePayload {
    public FenceSyntaxState(public let editStart!: Int64 = -1, public let editEnd!: Int64 = -1, public let structural!: Bool = false) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "standard.fence.v1" }
}
private class FenceNewlineView <: InlineTextView {
    public FenceNewlineView(private let identity: SourceVersionIdentity, private let begin: Int64, private let end: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "standard.fence.newline" } }
    public prop byteLength: Int64 { get() { return 1 } }
    public func readByte(index: Int64): Byte {
        if (index != 0) { throw IllegalArgumentException("Fence newline index") }; return b'\n'
    }
    public func sliceBytes(start: Int64, finish: Int64): String {
        if (start < 0 || finish < start || finish > 1) { throw IllegalArgumentException("Fence newline range") }
        return if (start == finish) { "" } else { "\n" }
    }
    public func runeOffsetAtByte(index: Int64): Int64 {
        if (index < 0 || index > 1) { throw IllegalArgumentException("Fence newline boundary") }; return index
    }
    public func mapByte(index: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (index < 0 || index > 1) { return None }
        return Some(SourceAnchor(identity, if (index == 0) { begin } else { end }, affinity: affinity))
    }
}
public class EditingFencedCodeBlockNode <: FencedCodeBlockNode {
    public EditingFencedCodeBlockNode(id: Int64, span: SourceSpan, language: String, marker: Byte, length: Int64,
        highlights: String, translations: String, public let editingPayload: FencePayload) {
        super(id, span, "", language, marker, length, highlightLines: highlights, i18nLines: translations,
            renderingConfig: Some(editingPayload.config))
    }
}

// The syntax payload contains immutable mapped pieces and a persistent literal.
// Native/derived HTML is requested only by the explicit typed export boundary.
public class FencePayload <: MaterializableNodePayload & StandardBlockRecoveryCarrier {
    private let base: FencedCodeBlockNode
    public FencePayload(base: FencedCodeBlockNode, public let source: EditableSourceVersion,
        public let view: MappedInlineTextView, public let text: PersistentTextPayload,
        public let recovery: StandardBlockRecovery, public let config: FencedCodeBlockConfig, public let span: SourceSpan) {
        let shell = FencedCodeBlockNode(base.id, span, "", base.language, base.fenceMarker, base.fenceLength,
            highlightLines: base.highlightLines, i18nLines: base.i18nLines)
        base.copyBaseTo(shell); shell.literal = ""; shell.setRawContent("")
        this.base = shell
    }
    public prop codecId: String { get() { return "standard.fence.persistent.v1" } }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(recovery) } }
    public prop marker: Byte { get() { return base.fenceMarker } }
    public prop language: String { get() { return base.language } }
    public prop fenceLength: Int64 { get() { return base.fenceLength } }
    public prop highlightLines: String { get() { return base.highlightLines } }
    public prop i18nLines: String { get() { return base.i18nLines } }
    public func clonePayload(): SyntaxNodePayload { return this }
    public func references(): Array<Int64> { return [] }
    public func originalSpan(): ?SourceSpan { return Some(span) }
    public func restore(_: Node, references: Array<Node>): Unit {
        if (!references.isEmpty()) { throw IllegalArgumentException("Unexpected fence references") }
    }
    public prop rendersPlainLiteral: Bool {
        get() {
            let language = base.language.trimAscii().toAsciiLower()
            return !config.enableGroup && !(config.enableMermaid && language == "mermaid") &&
                (!config.enableCodehl || language.isEmpty() || language == "plain" || language == "text") &&
                base.string("mermaid4cj.html").isNone() && base.string("codehl.html.dual").isNone() &&
                base.string("codehl.html.light").isNone() && base.string("codehl.html.dark").isNone()
        }
    }
    public func materializeRenderShell(): FencedCodeBlockNode {
        let node = FencedCodeBlockNode(base.id, span, "", base.language, base.fenceMarker, base.fenceLength,
            highlightLines: base.highlightLines, i18nLines: base.i18nLines, renderingConfig: Some(config))
        base.copyBaseTo(node); node.literal = ""; node.setRawContent(""); return node
    }
    public func materializeShallow(): Node {
        let content = text.materialize()
        let groups = if (config.enableGroup) { FencedCodeBlockParsingUtils.parseFileGroups(content, base.language, base.highlightLines, base.i18nLines) }
            else { ArrayList<FencedCodeBlockFileGroup>() }
        let node = FencedCodeBlockNode(base.id, span, content, base.language, base.fenceMarker, base.fenceLength,
            highlightLines: base.highlightLines, i18nLines: base.i18nLines, fileGroups: groups, renderingConfig: Some(config))
        base.copyBaseTo(node); node.literal = content; node.sourceSpan = span
        node.setRawContent(source.sliceBytes(span.startByte, span.endByte))
        return node
    }
    func retainingIdentity(previous: FencePayload, persistentText!: ?PersistentTextPayload = None): FencePayload {
        let node = FencedCodeBlockNode(previous.base.id, span, "", base.language, base.fenceMarker, base.fenceLength,
            highlightLines: base.highlightLines, i18nLines: base.i18nLines)
        // Preserve the existing node's caller metadata and rendering binding.
        // The actual closed parse supplies all new fence syntax/config fields.
        previous.base.copyBaseTo(node); node.sourceSpan = span; node.info = base.language
        node.literal = ""; node.setRawContent("")
        return FencePayload(node, source, view, persistentText ?? text, recovery, config, span)
    }
    public func updated(nextSource: EditableSourceVersion, nextView: MappedInlineTextView,
        nextText: PersistentTextPayload, nextSpan: SourceSpan): FencePayload {
        return FencePayload(base, nextSource, nextView, nextText, recovery, config, nextSpan)
    }
    public func withConfiguration(value: FencedCodeBlockConfig): FencePayload {
        return FencePayload(base, source, view, text, recovery, value, span)
    }
}

public class FencedCodeBlockNodeCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "standard.fence.v1" } }
    public func accepts(node: Node): Bool { return node is FencedCodeBlockNode }
    public func rawContentFollowsSource(_: Node): Bool { return true }
    public func capturePayload(node: Node, _: SourceVersionIdentity): ?SyntaxNodePayload {
        if (let editing: EditingFencedCodeBlockNode <- node) { return Some(editing.editingPayload) }; return None
    }
    public func createShallow(node: Node): Node {
        let value = (node as FencedCodeBlockNode).getOrThrow()
        return FencedCodeBlockNode(value.id, value.sourceSpan, value.literal, value.language, value.fenceMarker, value.fenceLength,
            highlightLines: value.highlightLines, i18nLines: value.i18nLines, fileGroups: value.fileGroups.clone(),
            renderingConfig: value.renderingConfig)
    }
}
public func registerFencedCodeBlockEditingCodecs(codec: NodeCodec): Unit { codec.register(FencedCodeBlockNodeCodec()) }

public func editingFenceNode(state: FencedCodeBlockState, context: BlockEditingContext,
    config: FencedCodeBlockConfig, id: Int64): EditingFencedCodeBlockNode {
    let parts = ArrayList<InlineTextView>(); var text = PersistentTextPayload("")
    for (i in 0..state.lines.size) {
        let line = state.lines[i]
        let begin = line.span.endByte - line.text.size
        parts.add(RopeInlineTextView(context.source, begin, line.span.endByte))
        text = text.concatenated(PersistentTextPayload(line.text))
        if (i + 1 < state.lines.size) {
            parts.add(FenceNewlineView(context.source.identity, line.span.endByte, state.lines[i + 1].span.startByte))
            text = text.concatenated(PersistentTextPayload("\n"))
        }
    }
    let base = FencedCodeBlockNode(id, state.sourceSpan, "", state.language, state.marker, state.fenceLength,
        highlightLines: state.highlightLines, i18nLines: state.i18nLines)
    let view = MappedInlineTextView(parts.toArray(), context.source.identity, "fence:${id}")
    let payload = FencePayload(base, context.source, view, text, state.editingRecovery.getOrThrow(), config, state.sourceSpan)
    return EditingFencedCodeBlockNode(id, state.sourceSpan, state.language, state.marker, state.fenceLength,
        state.highlightLines, state.i18nLines, payload)
}

public class FencedCodeBlockEditingFacet <: BlockEditingFacet {
    public prop owner: String { get() { return "FencedCodeBlockPlugin" } }
    public prop grammarVersion: String { get() { return "standard.fence.v1" } }
    public prop preservesUntouchedChildEffects: Bool { get() { return true } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion, FenceSyntaxState(), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.payload is FenceSyntaxState
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool { return restore(context, saved) }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool { return a.owner == owner && b.owner == owner }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func syntaxReadKeys(_: RawSyntaxNode): ?Array<String> { return Some([]) }
    public func owns(node: RawSyntaxNode): Bool { return node.payload is FencePayload }
    public func restoreSession(_: BlockEditingContext, _: BlockRecoveryUnit): Bool { return true }
    private func structuralUnit(context: BlockEditingContext, node: RawSyntaxNode, payload: FencePayload, editStart: Int64, editEnd: Int64): BlockRecoveryUnit {
        let saved = payload.recovery
        let syntax = IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            FenceSyntaxState(editStart: editStart, editEnd: editEnd, structural: true), syntaxContext: grammarVersion)
        return BlockRecoveryUnit(owner, node.identity.nodeId, node.startAnchor,
            SourceAnchor(context.source.identity, context.source.byteLength, affinity: AnchorAffinity.After),
            saved.session, saved.kernel, syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel))
    }
    public func recover(context: BlockEditingContext, node: RawSyntaxNode, start: Int64, end: Int64): ?BlockRecoveryUnit {
        if (let Some(mapped) <- recoverStandardMappedAncestor(context, node, start, end)) { return Some(mapped) }
        let payload = (node.payload as FencePayload).getOrThrow()
        let source = (context.source as EditableRopeVersion).getOrThrow()
        let a = standardProjectMappedRaw(payload.view, SourceAnchor(context.source.identity, start, affinity: AnchorAffinity.Before), context)
        let b = standardProjectMappedRaw(payload.view, SourceAnchor(context.source.identity, end, affinity: AnchorAffinity.After), context)
        if (a.isNone() || b.isNone()) { return Some(structuralUnit(context, node, payload, start, end)) }
        for (i in start..end) { let value = source.readByte(i); if (value == b'\n' || value == b'\r') { return Some(structuralUnit(context, node, payload, start, end)) } }
        for (i in a.getOrThrow()..b.getOrThrow()) { if (payload.view.readByte(i) == b'\n') { return Some(structuralUnit(context, node, payload, start, end)) } }
        let line = context.source.coordinateAtByte(start).getOrThrow().line
        var prefix = context.source.byteAtLineColumn(line, 0).getOrThrow()
        // Closing-fence grammar can only start in the first four columns.
        // An ordinary interior edit reads this bounded prefix, never the line.
        var spaces: Int64 = 0
        while (prefix < source.byteLength && source.readByte(prefix) == b' ' && spaces <= 4) { prefix += 1; spaces += 1 }
        if (prefix >= source.byteLength || spaces <= 4 && source.readByte(prefix) == payload.marker) { return Some(structuralUnit(context, node, payload, start, end)) }
        let saved = payload.recovery
        let syntax = IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            FenceSyntaxState(editStart: start, editEnd: end), syntaxContext: grammarVersion)
        return Some(BlockRecoveryUnit(owner, node.identity.nodeId, node.startAnchor, node.endAnchor, saved.session, saved.kernel,
            syntax, expectedExit: Some(saved.expectedExit), expectedKernel: Some(saved.expectedKernel)))
    }
    public func parseUnit(context: BlockEditingContext, unit: BlockRecoveryUnit, kernel: BlockParsingKernel): BlockUnitParseResult {
        let ownerNode = context.previous.getOrThrow().raw(unit.nodeId).getOrThrow()
        let old = (ownerNode.payload as FencePayload).getOrThrow()
        let state = (unit.syntax.payload as FenceSyntaxState).getOrThrow()
        if (state.structural) {
            let allocationFloor = context.session.nextNodeId
            if (!context.session.restoreEditingCheckpoint(old.recovery.session, remapLine: Some({ line, pending =>
                context.remapRawLine(line, old.recovery.syntax.sourceVersion, pending) }))) {
                throw IllegalArgumentException("Fence structural entry unavailable")
            }
            context.session.setNextNodeIdForEditing(allocationFloor); context.session.lineIndex.bindEditableSource(context.source)
            let output = ArrayList<Node>(); kernel.setEmissionSink({ node => output.add(node) })
            let tree = context.previous.getOrThrow(); let parent = tree.parentOf(unit.nodeId).getOrThrow().syntax
            let at = parent.childPosition(unit.nodeId); var count: Int64 = 1
            let start = context.resolve(unit.start).getOrThrow()
            var limit = context.resolve(ownerNode.endAnchor).getOrThrow()
            if (state.editEnd > limit) { limit = state.editEnd }
            var consumed = start
            if (start < limit) {
                var lineIndex = context.source.coordinateAtByte(start).getOrThrow().line
                let lines = context.session.lineIndex
                // A final line ending adds an editor position, not a parser line.
                let lineCount = lines.size
                while (lineIndex < lineCount) {
                    let line = lines.lineAt(lineIndex)
                    kernel.feed(line); consumed = line.span.endByte; lineIndex += 1
                    // If the new grammar consumes part of a following old
                    // owner, regenerate that owner's full actual boundary too.
                    while (at + count < parent.childCount) {
                        let following = parent.childAt(at + count)
                        let begin = context.resolve(following.startAnchor).getOrThrow()
                        let end = context.resolve(following.endAnchor).getOrThrow()
                        if (begin < consumed || begin == consumed && end == begin && begin <= limit) {
                            count += 1; if (end > limit) { limit = end }
                        } else { break }
                    }
                    if (consumed >= limit && kernel.activeFrame.isNone() && context.session.pendingParagraphLines.isEmpty()) { break }
                }
            }
            kernel.finish()
            // A real closed parse which still represents exactly this fence
            // keeps its unit identity. Exact mapped damage lets the row service
            // reuse cold groups even when the edit inserted/deleted a newline.
            if (count == 1 && output.size == 1) {
                if (let parsed: EditingFencedCodeBlockNode <- output[0]) {
                    let next = parsed.editingPayload
                    if (next.span.startByte == start) {
                        let a = standardProjectMappedRaw(old.view, SourceAnchor(context.source.identity, state.editStart,
                            affinity: AnchorAffinity.Before), context)
                        let b = standardProjectMappedRaw(old.view, SourceAnchor(context.source.identity, state.editEnd,
                            affinity: AnchorAffinity.After), context)
                        let c = standardProjectMappedRaw(next.view, SourceAnchor(context.source.identity, state.editStart,
                            affinity: AnchorAffinity.Before), context)
                        let d = standardProjectMappedRaw(next.view, SourceAnchor(context.source.identity, state.editEnd,
                            affinity: AnchorAffinity.After), context)
                        if (a.isSome() && b.isSome() && c.isSome() && d.isSome() &&
                            a.getOrThrow() <= b.getOrThrow() && c.getOrThrow() <= d.getOrThrow() &&
                            a.getOrThrow() == c.getOrThrow() && next.view.byteLength - old.view.byteLength ==
                                d.getOrThrow() - c.getOrThrow() - (b.getOrThrow() - a.getOrThrow())) {
                            let inserted = next.view.sliceBytes(c.getOrThrow(), d.getOrThrow())
                            let replacement = next.retainingIdentity(old)
                            return BlockUnitParseResult(Node("fence-closed-local-damage"), checkpoint(context).getOrThrow(),
                                rawSplice: Some(BlockRawChildrenEdit([], [LogicalTextSplice(unit.nodeId, a.getOrThrow(), b.getOrThrow(), inserted,
                                    utf16Range: Some((old.text.utf16OffsetAtByte(a.getOrThrow()).getOrThrow(), old.text.utf16OffsetAtByte(b.getOrThrow()).getOrThrow())),
                                    sourceRuns: mappedIdentitySourceRuns(next.view, c.getOrThrow(), d.getOrThrow(),
                                        { key => context.resolve(key) }, { at => context.source.coordinateAtByte(at) }))], unit.nodeId, 0, 0)),
                                payloadUpdates: [BlockPayloadUpdate(replacement, unit.nodeId)])
                        }
                        var unchanged = old.view.byteLength == 0 && next.view.byteLength == 0
                        if (!unchanged && old.view.byteLength == next.view.byteLength) {
                            let oldStart = old.view.mapByte(0, AnchorAffinity.Before).flatMap({ value => context.resolve(value) })
                            let oldEnd = old.view.mapByte(old.view.byteLength, AnchorAffinity.After).flatMap({ value => context.resolve(value) })
                            let nextStart = next.view.mapByte(0, AnchorAffinity.Before).flatMap({ value => context.resolve(value) })
                            let nextEnd = next.view.mapByte(next.view.byteLength, AnchorAffinity.After).flatMap({ value => context.resolve(value) })
                            // Outside-body header/closing damage plus identical
                            // physical bounds preserves the spelling: the real
                            // fence indent removal is monotone, so equal output
                            // length here proves that no line lost/gained bytes.
                            unchanged = oldStart.isSome() && oldEnd.isSome() && oldStart == nextStart && oldEnd == nextEnd &&
                                (state.editEnd <= oldStart.getOrThrow() || state.editStart >= oldEnd.getOrThrow())
                        }
                        if (unchanged) {
                            return BlockUnitParseResult(Node("fence-closed-header-update"), checkpoint(context).getOrThrow(),
                                payloadUpdates: [BlockPayloadUpdate(next.retainingIdentity(old, persistentText: Some(old.text)), unit.nodeId)])
                        }
                    }
                }
            }
            return BlockUnitParseResult(Node("fence-structural-window"), checkpoint(context).getOrThrow(),
                splice: Some(BlockChildrenEdit(parent.identity.nodeId, at, count, output.toArray())))
        }
        let a = standardProjectMappedRaw(old.view, SourceAnchor(context.source.identity, state.editStart, affinity: AnchorAffinity.Before), context).getOrThrow()
        let b = standardProjectMappedRaw(old.view, SourceAnchor(context.source.identity, state.editEnd, affinity: AnchorAffinity.After), context).getOrThrow()
        let inserted = context.source.sliceBytes(state.editStart, state.editEnd)
        let view = old.view.spliceBytes(a, b, [RopeInlineTextView(context.source, state.editStart, state.editEnd)], context.source.identity, old.view.mappingIdentity)
        let text = old.text.splice(a, b, inserted)
        let begin = context.resolve(unit.start).getOrThrow(); let end = context.resolve(unit.end).getOrThrow()
        let span = SourceSpan(begin, end, context.source.coordinateAtByte(begin).getOrThrow().runeOffset, context.source.coordinateAtByte(end).getOrThrow().runeOffset)
        return BlockUnitParseResult(Node("fence-local-literal"), checkpoint(context).getOrThrow(),
            rawSplice: Some(BlockRawChildrenEdit([], [LogicalTextSplice(unit.nodeId, a, b, inserted,
                utf16Range: Some((old.text.utf16OffsetAtByte(a).getOrThrow(), old.text.utf16OffsetAtByte(b).getOrThrow())),
                sourceRuns: mappedIdentitySourceRuns(view, a, a + inserted.size,
                    { key => context.resolve(key) }, { at => context.source.coordinateAtByte(at) }))], unit.nodeId, 0, 0)),
            payloadUpdates: [BlockPayloadUpdate(old.updated(context.source, view, text, span), unit.nodeId)])
    }
}
