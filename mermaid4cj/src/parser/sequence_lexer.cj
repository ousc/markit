package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceContext, MermaidSourceSpan}

// Pinned Sequence94-rule lexical machine. ASCII-only search folding matches JS /i(no u);
// returned lexemes are original wire/source values, never lowercased identifiers.
private let sequenceLexPatterns: Array<String> = ["^(?:[\\n]+)",
    "^(?:[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:((?!\\n)[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}])+)",
    "^(?:#[^\\n]*)", "^(?:%(?!\\{)[^\\n]*)", "^(?:[^\\}]%%[^\\n]*)",
    "^(?:([0-9]+(\\.[0-9]{1,2})?|\\.[0-9]{1,2})(?=[ \\n]+))", "^(?:@\\{)", "^(?:[^\\}]+)",
    "^(?:\\}(?=[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+as[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]))",
    "^(?:\\})",
    "^(?:[^<>:\\n,;@\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+(?=[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*@\\{))",
    "^(?:[^<>:\\n,;@\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+(?=[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+as[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]))",
    "^(?:[^<>:\\n,;@]+(?=[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*[\\n;#]|\\z))",
    "^(?:[^<>:\\n,;@]*<[^\\n]*)", "^(?:[^\\n]+)", "^(?:box(?=\\z|[^a-za-z0-9_]))",
    "^(?:participant(?=\\z|[^a-za-z0-9_]))", "^(?:actor(?=\\z|[^a-za-z0-9_]))", "^(?:create(?=\\z|[^a-za-z0-9_]))",
    "^(?:destroy(?=\\z|[^a-za-z0-9_]))", "^(?:as(?=\\z|[^a-za-z0-9_]))", "^(?:(?:))", "^(?:loop(?=\\z|[^a-za-z0-9_]))",
    "^(?:rect(?=\\z|[^a-za-z0-9_]))", "^(?:opt(?=\\z|[^a-za-z0-9_]))", "^(?:alt(?=\\z|[^a-za-z0-9_]))",
    "^(?:else(?=\\z|[^a-za-z0-9_]))", "^(?:par(?=\\z|[^a-za-z0-9_]))", "^(?:par_over(?=\\z|[^a-za-z0-9_]))",
    "^(?:and(?=\\z|[^a-za-z0-9_]))", "^(?:critical(?=\\z|[^a-za-z0-9_]))", "^(?:option(?=\\z|[^a-za-z0-9_]))",
    "^(?:break(?=\\z|[^a-za-z0-9_]))", "^(?:(?:[:]?(?:no)?wrap)?[^#\\n;]*)", "^(?:end(?=\\z|[^a-za-z0-9_]))",
    "^(?:left of(?=\\z|[^a-za-z0-9_]))", "^(?:right of(?=\\z|[^a-za-z0-9_]))",
    "^(?:links(?=[ \\t]+[^\\/\\\\\\+\\(\\)<>:\\n,;\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\-]))",
    "^(?:link(?=[ \\t]+[^\\/\\\\\\+\\(\\)<>:\\n,;\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\-]))",
    "^(?:properties(?=[ \\t]+[^\\/\\\\\\+\\(\\)<>:\\n,;\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\-]))",
    "^(?:details(?=[ \\t]+[^\\/\\\\\\+\\(\\)<>:\\n,;\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\-]))",
    "^(?:over(?=\\z|[^a-za-z0-9_]))", "^(?:note(?=\\z|[^a-za-z0-9_]))", "^(?:activate(?=\\z|[^a-za-z0-9_]))",
    "^(?:deactivate(?=\\z|[^a-za-z0-9_]))",
    "^(?:title[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^#\\n;]+)",
    "^(?:title:[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^#\\n;]+)",
    "^(?:acctitle[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:(?!\\n||)*[^\\n]*)",
    "^(?:accdescr[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:(?!\\n||)*[^\\n]*)",
    "^(?:accdescr[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\{[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:[\\}])", "^(?:[^\\}]*)", "^(?:sequencediagram(?=\\z|[^a-za-z0-9_]))", "^(?:autonumber(?=\\z|[^a-za-z0-9_]))",
    "^(?:off(?=\\z|[^a-za-z0-9_]))", "^(?:,)", "^(?:;)",
    "^(?:[^\\/\\\\\\+\\()\\+<\\->\\->:\\n,;]+((?!(-x|--x|-\\)|--\\)|-\\|\\\\|-\\\\|-\\/|-\\/\\/|-\\|\\/|\\/\\|-|\\\\\\|-|\\/\\/-|\\\\\\\\-|\\/\\|-|--\\|\\\\|--|\\(\\)))[\\-]*[^\\+<\\->\\->:\\n,;]+)*)",
    "^(?:->>)", "^(?:<<->>)", "^(?:-->>)", "^(?:<<-->>)", "^(?:->)", "^(?:-->)", "^(?:-[x])", "^(?:--[x])",
    "^(?:-[\\)])", "^(?:--[\\)])", "^(?:--\\|\\\\)", "^(?:--\\|\\/)", "^(?:--\\\\\\\\)", "^(?:--\\/\\/)",
    "^(?:\\/\\|--)", "^(?:\\\\\\|--)", "^(?:\\/\\/--)", "^(?:\\\\\\\\--)", "^(?:-\\|\\\\)", "^(?:-\\|\\/)",
    "^(?:-\\\\\\\\)", "^(?:-\\/\\/)", "^(?:\\/\\|-)", "^(?:\\\\\\|-)", "^(?:\\/\\/-)", "^(?:\\\\\\\\-)",
    "^(?::(?:(?:no)?wrap)?[^#\\n;]*)", "^(?::)", "^(?:\\+)", "^(?:-)", "^(?:\\(\\))", "^(?:\\z)",
    "^(?:[^\\n\\r\u{2028}\u{2029}])"]
