package markit.plugins.gfm.block.task_list

import std.collection.ArrayList
import markit.core.block.{BlockFrame, ContinuationBlockParser, ContinueResult}
import markit.core.nodes.Node
import markit.core.session.{ParagraphTermination, ParseSession}
import markit.core.source.{SourceLine, SourceSpan}
import markit.plugins.gfm.block.BlockLineUtils
import markit.plugins.standard.block.fenced_code_block.FencedCodeBlockParsingUtils
import markit.utils.TextRenderUtils
import markit.core.block.BlockEditingContext
import markit.core.editing.*
import markit.core.inline.*
import markit.plugins.standard.editing.*
import markit.plugins.standard.block.paragraph.EditingParagraphNode
import markit.plugins.standard.block.paragraph.withMappedParagraphRaw
import markit.plugins.standard.block.heading.{parseMappedHeadingContributions, rebaseHeadingContributions}

public class TaskListParser <: ContinuationBlockParser {
    private let facet = TaskListEditingFacet()
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(facet) }
    public prop name: String {
        get() {
            return "TaskListParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "TaskListPlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 60
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [b'-', b'*', b'+']
        }
    }

    public func tryStart(session: ParseSession, line: String): ?BlockFrame {
        if (let Some(marker) <- parseMarker(line)) {
            let state = TaskListBlockState(marker, session.currentLineSpan())
            if (let Some(context) <- session.editingContext) {
                let syntax = facet.checkpoint(context).getOrThrow(); let closed = standardClosedKernelCheckpoint(session)
                state.editingRecovery = Some(StandardBlockRecovery(session.checkpoint(), syntax, closed, syntax, closed))
            }
            state.addItem(marker, session.currentSourceLine())
            return Some(BlockFrame(state))
        }
        return None
    }

    public func continueBlock(session: ParseSession, frame: BlockFrame, line: String): ContinueResult {
        let state = (frame.state as TaskListBlockState).getOrThrow()
        let lineSpan = session.currentLineSpan()

        if (line.trimAscii().isEmpty()) {
            state.tight = false
            state.sourceSpan = state.sourceSpan.merge(lineSpan)
            state.addContinuationLine(session.currentSourceLine())
            return Open
        }

        if (let Some(marker) <- parseMarker(line)) {
            if (marker.indent == state.baseIndent) {
                state.sourceSpan = state.sourceSpan.merge(lineSpan)
                state.addItem(marker, session.currentSourceLine())
                return Open
            }
            if (marker.indent > state.baseIndent) {
                state.sourceSpan = state.sourceSpan.merge(lineSpan)
                state.addContinuationLine(session.currentSourceLine())
                return Open
            }
            return ClosedAndReprocess
        }

        if (BlockLineUtils.indentationWidth(line) > state.baseIndent) {
            state.sourceSpan = state.sourceSpan.merge(lineSpan)
            state.addContinuationLine(session.currentSourceLine())
            return Open
        }

        return ClosedAndReprocess
    }

    public func finalize(session: ParseSession, frame: BlockFrame): Node {
        let closingLine = session.currentSourceLine()
        let state = (frame.state as TaskListBlockState).getOrThrow()
        if (state.editingRecovery.isSome()) { return finalizeEditing(session, state) }
        let node = session.attachNode(TaskListNode(
            session.allocateNodeId(),
            state.sourceSpan,
            state.tight,
            state.baseIndent
        ))

        let itemRawContents = ArrayList<String>()
        for (i in 0..state.items.size) {
            let item = state.items[i]
            let itemContent = item.leadingContent.trimAscii()
            let itemNode = session.attachNode(TaskListItemNode(
                session.allocateNodeId(),
                item.sourceSpan,
                itemContent,
                item.indent,
                item.checked,
                item.marker
            ))
            buildItemChildren(session, state, item, itemNode)
            let itemRaw = buildItemRawContent(item, i == state.items.size - 1)
            itemNode.setRawContent(itemRaw)
            itemRawContents.add(itemRaw)
            node.addChild(itemNode)
        }

        if (!itemRawContents.isEmpty()) {
            node.setRawContent(String.join(itemRawContents.toArray(), delimiter: ""))
        }

        session.beginLine(closingLine)
        return node
    }

    private func finalizeEditing(session: ParseSession, state: TaskListBlockState): Node {
        let context = (session.editingContext.getOrThrow() as BlockEditingContext).getOrThrow()
        let saved = state.editingRecovery.getOrThrow()
        let recovery = StandardBlockRecovery(session.checkpoint(), saved.syntax, saved.kernel, saved.expectedExit, saved.expectedKernel)
        let id = session.allocateNodeId(); let children = ArrayList<Node>(); let rawParts = ArrayList<InlineTextView>()
        var looseItems: Int64 = 0
        for (at in 0..state.items.size) {
            let item = state.items[at]; let childId = session.allocateNodeId()
            let raw = taskListRawView(context, item, at == state.items.size - 1, childId); rawParts.add(raw)
            let content = MappedInlineTextView([RopeInlineTextView(context.source, item.contentSpan.startByte, item.contentSpan.endByte)],
                context.source.identity, "task-list.content:${childId}")
            var loose: Int64 = 0
            for (line in item.continuationLines) { if (line.text.trimAscii().isEmpty()) { loose = 1; break } }
            looseItems += loose
            let data = TaskListEditingData(raw, recovery, facet, content: Some(content), inlineOnly: item.continuationLines.isEmpty(),
                contentStart: Some(SourceAnchor(context.source.identity, item.contentSpan.startByte, affinity: AnchorAffinity.Before)), looseItems: loose)
            let child = session.attachNode(TaskListItemNode(childId, item.sourceSpan, "", item.indent, item.checked, item.marker, editingData: Some(data)))
            parseMappedHeadingContributions(session, { => withMappedParagraphRaw(context, { =>
                buildItemChildren(session, state, item, child); return ArrayList<Node>()
            }, mappingIdentity: raw.mappingIdentity) })
            for (paragraph in child.children) {
                if (let mapped: EditingParagraphNode <- paragraph) {
                    let a = standardProjectMappedRaw(raw, SourceAnchor(context.source.identity, mapped.sourceSpan.startByte, affinity: AnchorAffinity.Before), context).getOrThrow()
                    let b = standardProjectMappedRaw(raw, SourceAnchor(context.source.identity, mapped.sourceSpan.endByte, affinity: AnchorAffinity.After), context).getOrThrow()
                    mapped.rawMappedView = Some(MappedInlineTextView([InlineTextWindow(raw, a, b)], context.source.identity, "task-list.paragraph:${mapped.id}"))
                }
            }
            children.add(child)
        }
        let raw = MappedInlineTextView(rawParts.toArray(), context.source.identity, "task-list.raw:${id}")
        let data = TaskListEditingData(raw, recovery, facet, looseItems: looseItems)
        let node = session.attachNode(TaskListNode(id, state.sourceSpan, state.tight, state.baseIndent, editingData: Some(data)))
        for (child in children) { node.addChild(child) }; rebaseHeadingContributions(session, children.toArray())
        return node
    }

    private func parseMarker(line: String): ?TaskListMarker {
        let indent = BlockLineUtils.indentationWidth(line)
        if (indent >= line.size) {
            return None
        }

        let marker = line[indent]
        if (marker != b'-' && marker != b'*' && marker != b'+') {
            return None
        }
        var index = indent + 1
        if (index >= line.size || (line[index] != b' ' && line[index] != b'\t')) {
            return None
        }
        while (index < line.size && (line[index] == b' ' || line[index] == b'\t')) {
            index += 1
        }
        if (index + 2 >= line.size || line[index] != b'[' || line[index + 2] != b']') {
            return None
        }
        let checkedByte = line[index + 1]
        let checked = if (checkedByte == b' ') {
            false
        } else if (checkedByte == b'x' || checkedByte == b'X') {
            true
        } else {
            return None
        }
        index += 3
        if (index < line.size && (line[index] == b' ' || line[index] == b'\t')) {
            index += 1
        }
        let content = if (index < line.size) { line[index..] } else { "" }
        return Some(TaskListMarker(marker, checked, indent, content))
    }

    private func buildItemChildren(
        session: ParseSession,
        state: TaskListBlockState,
        item: TaskListItemData,
        itemNode: Node
    ): Unit {
        let leadText = item.leadingContent.trimAscii()
        let paragraphLines = ArrayList<SourceLine>()
        var paragraphSpan: ?SourceSpan = None

        if (!leadText.isEmpty()) {
            paragraphLines.add(SourceLine(leadText, item.contentSpan))
            paragraphSpan = Some(item.contentSpan)
        }

        let detachedLines = ArrayList<SourceLine>()
        var detachedMode = false

        for (line in item.continuationLines) {
            let trimmed = line.text.trimAscii()
            if (detachedMode) {
                detachedLines.add(line)
                continue
            }
            if (trimmed.isEmpty()) {
                detachedMode = true
                detachedLines.add(line)
                continue
            }
            if (startsDetachedBlock(session, state, line.text)) {
                detachedMode = true
                detachedLines.add(line)
                continue
            }
            if (!paragraphLines.isEmpty()) {
                paragraphLines.add(SourceLine(trimmed, line.span, terminated: line.terminated))
                paragraphSpan = match (paragraphSpan) {
                    case Some(span) => Some(span.merge(line.span))
                    case None => Some(line.span)
                }
            } else {
                detachedMode = true
                detachedLines.add(line)
            }
        }

        if (!paragraphLines.isEmpty() && detachedLines.isEmpty() && paragraphLines.size == 1) {
            if (session.editingContext.isSome()) {
                let lines = ArrayList<SourceLine>(); lines.add(SourceLine(paragraphLines[0].text, paragraphLines[0].span))
                itemNode.addChild(session.createParagraphNode(lines, paragraphLines[0].span, ParagraphTermination.EndOfInput))
            } else { session.appendInlineChildren(itemNode, paragraphLines[0].text, paragraphLines[0].span) }
        } else if (!paragraphLines.isEmpty()) {
            let normalized = ArrayList<SourceLine>()
            for (i in 0..paragraphLines.size) {
                let line = paragraphLines[i]
                normalized.add(SourceLine(
                    line.text,
                    line.span,
                    terminated: i < paragraphLines.size - 1
                ))
            }
            let termination = if (detachedLines.isEmpty()) {
                ParagraphTermination.EndOfInput
            } else {
                ParagraphTermination.BlockBoundary
            }
            itemNode.addChild(
                session.createParagraphNode(normalized, paragraphSpan ?? item.firstLineSpan, termination)
            )
        }

        let normalizedDetachedLines = normalizeDetachedLines(detachedLines)
        if (!normalizedDetachedLines.isEmpty()) {
            for (child in session.parseDetachedLines(normalizedDetachedLines)) {
                itemNode.addChild(child)
            }
        }
    }

    private func startsDetachedBlock(session: ParseSession, state: TaskListBlockState, line: String): Bool {
        if (line.trimAscii().isEmpty()) {
            return true
        }
        if (let Some(marker) <- parseMarker(line)) {
            return marker.indent > state.baseIndent
        }
        if (session.editingContext.isSome()) { return session.startsRegisteredBlock(line) }
        return FencedCodeBlockParsingUtils.detectOpeningFence(line).isSome() ||
            startsNestedHeading(line) ||
            startsNestedDivider(line)
    }

    private func startsNestedHeading(line: String): Bool {
        let trimmed = line.trimAscii()
        if (trimmed.isEmpty() || trimmed[0] != b'#') {
            return false
        }
        var index: Int64 = 0
        while (index < trimmed.size && trimmed[index] == b'#') {
            index += 1
        }
        return index >= 1 && index <= 6 && (index >= trimmed.size || trimmed[index] == b' ' || trimmed[index] == b'\t')
    }

    private func startsNestedDivider(line: String): Bool {
        let trimmed = line.trimAscii()
        if (trimmed.isEmpty()) {
            return false
        }
        let marker = trimmed[0]
        if (marker != b'-' && marker != b'*' && marker != b'_') {
            return false
        }
        var count: Int64 = 0
        for (byte in trimmed) {
            if (byte == marker) {
                count += 1
            } else if (byte != b' ' && byte != b'\t') {
                return false
            }
        }
        return count >= 3
    }

    private func normalizeDetachedLines(lines: ArrayList<SourceLine>): ArrayList<SourceLine> {
        let normalized = ArrayList<SourceLine>()
        if (lines.isEmpty()) {
            return normalized
        }

        var minIndent: ?Int64 = None
        for (line in lines) {
            if (line.text.trimAscii().isEmpty()) {
                continue
            }
            let indent = BlockLineUtils.indentationWidth(line.text)
            minIndent = match (minIndent) {
                case Some(current) => Some(if (indent < current) { indent } else { current })
                case None => Some(indent)
            }
        }

        let indentToRemove = minIndent ?? 0
        for (line in lines) {
            if (line.text.trimAscii().isEmpty()) {
                normalized.add(SourceLine("", line.span, terminated: line.terminated))
            } else {
                normalized.add(SourceLine(
                    BlockLineUtils.removeLeadingIndent(line.text, indentToRemove),
                    line.span,
                    terminated: line.terminated
                ))
            }
        }
        return normalized
    }

    private func buildItemRawContent(item: TaskListItemData, isLast: Bool): String {
        let sb = StringBuilder()
        sb.append(renderItemOpeningLine(item))
        for (line in item.continuationLines) {
            sb.append("\n")
            sb.append(line.text)
        }
        if (!isLast || item.endsWithTerminator()) {
            sb.append("\n")
        }
        return sb.toString()
    }

    private func renderItemOpeningLine(item: TaskListItemData): String {
        let indent = TextRenderUtils.indentSpaces(item.indent)
        return indent + String.fromUtf8([item.marker]) + " [" + if (item.checked) { "x" } else { " " } + "] " + item.leadingContent
    }
}
