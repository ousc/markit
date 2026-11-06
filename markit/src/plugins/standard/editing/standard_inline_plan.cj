package markit.plugins.standard.editing

import std.collection.ArrayList
import markit.core.block.BlockEditingContext
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.{Node, NodeCodec, PersistentTextPayload, PersistentNodeCapture, PersistentNodeBundle}
import markit.core.source.SourceSpan

// The compatibility Bool alone never authorizes normalized spelling.
public class StandardParagraphRawProof <: StandardRawSpellingProof {
    private let savedNormalized: Bool
    private let savedSource: SourceVersionIdentity
    private let savedMapping: String
    public StandardParagraphRawProof(normalized: Bool, rawSource: SourceVersionIdentity, rawMappingIdentity: String) {
        savedNormalized = normalized; savedSource = rawSource; savedMapping = rawMappingIdentity
    }
    public prop normalized: Bool { get() { return savedNormalized } }
    public prop rawSource: SourceVersionIdentity { get() { return savedSource } }
    public prop rawMappingIdentity: String { get() { return savedMapping } }
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return "${rawSource.documentId}:${rawSource.version}:${rawMappingIdentity}:${normalized}" }
}

private class StandardRawExtra {
    public StandardRawExtra(public let at: Int64, public let extra: Int64) {}
}
// Bounded leaves end at complete escape tokens. Independent decoded and raw
// summaries let unchanged spelling retain its persistent payload and coordinates.
private class StandardCoordinateLeaf {
    public let decoded: Int64
    public let raw: Int64
    public StandardCoordinateLeaf(public let spelling: String, public let extras: Array<StandardRawExtra>) {
        decoded = InlineUtils.processEscapes(spelling).size
        var count = spelling.size
        for (extra in extras) { count += extra.extra }; raw = count
    }
    public func rawAt(at: Int64): Int64 {
        var count = at
        for (extra in extras) { if (extra.at <= at) { count += extra.extra } }; return count
    }
    public func sliced(start: Int64, end: Int64): StandardCoordinateLeaf {
        let next = ArrayList<StandardRawExtra>()
        for (extra in extras) {
            if (extra.at > start && extra.at <= end) { next.add(StandardRawExtra(extra.at - start, extra.extra)) }
        }
        return StandardCoordinateLeaf(spelling[start..end], next.toArray())
    }
}
private class StandardCoordinateBranch {
    public let leaf: ?StandardCoordinateLeaf
    public let left: ?StandardCoordinateBranch
    public let right: ?StandardCoordinateBranch
    public let bytes: Int64
    public let decoded: Int64
    public let raw: Int64
    public let height: Int64
    public StandardCoordinateBranch(leaf: StandardCoordinateLeaf) {
        this.leaf = Some(leaf); left = None; right = None
        bytes = leaf.spelling.size; decoded = leaf.decoded; raw = leaf.raw; height = 1
    }
    public init(a: StandardCoordinateBranch, b: StandardCoordinateBranch) {
        leaf = None; left = Some(a); right = Some(b)
        bytes = a.bytes + b.bytes; decoded = a.decoded + b.decoded; raw = a.raw + b.raw
        height = 1 + if (a.height > b.height) { a.height } else { b.height }
    }
}
private func standardCoordinateBalance(a: StandardCoordinateBranch, b: StandardCoordinateBranch): StandardCoordinateBranch {
    if (a.height > b.height + 1) {
        let l = a.left.getOrThrow(); let r = a.right.getOrThrow()
        if (l.height >= r.height) { return StandardCoordinateBranch(l, StandardCoordinateBranch(r, b)) }
        return StandardCoordinateBranch(StandardCoordinateBranch(l, r.left.getOrThrow()), StandardCoordinateBranch(r.right.getOrThrow(), b))
    }
    if (b.height > a.height + 1) {
        let l = b.left.getOrThrow(); let r = b.right.getOrThrow()
        if (r.height >= l.height) { return StandardCoordinateBranch(StandardCoordinateBranch(a, l), r) }
        return StandardCoordinateBranch(StandardCoordinateBranch(a, l.left.getOrThrow()), StandardCoordinateBranch(l.right.getOrThrow(), r))
    }
    return StandardCoordinateBranch(a, b)
}
private func standardCoordinateJoin(a: ?StandardCoordinateBranch, b: ?StandardCoordinateBranch): ?StandardCoordinateBranch {
    if (a.isNone()) { return b }; if (b.isNone()) { return a }
    let l = a.getOrThrow(); let r = b.getOrThrow()
    if (l.height > r.height + 1) { return Some(standardCoordinateBalance(l.left.getOrThrow(), standardCoordinateJoin(l.right, b).getOrThrow())) }
    if (r.height > l.height + 1) { return Some(standardCoordinateBalance(standardCoordinateJoin(a, r.left).getOrThrow(), r.right.getOrThrow())) }
    return Some(StandardCoordinateBranch(l, r))
}
private func standardCoordinateSplit(tree: ?StandardCoordinateBranch, at: Int64): (?StandardCoordinateBranch, ?StandardCoordinateBranch) {
    if (tree.isNone()) { if (at != 0) { throw IllegalArgumentException("Coordinate split out of bounds") }; return (None, None) }
    let node = tree.getOrThrow()
    if (at < 0 || at > node.bytes) { throw IllegalArgumentException("Coordinate split out of bounds") }
    if (at == 0) { return (None, tree) }; if (at == node.bytes) { return (tree, None) }
    if (let Some(leaf) <- node.leaf) {
        return (Some(StandardCoordinateBranch(leaf.sliced(0, at))), Some(StandardCoordinateBranch(leaf.sliced(at, node.bytes))))
    }
    let count = node.left.getOrThrow().bytes
    if (at < count) {
        let (before, after) = standardCoordinateSplit(node.left, at)
        return (before, standardCoordinateJoin(after, node.right))
    }
    let (before, after) = standardCoordinateSplit(node.right, at - count)
    return (standardCoordinateJoin(node.left, before), after)
}
private func standardCoordinateAt(tree: ?StandardCoordinateBranch, at: Int64): (Int64, Int64) {
    if (tree.isNone()) { if (at != 0) { throw IllegalArgumentException("Coordinate out of bounds") }; return (0, 0) }
    let node = tree.getOrThrow()
    if (at < 0 || at > node.bytes) { throw IllegalArgumentException("Coordinate out of bounds") }
    if (at == node.bytes) { return (node.decoded, node.raw) }
    if (let Some(leaf) <- node.leaf) { return (InlineUtils.processEscapes(leaf.spelling[..at]).size, leaf.rawAt(at)) }
    let left = node.left.getOrThrow()
    if (at < left.bytes) { return standardCoordinateAt(node.left, at) }
    let (decoded, raw) = standardCoordinateAt(node.right, at - left.bytes)
    return (left.decoded + decoded, left.raw + raw)
}
private func standardEscapable(byte: Byte): Bool {
    return byte == b'\\' || byte == b'`' || byte == b'*' || byte == b'_' || byte == b'{' || byte == b'}' ||
        byte == b'[' || byte == b']' || byte == b'(' || byte == b')' || byte == b'#' || byte == b'+' ||
        byte == b'-' || byte == b'.' || byte == b'!' || byte == b'<' || byte == b'>' || byte == b'|'
}

