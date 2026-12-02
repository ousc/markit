package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceContext, MermaidSourceSpan}

private let erLexPatterns: Array<String> = ["^(?:acctitle[\\x09-\\x0D\\x20\\xA0  -     　﻿]*:[\\x09-\\x0D\\x20\\xA0  -     　﻿]*)",
    "^(?:(?!\\n||)*[^\\n]*)", "^(?:accdescr[\\x09-\\x0D\\x20\\xA0  -     　﻿]*:[\\x09-\\x0D\\x20\\xA0  -     　﻿]*)",
    "^(?:(?!\\n||)*[^\\n]*)", "^(?:accdescr[\\x09-\\x0D\\x20\\xA0  -     　﻿]*\\{[\\x09-\\x0D\\x20\\xA0  -     　﻿]*)",
    "^(?:[\\}])", "^(?:[^\\}]*)", "^(?:[^\\n\\r  ]*direction[\\x09-\\x0D\\x20\\xA0  -     　﻿]+tb[^\\n]*)",
    "^(?:[^\\n\\r  ]*direction[\\x09-\\x0D\\x20\\xA0  -     　﻿]+bt[^\\n]*)",
    "^(?:[^\\n\\r  ]*direction[\\x09-\\x0D\\x20\\xA0  -     　﻿]+rl[^\\n]*)",
    "^(?:[^\\n\\r  ]*direction[\\x09-\\x0D\\x20\\xA0  -     　﻿]+lr[^\\n]*)", "^(?:[ \\t\\r]+)", "^(?:[\\n]+)",
    "^(?:\"[^\"%\\r\\n\\x0B\\x08\\\\]+\")", "^(?:\"[^\"]*\")",
    "^(?:erdiagram(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:\\{)", "^(?:#)",
    "^(?:#)", "^(?:,)", "^(?::::)", "^(?::)", "^(?:[\\x09-\\x0D\\x20\\xA0  -     　﻿]+)",
    "^(?:(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_]))((?:pk)|(?:fk)|(?:uk))(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:([^\\x09-\\x0D\\x20\\xA0  -     　﻿]*)[~][^\\n\\r  ]*[~]([^\\x09-\\x0D\\x20\\xA0  -     　﻿]*))",
    "^(?:([\\*A-Za-z_À-􏿿][A-Za-z0-9\\-\\_\\[\\]\\(\\)\\.,À-􏿿\\*]*))", "^(?:[`])", "^(?:[^`]+)", "^(?:[`])",
    "^(?:\"[^\"]*\")", "^(?:[\\n]+)", "^(?:\\})", "^(?:[^\\n\\r  ])", "^(?:\\[)", "^(?:\\])",
    "^(?:style(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:[\\n]+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0  -     　﻿]+)", "^(?::)", "^(?:,)", "^(?:#)",
    "^(?:classdef(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:class(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:subgraph(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:end(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_]))[\\x09-\\x0D\\x20\\xA0  -     　﻿]*)",
    "^(?:one or zero(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:one or more(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:one or many(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:1\\+)",
    "^(?:\\|o(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:zero or one(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:zero or more(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:zero or many(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:0\\+)",
    "^(?:\\}o(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:many\\(0\\))",
    "^(?:many\\(1\\))", "^(?:many(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:\\}\\|)", "^(?:one(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:only one(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:[0-9]+\\.[0-9]+)",
    "^(?:1(?=[\\x09-\\x0D\\x20\\xA0  -     　﻿]+[A-Za-z_\"']))", "^(?:1(?=[\\x09-\\x0D\\x20\\xA0  -     　﻿]+[0-9]))",
    "^(?:1(?=(--|\\.\\.|\\.-|-\\.)))", "^(?:1(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:[0-9]+)", "^(?:\\|\\|)", "^(?:o\\|)", "^(?:o\\{)", "^(?:\\|\\{)", "^(?:u(?=[\\.\\-\\|]))", "^(?:\\.\\.)",
    "^(?:--)", "^(?:to(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))",
    "^(?:optionally to(?:(?<![A-Za-z0-9_])(?=[A-Za-z0-9_])|(?<=[A-Za-z0-9_])(?![A-Za-z0-9_])))", "^(?:\\.-)",
    "^(?:-\\.)", "^(?:([^\\x00-\\x7F]|[A-Za-z0-9_]|-|\\*)+)", "^(?:;)", "^(?:([^\\x00-\\x7F]|[A-Za-z0-9_]|-|\\*|\\.)+)",
    "^(?:[^\\n\\r  ])", "^(?:\\z)"]
private let erLexConditionOffsets: Array<Int64> = [0, 7, 9, 10, 11, 13, 22, 83]
private let erLexActiveRules: Array<Int64> = [36, 37, 38, 39, 40, 78, 79, 5, 6, 3, 1, 27, 28, 22, 23, 24, 25, 26, 29, 30,
    31, 32, 0, 2, 4, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 33, 34, 35, 41, 42, 43, 44, 45, 46, 47, 48,
    49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77,
    80, 81, 82]

protected class ErLexTraceEvent {
    ErLexTraceEvent(let rule: Int64, let wireStart: Int64, let wireEnd: Int64, let bodyStart: Int64, let bodyEnd: Int64,
        let text: String, let raw: String, let before: Array<Int64>, let after: Array<Int64>, let symbol: Int64) {}
}

protected class ErGrammarTrace {
    let lexical = ArrayList<ErLexTraceEvent>()
    let productions = ArrayList<Int64>()
    ErGrammarTrace() {}
}

