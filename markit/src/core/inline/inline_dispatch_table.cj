package markit.core.inline

import std.collection.{ArrayList, HashMap}

public class InlineDispatchTable {
    private let byStartByte = HashMap<Byte, ArrayList<InlineParser>>()
    private let emptyCandidates = ArrayList<InlineParser>()
    private let requiredBytes = ArrayList<Byte>(0)
    private let requirements = ArrayList<(InlineParser, Array<Int64>)>(0)

    // Editing opts into a frozen inventory. Ordinary parsing keeps its
    // existing buckets and does not allocate an editing index or recorder.
    public func registeredParsers(): Array<InlineParser> {
        let result = ArrayList<InlineParser>()
        for ((_, bucket) in byStartByte) {
            for (parser in bucket) {
                let identity = (parser as Object).getOrThrow()
                var found = false
                for (existing in result) {
                    if (refEq(identity, (existing as Object).getOrThrow())) { found = true; break }
                }
                if (!found) { result.add(parser) }
            }
        }
        return result.toArray()
    }

    public func register(parser: InlineParser): Unit {
        if (let filter: InlineInputRequirement <- parser) {
            let required = filter.requiredInputBytes
            if (!required.isEmpty()) {
                let indices = Array<Int64>(required.size, { i =>
                    let byte = required[i]
                    for (index in 0..requiredBytes.size) {
                        if (requiredBytes[index] == byte) { return index }
                    }
                    requiredBytes.add(byte)
                    return requiredBytes.size - 1
                })
                requirements.add((parser, indices))
            }
        }
        for (b in parser.startBytes) {
            if (!byStartByte.contains(b)) {
                byStartByte[b] = ArrayList<InlineParser>()
            }
            insertByPriority(byStartByte[b], parser)
        }
    }

    public func candidatesFor(byte: Byte): ArrayList<InlineParser> {
        if (let Some(bucket) <- byStartByte.get(byte)) {
            return bucket
        }
        return emptyCandidates
    }

    internal func inputCounts(start: Int64, end: Int64, read: (Int64) -> Byte): ?Array<Int64> {
        if (requiredBytes.isEmpty()) { return None }
        let counts = Array<Int64>(requiredBytes.size, repeat: 0)
        countInputBytes(counts, start, end, read, 1)
        return Some(counts)
    }

    internal func editedInputCounts(previous: ?Array<Int64>, old: InlineTextView, next: InlineTextView,
        change: InlineEditChange): ?Array<Int64> {
        if (let Some(counts) <- previous) {
            if (change.startByte == change.oldEndByte && change.startByte == change.newEndByte) { return previous }
            let updated = counts.clone()
            countInputBytes(updated, change.startByte, change.oldEndByte, { at => old.readByte(at) }, -1)
            countInputBytes(updated, change.startByte, change.newEndByte, { at => next.readByte(at) }, 1)
            return Some(updated)
        }
        return inputCounts(0, next.byteLength, { at => next.readByte(at) })
    }

    private func countInputBytes(counts: Array<Int64>, start: Int64, end: Int64, read: (Int64) -> Byte,
        delta: Int64): Unit {
        for (at in start..end) {
            let byte = read(at)
            for (i in 0..requiredBytes.size) {
                if (byte == requiredBytes[i]) { counts[i] += delta; break }
            }
        }
    }

    internal func allows(parser: InlineParser, input: ?Array<Int64>): Bool {
        if (let Some(counts) <- input) {
            for ((candidate, indices) in requirements) {
                if (refEq((candidate as Object).getOrThrow(), (parser as Object).getOrThrow())) {
                    for (index in indices) { if (counts[index] > 0) { return true } }
                    return false
                }
            }
        }
        return true
    }

    internal func activeParsersChanged(before: ?Array<Int64>, after: ?Array<Int64>): Bool {
        for ((parser, _) in requirements) {
            if (allows(parser, before) != allows(parser, after)) { return true }
        }
        return false
    }

    internal func hasCandidate(byte: Byte, input: ?Array<Int64>): Bool {
        if (input.isNone()) { return byStartByte.contains(byte) }
        for (parser in candidatesFor(byte)) { if (allows(parser, input)) { return true } }
        return false
    }

    public func mayHaveCandidates(text: String): Bool {
        return mayHaveCandidates(text, 0, text.size)
    }

    public func mayHaveCandidates(text: String, startByte: Int64, endByte: Int64): Bool {
        var index = startByte
        while (index < endByte) {
            if (byStartByte.contains(text[index])) {
                return true
            }
            index += 1
        }
        return false
    }

    public func scanRange(text: String, startByte: Int64, endByte: Int64): InlineScanSummary {
        return scanInput(text, startByte, endByte, None)
    }

    internal func scanInput(text: String, startByte: Int64, endByte: Int64, input: ?Array<Int64>): InlineScanSummary {
        var runeCount: Int64 = 0
        var mayHaveCandidates = false
        var index = startByte
        while (index < endByte) {
            let byte = text[index]
            if (!mayHaveCandidates && hasCandidate(byte, input)) {
                mayHaveCandidates = true
            }
            let width = InlineUtils.nextRuneByteSize(text, index)
            if (width == 0) {
                break
            }
            index += width
            runeCount += 1
        }
        return InlineScanSummary(runeCount, mayHaveCandidates)
    }

    private func insertByPriority(parsers: ArrayList<InlineParser>, parser: InlineParser): Unit {
        parsers.add(parser)
        var index = parsers.size - 1
        while (index > 0 && parsers[index].priority < parsers[index - 1].priority) {
            let previous = parsers[index - 1]
            parsers[index - 1] = parsers[index]
            parsers[index] = previous
            index -= 1
        }
    }
}

public class InlineScanSummary {
    public let runeCount: Int64
    public let mayHaveCandidates: Bool

    public init(runeCount: Int64, mayHaveCandidates: Bool) {
        this.runeCount = runeCount
        this.mayHaveCandidates = mayHaveCandidates
    }
}
