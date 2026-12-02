package mermaid4cj.parser

import std.collection.ArrayList
import std.convert.*
import mermaid4cj.core.{MermaidSourceSpan, SequenceCentralConnection, SequenceControlKind, SequenceMessageType,
    SequenceNotePlacement, SequenceNumberingDirective, SequenceParticipantType}

// Transient reduction values only; consumed into the one public family model.
internal class SequenceGrammarText {
    SequenceGrammarText(let text: String, let wrap: ?Bool, let span: MermaidSourceSpan) {}
}

internal class SequenceGrammarActor {
    SequenceGrammarActor(let id: String, let wireId: String, let span: MermaidSourceSpan,
        let draw!: ?SequenceParticipantType = None, let description!: ?SequenceGrammarText = None,
        let config!: ?String = None, let configSpan!: ?MermaidSourceSpan = None) {}
}

internal class SequenceGrammarSignal {
    SequenceGrammarSignal(let from: SequenceGrammarActor, let to: SequenceGrammarActor, let arrow: SequenceMessageType,
        let text: SequenceGrammarText, let span: MermaidSourceSpan, let activate!: Bool = false,
        let deactivate!: Bool = false,
        let connection!: SequenceCentralConnection = SequenceCentralConnection.NoConnection) {}
}

internal enum SequenceGrammarCommand {
    Participant(SequenceGrammarActor)
    | Create(SequenceGrammarActor, MermaidSourceSpan)
    | Destroy(SequenceGrammarActor, MermaidSourceSpan)
    | Message(SequenceGrammarSignal)
    | Activation(SequenceGrammarActor, Bool, Bool, MermaidSourceSpan)
    | Central(SequenceGrammarActor, SequenceCentralConnection, MermaidSourceSpan)
    | Note(SequenceNotePlacement, Array<SequenceGrammarActor>, SequenceGrammarText, MermaidSourceSpan)
    | BoxStart(SequenceGrammarText)
    | BoxEnd(MermaidSourceSpan)
    | FrameStart(SequenceControlKind, SequenceGrammarText, MermaidSourceSpan)
    | FrameDivider(SequenceControlKind, SequenceGrammarText, MermaidSourceSpan)
    | FrameEnd(SequenceControlKind, MermaidSourceSpan)
    | Numbering(SequenceNumberingDirective, MermaidSourceSpan)
    | Links(SequenceGrammarActor, SequenceGrammarText, Bool)
    | Properties(SequenceGrammarActor, SequenceGrammarText)
    | Details(SequenceGrammarActor, SequenceGrammarText)
    | Title(String, MermaidSourceSpan)
    | AccTitle(String, MermaidSourceSpan)
    | AccDescription(String, MermaidSourceSpan)
    | Ignored(String, MermaidSourceSpan)
}

internal enum SequenceGrammarValue {
    NoValue
    | Lexeme(String, String)
    | Commands(ArrayList<SequenceGrammarCommand>)
    | Actor(SequenceGrammarActor)
    | Actors(Array<SequenceGrammarActor>)
    | Arrow(SequenceMessageType)
    | Placement(SequenceNotePlacement)
    | Label(SequenceGrammarText)
}

internal class SequenceGrammarCell {
    SequenceGrammarCell(let value: SequenceGrammarValue, let span: MermaidSourceSpan, let bodyStart!: Int64 = 0,
        let bodyEnd!: Int64 = 0) {}
}

internal func sequenceValueCommands(value: SequenceGrammarValue): ArrayList<SequenceGrammarCommand> {
    return match (value) {
        case SequenceGrammarValue.Commands(commands) => commands
        case _ => throw IllegalStateException("Sequence reduction expected typed commands")
    }
}

internal func sequenceValueActor(value: SequenceGrammarValue): SequenceGrammarActor {
    return match (value) {
        case SequenceGrammarValue.Actor(actor) => actor
        case _ => throw IllegalStateException("Sequence reduction expected typed actor")
    }
}

internal func sequenceValueActors(value: SequenceGrammarValue): Array<SequenceGrammarActor> {
    return match (value) {
        case SequenceGrammarValue.Actors(actors) => actors
        case _ => throw IllegalStateException("Sequence reduction expected typed actors")
    }
}

