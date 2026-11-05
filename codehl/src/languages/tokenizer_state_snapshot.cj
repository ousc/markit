package codehl.languages

import std.collection.HashMap
import codehl.grammar.{GrammarCapture, GrammarPattern}

// Grammar rules are configured immutable objects; identity is part of the
// active grammar revision. Copy mutable context arrays/maps at cache ingress.
private func snapshotCaptures(values: HashMap<Int64, GrammarCapture>): HashMap<Int64, GrammarCapture> {
    let result = HashMap<Int64, GrammarCapture>()
    for ((key, value) in values) { result[key] = value }
    return result
}
public func snapshotTokenizerState(state: TokenizerState): TokenizerState {
    let contexts = Array<TokenizerContext>(state.contexts.size, { i =>
        let c = state.contexts[i]
        TokenizerContext(c.scope, c.contentScope, c.endPattern, c.whilePattern, c.applyEndPatternLast,
            c.patterns.clone(), snapshotCaptures(c.endCaptures), whileCaptures: snapshotCaptures(c.whileCaptures),
            grammarScope: c.grammarScope, canCarryAcrossLines: c.canCarryAcrossLines)
    })
    return TokenizerState(mode: state.mode, contexts: contexts)
}
private func samePatterns(a: Array<GrammarPattern>, b: Array<GrammarPattern>): Bool {
    if (a.size != b.size) { return false }
    for (i in 0..a.size) { if (!refEq(a[i], b[i])) { return false } }
    return true
}
private func sameCaptures(a: HashMap<Int64, GrammarCapture>, b: HashMap<Int64, GrammarCapture>): Bool {
    if (a.size != b.size) { return false }
    for ((key, value) in a) {
        if (let Some(other) <- b.get(key)) { if (!refEq(value, other)) { return false } }
        else { return false }
    }
    return true
}
public func tokenizerStatesEquivalent(a: TokenizerState, b: TokenizerState): Bool {
    if (a.mode != b.mode || a.contexts.size != b.contexts.size) { return false }
    for (i in 0..a.contexts.size) {
        let x = a.contexts[i]; let y = b.contexts[i]
        if (x.scope != y.scope || x.contentScope != y.contentScope || x.endPattern != y.endPattern ||
            x.whilePattern != y.whilePattern || x.applyEndPatternLast != y.applyEndPatternLast ||
            x.grammarScope != y.grammarScope || x.canCarryAcrossLines != y.canCarryAcrossLines ||
            !samePatterns(x.patterns, y.patterns) || !sameCaptures(x.endCaptures, y.endCaptures) ||
            !sameCaptures(x.whileCaptures, y.whileCaptures)) { return false }
    }
    return true
}
