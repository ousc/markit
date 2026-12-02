package mermaid4cj.parser

import std.collection.ArrayList
import mermaid4cj.core.{MermaidSourceContext, MermaidSourceSpan, StateNodeKind, StateDescriptionValue, StateNotePosition, 
    StateDirection, StateHeaderKind, StateIdentityKind, StateScope}

// All of these closed values are transient LALR reduction data. They are discarded
// after successful root materialization into the one canonical family model.
internal class StateParsedNode {
    var id: String
    let kind: ?StateNodeKind
    var description: ?StateDescriptionValue
    var note: ?StateParsedNote
    var document: ?ArrayList<StateParsedStatement>
    var start: ?Bool
    let inlineClasses: Array<String>
    let bareDeclaration: Bool
    let pseudo: Bool
    var identityKind = StateIdentityKind.Author
    var assignedScope: ?StateScope = None
    let idSpan: MermaidSourceSpan
    var descriptionSpan: ?MermaidSourceSpan
    var descriptionSpans: Array<MermaidSourceSpan>
    var statementSpan: MermaidSourceSpan
    StateParsedNode(id: String, kind: ?StateNodeKind, idSpan: MermaidSourceSpan, statementSpan: MermaidSourceSpan,
        description!: ?StateDescriptionValue = Some(StateDescriptionValue.Text("")),
        descriptionSpan!: ?MermaidSourceSpan = None, descriptionSpans!: Array<MermaidSourceSpan> = [],
        document!: ?ArrayList<StateParsedStatement> = None, note!: ?StateParsedNote = None,
        bareDeclaration!: Bool = false, pseudo!: Bool = false, inlineClasses!: Array<String> = [], start!: ?Bool = None) {
        this.id = id
        this.kind = kind
        this.idSpan = idSpan
        this.statementSpan = statementSpan
        this.description = description
        this.descriptionSpan = descriptionSpan
        this.descriptionSpans = descriptionSpans
        this.document = document
        this.note = note
        this.inlineClasses = inlineClasses
        this.start = start
        this.bareDeclaration = bareDeclaration
        this.pseudo = pseudo
    }
}

internal class StateParsedNote {
    StateParsedNote(let position: StateNotePosition, var text: String, let textSpan: MermaidSourceSpan,
        let span: MermaidSourceSpan) {}
}

internal class StateParsedRelation {
    StateParsedRelation(let first: StateParsedNode, let second: StateParsedNode, let text: ?String,
        let labelSpan: ?MermaidSourceSpan, let span: MermaidSourceSpan) {}
}

internal class StateParsedStyle {
    StateParsedStyle(let id: String, let text: String, let classDefinition: Bool, let isDefault: Bool,
        let idSpan: MermaidSourceSpan, let textSpan: MermaidSourceSpan, let span: MermaidSourceSpan) {}
}

internal class StateParsedClasses {
    StateParsedClasses(let id: String, let classes: String, let span: MermaidSourceSpan) {}
}

internal class StateParsedDirection {
    StateParsedDirection(let value: StateDirection, let span: MermaidSourceSpan) {}
}

internal class StateParsedClick {
    StateParsedClick(let node: StateParsedNode, let url: String, let tooltip: String, let urlSpan: MermaidSourceSpan,
        let tooltipSpan: ?MermaidSourceSpan, let span: MermaidSourceSpan) {}
}

internal class StateParsedFloating {
    StateParsedFloating(let id: String, let text: String, let idSpan: MermaidSourceSpan,
        let textSpan: MermaidSourceSpan, let span: MermaidSourceSpan) {}
}

internal enum StateParsedDirective {
    HideEmpty(MermaidSourceSpan) | Scale(String, MermaidSourceSpan, MermaidSourceSpan)
}

internal enum StateParsedStatement {
    Node(StateParsedNode)
    | Relation(StateParsedRelation)
    | Style(StateParsedStyle)
    | Classes(StateParsedClasses)
    | Direction(StateParsedDirection)
    | Click(StateParsedClick)
    | Floating(StateParsedFloating)
    | Directive(StateParsedDirective)
    | Primitive(String, MermaidSourceSpan)
}

internal enum StateGrammarValue {
    Token(String, Bool) | Document(ArrayList<StateParsedStatement>) | Statement(StateParsedStatement) | Newline
}

internal class StateGrammarCell {
    StateGrammarCell(let value: StateGrammarValue, let span: MermaidSourceSpan, let syntaxSpan: MermaidSourceSpan,
        let wireStart!: Int64 = 0, let wireEnd!: Int64 = 0) {}
}

internal func stateParseGrammar(context: MermaidSourceContext, builder: StateDbBuilder): Bool {
    let lexer = StateNativeLexer(context);
    builder.wire = Some(lexer.input)
    builder.sourceLexer = Some(lexer)
    let states = ArrayList<Int64>();
    states.add(0);
    let values = ArrayList<StateGrammarCell>()
    var lookahead: ?StateLexToken = None
    while (true) {
        let state = states[states.size - 1];
        let reduction = stateDefaultReduction(state)
        var opcode: Int64 = 2;
        var operand = reduction
        if (reduction < 0) {
            if (lookahead.isNone()) {
                lookahead = Some(lexer.next())
                // Actual JS lexer throws before any EOF-based default reduction.
                if (let Some(error) <- lexer.error) {
                    builder.diagnostic(error.code, error.message, error.span, true);
                    return false
                }
            }
            let action = stateTableAction(state, lookahead.getOrThrow().symbol);
            opcode = action.opcode
            operand = action.operand
        }
        if (opcode == 1) {
            let token = lookahead.getOrThrow();
            states.add(operand)
            if (token.symbol == 6) {
                builder.header = Some(if (token.rule == 70) {
                    StateHeaderKind.V2Spelling
                } else {
                    StateHeaderKind.ClassicSpelling
                })
                let size = if (token.rule == 70) {
                    15
                } else {
                    12
                }
                builder.headerSpan = Some(
                    context.originalSpan(lexer.input.bodyStart(token.wireStart),
                        lexer.input.bodyEnd(token.wireStart + size)))
            }
            values.add(
                StateGrammarCell(StateGrammarValue.Token(token.text, token.rule == 24), token.span, token.syntaxSpan,
                    wireStart: token.wireStart, wireEnd: token.wireEnd));
            lookahead = None
        } else if (opcode == 2) {
            let length = stateProductionLength(operand);
            let first = values.size - length
            let cells = Array<StateGrammarCell>(length, {i => values[first + i]})
            let point = if (let Some(token) <- lookahead) {
                token.syntaxSpan.startByte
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
            let result = builder.reduce(operand, cells, span)
            if (builder.failed) {
                return false
            }
            // Pinned start action3 returns the root document directly from parse().
            if (operand == 3) {
                return true
            }
            for (_ in 0..length) {
                states.remove(at: states.size - 1);
                values.remove(at: values.size - 1)
            }
            let next = stateTableAction(states[states.size - 1], stateProductionSymbol(operand))
            if (next.opcode != 0) {
                throw IllegalStateException("Pinned State goto absent")
            }
            states.add(next.operand);
            values.add(result)
        } else if (opcode == 3) {
            return lexer.error.isNone()
        } else {
            let token = lookahead.getOrThrow();
            builder.diagnostic("state.syntax", "Unexpected State token: " + token.raw, token.span, true);
            return false
        }
    }
    throw IllegalStateException("Unreachable State parser exit")
}
