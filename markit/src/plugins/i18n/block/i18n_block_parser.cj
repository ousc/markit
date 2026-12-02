package markit.plugins.i18n.block

import std.collection.ArrayList
import markit.core.block.{BlockFrame, ContinuationBlockParser, ContinueResult, BlockEditingContext}
import markit.core.nodes.{Node, NodeExportProjection}
import markit.core.document.PersistentDocumentVersion
import markit.core.session.{ParagraphTermination, ParseSession}
import markit.core.source.{SourceLine, SourceSpan, SyntheticSourceBuilder, SyntheticSourceParseInput}
import markit.plugins.gfm.block.BlockLineUtils
import markit.plugins.i18n.nodes.{I18nBlockNode, UniversalBlockNode, I18nBlockEditingData}
import markit.plugins.i18n.config.I18nConfig
import markit.core.editing.IncrementalParseRequest
import markit.core.editing.IncrementalStatePayload
import markit.core.editing.{SourceAnchor, AnchorAffinity}
import markit.plugins.standard.editing.{StandardBlockRecovery, standardClosedKernelCheckpoint, standardLeafSessionCheckpoint}
import markit.plugins.standard.block.heading.{parseMappedHeadingContributions, rebaseHeadingContributions}
import markit.plugins.standard.block.paragraph.{withMappedParagraphRaw, EditingParagraphNode}

