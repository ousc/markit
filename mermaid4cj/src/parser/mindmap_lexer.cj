package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceContext, MermaidSourceSpan}

private let mindmapLexPatterns: Array<String> = ["^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*%%[^\\n\\r\u{2028}\u{2029}]*)",
    "^(?:mindmap(?=\\z|[^A-Za-z0-9_]))", "^(?::::)", "^(?:[^\\n\\r\u{2028}\u{2029}]+)", "^(?:\\n)", "^(?:::icon\\()",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+[\\n])",
    "^(?:[\\n]+)", "^(?:[^\\)]+)", "^(?:\\))", "^(?:-\\))", "^(?:\\(-)", "^(?:\\)\\))", "^(?:\\))", "^(?:\\(\\()",
    "^(?:\\{\\{)", "^(?:\\()", "^(?:\\[)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[^\\(\\[\\n\\)\\{\\}]+)", "^(?:\\z)", "^(?:[\"][`])", "^(?:[^`\"]+)", "^(?:[`][\"])", "^(?:[\"])",
    "^(?:[^\"]+)", "^(?:[\"])", "^(?:[\\)]\\))", "^(?:[\\)])", "^(?:[\\]])", "^(?:\\}\\})", "^(?:\\(-)", "^(?:-\\))",
    "^(?:\\(\\()", "^(?:\\()", "^(?:[^\\)\\]\\(\\}]+)", "^(?:[^\\n\\r\u{2028}\u{2029}]+(?!\\(\\())"]
private let mindmapLexConditionOffsets: Array<Int64> = [0, 2, 4, 6, 8, 20, 37]
private let mindmapLexActiveRules: Array<Int64> = [3, 4, 8, 9, 22, 23, 25, 26, 21, 24, 27, 28, 29, 30, 31, 32, 33, 34,
    35, 36, 0, 1, 2, 5, 6, 7, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]

protected class MindmapLexTraceEvent {
    MindmapLexTraceEvent(let rule: Int64, let wireStart: Int64, let wireEnd: Int64, let bodyStart: Int64,
        let bodyEnd: Int64, let text: String, let raw: String, let before: Array<Int64>, let after: Array<Int64>,
        let symbol: Int64) {}
}

protected class MindmapGrammarTrace {
    let lexical = ArrayList<MindmapLexTraceEvent>()
    let productions = ArrayList<Int64>()
    MindmapGrammarTrace() {}
}

internal class MindmapLexToken {
    MindmapLexToken(let symbol: Int64, let raw: String, let text: String, let span: MermaidSourceSpan,
        let bodyStart: Int64, let bodyEnd: Int64, let declarationSpan!: ?MermaidSourceSpan = None) {}
}