// Coordinate leaves end only after complete escape tokens. Validate the two
// requested edges before emitting anything; a prefix ending after a slash is
// not necessarily a boundary of the final decoded literal.
private func standardCoordinateTokenBoundary(tree: ?StandardCoordinateBranch, at: Int64): Bool {
    if (tree.isNone()) { return at == 0 }
    let node = tree.getOrThrow()
    if (at < 0 || at > node.bytes) { return false }
    if (at == 0 || at == node.bytes) { return true }
    if (let Some(leaf) <- node.leaf) {
        var before = at
        while (before > 0 && leaf.spelling[before - 1] == b'\\') { before -= 1 }
        return (at - before) % 2 == 0 || !standardEscapable(leaf.spelling[at])
    }
    let count = node.left.getOrThrow().bytes
    return if (at < count) { standardCoordinateTokenBoundary(node.left, at) }
        else { standardCoordinateTokenBoundary(node.right, at - count) }
}

private class StandardLiteralRunEmitter {
    private let emit: (Int64, Int64, Int64, Int64) -> Unit
    private let decodedBase: Int64
    private var pending: Bool = false
    private var firstView: Int64 = 0
    private var lastView: Int64 = 0
    private var firstDecoded: Int64 = 0
    private var lastDecoded: Int64 = 0
    public StandardLiteralRunEmitter(decodedBase: Int64, emit: (Int64, Int64, Int64, Int64) -> Unit) {
        this.decodedBase = decodedBase; this.emit = emit
    }
    public func append(a: Int64, b: Int64, c: Int64, d: Int64): Unit {
        if (pending && lastView == a && lastDecoded == c &&
            lastView - firstView == lastDecoded - firstDecoded && b - a == d - c) {
            lastView = b; lastDecoded = d; return
        }
        finish(); pending = true
        firstView = a; lastView = b; firstDecoded = c; lastDecoded = d
    }
    public func finish(): Unit {
        if (pending) {
            pending = false
            emit(firstView, lastView, firstDecoded - decodedBase, lastDecoded - decodedBase)
        }
    }
}

private class StandardLiteralSourceRunOutput {
    let runs = ArrayList<(Int64, Int64, Int64, Int64)>()
    var valid: Bool = true
    var decodedEnd: Int64 = 0
    func append(a: Int64, b: Int64, c: Int64, d: Int64, atomic: Bool): Unit {
        if (a > b || c > d) { valid = false; return }
        if (!atomic && runs.size > 0 && b - a == d - c) {
            let old = runs[runs.size - 1]
            if (old[1] == a && old[3] == c && old[1] - old[0] == old[3] - old[2]) {
                runs[runs.size - 1] = (old[0], b, old[2], d); return
            }
        }
        runs.add((a, b, c, d))
    }
}

private func standardVisitLiteralRuns(tree: StandardCoordinateBranch, start: Int64, end: Int64,
    viewBase: Int64, decodedBase: Int64, output: StandardLiteralRunEmitter): Unit {
    if (start == end) { return }
    if (tree.bytes == tree.decoded) {
        // processEscapes only contracts text, so equal totals prove this
        // entire subtree is decoded/view identity. No leaf read is needed.
        output.append(viewBase + start, viewBase + end, decodedBase + start, decodedBase + end)
        return
    }
    if (let Some(leaf) <- tree.leaf) {
        var cursor = start
        var decoded = InlineUtils.processEscapes(leaf.spelling[..start]).size
        while (cursor < end) {
            let width = if (leaf.spelling[cursor] == b'\\' && cursor + 1 < leaf.spelling.size &&
                standardEscapable(leaf.spelling[cursor + 1])) { 2 }
                else { InlineUtils.nextRuneByteSize(leaf.spelling, cursor) }
            let nextDecoded = decoded + InlineUtils.processEscapes(leaf.spelling[cursor..cursor + width]).size
            output.append(viewBase + cursor, viewBase + cursor + width,
                decodedBase + decoded, decodedBase + nextDecoded)
            cursor += width; decoded = nextDecoded
        }
        return
    }
    let left = tree.left.getOrThrow()
    if (start < left.bytes) {
        standardVisitLiteralRuns(left, start, if (end < left.bytes) { end } else { left.bytes },
            viewBase, decodedBase, output)
    }
    if (end > left.bytes) {
        standardVisitLiteralRuns(tree.right.getOrThrow(), if (start > left.bytes) { start - left.bytes } else { 0 },
            end - left.bytes, viewBase + left.bytes, decodedBase + left.decoded, output)
    }
}

