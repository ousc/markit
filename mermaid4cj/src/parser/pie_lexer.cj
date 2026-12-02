package mermaid4cj.parser

import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.{MermaidSourceContext, MermaidSourceSpan, MermaidDiagnostic, MermaidDiagnosticSeverity}

// Generated from actual pinned Pie Lexer.definition; no case folding.
private let pieLexPatterns: Array<String> = ["^(?:showData(?:(?=%%)|(?![^\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}])))",
    "^(?:pie(?:(?=%%)|(?![^\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}])))", "^(?::)",
    "^(?:(?:-?[0-9]+\\.[0-9]+(?!\\.))|(?:-?(0|[1-9][0-9]*)(?!\\.)))",
    "^(?:[\\t ]*accDescr(?:[\\t ]*:([^\\n\\r]*?(?=%%)|[^\\n\\r]*)|[\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}]*{([^}]*)}))",
    "^(?:[\\t ]*accTitle[\\t ]*:(?:[^\\n\\r]*?(?=%%)|[^\\n\\r]*))",
    "^(?:[\\t ]*title(?:[\\t ][^\\n\\r]*?(?=%%)|[\\t ][^\\n\\r]*|))",
    "^(?:\"([^\"\\\\]|\\\\[^\\n\\r\u{2028}\u{2029}])*\"|'([^'\\\\]|\\\\[^\\n\\r\u{2028}\u{2029}])*')", "^(?:\\r?\\n)",
    "^(?:[\\t ]+)",
    "^(?:---[\\t ]*\\r?\\n(?:(?:[^\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}]|[\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}])*?\\r?\\n)?---(?:\\r?\\n|(?![^\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}])))",
    "^(?:[\\t ]*%%{(?:[^\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}]|[\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}])*?}%%(?:\\r?\\n|(?![^\\x09-\\x0D\\x20\\xA0  - \u{2028}\u{2029}  　\u{feff}])))",
    "^(?:[\\t ]*%%[^\\n\\r]*)"]

internal class PieNativeToken {
    PieNativeToken(let kind: Int64, let text: String, let span: MermaidSourceSpan) {}
}

// Index values are the actual pinned Lexer.definition order, never a semantic
// property bag.13 is EOF; rules9..12 are the grammar's hidden/skipped tokens.
internal class PieNativeLexer {
    let context: MermaidSourceContext
    let input: PieWireText
    let patterns: Array<Regex>
    var offset: Int64 = 0
    var error: ?MermaidDiagnostic = None
    PieNativeLexer(context: MermaidSourceContext) {
        this.context = context
        input = pieMakeWire(context.body)
        patterns = Array<Regex>(pieLexPatterns.size, {i => Regex(pieLexPatterns[i], [RegexFlag.Unicode])})
    }
    func eof(): PieNativeToken {
        return PieNativeToken(13, "", context.originalSpan(context.body.size, context.body.size))
    }
    func next(): PieNativeToken {
        while (offset < input.wire.size && error.isNone()) {
            var matched = false
            for (rule in 0..patterns.size) {
                if (let Some(found) <- patterns[rule].find(input.wire[offset..])) {
                    let position = found.matchPosition()
                    if (position.start != 0 || position.end <= 0) {
                        throw IllegalStateException("Pinned Pie anchored lexer invariant")
                    }
                    let first = offset;
                    offset += position.end
                    matched = true
                    if (rule < 9) {
                        return PieNativeToken(rule, input.wire[first..offset],
                            context.originalSpan(input.bodyStart(first), input.bodyEnd(offset)))
                    }
                    break
                }
            }
            if (!matched) {
                let last = pieNextScalar(input.wire, offset)
                error = Some(
                    MermaidDiagnostic("pie.syntax", "Invalid pie statement: unexpected source character",
                        context.originalSpan(input.bodyStart(offset), input.bodyEnd(last)),
                        MermaidDiagnosticSeverity.Error))
                return eof()
            }
        }
        return eof()
    }
}
