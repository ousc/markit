package markit.plugins.gfm.block.task_list

import std.collection.ArrayList
import markit.core.block.BlockState
import markit.core.source.{SourceLine, SourceSpan}
import markit.plugins.standard.editing.StandardBlockRecovery

public class TaskListBlockState <: BlockState {
    public let baseIndent: Int64
    public var tight: Bool = true
    public var editingRecovery: ?StandardBlockRecovery = None
    public var sourceSpan: SourceSpan
    public let items = ArrayList<TaskListItemData>()

    public TaskListBlockState(marker: TaskListMarker, sourceSpan: SourceSpan) {
        this.baseIndent = marker.indent
        this.sourceSpan = sourceSpan
    }

    public func addItem(marker: TaskListMarker, line: SourceLine): Unit {
        items.add(TaskListItemData(marker, line))
    }

    public func addContinuationLine(line: SourceLine): Unit {
        if (items.isEmpty()) {
            return
        }
        items[items.size - 1].addContinuationLine(line)
    }
}

public class TaskListItemData {
    public let marker: Byte
    public let checked: Bool
    public let indent: Int64
    public let leadingContent: String
    public let firstLineSpan: SourceSpan
    public let contentSpan: SourceSpan
    public let firstLineTerminated: Bool
    public var sourceSpan: SourceSpan
    public let continuationLines = ArrayList<SourceLine>()

    public TaskListItemData(marker: TaskListMarker, line: SourceLine) {
        this.marker = marker.marker
        this.checked = marker.checked
        this.indent = marker.indent
        this.leadingContent = marker.content
        this.firstLineSpan = line.span
        let text = marker.content.trimAscii()
        let leading = marker.content.size - marker.content.trimAsciiStart().size
        let start = line.span.endByte - marker.content.size + leading
        var runes: Int64 = 0; for (_ in marker.content.runes()) { runes += 1 }
        this.contentSpan = SourceSpan(start, start + text.size, line.span.endRune - runes + leading,
            line.span.endRune - (marker.content.size - marker.content.trimAsciiEnd().size))
        this.firstLineTerminated = line.terminated
        this.sourceSpan = line.span
    }

    public func addContinuationLine(line: SourceLine): Unit {
        continuationLines.add(line)
        sourceSpan = sourceSpan.merge(line.span)
    }

    public func endsWithTerminator(): Bool {
        if (!continuationLines.isEmpty()) {
            return continuationLines[continuationLines.size - 1].terminated
        }
        return firstLineTerminated
    }
}

public class TaskListMarker {
    public TaskListMarker(
        public let marker: Byte,
        public let checked: Bool,
        public let indent: Int64,
        public let content: String
    ) {}
}