private let sequenceLexConditionNames: Array<String> = ["acc_descr_multiline", "acc_descr", "acc_title", "ID", "ALIAS",
    "LINE", "CONFIG", "CONFIG_DATA", "INITIAL"]
private let sequenceLexConditionOffsets: Array<Int64> = [0, 2, 3, 4, 12, 16, 19, 22, 22, 99]
private let sequenceLexActiveRules: Array<Int64> = [53, 54, 51, 49, 2, 3, 7, 11, 12, 13, 14, 15, 2, 3, 21, 22, 2, 3, 34,
    8, 9, 10, 0, 1, 3, 4, 5, 6, 16, 17, 18, 19, 20, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 35, 36, 37, 38, 39, 40,
    41, 42, 43, 44, 45, 46, 47, 48, 50, 52, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73,
    74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93]

protected class SequenceLexTraceEvent {
    SequenceLexTraceEvent(let rule: Int64, let wireStart: Int64, let wireEnd: Int64, let bodyStart: Int64,
        let bodyEnd: Int64, let text: String, let raw: String, let before: Array<Int64>, let after: Array<Int64>,
        let symbol: Int64) {}
}

protected class SequenceGrammarTrace {
    let lexical = ArrayList<SequenceLexTraceEvent>()
    let productions = ArrayList<Int64>()
    SequenceGrammarTrace() {}
}

internal class SequenceLexToken {
    SequenceLexToken(let symbol: Int64, let raw: String, let text: String, let span: MermaidSourceSpan,
        let bodyStart: Int64, let bodyEnd: Int64) {}
}

