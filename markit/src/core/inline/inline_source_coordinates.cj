package markit.core.inline

import std.collection.ArrayList
import markit.core.editing.{SourceAnchor, SourceCoordinate, AnchorAffinity}

private class MappedSourceRunOutput {
    let runs = ArrayList<(Int64, Int64, Int64, Int64)>()
    var valid: Bool = true
    MappedSourceRunOutput(let view: InlineTextView, let base16: Int64,
        let resolve: (SourceAnchor) -> ?Int64, let coordinate: (Int64) -> ?SourceCoordinate) {}
    func append(part: InlineTextView, offset: Int64, first: Int64, last: Int64): Unit {
        let logicalA = view.utf16OffsetAtByte(offset + first)
        let logicalB = view.utf16OffsetAtByte(offset + last)
        let physicalA = part.mapByte(first, AnchorAffinity.After).flatMap(resolve).flatMap(coordinate)
        let physicalB = part.mapByte(last, AnchorAffinity.Before).flatMap(resolve).flatMap(coordinate)
        if (logicalA.isNone() || logicalB.isNone() || physicalA.isNone() || physicalB.isNone() ||
            physicalA.getOrThrow().byteOffset > physicalB.getOrThrow().byteOffset) { valid = false; return }
        let a = logicalA.getOrThrow() - base16; let b = logicalB.getOrThrow() - base16
        let c = physicalA.getOrThrow().utf16Offset; let d = physicalB.getOrThrow().utf16Offset
        if (runs.size > 0 && b - a == d - c) {
            let old = runs[runs.size - 1]
            if (old[1] == a && old[3] == c && old[1] - old[0] == old[3] - old[2]) {
                runs[runs.size - 1] = (old[0], b, old[2], d); return
            }
        }
        runs.add((a, b, c, d))
    }
}

private func mappedSourceRunParts(part: InlineTextView, offset: Int64, first: Int64, last: Int64,
    output: MappedSourceRunOutput): Unit {
    if (let mapped: MappedInlineTextView <- part) {
        if (!mapped.visitParts(first, last, { child, at, start, end =>
            mappedSourceRunParts(child, offset + at, start, end, output)
        })) { output.valid = false }
        return
    }
    let a = part.mapByte(first, AnchorAffinity.After).flatMap(output.resolve)
    let b = part.mapByte(last, AnchorAffinity.Before).flatMap(output.resolve)
    if (a.isNone() || b.isNone()) { output.valid = false; return }
    // A real rope slice proves physical identity. Other windows may contain
    // hidden mapper gaps; retain only their actual scalar boundary proofs.
    if (part is RopeInlineTextView && b.getOrThrow() - a.getOrThrow() == last - first) {
        output.append(part, offset, first, last); return
    }
    var at = first
    while (at < last) {
        let byte = part.readByte(at)
        let width: Int64 = if (byte < 0x80) { 1 } else if (byte < 0xE0) { 2 } else if (byte < 0xF0) { 3 } else { 4 }
        if (at + width > last) { output.valid = false; return }
        output.append(part, offset, at, at + width); at += width
    }
}

// Identity here means logical view spelling, not arbitrary normalized output.
// Only the requested range is visited; all physical anchors resolve through
// the caller's captured target source. No source root or mapping tree is added.
public func mappedIdentitySourceRuns(view: InlineTextView, startByte: Int64, endByte: Int64,
    resolve: (SourceAnchor) -> ?Int64, coordinateAtByte: (Int64) -> ?SourceCoordinate): ?Array<(Int64, Int64, Int64, Int64)> {
    if (startByte < 0 || endByte < startByte || endByte > view.byteLength) { return None }
    let start = view.utf16OffsetAtByte(startByte); let end = view.utf16OffsetAtByte(endByte)
    if (start.isNone() || end.isNone()) { return None }
    if (startByte == endByte) { return Some([]) }
    let output = MappedSourceRunOutput(view, start.getOrThrow(), resolve, coordinateAtByte)
    mappedSourceRunParts(view, 0, startByte, endByte, output)
    return if (output.valid) { Some(output.runs.toArray()) } else { None }
}
