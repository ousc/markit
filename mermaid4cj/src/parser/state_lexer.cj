package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceContext, MermaidSourceSpan}

private let stateLexPatterns: Array<String> = ["^(?:click(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:href(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:\"[^\"]*\")",
    "^(?:default(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+tb[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+bt[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+rl[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+lr[^\\n]*)",
    "^(?:[\\n]+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:((?!\\n)[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}])+)",
    "^(?:#[^\\n]*)", "^(?:%%(?!\\{)[^\\n]*)",
    "^(?:scale[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[0-9]+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+width(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:acctitle[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:(?!\\n||)*[^\\n]*)",
    "^(?:accdescr[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:(?!\\n||)*[^\\n]*)",
    "^(?:accdescr[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\{[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:[\\}])", "^(?:[^\\}]*)",
    "^(?:classdef[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:default[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[A-Za-z0-9_]+[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[^\\n]*)",
    "^(?:class[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:([A-Za-z0-9_]+)+((,[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*[A-Za-z0-9_]+)*))",
    "^(?:[^\\n]*)",
    "^(?:style[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[A-Za-z0-9_,]+[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[^\\n]*)",
    "^(?:scale[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[0-9]+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+width(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:state[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*<<fork>>)", "^(?:[^\\n\\r\u{2028}\u{2029}]*<<join>>)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*<<choice>>)", "^(?:[^\\n\\r\u{2028}\u{2029}]*\\[\\[fork\\]\\])",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*\\[\\[join\\]\\])", "^(?:[^\\n\\r\u{2028}\u{2029}]*\\[\\[choice\\]\\])",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+tb[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+bt[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+rl[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+lr[^\\n]*)",
    "^(?:[\"])",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*as[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[^\\n\\{]*)", "^(?:[\"])", "^(?:[^\"]*)",
    "^(?:[A-Za-z0-9_]+[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+[A-Za-z0-9_]+[^\\n\\r\u{2028}\u{2029}]*?\\{)",
    "^(?:[^\\n\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\{]+)",
    "^(?:\\n)", "^(?:\\{)", "^(?:\\})", "^(?:[\\n])",
    "^(?:note[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:left of(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:right of(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:\")",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*as[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:[\"])", "^(?:[^\"]*)", "^(?:[^\\n]*)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*[^:\\n\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\-]+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[^:\\n;]+)",
    "^(?:(?s:.)*?\\n[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*end note(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:statediagram[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:statediagram-v2[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:hide empty description(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:\\[\\*\\])",
    "^(?:[^:\\n\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\-\\{]+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:(?:[^:\\n;]|:[^:\\n;])+)",
    "^(?:-->)", "^(?:--)", "^(?::::)", "^(?:\\z)", "^(?:[^\\n\\r\u{2028}\u{2029}])"]
private let stateLexConditionOffsets: Array<Int64> = [0, 3, 23, 24, 27, 29, 30, 33, 33, 34, 34, 35, 36, 37, 38, 40, 42,
    43, 44, 48, 48, 49, 51, 51, 66, 69, 102]
private let stateLexActiveRules: Array<Int64> = [10, 11, 12, 10, 11, 12, 23, 27, 30, 36, 43, 44, 45, 46, 56, 57, 58, 72,
    73, 74, 75, 76, 77, 65, 62, 63, 64, 67, 68, 66, 59, 60, 61, 32, 31, 29, 28, 26, 24, 25, 21, 22, 19, 17, 14, 15, 34,
    35, 49, 50, 51, 10, 11, 12, 37, 38, 39, 40, 41, 42, 47, 48, 52, 53, 54, 55, 10, 11, 12, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9,
    11, 12, 13, 16, 18, 20, 23, 27, 30, 33, 36, 55, 58, 69, 70, 71, 72, 73, 74, 75, 77, 78, 79]

protected class StateLexTraceEvent {
    StateLexTraceEvent(let rule: Int64, let wireStart: Int64, let wireEnd: Int64, let text: String,
        let before: Array<Int64>, let after: Array<Int64>, let symbol: Int64) {}
}

protected class StateGrammarTrace {
    let lexical = ArrayList<StateLexTraceEvent>();
    let productions = ArrayList<Int64>();
    StateGrammarTrace() {}
}

internal class StateLexToken {
    StateLexToken(let symbol: Int64, let text: String, let raw: String, let span: MermaidSourceSpan,
        let syntaxSpan: MermaidSourceSpan, let bodyStart: Int64, let bodyEnd: Int64, let wireStart: Int64,
        let wireEnd: Int64, let rule: Int64) {}
}

internal class StateNativeLexer {
    let context: MermaidSourceContext
    let input: StateWireText
    let lowered: String
    let patterns: Array<Regex>
    let states = ArrayList<Int64>()
    let trace: ?StateGrammarTrace
    var offset: Int64 = 0
    var done = false
    var error: ?MermaidDiagnostic = None
    var value = ""
    var semanticStart: Int64 = 0
    var semanticEnd: Int64 = 0
    var pendingStateStart: ?Int64 = None
    StateNativeLexer(context: MermaidSourceContext, trace!: ?StateGrammarTrace = None) {
        this.context = context
        this.trace = trace
        input = stateMakeWire(context.body)
        lowered = input.wire.toAsciiLower()
        patterns = Array<Regex>(stateLexPatterns.size, {i => Regex(stateLexPatterns[i], [RegexFlag.Unicode])})
        states.add(25)
    }
    func push(state: Int64): Unit {
        states.add(state)
    }
    func pop(): Unit {
        if (states.size > 1) {
            states.remove(at: states.size - 1)
        }
    }
    func trimValue(first: Int64, last: Int64): Unit {
        var a = first;
        var b = last
        while (a < b) {
            let n = stateNextScalar(input.wire, a);
            if (!stateJsSpace(input.wire[a..n].toRuneArray()[0])) {
                break
            };
            a = n
        }
        while (b > a) {
            var p = b - 1;
            while (p > a && (input.wire[p] & 0xC0) == 0x80) {
                p--
            };
            if (!stateJsSpace(input.wire[p..b].toRuneArray()[0])) {
                break
            };
            b = p
        }
        value = input.wire[a..b]
        semanticStart = a
        semanticEnd = b
    }
    // Validate one complete inline ID/class using the same pinned INITIAL
    // rule order and already compiled patterns as idStatement. This does not
    // advance the source lexer or parse source a second time.
    func acceptsWholeInlineIdentifier(text: String): Bool {
        if (text.isEmpty() || text.contains("%%")) {
            return false
        }
        let candidate = text.toAsciiLower()
        for (at in stateLexConditionOffsets[25]..stateLexConditionOffsets[26]) {
            let rule = stateLexActiveRules[at]
            if (let Some(found) <- patterns[rule].find(candidate)) {
                let position = found.matchPosition()
                // Pinned rule73 is ID; DEFAULT, EDGE_STATE and other tokens
                // must not be reinterpreted as an ordinary inline class/ID.
                return rule == 73 && position.start == 0 && position.end == candidate.size
            }
        }
        return false
    }
    func processId(): Bool {
        if (let Some(index) <- value.indexOf("%%")) {
            if (index == 0) {
                return false
            }
            offset = semanticStart + index
            semanticEnd = offset
            value = input.wire[semanticStart..offset]
            if (offset < input.wire.size) {
                done = false
            }
        };
        return true
    }
    func action(rule: Int64): Int64 {
        match (rule) {
            case 0 => return 38
            case 1 => return 40
            case 2 => return 39
            case 3 => return 44
            case 4 => return 51
            case 5 => return 52
            case 6 => return 53
            case 7 => return 54
            case 8 => return 5
            case 9 => return 0
            case 10 => return 0
            case 11 => return 0
            case 12 => return 0
            case 13 =>
                push(18);
                return 17
            case 14 => return 18
            case 15 =>
                pop();
                return 0
            case 16 =>
                push(17);
                return 33
            case 17 =>
                pop();
                return 34
            case 18 =>
                push(16);
                return 35
            case 19 =>
                pop();
                return 36
            case 20 =>
                push(15);
                return 0
            case 21 =>
                pop();
                return 0
            case 22 => return 37
            case 23 =>
                push(14);
                return 41
            case 24 =>
                pop();
                push(13);
                return 42
            case 25 =>
                pop();
                push(13);
                return 42
            case 26 =>
                pop();
                return 43
            case 27 =>
                push(12);
                return 48
            case 28 =>
                pop();
                push(11);
                return 49
            case 29 =>
                pop();
                return 50
            case 30 =>
                push(10);
                return 45
            case 31 =>
                pop();
                push(8);
                return 46
            case 32 =>
                pop();
                return 47
            case 33 =>
                push(18);
                return 17
            case 34 => return 18
            case 35 =>
                pop();
                return 0
            case 36 =>
                push(23);
                return 0
            case 37 =>
                pop();
                trimValue(semanticStart, semanticEnd - 8);
                return 25
            case 38 =>
                pop();
                trimValue(semanticStart, semanticEnd - 8);
                return 26
            case 39 =>
                pop();
                trimValue(semanticStart, semanticEnd - 10);
                return 27
            case 40 =>
                pop();
                trimValue(semanticStart, semanticEnd - 8);
                return 25
            case 41 =>
                pop();
                trimValue(semanticStart, semanticEnd - 8);
                return 26
            case 42 =>
                pop();
                trimValue(semanticStart, semanticEnd - 10);
                return 27
            case 43 => return 51
            case 44 => return 52
            case 45 => return 53
            case 46 => return 54
            case 47 =>
                push(21);
                return 0
            case 48 =>
                push(20);
                return 23
            case 49 =>
                if (!processId()) {
                    return 0
                };
                pop();
                return 24
            case 50 =>
                pop();
                return 0
            case 51 => return 22
            case 52 =>
                error = Some(
                    MermaidDiagnostic("state.lexical", "State name must be a single word: " + stateTrimJs(value),
                        context.originalSpan(input.bodyStart(semanticStart), input.bodyEnd(semanticEnd)),
                        MermaidDiagnosticSeverity.Error))
                return -1
            case 53 => return 19
            case 54 =>
                pop();
                return 0
            case 55 =>
                pop();
                push(1);
                return 20
            case 56 =>
                pop();
                return 21
            case 57 => return 0
            case 58 =>
                push(6);
                return 29
            case 59 =>
                pop();
                push(5);
                return 59
            case 60 =>
                pop();
                push(5);
                return 60
            case 61 =>
                pop();
                push(3);
                return 0
            case 62 =>
                pop();
                push(2);
                return 23
            case 63 => return 0
            case 64 => return 31
            case 65 =>
                if (!processId()) {
                    return 0
                };
                pop();
                return 24
            case 66 =>
                if (!processId()) {
                    return 0
                };
                pop();
                push(4);
                return 24
            case 67 =>
                pop();
                trimValue(semanticStart, semanticEnd);
                if (!value.isEmpty() && value[0] == b':') {
                    trimValue(semanticStart + 1, semanticEnd)
                };
                return 31
            case 68 =>
                pop();
                trimValue(semanticStart, semanticEnd - 8);
                return 31
            case 69 => return 6
            case 70 => return 6
            case 71 => return 16
            case 72 => return 57
            case 73 =>
                if (!processId()) {
                    return 0
                };
                return 24
            case 74 =>
                trimValue(semanticStart, semanticEnd);
                return 14
            case 75 => return 15
            case 76 => return 28
            case 77 => return 58
            case 78 => return 5
            case 79 => return -1
            case _ => return -1
        }
    }
    func eof(): StateLexToken {
        let point = context.originalSpan(context.body.size, context.body.size)
        return StateLexToken(1, "", "", point, point, context.body.size, context.body.size, input.wire.size,
            input.wire.size, -1)
    }
    func next(): StateLexToken {
        while (!done) {
            if (offset >= input.wire.size) {
                done = true
            }
            let state = states[states.size - 1];
            let oldSize = states.size;
            var matched = false
            for (at in stateLexConditionOffsets[state]..stateLexConditionOffsets[state + 1]) {
                let rule = stateLexActiveRules[at]
                if (let Some(found) <- patterns[rule].find(lowered[offset..])) {
                    let position = found.matchPosition();
                    if (position.start != 0) {
                        throw IllegalStateException("Anchored State lexical pattern moved")
                    }
                    let first = offset;
                    offset += position.end
                    matched = true
                    value = input.wire[first..offset]
                    semanticStart = first
                    semanticEnd = offset
                    if (rule == 36) {
                        pendingStateStart = Some(first)
                    }
                    let before = if (trace.isSome()) {
                        states.toArray()
                    } else {
                        Array<Int64>()
                    }
                    let symbol = action(rule)
                    // The original lexer throws before the wrapper can record/return a token.
                    if (error.isSome()) {
                        done = true
                        return eof()
                    }
                    if (let Some(record) <- trace) {
                        record.lexical.add(StateLexTraceEvent(rule, first, offset, value, before, states.toArray(),
                            symbol))
                    }
                    if (symbol != 0) {
                        let bodyStart = input.bodyStart(semanticStart)
                        let bodyEnd = if (semanticEnd == semanticStart) {
                            bodyStart
                        } else {
                            input.bodyEnd(semanticEnd)
                        }
                        var syntaxFirst = first
                        if (symbol == 22 || symbol == 19 || symbol == 25 || symbol == 26 || symbol == 27) {
                            if (let Some(pending) <- pendingStateStart) {
                                syntaxFirst = pending
                                pendingStateStart = None
                            }
                        }
                        let originStart = input.bodyStart(syntaxFirst);
                        let originEnd = if (offset == syntaxFirst) {
                            originStart
                        } else {
                            input.bodyEnd(offset)
                        }
                        return StateLexToken(symbol, value, context.body[bodyStart..bodyEnd],
                            context.originalSpan(bodyStart, bodyEnd), context.originalSpan(originStart, originEnd),
                            bodyStart, bodyEnd, semanticStart, semanticEnd, rule)
                    }
                    if (offset == first && state == states[states.size - 1] && oldSize == states.size && !done) {
                        throw IllegalStateException("Empty State lexer action made no progress")
                    }
                    break
                }
            }
            if (!matched) {
                if (done) {
                    return eof()
                }
                let first = input.bodyStart(offset);
                let end = input.bodyEnd(stateNextScalar(input.wire, offset))
                error = Some(
                    MermaidDiagnostic("state.lexical", "Unrecognized State declaration token",
                        context.originalSpan(first, max(first, end)), MermaidDiagnosticSeverity.Error))
                done = true
                return eof()
            }
        };
        return eof()
    }
}
