package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.GanttParser

@Test
@Tag[Mermaid4cj]
class GanttCompleteSemanticTests {
    private func options(zone!: String = "UTC", now!: Int64 = 1704110400000): MermaidParseOptions {
        return MermaidParseOptions(nowMillis: Some(now), timeZone: Some(zone))
    }
    @TestCase
    func inlineCommentPrefixUsesOneJavaScriptCodeUnit() {
        let prefixes = ["A", "😀", "一", "😀 "];
        let accepted = [true, false, true, false]
        for (i in 0..prefixes.size) {
            let source = "gantt\ndateFormat YYYY-MM-DD\n" + prefixes[i] + "%% comment\nT:a,2024-01-01,1d\n"
            let parsed = GanttParser().parse(source, options: options())
            @Expect(!parsed.hasErrors(),accepted[i])
            @Expect(parsed.context.original,source)
        }
    }
    @TestCase
    func chineseDateLiteralsRoundTripAcrossLeapDay() {
        for (format in ["YYYY年MM月DD日", "YYYY[年]MM[月]DD[日]"]) {
            let source = "gantt\ndateFormat " + format + "\n中文 : a,2024年02月29日,1d\n"
            let parsed = GanttParser().parse(source, options: options())
            @Expect(parsed.hasErrors(),false)
            @Expect(parsed.diagram.tasks[0].scheduledStart.getOrThrow(),1709164800000)
            @Expect(parsed.diagram.tasks[0].scheduledEnd.getOrThrow(),1709251200000)
            @Expect(parsed.diagram.tasks[0].sourceSpan.getOrThrow().startByte,source.indexOf("中文").getOrThrow())
        }
    }
    @TestCase
    func inclusiveEpochEndUsesTheRequestCalendarZone() {
        let source = "gantt\ndateFormat x\ninclusiveEndDates\nA:a,1709971200000,1710057600000\n"
        let utc = GanttParser().parse(source, options: options())
        let la = GanttParser().parse(source, options: options(zone: "America/Los_Angeles"))
        @Expect(utc.hasErrors(), false)
        @Expect(la.hasErrors(), false)
        @Expect(utc.diagram.usesRequestClock, false)
        @Expect(utc.diagram.usesRequestTimeZone, true)
        @Expect(la.diagram.usesRequestTimeZone, true)
        @Expect(utc.diagram.tasks[0].scheduledEnd, Some(1710144000000))
        @Expect(la.diagram.tasks[0].scheduledEnd, Some(1710140400000))
        let boundary = "gantt\ndateFormat YYYY-MM-DD\nA:a,+010001-01-01,0d\n"
        let utcBoundary = GanttParser().parse(boundary, options: options())
        let laBoundary = GanttParser().parse(boundary, options: options(zone: "America/Los_Angeles"))
        @Expect(utcBoundary.hasErrors(), true)
        @Expect(laBoundary.hasErrors(), false)
        @Expect(utcBoundary.diagram.usesRequestTimeZone, true)
        @Expect(laBoundary.diagram.usesRequestTimeZone, true)
        let offset = "gantt\ndateFormat YYYY-MM-DD HH:mm Z[fixed]\nA:a,2024-01-01 00:00 +08:00fixed,1h\n"
        let utcOffset = GanttParser().parse(offset, options: options())
        let shanghai = GanttParser().parse(offset, options: options(zone: "Asia/Shanghai"))
        @Expect(utcOffset.hasErrors(), true)
        @Expect(shanghai.hasErrors(), false)
        @Expect(utcOffset.diagram.usesRequestTimeZone, true)
        @Expect(shanghai.diagram.usesRequestTimeZone, true)
        @Expect(shanghai.diagram.tasks[0].scheduledStart, Some(1704038400000))
        let epoch = GanttParser().parse("gantt\ndateFormat x\nA:a,1000,1h\n", options: options())
        @Expect(epoch.diagram.usesRequestClock, false)
        @Expect(epoch.diagram.usesRequestTimeZone, false)
    }
    @TestCase
    func ignoredWeekdayAndIsoWeekTokensKeepPotentialClockDependency() {
        let sources = ["gantt\ndateFormat MM-DD ddd\nA:a,02-29 Thu,1h\n", "gantt\ndateFormat GGGG-WW\nA:a,2024-01,1h\n"]
        for (i in 0..sources.size) {
            let first = GanttParser().parse(sources[i], options: options(now: 1704196800000))
            let second = GanttParser().parse(sources[i], options: options(now: 1743508800000))
            @Expect(first.hasErrors(),false)
            @Expect(second.hasErrors(),i==0)
            @Expect(first.diagram.usesRequestClock,true)
            @Expect(second.diagram.usesRequestClock,true)
            if (i == 1) {
                @Expect(first.diagram.tasks[0].scheduledStart,Some(1704153600000))
                @Expect(second.diagram.tasks[0].scheduledStart,Some(1704067200000))
            }
        }
    }
    @TestCase
    func conditionalMissingYearAndMonthKeepClockDependency() {
        let dates = ["02-29", "02-30", "31", "2024-01-02T12:00:00Z"]
        let formats = ["MM-DD", "MM-DD", "DD", "HH:mm"];
        let dependent = [true, false, true, false]
        for (i in 0..dates.size) {
            let source = "gantt\ndateFormat " + formats[i] + "\nA:a," + dates[i] + ",1h\n"
            let january = GanttParser().parse(source, options: options())
            let april = GanttParser().parse(source, options: options(now: 1743508800000))
            @Expect(january.diagram.usesRequestClock,dependent[i])
            @Expect(april.diagram.usesRequestClock,dependent[i])
            @Expect(april.hasErrors(),i==2)
        }
    }
    @TestCase
    func repeatedCallbacksRetainOrderedStaticMetadata() {
        let source = "gantt\ndateFormat YYYY-MM-DD\nA:a,2024-01-01,1d\nclick a call first()\nclick a call second(\"x,y\",42)\n"
        let parsed = GanttParser().parse(source, options: options())
        @Expect(parsed.hasErrors(),false)
        let callbacks = parsed.diagram.tasks[0].callbacks
        @Expect(callbacks.size,2)
        @Expect(callbacks[0].name,"first")
        @Expect(callbacks[0].arguments[0],"a")
        @Expect(callbacks[1].name,"second")
        @Expect(callbacks[1].arguments[0],"x,y")
        @Expect(callbacks[1].arguments[1],"42")
    }
    @TestCase
    func wireEntitiesKeepAuthorSpansAndAffectActualIds() {
        let source = "gantt\ndateFormat YYYY-MM-DD\nA #colon; 中文 : a,2024-01-01,1d\n"
        let parsed = GanttParser().parse(source, options: options())
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.tasks[0].rawLabel,"A ﬂ°colon¶ß 中文 ")
        @Expect(parsed.context.original,source)
        @Expect(parsed.diagram.tasks[0].sourceSpan.getOrThrow().startByte,source.indexOf("A #colon;").getOrThrow())
        let ids = GanttParser().parse("gantt\ndateFormat YYYY-MM-DD\nA:#a;,2024-01-01,1d\nB:b,after #a;,1d\n",
            options: options())
        @Expect(ids.hasErrors(),true)
        @Expect(ids.diagram.tasks[0].id,"ﬂ°a¶ß")
        @Expect(ids.diagram.tasks[0].processed,true)
        @Expect(ids.diagram.tasks[1].scheduledStart.isNone(),true)
    }
    @TestCase
    func metadataWireUsesSharedOnceOnlyPlainProjection() {
        let source = "gantt\ntitle #amp; &amp;amp; #35;\naccTitle: #amp; &amp;amp; #35;\naccDescr: #amp; &amp;amp; #35;\ndateFormat YYYY-MM-DD\nA:a,2024-01-01,1d\n"
        let parsed = GanttParser().parse(source, options: options())
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.context.metadata.title.getOrThrow(),"ﬂ°amp¶ß &amp;amp; ﬂ°°35¶ß")
        @Expect(MermaidRenderOptions().withSourceContext(parsed.context).title.getOrThrow(),"& &amp;amp; #")
        @Expect(mermaidMetadataPlainText(parsed.context.metadata.accTitle.getOrThrow()),"& &amp;amp; #")
        @Expect(mermaidMetadataPlainText(parsed.context.metadata.accDescription.getOrThrow()),"& &amp;amp; #")
    }
    @TestCase
    func typedWarningsRebindWithoutStickyHostDiagnostics() {
        let source = "gantt\n"
        let diagram = GanttDiagram(source)
        diagram.tasks.add(GanttTask("Manual", "", "m", Int64.Min, Int64.Max, 0))
        let body = MermaidDiagnostic("gantt.reference.unknown", "Missing ref", MermaidSourceSpan(0, 5),
            MermaidDiagnosticSeverity.Warning)
        let host = MermaidDiagnostic("host.old", "Old host warning", MermaidSourceSpan(0, 0),
            MermaidDiagnosticSeverity.Warning)
        let parsed = GanttParseResult(diagram, context: Some(mermaidBodyContext(source).withDiagnostics([host])),
            bodyDiagnostics: [body])
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.structuredDiagnostics.size,2)
        let rebound = parsed.rebind(mermaidBodyContext(source))
        @Expect(rebound.hasErrors(),false)
        @Expect(rebound.diagnostics.size,0)
        @Expect(rebound.structuredDiagnostics.size,1)
        @Expect(rebound.structuredDiagnostics[0].code,"gantt.reference.unknown")
        @Expect(rebound.structuredDiagnostics[0].span.endByte,5)
        @Expect(rebound.diagram.tasks[0].end,Int64.Max)
    }
    @TestCase
    func invalidParsedDatesHaveNoLegacyMinuteProjection() {
        let parsed = GanttParser().parse("gantt\ndateFormat x\nA:a,8640000000000001,1d\n", options: options())
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.structuredDiagnostics[0].code,"gantt.date.unrepresentable")
        let task = parsed.diagram.tasks[0]
        @Expect(task.processed,true)
        @Expect(task.scheduledStart.isNone(),true)
        @Expect(task.legacyStart.isNone(),true)
        @Expect(task.legacyEnd.isNone(),true)
        for (index in 0..2) {
            var rejected = false
            try {
                let value = if (index == 0) {
                    task.start
                } else {
                    task.end
                }
            } catch (_: IllegalStateException) {
                rejected = true
            }
            @Expect(rejected,true)
        }
    }
    @TestCase
    func invalidStartCanHaveFiniteExplicitEndAndFiniteDependants() {
        let parsed = GanttParser().parse("gantt\ndateFormat x\nA:a,8640000000000001,1000\nB:b,after a,1s\n",
            options: options())
        @Expect(parsed.hasErrors(),false)
        let a = parsed.diagram.tasks[0];
        let b = parsed.diagram.tasks[1]
        @Expect(a.processed,true)
        @Expect(a.scheduledStart.isNone(),true)
        @Expect(a.scheduledEnd,Some(1000))
        @Expect(a.legacyStart.isNone(),true)
        @Expect(a.legacyEnd,Some(0))
        @Expect(b.scheduledStart,Some(1000))
        @Expect(b.scheduledEnd,Some(2000))
        @Expect(parsed.structuredDiagnostics.size,1)
        @Expect(parsed.structuredDiagnostics[0].code,"gantt.date.unrepresentable")
    }
    @TestCase
    func pinnedWeekAndHistoricalOffsetFormatsAffectScheduling() {
        let week = GanttParser().parse("gantt\ndateFormat YYYY-MM-DD GGGG-WW\nA:a,2021-01-01 2020-53,1d\n",
            options: options())
        @Expect(week.hasErrors(),false)
        @Expect(week.diagram.tasks[0].scheduledStart,Some(1609459200000))
        let historical = GanttParser().parse(
            "gantt\ndateFormat YYYY-MM-DD[|]Z\nexcludes 0100-01-02|-07:45\nA:a,0100-01-01,3d\n",
            options: options(zone: "America/Los_Angeles"))
        @Expect(historical.hasErrors(),false)
        @Expect(historical.diagram.tasks[0].scheduledStart,Some(-59011459200000))
        @Expect(historical.diagram.tasks[0].scheduledEnd,Some(-59011113600000))
    }
    @TestCase
    func throwingNegativeTimestampRemainsMaterializationError() {
        let parsed = GanttParser().parse("gantt\ndateFormat x\nA:a,-8640000000000001,1d\n", options: options())
        @Expect(parsed.hasErrors(),true)
        @Expect(parsed.diagram.tasks[0].processed,false)
        @Expect(parsed.diagram.tasks[0].legacyStart.isNone(),true)
        @Expect(parsed.structuredDiagnostics[0].code,"gantt.date.invalid")
    }
    @TestCase
    func legacyConstructorsRetainInt64RangeAndUnknownSource() {
        let task = GanttTask("Manual", "", "manual", Int64.Min, Int64.Max, 0)
        @Expect(task.start,Int64.Min)
        @Expect(task.legacyStart,Some(Int64.Min))
        @Expect(task.end,Int64.Max)
        @Expect(task.legacyEnd,Some(Int64.Max))
        @Expect(task.scheduledStart.isNone(),true)
        @Expect(task.sourceSpan.isNone(),true)
    }
    @TestCase
    func calendarAndSubminuteDatesStayExact() {
        let result = GanttParser().parse(
            "gantt\ndateFormat YYYY-MM-DD\nA:a,2024-01-31,1M\nB:b,after a,0.005s\nC:c,after b,0.5d", options: options())
        @Expect(result.hasErrors(),false)
        @Expect(result.diagram.tasks[0].scheduledEnd.getOrThrow(),1709164800000)
        @Expect(result.diagram.tasks[1].scheduledEnd.getOrThrow()-result.diagram.tasks[1].scheduledStart.getOrThrow(),5)
        @Expect(result.diagram.tasks[2].scheduledEnd.getOrThrow()-result.diagram.tasks[2].scheduledStart.getOrThrow(),86400000)
    }
    @TestCase
    func forwardMultipleReferencesAreIndependentOfCursor() {
        let result = GanttParser().parse(
            "gantt\ndateFormat YYYY-MM-DD\nF:f,after a b,1d\nA:a,2024-01-01,2d\nB:b,2024-01-02,5d\nZ:z,2025-01-01,1d\nC:c,after a,1d",
            options: options())
        @Expect(result.hasErrors(),false)
        @Expect(result.diagram.tasks[0].scheduledStart,result.diagram.tasks[2].scheduledEnd)
        @Expect(result.diagram.tasks[4].scheduledStart,result.diagram.tasks[1].scheduledEnd)
    }
    @TestCase
    func exclusionsIncludeOverridesAndManualEndDatesFollowDb() {
        let result = GanttParser().parse(
            "gantt\ndateFormat YYYY-MM-DD\nexcludes weekends\nincludes 2024-02-03\nA:a,2024-02-02,3d\nB:b,2024-02-02,2024-02-05",
            options: options())
        @Expect(result.hasErrors(),false)
        @Expect(result.diagram.tasks[0].scheduledEnd.getOrThrow()-result.diagram.tasks[0].scheduledStart.getOrThrow(),345600000)
        @Expect(result.diagram.tasks[1].scheduledEnd.getOrThrow()-result.diagram.tasks[1].scheduledStart.getOrThrow(),259200000)
    }
    @TestCase
    func calendarDaysAcrossDstDifferFromElapsedHours() {
        let result = GanttParser().parse("gantt\ndateFormat YYYY-MM-DD\nA:a,2024-03-10,1d\nB:b,2024-03-10,24h",
            options: options(zone: "America/Los_Angeles"))
        @Expect(result.hasErrors(),false)
        @Expect(result.diagram.tasks[0].scheduledEnd.getOrThrow()-result.diagram.tasks[0].scheduledStart.getOrThrow(),82800000)
        @Expect(result.diagram.tasks[1].scheduledEnd.getOrThrow()-result.diagram.tasks[1].scheduledStart.getOrThrow(),86400000)
    }
    @TestCase
    func unknownReferenceUsesRequestTodayAndWarnsAtOriginalSpan() {
        let source = "\u{FEFF}---\r\ntitle: Plan\r\n---\r\ngantt\r\ndateFormat YYYY-MM-DD\r\n😀 A : a, after missing, 1d\r\n"
        let result = GanttParser().parse(source, options: options())
        @Expect(result.hasErrors(),false)
        @Expect(result.diagram.tasks[0].scheduledStart.getOrThrow(),1704067200000)
        @Expect(result.structuredDiagnostics.size,1)
        let point = source.indexOf("😀 A").getOrThrow()
        @Expect(result.structuredDiagnostics[0].span.startByte,point)
        @Expect(result.context.original,source)
    }
    @TestCase
    func cyclesKeepIndependentTasksAndClockIdentityRefreshes() {
        let source = "gantt\ndateFormat YYYY-MM-DD\nA:a,after b,1d\nB:b,after a,1d\nC:c,2024-01-01,1d"
        let result = GanttParser().parse(source, options: options())
        @Expect(result.hasErrors(),true)
        @Expect(result.diagram.tasks.size,3)
        @Expect(result.diagram.tasks[0].scheduledStart.isNone(),true)
        @Expect(result.diagram.tasks[2].processed,true)
        let a = GanttParser().parse("gantt\nA:a,after missing,1d", options: options())
        let b = GanttParser().parse("gantt\nA:a,after missing,1d", options: options(now: 1704196800000))
        @Expect(a.diagram.tasks[0].scheduledStart.getOrThrow()+86400000,b.diagram.tasks[0].scheduledStart.getOrThrow())
        @Expect(a.context.semanticIdentity(DiagramKind.Gantt)==b.context.semanticIdentity(DiagramKind.Gantt),false)
    }
}
