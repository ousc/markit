package mermaid4cj.parser

import std.collection.ArrayList
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceContext, MermaidSourceSpan}

internal class SequenceSyntaxResult {
    SequenceSyntaxResult(let commands: ArrayList<SequenceGrammarCommand>, let diagnostics: Array<MermaidDiagnostic>,
        let accepted: Bool) {}
}

// Pinned LALR machine; only these transient typed cells exist during this parse.
// Syntax tables are immutable, the lexer/stack/commands are request-local.
internal func sequenceParseGrammar(context: MermaidSourceContext, trace!: ?SequenceGrammarTrace = None): SequenceSyntaxResult {
    let lexer = SequenceNativeLexer(context, trace: trace)
    let states = ArrayList<Int64>();
    states.add(0)
    let values = ArrayList<SequenceGrammarCell>()
    var lookahead: ?SequenceLexToken = None
    var latest = ArrayList<SequenceGrammarCommand>()
    while (true) {
        let state = states[states.size - 1]
        let defaultRule = sequenceDefaultReduction(state)
        var opcode: Int64 = 2;
        var operand = defaultRule
        if (defaultRule < 0) {
            if (lookahead.isNone()) {
                lookahead = Some(lexer.next())
            }
            let token = lookahead.getOrThrow()
            let action = sequenceTableAction(state, token.symbol)
            opcode = action.opcode
            operand = action.operand
        }
        if (opcode == 1) {
            let token = lookahead.getOrThrow()
            states.add(operand)
            values.add(
                SequenceGrammarCell(SequenceGrammarValue.Lexeme(token.raw, token.text), token.span,
                    bodyStart: token.bodyStart, bodyEnd: token.bodyEnd))
            lookahead = None
        } else if (opcode == 2) {
            let length = sequenceProductionLength(operand)
            let first = values.size - length
            if (first < 0) {
                throw IllegalStateException("Pinned Sequence reduction stack underflow")
            }
            let cells = Array<SequenceGrammarCell>(length, {i => values[first + i]})
            let point = if (let Some(token) <- lookahead) {
                token.span.startByte
            } else if (!values.isEmpty()) {
                values[values.size - 1].span.endByte
            } else {
                context.originalSpan(0, 0).startByte
            }
            let span = if (length > 0) {
                MermaidSourceSpan(cells[0].span.startByte, cells[length - 1].span.endByte)
            } else {
                MermaidSourceSpan(point, point)
            }
            let value = sequenceReduce(operand, cells)
            if (let Some(record) <- trace) {
                record.productions.add(operand)
            }
            if (operand == 4 || operand == 5 || operand == 3) {
                latest = sequenceValueCommands(value)
            }
            let startBody = if (length > 0) {
                cells[0].bodyStart
            } else {
                context.body.size
            }
            let endBody = if (length > 0) {
                cells[length - 1].bodyEnd
            } else {
                startBody
            }
            for (_ in 0..length) {
                states.remove(at: states.size - 1);
                values.remove(at: values.size - 1)
            }
            let next = sequenceTableAction(states[states.size - 1], sequenceProductionSymbol(operand))
            if (next.opcode != 0) {
                throw IllegalStateException("Pinned Sequence LALR goto absent")
            }
            states.add(next.operand);
            values.add(SequenceGrammarCell(value, span, bodyStart: startBody, bodyEnd: endBody))
        } else if (opcode == 3) {
            if (let Some(error) <- lexer.error) {
                return SequenceSyntaxResult(latest, [error], false)
            }
            return SequenceSyntaxResult(latest, [], true)
        } else {
            let token = lookahead.getOrThrow()
            if (let Some(error) <- lexer.error) {
                return SequenceSyntaxResult(latest, [error], false)
            }
            let code = if (token.symbol == 1) {
                "sequence.unclosed"
            } else {
                "sequence.syntax"
            }
            let numberExpected = sequenceTableAction(state, 20).opcode >= 0
            let message = if (numberExpected && token.symbol != 1) {
                "invalid sequence autonumber value: " + token.raw
            } else if (token.symbol == 1) {
                "Incomplete Sequence declaration or unclosed control frame"
            } else {
                "Unexpected Sequence token: " + token.raw
            }
            return SequenceSyntaxResult(latest,
                [MermaidDiagnostic(code, message, token.span, MermaidDiagnosticSeverity.Error)], false)
        }
    }
    throw IllegalStateException("Unreachable Sequence LALR exit")
}