public class I18nBlockParser <: ContinuationBlockParser {
    public prop acceptsIndentedStart: Bool { get() { return true } }
    private let facet: I18nBlockEditingFacet
    public I18nBlockParser(config!: I18nConfig = I18nConfig(), projectionFactory!: ?(PersistentDocumentVersion, ?NodeExportProjection, Array<Int64>) -> NodeExportProjection = None) {
        facet = I18nBlockEditingFacet(config: config, projectionFactory: projectionFactory)
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(facet) }
    public prop name: String {
        get() {
            return "I18nBlockParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "I18nPlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 80
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b':']
        }
    }

    public func tryStart(session: ParseSession, line: String): ?BlockFrame {
        var opening = parseOpening(session, line)
        var conditional = false
        var capturing = false
        if (!session.allowDeepIndentedBlockStart() && session.editingContext.isSome()) {
            let context = (session.editingContext.getOrThrow() as BlockEditingContext).getOrThrow()
            if (let Some(payload) <- context.readState("i18n.deep.fallback")) {
                if (let branch: I18nDeepFallbackCapture <- payload) {
                    capturing = true
                    if (branch.startByte == session.currentLineSpan().startByte) {
                        if (!branch.primary) { return None }
                        opening = parseOpeningLine(line, true)
                    }
                }
            }
        }
        if (opening.isNone() && !capturing && session.editingContext.isSome() && !session.allowDeepIndentedBlockStart()) {
            let context = (session.editingContext.getOrThrow() as BlockEditingContext).getOrThrow()
            if (BlockLineUtils.indentationWidth(line) > 4) {
                let candidate = parseOpeningLine(line, true)
                if (candidate.isSome()) {
                    opening = candidate; conditional = true
                }
            }
        }
        if (let Some(start) <- opening) {
            let state = I18nBlockState(
                start.languageId,
                start.universal,
                start.indentLevel,
                SourceLine(line, session.currentLineSpan(), terminated: session.currentSourceLine().terminated)
            )
            state.deepConditional = conditional
            if (conditional && !session.pendingParagraphLines.isEmpty()) { state.conditionalPrefix = Some(session.pendingParagraphSourceSpan()) }
            if (let Some(context) <- session.editingContext) {
                let syntax = facet.checkpoint(context).getOrThrow(); let closed = standardClosedKernelCheckpoint(session)
                state.recovery = Some(StandardBlockRecovery(standardLeafSessionCheckpoint(session), syntax, closed, syntax, closed))
            }
            return Some(BlockFrame(state))
        }
        return None
    }

    public func continueBlock(session: ParseSession, frame: BlockFrame, line: String): ContinueResult {
        let state = (frame.state as I18nBlockState).getOrThrow()
        if (isClosingLine(line, state.indentLevel)) {
            state.close(session.currentSourceLine())
            return Closed
        }

        state.addContentLine(SourceLine(
            BlockLineUtils.removeLeadingIndent(line, state.indentLevel),
            session.currentLineSpan(),
            terminated: session.currentSourceLine().terminated
        ))
        return Open
    }

    public func finalize(session: ParseSession, frame: BlockFrame): Node {
        let state = (frame.state as I18nBlockState).getOrThrow()
        if (!state.closed) {
            if (state.deepConditional && state.recovery.isSome()) {
                return finalizeEditing(session, state, primary: Some(fallbackParagraph(session, state)))
            }
            return fallbackParagraph(session, state)
        }
        if (state.recovery.isSome()) { return finalizeEditing(session, state) }

        let contentLines = ArrayList<String>()
        for (line in state.contentLines) {
            contentLines.add(line.text)
        }
        let content = String.join(contentLines.toArray(), delimiter: "\n")
        let node = if (state.universal) {
            session.attachNode(UniversalBlockNode(
                session.allocateNodeId(),
                state.sourceSpan,
                content
            ))
        } else {
            session.attachNode(I18nBlockNode(
                session.allocateNodeId(),
                state.sourceSpan,
                state.languageId,
                content
            ))
        }
        node.setRawContent(buildRawContent(state))

        if (!state.contentLines.isEmpty()) {
            let synthetic = SyntheticSourceBuilder.build(state.contentLines, preserveTrailingNewline: false)
            for (child in session.parseDetachedLines(synthetic.lines)) {
                child.attachSource(synthetic.source)
                freezeSyntheticRawContent(child)
                restoreSourceSpans(child, synthetic)
                node.addChild(child)
            }
        }
        return node
    }

    private func finalizeEditing(session: ParseSession, state: I18nBlockState, primary!: ?Node = None): Node {
        let context = (session.editingContext.getOrThrow() as BlockEditingContext).getOrThrow()
        let lines = state.contentLines; let id = session.allocateNodeId()
        let fallback: (Array<Node>, Int64) = if (state.deepConditional) {
            captureDeepFallback(session, context, state)
        } else { (Array<Node>(), state.sourceSpan.endByte) }
        let body = i18nLinesView(context, lines, false, "i18n.body:${id}")
        let rawLines = ArrayList<SourceLine>(); rawLines.add(state.openingLine)
        for (line in lines) { rawLines.add(line) }
        if (let Some(line) <- state.closingLine) { rawLines.add(line) }
        let raw = i18nLinesView(context, rawLines, true, "i18n.raw:${id}")
        let node: Node = session.attachNode(if (state.universal) {
            UniversalBlockNode(id, state.sourceSpan, "")
        } else { I18nBlockNode(id, state.sourceSpan, state.languageId, "") })
        let saved = state.recovery.getOrThrow()
        setI18nBlockData(node, I18nBlockEditingData(raw, body,
            StandardBlockRecovery(session.checkpoint(), saved.syntax, saved.kernel, saved.expectedExit, saved.expectedKernel), facet,
            deepFallbackIds: Array<Int64>(fallback[0].size, { at => fallback[0][at].id }),
            deepFallbackEnd: if (state.deepConditional) { Some(SourceAnchor(context.source.identity, fallback[1], affinity: AnchorAffinity.After)) } else { None },
            deepPrimaryIds: primary.map({ value => [value.id] }) ?? [],
            deepPrefixStart: state.conditionalPrefix.map({ span => SourceAnchor(context.source.identity, span.startByte, affinity: AnchorAffinity.Before) }),
            deepPrefixEnd: state.conditionalPrefix.map({ span => SourceAnchor(context.source.identity, span.endByte, affinity: AnchorAffinity.After) })))
        setI18nBlockFallback(node, fallback[0])
        if (let Some(value) <- primary) { setI18nBlockPrimary(node, [value]); return node }
        let detached = ArrayList<SourceLine>()
        for (i in 0..lines.size) {
            let line = lines[i]
            // The full synthetic mapper removes this wrapper's own indent;
            // retain any remaining child grammar indent in the physical span.
            let byteStart = line.span.endByte - line.text.size
            let runeStart = line.span.endRune - countLineRunes(line.text)
            detached.add(SourceLine(line.text, SourceSpan(
                if (byteStart < line.span.startByte) { line.span.startByte } else { byteStart }, line.span.endByte,
                if (runeStart < line.span.startRune) { line.span.startRune } else { runeStart }, line.span.endRune),
                terminated: i + 1 < lines.size && line.terminated))
        }
        let children = parseMappedHeadingContributions(session, { =>
            withMappedParagraphRaw(context, { => session.parseDetachedLines(detached) }, mappingIdentity: body.mappingIdentity)
        })
        for (child in children) { node.addChild(child) }
        rebaseHeadingContributions(session, children.toArray())
        return node
    }

    private func parseOpening(session: ParseSession, line: String): ?I18nBlockStart {
        return parseOpeningLine(line, session.allowDeepIndentedBlockStart())
    }
    private func parseOpeningLine(line: String, deepAllowed: Bool): ?I18nBlockStart {
        let indent = BlockLineUtils.indentationWidth(line)
        if (indent > 4 && !deepAllowed) {
            return None
        }
        let trimmed = line.trimAscii()
        if (!trimmed.startsWith(":::")) {
            return None
        }
        let languageId = if (trimmed.size > 3) {
            trimmed[3..].trimAscii()
        } else {
            ""
        }
        if (languageId.contains(" ")) {
            return None
        }
        return Some(I18nBlockStart(languageId, languageId.isEmpty(), indent))
    }

    private func probeDeepEnd(session: ParseSession, context: BlockEditingContext, start: Int64,
        opening: Int64, minimum: Int64, primary: Bool): Int64 {
        let cursor = I18nPhysicalLineCursor(context, start)
        session.sandboxProbe({ =>
            context.writeState("i18n.deep.fallback", I18nDeepFallbackCapture(opening, primary))
            session.parseDetachedPrefix({ => cursor.next() }, minimum, preserveBlockContext: true)
            return true
        })
        return cursor.lastContentEnd
    }
    private func captureDeepFallback(session: ParseSession, context: BlockEditingContext, state: I18nBlockState): (Array<Node>, Int64) {
        var minimum = state.sourceSpan.endByte
        let start = state.conditionalPrefix.map({ span => span.startByte }) ?? state.sourceSpan.startByte
        var rounds: Int64 = 0
        while (true) {
            let primary = probeDeepEnd(session, context, start, state.sourceSpan.startByte, minimum, true)
            let fallback = probeDeepEnd(session, context, start, state.sourceSpan.startByte, minimum, false)
            if (primary == fallback) { minimum = primary; break }
            let next = if (primary > fallback) { primary } else { fallback }
            if (next <= minimum || rounds > context.source.lineCount) { throw IllegalArgumentException("I18n grammar prefixes did not converge") }
            minimum = next; rounds += 1
        }
        let scope = context.beginSessionScope()
        let sandbox = session.symbolTables.beginLazySandbox()
        let reads = ArrayList<(Int64, Array<String>)>()
        try {
            context.writeState("i18n.deep.fallback", I18nDeepFallbackCapture(state.sourceSpan.startByte, false))
            let cursor = I18nPhysicalLineCursor(context, start)
            let parsed = session.parseDetachedPrefix({ => cursor.next() }, minimum, preserveBlockContext: true)
            for (node in parsed) { retainI18nFallbackReads(node, reads) }
            // Detached paragraph normalization trims its owner span. This
            // branch represents the original root grammar, whose owner raw
            // includes the real physical prefix; inline children stay mapped.
            for (node in parsed) {
                if (let paragraph: EditingParagraphNode <- node) {
                    let first = context.source.lineAt(context.source.coordinateAtByte(node.sourceSpan.startByte).getOrThrow().line).getOrThrow()
                    paragraph.sourceSpan = SourceSpan(first.startByte, node.sourceSpan.endByte,
                        context.source.coordinateAtByte(first.startByte).getOrThrow().runeOffset, node.sourceSpan.endRune)
                    paragraph.rawFollowsMappedView = false
                }
            }
            var after = cursor.lastAfterEnd
            for (node in parsed) { let nested = i18nCapturedEnd(context, node); if (nested > after) { after = nested } }
            return (parsed.toArray(), after)
        } finally {
            try { session.symbolTables.endSandbox(sandbox) } finally { scope.complete(false) }
            // These auxiliary paragraph snapshots remain real typed owners.
            // Keep their actual positive/negative and nested observations,
            // while all speculative writes/state above stay rolled back.
            // A later definition change can then replay just that snapshot.
            for ((owner, keys) in reads) { for (key in keys) { context.effects.read(key, owner) } }
        }
    }

    private func isClosingLine(line: String, openingIndent: Int64): Bool {
        let indent = BlockLineUtils.indentationWidth(line)
        if (indent > openingIndent) {
            return false
        }
        return line.trimAscii() == ":::"
    }

    private func fallbackParagraph(session: ParseSession, state: I18nBlockState): Node {
        let lines = ArrayList<SourceLine>()
        lines.add(state.openingLine)
        for (line in state.contentLines) {
            lines.add(line)
        }
        return session.createParagraphNode(lines, state.sourceSpan, ParagraphTermination.EndOfInput)
    }

    private func buildRawContent(state: I18nBlockState): String {
        let sb = StringBuilder()
        sb.append(state.openingLine.text)
        if (state.openingLine.terminated) {
            sb.append("\n")
        }
        for (line in state.contentLines) {
            sb.append(line.text)
            if (line.terminated) {
                sb.append("\n")
            }
        }
        if (let Some(line) <- state.closingLine) {
            sb.append(line.text)
            if (line.terminated) {
                sb.append("\n")
            }
        }
        return sb.toString()
    }

    private func restoreSourceSpans(node: Node, source: SyntheticSourceParseInput): Unit {
        node.sourceSpan = source.mapSpan(node.sourceSpan)
        for (child in node.children) {
            restoreSourceSpans(child, source)
        }
    }

    private func freezeSyntheticRawContent(node: Node): Unit {
        node.setRawContent(node.rawContent())
        for (child in node.children) {
            freezeSyntheticRawContent(child)
        }
    }
}

