package mermaid4cj.parser

import std.collection.{ArrayList, HashMap, HashSet}
import std.unicode.*
import mermaid4cj.core.*

internal func ganttDropUnits(text: String, units: Int64): String {
    var point: Int64 = 0;
    var count: Int64 = 0
    while (point < text.size && count < units) {
        let end = ganttNextScalar(text, point);
        count += if (end - point == 4) {
            2
        } else {
            1
        };
        point = end
    }
    return text[point..]
}

internal class GanttDbBuilder {
    let context: MermaidSourceContext
    let calendar: GanttCalendar
    let tasks = ArrayList<GanttTask>()
    let sections = ArrayList<String>()
    let includes = ArrayList<String>()
    let excludes = ArrayList<String>()
    let index = HashMap<String, GanttTask>()
    let diagnostics = ArrayList<MermaidDiagnostic>()
    let terminalFailures = HashSet<Int64>()
    let invalidStarts = HashSet<Int64>()
    let invalidEnds = HashSet<Int64>()
    var metadata = MermaidMetadata()
    var title: ?String = None
    var dateFormat = ""
    var axisFormat = ""
    var tickInterval = ""
    var todayMarker = ""
    var todayMarkerSourceSpan: ?MermaidSourceSpan = None
    var sectionSourceSpan: ?MermaidSourceSpan = None
    var weekday = "sunday"
    var weekdaySourceSpan: ?MermaidSourceSpan = None
    var weekend = "saturday"
    var topAxis = false
    var inclusive = false
    var section = ""
    var sequence: Int64 = 0
    var generated: Int64 = 0
    var previous: ?String = None
    var usedFallbackClock = false
    var selectedInvalidDate = false
    GanttDbBuilder(context: MermaidSourceContext) {
        this.context = context
        calendar = GanttCalendar(context.nowMillis, context.timeZone)
    }
    func diagnostic(code: String, message: String, span: MermaidSourceSpan, error: Bool): Unit {
        for (item in diagnostics) {
            if (item.code == code && item.message == message && item.span.startByte == span.startByte &&
                item.span.endByte == span.endByte && (match (item.severity) {
                case MermaidDiagnosticSeverity.Warning => !error
                case _ => error
            })) {
                return
            }
        }
        diagnostics.add(MermaidDiagnostic(code, message, span, if (error) {
            MermaidDiagnosticSeverity.Error
        } else {
            MermaidDiagnosticSeverity.Warning
        }))
    }
    func mergeTokens(output: ArrayList<String>, value: String): Unit {
        var token = ""
        for (rune in (value.toLower() + " ").runes()) {
            if (rune == r',' || ganttJsSpace(rune)) {
                if (!token.isEmpty()) {
                    var exists = false;
                    for (previous in output) {
                        if (previous == token) {
                            exists = true
                        }
                    };
                    if (!exists) {
                        output.add(token)
                    };
                    token = ""
                }
            } else {
                token += rune.toString()
            }
        }
    }
    func reduce(rule: Int64, cells: Array<GanttGrammarCell>, span: MermaidSourceSpan): Unit {
        let text = if (cells.size > 0) {
            cells[cells.size - 1].text
        } else {
            ""
        }
        if (rule >= 8 && rule <= 14) {
            weekdaySourceSpan = Some(span)
        }
        match (rule) {
            case 8 => weekday = "monday"
            case 9 => weekday = "tuesday"
            case 10 => weekday = "wednesday"
            case 11 => weekday = "thursday"
            case 12 => weekday = "friday"
            case 13 => weekday = "saturday"
            case 14 => weekday = "sunday"
            case 15 => weekend = "friday"
            case 16 => weekend = "saturday"
            case 17 => dateFormat = ganttDropUnits(text, 11)
            case 18 => inclusive = true
            case 19 => topAxis = true
            case 20 => axisFormat = ganttDropUnits(text, 11)
            case 21 => tickInterval = ganttDropUnits(text, 13)
            case 22 => mergeTokens(excludes, ganttDropUnits(text, 9))
            case 23 => mergeTokens(includes, ganttDropUnits(text, 9))
            case 24 =>
                todayMarker = ganttDropUnits(text, 12)
                todayMarkerSourceSpan = Some(span)
            case 27 =>
                title = Some(ganttDropUnits(text, 6))
                metadata = MermaidMetadata(title: title, titleSpan: Some(span), accTitle: metadata.accTitle,
                    accTitleSpan: metadata.accTitleSpan, accDescription: metadata.accDescription,
                    accDescriptionSpan: metadata.accDescriptionSpan)
            case 28 => metadata = MermaidMetadata(title: metadata.title, titleSpan: metadata.titleSpan,
                accTitle: Some(ganttTrimJs(text)), accTitleSpan: Some(span), accDescription: metadata.accDescription,
                accDescriptionSpan: metadata.accDescriptionSpan)
            case 29 | 30 => metadata = MermaidMetadata(title: metadata.title, titleSpan: metadata.titleSpan,
                accTitle: metadata.accTitle, accTitleSpan: metadata.accTitleSpan,
                accDescription: Some(mermaidBodyAccDescription(ganttTrimJs(text))), accDescriptionSpan: Some(span))
            case 31 =>
                section = ganttDropUnits(text, 8)
                sectionSourceSpan = Some(span)
                sections.add(section)
            case 33 => addTask(cells[0].text, cells[1].text, span)
            case 34 => click(cells[0].text, Some(cells[1].text), None<String>, None<String>, span)
            case 35 => click(cells[0].text, Some(cells[1].text), Some(cells[2].text), None<String>, span)
            case 36 => click(cells[0].text, Some(cells[1].text), None<String>, Some(cells[2].text), span)
            case 37 => click(cells[0].text, Some(cells[1].text), Some(cells[2].text), Some(cells[3].text), span)
            case 38 => click(cells[0].text, Some(cells[2].text), None<String>, Some(cells[1].text), span)
            case 39 => click(cells[0].text, Some(cells[2].text), Some(cells[3].text), Some(cells[1].text), span)
            case 40 => click(cells[0].text, None<String>, None<String>, Some(cells[1].text), span)
            case _ => ()
        }
    }
    func addTask(rawLabel: String, data: String, span: MermaidSourceSpan): Unit {
        let fields = ArrayList<String>();
        let schedule = data[1..data.indexOf("%%").getOrDefault({=> data.size})]
        for (part in schedule.split(",", removeEmpty: false)) {
            fields.add(part)
        }
        var done = false;
        var active = false;
        var crit = false;
        var milestone = false;
        var vert = false
        while (fields.size > 0) {
            let tag = ganttTrimJs(fields[0]);
            var matched = true
            match (tag) {
                case "done" => done = true
                case "active" => active = true
                case "crit" => crit = true
                case "milestone" => milestone = true
                case "vert" => vert = true
                case _ => matched = false
            }
            if (!matched) {
                break
            };
            fields.remove(at: 0)
        }
        let valid = fields.size >= 1 && fields.size <= 3
        if (!valid) {
            diagnostic("gantt.task.fields", "A Gantt task requires one, two or three schedule fields", span, true)
        }
        var id = "";
        var spec = GanttStartSpec.PreviousEnd(previous);
        var endData = ""
        if (fields.size == 3) {
            id = ganttTrimJs(fields[0])
            spec = GanttStartSpec.Explicit(ganttTrimJs(fields[1]))
            endData = ganttTrimJs(fields[2])
        } else if (valid) {
            generated++;
            id = "task${generated}"
            if (fields.size == 2) {
                spec = GanttStartSpec.Explicit(ganttTrimJs(fields[0]))
                endData = ganttTrimJs(fields[1])
            } else if (fields.size == 1) {
                endData = ganttTrimJs(fields[0])
            }
        }
        let order = if (vert) {
            -1
        } else {
            sequence
        };
        if (!vert) {
            sequence++
        }
        let task = GanttTask(ganttTrimJs(rawLabel), section, id, 0, 0, order, done: done, active: active, crit: crit,
            milestone: milestone, vert: vert, rawLabel: rawLabel, rawData: data, startSpec: spec, endData: endData,
            previousTaskId: previous, sourceSpan: Some(span), syntaxValid: valid, sectionSourceSpan: sectionSourceSpan)
        // Disable legacy constructor slots before publishing a source-scheduled task.
        task.useResolvedSchedule()
        tasks.add(task);
        if (valid) {
            index[id] = task
            previous = Some(id)
        } else {
            previous = None
        }
    }
    func click(ids: String, name: ?String, args: ?String, href: ?String, span: MermaidSourceSpan): Unit {
        for (id in ids.split(",", removeEmpty: false)) {
            if (let Some(task) <- index.get(id)) {
                if (name.isSome()) {
                    task.classes.add("clickable")
                };
                if (href.isSome()) {
                    task.classes.add("clickable")
                }
                if (let Some(value) <- href) {
                    if (let Some(safe) <- mermaidSafeHref(value)) {
                        task.href = Some(safe)
                    } else {
                        task.href = None
                        diagnostic("gantt.link.unsafe", "Unsafe Gantt link was omitted", span, false)
                    }
                }
                if (let Some(value) <- name) {
                    task.callbacks.add(GanttCallback(value, callbackArguments(args, id), args, sourceSpan: Some(span)))
                }
            }
        }
    }
    func callbackArguments(args: ?String, id: String): Array<String> {
        if (args.isNone()) {
            return [id]
        };
        let value = args.getOrThrow();
        let result = ArrayList<String>();
        var remainingQuotes: Int64 = 0;
        var start: Int64 = 0
        for (byte in value.toArray()) {
            if (byte == b'"') {
                remainingQuotes++
            }
        }
        for (i in 0..value.size) {
            if (value[i] == b'"') {
                remainingQuotes--
            } else if (value[i] == b',' && remainingQuotes % 2 == 0) {
                result.add(unquote(value[start..i]));
                start = i + 1
            }
        }
        if (!value.isEmpty()) {
            result.add(unquote(value[start..]))
        };
        return if (result.isEmpty()) {
            [id]
        } else {
            result.toArray()
        }
    }
    func unquote(value: String): String {
        let text = ganttTrimJs(value);
        return if (text.size >= 2 && text.startsWith("\"") && text.endsWith("\"")) {
            text[1..text.size - 1]
        } else {
            text
        }
    }
    func references(text: String, prefix: String): ?Array<String> {
        if (!text.startsWith(prefix)) {
            return None
        };
        let value = text[prefix.size..]
        var first: Int64 = 0
        while (first < value.size) {
            let next = ganttNextScalar(value, first);
            if (!ganttJsSpace(value[first..next].toRuneArray()[0])) {
                break
            };
            first = next
        }
        if (first == 0 || first == value.size) {
            return None
        }
        let capture = value[first..]
        var end: Int64 = 0;
        for (byte in capture.toArray()) {
            if ((byte >= b'0' && byte <= b'9') || (byte >= b'a' && byte <= b'z') || (byte >= b'A' && byte <= b'Z') ||
                byte == b'_' || byte == b'-' || byte == b' ') {
                end++
            } else {
                break
            }
        }
        return if (end == 0) {
            None<Array<String>>
        } else {
            Some(capture[0..end].split(" ", removeEmpty: true))
        }
    }
    func referencedDate(ids: Array<String>, after: Bool, task: GanttTask): ?Int64 {
        selectedInvalidDate = false
        var selected: ?Int64 = None;
        var found = false;
        let unknown = ArrayList<String>()
        for (id in ids) {
            if (let Some(other) <- index.get(id)) {
                let value = if (after) {
                    other.scheduledEnd
                } else {
                    other.scheduledStart
                }
                if (!found) {
                    selected = value
                    found = true
                    selectedInvalidDate = (if (after) {
                        invalidEnds.contains(other.sourceSpan.getOrThrow().startByte)
                    } else {
                        invalidStarts.contains(other.sourceSpan.getOrThrow().startByte)
                    })
                } else if (let Some(next) <- value) {
                    if (let Some(old) <- selected) {
                        if ((after && next > old) || (!after && next < old)) {
                            selected = Some(next)
                        }
                    }
                }
            } else {
                unknown.add(id)
            }
        }
        if (!unknown.isEmpty()) {
            diagnostic("gantt.reference.unknown",
                "Unknown Gantt task reference: " + String.join(unknown.toArray(), delimiter: ", "),
                task.sourceSpan.getOrThrow(), false)
        }
        if (found) {
            return selected
        };
        usedFallbackClock = true
        return Some(calendar.today())
    }
    func compileTask(task: GanttTask): Unit {
        let point = task.sourceSpan.getOrThrow().startByte
        if (!task.syntaxValid || terminalFailures.contains(point)) {
            return
        }
        selectedInvalidDate = false
        var startInvalid = false
        let start = match (task.startSpec) {
            case GanttStartSpec.PreviousEnd(id) =>
                if (let Some(previousId) <- id) {
                    if (let Some(previousTask) <- index.get(previousId)) {
                        selectedInvalidDate = invalidEnds.contains(previousTask.sourceSpan.getOrThrow().startByte)
                        previousTask.scheduledEnd
                    } else {
                        None<Int64>
                    }
                } else {
                    None<Int64>
                }
            case GanttStartSpec.Explicit(value) =>
                if (let Some(ids) <- references(value, "after")) {
                    referencedDate(ids, true, task)
                } else {
                    let parsed = calendar.startDate(value, ganttTrimJs(dateFormat));
                    startInvalid = calendar.lastStartInvalidDate
                    if (parsed.isNone() && !startInvalid) {
                        terminalFailures.add(point);
                        if (let Some(failure) <- calendar.strictFormatError) {
                            diagnostic("gantt.format.invalid", failure, task.sourceSpan.getOrThrow(), true)
                        } else {
                            diagnostic("gantt.date.invalid", "Invalid Gantt start date: " + value,
                                task.sourceSpan.getOrThrow(), true)
                        }
                    }
                    parsed
                }
        }
        startInvalid = startInvalid || selectedInvalidDate
        if (start.isNone() && !startInvalid) {
            return
        }
        task.scheduledStart = start
        if (startInvalid) {
            invalidStarts.add(point)
        } else {
            invalidStarts.remove(point)
        }
        var end: ?Int64 = None;
        var endInvalid = false;
        selectedInvalidDate = false
        if (let Some(ids) <- references(task.endData, "until")) {
            end = referencedDate(ids, false, task)
            endInvalid = selectedInvalidDate
        } else if (let Some(explicitEnd) <- calendar.strict(task.endData, ganttTrimJs(dateFormat))) {
            end = Some(if (inclusive) {
                calendar.addDays(explicitEnd, 1)
            } else {
                explicitEnd
            })
        } else if (let Some(begin) <- start) {
            end = calendar.duration(begin, task.endData)
            if (end.isNone()) {
                end = Some(begin)
                diagnostic("gantt.duration.invalid",
                    "Invalid Gantt end date or duration; task has zero duration: " + task.endData,
                    task.sourceSpan.getOrThrow(), false)
            }
        } else {
            endInvalid = true
        }
        task.scheduledEnd = end
        if (endInvalid) {
            invalidEnds.add(point)
        } else {
            invalidEnds.remove(point)
        }
        if (end.isSome() || endInvalid) {
            if (let Some(finish) <- end) {
                if (!ganttTimeValid(finish)) {
                    terminalFailures.add(point);
                    diagnostic("gantt.date.invalid", "Invalid Gantt end date", task.sourceSpan.getOrThrow(), true);
                    return
                }
            }
            task.processed = true
            task.manualEndTime = calendar.strict(task.endData, "YYYY-MM-DD").isSome()
            // InvalidDate is a truthy Date in the actual DB. A finite explicit end can
            // be resolved independently, while its invalid start cannot drive excludes.
            if (!excludes.isEmpty() && !task.manualEndTime && start.isSome() && end.isSome()) {
                try {
                    fixExcluded(task)
                } catch (error: Exception) {
                    terminalFailures.add(point);
                    task.processed = false
                    diagnostic("gantt.format.invalid", error.message, task.sourceSpan.getOrThrow(), true)
                }
            }
        }
    }
    func excluded(millis: Int64): Bool {
        let formatted = calendar.format(millis, ganttTrimJs(dateFormat));
        let dateOnly = calendar.format(millis, "YYYY-MM-DD")
        for (value in includes) {
            if (value == formatted || value == dateOnly) {
                return false
            }
        }
        let weekday = calendar.date(millis).dayOfWeek.toInteger()
        for (value in excludes) {
            if (value == "weekends" && (weekday == (if (weekend == "friday") {
                5
            } else {
                6
            }) || weekday == (if (weekend == "friday") {
                6
            } else {
                0
            }))) {
                return true
            }
            if (value == calendar.date(millis).dayOfWeek.toString().toAsciiLower() || value == formatted || value ==
                dateOnly) {
                return true
            }
        };
        return false
    }
    func fixExcluded(task: GanttTask): Unit {
        calendar.usesRequestTimeZone = true
        var cursor = calendar.addDays(task.scheduledStart.getOrThrow(), 1);
        var end = task.scheduledEnd.getOrThrow();
        let maxEnd = calendar.addDays(end, 10000);
        var invalid = false
        while (cursor <= end) {
            if (!invalid) {
                task.renderEndTime = Some(end)
            };
            invalid = excluded(cursor)
            if (invalid) {
                end = calendar.addDays(end, 1)
                if (!ganttTimeValid(end)) {
                    task.processed = false
                    task.scheduledEnd = None
                    terminalFailures.add(task.sourceSpan.getOrThrow().startByte);
                    diagnostic("gantt.date.invalid", "Excluded end exceeds the JavaScript Date range",
                        task.sourceSpan.getOrThrow(), true);
                    return
                };
                if (end > maxEnd) {
                    diagnostic("gantt.excludes.exhausted",
                        "Failed to find a date outside excludes after10000 iterations", task.sourceSpan.getOrThrow(),
                        true);
                    task.processed = false
                    terminalFailures.add(task.sourceSpan.getOrThrow().startByte);
                    return
                }
            }
            cursor = calendar.addDays(cursor, 1)
        };
        task.scheduledEnd = Some(end)
    }
    func finish(bodyParsed!: Bool = true): GanttParseResult {
        // Exact official11-pass materialization keeps forward dependencies and duplicate-ID last binding.
        for (_ in 0..11) {
            var all = true;
            for (task in tasks) {
                compileTask(task);
                all = all && task.processed
            };
            if (all) {
                break
            }
        }
        for (task in tasks) {
            let point = task.sourceSpan.getOrThrow().startByte
            if (invalidStarts.contains(point) || invalidEnds.contains(point)) {
                diagnostic("gantt.date.unrepresentable",
                    "Gantt task materialized an InvalidDate without a finite scheduled date",
                    task.sourceSpan.getOrThrow(), false)
            }
            if (!task.processed && task.syntaxValid && !terminalFailures.contains(point)) {
                diagnostic("gantt.schedule.unresolved", "Unresolved or cyclic Gantt schedule",
                    task.sourceSpan.getOrThrow(), true)
            }
        }
        let resolved = context.withMetadata(metadata).withEdgeCount(0)
        let diagram = GanttDiagram(context.original, title: resolved.metadata.title, dateFormat: dateFormat,
            axisFormat: axisFormat, tickInterval: tickInterval, weekday: weekday, todayMarker: todayMarker,
            inclusiveEndDates: inclusive, excludes: excludes.toArray(), sections: sections.toArray(), tasks: tasks,
            includes: includes.toArray(), weekend: weekend, topAxis: topAxis, displayMode: "",
            usesRequestClock: calendar.usesRequestClock || usedFallbackClock,
            usesRequestTimeZone: calendar.usesRequestTimeZone || usedFallbackClock,
            weekdayDeclared: if (bodyParsed) {
                Some(weekdaySourceSpan.isSome())
            } else {
                None<Bool>
            }, weekdaySourceSpan: weekdaySourceSpan, todayMarkerSourceSpan: todayMarkerSourceSpan,
            titleSourceSpan: resolved.metadata.titleSpan)
        return GanttParseResult(diagram, context: Some(resolved), bodyDiagnostics: diagnostics.toArray(),
            bodyParsed: bodyParsed)
    }
}
