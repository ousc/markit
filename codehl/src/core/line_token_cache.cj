package codehl.core

import std.collection.ArrayList
import codehl.languages.{CodeTokenizer, Token, TokenizerState, snapshotTokenizerState, tokenizerStatesEquivalent}

public class CachedTokenLine {
    public let id: Int64
    public let text: String
    private let savedTokens: Array<Token>
    private let incoming: TokenizerState
    private let outgoing: TokenizerState
    public CachedTokenLine(id: Int64, text: String, tokens: Array<Token>, before: TokenizerState, after: TokenizerState) {
        this.id = id; this.text = text
        savedTokens = Array<Token>(tokens.size, { i => let t = tokens[i]; Token(t.startByte, t.endByte, t.scope, scopes: t.scopes.clone()) })
        incoming = snapshotTokenizerState(before); outgoing = snapshotTokenizerState(after)
    }
    public prop tokens: Array<Token> {
        get() { return Array<Token>(savedTokens.size, { i => let t = savedTokens[i]; Token(t.startByte, t.endByte, t.scope, scopes: t.scopes.clone()) }) }
    }
    public func inputState(): TokenizerState { return snapshotTokenizerState(incoming) }
    public func outputState(): TokenizerState { return snapshotTokenizerState(outgoing) }
    func accepts(state: TokenizerState): Bool { return tokenizerStatesEquivalent(incoming, state) }
}
private func linePriority(id: Int64): Int64 {
    var result: Int64 = 0; var value = id
    for (_ in 0..63) { result = (result << 1) | (value & 1); value >>= 1 }
    return result
}
private class TokenLineTree {
    let line: CachedTokenLine
    let left: ?TokenLineTree
    let right: ?TokenLineTree
    let count: Int64
    let priority: Int64
    let byteUnits: Int64
    TokenLineTree(line: CachedTokenLine, left: ?TokenLineTree, right: ?TokenLineTree) {
        this.line = line; this.left = left; this.right = right
        count = 1 + lineCount(left) + lineCount(right); priority = linePriority(line.id)
        byteUnits = lineBytes(left) + line.text.size + 1 + lineBytes(right)
    }
}
private func lineBytes(tree: ?TokenLineTree): Int64 { return tree.map({ n => n.byteUnits }) ?? 0 }
private func lineCount(tree: ?TokenLineTree): Int64 { return tree.map({ n => n.count }) ?? 0 }
private func lineMerge(a: ?TokenLineTree, b: ?TokenLineTree): ?TokenLineTree {
    if (a.isNone()) { return b }; if (b.isNone()) { return a }
    let x = a.getOrThrow(); let y = b.getOrThrow()
    if (x.priority < y.priority) { return Some(TokenLineTree(x.line, x.left, lineMerge(x.right, b))) }
    return Some(TokenLineTree(y.line, lineMerge(a, y.left), y.right))
}
private func lineSplit(tree: ?TokenLineTree, index: Int64): (?TokenLineTree, ?TokenLineTree) {
    if (tree.isNone()) { return (None, None) }; let n = tree.getOrThrow(); let left = lineCount(n.left)
    if (index <= left) {
        let (a, b) = lineSplit(n.left, index); return (a, Some(TokenLineTree(n.line, b, n.right)))
    }
    let (a, b) = lineSplit(n.right, index - left - 1); return (Some(TokenLineTree(n.line, n.left, a)), b)
}
private func lineAt(tree: ?TokenLineTree, index: Int64): CachedTokenLine {
    let n = tree.getOrThrow(); let left = lineCount(n.left)
    if (index < left) { return lineAt(n.left, index) }; if (index == left) { return n.line }
    return lineAt(n.right, index - left - 1)
}

