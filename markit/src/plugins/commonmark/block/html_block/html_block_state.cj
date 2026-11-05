package markit.plugins.commonmark.block.html_block

import std.collection.{ArrayList, HashMap}
import markit.core.block.{BlockState, RestorableBlockState}
import markit.plugins.standard.editing.StandardBlockRecovery
import markit.core.source.{SourceLine, SourceSpan}

public class HTMLBlockState <: RestorableBlockState {
    public var recovery: ?StandardBlockRecovery = None
    public let blockType: HTMLBlockType
    public let tagName: String
    public let isSelfClosing: Bool
    public let isContentProtected: Bool
    public let attributes: HashMap<String, String>
    public let endMarker: String
    public let lines = ArrayList<SourceLine>()
    public var closed: Bool
    public var nestingDepth: Int64
    public var sourceSpan: SourceSpan

    public HTMLBlockState(
        firstLine: SourceLine,
        blockType: HTMLBlockType,
        tagName: String,
        isSelfClosing: Bool,
        isContentProtected: Bool,
        attributes: HashMap<String, String>,
        endMarker: String,
        closed: Bool,
        nestingDepth!: Int64 = 0
    ) {
        this.blockType = blockType
        this.tagName = tagName
        this.isSelfClosing = isSelfClosing
        this.isContentProtected = isContentProtected
        this.attributes = attributes
        this.endMarker = endMarker
        this.closed = closed
        this.nestingDepth = nestingDepth
        this.sourceSpan = firstLine.span
        lines.add(firstLine)
    }

    public func copyBlockState(): BlockState {
        let copy = HTMLBlockState(lines[0], blockType, tagName, isSelfClosing, isContentProtected,
            attributes.clone(), endMarker, closed, nestingDepth: nestingDepth)
        copy.lines.clear(); for (line in lines) { copy.lines.add(line) }
        copy.sourceSpan = sourceSpan; copy.recovery = recovery; return copy
    }
    public prop blockStateFingerprint: String {
        get() {
            let out = StringBuilder()
            out.append("${blockType}:${tagName}:${isSelfClosing}:${isContentProtected}:${endMarker}:${closed}:${nestingDepth};")
            for (line in lines) { out.append("${line.text.size}:${line.text}:${line.terminated};") }
            return out.toString()
        }
    }
    public func add(line: SourceLine): Unit {
        lines.add(line)
        sourceSpan = sourceSpan.merge(line.span)
    }
}