private func retainI18nFallbackReads(node: Node, reads: ArrayList<(Int64, Array<String>)>): Unit {
    if (let paragraph: EditingParagraphNode <- node) {
        if (let Some(snapshot) <- paragraph.initialSnapshot) {
            reads.add((snapshot.semanticOwnerId, snapshot.readChanges))
        }
    }
    for (child in node.children) { retainI18nFallbackReads(child, reads) }
    for (child in i18nBlockFallback(node)) { retainI18nFallbackReads(child, reads) }
    for (child in i18nBlockPrimary(node)) { retainI18nFallbackReads(child, reads) }
}
private func i18nCapturedEnd(context: BlockEditingContext, node: Node): Int64 {
    var end = node.sourceSpan.endByte
    if (let Some(data) <- i18nBlockData(node)) {
        if (let Some(anchor) <- data.deepFallbackEnd) { let value = context.resolve(anchor).getOrThrow(); if (value > end) { end = value } }
    }
    for (child in node.children) { let value = i18nCapturedEnd(context, child); if (value > end) { end = value } }
    for (child in i18nBlockFallback(node)) { let value = i18nCapturedEnd(context, child); if (value > end) { end = value } }
    for (child in i18nBlockPrimary(node)) { let value = i18nCapturedEnd(context, child); if (value > end) { end = value } }
    return end
}