private func standardBuildCoordinates(view: StandardParagraphInlineView, block: BlockEditingContext,
    start: Int64, end: Int64): ?StandardCoordinateBranch {
    var tree: ?StandardCoordinateBranch = None
    var begin = start; var cursor = start; var last: Int64 = -1
    let extras = ArrayList<StandardRawExtra>()
    while (cursor < end) {
        let byte = view.readByte(cursor)
        let width: Int64 = if (byte < 0x80) { 1 } else if ((byte & 0xE0) == 0xC0) { 2 } else if ((byte & 0xF0) == 0xE0) { 3 } else { 4 }
        let a = view.mapByte(cursor, AnchorAffinity.After).flatMap({ anchor => block.resolve(anchor) })
        let b = view.mapByte(cursor + width, AnchorAffinity.Before).flatMap({ anchor => block.resolve(anchor) })
        if (a.isNone() || b.isNone()) { return None }
        let rawA = a.getOrThrow(); let rawB = b.getOrThrow()
        if (rawA < last || rawB <= rawA) { return None }
        if (!view.normalizedRaw && rawB - rawA != width) { extras.add(StandardRawExtra(cursor + width - begin, rawB - rawA - width)) }
        last = rawB; cursor += width
        if (byte == b'\\' && cursor < end && standardEscapable(view.readByte(cursor))) {
            let pairA = view.mapByte(cursor, AnchorAffinity.After).flatMap({ anchor => block.resolve(anchor) })
            let pairB = view.mapByte(cursor + 1, AnchorAffinity.Before).flatMap({ anchor => block.resolve(anchor) })
            if (pairA.isNone() || pairB.isNone()) { return None }
            let escapeA = pairA.getOrThrow(); let escapeB = pairB.getOrThrow()
            if (escapeA < last || escapeB <= escapeA) { return None }
            if (!view.normalizedRaw && escapeB - escapeA != 1) { extras.add(StandardRawExtra(cursor + 1 - begin, escapeB - escapeA - 1)) }
            last = escapeB; cursor += 1
        }
        if (cursor - begin >= 512 || cursor == end) {
            tree = standardCoordinateJoin(tree, Some(StandardCoordinateBranch(StandardCoordinateLeaf(view.sliceBytes(begin, cursor), extras.toArray()))))
            extras.clear(); begin = cursor
        }
    }
    return tree
}

