package mermaid4cj.parser

import std.collection.ArrayList
import mermaid4cj.core.{MermaidSourceContext, MermaidSourceSpan, ClassRelation}

internal class ClassGrammarCell {
    let text: String
    let span: MermaidSourceSpan
    let memberSpans: Array<MermaidSourceSpan>
    let strings: Array<String>
    let classIds: Array<String>
    let noteIds: Array<String>
    let relation: ?ClassRelation
    let type1: String
    let type2: String
    let lineType: Int64
    ClassGrammarCell(text: String, span: MermaidSourceSpan, strings!: Array<String> = [],
        memberSpans!: Array<MermaidSourceSpan> = [], classIds!: Array<String> = [], noteIds!: Array<String> = [],
        relation!: ?ClassRelation = None, type1!: String = "none", type2!: String = "none", lineType!: Int64 = 0) {
        this.text = text
        this.span = span
        this.strings = strings
        this.memberSpans = memberSpans
        this.classIds = classIds
        this.noteIds = noteIds
        this.relation = relation
        this.type1 = type1
        this.type2 = type2
        this.lineType = lineType
    }
}

// Values are transient syntax-stack cells. Reductions update the sole typed task model.
internal func classParseGrammar(context: MermaidSourceContext, builder: ClassDbBuilder): Bool {
    let lexer = ClassNativeLexer(context);
    let states = ArrayList<Int64>();
    states.add(0)
    let values = ArrayList<ClassGrammarCell>();
    var lookahead: ?ClassLexToken = None
    while (true) {
        let state = states[states.size - 1];
        let defaultRule = classDefaultReduction(state)
        var opcode: Int64 = 2;
        var operand = defaultRule
        if (defaultRule < 0) {
            if (lookahead.isNone()) {
                let token = lexer.next()
                if (let Some(error) <- lexer.error) {
                    builder.diagnostic(error.code, error.message, error.span, true)
                    return false
                }
                lookahead = Some(token)
            };
            let action = classTableAction(state, lookahead.getOrThrow().symbol);
            opcode = action.opcode
            operand = action.operand
        }
        if (opcode == 1) {
            let token = lookahead.getOrThrow();
            states.add(operand);
            values.add(ClassGrammarCell(token.text, token.span));
            lookahead = None
        } else if (opcode == 2) {
            let length = classProductionLength(operand);
            let first = values.size - length
            let cells = Array<ClassGrammarCell>(length, {i => values[first + i]})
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
            let reduced = builder.reduce(operand, cells, span)
            if (builder.failed) {
                return false
            }
            for (_ in 0..length) {
                states.remove(at: states.size - 1);
                values.remove(at: values.size - 1)
            }
            let next = classTableAction(states[states.size - 1], classProductionSymbol(operand))
            if (next.opcode != 0) {
                throw IllegalStateException("Pinned Class goto absent")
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
                builder.diagnostic("class.syntax", "Unexpected Class token: " + token.raw, token.span, true)
            }
            return false
        }
    }
    throw IllegalStateException("Unreachable Class parser exit")
}