internal class SequenceNativeLexer {
    let context: MermaidSourceContext
    let input: SequenceWireText
    let lowered: String
    let patterns: Array<Regex>
    let states = ArrayList<Int64>()
    let trace: ?SequenceGrammarTrace
    var offset: Int64 = 0
    var done = false
    var error: ?MermaidDiagnostic = None
    SequenceNativeLexer(context: MermaidSourceContext, trace!: ?SequenceGrammarTrace = None) {
        this.context = context
        this.trace = trace
        input = sequenceMakeWire(context.body)
        lowered = input.wire.toAsciiLower()
        patterns = Array<Regex>(sequenceLexPatterns.size, {i => Regex(sequenceLexPatterns[i], [RegexFlag.Unicode])})
        states.add(8)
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
            case 0 => return 5
            case 1 => return 0
            case 2 => return 0
            case 3 => return 0
            case 4 => return 0
            case 5 => return 0
            case 6 => return 20
            case 7 =>
                push(6);
                return 75
            case 8 => return 76
            case 9 =>
                pop();
                push(4);
                return 77
            case 10 =>
                pop();
                pop();
                return 77
            case 11 => return 73
            case 12 =>
                push(4);
                return 73
            case 13 =>
                pop();
                return 73
            case 14 =>
                pop();
                return 10
            case 15 =>
                pop();
                return 10
            case 16 =>
                push(5);
                return 15
            case 17 =>
                push(3);
                return 51
            case 18 =>
                push(3);
                return 53
            case 19 => return 14
            case 20 =>
                push(3);
                return 54
            case 21 =>
                pop();
                pop();
                push(5);
                return 52
            case 22 =>
                pop();
                pop();
                return 5
            case 23 =>
                push(5);
                return 37
            case 24 =>
                push(5);
                return 38
            case 25 =>
                push(5);
                return 39
            case 26 =>
                push(5);
                return 40
            case 27 =>
                push(5);
                return 50
            case 28 =>
                push(5);
                return 42
            case 29 =>
                push(5);
                return 44
            case 30 =>
                push(5);
                return 49
            case 31 =>
                push(5);
                return 45
            case 32 =>
                push(5);
                return 48
            case 33 =>
                push(5);
                return 47
            case 34 =>
                pop();
                return 16
            case 35 => return 17
            case 36 => return 67
            case 37 => return 68
            case 38 => return 61
            case 39 => return 62
            case 40 => return 63
            case 41 => return 64
            case 42 => return 59
            case 43 => return 56
            case 44 =>
                push(3);
                return 22
            case 45 =>
                push(3);
                return 24
            case 46 => return 30
            case 47 => return 31
            case 48 =>
                push(2);
                return 32
            case 49 =>
                pop();
                return 33
            case 50 =>
                push(1);
                return 34
            case 51 =>
                pop();
                return 35
            case 52 =>
                push(0);
                return 0
            case 53 =>
                pop();
                return 0
            case 54 => return 36
            case 55 => return 6
            case 56 => return 19
            case 57 => return 21
            case 58 => return 66
            case 59 => return 5
            case 60 => return 73
            case 61 => return 80
            case 62 => return 97
            case 63 => return 98
            case 64 => return 99
            case 65 => return 78
            case 66 => return 79
            case 67 => return 100
            case 68 => return 101
            case 69 => return 102
            case 70 => return 103
            case 71 => return 85
            case 72 => return 86
            case 73 => return 87
            case 74 => return 88
            case 75 => return 93
            case 76 => return 94
            case 77 => return 95
            case 78 => return 96
            case 79 => return 81
            case 80 => return 82
            case 81 => return 83
            case 82 => return 84
            case 83 => return 89
            case 84 => return 90
            case 85 => return 91
            case 86 => return 92
            case 87 => return 104
            case 88 => return 104
            case 89 => return 70
            case 90 => return 71
            case 91 => return 72
            case 92 => return 5
            case 93 => return 10
            case _ => throw IllegalStateException("Unknown fixed Sequence lexer rule")
        }
    }
    func eof(): SequenceLexToken {
        let point = context.originalSpan(context.body.size, context.body.size)
        return SequenceLexToken(1, "", "", point, context.body.size, context.body.size)
    }
    func next(): SequenceLexToken {
        while (!done) {
            if (offset >= input.wire.size) {
                done = true
            }
            let state = states[states.size - 1];
            let oldSize = states.size
            var matched = false
            for (at in sequenceLexConditionOffsets[state]..sequenceLexConditionOffsets[state + 1]) {
                let rule = sequenceLexActiveRules[at]
                if (let Some(found) <- patterns[rule].find(lowered[offset..])) {
                    let position = found.matchPosition()
                    if (position.start != 0) {
                        throw IllegalStateException("Anchored Sequence lexical pattern moved")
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
                    if (rule == 11 || rule == 12 || rule == 13 || rule == 15 || rule == 60) {
                        text = sequenceTrimJs(text)
                        raw = sequenceTrimJs(raw)
                    }
                    let before = if (trace.isSome()) {
                        states.toArray()
                    } else {
                        Array<Int64>()
                    }
                    let symbol = action(rule)
                    if (let Some(record) <- trace) {
                        record
                            .lexical
                            .add(
                                SequenceLexTraceEvent(rule, first, offset, startBody, endBody, text, raw, before,
                                    states.toArray(), symbol))
                    }
                    if (symbol != 0) {
                        return SequenceLexToken(symbol, raw, text, context.originalSpan(startBody, endBody), startBody,
                            endBody)
                    }
                    if (offset == first && state == states[states.size - 1] && oldSize == states.size && !done) {
                        throw IllegalStateException("Empty Sequence lexer action made no progress")
                    }
                    break
                }
            }
            if (!matched) {
                if (done) {
                    if (state == 6) {
                        error = Some(
                            MermaidDiagnostic("sequence.actor.yaml",
                                "malformed sequence participant config: missing closing brace",
                                context.originalSpan(context.body.size, context.body.size),
                                MermaidDiagnosticSeverity.Error))
                    }
                    return eof()
                }
                let start = input.bodyStart(offset);
                let end = input.bodyEnd(sequenceNextScalar(input.wire, offset))
                error = Some(
                    MermaidDiagnostic("sequence.lexical", "Unrecognized Sequence declaration token",
                        context.originalSpan(start, max(start, end)), MermaidDiagnosticSeverity.Error))
                done = true
                return eof()
            }
        }
        return eof()
    }
}
