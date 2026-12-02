package mermaid4cj.parser

import std.collection.ArrayList
import mermaid4cj.core.{MermaidSourceContext, MermaidSourceSpan, ErAttribute, ErCardinality, ErDirection}

internal enum ErDocumentMember {
    Name(String) | LocalDirection(ErDirection)
}

internal class ErGrammarRelSpec {
    ErGrammarRelSpec(let cardA: ErCardinality, let cardB: ErCardinality, let identifying: Bool) {}
}

internal class ErGrammarGroupHeader {
    ErGrammarGroupHeader(let id: String, let title: String, let idSpan: MermaidSourceSpan,
        let titleSpan: MermaidSourceSpan, let declarationIndex: Int64) {}
}
// Closed typed transient reduction values. No syntax tree survives parsing.
internal class ErGrammarCell {
    let text: String
    let span: MermaidSourceSpan
    let syntaxSpan: MermaidSourceSpan
    let strings: ?ArrayList<String>
    let attributes: ?ArrayList<ErAttribute>
    let attribute: ?ErAttribute
    let document: ?ArrayList<ErDocumentMember>
    let direction: ?ErDirection
    let cardinality: ?ErCardinality
    let identifying: ?Bool
    let spec: ?ErGrammarRelSpec
    let group: ?ErGrammarGroupHeader
    ErGrammarCell(text: String, span: MermaidSourceSpan, strings!: ?ArrayList<String> = None,
        attributes!: ?ArrayList<ErAttribute> = None, attribute!: ?ErAttribute = None,
        document!: ?ArrayList<ErDocumentMember> = None, direction!: ?ErDirection = None,
        cardinality!: ?ErCardinality = None, identifying!: ?Bool = None, spec!: ?ErGrammarRelSpec = None,
        group!: ?ErGrammarGroupHeader = None, syntaxSpan!: ?MermaidSourceSpan = None) {
        this.text = text
        this.span = span
        this.syntaxSpan = syntaxSpan ?? span
        this.strings = strings
        this.attributes = attributes
        this.attribute = attribute
        this.document = document
        this.direction = direction
        this.cardinality = cardinality
        this.identifying = identifying
        this.spec = spec
        this.group = group
    }
}

internal func erParseGrammar(context: MermaidSourceContext, builder: ErDbBuilder): Bool {
    let lexer = ErNativeLexer(context);
    let states = ArrayList<Int64>();
    states.add(0)
    let values = ArrayList<ErGrammarCell>();
    var lookahead: ?ErLexToken = None
    while (true) {
        let state = states[states.size - 1];
        let defaultRule = erDefaultReduction(state)
        var opcode: Int64 = 2;
        var operand = defaultRule
        if (defaultRule < 0) {
            if (lookahead.isNone()) {
                lookahead = Some(lexer.next())
                // JS lexer throws before the parser can reduce against a synthetic EOF.
                if (let Some(error) <- lexer.error) {
                    builder.diagnostic(error.code, error.message, error.span, true);
                    return false
                }
            }
            let action = erTableAction(state, lookahead.getOrThrow().symbol);
            opcode = action.opcode
            operand = action.operand
        }
        if (opcode == 1) {
            let token = lookahead.getOrThrow();
            states.add(operand);
            values.add(ErGrammarCell(token.text, token.span));
            lookahead = None
        } else if (opcode == 2) {
            let length = erProductionLength(operand);
            let first = values.size - length
            let cells = Array<ErGrammarCell>(length, {i => values[first + i]})
            let point = if (let Some(token) <- lookahead) {
                token.span.startByte
            } else if (!values.isEmpty()) {
                values[values.size - 1].syntaxSpan.endByte
            } else {
                context.originalSpan(0, 0).startByte
            }
            let span = if (length > 0) {
                MermaidSourceSpan(cells[0].syntaxSpan.startByte, cells[length - 1].syntaxSpan.endByte)
            } else {
                MermaidSourceSpan(point, point)
            }
            let reduced = builder.reduce(operand, cells, span)
            if (builder.failed) {
                return false
            }
            for (_ in 0..length) {
                states.remove(at: states.size - 1);
                values.remove(at: values.size - 1)
            }
            let next = erTableAction(states[states.size - 1], erProductionSymbol(operand))
            if (next.opcode != 0) {
                throw IllegalStateException("Pinned ER goto absent")
            }
            states.add(next.operand);
            values.add(reduced)
        } else if (opcode == 3) {
            if (let Some(error) <- lexer.error) {
                builder.diagnostic(error.code, error.message, error.span, true);
                return false
            };
            return true
        } else {
            let token = lookahead.getOrThrow()
            if (let Some(error) <- lexer.error) {
                builder.diagnostic(error.code, error.message, error.span, true)
            } else {
                let message = if (erTableAction(state, 61).opcode >= 0) {
                    "malformed erDiagram attribute: unexpected token: " + token.raw
                } else {
                    "Unexpected ER token: " + token.raw
                }
                builder.diagnostic("er.syntax", message, token.span, true)
            }
            return false
        }
    }
    throw IllegalStateException("Unreachable ER parser exit")
}
