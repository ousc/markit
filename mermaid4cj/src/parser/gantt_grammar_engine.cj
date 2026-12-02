package mermaid4cj.parser

import std.collection.ArrayList
import mermaid4cj.core.{MermaidSourceContext, MermaidSourceSpan}

internal class GanttGrammarCell {
    GanttGrammarCell(let text: String, let span: MermaidSourceSpan) {}
}

// Values are transient syntax-stack cells. Reductions update the sole typed task model.
internal func ganttParseGrammar(context: MermaidSourceContext, builder: GanttDbBuilder): Bool {
    let lexer = GanttNativeLexer(context);
    let states = ArrayList<Int64>();
    states.add(0)
    let values = ArrayList<GanttGrammarCell>();
    var lookahead: ?GanttLexToken = None
    while (true) {
        let state = states[states.size - 1];
        let defaultRule = ganttDefaultReduction(state)
        var opcode: Int64 = 2;
        var operand = defaultRule
        if (defaultRule < 0) {
            if (lookahead.isNone()) {
                lookahead = Some(lexer.next())
            };
            let action = ganttTableAction(state, lookahead.getOrThrow().symbol);
            opcode = action.opcode
            operand = action.operand
        }
        if (opcode == 1) {
            let token = lookahead.getOrThrow();
            states.add(operand);
            values.add(GanttGrammarCell(token.text, token.span));
            lookahead = None
        } else if (opcode == 2) {
            let length = ganttProductionLength(operand);
            let first = values.size - length
            let cells = Array<GanttGrammarCell>(length, {i => values[first + i]})
            let point = if (let Some(token) <- lookahead) {
                token.span.startByte
            } else if (values.size > 0) {
                values[values.size - 1].span.endByte
            } else {
                context.originalSpan(0, 0).startByte
            }
            let span = if (length > 0) {
                MermaidSourceSpan(cells[0].span.startByte, cells[length - 1].span.endByte)
            } else {
                MermaidSourceSpan(point, point)
            }
            builder.reduce(operand, cells, span)
            let text = if (length > 0) {
                cells[0].text
            } else {
                ""
            }
            for (_ in 0..length) {
                states.remove(at: states.size - 1);
                values.remove(at: values.size - 1)
            }
            let next = ganttTableAction(states[states.size - 1], ganttProductionSymbol(operand))
            if (next.opcode != 0) {
                throw IllegalStateException("Pinned Gantt goto absent")
            }
            states.add(next.operand);
            values.add(GanttGrammarCell(text, span))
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
                builder.diagnostic("gantt.syntax", "Unexpected Gantt token: " + token.raw, token.span, true)
            }
            return false
        }
    }
    throw IllegalStateException("Unreachable Gantt parser exit")
}
