package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceContext, MermaidSourceSpan}

private let ganttLexPatterns: Array<String> = ["^(?:%%\\{)",
    "^(?:acctitle[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:(?!\\n||)*[^\\n]*)",
    "^(?:accdescr[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:(?!\\n||)*[^\\n]*)",
    "^(?:accdescr[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\{[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:[\\}])", "^(?:[^\\}]*)", "^(?:%%(?!\\{)*[^\\n]*)", "^(?:(?![\u{10000}-\u{10ffff}])[^\\}]%%*[^\\n]*)",
    "^(?:%%*[^\\n]*[\\n]*)", "^(?:[\\n]+)",
    "^(?:[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:%[^\\n]*)",
    "^(?:href[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+[\"])",
    "^(?:[\"])", "^(?:[^\"]*)",
    "^(?:call[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:\\([\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\))",
    "^(?:\\()", "^(?:[^(]*)", "^(?:\\))", "^(?:[^)]*)",
    "^(?:click[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\n])",
    "^(?:[^\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}\\n]*)",
    "^(?:gantt\\b)",
    "^(?:dateformat[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^#\\n;]+)",
    "^(?:inclusiveenddates\\b)", "^(?:topaxis\\b)",
    "^(?:axisformat[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^#\\n;]+)",
    "^(?:tickinterval[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^#\\n;]+)",
    "^(?:includes[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^#\\n;]+)",
    "^(?:excludes[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^#\\n;]+)",
    "^(?:todaymarker[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^\\n;]+)",
    "^(?:weekday[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+monday\\b)",
    "^(?:weekday[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+tuesday\\b)",
    "^(?:weekday[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+wednesday\\b)",
    "^(?:weekday[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+thursday\\b)",
    "^(?:weekday[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+friday\\b)",
    "^(?:weekday[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+saturday\\b)",
    "^(?:weekday[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+sunday\\b)",
    "^(?:weekend[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+friday\\b)",
    "^(?:weekend[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+saturday\\b)",
    "^(?:[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]\\b)",
    "^(?:title[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^\\n]+)",
    "^(?:accdescription[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^#\\n;]+)",
    "^(?:section[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}][^\\n]+)",
    "^(?:[^:\\n]+)", "^(?::[^#\\n;]+)", "^(?::)", "^(?:\\z)", "^(?:.)"]
private let ganttLexConditionOffsets: Array<Int64> = [0, 2, 3, 4, 6, 9, 11, 13, 53]
private let ganttLexActiveRules: Array<Int64> = [6, 7, 4, 2, 21, 22, 18, 19, 20, 15, 16, 24, 25, 0, 1, 3, 5, 8, 9, 10,
    11, 12, 13, 14, 17, 23, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48,
    49, 50, 51, 52]

protected class GanttLexTraceEvent {
    GanttLexTraceEvent(let rule: Int64, let wireStart: Int64, let wireEnd: Int64, let bodyStart: Int64,
        let bodyEnd: Int64, let text: String, let raw: String, let before: Array<Int64>, let after: Array<Int64>,
        let symbol: Int64) {}
}

protected class GanttGrammarTrace {
    let lexical = ArrayList<GanttLexTraceEvent>()
    let productions = ArrayList<Int64>()
    GanttGrammarTrace() {}
}

internal class GanttLexToken {
    GanttLexToken(let symbol: Int64, let raw: String, let text: String, let span: MermaidSourceSpan,
        let bodyStart: Int64, let bodyEnd: Int64) {}
}