internal func sequenceValueLexeme(value: SequenceGrammarValue): String {
    return match (value) {
        case SequenceGrammarValue.Lexeme(text, _) => text
        case _ => throw IllegalStateException("Sequence reduction expected original lexeme")
    }
}

internal func sequenceValueWire(value: SequenceGrammarValue): String {
    return match (value) {
        case SequenceGrammarValue.Lexeme(_, wire) => wire
        case _ => throw IllegalStateException("Sequence reduction expected wire lexeme")
    }
}

internal func sequenceValueLabel(value: SequenceGrammarValue): SequenceGrammarText {
    return match (value) {
        case SequenceGrammarValue.Label(text) => text
        case _ => throw IllegalStateException("Sequence reduction expected typed label")
    }
}

internal func sequenceValueArrow(value: SequenceGrammarValue): SequenceMessageType {
    return match (value) {
        case SequenceGrammarValue.Arrow(arrow) => arrow
        case _ => throw IllegalStateException("Sequence reduction expected typed arrow")
    }
}

internal func sequenceValuePlacement(value: SequenceGrammarValue): SequenceNotePlacement {
    return match (value) {
        case SequenceGrammarValue.Placement(placement) => placement
        case _ => throw IllegalStateException("Sequence reduction expected typed note placement")
    }
}

internal func sequenceCommandValue(commands: Array<SequenceGrammarCommand>): SequenceGrammarValue {
    let out = ArrayList<SequenceGrammarCommand>();
    for (command in commands) {
        out.add(command)
    }
    return SequenceGrammarValue.Commands(out)
}

internal func sequenceGrammarMessage(raw: String, span: MermaidSourceSpan): SequenceGrammarText {
    var text = sequenceTrimJs(raw);
    var wrap: ?Bool = None
    if (text.startsWith(":wrap:")) {
        wrap = Some(true)
        text = text[6..]
    } else if (text.startsWith("wrap:")) {
        wrap = Some(true)
        text = text[5..]
    } else if (text.startsWith(":nowrap:")) {
        wrap = Some(false)
        text = text[8..]
    } else if (text.startsWith("nowrap:")) {
        wrap = Some(false)
        text = text[7..]
    }
    return SequenceGrammarText(sequenceTrimJs(text), wrap, span)
}

internal func sequenceGrammarHeader(cells: Array<SequenceGrammarCell>): MermaidSourceSpan {
    return MermaidSourceSpan(cells[0].span.startByte, cells[1].span.endByte)
}

internal func sequenceWrapFrame(kind: SequenceControlKind, cells: Array<SequenceGrammarCell>): SequenceGrammarValue {
    let header = sequenceGrammarHeader(cells)
    let text = sequenceGrammarMessage(sequenceValueWire(cells[1].value), cells[1].span)
    let body = sequenceValueCommands(cells[2].value)
    body.add(SequenceGrammarCommand.FrameStart(kind, text, header), at: 0)
    body.add(SequenceGrammarCommand.FrameEnd(kind, cells[3].span))
    return SequenceGrammarValue.Commands(body)
}

