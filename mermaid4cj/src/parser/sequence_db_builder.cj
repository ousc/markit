package mermaid4cj.parser

import std.collection.{ArrayList, HashMap}
import std.math.round
import seajson.{JsonValue, parseJson}
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidMetadata, MermaidSourceContext,
    MermaidSourceSpan, SequenceActorLink, SequenceActorProperty, SequenceBox, SequenceControl, SequenceControlBranch,
    SequenceControlKind, SequenceDetailsReference, SequenceDiagram, SequenceEvent, SequenceEventKind, SequenceMessage,
    SequenceNote, SequenceNumberingState, SequenceParseResult, SequenceParticipant, SequenceParticipantType,
    SequencePropertyValue, mermaidSequenceAutoWrap}

// Request-local DB materialization records. They are discarded after constructing
// the single public SequenceDiagram; no second AST or persistent event tree.
internal class SequenceActorRecord {
    let id: String
    let wireId: String
    let span: MermaidSourceSpan
    var descriptionValue: SequencePropertyValue
    var typeValue = SequencePropertyValue.Text("participant")
    var descriptionSpan: MermaidSourceSpan
    var wrap = false;
    var box: ?Int64 = None;
    var previous: ?String = None;
    var next: ?String = None
    let declarations = ArrayList<MermaidSourceSpan>()
    let links = ArrayList<SequenceActorLink>();
    let properties = ArrayList<SequenceActorProperty>()
    let details = ArrayList<SequenceDetailsReference>()
    SequenceActorRecord(actor: SequenceGrammarActor) {
        id = actor.id
        wireId = actor.wireId
        span = actor.span
        descriptionValue = SequencePropertyValue.Text(actor.wireId)
        descriptionSpan = actor.span
    }
    func finish(): SequenceParticipant {
        // The legacy argument is not stored independently when a typed value exists.
        let legacy = match (descriptionValue) {
            case SequencePropertyValue.Text(text) => text;
            case _ => ""
        }
        return SequenceParticipant(id, legacy, descriptionValue: Some(descriptionValue),
            sourceTypeValue: Some(typeValue), wrap: wrap, boxIndex: box, previousActor: previous, nextActor: next,
            links: links, properties: properties, details: details, span: span, descriptionSpan: descriptionSpan,
            declarations: declarations.toArray())
    }
}

internal class SequenceBoxRecord {
    let name: ?String
    let fill: String
    let wrap: Bool
    var span: MermaidSourceSpan
    let actors = ArrayList<Int64>()
    SequenceBoxRecord(name: ?String, fill: String, wrap: Bool, span: MermaidSourceSpan) {
        this.name = name
        this.fill = fill
        this.wrap = wrap
        this.span = span
    }
}

internal class SequenceFrameRecord {
    let control: Int64
    let event: Int64
    let kind: SequenceControlKind
    let parent: ?Int64
    let text: SequenceGrammarText
    let span: MermaidSourceSpan
    let depth: Int64
    let branches = ArrayList<SequenceControlBranch>();
    let dividers = ArrayList<Int64>()
    var branchText: SequenceGrammarText
    var branchStart: Int64
    SequenceFrameRecord(control: Int64, event: Int64, kind: SequenceControlKind, parent: ?Int64,
        text: SequenceGrammarText, span: MermaidSourceSpan, depth: Int64) {
        this.control = control
        this.event = event
        this.kind = kind
        this.parent = parent
        this.text = text
        this.span = span
        this.depth = depth
        branchText = text
        branchStart = event + 1
    }
}

