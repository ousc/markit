package mermaid4cj.parser

import std.convert.*
import std.collection.{ArrayList, HashMap}
import mermaid4cj.core.{PieSlice, PieDiagram, PieParseResult, MermaidSourceContext, MermaidParseOptions,
    MermaidSourceSpan, MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidMetadata}

public class PieParser {
    public PieParser() {}
    public func parse(source: String, options!: MermaidParseOptions = MermaidParseOptions()): PieParseResult {
        return parseBody(MermaidSourcePreprocessor().prepare(source, options: options))
    }
    public func parseBody(context: MermaidSourceContext): PieParseResult {
        if (context.hasErrors()) {
            return PieParseResult(PieDiagram(context.body, title: context.metadata.title), context: Some(context),
                bodyParsed: false)
        }
        return PieGrammarReader(context).read()
    }
}

// Flat fixed Pie Langium grammar. Local token/slice values are discarded after
// the single public model is materialized; no second stored AST is introduced.
private class PieGrammarReader {
    let context: MermaidSourceContext
    let lexer: PieNativeLexer
    var current: PieNativeToken
    var error: ?MermaidDiagnostic = None
    PieGrammarReader(context: MermaidSourceContext) {
        this.context = context
        let reader = PieNativeLexer(context)
        lexer = reader
        current = reader.next()
    }
    func advance(): Unit {
        current = lexer.next()
    }
    func fail(code: String, message: String): Unit {
        if (error.isSome()) {
            return
        }
        let position = if (let Some(value) <- lexer.error) {
            value.span
        } else {
            current.span
        }
        error = Some(MermaidDiagnostic(code, message, position, MermaidDiagnosticSeverity.Error))
    }
    func endOfLine(): Unit {
        if (current.kind == 13) {
            return
        }
        if (current.kind != 8) {
            fail("pie.syntax", "Expected a line break or end of input after pie statement");
            return
        }
        while (current.kind == 8) {
            advance()
        }
    }
    func failed(): PieParseResult {
        let diagnostic = if (let Some(value) <- error) {
            value
        } else {
            lexer.error.getOrThrow()
        }
        return PieParseResult(PieDiagram(context.body, title: context.metadata.title),
            context: Some(context.withEdgeCount(0)), bodyDiagnostics: [diagnostic])
    }
    func read(): PieParseResult {
        while (current.kind == 8 && lexer.error.isNone()) {
            advance()
        }
        if (current.kind != 1) {
            fail("pie.header", "Expected pie header");
            return failed()
        }
        advance()
        let showData = current.kind == 0
        if (showData) {
            advance()
        }
        let parsedSlices = ArrayList<PieSlice>()
        var title: ?String = None
        var accTitle: ?String = None
        var accDescription: ?String = None
        var titleSpan: ?MermaidSourceSpan = None
        var accTitleSpan: ?MermaidSourceSpan = None
        var accDescriptionSpan: ?MermaidSourceSpan = None
        while (current.kind != 13 && error.isNone() && lexer.error.isNone()) {
            match (current.kind) {
                case 8 => advance()
                case 4 | 5 | 6 =>
                    let token = current;
                    let value = pieMetadataValue(token)
                    match (token.kind) {
                        case 4 =>
                            accDescription = Some(value)
                            accDescriptionSpan = Some(token.span)
                        case 5 =>
                            accTitle = Some(value)
                            accTitleSpan = Some(token.span)
                        case _ =>
                            title = Some(value)
                            titleSpan = Some(token.span)
                    }
                    advance();
                    endOfLine()
                case 7 =>
                    let label = current;
                    advance()
                    if (current.kind != 2) {
                        fail("pie.syntax", "Expected colon after quoted pie label");
                        break
                    }
                    advance()
                    if (current.kind != 3) {
                        fail("pie.number.syntax", "invalid pie slice value: expected fixed NUMBER_PIE syntax");
                        break
                    }
                    let number = current;
                    let value = Float64.parse(number.text + "e0")
                    parsedSlices.add(
                        PieSlice(pieStringValue(label.text), value,
                            span: Some(MermaidSourceSpan(label.span.startByte, number.span.endByte)),
                            labelSpan: Some(label.span), valueSpan: Some(number.span)))
                    advance();
                    endOfLine()
                case _ => fail("pie.syntax", "Invalid pie statement: expected quoted label, metadata or line break")
            }
        }
        if (error.isSome() || lexer.error.isSome()) {
            return failed()
        }
        // populateCommonDb checks the FINAL AST values for truthiness. An earlier
        // non-empty value followed by an empty value never calls the setter.
        let bodyMetadata = MermaidMetadata(title: pieTruthyText(title), accTitle: pieTruthyText(accTitle),
            accDescription: pieTruthyText(accDescription), titleSpan: if (pieTruthyText(title).isSome()) {
                titleSpan
            } else {
                None<MermaidSourceSpan>
            }, accTitleSpan: if (pieTruthyText(accTitle).isSome()) {
                accTitleSpan
            } else {
                None<MermaidSourceSpan>
            }, accDescriptionSpan: if (pieTruthyText(accDescription).isSome()) {
                accDescriptionSpan
            } else {
                None<MermaidSourceSpan>
            })
        let rebound = context.withMetadata(bodyMetadata).withEdgeCount(0)
        let slices = ArrayList<PieSlice>();
        let seen = HashMap<String, Bool>()
        let messages = ArrayList<MermaidDiagnostic>()
        for (slice in parsedSlices) {
            let position = slice.valueSpan.getOrThrow()
            // Exact DB order: validate before checking for a duplicate label.
            if (slice.value < 0.0) {
                messages.add(
                    MermaidDiagnostic("pie.value.negative", "Pie slice value must be non-negative", position,
                        MermaidDiagnosticSeverity.Error));
                break
            }
            if (!seen.contains(slice.label)) {
                seen[slice.label] = true
                slices.add(slice)
                if (slice.value.isInf() || slice.value.isNaN()) {
                    messages.add(
                        MermaidDiagnostic("pie.value.non-finite", "Pie value has no finite static arc representation",
                            position, MermaidDiagnosticSeverity.Warning))
                }
            }
        }
        return PieParseResult(PieDiagram(context.body, title: rebound.metadata.title, showData: showData, slices: slices),
            context: Some(rebound), bodyDiagnostics: messages.toArray())
    }
}