internal func sequenceReduce(production: Int64, cells: Array<SequenceGrammarCell>): SequenceGrammarValue {
    match (production) {
        case 1 | 2 => return cells[1].value
        case 3 => return cells[1].value
        case 4 | 8 | 10 | 14 => return sequenceCommandValue([])
        case 5 | 11 =>
            let commands = sequenceValueCommands(cells[0].value)
            for (command in sequenceValueCommands(cells[1].value)) {
                commands.add(command)
            }
            return SequenceGrammarValue.Commands(commands)
        case 6 | 12 => return cells[1].value
        case 7 | 13 | 15 | 18 | 25 | 26 | 27 | 28 | 29 | 43 | 45 | 47 => return cells[0].value
        case 9 => return sequenceCommandValue(
            [SequenceGrammarCommand.Ignored(sequenceValueLexeme(cells[0].value), cells[0].span)])
        case 16 =>
            let commands = sequenceValueCommands(cells[1].value)
            if (commands.isEmpty()) {
                throw IllegalStateException("Sequence create missing declaration")
            }
            let actor = match (commands[0]) {
                case SequenceGrammarCommand.Participant(value) => value
                case SequenceGrammarCommand.Destroy(value, _) => value
                case _ => throw IllegalStateException("Sequence create expected participant declaration")
            }
            return sequenceCommandValue(
                [SequenceGrammarCommand.Create(actor, MermaidSourceSpan(cells[0].span.startByte, cells[1].span.endByte))])
        case 17 =>
            let commands = sequenceValueCommands(cells[2].value)
            commands.add(
                SequenceGrammarCommand.BoxStart(
                    SequenceGrammarText(sequenceValueWire(cells[1].value), None<Bool>,
                        MermaidSourceSpan(cells[0].span.startByte, cells[1].span.endByte))), at: 0)
            commands.add(SequenceGrammarCommand.BoxEnd(cells[3].span))
            return SequenceGrammarValue.Commands(commands)
        case 19 | 20 =>
            let start = Float64.parse(sequenceValueLexeme(cells[1].value))
            let step = if (production == 19) {
                Float64.parse(sequenceValueLexeme(cells[2].value))
            } else {
                1.0
            }
            return sequenceCommandValue(
                [SequenceGrammarCommand.Numbering(SequenceNumberingDirective(true, start: Some(start), step: Some(step)),
                    MermaidSourceSpan(cells[0].span.startByte, cells[if (production == 19) {
                            2
                        } else {
                            1
                        }].span.endByte))])
        case 21 | 22 => return sequenceCommandValue(
            [SequenceGrammarCommand.Numbering(SequenceNumberingDirective(production == 22),
                MermaidSourceSpan(cells[0].span.startByte, cells[if (production == 21) {
                        1
                    } else {
                        0
                    }].span.endByte))])
        case 23 | 24 =>
            let actor = sequenceValueActor(cells[1].value)
            return sequenceCommandValue(
                [SequenceGrammarCommand.Activation(actor, production == 23, false,
                    MermaidSourceSpan(cells[0].span.startByte, cells[1].span.endByte))])
        case 30 | 31 =>
            let raw = sequenceValueWire(cells[0].value)
            let prefix: Int64 = if (production == 30) {
                5
            } else {
                6
            }
            // Skip exactly the first separator scalar (JS substring6/7), not a UTF8 byte.
            let start = sequenceNextScalar(raw, prefix)
            return sequenceCommandValue([SequenceGrammarCommand.Title(raw[start..], cells[0].span)])
        case 32 => return sequenceCommandValue(
            [SequenceGrammarCommand.AccTitle(sequenceTrimJs(sequenceValueWire(cells[1].value)),
                MermaidSourceSpan(cells[0].span.startByte, cells[1].span.endByte))])
        case 33 => return sequenceCommandValue(
            [SequenceGrammarCommand.AccDescription(sequenceTrimJs(sequenceValueWire(cells[1].value)),
                MermaidSourceSpan(cells[0].span.startByte, cells[1].span.endByte))])
        case 34 => return sequenceCommandValue(
            [SequenceGrammarCommand.AccDescription(sequenceTrimJs(sequenceValueWire(cells[0].value)), cells[0].span)])
        case 35 => return sequenceWrapFrame(SequenceControlKind.Loop, cells)
        case 36 => return sequenceWrapFrame(SequenceControlKind.Rect, cells)
        case 37 => return sequenceWrapFrame(SequenceControlKind.Opt, cells)
        case 38 => return sequenceWrapFrame(SequenceControlKind.Alt, cells)
        case 39 => return sequenceWrapFrame(SequenceControlKind.Par, cells)
        case 40 => return sequenceWrapFrame(SequenceControlKind.ParOver, cells)
        case 41 => return sequenceWrapFrame(SequenceControlKind.Critical, cells)
        case 42 => return sequenceWrapFrame(SequenceControlKind.Break, cells)
        case 44 | 46 | 48 =>
            let first = sequenceValueCommands(cells[0].value)
            let kind = if (production == 44) {
                SequenceControlKind.Option
            } else if (production == 46) {
                SequenceControlKind.And
            } else {
                SequenceControlKind.Else
            }
            first.add(
                SequenceGrammarCommand.FrameDivider(kind,
                    sequenceGrammarMessage(sequenceValueWire(cells[2].value), cells[2].span), cells[1].span))
            for (command in sequenceValueCommands(cells[3].value)) {
                first.add(command)
            }
            return SequenceGrammarValue.Commands(first)
        case 49 | 50 | 51 | 52 | 54 | 55 | 56 | 57 =>
            let original = sequenceValueActor(cells[1].value)
            let draw = if (production == 51 || production == 52 || production == 56 || production == 57) {
                SequenceParticipantType.Actor
            } else {
                SequenceParticipantType.Participant
            }
            let alias = if (production == 49 || production == 51 || production == 54 || production == 56) {
                Some(sequenceGrammarMessage(sequenceValueWire(cells[3].value), cells[3].span))
            } else {
                original.description
            }
            let actor = SequenceGrammarActor(original.id, original.wireId, original.span, draw: Some(draw),
                description: alias, config: original.config, configSpan: original.configSpan)
            return sequenceCommandValue([SequenceGrammarCommand.Participant(actor)])
        case 53 => return sequenceCommandValue(
            [SequenceGrammarCommand.Destroy(sequenceValueActor(cells[1].value),
                MermaidSourceSpan(cells[0].span.startByte, cells[1].span.endByte))])
        case 58 | 59 =>
            let actors = if (production == 58) {
                [sequenceValueActor(cells[2].value)]
            } else {
                sequenceValueActors(cells[2].value)
            }
            let placement = if (production == 58) {
                sequenceValuePlacement(cells[1].value)
            } else {
                SequenceNotePlacement.Over
            }
            let commands = ArrayList<SequenceGrammarCommand>();
            for (actor in actors) {
                commands.add(SequenceGrammarCommand.Participant(actor))
            }
            commands.add(
                SequenceGrammarCommand.Note(placement, actors, sequenceValueLabel(cells[3].value),
                    MermaidSourceSpan(cells[0].span.startByte, cells[3].span.endByte)))
            return SequenceGrammarValue.Commands(commands)
        case 60 | 61 | 62 | 63 =>
            let actor = sequenceValueActor(cells[1].value);
            let text = sequenceValueLabel(cells[2].value)
            let operation = if (production == 60 || production == 61) {
                SequenceGrammarCommand.Links(actor, text, production == 61)
            } else if (production == 62) {
                SequenceGrammarCommand.Properties(actor, text)
            } else {
                SequenceGrammarCommand.Details(actor, text)
            }
            return sequenceCommandValue([SequenceGrammarCommand.Participant(actor), operation])
        case 64 | 65 => return cells[0].value
        case 66 => return SequenceGrammarValue.Actors(
            [sequenceValueActor(cells[0].value), sequenceValueActor(cells[2].value)])
        case 67 => return SequenceGrammarValue.Actors([sequenceValueActor(cells[0].value)])
        case 68 => return SequenceGrammarValue.Placement(SequenceNotePlacement.LeftOf)
        case 69 => return SequenceGrammarValue.Placement(SequenceNotePlacement.RightOf)
        case 70 | 71 | 72 | 73 | 74 | 75 =>
            let from = sequenceValueActor(cells[0].value)
            let reverse = production == 73 || production == 74
            let arrow = sequenceValueArrow(cells[if (reverse) {
                    2
                } else {
                    1
                }].value)
            let targetAt: Int64 = if (production == 74) {
                4
            } else if (production == 75) {
                2
            } else {
                3
            }
            let to = sequenceValueActor(cells[targetAt].value)
            let text = sequenceValueLabel(cells[targetAt + 1].value)
            let connection = if (production == 74) {
                SequenceCentralConnection.Dual
            } else if (production == 72) {
                SequenceCentralConnection.Target
            } else if (production == 73) {
                SequenceCentralConnection.Source
            } else {
                SequenceCentralConnection.NoConnection
            }
            let signal = SequenceGrammarSignal(from, to, arrow, text,
                MermaidSourceSpan(cells[0].span.startByte, text.span.endByte),
                activate: production == 70 || production == 72 || production == 74, deactivate: production == 71,
                connection: connection)
            let commands = ArrayList<SequenceGrammarCommand>();
            commands.add(SequenceGrammarCommand.Participant(from));
            commands.add(SequenceGrammarCommand.Participant(to));
            commands.add(SequenceGrammarCommand.Message(signal))
            if (production == 70 || production == 71) {
                commands.add(
                    SequenceGrammarCommand.Activation(if (production == 70) {
                        to
                    } else {
                        from
                    }, production == 70, true, cells[2].span))
            }
            if (production == 72 || production == 74) {
                commands.add(
                    SequenceGrammarCommand.Central(to, SequenceCentralConnection.Target,
                        cells[if (production == 74) {
                                3
                            } else {
                                2
                            }].span))
            }
            if (production == 73 || production == 74) {
                commands.add(SequenceGrammarCommand.Central(from, SequenceCentralConnection.Source, cells[1].span))
            }
            return SequenceGrammarValue.Commands(commands)
        case 76 => return SequenceGrammarValue.Actor(
            SequenceGrammarActor(sequenceValueLexeme(cells[0].value), sequenceValueWire(cells[0].value), cells[0].span,
                config: Some(sequenceValueWire(cells[1].value)), configSpan: Some(cells[1].span)))
        case 77 => return cells[1].value
        case 78 | 79 => return SequenceGrammarValue.Actor(
            SequenceGrammarActor(sequenceValueLexeme(cells[0].value), sequenceValueWire(cells[0].value), cells[0].span))
        case 106 =>
            let raw = sequenceTrimJs(sequenceValueWire(cells[0].value))
            return SequenceGrammarValue.Label(sequenceGrammarMessage(raw[1..], cells[0].span))
        case _ => return sequenceReduceArrow(production)
    }
}

