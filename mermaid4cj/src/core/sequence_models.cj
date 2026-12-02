package mermaid4cj.core

import std.collection.ArrayList
import std.math.round

public enum SequenceParticipantType {
    Participant | Actor | Boundary | Control | Entity | Database | Collections | Queue
}

// Closed literal values for explicit actor properties and effective actor alias/type metadata.
// Arrows, event frames, lifecycle and configuration never enter an attribute bag.
public enum SequencePropertyValue {
    Null
    | Text(String)
    | Number(Float64)
    | Flag(Bool)
    | Items(Array<SequencePropertyValue>)
    | Fields(Array<SequenceActorProperty>)
}

public class SequenceActorProperty {
    public SequenceActorProperty(public let name: String, public let value: SequencePropertyValue) {}
}

public class SequenceActorLink {
    public SequenceActorLink(public let label: String, public let target: String,
        public let safeTarget!: ?String = None, public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0)) {}
}

public class SequenceDetailsReference {
    public SequenceDetailsReference(public let target: String,
        public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0)) {}
}

public class SequenceParticipant {
    public let id: String
    // The actual effective DB values. Only these explicit actor literal fields
    // and properties use the closed value enum; core event/shape facts do not.
    public let descriptionValue: SequencePropertyValue
    public let sourceTypeValue: ?SequencePropertyValue
    private let constructorType: SequenceParticipantType
    public SequenceParticipant(id: String, description: String,
        participantType!: SequenceParticipantType = SequenceParticipantType.Participant, sourceType!: ?String = None,
        descriptionValue!: ?SequencePropertyValue = None, sourceTypeValue!: ?SequencePropertyValue = None,
        public let wrap!: Bool = false, public let boxIndex!: ?Int64 = None, public let previousActor!: ?String = None,
        public let nextActor!: ?String = None,
        public let links!: ArrayList<SequenceActorLink> = ArrayList<SequenceActorLink>(),
        public let properties!: ArrayList<SequenceActorProperty> = ArrayList<SequenceActorProperty>(),
        public let details!: ArrayList<SequenceDetailsReference> = ArrayList<SequenceDetailsReference>(),
        public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0),
        public let descriptionSpan!: MermaidSourceSpan = MermaidSourceSpan(0, 0),
        public let declarations!: Array<MermaidSourceSpan> = []) {
        this.id = id
        this.constructorType = participantType
        this.descriptionValue = descriptionValue ?? SequencePropertyValue.Text(description)
        this.sourceTypeValue = sourceTypeValue ?? sourceType.map({value => SequencePropertyValue.Text(value)})
    }
    public prop descriptionText: ?String {
        get() {
            return match (descriptionValue) {
                case SequencePropertyValue.Text(value) => Some(value)
                case _ => None<String>
            }
        }
    }
    public prop description: String {
        get() {
            if (let Some(value) <- descriptionText) {
                return value
            }
            throw IllegalStateException(
                "Non-text Sequence actor metadata has no String description; inspect descriptionValue/descriptionText before drawing")
        }
    }
    public prop sourceType: ?String {
        get() {
            if (let Some(SequencePropertyValue.Text(value)) <- sourceTypeValue) {
                return Some(value)
            }
            return None<String>
        }
    }
    public prop participantType: SequenceParticipantType {
        get() {
            if (let Some(value) <- sourceTypeValue) {
                return match (value) {
                    case SequencePropertyValue.Text(name) => match (name) {
                        case "actor" => SequenceParticipantType.Actor
                        case "boundary" => SequenceParticipantType.Boundary
                        case "control" => SequenceParticipantType.Control
                        case "entity" => SequenceParticipantType.Entity
                        case "database" => SequenceParticipantType.Database
                        case "collections" => SequenceParticipantType.Collections
                        case "queue" => SequenceParticipantType.Queue
                        case _ => SequenceParticipantType.Participant
                    }
                    case _ => SequenceParticipantType.Participant
                }
            }
            return constructorType
        }
    }
}

