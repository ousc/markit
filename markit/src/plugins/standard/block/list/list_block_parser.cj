package markit.plugins.standard.block.list

import std.collection.ArrayList
import markit.core.block.{BlockFrame, ContinuationBlockParser, ContinueResult}
import markit.core.nodes.Node
import markit.plugins.standard.block.paragraph.ParagraphNode
import markit.plugins.standard.block.fenced_code_block.FencedCodeBlockParsingUtils
import markit.core.session.{ParagraphTermination, ParseSession}
import markit.core.source.{SourceLine, SourceSpan}
import markit.utils.TextRenderUtils
import markit.core.editing.*
import markit.core.block.BlockEditingContext
import markit.core.inline.{InlineTextView, MappedInlineTextView, RopeInlineTextView, InlineTextWindow}
import markit.plugins.standard.editing.{StandardBlockRecovery, standardClosedKernelCheckpoint, standardProjectMappedRaw}
import markit.plugins.standard.block.heading.{parseMappedHeadingContributions, rebaseHeadingContributions}
import markit.plugins.standard.block.paragraph.{withMappedParagraphRaw, EditingParagraphNode}

public class ListBlockParser <: ContinuationBlockParser {
    private let facet = ListEditingFacet()
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(facet) }
    public prop name: String {
        get() {
            return "ListBlockParser"
        }
    }

    public prop ownerPlugin: String {
        get() {
            return "ListPlugin"
        }
    }

    public prop priority: Int64 {
        get() {
            return 80
        }
    }

    public prop startBytes: Array<Byte> {
        get() {
            return [
                b'-', b'*', b'+',
                b'0', b'1', b'2', b'3', b'4',
                b'5', b'6', b'7', b'8', b'9'
            ]
        }
    }

    public func tryStart(session: ParseSession, line: String): ?BlockFrame {
        if (let Some(marker) <- parseMarker(line)) {
            let state = ListBlockState(marker, session.currentLineSpan())
            if (let Some(context) <- session.editingContext) {
                let syntax = facet.checkpoint(context).getOrThrow(); let closed = standardClosedKernelCheckpoint(session)
                state.recovery = Some(StandardBlockRecovery(session.checkpoint(), syntax, closed, syntax, closed))
            }
            state.addItem(marker, session.currentSourceLine())
            return Some(BlockFrame(state))
        }
        return None
    }

    public func continueBlock(session: ParseSession, frame: BlockFrame, line: String): ContinueResult {
        let state = (frame.state as ListBlockState).getOrThrow()
        let lineSpan = session.currentLineSpan()

        if (line.trimAscii().isEmpty()) {
            state.addPendingBlankLine(session.currentSourceLine())
            return Open
        }

        if (let Some(marker) <- parseMarker(line)) {
            if (isSiblingItem(state, marker)) {
                flushPendingBlankLines(state)
                state.sourceSpan = state.sourceSpan.merge(lineSpan)
                state.addItem(marker, session.currentSourceLine())
                return Open
            }

            if (marker.indent > state.baseIndent) {
                flushPendingBlankLines(state)
                state.sourceSpan = state.sourceSpan.merge(lineSpan)
                state.addContinuationLine(session.currentSourceLine())
                return Open
            }

            return ClosedAndReprocess
        }

        if (indentOf(line) > state.baseIndent) {
            flushPendingBlankLines(state)
            state.sourceSpan = state.sourceSpan.merge(lineSpan)
            state.addContinuationLine(session.currentSourceLine())
            return Open
        }

        return ClosedAndReprocess
    }

    private func flushPendingBlankLines(state: ListBlockState): Unit {
        if (state.pendingBlankLines.isEmpty()) {
            return
        }

        state.tight = false
        for (blank in state.pendingBlankLines) {
            state.sourceSpan = state.sourceSpan.merge(blank.span)
            state.addContinuationLine(blank)
        }
        state.clearPendingBlankLines()
    }

    public func finalize(session: ParseSession, frame: BlockFrame): Node {
        let closingLine = session.currentSourceLine()
        let state = (frame.state as ListBlockState).getOrThrow()
        flushPendingBlankLines(state)
        if (state.recovery.isSome()) { return finalizeEditing(session, state) }
        let node: Node = if (state.ordered) {
            session.attachNode(OrderedListNode(
                session.allocateNodeId(),
                state.sourceSpan,
                state.tight,
                state.baseIndent,
                state.startNumber,
                state.delimiter
            ))
        } else {
            session.attachNode(UnorderedListNode(
                session.allocateNodeId(),
                state.sourceSpan,
                state.tight,
                state.baseIndent
            ))
        }

        let itemRawContents = ArrayList<String>()
        for (i in 0..state.items.size) {
            let item = state.items[i]
            let itemContent = item.leadingContent.trimAscii()
            let itemNode: Node = if (state.ordered) {
                session.attachNode(OrderedListItemNode(
                    session.allocateNodeId(),
                    item.sourceSpan,
                    itemContent,
                    item.indent,
                    item.number,
                    item.delimiter
                ))
            } else {
                session.attachNode(UnorderedListItemNode(
                    session.allocateNodeId(),
                    item.sourceSpan,
                    itemContent,
                    item.indent,
                    item.marker
                ))
            }
            buildItemChildren(session, state, item, itemNode)
            let itemRaw = buildItemRawContent(item, i == state.items.size - 1)
            itemNode.setRawContent(itemRaw)
            itemRawContents.add(itemRaw)
            node.addChild(itemNode)
        }

        if (!itemRawContents.isEmpty()) {
            node.setRawContent(String.join(itemRawContents.toArray(), delimiter: ""))
        }
        // Nested legacy parsers may leave their last active line in session.
        // The outer continuation kernel reprocesses this original closing line.
        session.beginLine(closingLine)
        return node
    }

    private func finalizeEditing(session: ParseSession, state: ListBlockState): Node {
        let context = (session.editingContext.getOrThrow() as BlockEditingContext).getOrThrow()
        let saved = state.recovery.getOrThrow()
        let recovery = StandardBlockRecovery(session.checkpoint(), saved.syntax, saved.kernel, saved.expectedExit, saved.expectedKernel)
        let listId = session.allocateNodeId()
        let children = ArrayList<Node>(); let rawParts = ArrayList<InlineTextView>()
        var looseItems: Int64 = 0
        for (i in 0..state.items.size) {
            let item = state.items[i]; let id = session.allocateNodeId()
            let raw = listItemRawView(context, item, i == state.items.size - 1, id)
            rawParts.add(raw)
            let content = MappedInlineTextView([RopeInlineTextView(context.source,
                item.firstLineContentSpan.startByte, item.firstLineContentSpan.endByte)], context.source.identity, "list.content:${id}")
            let inlineOnly = item.continuationLines.isEmpty()
            var loose: Int64 = 0
            for (line in item.continuationLines) { if (line.text.trimAscii().isEmpty()) { loose = 1; break } }
            looseItems += loose
            let data = ListEditingData(raw, recovery, facet, inlineOnly: inlineOnly, content: Some(content), looseItems: loose,
                contentStart: Some(SourceAnchor(context.source.identity, item.firstLineContentSpan.startByte, affinity: AnchorAffinity.Before)),
                contentEnd: Some(SourceAnchor(context.source.identity, item.firstLineContentSpan.endByte, affinity: AnchorAffinity.Before)))
            let child: Node = session.attachNode(if (state.ordered) {
                OrderedListItemNode(id, item.sourceSpan, "", item.indent, item.number, item.delimiter)
            } else { UnorderedListItemNode(id, item.sourceSpan, "", item.indent, item.marker) })
            var itemCarrier = (child as EditingListCarrier).getOrThrow()
            itemCarrier.listData = Some(data)
            parseMappedHeadingContributions(session, { => withMappedParagraphRaw(context, { =>
                buildItemChildren(session, state, item, child); return ArrayList<Node>()
            }, mappingIdentity: raw.mappingIdentity) })
            for (paragraph in child.children) {
                if (let mapped: EditingParagraphNode <- paragraph) {
                    let a = standardProjectMappedRaw(raw, SourceAnchor(context.source.identity,
                        mapped.sourceSpan.startByte, affinity: AnchorAffinity.Before), context).getOrThrow()
                    let b = standardProjectMappedRaw(raw, SourceAnchor(context.source.identity,
                        mapped.sourceSpan.endByte, affinity: AnchorAffinity.After), context).getOrThrow()
                    mapped.rawMappedView = Some(MappedInlineTextView([InlineTextWindow(raw, a, b)],
                        context.source.identity, "list.paragraph.raw:${mapped.id}"))
                }
            }
            children.add(child)
        }
        let raw = MappedInlineTextView(rawParts.toArray(), context.source.identity, "list.raw:${listId}")
        let data = ListEditingData(raw, recovery, facet, looseItems: looseItems)
        let node: Node = session.attachNode(if (state.ordered) {
            OrderedListNode(listId, state.sourceSpan, state.tight, state.baseIndent, state.startNumber, state.delimiter)
        } else { UnorderedListNode(listId, state.sourceSpan, state.tight, state.baseIndent) })
        var listCarrier = (node as EditingListCarrier).getOrThrow()
        listCarrier.listData = Some(data)
        for (child in children) { node.addChild(child) }
        rebaseHeadingContributions(session, children.toArray())
        return node
    }
    private func buildItemChildren(
        session: ParseSession,
        state: ListBlockState,
        item: ListItemData,
        itemNode: Node
    ): Unit {
        let leadText = item.leadingContent.trimAscii()
        let paragraphLines = ArrayList<SourceLine>()
        var paragraphSpan: ?SourceSpan = None

        if (!leadText.isEmpty()) {
            paragraphLines.add(SourceLine(leadText, item.firstLineContentSpan, terminated: item.firstLineTerminated))
            paragraphSpan = Some(item.firstLineContentSpan)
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
                let trimmedLine = trimmedSourceLine(line)
                paragraphLines.add(trimmedLine)
                paragraphSpan = match (paragraphSpan) {
                    case Some(span) => Some(span.merge(trimmedLine.span))
                    case None => Some(trimmedLine.span)
                }
            } else {
                detachedMode = true
                detachedLines.add(line)
            }
        }

        if (!paragraphLines.isEmpty() && detachedLines.isEmpty() && paragraphLines.size == 1) {
            addSingleLineItemChildren(session, paragraphLines[0], itemNode)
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
                EndOfInput
            } else {
                BlockBoundary
            }
            itemNode.addChild(
                session.createParagraphNode(normalized, paragraphSpan ?? item.firstLineSpan, termination)
            )
        }

        let normalizedDetachedLines = normalizeDetachedLines(session, detachedLines)
        if (!normalizedDetachedLines.isEmpty()) {
            for (child in session.parseDetachedLines(normalizedDetachedLines)) {
                itemNode.addChild(child)
            }
        }
    }

    private func addSingleLineItemChildren(session: ParseSession, line: SourceLine, itemNode: Node): Unit {
        if (session.editingContext.isSome()) {
            let lines = ArrayList<SourceLine>(); lines.add(SourceLine(line.text, line.span, terminated: false))
            itemNode.addChild(session.createParagraphNode(lines, line.span, EndOfInput)); return
        }
        let inlineChildren = session.parseInline(line.text, line.span)
        if (inlineChildren.isEmpty()) {
            return
        }

        if (inlineChildren.size == 1 && inlineChildren[0].kind == "Text") {
            itemNode.addChild(inlineChildren[0])
            return
        }

        let paragraph = session.attachNode(ParagraphNode(
            session.allocateNodeId(),
            line.span,
            line.text
        ))
        for (child in inlineChildren) {
            paragraph.addChild(child)
        }
        itemNode.addChild(paragraph)
    }

    private func normalizeDetachedLines(session: ParseSession, lines: ArrayList<SourceLine>): ArrayList<SourceLine> {
        let normalized = ArrayList<SourceLine>()
        if (lines.isEmpty()) {
            return normalized
        }

        var minIndent: ?Int64 = None
        for (line in lines) {
            if (line.text.trimAscii().isEmpty()) {
                continue
            }
            let indent = indentOf(line.text)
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
                let text = removeLeadingIndent(line.text, indentToRemove)
                // The block owns the original indentation. Its inline content
                // uses the separately derived physical content coordinates.
                normalized.add(SourceLine(text, line.span, terminated: line.terminated))
            }
        }
        return normalized
    }

    private func startsDetachedBlock(session: ParseSession, state: ListBlockState, line: String): Bool {
        if (line.trimAscii().isEmpty()) {
            return true
        }

        if (let Some(marker) <- parseMarker(line)) {
            return marker.indent > state.baseIndent
        }

        if (session.editingContext.isSome()) { return session.startsRegisteredBlock(line) }
        return startsNestedFence(line) || startsNestedHeading(line) || startsNestedDivider(line) || session.startsRegisteredBlock(line)
    }

    private func isSiblingItem(state: ListBlockState, marker: ListMarker): Bool {
        if (marker.ordered != state.ordered) {
            return false
        }
        if (marker.indent != state.baseIndent) {
            return false
        }
        if (state.ordered) {
            return marker.delimiter == state.delimiter
        }
        return true
    }

    public func parseMarker(line: String): ?ListMarker {
        let indent = indentOf(line)
        if (indent >= line.size) {
            return None
        }

        let first = line[indent]
        if (first == b'-' || first == b'*' || first == b'+') {
            let after = indent + 1
            if (after < line.size && line[after] != b' ' && line[after] != b'\t') {
                return None
            }
            if (first != b'+' && isDividerLike(line[indent..])) {
                return None
            }
            let content = contentAfterMarker(line, after)
            return Some(ListMarker(
                false,
                first,
                first,
                0,
                indent,
                content.text,
                content.startByte,
                content.endByte,
                content.startRune,
                content.endRune
            ))
        }

        if (first < b'0' || first > b'9') {
            return None
        }

        var index = indent
        var number: Int64 = 0
        while (index < line.size && line[index] >= b'0' && line[index] <= b'9') {
            number = number * 10 + (Int64(line[index]) - Int64(b'0'))
            index += 1
        }

        if (index >= line.size || (line[index] != b'.' && line[index] != b')')) {
            return None
        }

        let delimiter = line[index]
        index += 1
        if (index < line.size && line[index] != b' ' && line[index] != b'\t') {
            return None
        }

        let content = contentAfterMarker(line, index)
        return Some(ListMarker(
            true,
            delimiter,
            delimiter,
            number,
            indent,
            content.text,
            content.startByte,
            content.endByte,
            content.startRune,
            content.endRune
        ))
    }

    private func contentAfterMarker(line: String, markerEnd: Int64): ListMarkerContent {
        var start = markerEnd
        while (start < line.size && (line[start] == b' ' || line[start] == b'\t')) {
            start += 1
        }

        var end = line.size
        while (end > start && (line[end - 1] == b' ' || line[end - 1] == b'\t')) {
            end -= 1
        }

        let text = if (start < end) { line[start..end] } else { "" }
        let startRune = countRunes(line[0..start])
        let endRune = startRune + countRunes(text)
        return ListMarkerContent(text, start, end, startRune, endRune)
    }

    private func indentOf(line: String): Int64 {
        return FencedCodeBlockParsingUtils.indentationWidth(line)
    }

    private func removeLeadingIndent(line: String, indent: Int64): String {
        return FencedCodeBlockParsingUtils.removeLeadingIndent(line, indent)
    }

    private func startsNestedFence(line: String): Bool {
        return FencedCodeBlockParsingUtils.detectOpeningFence(line).isSome()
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
        return isDividerLike(trimmed)
    }

    private func isDividerLike(text: String): Bool {
        let trimmed = text.trimAscii()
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

    private func buildItemRawContent(item: ListItemData, isLast: Bool): String {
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

    private func renderItemOpeningLine(item: ListItemData): String {
        let indent = TextRenderUtils.indentSpaces(item.indent)
        if (item.number > 0) {
            return indent + item.number.toString() + String.fromUtf8([item.delimiter]) + " " + item.leadingContent
        }
        return indent + String.fromUtf8([item.marker]) + " " + item.leadingContent
    }

    private func trimmedSourceLine(line: SourceLine): SourceLine {
        var start: Int64 = 0
        var end = line.text.size
        while (start < end && (line.text[start] == b' ' || line.text[start] == b'\t')) {
            start += 1
        }
        while (end > start && (line.text[end - 1] == b' ' || line.text[end - 1] == b'\t')) {
            end -= 1
        }

        let text = if (start < end) { line.text[start..end] } else { "" }
        let startRune = countRunes(line.text[0..start])
        let textRunes = countRunes(text)
        return SourceLine(
            text,
            SourceSpan(
                line.span.startByte + start,
                line.span.startByte + end,
                line.span.startRune + startRune,
                line.span.startRune + startRune + textRunes
            ),
            terminated: line.terminated
        )
    }

    private func countRunes(text: String): Int64 {
        var count: Int64 = 0
        for (_ in text.runes()) {
            count += 1
        }
        return count
    }
}

private class ListMarkerContent {
    public ListMarkerContent(
        public let text: String,
        public let startByte: Int64,
        public let endByte: Int64,
        public let startRune: Int64,
        public let endRune: Int64
    ) {}
}