internal func sequenceReduceArrow(production: Int64): SequenceGrammarValue {
    return match (production) {
        case 80 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidOpen)
        case 81 => SequenceGrammarValue.Arrow(SequenceMessageType.DottedOpen)
        case 82 => SequenceGrammarValue.Arrow(SequenceMessageType.Solid)
        case 83 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidTop)
        case 84 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidBottom)
        case 85 => SequenceGrammarValue.Arrow(SequenceMessageType.StickTop)
        case 86 => SequenceGrammarValue.Arrow(SequenceMessageType.StickBottom)
        case 87 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidTopDotted)
        case 88 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidBottomDotted)
        case 89 => SequenceGrammarValue.Arrow(SequenceMessageType.StickTopDotted)
        case 90 => SequenceGrammarValue.Arrow(SequenceMessageType.StickBottomDotted)
        case 91 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidTopReverse)
        case 92 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidBottomReverse)
        case 93 => SequenceGrammarValue.Arrow(SequenceMessageType.StickTopReverse)
        case 94 => SequenceGrammarValue.Arrow(SequenceMessageType.StickBottomReverse)
        case 95 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidTopReverseDotted)
        case 96 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidBottomReverseDotted)
        case 97 => SequenceGrammarValue.Arrow(SequenceMessageType.StickTopReverseDotted)
        case 98 => SequenceGrammarValue.Arrow(SequenceMessageType.StickBottomReverseDotted)
        case 99 => SequenceGrammarValue.Arrow(SequenceMessageType.BidirectionalSolid)
        case 100 => SequenceGrammarValue.Arrow(SequenceMessageType.Dotted)
        case 101 => SequenceGrammarValue.Arrow(SequenceMessageType.BidirectionalDotted)
        case 102 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidCross)
        case 103 => SequenceGrammarValue.Arrow(SequenceMessageType.DottedCross)
        case 104 => SequenceGrammarValue.Arrow(SequenceMessageType.SolidPoint)
        case 105 => SequenceGrammarValue.Arrow(SequenceMessageType.DottedPoint)
        case _ => throw IllegalStateException("Unknown pinned Sequence production")
    }
}
