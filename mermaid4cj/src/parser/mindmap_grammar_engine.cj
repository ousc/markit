package mermaid4cj.parser

import std.collection.ArrayList
import mermaid4cj.core.{MermaidSourceContext, MermaidSourceSpan, MindmapNodeShape}

internal class MindmapGrammarCell {
    let text: String
    let span: MermaidSourceSpan
    let nodeId: String
    let nodeLabel: String
    let shape: MindmapNodeShape
    let idSpan: ?MermaidSourceSpan
    let labelSpan: ?MermaidSourceSpan
    let shapeSpan: ?MermaidSourceSpan
    let declarationSpan: ?MermaidSourceSpan
    MindmapGrammarCell(text: String, span: MermaidSourceSpan, nodeId!: String = "", nodeLabel!: String = "",
        shape!: MindmapNodeShape = MindmapNodeShape.Default, idSpan!: ?MermaidSourceSpan = None,
        labelSpan!: ?MermaidSourceSpan = None, shapeSpan!: ?MermaidSourceSpan = None,
        declarationSpan!: ?MermaidSourceSpan = None) {
        this.text = text
        this.span = span
        this.nodeId = nodeId
        this.nodeLabel = nodeLabel
        this.shape = shape
        this.idSpan = idSpan
        this.labelSpan = labelSpan
        this.shapeSpan = shapeSpan
        this.declarationSpan = declarationSpan
    }
}

// Values are transient syntax-stack cells. Reductions update the sole typed task model.
internal func mindmapParseGrammar(context: MermaidSourceContext, builder: MindmapDbBuilder): Bool {
    let lexer = MindmapNativeLexer(context);
    let states = ArrayList<Int64>();
    states.add(0)
    let values = ArrayList<MindmapGrammarCell>();
    var lookahead: ?MindmapLexToken = None
    while (true) {
        let state = states[states.size - 1];
        let defaultRule = mindmapDefaultReduction(state)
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
            let action = mindmapTableAction(state, lookahead.getOrThrow().symbol);
            opcode = action.opcode
            operand = action.operand
        }
        if (opcode == 1) {
            let token = lookahead.getOrThrow();
            states.add(operand);
            values.add(MindmapGrammarCell(token.text, token.span, declarationSpan: token.declarationSpan));
            lookahead = None
        } else if (opcode == 2) {
            let length = mindmapProductionLength(operand);
            let first = values.size - length
            let cells = Array<MindmapGrammarCell>(length, {i => values[first + i]})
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
            let next = mindmapTableAction(states[states.size - 1], mindmapProductionSymbol(operand))
            if (next.opcode != 0) {
                throw IllegalStateException("Pinned Mindmap goto absent")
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
                builder.diagnostic("mindmap.syntax", (if (token.symbol == 8) {
                    "Unexpected MINDMAP token in mindmap node: "
                } else {
                    "Unexpected Mindmap token: "
                }) + token.raw, token.span, true)
            }
            return false
        }
    }
    throw IllegalStateException("Unreachable Mindmap parser exit")
}
