package markit.plugins.standard.block.list

import std.collection.ArrayList
import markit.core.block.{BlockState, RestorableBlockState}
import markit.plugins.standard.editing.StandardBlockRecovery
import markit.core.source.{SourceLine, SourceSpan}

public class ListBlockState <: RestorableBlockState {
    public var recovery: ?StandardBlockRecovery = None
    public let ordered: Bool
    public let baseIndent: Int64
    public let delimiter: Byte
    public let startNumber: Int64
    public var tight: Bool = true
    public var sourceSpan: SourceSpan
    public let items = ArrayList<ListItemData>()
    public let pendingBlankLines = ArrayList<SourceLine>()

    public ListBlockState(marker: ListMarker, sourceSpan: SourceSpan) {
        this.ordered = marker.ordered
        this.baseIndent = marker.indent
        this.delimiter = marker.delimiter
        this.startNumber = marker.number
        this.sourceSpan = sourceSpan
    }

    public func copyBlockState(): BlockState {
        let marker = ListMarker(ordered, delimiter, delimiter, startNumber, baseIndent, "", 0, 0, 0, 0)
        let copy = ListBlockState(marker, sourceSpan)
        copy.tight = tight; copy.recovery = recovery
        for (item in items) { copy.items.add(item.copyItem()) }
        for (line in pendingBlankLines) { copy.pendingBlankLines.add(line) }
        return copy
    }
    public prop blockStateFingerprint: String {
        get() {
            let text = StringBuilder()
            text.append("${ordered}:${baseIndent}:${delimiter}:${startNumber}:${tight}:")
            for (item in items) {
                text.append("${item.number}:${item.marker}:${item.delimiter}:${item.indent}:${item.leadingContent.size}:${item.leadingContent};")
                for (line in item.continuationLines) { text.append("${line.text.size}:${line.text}:${line.terminated};") }
            }
            for (line in pendingBlankLines) { text.append("blank:${line.text.size}:${line.text}:${line.terminated};") }
            return text.toString()
        }
    }
    public func addItem(marker: ListMarker, line: SourceLine): Unit {
        items.add(ListItemData(marker, line))
    }

    public func addContinuationLine(line: SourceLine): Unit {
        if (items.isEmpty()) {
            return
        }
        items[items.size - 1].addContinuationLine(line)
    }

    public func addPendingBlankLine(line: SourceLine): Unit {
        pendingBlankLines.add(line)
    }

    public func clearPendingBlankLines(): Unit {
        pendingBlankLines.clear()
    }
}

public class ListItemData {
    public let number: Int64
    public let marker: Byte
    public let delimiter: Byte
    public let indent: Int64
    public let leadingContent: String
    public let firstLineSpan: SourceSpan
    public let firstLineContentSpan: SourceSpan
    public let firstLineTerminated: Bool
    public let firstLineText: String
    public var sourceSpan: SourceSpan
    public let continuationLines = ArrayList<SourceLine>()

    public ListItemData(marker: ListMarker, line: SourceLine) {
        this.number = marker.number
        this.marker = marker.marker
        this.delimiter = marker.delimiter
        this.indent = marker.indent
        this.leadingContent = marker.content
        this.firstLineSpan = line.span
        this.firstLineText = line.text
        let removedPrefix = line.span.endByte - line.span.startByte - line.text.size
        this.firstLineContentSpan = SourceSpan(
            line.span.startByte + removedPrefix + marker.contentStartByte,
            line.span.startByte + removedPrefix + marker.contentEndByte,
            line.span.startRune + removedPrefix + marker.contentStartRune,
            line.span.startRune + removedPrefix + marker.contentEndRune
        )
        this.firstLineTerminated = line.terminated
        this.sourceSpan = line.span
    }

    public func addContinuationLine(line: SourceLine): Unit {
        continuationLines.add(line)
        sourceSpan = sourceSpan.merge(line.span)
    }

    public func copyItem(): ListItemData {
        let removedPrefix = firstLineSpan.endByte - firstLineSpan.startByte - firstLineText.size
        let marker = ListMarker(number > 0, this.marker, delimiter, number, indent, leadingContent,
            firstLineContentSpan.startByte - firstLineSpan.startByte - removedPrefix, firstLineContentSpan.endByte - firstLineSpan.startByte - removedPrefix,
            firstLineContentSpan.startRune - firstLineSpan.startRune - removedPrefix, firstLineContentSpan.endRune - firstLineSpan.startRune - removedPrefix)
        let copy = ListItemData(marker, SourceLine(firstLineText, firstLineSpan, terminated: firstLineTerminated))
        copy.sourceSpan = sourceSpan
        for (line in continuationLines) { copy.continuationLines.add(line) }
        return copy
    }
    public func endsWithTerminator(): Bool {
        if (!continuationLines.isEmpty()) {
            return continuationLines[continuationLines.size - 1].terminated
        }
        return firstLineTerminated
    }
}

public class ListMarker {
    public ListMarker(
        public let ordered: Bool,
        public let marker: Byte,
        public let delimiter: Byte,
        public let number: Int64,
        public let indent: Int64,
        public let content: String,
        public let contentStartByte: Int64,
        public let contentEndByte: Int64,
        public let contentStartRune: Int64,
        public let contentEndRune: Int64
    ) {}
}
