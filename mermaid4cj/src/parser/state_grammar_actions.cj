package mermaid4cj.parser

import std.collection.ArrayList
import mermaid4cj.core.{MermaidSourceContext, MermaidSourceSpan, MermaidDiagnostic, MermaidDiagnosticSeverity, 
    MermaidMetadata, mermaidNormalizeHtmlFragment, StateParseResult, StateDescriptionValue, StateHeaderKind, 
    StateDirection, StateNodeKind, StateNotePosition}

internal class StateTrimmedToken {
    StateTrimmedToken(let text: String, let span: MermaidSourceSpan, let wireStart: Int64, let wireEnd: Int64) {}
}

internal class StateDbBuilder {
    var context: MermaidSourceContext
    var wire: ?StateWireText = None
    var sourceLexer: ?StateNativeLexer = None
    let diagnostics = ArrayList<MermaidDiagnostic>()
    var failed = false
    var root: ?ArrayList<StateParsedStatement> = None
    var earlyDirection: ?StateParsedDirection = None
    var dividerCount: Int64 = 0
    var header: ?StateHeaderKind = None
    var headerSpan: ?MermaidSourceSpan = None
    StateDbBuilder(context: MermaidSourceContext) {
        this.context = context
    }
    func diagnostic(code: String, message: String, span: MermaidSourceSpan, error: Bool): Unit {
        diagnostics.add(MermaidDiagnostic(code, message, span, if (error) {
            MermaidDiagnosticSeverity.Error
        } else {
            MermaidDiagnosticSeverity.Warning
        }))
        if (error) {
            failed = true
        }
    }
    func sanitizeMetadata(value: String): String {
        let config = context.config;
        let html = config.htmlLabels ?? config.flowchart.htmlLabels ?? true
        let security = config.securityLevel ?? "strict"
        return mermaidNormalizeHtmlFragment(value,
            preserveLinkTarget: html && (security == "strict" || security == "antiscript" || security == "sandbox"))
    }
    func text(cell: StateGrammarCell): String {
        return match (cell.value) {
            case StateGrammarValue.Token(value, _) => value
            case _ => throw IllegalStateException("State reduction expected terminal text")
        }
    }
    func defaultClass(cell: StateGrammarCell): Bool {
        return match (cell.value) {
            case StateGrammarValue.Token(_, value) => value
            case _ => false
        }
    }
    func node(cell: StateGrammarCell): StateParsedNode {
        return match (statement(cell)) {
            case StateParsedStatement.Node(value) => value
            case _ => throw IllegalStateException("State reduction expected state endpoint")
        }
    }
    func statement(cell: StateGrammarCell): StateParsedStatement {
        return match (cell.value) {
            case StateGrammarValue.Statement(value) => value
            case StateGrammarValue.Token(value, _) => StateParsedStatement.Primitive(value, cell.span)
            case _ => throw IllegalStateException("State reduction expected statement")
        }
    }
    func document(cell: StateGrammarCell): ArrayList<StateParsedStatement> {
        return match (cell.value) {
            case StateGrammarValue.Document(value) => value
            case _ => throw IllegalStateException("State reduction expected document accumulator")
        }
    }
    func trimmed(first: Int64, last: Int64): StateTrimmedToken {
        let input = wire.getOrThrow();
        var a = first;
        var b = last
        while (a < b) {
            let end = stateNextScalar(input.wire, a);
            if (!stateJsSpace(input.wire[a..end].toRuneArray()[0])) {
                break
            };
            a = end
        }
        while (b > a) {
            var start = b - 1;
            while (start > a && (input.wire[start] & 0xC0) == 0x80) {
                start--
            };
            if (!stateJsSpace(input.wire[start..b].toRuneArray()[0])) {
                break
            };
            b = start
        }
        let bodyStart = input.bodyStart(a);
        let bodyEnd = if (a == b) {
            bodyStart
        } else {
            input.bodyEnd(b)
        }
        return StateTrimmedToken(input.wire[a..b], context.originalSpan(bodyStart, bodyEnd), a, b)
    }
    func trim(cell: StateGrammarCell, colon!: Bool = false): StateTrimmedToken {
        var value = trimmed(cell.wireStart, cell.wireEnd)
        if (colon && !value.text.isEmpty() && value.text[0] == b':') {
            value = trimmed(value.wireStart + 1, value.wireEnd)
        }
        return value
    }
    func cell(statement: StateParsedStatement, span: MermaidSourceSpan): StateGrammarCell {
        return StateGrammarCell(StateGrammarValue.Statement(statement), span, span)
    }
    func stateNode(id: StateTrimmedToken, span: MermaidSourceSpan, kind!: ?StateNodeKind = Some(StateNodeKind.State),
        description!: ?StateDescriptionValue = Some(StateDescriptionValue.Text("")),
        descriptionSpan!: ?MermaidSourceSpan = None, descriptionSpans!: Array<MermaidSourceSpan> = [],
        document!: ?ArrayList<StateParsedStatement> = None, note!: ?StateParsedNote = None,
        bareDeclaration!: Bool = false, pseudo!: Bool = false, classes!: Array<String> = []): StateGrammarCell {
        return cell(
            StateParsedStatement.Node(
                StateParsedNode(id.text, kind, id.span, span, description: description, descriptionSpan: descriptionSpan,
                    descriptionSpans: descriptionSpans, document: document, note: note, bareDeclaration: bareDeclaration,
                    pseudo: pseudo, inlineClasses: classes)), span)
    }
    func bareStateNode(token: StateGrammarCell, span: MermaidSourceSpan): StateGrammarCell {
        let raw = trim(token)
        if (let Some(separator) <- raw.text.indexOf(":::")) {
            let lexer = sourceLexer.getOrThrow()
            let idText = raw.text[0..separator]
            let classText = raw.text[separator + 3..]
            if (lexer.acceptsWholeInlineIdentifier(idText) && lexer.acceptsWholeInlineIdentifier(classText)) {
                // The standalone STATE token is a primitive statement in the
                // Mermaid grammar. Inline classes are attached by idStatement.
                return cell(StateParsedStatement.Primitive(raw.text, span), span)
            }
        }
        // Ordinary bare tokens and literal/non-annotation colon spellings keep
        // the accepted23 whole-token identity. Quoted/alias branches never call here.
        return stateNode(raw, span, bareDeclaration: true)
    }
    func finish(bodyParsed!: Bool = true): StateParseResult {
        return StateMaterializer(context, root, earlyDirection, diagnostics, header: header, headerSpan: headerSpan)
            .finish(bodyParsed)
    }
    func reduce(production: Int64, cells: Array<StateGrammarCell>, span: MermaidSourceSpan): StateGrammarCell {
        match (production) {
            case 3 =>
                root = Some(document(cells[1]))
                return cells[1]
            case 4 => return StateGrammarCell(StateGrammarValue.Document(ArrayList<StateParsedStatement>()), span, span)
            case 5 =>
                let result = document(cells[0]);
                match (cells[1].value) {
                    case StateGrammarValue.Newline => ()
                    case StateGrammarValue.Statement(StateParsedStatement.Primitive(value, _)) =>
                        if (value != "nl") {
                            result.add(statement(cells[1]))
                        }
                    case _ => result.add(statement(cells[1]))
                }
                return StateGrammarCell(StateGrammarValue.Document(result), span, span)
            case 6 | 7 | 12 => return cells[cells.size - 1]
            case 8 => return StateGrammarCell(StateGrammarValue.Newline, span, span)
            case 13 =>
                let item = node(cells[0]);
                let label = trim(cells[1], colon: true)
                item.description = Some(StateDescriptionValue.Text(label.text))
                item.descriptionSpan = Some(label.span)
                item.descriptionSpans = [label.span]
                item.statementSpan = span
                return cell(StateParsedStatement.Node(item), span)
            case 14 | 15 =>
                let first = node(cells[0]);
                let second = node(cells[2])
                let label = if (production == 15) {
                    Some(trim(cells[3], colon: true))
                } else {
                    None<StateTrimmedToken>
                }
                return cell(
                    StateParsedStatement.Relation(
                        StateParsedRelation(first, second, if (let Some(value) <- label) {
                            Some(value.text)
                        } else {
                            None<String>
                        }, if (let Some(value) <- label) {
                            Some(value.span)
                        } else {
                            None<MermaidSourceSpan>
                        }, span)), span)
            case 16 => return cell(StateParsedStatement.Directive(StateParsedDirective.HideEmpty(span)), span)
            case 17 => return cell(
                StateParsedStatement.Directive(StateParsedDirective.Scale(text(cells[1]), cells[1].span, span)), span)
            case 18 => return bareStateNode(cells[0], span)
            case 19 => return stateNode(trim(cells[0]), span, document: Some(document(cells[2])))
            case 20 =>
                let raw = text(cells[2]);
                let title = trim(cells[0]);
                var id = trim(cells[2])
                if (let Some(colon) <- raw.indexOf(":")) {
                    let input = wire.getOrThrow();
                    let idEnd = cells[2].wireStart + colon;
                    id = trimmed(cells[2].wireStart, idEnd)
                    let remainder = raw[colon + 1..];
                    let secondColon = remainder.indexOf(":") ?? remainder.size
                    let a = idEnd + 1;
                    let b = a + secondColon;
                    let bodyStart = input.bodyStart(a);
                    let bodyEnd = if (a == b) {
                        bodyStart
                    } else {
                        input.bodyEnd(b)
                    }
                    let extra = StateTrimmedToken(input.wire[a..b], context.originalSpan(bodyStart, bodyEnd), a, b)
                    return stateNode(id, span, description: Some(StateDescriptionValue.Lines([title.text, extra.text])),
                        descriptionSpans: [title.span, extra.span])
                }
                return stateNode(id, span, description: Some(StateDescriptionValue.Text(title.text)),
                    descriptionSpan: Some(title.span), descriptionSpans: [title.span])
            case 21 =>
                // The composite alias branch deliberately retains its untrimmed description value.
                return stateNode(trim(cells[2]), span,
                description: Some(StateDescriptionValue.Text(text(cells[0]))), descriptionSpan: Some(cells[0].span),
                descriptionSpans: [cells[0].span], document: Some(document(cells[4])))
            case 22 | 23 | 24 =>
                let kind = match (production) {
                    case 22 => StateNodeKind.Fork;
                    case 23 => StateNodeKind.Join;
                    case _ => StateNodeKind.Choice
                }
                return stateNode(trim(cells[0]), span, kind: Some(kind), description: None<StateDescriptionValue>)
            case 25 =>
                dividerCount++;
                let id = "divider-id-" + dividerCount.toString()
                return stateNode(StateTrimmedToken(id, cells[0].span, cells[0].wireStart, cells[0].wireEnd), span,
                    kind: Some(StateNodeKind.Divider), description: None<StateDescriptionValue>)
            case 26 =>
                let id = trim(cells[2]);
                let label = trim(cells[3]);
                let position = match (text(cells[1])) {
                    case "left of" => StateNotePosition.Left;
                    case "right of" => StateNotePosition.Right;
                    case value => StateNotePosition.SourceSpelling(value)
                }
                return stateNode(id, span, kind: None<StateNodeKind>, description: None<StateDescriptionValue>,
                    note: Some(StateParsedNote(position, label.text, label.span, span)))
            case 27 =>
                let id = trim(cells[3]);
                let label = trim(cells[1])
                return cell(
                    StateParsedStatement.Floating(StateParsedFloating(id.text, label.text, id.span, label.span, span)),
                    span)
            case 29 | 30 | 31 =>
                let label = trim(cells[cells.size - 1]);
                let normalized = sanitizeMetadata(label.text)
                var start: Int64 = 0
                while (start < normalized.size) {
                    let end = stateNextScalar(normalized, start);
                    if (!stateJsSpace(normalized[start..end].toRuneArray()[0])) {
                        break
                    };
                    start = end
                }
                context = context.withMetadata(if (production == 29) {
                    MermaidMetadata(accTitle: Some(normalized[start..]), accTitleSpan: Some(label.span))
                } else {
                    MermaidMetadata(accDescription: Some(mermaidBodyAccDescription(normalized)),
                        accDescriptionSpan: Some(label.span))
                })
                return cell(StateParsedStatement.Primitive(label.text, label.span), span)
            case 32 | 33 =>
                let target = node(cells[1]);
                let url = cells[if (production == 32) {
                        2
                    } else {
                        3
                    }]
                let tooltip = if (production == 32) {
                    text(cells[3])
                } else {
                    ""
                }
                return cell(
                    StateParsedStatement.Click(
                        StateParsedClick(target, text(url), tooltip, url.span, if (production == 32) {
                            Some(cells[3].span)
                        } else {
                            None<MermaidSourceSpan>
                        }, span)), span)
            case 34 | 35 | 36 =>
                let id = trim(cells[1]);
                let declarations = trim(cells[2])
                return cell(
                    StateParsedStatement.Style(
                        StateParsedStyle(id.text, declarations.text, production != 36,
                            production != 36 && defaultClass(cells[1]), id.span, declarations.span, span)), span)
            case 37 => return cell(
                StateParsedStatement.Classes(StateParsedClasses(trim(cells[1]).text, trim(cells[2]).text, span)), span)
            case 38 | 39 | 40 | 41 =>
                let value = match (production) {
                    case 38 => StateDirection.TB;
                    case 39 => StateDirection.BT;
                    case 40 => StateDirection.RL;
                    case _ => StateDirection.LR
                }
                let direction = StateParsedDirection(value, span);
                earlyDirection = Some(direction)
                return cell(StateParsedStatement.Direction(direction), span)
            case 44 | 45 | 46 | 47 =>
                let id = trim(cells[0]);
                let classes = if (production == 46 || production == 47) {
                    [trim(cells[2]).text]
                } else {
                    Array<String>()
                }
                return stateNode(id, span, classes: classes, pseudo: production == 45 || production == 47)
            case _ =>
                if (cells.isEmpty()) {
                    throw IllegalStateException("Unclassified empty State reduction")
                }
                return cells[0]
        }
    }
}