private class I18nDeepFallbackCapture <: IncrementalStatePayload {
    public I18nDeepFallbackCapture(public let startByte: Int64, public let primary: Bool) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "i18n.deep.fallback-capture.v2:${startByte}:${primary}" }
}
private class I18nPhysicalLineCursor {
    private let context: BlockEditingContext
    private var row: Int64
    public var lastContentEnd: Int64
    public var lastAfterEnd: Int64
    public I18nPhysicalLineCursor(context: BlockEditingContext, start: Int64) {
        this.context = context; row = context.source.coordinateAtByte(start).getOrThrow().line
        lastContentEnd = start; lastAfterEnd = start
    }
    public func next(): ?SourceLine {
        if (row >= context.source.lineCount) { return None }
        let line = context.source.lineAt(row).getOrThrow(); row += 1
        if (line.startByte == context.source.byteLength && line.content.isEmpty() && line.lineEnding.isEmpty()) { return None }
        let end = line.startByte + line.content.size
        lastContentEnd = end; lastAfterEnd = end + line.lineEnding.size
        return Some(SourceLine(line.content, SourceSpan(line.startByte, end,
            context.source.coordinateAtByte(line.startByte).getOrThrow().runeOffset,
            context.source.coordinateAtByte(end).getOrThrow().runeOffset), terminated: !line.lineEnding.isEmpty()))
    }
}
private func countLineRunes(text: String): Int64 { var count: Int64 = 0; for (_ in text.runes()) { count += 1 }; return count }

private struct I18nBlockStart {
    public I18nBlockStart(public let languageId: String, public let universal: Bool, public let indentLevel: Int64) {}
}