internal class ErLexToken {
    ErLexToken(let symbol: Int64, let raw: String, let text: String, let span: MermaidSourceSpan, let bodyStart: Int64,
        let bodyEnd: Int64) {}
}

internal class ErNativeLexer {
    let context: MermaidSourceContext
    let input: ErWireText
    let lowered: String
    let patterns: Array<Regex>
    let states = ArrayList<Int64>()
    let trace: ?ErGrammarTrace
    var offset: Int64 = 0
    var done = false
    var error: ?MermaidDiagnostic = None
    ErNativeLexer(context: MermaidSourceContext, trace!: ?ErGrammarTrace = None) {
        this.context = context
        this.trace = trace
        input = erMakeWire(context.body)
        lowered = input.wire.toAsciiLower()
        patterns = Array<Regex>(erLexPatterns.size, {i => Regex(erLexPatterns[i], [RegexFlag.Unicode])})
        states.add(6)
    }
    func push(state: Int64): Unit {
        states.add(state)
    }
    func pop(): Unit {
        if (states.size > 1) {
            states.remove(at: states.size - 1)
        }
    }
    func action(rule: Int64, text: String): Int64 {
        match (rule) {
            case 0 =>
                push(3);
                return 23
            case 1 =>
                pop();
                return 24
            case 2 =>
                push(2);
                return 25
            case 3 =>
                pop();
                return 26
            case 4 =>
                push(1);
                return 0
            case 5 =>
                pop();
                return 0
            case 6 => return 27
            case 7 => return 37
            case 8 => return 38
            case 9 => return 39
            case 10 => return 40
            case 11 => return 0
            case 12 => return 9
            case 13 => return 53
            case 14 => return 76
            case 15 => return 4
            case 16 =>
                push(5);
                return 16
            case 17 => return 52
            case 18 => return 52
            case 19 => return 45
            case 20 => return 14
            case 21 => return 12
            case 22 => return 0
            case 23 => return 65
            case 24 => return 61
            case 25 => return 61
            case 26 =>
                push(4);
                return 0
            case 27 => return 61
            case 28 =>
                pop();
                return 0
            case 29 => return 66
            case 30 => return 0
            case 31 =>
                pop();
                return 18
            case 32 => return match (text) {
                case "?" => 62;
                case "," => 64;
                case _ => -1
            }
            case 33 => return 19
            case 34 => return 20
            case 35 =>
                push(0);
                return 47
            case 36 =>
                pop();
                return 9
            case 37 => return 0
            case 38 => return 12
            case 39 => return 45
            case 40 => return 52
            case 41 =>
                push(0);
                return 41
            case 42 => return 46
            case 43 => return 34
            case 44 => return 33
            case 45 => return 69
            case 46 => return 71
            case 47 => return 71
            case 48 => return 71
            case 49 => return 69
            case 50 => return 69
            case 51 => return 70
            case 52 => return 70
            case 53 => return 70
            case 54 => return 70
            case 55 => return 70
            case 56 => return 71
            case 57 => return 70
            case 58 => return 71
            case 59 => return 72
            case 60 => return 72
            case 61 => return 54
            case 62 => return 72
            case 63 => return 72
            case 64 => return 72
            case 65 => return 55
            case 66 => return 51
            case 67 => return 72
            case 68 => return 69
            case 69 => return 70
            case 70 => return 71
            case 71 => return 73
            case 72 => return 74
            case 73 => return 75
            case 74 => return 75
            case 75 => return 74
            case 76 => return 74
            case 77 => return 74
            case 78 => return 44
            case 79 => return 50
            case 80 => return 43
            case 81 => return match (text) {
                case "?" => 62;
                case "," => 64;
                case _ => -1
            }
            case 82 => return 6
            case _ => return -1
        }
    }
    func eof(): ErLexToken {
        let point = context.originalSpan(context.body.size, context.body.size)
        return ErLexToken(1, "", "", point, context.body.size, context.body.size)
    }
    func next(): ErLexToken {
        while (!done) {
            if (offset >= input.wire.size) {
                done = true
            }
            let state = states[states.size - 1];
            let oldSize = states.size
            var matched = false
            for (at in erLexConditionOffsets[state]..erLexConditionOffsets[state + 1]) {
                let rule = erLexActiveRules[at]
                if (let Some(found) <- patterns[rule].find(lowered[offset..])) {
                    let position = found.matchPosition()
                    if (position.start != 0) {
                        throw IllegalStateException("Anchored Er lexical pattern moved")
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
                    let symbol = action(rule, text)
                    if (let Some(record) <- trace) {
                        record
                            .lexical
                            .add(
                                ErLexTraceEvent(rule, first, offset, startBody, endBody, text, raw, before,
                                    states.toArray(), symbol))
                    }
                    if (symbol != 0) {
                        return ErLexToken(symbol, raw, text, context.originalSpan(startBody, endBody), startBody,
                            endBody)
                    }
                    if (offset == first && state == states[states.size - 1] && oldSize == states.size && !done) {
                        throw IllegalStateException("Empty Er lexer action made no progress")
                    }
                    break
                }
            }
            if (!matched) {
                if (done) {
                    return eof()
                }
                let start = input.bodyStart(offset);
                let end = input.bodyEnd(erNextScalar(input.wire, offset))
                error = Some(
                    MermaidDiagnostic("er.lexical", "Unrecognized Er declaration token",
                        context.originalSpan(start, max(start, end)), MermaidDiagnosticSeverity.Error))
                done = true
                return eof()
            }
        }
        return eof()
    }
}