public class StandardParagraphInlineView <: InlineTextView {
    private var coordinateTree: ?StandardCoordinateBranch = None
    private var coordinatesReady: Bool = false
    public let normalizedRaw: Bool
    public let mapped: MappedInlineTextView
    public let escapeCount: Int64
    public let rawProof: ?StandardRawSpellingProof
    public StandardParagraphInlineView(mapped: MappedInlineTextView, escapeCount: Int64,
        normalizedRaw!: Bool = false, rawProof!: ?StandardRawSpellingProof = None) {
        this.mapped = mapped; this.escapeCount = escapeCount; this.rawProof = rawProof
        if (escapeCount < 0) { throw IllegalArgumentException("Negative paragraph escape count") }
        this.normalizedRaw = normalizedRaw && if (let Some(proof) <- rawProof) {
            proof.normalized && proof.rawSource.documentId == mapped.source.documentId && proof.rawSource.version == mapped.source.version &&
                proof.rawMappingIdentity == mapped.mappingIdentity
        } else { false }
    }
    public prop source: SourceVersionIdentity { get() { return mapped.source } }
    public prop mappingIdentity: String { get() { return mapped.mappingIdentity } }
    public prop byteLength: Int64 { get() { return mapped.byteLength } }
    public func readByte(at: Int64): Byte { return mapped.readByte(at) }
    public func sliceBytes(start: Int64, end: Int64): String { return mapped.sliceBytes(start, end) }
    public func runeOffsetAtByte(at: Int64): Int64 { return mapped.runeOffsetAtByte(at) }
    public func utf16OffsetAtByte(at: Int64): ?Int64 { return mapped.utf16OffsetAtByte(at) }
    public func mapByte(at: Int64, affinity: AnchorAffinity): ?SourceAnchor { return mapped.mapByte(at, affinity) }
    public prop hasLiteralCoordinates: Bool { get() { return coordinatesReady } }
    public func captureLiteralCoordinates(block: BlockEditingContext): Unit {
        if (!coordinatesReady) {
            coordinateTree = standardBuildCoordinates(this, block, 0, byteLength)
            coordinatesReady = coordinateTree.isSome() || byteLength == 0
        }
    }
    public func literalCoordinatesAt(at: Int64): (Int64, Int64) {
        if (!coordinatesReady) { throw IllegalArgumentException("Literal coordinates unavailable") }; return standardCoordinateAt(coordinateTree, at)
    }
    // View positions remain global to this immutable view; decoded positions
    // are relative to the requested literal interval. Physical source gaps are
    // deliberately not flattened here: callers intersect actual mapped parts.
    public func visitLiteralCoordinateRuns(startByte: Int64, endByte: Int64,
        emit: (Int64, Int64, Int64, Int64) -> Unit): Bool {
        if (!coordinatesReady || startByte < 0 || endByte < startByte || endByte > byteLength) { return false }
        try { runeOffsetAtByte(startByte); runeOffsetAtByte(endByte) }
        catch (_: Exception) { return false }
        if (!standardCoordinateTokenBoundary(coordinateTree, startByte) ||
            !standardCoordinateTokenBoundary(coordinateTree, endByte)) { return false }
        if (startByte == endByte) { return true }
        let (decodedStart, _) = standardCoordinateAt(coordinateTree, startByte)
        let output = StandardLiteralRunEmitter(decodedStart, emit)
        standardVisitLiteralRuns(coordinateTree.getOrThrow(), startByte, endByte, 0, 0, output)
        output.finish(); return true
    }
    // Only this literal interval is exported. Logical offsets address the
    // supplied decoded fragment; physical offsets address the caller's target
    // snapshot through its resolver, never an anchor's original birth offset.
    public func literalSourceRuns(startByte: Int64, endByte: Int64, text: PersistentTextPayload,
        resolve: (SourceAnchor) -> ?Int64, coordinateAtByte: (Int64) -> ?SourceCoordinate): ?Array<(Int64, Int64, Int64, Int64)> {
        let output = StandardLiteralSourceRunOutput()
        let available = visitLiteralCoordinateRuns(startByte, endByte, { va, vb, da, db =>
            output.decodedEnd = db
            let a = text.utf16OffsetAtByte(da); let b = text.utf16OffsetAtByte(db)
            if (a.isNone() || b.isNone()) { output.valid = false }
            else if (vb - va != db - da) {
                // The original decoder proved a whole contraction token.
                // An outer boundary may borrow a neighbour's anchor; require
                // both endpoints of every actual part before granting proof.
                let partsAvailable = mapped.visitParts(va, vb, { part, _, first, last =>
                    if (part.mapByte(first, AnchorAffinity.After).isNone() ||
                        part.mapByte(last, AnchorAffinity.Before).isNone()) { output.valid = false }
                })
                if (!partsAvailable) { output.valid = false }
                let first = mapByte(va, AnchorAffinity.After).flatMap(resolve).flatMap(coordinateAtByte)
                let last = mapByte(vb, AnchorAffinity.Before).flatMap(resolve).flatMap(coordinateAtByte)
                if (first.isNone() || last.isNone() || first.getOrThrow().byteOffset > last.getOrThrow().byteOffset) { output.valid = false }
                else { output.append(a.getOrThrow(), b.getOrThrow(), first.getOrThrow().utf16Offset, last.getOrThrow().utf16Offset, true) }
            } else {
                let identity = mappedIdentitySourceRuns(mapped, va, vb, resolve, coordinateAtByte)
                if (let Some(runs) <- identity) {
                    var covered: Int64 = 0
                    for ((first, last, rawFirst, rawLast) in runs) {
                        if (first != covered || last < first || last > b.getOrThrow() - a.getOrThrow()) { output.valid = false }
                        output.append(a.getOrThrow() + first, a.getOrThrow() + last, rawFirst, rawLast, false)
                        covered = last
                    }
                    if (covered != b.getOrThrow() - a.getOrThrow()) { output.valid = false }
                } else { output.valid = false }
            }
        })
        if (!available || !output.valid || output.decodedEnd != text.byteLength) { return None }
        return Some(output.runs.toArray())
    }
    public func sliceLiteralPayload(payload: PersistentTextPayload, nodeStart: Int64, start: Int64, end: Int64): ?PersistentTextPayload {
        if (!coordinatesReady || start < nodeStart || end < start) { return None }
        let (baseDecoded, baseRaw) = standardCoordinateAt(coordinateTree, nodeStart)
        let (startDecoded, startRaw) = standardCoordinateAt(coordinateTree, start)
        let (endDecoded, endRaw) = standardCoordinateAt(coordinateTree, end)
        return Some(payload.slicedSpelling(startDecoded - baseDecoded, endDecoded - baseDecoded, startRaw - baseRaw, endRaw - baseRaw))
    }
    public func updated(next: MappedInlineTextView, escapes: Int64, change: InlineEditChange,
        block: BlockEditingContext): StandardParagraphInlineView {
        let proof: ?StandardRawSpellingProof = if (normalizedRaw) { Some(StandardParagraphRawProof(true, next.source, next.mappingIdentity)) } else { None }
        let result = StandardParagraphInlineView(next, escapes, normalizedRaw: normalizedRaw, rawProof: proof)
        if (coordinatesReady) {
            let start = standardEscapeStart(this, change.startByte)
            let oldFinish = standardEscapeEnd(this, change.oldEndByte)
            let newFinish = standardEscapeEnd(result, change.newEndByte)
            let delta = change.newEndByte - change.oldEndByte
            let end = if (oldFinish > newFinish - delta) { oldFinish } else { newFinish - delta }
            let (before, rest) = standardCoordinateSplit(coordinateTree, start)
            let (_, after) = standardCoordinateSplit(rest, end - start)
            let local = standardBuildCoordinates(result, block, start, end + delta)
            if (local.isSome() || start == end + delta) {
                result.coordinateTree = standardCoordinateJoin(standardCoordinateJoin(before, local), after)
                result.coordinatesReady = true
            }
        }
        return result
    }
    public func beginParsingScope(block: BlockEditingContext): ?InlineTextParsingScope {
        return Some(StandardParagraphParsingScope(block, this))
    }
    public func rebased(next: MappedInlineTextView): StandardParagraphInlineView {
        let proof: ?StandardRawSpellingProof = if (normalizedRaw) { Some(StandardParagraphRawProof(true, next.source, next.mappingIdentity)) } else { None }
        let result = StandardParagraphInlineView(next, escapeCount, normalizedRaw: normalizedRaw, rawProof: proof)
        result.coordinateTree = coordinateTree; result.coordinatesReady = coordinatesReady
        return result
    }
}

private class StandardParagraphParsingScope <: InlineTextParsingScope {
    private let previous: IncrementalStatePayload
    private var closed: Bool = false
    private let context: BlockEditingContext
    public StandardParagraphParsingScope(context: BlockEditingContext, view: StandardParagraphInlineView) {
        this.context = context
        previous = context.readState("standard.paragraph.mapping") ?? StandardParagraphRawProof(false, context.source.identity, "")
        let proof: IncrementalStatePayload = if (view.normalizedRaw) { view.rawProof.getOrThrow() }
            else { StandardParagraphRawProof(false, context.source.identity, "") }
        context.writeState("standard.paragraph.mapping", proof)
    }
    public func close(): Unit {
        if (!closed) { context.writeState("standard.paragraph.mapping", previous); closed = true }
    }
}
public func withStandardParagraphRawProof<T>(context: BlockEditingContext, view: StandardParagraphInlineView,
    action: () -> T): T {
    let scope = StandardParagraphParsingScope(context, view)
    try { return action() } finally { scope.close() }
}

public interface StandardInlineChildConsumer {
    prop hasEditingChildren: Bool
    func configureEditingChildren(factory: () -> InlineEditingSession): Unit
}