public enum SequenceMessageType {
    Solid
    | Dotted
    | SolidOpen
    | DottedOpen
    | SolidCross
    | DottedCross
    | SolidPoint
    | DottedPoint
    | BidirectionalSolid
    | BidirectionalDotted
    | SolidTop
    | SolidBottom
    | StickTop
    | StickBottom
    | SolidTopReverse
    | SolidBottomReverse
    | StickTopReverse
    | StickBottomReverse
    | SolidTopDotted
    | SolidBottomDotted
    | StickTopDotted
    | StickBottomDotted
    | SolidTopReverseDotted
    | SolidBottomReverseDotted
    | StickTopReverseDotted
    | StickBottomReverseDotted
}

public enum SequenceCentralConnection {
    NoConnection | Target | Source | Dual
}

// JS Number semantics: finite Float64 approximation or positive infinity are valid.
// This is a per-message fact, never reconstructed from a final diagram-wide Bool.
public class SequenceNumberingState {
    public SequenceNumberingState(public let value: Float64, public let visible: Bool) {}
}

public class SequenceNumberingDirective {
    public SequenceNumberingDirective(public let visible: Bool, public let start!: ?Float64 = None,
        public let step!: ?Float64 = None) {}
}

public class SequenceMessage {
    public SequenceMessage(public let source: String, public let target: String, public let text: String,
        public let messageType!: SequenceMessageType = SequenceMessageType.Solid,
        public let activateTarget!: Bool = false, public let deactivateSource!: Bool = false,
        public let connection!: SequenceCentralConnection = SequenceCentralConnection.NoConnection,
        public let numbering!: ?SequenceNumberingState = None, public let wrap!: Bool = false,
        public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0),
        public let labelSpan!: MermaidSourceSpan = MermaidSourceSpan(0, 0)) {}
    public prop number: ?Float64 {
        get() {
            if (let Some(state) <- numbering) {
                if (state.visible) {
                    return Some(state.value)
                }
            }
            return None
        }
    }
}

public enum SequenceNotePlacement {
    LeftOf | RightOf | Over
}

public class SequenceNote {
    public SequenceNote(public let placement: SequenceNotePlacement, public let actors: Array<String>,
        public let text: String, public let wrap!: Bool = false,
        public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0),
        public let labelSpan!: MermaidSourceSpan = MermaidSourceSpan(0, 0)) {}
}

public enum SequenceEventKind {
    Message
    | Note
    | Activate
    | Deactivate
    | ControlStart
    | ControlDivider
    | ControlEnd
    | Autonumber
    | Create
    | Destroy
    | CentralConnection
}

public enum SequenceControlKind {
    Alt | Opt | Loop | Par | Critical | Break | Rect | Else | And | End | ParOver | Option
}

public class SequenceControlBranch {
    // Half-open body event range. Divider headers have their own source span.
    public SequenceControlBranch(public let text: String, public let startEvent: Int64, public let endEvent: Int64,
        public let wrap!: Bool = false, public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0)) {}
}

public class SequenceControl {
    public SequenceControl(public let kind: SequenceControlKind, public let text!: String = "",
        public let depth!: Int64 = 0, public let wrap!: Bool = false,
        public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0), public let parentIndex!: ?Int64 = None,
        public let matchingIndex!: ?Int64 = None, public let startEvent!: Int64 = -1, public let endEvent!: Int64 = -1,
        public let branches!: Array<SequenceControlBranch> = []) {}
}

public class SequenceEvent {
    public SequenceEvent(public let kind: SequenceEventKind, public let messageIndex!: Int64 = -1,
        public let noteIndex!: Int64 = -1, public let controlIndex!: Int64 = -1, public let actor!: String = "",
        public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0), public let signalIndex!: ?Int64 = None,
        public let actorIndex!: ?Int64 = None, public let matchingEvent!: ?Int64 = None,
        public let activationDepth!: Int64 = 0, public let implicit!: Bool = false,
        public let numbering!: ?SequenceNumberingDirective = None,
        public let connection!: SequenceCentralConnection = SequenceCentralConnection.NoConnection,
        public let associatedMessageIndex!: ?Int64 = None) {}
}

public class SequenceBox {
    public SequenceBox(public let name: ?String, public let fill: String, public let participantIndices: Array<Int64>,
        public let wrap!: Bool = false, public let span!: MermaidSourceSpan = MermaidSourceSpan(0, 0)) {}
}

