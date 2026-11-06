package markit.plugins.i18n.block

import std.collection.ArrayList
import markit.core.block.{BlockState, RestorableBlockState}
import markit.core.source.{SourceLine, SourceSpan}
import markit.plugins.standard.editing.StandardBlockRecovery

private class I18nContentLine {
    public let count: Int64
    public let hash: Int64
    public I18nContentLine(public let line: SourceLine, public let previous: ?I18nContentLine) {
        count = 1 + (previous.map({ value => value.count }) ?? 0)
        hash = "${previous.map({ value => value.hash }) ?? 0}:${line.text.hashCode()}:${line.terminated}:${line.span.startByte}:${line.span.endByte}".hashCode()
    }
}

public class I18nBlockState <: RestorableBlockState {
    public var recovery: ?StandardBlockRecovery = None
    public var deepConditional: Bool = false
    public var conditionalPrefix: ?SourceSpan = None
    public let languageId: String
    public let universal: Bool
    public let indentLevel: Int64
    public let openingLine: SourceLine
    private let legacyLines = ArrayList<SourceLine>()
    private var editingLines: ?I18nContentLine = None
    public prop contentLines: ArrayList<SourceLine> {
        get() {
            if (recovery.isNone()) { return legacyLines }
            let reversed = ArrayList<SourceLine>(); var cursor = editingLines
            while (let Some(value) <- cursor) { reversed.add(value.line); cursor = value.previous }
            let lines = ArrayList<SourceLine>(); var at = reversed.size
            while (at > 0) { at -= 1; lines.add(reversed[at]) }
            return lines
        }
    }
    public var closingLine: ?SourceLine = None
    public var sourceSpan: SourceSpan
    public var closed: Bool = false

    public I18nBlockState(
        languageId: String,
        universal: Bool,
        indentLevel: Int64,
        openingLine: SourceLine
    ) {
        this.languageId = languageId
        this.universal = universal
        this.indentLevel = indentLevel
        this.openingLine = openingLine
        this.sourceSpan = openingLine.span
    }

    public func addContentLine(line: SourceLine): Unit {
        if (recovery.isSome()) { editingLines = Some(I18nContentLine(line, editingLines)) }
        else { legacyLines.add(line) }
        sourceSpan = sourceSpan.merge(line.span)
    }

    public func close(line: SourceLine): Unit {
        closingLine = Some(line)
        sourceSpan = sourceSpan.merge(line.span)
        closed = true
    }

    public func copyBlockState(): BlockState {
        let copy = I18nBlockState(languageId, universal, indentLevel, openingLine)
        copy.editingLines = editingLines
        for (line in legacyLines) { copy.legacyLines.add(line) }
        copy.closingLine = closingLine; copy.sourceSpan = sourceSpan
        copy.closed = closed; copy.recovery = recovery; copy.deepConditional = deepConditional
        copy.conditionalPrefix = conditionalPrefix
        return copy
    }
    public prop blockStateFingerprint: String {
        get() {
            let out = StringBuilder()
            out.append("${languageId.size}:${languageId}:${universal}:${indentLevel}:${closed}:${deepConditional};")
            if (let Some(prefix) <- conditionalPrefix) { out.append("prefix:${prefix.startByte}:${prefix.endByte}:${prefix.startRune}:${prefix.endRune};") }
            out.append("${openingLine.text.hashCode()}:${openingLine.terminated};")
            if (let Some(root) <- editingLines) { out.append("${root.count}:${root.hash};") }
            for (line in legacyLines) { out.append("${line.text.hashCode()}:${line.terminated};") }
            if (let Some(line) <- closingLine) { out.append("close:${line.text.hashCode()}:${line.terminated};") }
            return out.toString()
        }
    }
}