internal class SequenceDBBuilder {
    var context: MermaidSourceContext
    let actors = ArrayList<SequenceActorRecord>();
    let actorIndex = HashMap<String, Int64>()
    let boxes = ArrayList<SequenceBoxRecord>();
    var currentBox: ?Int64 = None;
    var previousActor: ?String = None
    let messages = ArrayList<SequenceMessage>();
    let notes = ArrayList<SequenceNote>()
    let events = ArrayList<SequenceEvent>();
    let controls = ArrayList<SequenceControl>()
    let frames = ArrayList<SequenceFrameRecord>();
    let activations = HashMap<String, ArrayList<Int64>>()
    let diagnostics = ArrayList<MermaidDiagnostic>()
    var sourceNumbering = false;
    var number = 1.0;
    var numberStep = 1.0
    var signalCount: Int64 = 0;
    var pendingCreate: ?Int64 = None;
    var pendingDestroy: ?Int64 = None
    let autoWrap: Bool
    let configNumbers: Bool
    var failed = false
    SequenceDBBuilder(context: MermaidSourceContext) {
        this.context = context
        let config = context.config
        autoWrap = mermaidSequenceAutoWrap(config)
        configNumbers = config.sequence.showSequenceNumbers ?? false
    }
    func diagnostic(code: String, message: String, span: MermaidSourceSpan, error!: Bool = true): Unit {
        diagnostics.add(MermaidDiagnostic(code, message, span, if (error) {
            MermaidDiagnosticSeverity.Error
        } else {
            MermaidDiagnosticSeverity.Warning
        }))
        if (error) {
            failed = true
        }
    }
    func findActor(actor: SequenceGrammarActor): ?Int64 {
        return actorIndex.get(actor.wireId)
    }
    func actorName(actor: SequenceGrammarActor): String {
        if (let Some(index) <- findActor(actor)) {
            return actors[index].id
        };
        return actor.id
    }
    func addActor(actor: SequenceGrammarActor, create!: Bool = false): Unit {
        let oldIndex = findActor(actor)
        if (create && oldIndex.isSome()) {
            diagnostic("sequence.create.duplicate",
                "An actor ID cannot be created more than once, including after destruction", actor.span);
            return
        }
        var typeValue = SequencePropertyValue.Text(
            actor.draw.map({value => sequenceParticipantTypeName(value)}) ?? "participant")
        let description = actor.description
        var aliasValue: ?SequencePropertyValue = None<SequencePropertyValue>
        if (let Some(config) <- actor.config) {
            let input = if (config.contains("\n")) {
                config + "\n"
            } else {
                "{\n" + config + "\n}"
            }
            let reader = MermaidYamlReader(input);
            let value = reader.parse()
            if (let Some(error) <- reader.error) {
                diagnostic("sequence.actor.yaml", error.message, actor.configSpan ?? actor.span);
                return
            }
            try {
                if (let Some(raw) <- value.fields.get("type")) {
                    let literal = sequenceInputLiteral(raw)
                    if (match (literal) {
                        case SequencePropertyValue.Null => false;
                        case _ => true
                    }) {
                        typeValue = literal
                    }
                }
                if (let Some(alias) <- value.fields.get("alias")) {
                    if (mermaidInputTruthy(alias) && (description.isNone() || description.getOrThrow().text == actor
                        .wireId)) {
                        aliasValue = Some(sequenceInputLiteral(alias))
                    }
                }
            } catch (error: Exception) {
                diagnostic("sequence.actor.metadata", error.message, actor.configSpan ?? actor.span);
                return
            }
        }
        var box = currentBox
        if (let Some(index) <- oldIndex) {
            let old = actors[index]
            if (let Some(current) <- currentBox) {
                if (let Some(assigned) <- old.box) {
                    if (current != assigned) {
                        diagnostic("sequence.box.duplicate", "A participant can only belong to one box", actor.span);
                        return
                    }
                }
            }
            box = old.box ?? currentBox
            old.box = box
            old.declarations.add(actor.span)
            // Exact DB early return: implicit/no-description references retain type,
            // links/properties and prev/next; an explicit alias really replaces them.
            if (description.isNone() && aliasValue.isNone()) {
                return
            }
        }
        let record = SequenceActorRecord(actor)
        record.typeValue = typeValue
        record.wrap = autoWrap
        record.box = box
        record.previous = if (let Some(previous) <- previousActor) {
            if (let Some(index) <- actorIndex.get(previous)) {
                Some(actors[index].id)
            } else {
                None<String>
            }
        } else {
            None<String>
        }
        if (let Some(text) <- description) {
            record.descriptionValue = SequencePropertyValue.Text(text.text)
            record.descriptionSpan = text.span
            record.wrap = text.wrap ?? autoWrap
        }
        if (let Some(literal) <- aliasValue) {
            record.descriptionValue = literal
            record.descriptionSpan = actor.configSpan ?? actor.span
        }
        if (match (record.descriptionValue) {
            case SequencePropertyValue.Text(_) => false;
            case _ => true
        }) {
            diagnostic("sequence.label.type",
                "Sequence actor alias is a non-text DB value; it cannot be measured as text", record.descriptionSpan,
                error: false)
        }
        if (let Some(index) <- oldIndex) {
            for (span in actors[index].declarations) {
                record.declarations.add(span)
            };
            actors[index] = record
        } else {
            actorIndex[actor.wireId] = actors.size
            actors.add(record);
            record.declarations.add(actor.span)
        }
        if (let Some(previous) <- previousActor) {
            if (let Some(index) <- actorIndex.get(previous)) {
                actors[index].next = Some(actor.id)
            }
        }
        if (let Some(boxIndex) <- currentBox) {
            boxes[boxIndex].actors.add(actorIndex[actor.wireId])
        }
        previousActor = Some(actor.wireId)
    }
    func addMessage(signal: SequenceGrammarSignal): Unit {
        if (let Some(eventIndex) <- pendingCreate) {
            if (events[eventIndex].actor != actorName(signal.to)) {
                diagnostic("sequence.create.receiver", "The next message must target the newly created participant",
                    signal.span);
                return
            }
            associateLifecycle(eventIndex, messages.size);
            pendingCreate = None
        } else if (let Some(eventIndex) <- pendingDestroy) {
            let actor = events[eventIndex].actor
            if (actor != actorName(signal.from) && actor != actorName(signal.to)) {
                diagnostic("sequence.destroy.receiver", "The next message must involve the destroyed participant",
                    signal.span);
                return
            }
            associateLifecycle(eventIndex, messages.size);
            pendingDestroy = None
        }
        let index = messages.size
        messages.add(
            SequenceMessage(actorName(signal.from), actorName(signal.to), signal.text.text, messageType: signal.arrow,
                activateTarget: signal.activate, deactivateSource: signal.deactivate, connection: signal.connection,
                numbering: Some(SequenceNumberingState(number, sourceNumbering || configNumbers)),
                wrap: signal.text.wrap ?? autoWrap, span: signal.span, labelSpan: signal.text.span))
        events.add(
            SequenceEvent(SequenceEventKind.Message, messageIndex: index, signalIndex: Some(signalCount),
                span: signal.span))
        signalCount++;
        number = round((number + numberStep) * 100.0) / 100.0
    }
    func associateLifecycle(index: Int64, message: Int64): Unit {
        let previous = events[index]
        events[index] = SequenceEvent(previous.kind, actor: previous.actor, actorIndex: previous.actorIndex,
            span: previous.span, signalIndex: previous.signalIndex, associatedMessageIndex: Some(message))
    }
    func activation(actor: SequenceGrammarActor, start: Bool, implicit: Bool, span: MermaidSourceSpan): Unit {
        let id = actorName(actor)
        let stack = activations.get(id) ?? ArrayList<Int64>()
        if (!start && stack.isEmpty()) {
            diagnostic("sequence.activation.inactive", "Trying to inactivate an inactive participant (" + id + ")", span);
            return
        }
        var matching: ?Int64 = None
        if (!start) {
            matching = Some(stack.remove(at: stack.size - 1))
        }
        if (findActor(actor).isNone()) {
            diagnostic("sequence.activation.actor", "Activation references an undeclared actor; no actor is invented",
                span, error: false)
        }
        let index = events.size
        events.add(
            SequenceEvent(if (start) {
                SequenceEventKind.Activate
            } else {
                SequenceEventKind.Deactivate
            }, actor: id, actorIndex: findActor(actor), signalIndex: Some(signalCount), span: span,
                matchingEvent: matching, activationDepth: if (start) {
                    stack.size + 1
                } else {
                    stack.size
                }, implicit: implicit, associatedMessageIndex: if (implicit && !messages.isEmpty()) {
                    Some(messages.size - 1)
                } else {
                    None
                }))
        if (start) {
            stack.add(index)
        } else if (let Some(open) <- matching) {
            let old = events[open]
            events[open] = SequenceEvent(old.kind, actor: old.actor, actorIndex: old.actorIndex,
                signalIndex: old.signalIndex, span: old.span, matchingEvent: Some(index),
                activationDepth: old.activationDepth, implicit: old.implicit,
                associatedMessageIndex: old.associatedMessageIndex)
        }
        activations[id] = stack
        signalCount++
    }
    func frameStart(kind: SequenceControlKind, text: SequenceGrammarText, span: MermaidSourceSpan): Unit {
        let parent: ?Int64 = if (frames.isEmpty()) {
            None<Int64>
        } else {
            Some(frames[frames.size - 1].control)
        }
        let frame = SequenceFrameRecord(controls.size, events.size, kind, parent, text, span, frames.size)
        controls.add(
            SequenceControl(kind, text: text.text, depth: frame.depth, wrap: text.wrap ?? autoWrap, span: span,
                parentIndex: parent, startEvent: frame.event))
        events.add(
            SequenceEvent(SequenceEventKind.ControlStart, controlIndex: frame.control, span: span,
                signalIndex: Some(signalCount)))
        frames.add(frame);
        signalCount++
    }
    func frameDivider(kind: SequenceControlKind, text: SequenceGrammarText, span: MermaidSourceSpan): Unit {
        if (frames.isEmpty()) {
            diagnostic("sequence.frame.divider", "Control branch requires an open matching frame", span);
            return
        }
        let frame = frames[frames.size - 1]
        frame
            .branches
            .add(
                SequenceControlBranch(frame.branchText.text, frame.branchStart, events.size,
                    wrap: frame.branchText.wrap ?? autoWrap, span: frame.branchText.span))
        frame.branchText = text
        frame.branchStart = events.size + 1
        frame.dividers.add(controls.size)
        controls.add(
            SequenceControl(kind, text: text.text, depth: frame.depth, wrap: text.wrap ?? autoWrap, span: span,
                parentIndex: Some(frame.control), startEvent: events.size))
        events.add(
            SequenceEvent(SequenceEventKind.ControlDivider, controlIndex: controls.size - 1,
                signalIndex: Some(signalCount), span: span))
        signalCount++
    }
    func frameEnd(kind: SequenceControlKind, span: MermaidSourceSpan): Unit {
        if (frames.isEmpty()) {
            diagnostic("sequence.frame.end", "Control end requires an open matching frame", span);
            return
        }
        let frame = frames.remove(at: frames.size - 1);
        let endControl = controls.size;
        let endEvent = events.size
        frame
            .branches
            .add(
                SequenceControlBranch(frame.branchText.text, frame.branchStart, endEvent,
                    wrap: frame.branchText.wrap ?? autoWrap, span: frame.branchText.span))
        controls[frame.control] = SequenceControl(frame.kind, text: frame.text.text, depth: frame.depth,
            wrap: frame.text.wrap ?? autoWrap, span: MermaidSourceSpan(frame.span.startByte, span.endByte),
            parentIndex: frame.parent, matchingIndex: Some(endControl), startEvent: frame.event, endEvent: endEvent,
            branches: frame.branches.toArray())
        for (index in frame.dividers) {
            let old = controls[index]
            let oldEvent = events[old.startEvent]
            events[old.startEvent] = SequenceEvent(oldEvent.kind, controlIndex: oldEvent.controlIndex,
                signalIndex: oldEvent.signalIndex, span: oldEvent.span, matchingEvent: Some(endEvent))
            controls[index] = SequenceControl(old.kind, text: old.text, depth: old.depth, wrap: old.wrap, span: old.span,
                parentIndex: old.parentIndex, matchingIndex: Some(endControl), startEvent: old.startEvent,
                endEvent: endEvent)
        }
        controls.add(
            SequenceControl(SequenceControlKind.End, depth: frame.depth, span: span, parentIndex: frame.parent,
                matchingIndex: Some(frame.control), startEvent: frame.event, endEvent: endEvent))
        let old = events[frame.event]
        events[frame.event] = SequenceEvent(old.kind, controlIndex: old.controlIndex, span: old.span,
            signalIndex: old.signalIndex, matchingEvent: Some(endEvent))
        events.add(
            SequenceEvent(SequenceEventKind.ControlEnd, controlIndex: endControl, signalIndex: Some(signalCount),
                span: span, matchingEvent: Some(frame.event)));
        signalCount++
    }
    func apply(command: SequenceGrammarCommand): Unit {
        if (failed) {
            return
        }
        match (command) {
            case SequenceGrammarCommand.Participant(actor) => addActor(actor)
            case SequenceGrammarCommand.Create(actor, span) =>
                addActor(actor, create: true)
                if (!failed) {
                    pendingCreate = Some(events.size)
                    events.add(
                        SequenceEvent(SequenceEventKind.Create, actor: actorName(actor), actorIndex: findActor(actor),
                            span: span, signalIndex: Some(signalCount)))
                }
            case SequenceGrammarCommand.Destroy(actor, span) =>
                pendingDestroy = Some(events.size)
                events.add(
                    SequenceEvent(SequenceEventKind.Destroy, actor: actorName(actor), actorIndex: findActor(actor),
                        span: span, signalIndex: Some(signalCount)))
            case SequenceGrammarCommand.Message(signal) => addMessage(signal)
            case SequenceGrammarCommand.Activation(actor, start, implicit, span) => activation(actor, start, implicit,
                span)
            case SequenceGrammarCommand.Central(actor, connection, span) =>
                events.add(
                    SequenceEvent(SequenceEventKind.CentralConnection, actor: actorName(actor),
                        actorIndex: findActor(actor), span: span, signalIndex: Some(signalCount), connection: connection,
                        associatedMessageIndex: if (messages.isEmpty()) {
                            None
                        } else {
                            Some(messages.size - 1)
                        }));
                signalCount++
            case SequenceGrammarCommand.Note(placement, inputActors, text, span) =>
                notes.add(
                    SequenceNote(placement, Array<String>(inputActors.size, {i => actorName(inputActors[i])}), text.text,
                        wrap: text.wrap ?? autoWrap, span: span, labelSpan: text.span))
                events.add(
                    SequenceEvent(SequenceEventKind.Note, noteIndex: notes.size - 1, span: span,
                        signalIndex: Some(signalCount)));
                signalCount++
            case SequenceGrammarCommand.Numbering(directive, span) =>
                sourceNumbering = directive.visible
                if (let Some(value) <- directive.start) {
                    if (value != 0.0) {
                        number = value
                    }
                }
                if (let Some(value) <- directive.step) {
                    if (value != 0.0) {
                        numberStep = value
                    }
                }
                events.add(
                    SequenceEvent(SequenceEventKind.Autonumber, numbering: Some(directive), span: span,
                        signalIndex: Some(signalCount)));
                signalCount++
            case SequenceGrammarCommand.FrameStart(kind, text, span) => frameStart(kind, text, span)
            case SequenceGrammarCommand.FrameDivider(kind, text, span) => frameDivider(kind, text, span)
            case SequenceGrammarCommand.FrameEnd(kind, span) => frameEnd(kind, span)
            case SequenceGrammarCommand.BoxStart(text) =>
                let box = sequenceParseBox(text, autoWrap);
                currentBox = Some(boxes.size)
                boxes.add(box)
            case SequenceGrammarCommand.BoxEnd(span) =>
                if (let Some(index) <- currentBox) {
                    boxes[index].span = MermaidSourceSpan(boxes[index].span.startByte, span.endByte)
                };
                currentBox = None
            case SequenceGrammarCommand.Links(actor, text, single) => addLinks(actor, text, single)
            case SequenceGrammarCommand.Properties(actor, text) => addProperties(actor, text)
            case SequenceGrammarCommand.Details(actor, text) =>
                if (let Some(index) <- findActor(actor)) {
                    actors[index].details.add(SequenceDetailsReference(text.text, span: text.span))
                }
                diagnostic("sequence.details.host",
                    "Actor details retain the DOM element reference; host DOM lookup is not performed", text.span,
                    error: false)
            case SequenceGrammarCommand.Title(text, span) => context = context.withMetadata(
                MermaidMetadata(title: Some(text), titleSpan: Some(span)))
            case SequenceGrammarCommand.AccTitle(text, span) => context = context.withMetadata(
                MermaidMetadata(accTitle: Some(text), accTitleSpan: Some(span)))
            case SequenceGrammarCommand.AccDescription(text, span) => context = context.withMetadata(
                MermaidMetadata(accDescription: Some(mermaidBodyAccDescription(text)), accDescriptionSpan: Some(span)))
            case SequenceGrammarCommand.Ignored(text, span) => diagnostic("sequence.ignored",
                "Ignored lexical token: " + text, span, error: false)
        }
    }
    func addLinks(actor: SequenceGrammarActor, text: SequenceGrammarText, single: Bool): Unit {
        if (let Some(index) <- findActor(actor)) {
            // Actual DB restores these two sanitization entities before JSON.parse.
            let input = text.text.replace("&equals;", "=").replace("&amp;", "&")
            try {
                if (single) {
                    if (let Some(at) <- text.text.indexOf(b'@')) {
                        let label = sequenceTrimJs(input[..max(0, at - 1)])
                        let target = sequenceTrimJs(input[at + 1..])
                        sequenceInsertLink(actors[index], label, target, text.span, diagnostics)
                    }
                } else {
                    match (parseJson(input)) {
                        case JsonValue.JsonObjVal(entries) => for ((name, value) in entries) {
                            if (let Some(target) <- sequenceJsonString(value)) {
                                sequenceInsertLink(actors[index], name, target, text.span, diagnostics)
                            } else {
                                diagnostic("sequence.link.value", "Actor link targets must be strings for static output",
                                    text.span, error: false)
                            }
                        }
                        case _ => diagnostic("sequence.link.json", "Actor links require a JSON object", text.span,
                            error: false)
                    }
                }
            } catch (_: Exception) {
                diagnostic("sequence.link.json", "Malformed actor links metadata was retained in source", text.span,
                    error: false)
            }
        }
    }
    func addProperties(actor: SequenceGrammarActor, text: SequenceGrammarText): Unit {
        if (let Some(index) <- findActor(actor)) {
            try {
                match (parseJson(text.text)) {
                    case JsonValue.JsonObjVal(entries) => for ((name, value) in entries) {
                        sequenceInsertProperty(actors[index], name, value)
                    }
                    case _ => diagnostic("sequence.properties.json", "Actor properties require a JSON object", text.span,
                        error: false)
                }
            } catch (_: Exception) {
                diagnostic("sequence.properties.json", "Malformed actor properties metadata was retained in source",
                    text.span, error: false)
            }
        }
    }
    func finish(): SequenceParseResult {
        let participants = ArrayList<SequenceParticipant>();
        for (actor in actors) {
            participants.add(actor.finish())
        }
        let outputBoxes = ArrayList<SequenceBox>()
        for (box in boxes) {
            outputBoxes.add(SequenceBox(box.name, box.fill, box.actors.toArray(), wrap: box.wrap, span: box.span))
        }
        let diagram = SequenceDiagram(context.body, title: context.metadata.title, autonumber: sourceNumbering,
            participants: participants, messages: messages, notes: notes, controls: controls, events: events,
            boxes: outputBoxes)
        return SequenceParseResult(diagram, context: Some(context.withEdgeCount(messages.size)),
            bodyDiagnostics: diagnostics.toArray())
    }
}

internal func sequenceParticipantTypeName(value: SequenceParticipantType): String {
    return match (value) {
        case SequenceParticipantType.Participant => "participant";
        case SequenceParticipantType.Actor => "actor"
        case SequenceParticipantType.Boundary => "boundary";
        case SequenceParticipantType.Control => "control"
        case SequenceParticipantType.Entity => "entity";
        case SequenceParticipantType.Database => "database"
        case SequenceParticipantType.Collections => "collections";
        case SequenceParticipantType.Queue => "queue"
    }
}

internal func sequenceParticipantType(value: String): SequenceParticipantType {
    return match (value) {
        case "actor" => SequenceParticipantType.Actor;
        case "boundary" => SequenceParticipantType.Boundary
        case "control" => SequenceParticipantType.Control;
        case "entity" => SequenceParticipantType.Entity
        case "database" => SequenceParticipantType.Database;
        case "collections" => SequenceParticipantType.Collections
        case "queue" => SequenceParticipantType.Queue;
        case _ => SequenceParticipantType.Participant
    }
}