public class SequenceLegacyNumberingProjection {
    public SequenceLegacyNumberingProjection(public let start: Int64, public let step: Int64) {}
}

internal func sequenceLegacyHundredths(value: Float64): ?Int64 {
    let scaled = round(value * 100.0)
    if (scaled.isNaN() || scaled.isInf() || scaled < 0.0 || scaled >= 9223372036854775808.0) {
        return None
    }
    return Some(Int64(scaled))
}

public class SequenceDiagram {
    public let source: String
    private let constructorStart: Int64
    private let constructorStep: Int64
    public SequenceDiagram(
        source: String,
        autonumberStart!: Int64 = 100,
        autonumberStep!: Int64 = 100,
        public let title!: ?String = None,
        // Legacy constructor facts; the canonical event/message numbering is Float64.
        public let autonumber!: Bool = false,
        public let participants!: ArrayList<SequenceParticipant> = ArrayList<SequenceParticipant>(),
        public let messages!: ArrayList<SequenceMessage> = ArrayList<SequenceMessage>(),
        public let notes!: ArrayList<SequenceNote> = ArrayList<SequenceNote>(),
        public let controls!: ArrayList<SequenceControl> = ArrayList<SequenceControl>(),
        public let events!: ArrayList<SequenceEvent> = ArrayList<SequenceEvent>(),
        public let boxes!: ArrayList<SequenceBox> = ArrayList<SequenceBox>()
    ) {
        this.source = source
        constructorStart = autonumberStart
        constructorStep = autonumberStep
    }
    // Derived, not a stored compatibility flag or another numbering model.
    public prop legacyNumbering: ?SequenceLegacyNumberingProjection {
        get() {
            var start = constructorStart;
            var step = constructorStep
            for (event in events) {
                if (let Some(directive) <- event.numbering) {
                    if (let Some(value) <- directive.start) {
                        if (value != 0.0) {
                            if (let Some(legacy) <- sequenceLegacyHundredths(value)) {
                                start = legacy
                            } else {
                                return None
                            }
                        }
                    }
                    if (let Some(value) <- directive.step) {
                        if (value != 0.0) {
                            if (let Some(legacy) <- sequenceLegacyHundredths(value)) {
                                step = legacy
                            } else {
                                return None
                            }
                        }
                    }
                }
            }
            for (message in messages) {
                if (let Some(state) <- message.numbering) {
                    if (sequenceLegacyHundredths(state.value).isNone()) {
                        return None
                    }
                }
            }
            return Some(SequenceLegacyNumberingProjection(start, step))
        }
    }
    public prop legacyAutonumberStart: ?Int64 {
        get() {
            if (let Some(projection) <- legacyNumbering) {
                return Some(projection.start)
            };
            return None
        }
    }
    public prop legacyAutonumberStep: ?Int64 {
        get() {
            if (let Some(projection) <- legacyNumbering) {
                return Some(projection.step)
            };
            return None
        }
    }
    public prop autonumberStart: Int64 {
        get() {
            if (let Some(value) <- legacyAutonumberStart) {
                return value
            }
            throw IllegalStateException(
                "Sequence Float64 numbering has no Int64 hundredths projection; use message.numbering or legacyAutonumberStart")
        }
    }
    public prop autonumberStep: Int64 {
        get() {
            if (let Some(value) <- legacyAutonumberStep) {
                return value
            }
            throw IllegalStateException(
                "Sequence Float64 numbering has no Int64 hundredths projection; use message.numbering or legacyAutonumberStep")
        }
    }
    // Rebinding source metadata must not reconstruct only the old field subset.
    public func withSource(source: String, titleFallback!: ?String = None): SequenceDiagram {
        return SequenceDiagram(source, title: title ?? titleFallback, autonumber: autonumber,
            autonumberStart: constructorStart, autonumberStep: constructorStep, participants: participants,
            messages: messages, notes: notes, controls: controls, events: events, boxes: boxes)
    }
}