public class TokenLineCacheUpdate {
    public let cache: TokenLineCache
    public let start: Int64
    public let deleteCount: Int64
    public let tokenizeCalls: Int64
    private let replacement: Array<CachedTokenLine>
    public TokenLineCacheUpdate(cache: TokenLineCache, start: Int64, deleteCount: Int64,
        lines: Array<CachedTokenLine>, tokenizeCalls: Int64) {
        this.cache = cache; this.start = start; this.deleteCount = deleteCount
        this.replacement = lines.clone(); this.tokenizeCalls = tokenizeCalls
    }
    public prop lines: Array<CachedTokenLine> { get() { return replacement.clone() } }
}
// One immutable cache is bound to one actual tokenizer/configuration revision.
// Splicing shares the unmodified prefix/suffix, including line identities.
public class TokenLineCache {
    private let tokenizer: CodeTokenizer
    private let root: ?TokenLineTree
    private let nextId: Int64
    public let revision: String
    private init(tokenizer: CodeTokenizer, root: ?TokenLineTree, nextId: Int64, revision: String) {
        this.tokenizer = tokenizer; this.root = root; this.nextId = nextId; this.revision = revision
    }
    public static func create(tokenizer: CodeTokenizer, lines: Array<String>, revision: String): TokenLineCache {
        var root: ?TokenLineTree = None; var state = TokenizerState(); var id: Int64 = 1
        for (text in lines) {
            let result = tokenizer.tokenizeLine(text, snapshotTokenizerState(state))
            let line = CachedTokenLine(id, text, result.tokens, state, result.state)
            root = lineMerge(root, Some(TokenLineTree(line, None, None))); state = line.outputState(); id += 1
        }
        return TokenLineCache(tokenizer, root, id, revision)
    }
    public prop count: Int64 { get() { return lineCount(root) } }
    public func retokenize(nextTokenizer: CodeTokenizer, nextRevision: String): TokenLineCache {
        var nextRoot: ?TokenLineTree = None; var state = TokenizerState()
        for (i in 0..count) {
            let old = line(i); let result = nextTokenizer.tokenizeLine(old.text, snapshotTokenizerState(state))
            let row = CachedTokenLine(old.id, old.text, result.tokens, state, result.state)
            nextRoot = lineMerge(nextRoot, Some(TokenLineTree(row, None, None))); state = row.outputState()
        }
        return TokenLineCache(nextTokenizer, nextRoot, nextId, nextRevision)
    }
    public func line(index: Int64): CachedTokenLine {
        if (index < 0 || index >= count) { throw IllegalArgumentException("Token line index") }
        return lineAt(root, index)
    }
    public func lineStartByte(index: Int64): Int64 {
        if (index < 0 || index >= count) { throw IllegalArgumentException("Token line index") }
        var current = root; var target = index; var offset: Int64 = 0
        while (let Some(n) <- current) {
            let left = lineCount(n.left)
            if (target < left) { current = n.left }
            else if (target == left) { return offset + lineBytes(n.left) }
            else { offset += lineBytes(n.left) + n.line.text.size + 1; target -= left + 1; current = n.right }
        }
        throw IllegalArgumentException("Token line index")
    }
    public prop byteLength: Int64 { get() { return if (count == 0) { 0 } else { lineBytes(root) - 1 } } }
    public func lineAtByte(offset: Int64): (Int64, Int64) {
        if (offset < 0 || offset > byteLength || count == 0) { throw IllegalArgumentException("Token line byte offset") }
        var current = root; var byte = offset; var index: Int64 = 0
        while (let Some(n) <- current) {
            let before = lineBytes(n.left)
            if (byte < before) { current = n.left }
            else if (byte <= before + n.line.text.size) { return (index + lineCount(n.left), byte - before) }
            else { byte -= before + n.line.text.size + 1; index += lineCount(n.left) + 1; current = n.right }
        }
        throw IllegalArgumentException("Token line byte coordinate")
    }
    public func spliceText(startByte: Int64, endByte: Int64, inserted: String): TokenLineCacheUpdate {
        if (endByte < startByte) { throw IllegalArgumentException("Token text splice") }
        let (first, firstColumn) = lineAtByte(startByte); let (last, lastColumn) = lineAtByte(endByte)
        let lines = ArrayList<String>(); var begin: Int64 = 0
        for (at in 0..inserted.size) {
            if (inserted[at] == b'\n') { lines.add(inserted[begin..at]); begin = at + 1 }
        }
        lines.add(inserted[begin..])
        let firstText = line(first).text; let lastText = line(last).text
        lines[0] = firstText[..firstColumn] + lines[0]
        lines[lines.size - 1] = lines[lines.size - 1] + lastText[lastColumn..]
        if (startByte == endByte && inserted.isEmpty()) { return splice(first, 0, []) }
        var oldStart = first; var oldEnd = last + 1
        var newStart: Int64 = 0; var newEnd = lines.size
        // Preserve source-owned whole boundary lines, including equal repeated
        // lines. Equality alone cannot identify which original line survived.
        if (firstColumn == firstText.size && lines[0] == firstText &&
            (!firstText.isEmpty() || inserted.startsWith("\n"))) {
            oldStart += 1; newStart += 1
        }
        if (oldStart < oldEnd && newStart < newEnd && lastColumn == 0 && lines[newEnd - 1] == lastText) {
            oldEnd -= 1; newEnd -= 1
        }
        let beginLine = newStart
        return splice(oldStart, oldEnd - oldStart, Array<String>(newEnd - beginLine, { i => lines[beginLine + i] }))
    }
    public func splice(start: Int64, deleteCount: Int64, inserted: Array<String>): TokenLineCacheUpdate {
        if (start < 0 || deleteCount < 0 || start + deleteCount > count) { throw IllegalArgumentException("Token line splice") }
        let (prefix, rest) = lineSplit(root, start); let (_, suffix) = lineSplit(rest, deleteCount)
        var state = if (start == 0) { TokenizerState() } else { line(start - 1).outputState() }
        var id = nextId; var replacement: ?TokenLineTree = None
        let changed = ArrayList<CachedTokenLine>(); var calls: Int64 = 0
        for (i in 0..inserted.size) {
            let stable = if (i < deleteCount) { line(start + i).id } else { let allocated = id; id += 1; allocated }
            let result = tokenizer.tokenizeLine(inserted[i], snapshotTokenizerState(state)); calls += 1
            let row = CachedTokenLine(stable, inserted[i], result.tokens, state, result.state)
            replacement = lineMerge(replacement, Some(TokenLineTree(row, None, None))); changed.add(row); state = row.outputState()
        }
        var propagated: Int64 = 0; var remaining = suffix
        while (propagated < lineCount(suffix)) {
            let old = lineAt(suffix, propagated)
            if (old.accepts(state)) { break }
            let result = tokenizer.tokenizeLine(old.text, snapshotTokenizerState(state)); calls += 1
            let row = CachedTokenLine(old.id, old.text, result.tokens, state, result.state)
            replacement = lineMerge(replacement, Some(TokenLineTree(row, None, None))); changed.add(row); state = row.outputState(); propagated += 1
        }
        if (propagated > 0) { let (_, tail) = lineSplit(suffix, propagated); remaining = tail }
        let next = TokenLineCache(tokenizer, lineMerge(lineMerge(prefix, replacement), remaining), id, revision)
        return TokenLineCacheUpdate(next, start, deleteCount + propagated, changed.toArray(), calls)
    }
}