private func pieTruthyText(value: ?String): ?String {
    if (let Some(text) <- value) {
        if (!text.isEmpty()) {
            return value
        }
    }
    return None<String>
}

// Langium4.4 DefaultValueConverter STRING behavior. No JSON/unicode-escape
// interpretation: unrecognized escapes simply keep the following character.
private func pieStringValue(token: String): String {
    let input = token.toRuneArray();
    let out = ArrayList<Rune>();
    var i: Int64 = 1
    while (i < input.size - 1) {
        var value = input[i]
        if (value == r'\\') {
            i++;
            value = input[i]
            value = match (value) {
                case r'b' => r'\u{8}';
                case r'f' => r'\u{c}';
                case r'n' => r'\n'
                case r'r' => r'\r';
                case r't' => r'\t';
                case r'v' => r'\u{b}';
                case r'0' => r'\u{0}';
                case _ => value
            }
        }
        out.add(value);
        i++
    }
    return String(out.toArray())
}

private func pieLineTerminator(value: Rune): Bool {
    let point = UInt32(value);
    return point == 10 || point == 13 || point == 0x2028 || point == 0x2029
}

private func pieCollapseHorizontal(text: String): String {
    let input = text.toRuneArray();
    let out = ArrayList<Rune>();
    var i: Int64 = 0
    while (i < input.size) {
        if (input[i] == r' ' || input[i] == r'\t') {
            let first = i
            while (i < input.size && (input[i] == r' ' || input[i] == r'\t')) {
                i++
            }
            out.add(if (i - first >= 2) {
                r' '
            } else {
                input[first]
            })
        } else {
            out.add(input[i]);
            i++
        }
    }
    return String(out.toArray())
}

private func pieMultilineDescription(text: String): String {
    let input = text.toRuneArray();
    let leading = ArrayList<Rune>();
    var i: Int64 = 0
    // Exact /^\s*/gm, including JS's four line-terminator anchor positions.
    while (i < input.size) {
        if (i == 0 || pieLineTerminator(input[i - 1])) {
            while (i < input.size && pieJsSpace(input[i])) {
                i++
            }
        }
        if (i < input.size) {
            leading.add(input[i]);
            i++
        }
    }
    let middle = leading.toArray();
    let trailing = ArrayList<Rune>();
    i = 0
    // Exact /\s+$/gm: greedily remove through the last available end anchor,
    // retaining the final line separator that precedes non-whitespace content.
    while (i < middle.size) {
        if (pieJsSpace(middle[i])) {
            let first = i
            while (i < middle.size && pieJsSpace(middle[i])) {
                i++
            }
            var last = if (i == middle.size) {
                i
            } else {
                first
            }
            for (j in first..i) {
                if (pieLineTerminator(middle[j])) {
                    last = j
                }
            }
            if (i == middle.size) {
                last = i
            }
            for (j in last..i) {
                trailing.add(middle[j])
            }
        } else {
            trailing.add(middle[i]);
            i++
        }
    }
    let compact = pieCollapseHorizontal(String(trailing.toArray())).toRuneArray()
    let out = ArrayList<Rune>();
    i = 0
    while (i < compact.size) {
        if (compact[i] == r'\n' || compact[i] == r'\r') {
            let first = i
            while (i < compact.size && (compact[i] == r'\n' || compact[i] == r'\r')) {
                i++
            }
            out.add(if (i - first >= 2) {
                r'\n'
            } else {
                compact[first]
            })
        } else {
            out.add(compact[i]);
            i++
        }
    }
    return String(out.toArray())
}

private func pieMetadataValue(token: PieNativeToken): String {
    if (token.kind == 6) {
        let at = token.text.indexOf("title").getOrThrow() + 5
        return pieCollapseHorizontal(pieTrimJs(token.text[at..]))
    }
    if (token.kind == 5) {
        let at = token.text.indexOf(":").getOrThrow() + 1
        return pieCollapseHorizontal(pieTrimJs(token.text[at..]))
    }
    let at = token.text.indexOf("accDescr").getOrThrow() + 8
    let content = token.text[at..]
    let trimmed = pieTrimJs(content)
    if (trimmed.startsWith(":")) {
        return pieCollapseHorizontal(pieTrimJs(trimmed[1..]))
    }
    let open = token.text.indexOf("{").getOrThrow();
    let close = token.text.size - 1
    return pieMultilineDescription(token.text[(open + 1)..close])
}