// Diagram.fromText clears the DB before sequenceDiagram.init. That init promotes
// only truthy root.wrap to sequence.wrap; false does not cancel an enabled family value.
protected func mermaidSequenceAutoWrap(config: MermaidConfig): Bool {
    return (config.wrap ?? false) || (config.sequence.wrap ?? false)
}

public class SequenceParseResult {
    public let diagram: SequenceDiagram
    public let diagnostics: Array<String>
    public let context: MermaidSourceContext
    // False only when shared preparation prevented any grammar attempt. Manual results default true.
    protected let bodyParsed: Bool
    private let bodyMessages: Array<MermaidDiagnostic>
    private let legacyCount: Int64
    public SequenceParseResult(diagram: SequenceDiagram, diagnostics!: Array<String> = [],
        context!: ?MermaidSourceContext = None, bodyDiagnostics!: Array<MermaidDiagnostic> = [],
        bodyParsed!: Bool = true) {
        this.diagram = diagram
        this.bodyParsed = bodyParsed
        legacyCount = diagnostics.size
        bodyMessages = bodyDiagnostics.clone()
        let display = ArrayList<String>();
        for (message in diagnostics) {
            display.add(message)
        }
        for (message in bodyMessages) {
            if (match (message.severity) {
                case MermaidDiagnosticSeverity.Error => true;
                case _ => false
            }) {
                var found = false;
                for (previous in display) {
                    if (previous == message.message) {
                        found = true
                        break
                    }
                }
                if (!found) {
                    display.add(message.message)
                }
            }
        }
        this.diagnostics = display.toArray()
        let prepared = context ?? mermaidBodyContext(diagram.source)
        let merged = ArrayList<MermaidDiagnostic>();
        for (message in prepared.diagnostics) {
            merged.add(message)
        }
        for (message in bodyMessages) {
            var found = false
            for (previous in merged) {
                if (previous.code == message.code && previous.message == message.message && previous.span.startByte == message
                    .span
                    .startByte && previous.span.endByte == message.span.endByte && sequenceSameSeverity(
                    previous.severity, message.severity)) {
                    found = true
                    break
                }
            }
            if (!found) {
                merged.add(message)
            }
        }
        this.context = if (bodyMessages.isEmpty()) {
            prepared
        } else {
            prepared.withDiagnostics(merged.toArray())
        }
    }
    private func legacyInputMessages(): Array<String> {
        return Array<String>(legacyCount, {i => diagnostics[i]})
    }
    public prop autoWrap: Bool {
        get() {
            return mermaidSequenceAutoWrap(context.config)
        }
    }
    public func hasErrors(): Bool {
        return !diagnostics.isEmpty() || context.hasErrors()
    }
    public prop structuredDiagnostics: Array<MermaidDiagnostic> {
        get() {
            let merged = ArrayList<MermaidDiagnostic>()
            for (message in mermaidParserDiagnostics(context, legacyInputMessages())) {
                var found = false
                for (previous in merged) {
                    if (previous.code == message.code && previous.message == message.message &&
                        previous.span.startByte == message.span.startByte && previous.span.endByte == message
                        .span
                        .endByte && sequenceSameSeverity(previous.severity, message.severity)) {
                        found = true
                        break
                    }
                }
                if (!found) {
                    merged.add(message)
                }
            }
            return merged.toArray()
        }
    }
    public func rebind(context: MermaidSourceContext): SequenceParseResult {
        let rebound = context.withMetadata(this.context.metadata).withEdgeCount(diagram.messages.size)
        return SequenceParseResult(diagram.withSource(rebound.body, titleFallback: rebound.metadata.title),
            diagnostics: legacyInputMessages(), context: Some(rebound), bodyDiagnostics: bodyMessages,
            bodyParsed: bodyParsed)
    }
}

internal func sequenceSameSeverity(a: MermaidDiagnosticSeverity, b: MermaidDiagnosticSeverity): Bool {
    return match (a) {
        case MermaidDiagnosticSeverity.Error => match (b) {
            case MermaidDiagnosticSeverity.Error => true;
            case _ => false
        }
        case MermaidDiagnosticSeverity.Warning => match (b) {
            case MermaidDiagnosticSeverity.Warning => true;
            case _ => false
        }
    }
}