public class StandardInlinePlan {
    private let dispatch = InlineDispatchTable()
    public let literal = StandardLiteralFacet()
    public StandardInlinePlan(parsers: Array<InlineParser>, public let codec: NodeCodec) {
        for (parser in parsers) { dispatch.register(parser) }
        for (parser in parsers) {
            parser.parseIncremental(IncrementalParseRequest<Bool>({ => false }, { facet: IncrementalParserFacet =>
                if (let provider: StandardInlineCodecContributor <- facet) { provider.registerEditingCodecs(codec) }
                true
            }))
        }
        let capturedDispatch = dispatch; let capturedCodec = codec; let capturedLiteral = literal
        let factory = { => InlineEditingSession(capturedDispatch, capturedCodec, capturedLiteral) }
        for (parser in parsers) {
            if (let consumer: StandardInlineChildConsumer <- parser) {
                if (!consumer.hasEditingChildren) { consumer.configureEditingChildren(factory) }
            }
        }
    }
    // Each paragraph retains its own engine and immutable snapshot brand.
    public func create(): InlineEditingSession { return InlineEditingSession(dispatch, codec, literal) }
}

private func standardViewResolve(view: InlineTextView, anchor: SourceAnchor,
    context: BlockEditingContext): ?Int64 {
    if (anchor.source.documentId != view.source.documentId) { return None }
    if (anchor.source.version == view.source.version) { return Some(anchor.byteOffset) }
    if (view.source.version == context.sourceVersion) { return context.resolve(anchor) }
    if (let Some(previous) <- context.previous) { return previous.resolveAtVersion(anchor, view.source.version) }
    return None
}

private func standardEscapeStart(view: InlineTextView, start: Int64): Int64 {
    var cursor = start
    while (cursor > 0 && view.readByte(cursor - 1) == b'\\') { cursor -= 1 }
    return cursor
}

// For providers that explicitly own an ordered physical mapping. This helper
// supplies inverse coordinates only; it never grants raw spelling provenance.
public func standardProjectMappedRaw(view: InlineTextView, anchor: SourceAnchor, context: BlockEditingContext): ?Int64 {
    let target = standardViewResolve(view, anchor, context)
    if (target.isNone()) { return None }
    if (let mapped: MappedInlineTextView <- view) {
        return mapped.projectSourceByte(target.getOrThrow(), anchor.affinity, { value => standardViewResolve(view, value, context) })
    }
    if (let paragraph: StandardParagraphInlineView <- view) {
        return paragraph.mapped.projectSourceByte(target.getOrThrow(), anchor.affinity, { value => standardViewResolve(view, value, context) })
    }
    let after = anchor.affinity == AnchorAffinity.After
    var selected: ?Int64 = None
    // A staged view can still hold old source pieces at another pending edit.
    // Replacement projections clamp several old boundaries to one new offset.
    // Respect the requested endpoint: Before takes the first, After the last.
    for (affinity in [AnchorAffinity.Before, AnchorAffinity.After]) {
        var low: Int64 = 0; var high = view.byteLength
        while (low < high) {
            let middle = low + (high - low + if (after) { 1 } else { 0 }) / 2
            let mapped = view.mapByte(middle, affinity)
            if (mapped.isNone()) { return None }
            let raw = standardViewResolve(view, mapped.getOrThrow(), context)
            if (raw.isNone()) { return None }
            if (after) {
                if (raw.getOrThrow() <= target.getOrThrow()) { low = middle } else { high = middle - 1 }
            } else {
                if (raw.getOrThrow() < target.getOrThrow()) { low = middle + 1 } else { high = middle }
            }
        }
        if (let Some(mapped) <- view.mapByte(low, affinity)) {
            if (standardViewResolve(view, mapped, context) == target) {
                if (selected.isNone() || after && low > selected.getOrThrow() || !after && low < selected.getOrThrow()) { selected = Some(low) }
            }
        }
    }
    return selected
}

private func standardEscapeEnd(view: InlineTextView, end: Int64): Int64 {
    var cursor = end
    while (cursor < view.byteLength && view.readByte(cursor) == b'\\') { cursor += 1 }
    // A changed slash run can change the interpretation of its next scalar,
    // including a parser opener/newline. Keep that real dependency in the unit.
    if (cursor < view.byteLength) {
        let byte = view.readByte(cursor)
        cursor += if (byte < 0x80) { 1 } else if ((byte & 0xE0) == 0xC0) { 2 }
            else if ((byte & 0xF0) == 0xE0) { 3 } else { 4 }
    }
    return cursor
}

