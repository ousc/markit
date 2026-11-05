package codehl.tests

import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*
import codehl.core.{TokenLineCache, CodeLine, CodeBlock, TokenHtmlRenderer}
import codehl.grammar.{Grammar, GrammarPattern, GrammarCapture}
import codehl.languages.{CodeTokenizer, GrammarTokenizer, LineTokens, TokenizerState, TokenizerContext,
    snapshotTokenizerState, tokenizerStatesEquivalent}

private class CountedLineTokenizer <: CodeTokenizer {
    private let actual: CodeTokenizer
    public var calls: Int64 = 0
    public CountedLineTokenizer(actual: CodeTokenizer) { this.actual = actual }
    public prop name: String { get() { return actual.name } }
    public prop languageIds: Array<String> { get() { return actual.languageIds } }
    public func tokenizeLine(line: String, state: TokenizerState): LineTokens {
        calls += 1; return actual.tokenizeLine(line, state)
    }
}
private func cacheTestTokenizer(): CountedLineTokenizer {
    let rules = [GrammarPattern(name: "comment.block.toy", begin: "/\\*", end: "\\*/"),
        GrammarPattern(name: "keyword.control.toy", matchPattern: "let")]
    return CountedLineTokenizer(GrammarTokenizer(Grammar("Toy", "source.toy", rules, HashMap<String, GrammarPattern>()), ["toy"]))
}
@Test
@Tag[IncrementalCodeLines]
class IncrementalLineCacheTests {
    @TestCase
    func grammarRevisionRetokenizesRealRowsAndKeepsNonPositionalLineIds() {
        let tokenizer = cacheTestTokenizer()
        let initial = TokenLineCache.create(tokenizer, ["let first", "let tail"], "grammar1")
        let inserted = initial.splice(1, 0, ["let new"]).cache
        let nextTokenizer = cacheTestTokenizer()
        let next = inserted.retokenize(nextTokenizer, "grammar2")
        @Expect(nextTokenizer.calls, 3); @Expect(next.revision, "grammar2")
        for (i in 0..next.count) { @Expect(next.line(i).id, inserted.line(i).id) }
        @Expect(next.line(1).id != 2, true)
        @Expect(initial.count, 2); @Expect(initial.line(1).text, "let tail")
    }
    @TestCase
    func interiorEditTokenizesOneLineAndSharesStableSuffixAndOldSnapshot() {
        let tokenizer = cacheTestTokenizer()
        let cache = TokenLineCache.create(tokenizer, Array<String>(4096, repeat: "let value = 1"), "toy-v1")
        @Expect(tokenizer.calls, 4096)
        let old = cache.line(2048); let tail = cache.line(4095)
        tokenizer.calls = 0
        let byte = 2048 * ("let value = 1".size + 1) + "let value = ".size
        let update = cache.spliceText(byte, byte + 1, "2")
        @Expect(update.tokenizeCalls, 1); @Expect(tokenizer.calls, 1)
        @Expect(update.start, 2048); @Expect(update.deleteCount, 1); @Expect(update.lines.size, 1)
        @Expect(update.cache.line(2048).id, old.id); @Expect(update.cache.line(2048).text, "let value = 2")
        @Expect(old.text, "let value = 1"); @Expect(refEq(tail, update.cache.line(4095)), true)
        let current = update.cache.line(2048)
        let rendered = CodeLine(2049, current.text, current.tokens, true, true)
        let fragment = TokenHtmlRenderer().renderLine(rendered)
        let whole = CodeBlock("toy", "codehl", [rendered], current.outputState()).toHtml()
        @Expect(whole, "<pre class=\"codehl codehl-lang-toy\"><code>" + fragment + "</code></pre>")
        @Expect(fragment.size < 512, true)
        @Expect(refEq(cache.line(2047), update.cache.line(2047)), true)
        let inserted = update.cache.splice(1, 0, ["new line"])
        @Expect(inserted.tokenizeCalls, 1); @Expect(inserted.cache.count, 4097)
        @Expect(refEq(tail, inserted.cache.line(4096)), true)
        @Expect(inserted.cache.line(1).id != inserted.cache.line(2).id, true)
        let restored = inserted.cache.splice(1, 1, [])
        @Expect(restored.tokenizeCalls, 0); @Expect(restored.cache.count, 4096)
        @Expect(refEq(tail, restored.cache.line(4095)), true)
    }
    @TestCase
    func sourceBoundaryInsertionsAndDeletionKeepOriginalRepeatedLineIdentities() {
        let tokenizer = cacheTestTokenizer()
        let cache = TokenLineCache.create(tokenizer, ["same", "same", "tail"], "toy-v1")
        let first = cache.line(0); let second = cache.line(1); let tail = cache.line(2)
        let beforeLine = cache.spliceText(0, 0, "new\n")
        @Expect(beforeLine.cache.line(0).text, "new")
        @Expect(refEq(first, beforeLine.cache.line(1)), true)
        @Expect(refEq(second, beforeLine.cache.line(2)), true)
        @Expect(refEq(tail, beforeLine.cache.line(3)), true)
        @Expect(beforeLine.cache.line(0).id != first.id, true)
        let afterLine = cache.spliceText("same".size, "same".size, "\nnew")
        @Expect(refEq(first, afterLine.cache.line(0)), true)
        @Expect(afterLine.cache.line(1).text, "new")
        @Expect(refEq(second, afterLine.cache.line(2)), true)
        // Identical text does not authorize retaining the removed first ID.
        let deletedFirst = cache.spliceText(0, "same\n".size, "")
        @Expect(refEq(second, deletedFirst.cache.line(0)), true)
        @Expect(refEq(tail, deletedFirst.cache.line(1)), true)
        @Expect(deletedFirst.tokenizeCalls, 0)
        @Expect(cache.line(0).id, first.id); @Expect(cache.count, 3)
        for (updated in [beforeLine.cache, afterLine.cache, deletedFirst.cache]) {
            var state = TokenizerState()
            for (i in 0..updated.count) {
                let row = updated.line(i); let full = tokenizer.tokenizeLine(row.text, state)
                @Expect(tokenizerStatesEquivalent(row.inputState(), state), true)
                @Expect(tokenizerStatesEquivalent(row.outputState(), full.state), true)
                @Expect(row.tokens.size, full.tokens.size)
                for (j in 0..full.tokens.size) {
                    @Expect(row.tokens[j].scope, full.tokens[j].scope)
                    @Expect(row.tokens[j].startByte, full.tokens[j].startByte); @Expect(row.tokens[j].endByte, full.tokens[j].endByte)
                }
                state = full.state
            }
        }
    }
    @TestCase
    func multilineCommentPropagatesThroughActualCloseThenConverges() {
        let tokenizer = cacheTestTokenizer()
        let cache = TokenLineCache.create(tokenizer, ["let a", "body", "more", "*/ let end", "let tail"], "toy-v1")
        tokenizer.calls = 0
        let update = cache.splice(1, 1, ["/* body"])
        @Expect(tokenizer.calls, 3); @Expect(update.tokenizeCalls, 3)
        @Expect(update.deleteCount, 3); @Expect(update.lines.size, 3)
        @Expect(refEq(cache.line(4), update.cache.line(4)), true)
        @Expect(cache.line(1).outputState().isInitial(), true)
        @Expect(update.cache.line(1).outputState().isInitial(), false)
        var fullState = TokenizerState()
        for (i in 0..update.cache.count) {
            let row = update.cache.line(i); let expected = tokenizer.tokenizeLine(row.text, fullState)
            @Expect(tokenizerStatesEquivalent(row.inputState(), fullState), true)
            @Expect(tokenizerStatesEquivalent(row.outputState(), expected.state), true)
            @Expect(row.tokens.size, expected.tokens.size)
            for (j in 0..expected.tokens.size) {
                @Expect(row.tokens[j].scope, expected.tokens[j].scope)
                @Expect(row.tokens[j].startByte, expected.tokens[j].startByte); @Expect(row.tokens[j].endByte, expected.tokens[j].endByte)
            }
            fullState = expected.state
        }
    }
    @TestCase
    func snapshotOwnsMutableContainersAndComparesDynamicContextFields() {
        let rule = GrammarPattern(matchPattern: "x"); let captures = HashMap<Int64, GrammarCapture>()
        captures[1] = GrammarCapture(name: "capture.toy")
        let patterns = [rule]
        let state = TokenizerState(mode: "active", contexts: [TokenizerContext("scope", "content", "END-a", "while-a", true,
            patterns, captures, whileCaptures: captures, grammarScope: "source.toy", canCarryAcrossLines: true)])
        let saved = snapshotTokenizerState(state)
        @Expect(tokenizerStatesEquivalent(state, saved), true)
        captures.clear(); patterns[0] = GrammarPattern(matchPattern: "y")
        @Expect(saved.contexts[0].endCaptures.size, 1); @Expect(saved.contexts[0].whileCaptures.size, 1)
        @Expect(refEq(saved.contexts[0].patterns[0], rule), true)
        @Expect(tokenizerStatesEquivalent(state, saved), false)
        let changed = TokenizerState(mode: "active", contexts: [TokenizerContext("scope", "content", "END-b", "while-a", true,
            saved.contexts[0].patterns, saved.contexts[0].endCaptures, whileCaptures: saved.contexts[0].whileCaptures,
            grammarScope: "source.toy", canCarryAcrossLines: true)])
        @Expect(tokenizerStatesEquivalent(changed, saved), false)
    }
}