internal class MindmapNativeLexer {
    let context: MermaidSourceContext
    let input: MindmapWireText
    let lowered: String
    let patterns: Array<Regex>
    let states = ArrayList<Int64>()
    let trace: ?MindmapGrammarTrace
    private var iconOpening: ?Int64 = None
    private var classOpening: ?Int64 = None
    var offset: Int64 = 0
    var done = false
    var error: ?MermaidDiagnostic = None
    MindmapNativeLexer(context: MermaidSourceContext, trace!: ?MindmapGrammarTrace = None) {
        this.context = context
        this.trace = trace
        input = mindmapMakeWire(context.body)
        lowered = input.wire.toAsciiLower()
        patterns = Array<Regex>(mindmapLexPatterns.size, {i => Regex(mindmapLexPatterns[i], [RegexFlag.Unicode])})
        states.add(5)
    }
    func push(state: Int64): Unit {
        states.add(state)
    }
    func pop(): Unit {
        if (states.size > 1) {
            states.remove(at: states.size - 1)
        }
    }
    func action(rule: Int64): Int64 {
        match (rule) {
            case 0 => return 6
            case 1 => return 8
            case 2 =>
                push(0);
                return 0
            case 3 =>
                pop();
                return 16
            case 4 =>
                pop();
                return 0
            case 5 =>
                push(1);
                return 0
            case 6 => return 6
            case 7 => return 7
            case 8 => return 15
            case 9 =>
                pop();
                return 0
            case 10 =>
                push(4);
                return 19
            case 11 =>
                push(4);
                return 19
            case 12 =>
                push(4);
                return 19
            case 13 =>
                push(4);
                return 19
            case 14 =>
                push(4);
                return 19
            case 15 =>
                push(4);
                return 19
            case 16 =>
                push(4);
                return 19
            case 17 =>
                push(4);
                return 19
            case 18 => return 13
            case 19 => return 22
            case 20 => return 11
            case 21 =>
                push(2);
                return 0
            case 22 => return 20
            case 23 =>
                pop();
                return 0
            case 24 =>
                push(3);
                return 0
            case 25 => return 20
            case 26 =>
                pop();
                return 0
            case 27 =>
                pop();
                return 21
            case 28 =>
                pop();
                return 21
            case 29 =>
                pop();
                return 21
            case 30 =>
                pop();
                return 21
            case 31 =>
                pop();
                return 21
            case 32 =>
                pop();
                return 21
            case 33 =>
                pop();
                return 21
            case 34 =>
                pop();
                return 21
            case 35 => return 20
            case 36 => return 20
            case _ => return -1
        }
    }
    func eof(): MindmapLexToken {
        let point = context.originalSpan(context.body.size, context.body.size)
        return MindmapLexToken(1, "", "", point, context.body.size, context.body.size)
    }
    func next(): MindmapLexToken {
        while (!done) {
            if (offset >= input.wire.size) {
                done = true
            }
            let state = states[states.size - 1];
            let oldSize = states.size
            var matched = false
            for (at in mindmapLexConditionOffsets[state]..mindmapLexConditionOffsets[state + 1]) {
                let rule = mindmapLexActiveRules[at]
                if (let Some(found) <- patterns[rule].find(lowered[offset..])) {
                    let position = found.matchPosition()
                    if (position.start != 0) {
                        throw IllegalStateException("Anchored Mindmap lexical pattern moved")
                    }
                    let first = offset;
                    offset += position.end
                    matched = true
                    let startBody = input.bodyStart(first)
                    let endBody = if (offset == first) {
                        startBody
                    } else {
                        input.bodyEnd(offset)
                    }
                    var text = input.wire[first..offset];
                    var raw = context.body[startBody..endBody]
                    let before = if (trace.isSome()) {
                        states.toArray()
                    } else {
                        Array<Int64>()
                    }
                    if (rule == 2) {
                        classOpening = Some(first)
                    }
                    if (rule == 5) {
                        iconOpening = Some(first)
                    }
                    let symbol = action(rule)
                    var declarationSpan: ?MermaidSourceSpan = None
                    if (symbol == 15) {
                        if (let Some(opening) <- iconOpening) {
                            let closing = if (offset < input.wire.size && input.wire[offset] == b')') {
                                offset + 1
                            } else {
                                offset
                            }
                            declarationSpan = Some(
                                context.originalSpan(input.bodyStart(opening), input.bodyEnd(closing)))
                        }
                        iconOpening = None
                    } else if (symbol == 16) {
                        if (let Some(opening) <- classOpening) {
                            declarationSpan = Some(context.originalSpan(input.bodyStart(opening), endBody))
                        }
                        classOpening = None
                    }
                    if (let Some(record) <- trace) {
                        record
                            .lexical
                            .add(
                                MindmapLexTraceEvent(rule, first, offset, startBody, endBody, text, raw, before,
                                    states.toArray(), symbol))
                    }
                    if (symbol != 0) {
                        return MindmapLexToken(symbol, raw, text, context.originalSpan(startBody, endBody), startBody,
                            endBody, declarationSpan: declarationSpan)
                    }
                    if (offset == first && state == states[states.size - 1] && oldSize == states.size && !done) {
                        throw IllegalStateException("Empty Mindmap lexer action made no progress")
                    }
                    break
                }
            }
            if (!matched) {
                if (done) {
                    return eof()
                }
                let start = input.bodyStart(offset);
                let end = input.bodyEnd(mindmapNextScalar(input.wire, offset))
                error = Some(
                    MermaidDiagnostic("mindmap.lexical", "Unrecognized Mindmap declaration token",
                        context.originalSpan(start, max(start, end)), MermaidDiagnosticSeverity.Error))
                done = true
                return eof()
            }
        }
        return eof()
    }
}