public class StandardLiteralFacet <: InlineLiteralFacet {
    public prop grammarVersion: String { get() { return "standard.inline-escapes.v1" } }
    public func offsetsFollowLiteral(view: InlineTextView): Bool {
        if (let paragraph: StandardParagraphInlineView <- view) { return paragraph.escapeCount == 0 }
        return false
    }
    public func decode(view: InlineTextView, start: Int64, end: Int64): String {
        return InlineUtils.processEscapes(view.sliceBytes(start, end))
    }
    public func payload(view: InlineTextView, start: Int64, end: Int64,
        block: BlockEditingContext): ?PersistentTextPayload {
        // Only the paragraph provider proves the ordered physical mapping.
        // Ordinary/synthetic InlineTextViews retain the interface's None rule.
        let provider = view as StandardParagraphInlineView
        if (provider.isNone() || view.source.documentId != block.documentId ||
            view.source.version != block.sourceVersion) { return None }
        provider.getOrThrow().captureLiteralCoordinates(block)
        let spelling = view.sliceBytes(start, end)
        let raw = StringBuilder()
        var cursor: Int64 = 0; var last: Int64 = -1; var rawStart: Int64 = -1
        // Check the selected materialization unit, never unrelated text. An
        // unmapped interior part cannot acquire physical raw merely because
        // its two surrounding parts happen to have source anchors.
        while (cursor < spelling.size) {
            let width = InlineUtils.nextRuneByteSize(spelling, cursor)
            if (width == 0) { return None }
            // Opposite affinities select this scalar's own mapped part,
            // excluding quote/indent gaps between adjacent physical parts.
            let a = view.mapByte(start + cursor, AnchorAffinity.After).flatMap({ anchor => block.resolve(anchor) })
            let b = view.mapByte(start + cursor + width, AnchorAffinity.Before).flatMap({ anchor => block.resolve(anchor) })
            if (a.isNone() || b.isNone() || a.getOrThrow() < last || b.getOrThrow() <= a.getOrThrow()) { return None }
            if (!provider.getOrThrow().normalizedRaw) {
                if (rawStart < 0) { rawStart = a.getOrThrow() }
                else if (a.getOrThrow() != last) {
                    raw.append(block.source.sliceBytes(rawStart, last)); rawStart = a.getOrThrow()
                }
            }
            last = b.getOrThrow()
            cursor += width
        }
        if (rawStart >= 0) { raw.append(block.source.sliceBytes(rawStart, last)) }
        return Some(PersistentTextPayload.withRawSpelling(InlineUtils.processEscapes(spelling),
            if (provider.getOrThrow().normalizedRaw) { spelling } else { raw.toString() }))
    }
    public func canSlicePayload(view: InlineTextView): Bool {
        if (let paragraph: StandardParagraphInlineView <- view) { return paragraph.hasLiteralCoordinates }; return false
    }
    public func slicePayload(previous: PersistentTextPayload, view: InlineTextView,
        nodeStartByte: Int64, startByte: Int64, endByte: Int64): ?PersistentTextPayload {
        if (let paragraph: StandardParagraphInlineView <- view) { return paragraph.sliceLiteralPayload(previous, nodeStartByte, startByte, endByte) }; return None
    }
    public func projectRaw(view: InlineTextView, anchor: SourceAnchor, context: BlockEditingContext): ?Int64 {
        if (!(view is StandardParagraphInlineView)) { return None }
        // MappedInlineTextView is persistent/weighted; each anchor lookup is
        // logarithmic in its parts. No scan of paragraph bytes or lines occurs.
        return standardProjectMappedRaw(view, anchor, context)
    }
    public func recoverWindow(context: InlineRecoveryContext): ?InlineRecoveryWindow {
        let change = context.change; let delta = change.newEndByte - change.oldEndByte
        var start = change.startByte; var oldEnd = change.oldEndByte
        for (attempt in context.attempts) {
            if (attempt.readStart < start) { start = attempt.readStart }
            if (attempt.readEnd > oldEnd) { oldEnd = attempt.readEnd }
        }
        start = standardInlineWindowStart(context.previous, start)
        oldEnd = standardInlineWindowEnd(context.previous, oldEnd)
        if (offsetsFollowLiteral(context.previous) && offsetsFollowLiteral(context.current)) {
            return Some(InlineRecoveryWindow(start, oldEnd, oldEnd + delta, "UTF-8-safe observed literal window; no escapes", grammarVersion))
        }
        start = standardEscapeStart(context.previous, start)
        let oldFinish = standardEscapeEnd(context.previous, oldEnd)
        let newFinish = standardEscapeEnd(context.current, oldEnd + delta)
        let finish = if (oldFinish > newFinish - delta) { oldFinish } else { newFinish - delta }
        return Some(InlineRecoveryWindow(start, finish, finish + delta,
            "backslash parity and following scalar; persistent decoded/raw coordinates", grammarVersion))
    }
    public func splice(previous: PersistentTextPayload, context: InlineRecoveryContext): ?InlineLiteralSplice {
        let ownerStart = context.literalStartByte
        let ownerEnd = if (context.literalEndByte < 0) { context.previous.byteLength } else { context.literalEndByte }
        if (ownerStart < 0 || ownerEnd < ownerStart || context.change.startByte < ownerStart || context.change.oldEndByte > ownerEnd) { return None }
        if (offsetsFollowLiteral(context.previous) && offsetsFollowLiteral(context.current) &&
            previous.rawSpellingFollowsText && previous.byteLength == ownerEnd - ownerStart) {
            let inserted = context.current.sliceBytes(context.change.startByte, context.change.newEndByte)
            let fragment = PersistentTextPayload.withRawSpelling(inserted, inserted)
            return Some(InlineLiteralSplice(context.change.startByte - ownerStart, context.change.oldEndByte - ownerStart,
                inserted, sourceRuns: sourceRunsForSplice(context, context.change.startByte, context.change.newEndByte, fragment)))
        }
        let old = context.previous as StandardParagraphInlineView
        let next = context.current as StandardParagraphInlineView
        if (old.isNone() || next.isNone()) { return None }
        let before = old.getOrThrow(); let after = next.getOrThrow()
        if (!before.hasLiteralCoordinates || !after.hasLiteralCoordinates) { return None }
        let (baseDecoded, baseRaw) = before.literalCoordinatesAt(ownerStart)
        let (endDecoded, endRaw) = before.literalCoordinatesAt(ownerEnd)
        if (previous.byteLength != endDecoded - baseDecoded || previous.rawByteLength != endRaw - baseRaw) { return None }
        let window = recoverWindow(context).getOrThrow()
        let start = window.startByte; let end = window.oldEndByte; let newEnd = window.newEndByte
        if (start < ownerStart || end > ownerEnd) { return None }
        let spelling = after.sliceBytes(start, newEnd)
        // Physical newline spelling is obtained by the ordinary local payload
        // path; a logical LF never fabricates the source's CRLF spelling.
        if (spelling.contains("\r") || spelling.contains("\n")) { return None }
        let (decodedStart, _) = before.literalCoordinatesAt(start)
        let (decodedEnd, _) = before.literalCoordinatesAt(end)
        let (_, rawStart) = after.literalCoordinatesAt(start)
        let (_, rawEnd) = after.literalCoordinatesAt(newEnd)
        if (rawEnd - rawStart != spelling.size) { return None }
        let decoded = InlineUtils.processEscapes(spelling)
        let prefix = before.sliceLiteralPayload(previous, ownerStart, ownerStart, start).getOrThrow()
        let suffix = before.sliceLiteralPayload(previous, ownerStart, end, ownerEnd).getOrThrow()
        let fragment = PersistentTextPayload.withRawSpelling(decoded, spelling)
        let replacement = prefix.concatenatedSpelling(fragment).concatenatedSpelling(suffix)
        return Some(InlineLiteralSplice(decodedStart - baseDecoded, decodedEnd - baseDecoded, decoded, replacement: Some(replacement),
            sourceRuns: sourceRunsForSplice(context, start, newEnd, fragment)))
    }
    private func sourceRunsForSplice(context: InlineRecoveryContext, start: Int64, end: Int64,
        fragment: PersistentTextPayload): ?Array<(Int64, Int64, Int64, Int64)> {
        if (let view: StandardParagraphInlineView <- context.current) {
            if (let Some(block) <- context.block) {
                return view.literalSourceRuns(start, end, fragment,
                    { anchor => block.resolve(anchor) }, { at => block.source.coordinateAtByte(at) })
            }
        }
        return None
    }
}


