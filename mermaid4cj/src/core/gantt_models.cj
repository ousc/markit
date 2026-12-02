package mermaid4cj.core

import std.collection.ArrayList

public enum GanttStartSpec {
    PreviousEnd(?String) | Explicit(String)
}

public class GanttCallback {
    public GanttCallback(public let name: String, public let arguments: Array<String>, public let rawArguments: ?String,
        public let sourceSpan!: ?MermaidSourceSpan = None) {}
}

// One canonical task retains author schedule and the compiled millisecond result.
public class GanttTask {
    private var fallbackStartMinutes: ?Int64
    private var fallbackEndMinutes: ?Int64
    public var scheduledStart: ?Int64 = None
    public var scheduledEnd: ?Int64 = None
    public var processed: Bool = false
    public var manualEndTime: Bool = false
    public var renderEndTime: ?Int64 = None
    public var href: ?String = None
    public let callbacks = ArrayList<GanttCallback>()
    public let classes = ArrayList<String>()
    public let label: String
    public let section: String
    public let id: String
    public let order: Int64
    public let done: Bool
    public let active: Bool
    public let crit: Bool
    public let milestone: Bool
    public let vert: Bool
    public let rawLabel: String
    public let rawData: String
    public let startSpec: GanttStartSpec
    public let endData: String
    public let previousTaskId: ?String
    public let sourceSpan: ?MermaidSourceSpan
    public let syntaxValid: Bool
    public let sectionSourceSpan: ?MermaidSourceSpan
    public GanttTask(
        label: String,
        section: String,
        id: String,
        start: Int64,
        end: Int64,
        order: Int64,
        done!: Bool = false,
        active!: Bool = false,
        crit!: Bool = false,
        milestone!: Bool = false,
        vert!: Bool = false,
        rawLabel!: String = "",
        rawData!: String = "",
        startSpec!: GanttStartSpec = GanttStartSpec.Explicit(""),
        endData!: String = "",
        previousTaskId!: ?String = None,
        sourceSpan!: ?MermaidSourceSpan = None,
        syntaxValid!: Bool = true,
        sectionSourceSpan!: ?MermaidSourceSpan = None
    ) {
        this.fallbackStartMinutes = Some(start)
        this.fallbackEndMinutes = Some(end)
        this.label = label
        this.section = section
        this.id = id
        this.order = order
        this.done = done
        this.active = active
        this.crit = crit
        this.milestone = milestone
        this.vert = vert
        this.rawLabel = rawLabel
        this.rawData = rawData
        this.startSpec = startSpec
        this.endData = endData
        this.previousTaskId = previousTaskId
        this.sourceSpan = sourceSpan
        this.syntaxValid = syntaxValid
        this.sectionSourceSpan = sectionSourceSpan
    }
    // Legacy minute projections; exact scheduling and sub-minute durations use scheduledStart/End.
    public prop legacyStart: ?Int64 {
        get() {
            return if (let Some(value) <- scheduledStart) {
                Some(value / 60000)
            } else {
                fallbackStartMinutes
            }
        }
    }
    public prop start: Int64 {
        get() {
            if (let Some(value) <- legacyStart) {
                return value
            };
            throw IllegalStateException("Gantt start has no finite scheduled date for the legacy minute view")
        }
    }
    public prop legacyEnd: ?Int64 {
        get() {
            return if (let Some(value) <- scheduledEnd) {
                Some(value / 60000)
            } else {
                fallbackEndMinutes
            }
        }
    }
    public prop end: Int64 {
        get() {
            if (let Some(value) <- legacyEnd) {
                return value
            };
            throw IllegalStateException("Gantt end has no finite scheduled date for the legacy minute view")
        }
    }
    protected func useResolvedSchedule(): Unit {
        fallbackStartMinutes = None
        fallbackEndMinutes = None
    }
    public prop callbackName: ?String {
        get() {
            return if (callbacks.isEmpty()) {
                None<String>
            } else {
                Some(callbacks[callbacks.size - 1].name)
            }
        }
    }
    public prop callbackArgs: Array<String> {
        get() {
            return if (callbacks.isEmpty()) {
                []
            } else {
                callbacks[callbacks.size - 1].arguments.clone()
            }
        }
    }
    public prop callbackArgsSource: ?String {
        get() {
            return if (callbacks.isEmpty()) {
                None<String>
            } else {
                callbacks[callbacks.size - 1].rawArguments
            }
        }
    }
    public prop doneValue: ?Bool {
        get() {
            return if (done) {
                Some(true)
            } else {
                None<Bool>
            }
        }
    }
    public prop activeValue: ?Bool {
        get() {
            return if (active) {
                Some(true)
            } else {
                None<Bool>
            }
        }
    }
    public prop critValue: ?Bool {
        get() {
            return if (crit) {
                Some(true)
            } else {
                None<Bool>
            }
        }
    }
    public prop milestoneValue: ?Bool {
        get() {
            return if (milestone) {
                Some(true)
            } else {
                None<Bool>
            }
        }
    }
    public prop vertValue: ?Bool {
        get() {
            return if (vert) {
                Some(true)
            } else {
                None<Bool>
            }
        }
    }
}

public class GanttDiagram {
    public GanttDiagram(
        public let source: String,
        public let title!: ?String = None,
        public let dateFormat!: String = "YYYY-MM-DD",
        public let axisFormat!: String = "",
        public let tickInterval!: String = "",
        public let weekday!: String = "sunday",
        public let todayMarker!: String = "",
        public let inclusiveEndDates!: Bool = false,
        public let excludes!: Array<String> = [],
        public let sections!: Array<String> = [],
        public let tasks!: ArrayList<GanttTask> = ArrayList<GanttTask>(),
        public let includes!: Array<String> = [],
        public let weekend!: String = "saturday",
        public let topAxis!: Bool = false,
        public let displayMode!: String = "",
        public let usesRequestClock!: Bool = false,
        public let usesRequestTimeZone!: Bool = false,
        // None: caller-owned/unknown declaration history;Some(false): parsed
        // body materialized no weekday directive;Some(true): a directive ran.
        public let weekdayDeclared!: ?Bool = None,
        public let weekdaySourceSpan!: ?MermaidSourceSpan = None,
        public let todayMarkerSourceSpan!: ?MermaidSourceSpan = None,
        public let titleSourceSpan!: ?MermaidSourceSpan = None
    ) {}
}

public class GanttParseResult {
    public let diagram: GanttDiagram
    public let diagnostics: Array<String>
    public let context: MermaidSourceContext
    // False only when shared preparation prevented any grammar attempt. Manual results default true.
    protected let bodyParsed: Bool
    private let bodyMessages: Array<MermaidDiagnostic>
    private let legacyCount: Int64
    public GanttParseResult(diagram: GanttDiagram, diagnostics!: Array<String> = [],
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
                    .startByte && previous.span.endByte == message.span.endByte && ganttSameSeverity(previous.severity,
                    message.severity)) {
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
                        .endByte && ganttSameSeverity(previous.severity, message.severity)) {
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
    public func rebind(context: MermaidSourceContext): GanttParseResult {
        let rebound = context.withMetadata(this.context.metadata).withEdgeCount(0)
        return GanttParseResult(diagram, diagnostics: legacyInputMessages(), context: Some(rebound),
            bodyDiagnostics: bodyMessages, bodyParsed: bodyParsed)
    }
}

internal func ganttSameSeverity(a: MermaidDiagnosticSeverity, b: MermaidDiagnosticSeverity): Bool {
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
