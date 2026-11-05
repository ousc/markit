package markit.plugins.gfm.block.alphabetic_list

import std.collection.ArrayList
import markit.core.block.BlockState
import markit.core.source.{SourceLine, SourceSpan}
import markit.plugins.standard.editing.StandardBlockRecovery

public class AlphabeticListBlockState <: BlockState {
    public let baseIndent: Int64
    public let startLetter: Byte
    public let isUpperCase: Bool
    public let delimiter: Byte
    public var expectedLetter: Byte
    public var tight: Bool = true
    public var editingRecovery: ?StandardBlockRecovery = None
    public var sourceSpan: SourceSpan
    public let items = ArrayList<AlphabeticListItemData>()

    public AlphabeticListBlockState(marker: AlphabeticListMarker, sourceSpan: SourceSpan) {
        this.baseIndent = marker.indent
        this.startLetter = marker.letter
        this.isUpperCase = marker.isUpperCase
        this.delimiter = marker.delimiter
        this.expectedLetter = marker.letter
        this.sourceSpan = sourceSpan
    }

    public func addItem(marker: AlphabeticListMarker, line: SourceLine): Unit {
        items.add(AlphabeticListItemData(marker, line))
        expectedLetter = nextLetter(marker.letter)
    }

    public func addContinuationLine(line: SourceLine): Unit {
        if (items.isEmpty()) {
            return
        }
        items[items.size - 1].addContinuationLine(line)
    }

    private func nextLetter(letter: Byte): Byte {
        if (isUpperCase) {
            return if (letter == b'Z') { b'A' } else { letter + 1 }
        }
        return if (letter == b'z') { b'a' } else { letter + 1 }
    }
}

public class AlphabeticListItemData {
    public let letter: Byte
    public let delimiter: Byte
    public let indent: Int64
    public let leadingContent: String
    public let firstLineSpan: SourceSpan
    public let contentSpan: SourceSpan
    public let firstLineTerminated: Bool
    public var sourceSpan: SourceSpan
    public let continuationLines = ArrayList<SourceLine>()

    public AlphabeticListItemData(marker: AlphabeticListMarker, line: SourceLine) {
        this.letter = marker.letter
        this.delimiter = marker.delimiter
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

public class AlphabeticListMarker {
    public AlphabeticListMarker(
        public let letter: Byte,
        public let isUpperCase: Bool,
        public let delimiter: Byte,
        public let indent: Int64,
        public let content: String
    ) {}
}