// Typed nodes are registered through the actual incremental override. This is
// codec reconstruction, not a second parser support/admission declaration.
public interface StandardInlineCodecContributor {
    func registerEditingCodecs(codec: NodeCodec): Unit
}
private class StandardInlineSyntaxState <: IncrementalStatePayload {
    public StandardInlineSyntaxState(private let version: String) {}
    public func clonePayload(): IncrementalStatePayload { return this }
    public func fingerprint(): String { return version }
}
private class StandardInlineReadLimit {
    public StandardInlineReadLimit(public var end: Int64) {}
}
public open class StandardInlineFacetBase <: InlineEditingFacet & StandardInlineCodecContributor {
    public StandardInlineFacetBase(private let parserOwner: String, private let syntaxVersion: String) {}
    public prop owner: String { get() { return parserOwner } }
    public prop grammarVersion: String { get() { return syntaxVersion } }
    public func checkpoint(context: IncrementalParserContext): ?IncrementalCheckpoint {
        return Some(IncrementalCheckpoint(context.documentId, owner, context.sourceVersion,
            StandardInlineSyntaxState(grammarVersion), syntaxContext: grammarVersion))
    }
    public func restore(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return saved.documentId == context.documentId && saved.owner == owner && saved.sourceVersion <= context.sourceVersion &&
            saved.syntaxContext == grammarVersion && saved.payload is StandardInlineSyntaxState
    }
    public func rollbackEffects(context: IncrementalParserContext, saved: IncrementalCheckpoint): Bool {
        return restore(context, saved) && context.revokeOwnerEffects(owner)
    }
    public func syntaxEquivalent(a: IncrementalCheckpoint, b: IncrementalCheckpoint): Bool {
        return a.documentId == b.documentId && a.owner == owner && b.owner == owner &&
            a.syntaxContext == grammarVersion && b.syntaxContext == grammarVersion
    }
    public func readDependencies(): ArrayList<IncrementalReadDependency> { return ArrayList<IncrementalReadDependency>() }
    public func leftContext(_: InlineAttemptContext, _: Int64): String { return grammarVersion }
    public func rightContext(_: InlineAttemptContext, _: Int64): String { return grammarVersion }
    public open func registerEditingCodecs(_: NodeCodec): Unit {}
    public open func parseAttempt(_: InlineAttemptContext, _: Int64): ?InlineParseResult { return None }
    public open func isOpeningByte(_: Byte): Bool { return false }
    public open func probeEnd(_: (Int64) -> ?Byte, _: (Int64, Int64) -> String, _: Int64): ?Int64 { return None }
    public open func recoverWindow(context: InlineRecoveryContext): ?InlineRecoveryWindow {
        var start = context.change.startByte; var oldEnd = context.change.oldEndByte
        let delta = context.change.newEndByte - oldEnd
        for (attempt in context.attempts) {
            if (attempt.parserOwner != owner) { continue }
            if (attempt.startByte < start) { start = attempt.startByte }
            if (attempt.readStart < start) { start = attempt.readStart }
            if (attempt.endByte > oldEnd) { oldEnd = attempt.endByte }
            if (attempt.readEnd > oldEnd) { oldEnd = attempt.readEnd }
        }
        var newEnd = oldEnd + delta
        var cursor = start
        while (cursor < context.current.byteLength && (cursor < newEnd || cursor == context.change.newEndByte)) {
            if (isOpeningByte(context.current.readByte(cursor))) {
                let observed = StandardInlineReadLimit(cursor)
                let read = { at: Int64 =>
                    if (at < 0 || at > context.current.byteLength) { Option<Byte>.None }
                    else {
                        let finish = if (at < context.current.byteLength) { at + 1 } else { at }
                        if (finish > observed.end) { observed.end = finish }
                        if (at == context.current.byteLength) { Option<Byte>.None } else { Some(context.current.readByte(at)) }
                    }
                }
                let finish = probeEnd(read, { a: Int64, b: Int64 => context.current.sliceBytes(a, b) }, cursor)
                if (let Some(end) <- finish) { if (end > observed.end) { observed.end = end } }
                if (observed.end > newEnd) { newEnd = observed.end }
                if (let Some(end) <- finish) { if (end > cursor) { cursor = end; continue } }
            }
            cursor += 1
        }
        start = standardInlineWindowStart(context.previous, start)
        newEnd = standardInlineWindowEnd(context.current, newEnd)
        if (newEnd - delta > oldEnd) { oldEnd = newEnd - delta }
        if (oldEnd > context.previous.byteLength || newEnd > context.current.byteLength) { return None }
        return Some(InlineRecoveryWindow(start, oldEnd, newEnd, "actual ${owner} matcher reads", grammarVersion))
    }
}
public func standardInlineWindowStart(view: InlineTextView, at: Int64): Int64 {
    var start = at
    while (start > 0 && start < view.byteLength && (view.readByte(start) & 0xC0) == 0x80) { start -= 1 }
    return start
}
public func standardInlineWindowEnd(view: InlineTextView, at: Int64): Int64 {
    var end = at
    while (end < view.byteLength && (view.readByte(end) & 0xC0) == 0x80) { end += 1 }
    return end
}
public func standardInlineEscaped(read: (Int64) -> ?Byte, at: Int64, boundary!: Int64 = 0): Bool {
    var cursor = at; var count: Int64 = 0
    while (cursor > boundary) {
        cursor -= 1
        if (read(cursor) != Some(b'\\')) { break }; count += 1
    }
    return count % 2 == 1
}
public func standardInlineSpan(context: InlineAttemptContext, start: Int64, end: Int64): SourceSpan {
    let a = context.view.mapByte(start, AnchorAffinity.After).flatMap({ anchor => context.block.resolve(anchor) }).getOrThrow()
    let b = context.view.mapByte(end, AnchorAffinity.Before).flatMap({ anchor => context.block.resolve(anchor) }).getOrThrow()
    return SourceSpan(a, b, context.block.source.coordinateAtByte(a).getOrThrow().runeOffset,
        context.block.source.coordinateAtByte(b).getOrThrow().runeOffset)
}
public func standardInlineRaw(context: InlineAttemptContext, node: Node, start: Int64, end: Int64): Unit {
    let proof = standardRawSpellingProof(context.block)
    if (let Some(value) <- proof) {
        if (value.normalized && value.rawSource.documentId == context.view.source.documentId &&
            value.rawSource.version == context.view.source.version && value.rawMappingIdentity == context.view.mappingIdentity) {
            node.setRawContent(context.view.sliceBytes(start, end)); return
        }
    }
    let output = StringBuilder(); var cursor = start; var begin: Int64 = -1; var finish: Int64 = -1
    while (cursor < end) {
        let byte = context.view.readByte(cursor)
        let width: Int64 = if (byte < 0x80) { 1 } else if ((byte & 0xE0) == 0xC0) { 2 } else if ((byte & 0xF0) == 0xE0) { 3 } else { 4 }
        let a = context.view.mapByte(cursor, AnchorAffinity.After).flatMap({ anchor => context.block.resolve(anchor) }).getOrThrow()
        let b = context.view.mapByte(cursor + width, AnchorAffinity.Before).flatMap({ anchor => context.block.resolve(anchor) }).getOrThrow()
        if (a < finish || b <= a) { throw IllegalArgumentException("Unproved inline scalar raw mapping") }
        if (begin < 0) { begin = a }
        else if (a != finish) { output.append(context.block.source.sliceBytes(begin, finish)); begin = a }
        finish = b; cursor += width
    }
    if (begin >= 0) { output.append(context.block.source.sliceBytes(begin, finish)) }
    node.setRawContent(output.toString())
}
public func standardInlineChildView(parent: InlineTextView, start: Int64, end: Int64, identity: String,
    proof!: ?StandardRawSpellingProof = None, escapes!: Int64 = -1): StandardParagraphInlineView {
    let window = InlineTextWindow(parent, start, end)
    var count = escapes
    if (count < 0) { count = 0; for (at in 0..window.byteLength) { if (window.readByte(at) == b'\\') { count += 1 } } }
    let mapped = MappedInlineTextView([window], parent.source, identity)
    var bound: ?StandardRawSpellingProof = None
    if (let Some(value) <- proof) {
        if (value.normalized && value.rawSource.documentId == parent.source.documentId && value.rawSource.version == parent.source.version &&
            value.rawMappingIdentity == parent.mappingIdentity) { bound = Some(StandardParagraphRawProof(true, parent.source, identity)) }
    }
    return StandardParagraphInlineView(mapped, count, normalizedRaw: bound.isSome(), rawProof: bound)
}
public class StandardInlineBodyProjection <: InlineNestedProjection {
    public StandardInlineBodyProjection(private let identity: String) {}
    public func project(_: InlineTextView, _: InlineTextView, _: InlineEditChange): ?InlineNestedProjectionResult {
        // Public constructor content fields depend on the complete syntax unit.
        // A syntax edit retries that unit; semantic replay still reuses children.
        return None
    }
    public func rebase(child: InlineTextView, current: InlineTextView, block: BlockEditingContext): ?InlineNestedProjectionResult {
        let a = child.mapByte(0, AnchorAffinity.After); let b = child.mapByte(child.byteLength, AnchorAffinity.Before)
        if (a.isNone() || b.isNone()) { return None }
        let start = standardProjectMappedRaw(current, a.getOrThrow(), block)
        let end = standardProjectMappedRaw(current, b.getOrThrow(), block)
        if (start.isNone() || end.isNone() || end.getOrThrow() - start.getOrThrow() != child.byteLength) { return None }
        let old = child as StandardParagraphInlineView
        if (old.isNone()) { return None }
        let view = standardInlineChildView(current, start.getOrThrow(), end.getOrThrow(), identity,
            proof: standardRawSpellingProof(block), escapes: old.getOrThrow().escapeCount)
        return Some(InlineNestedProjectionResult(view, InlineEditChange(0, 0, 0), StandardInlineBodyProjection(identity)))
    }
}
public func standardInlineWithChildren(context: InlineAttemptContext, node: Node, start: Int64, end: Int64,
    bodyStart: Int64, bodyEnd: Int64, factory: () -> InlineEditingSession, codec: NodeCodec): InlineParseResult {
    let engine = factory(); let owner = PersistentNodeCapture(codec).capture(node, context.view.source).root
    let identity = "standard.inline.body:${node.id}"
    let body = standardInlineChildView(context.view, bodyStart, bodyEnd, identity, proof: standardRawSpellingProof(context.block))
    let snapshot = engine.parseInitial(context.block, body, owner, semanticOwnerId: context.semanticOwner)
    return EditingInlineParseResult(node, end - start, context.view.runeOffsetAtByte(end) - context.view.runeOffsetAtByte(start),
        Some(PersistentNodeBundle(snapshot.root)), Some(InlineNestedOwner(engine, snapshot, StandardInlineBodyProjection(identity))))
}