internal class GanttNativeLexer {
    let context: MermaidSourceContext
    let input: GanttWireText
    let lowered: String
    let patterns: Array<Regex>
    let states = ArrayList<Int64>()
    let trace: ?GanttGrammarTrace
    var offset: Int64 = 0
    var done = false
    var error: ?MermaidDiagnostic = None
    GanttNativeLexer(context: MermaidSourceContext, trace!: ?GanttGrammarTrace = None) {
        this.context = context
        this.trace = trace
        input = ganttMakeWire(context.body)
        lowered = input.wire.toAsciiLower()
        patterns = Array<Regex>(ganttLexPatterns.size, {i => Regex(ganttLexPatterns[i], [RegexFlag.Unicode])})
        states.add(7)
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
            case 0 =>
                return -1;
                return -1
            case 1 =>
                push(2);
                return 31
            case 2 =>
                pop();
                return 32
            case 3 =>
                push(1);
                return 33
            case 4 =>
                pop();
                return 34
            case 5 =>
                push(0);
                return 0
            case 6 =>
                pop();
                return 0
            case 7 => return 35
            case 8 => return 0
            case 9 => return 0
            case 10 => return 0
            case 11 => return 10
            case 12 => return 0
            case 13 => return 0
            case 14 =>
                push(5);
                return 0
            case 15 =>
                pop();
                return 0
            case 16 => return 43
            case 17 =>
                push(4);
                return 0
            case 18 =>
                pop();
                return 0
            case 19 =>
                pop();
                push(3);
                return 0
            case 20 => return 41
            case 21 =>
                pop();
                return 0
            case 22 => return 42
            case 23 =>
                push(6);
                return 0
            case 24 =>
                pop();
                return 0
            case 25 => return 40
            case 26 => return 4
            case 27 => return 22
            case 28 => return 23
            case 29 => return 24
            case 30 => return 25
            case 31 => return 26
            case 32 => return 28
            case 33 => return 27
            case 34 => return 29
            case 35 => return 12
            case 36 => return 13
            case 37 => return 14
            case 38 => return 15
            case 39 => return 16
            case 40 => return 17
            case 41 => return 18
            case 42 => return 20
            case 43 => return 21
            case 44 => return -1
            case 45 => return 30
            case 46 => return -1
            case 47 => return 36
            case 48 => return 38
            case 49 => return 39
            case 50 => return -1
            case 51 => return 6
            case 52 => return -1
            case _ => return -1
        }
    }
    func eof(): GanttLexToken {
        let point = context.originalSpan(context.body.size, context.body.size)
        return GanttLexToken(1, "", "", point, context.body.size, context.body.size)
    }
    func next(): GanttLexToken {
        while (!done) {
            if (offset >= input.wire.size) {
                done = true
            }
            let state = states[states.size - 1];
            let oldSize = states.size
            var matched = false
            for (at in ganttLexConditionOffsets[state]..ganttLexConditionOffsets[state + 1]) {
                let rule = ganttLexActiveRules[at]
                if (let Some(found) <- patterns[rule].find(lowered[offset..])) {
                    let position = found.matchPosition()
                    if (position.start != 0) {
                        throw IllegalStateException("Anchored Gantt lexical pattern moved")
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
                    let symbol = action(rule)
                    if (let Some(record) <- trace) {
                        record
                            .lexical
                            .add(
                                GanttLexTraceEvent(rule, first, offset, startBody, endBody, text, raw, before,
                                    states.toArray(), symbol))
                    }
                    if (symbol != 0) {
                        return GanttLexToken(symbol, raw, text, context.originalSpan(startBody, endBody), startBody,
                            endBody)
                    }
                    if (offset == first && state == states[states.size - 1] && oldSize == states.size && !done) {
                        throw IllegalStateException("Empty Gantt lexer action made no progress")
                    }
                    break
                }
            }
            if (!matched) {
                if (done) {
                    return eof()
                }
                let start = input.bodyStart(offset);
                let end = input.bodyEnd(ganttNextScalar(input.wire, offset))
                error = Some(
                    MermaidDiagnostic("gantt.lexical", "Unrecognized Gantt declaration token",
                        context.originalSpan(start, max(start, end)), MermaidDiagnosticSeverity.Error))
                done = true
                return eof()
            }
        }
        return eof()
    }
}
