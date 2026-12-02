package mermaid4cj.tests

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.{MermaidRenderer,MermaidRenderCache}
import mermaid4cj.parser.GanttParser
import mermaid4cj.layout.{GanttLayoutResult,GanttTimeAxis}
import mermaid4cj.svg.{GanttSvgWriter,MermaidSvgText}

@Test
@Tag[MermaidGanttLayout]
class MermaidGanttCalendarLayoutTests {
    private func parse(source:String,now!:Int64=1709251200000,zone!:String="UTC"):GanttParseResult {
        return GanttParser().parse(source,options:MermaidParseOptions(nowMillis:now,timeZone:zone))
    }
    private func layout(parsed:GanttParseResult,width!:?Float64=None):GanttLayoutResult {
        return layoutDiagram(parsed.diagram,MermaidRenderOptions(availableWidth:width).withSourceContext(parsed.context))
    }
    private func layoutDiagram(diagram:GanttDiagram,options:MermaidRenderOptions):GanttLayoutResult {
        return GanttSvgWriter().plan(diagram,options)
    }
    @TestCase
    func richTaskLabelWritesTheContinuousBoldRun() {
        let parsed = parse("gantt\ndateFormat YYYY-MM-DD\nReview <b>bold</b><br/>second line:c,2024-01-01,1d\n")
        let options = MermaidRenderOptions().withSourceContext(parsed.context).withCssVariables(true)
        let svg = GanttSvgWriter().write(parsed.diagram, options)
        @Expect(svg.contains("<tspan font-weight=\"var(--_w)\">bold</tspan>"))
        @Expect(!svg.contains("<tspan font-weight=\"var(--_w)\">b</tspan>"))
    }
    @TestCase
    func authoredTaskSelectorsResolveAgainstShapeAndLabelIds() {
        let source = "---\nconfig:\n  themeCSS: |\n    // Task paints\n    #item36 { fill: CadetBlue }\n" +
            "    // Vertical marker\n    rect[id^=workaround] { width: 1.5px; height: calc(100% - 50px); " +
            "transform: translate(9px, 25px); y: 0; fill: red; stroke: none }\n" +
            "    text[id^=workaround] { fill: red; y: 100%; font-size: 15px }\n---\n" +
            "gantt\ndateFormat YYYY\nA:item36,1900,1930\nB:workaround,1923,1s %% marker\n"
        let parsed = parse(source)
        let options = MermaidRenderOptions().withSourceContext(parsed.context).withCssVariables(true)
        let writer = GanttSvgWriter()
        let measured = writer.plan(parsed.diagram, options)
        let marker = measured.tasks[1].shape.getOrThrow()
        @Expect(marker.attributes["width"], "1.5")
        @Expect(marker.attributes["height"], mermaidJsNumberString(marker.viewportHeight - 50.0))
        @Expect(measured.tasks[1].label.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size, 15.0)
        let svg = writer.write(parsed.diagram, options)
        @Expect(svg.toAsciiLower().contains("cadetblue"))
        @Expect(svg.contains("fill=\"red\"") || svg.contains("fill:red"))
        @Expect(svg.count("id=\"mmd-gantt-task-1-shape\""), 1)
        @Expect(svg.count("id=\"mmd-gantt-task-1-label\""), 1)
    }
    @TestCase
    func leapDayBarsUseResolvedEpochProportions() {
        let parsed=parse("gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nLeap:a,2024-02-28,2d\nNext:b,after a,1d\n")
        @Expect(parsed.hasErrors(),false)
        let result=layout(parsed);let first=result.tasks[0];let second=result.tasks[1]
        @Expect(result.calendarAxis,true)
        @Expect(result.stop-result.start,259200000.0)
        @Expect((first.x1-first.x0)/(second.x1-second.x0)>1.999,true)
        @Expect((first.x1-first.x0)/(second.x1-second.x0)<2.001,true)
        @Expect(first.x1,second.x0)
        let defaultSvg=GanttSvgWriter().write(parsed.diagram,MermaidRenderOptions().withSourceContext(parsed.context))
        @Expect(defaultSvg.contains("max-width:100%;height:auto"),true)
        let fixed=parse("---\nconfig: {gantt: {useMaxWidth: false}}\n---\ngantt\ntodayMarker off\nA:a,2024-01-01,1d\n")
        let fixedSvg=GanttSvgWriter().write(fixed.diagram,MermaidRenderOptions().withSourceContext(fixed.context))
        @Expect(fixedSvg.contains("max-width:100%"),false)

        @Expect(parsed.diagram.tasks[0].scheduledEnd,Some(1709251200000))
    }
    @TestCase
    func subminuteAndZeroIntervalsKeepTheirTrueCoordinates() {
        let parsed=parse("gantt\ndateFormat x\naxisFormat %S.%L\ntodayMarker off\nHalf:a,1000,500ms\nZero:b,1500,0ms\n")
        @Expect(parsed.hasErrors(),false)
        let result=layout(parsed)
        @Expect(result.stop-result.start,500.0)
        @Expect(parsed.diagram.tasks[1].scheduledStart,Some(1500))
        @Expect(parsed.diagram.tasks[1].scheduledEnd,Some(1500))
        @Expect(result.tasks[1].x1-result.tasks[1].x0,2.0)
        @Expect(result.tasks[1].shape.getOrThrow().element.tag,"rect")
        @Expect(result.tasks[1].shape.getOrThrow().attributes["width"],"2")
        let svg=GanttSvgWriter().write(parsed.diagram,MermaidRenderOptions().withSourceContext(parsed.context))
        @Expect(svg.contains("width=\"2\""),true)
        @Expect(svg.contains("00:00"),false)
        @Expect(GanttTimeAxis("UTC").format(1500,"%S.%L"),"01.500")
    }
    @TestCase
    func compactRowsAndVerticalMarkersDoNotConsumeTheSameLane() {
        let parsed=parse("---\nconfig: {gantt: {displayMode: compact}}\n---\ngantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nsection Work\nOne:a,2024-01-01,1d\nTwo:b,2024-01-02,1d\nOverlap:c,2024-01-01,2d\nGate:vert,v,2024-01-02,0d\n")
        @Expect(parsed.hasErrors(),false)
        let result=layout(parsed)
        @Expect(result.tasks.size,3);@Expect(result.verts.size,1)
        @Expect(result.tasks[0].row,result.tasks[1].row)
        @Expect(result.tasks[0].row!=result.tasks[2].row,true)
        @Expect(result.verts[0].labelY>result.bottom,true)
    }
    @TestCase
    func calendarMonthsAndDstHoursRetainActualElapsedProportions() {
        let month=parse("gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nMonth:a,2024-01-31,1M\nDay:b,after a,1d\n")
        @Expect(month.hasErrors(),false)
        let result=layout(month)
        @Expect((result.tasks[0].x1-result.tasks[0].x0)/(result.tasks[1].x1-result.tasks[1].x0)>28.99,true)
        let axis=GanttTimeAxis("America/Los_Angeles")
        let days=axis.intervalTicks("1day","sunday",1709971200000,1710230400000,20).getOrThrow()
        var shortDay=false
        for(i in 1..days.size){if(days[i]-days[i-1]==82800000){shortDay=true}}
        @Expect(shortDay,true)
        @Expect(axis.format(1710066600000,"%Y-%m-%d %H:%M %Z"),"2024-03-10 03:30 -0700")
    }
    @TestCase
    func currentTimeLineUsesFreshRequestClockAndRealDomain() {
        let source="gantt\ndateFormat YYYY-MM-DD\nA:a,2024-03-01,2d\n"
        let first=layout(parse(source,now:1709251200000))
        let later=layout(parse(source,now:1709337600000))
        let outside=layout(parse(source,now:1709510400000))
        @Expect(first.nowX.getOrThrow(),first.left)
        @Expect(later.nowX.getOrThrow(),(later.left+later.right)/2.0)
        @Expect(outside.nowX.isNone(),true)
        let off=layout(parse("gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nA:a,2024-03-01,2d\n"))
        @Expect(off.nowX.isNone(),true)
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let one=MermaidRenderOptions(nowMillis:1709251200000,timeZone:"UTC")
        let two=MermaidRenderOptions(nowMillis:1709337600000,timeZone:"UTC")
        let cachedFirst=renderer.renderSvg(source,options:one)
        let cachedLater=renderer.renderSvg(source,options:two)
        @Expect(cachedFirst.supported,true);@Expect(cachedLater.supported,true)
        @Expect(cachedLater.svg!=cachedFirst.svg,true)
        @Expect(cachedLater.svg,MermaidRenderer().renderSvg(source,options:two).svg)
        let calls=cache.stats.writerCalls
        @Expect(renderer.renderSvg(source,options:two).svg,cachedLater.svg)
        @Expect(cache.stats.writerCalls,calls)
        let epoch="gantt\ndateFormat x\naxisFormat %Y-%m-%d %H:%M\ntodayMarker off\nA:a,1709251200000,1d\n"
        let la=MermaidRenderOptions(nowMillis:0,timeZone:"America/Los_Angeles")
        let utc=MermaidRenderOptions(nowMillis:0,timeZone:"UTC")
        let utcSvg=renderer.renderSvg(epoch,options:utc);let laSvg=renderer.renderSvg(epoch,options:la)
        @Expect(utcSvg.supported,true);@Expect(laSvg.supported,true)
        @Expect(utcSvg.svg!=laSvg.svg,true)
        @Expect(laSvg.svg,MermaidRenderer().renderSvg(epoch,options:la).svg)
    }
    @TestCase
    func weekdayPresenceAndDeclarationOriginsRemainDistinctFromManualDefaults() {
        let source="---\ntitle: 前置\n---\ngantt\ntitle #amp; &amp;amp; #35;\ndateFormat YYYY-MM-DD\nweekday sunday\ntopAxis\ntodayMarker stroke:not-a-color\nsection 中文\nA:a,2024-01-01,7d\nsection 中文\nB:b,2024-01-02,1d\n"
        let parsed=parse(source,now:1704153600000)
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.weekdayDeclared,Some(true))
        let weekday=parsed.diagram.weekdaySourceSpan.getOrThrow()
        @Expect(source[weekday.startByte..weekday.endByte].contains("weekday sunday"),true)
        let section=parsed.diagram.tasks[0].sectionSourceSpan.getOrThrow()
        @Expect(source[section.startByte..section.endByte].contains("section 中文"),true)
        let marker=parsed.diagram.todayMarkerSourceSpan.getOrThrow()
        @Expect(source[marker.startByte..marker.endByte].contains("todayMarker stroke:not-a-color"),true)
        @Expect(layout(parsed).topAxis,true)
        @Expect(layout(parsed).title.prepared.geometry.parsed.plainText(),"& &amp;amp; #")
        let titleSpan=parsed.diagram.titleSourceSpan.getOrThrow()
        @Expect(source[titleSpan.startByte..titleSpan.endByte].contains("title #amp;"),true)
        let literal=layoutDiagram(GanttDiagram("",title:"Manual ﬂ°amp¶ß"),MermaidRenderOptions())
        @Expect(literal.title.prepared.geometry.parsed.plainText(),"Manual ﬂ°amp¶ß")
        @Expect(parsed.diagram.tasks[1].sectionSourceSpan.getOrThrow().startByte>section.startByte,true)
        let painted=GanttSvgWriter().writeMeasured(parsed.diagram,MermaidRenderOptions().withSourceContext(parsed.context))
        var markerWarning=false
        for(message in painted[1]){if(message.contains("bytes ${marker.startByte}..${marker.endByte}")){markerWarning=true}}
        @Expect(markerWarning,true)
        @Expect(GanttDiagram("").todayMarkerSourceSpan.isNone(),true)
        @Expect(parse("gantt\nA:a,2024-01-01,1d\n").diagram.weekdayDeclared,Some(false))
        @Expect(GanttDiagram("").weekdayDeclared.isNone(),true)
        @Expect(GanttTask("A","","a",0,1,0).sectionSourceSpan.isNone(),true)
        let configWeek="---\nconfig: {gantt: {weekday: monday, tickInterval: 1week}}\n---\ngantt\ntodayMarker off\nA:a,2024-01-01,14d\n"
        let fallback=layout(parse(configWeek))
        @Expect(fallback.ticks[0].value,1704067200000.0)
        let declared=layout(parse(configWeek.replace("todayMarker off","weekday sunday\ntodayMarker off")))
        @Expect(declared.ticks[0].value,1704585600000.0)
        let task=GanttTask("Manual","","manual",0,1,0)
        task.scheduledStart=Some(1704067200000);task.scheduledEnd=Some(1705276800000)
        let tasks=ArrayList<GanttTask>();tasks.add(task)
        let host=MermaidConfig();host.gantt.weekday=Some("monday");host.gantt.tickInterval=Some("1week")
        let manual=layoutDiagram(GanttDiagram("",tasks:tasks),MermaidRenderOptions(config:host,nowMillis:0,timeZone:"UTC"))
        @Expect(manual.ticks[0].value,1704585600000.0)
    }
    @TestCase
    func narrowUnicodeAndRichLabelsKeepAllMeasuredLines() {
        let parsed=parse("gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nsection 中文分组\n第一行<br>第二行与很长的任务名称😀:a,2024-01-01,1d\nOther:b,2024-01-02,1d\n")
        @Expect(parsed.hasErrors(),false)
        let result=layout(parsed,width:360.0)
        @Expect(result.tasks[0].label.prepared.geometry.parsed.plainText().contains("第二行"),true)
        @Expect(result.tasks[0].label.height>0.0,true)
        @Expect(result.right-result.left>=240.0,true)
        @Expect(result.tasks[0].label.prepared.geometry.parsed.plainText().contains("第一行 第二行"),true)
        @Expect(result.tasks[0].label.prepared.geometry.lines.size,1)
        @Expect(parsed.diagram.tasks[0].label.contains("<br>"),true)
        @Expect(result.viewX,0.0)
        for(bar in result.tasks){
            @Expect(bar.labelY,bar.y)
            @Expect(bar.labelLane,0)
            @Expect(bar.labelX-bar.label.width/2.0>=0.0,true)
            @Expect(bar.labelX+bar.label.width/2.0<=result.width,true)
            @Expect(bar.labelY+bar.label.height/2.0<=result.height,true)
        }
        @Expect(result.tasks[1].y-result.tasks[0].y,(result.bottom-result.top)/2.0)
        for(tick in result.ticks){if(tick.visible){
            let cx=tick.labelX??tick.x
            @Expect(cx-tick.label.width/2.0>=0.0,true)
            @Expect(cx+tick.label.width/2.0<=result.width,true)
        }}
        let tooNarrow=MermaidRenderOptions(availableWidth:80.0).withSourceContext(parsed.context)
        let overflow=layoutDiagram(parsed.diagram,tooNarrow)
        @Expect(overflow.right-overflow.left>=240.0,true)
        @Expect(overflow.width>80.0,true)
        let written=GanttSvgWriter().writeMeasured(parsed.diagram,tooNarrow)
        @Expect(String.join(written[1],delimiter:"\n").contains("warning gantt.layout.available-width"),true)
        let explicitLeft=parse("---\nconfig: {gantt: {leftPadding: 90}}\n---\ngantt\ntodayMarker off\nA:a,2024-01-01,1d\n")
        @Expect(layout(explicitLeft).left,98.0)
        let inherited=parse("---\nconfig: {themeCSS: '.gantt-tasks{--task-size:22px}.taskText{font-size:var(--task-size)}'}\n---\ngantt\ntodayMarker off\nA:a,2024-01-01,1d\n")
        @Expect(inherited.hasErrors(),false)
        let styled=layout(inherited,width:360.0)
        @Expect(styled.tasks[0].label.prepared.geometry.parsed.runs[0].font.size,22.0)
        let largeFontSource = "---\nconfig: {fontSize: 42, gantt: {topAxis: true}}\n---\n" +
            "gantt\ntitle Big\ntodayMarker off\nA:a,2024-01-01,1d\n"
        let largeFont=parse(largeFontSource)
        @Expect(largeFont.hasErrors(),false)
        let scaled=layout(largeFont,width:360.0)
        @Expect(scaled.title.prepared.geometry.parsed.runs[0].font.size,16.0)
        @Expect(scaled.tasks[0].label.prepared.geometry.parsed.runs[0].font.size,34.0)
        @Expect(scaled.ticks[0].label.prepared.geometry.parsed.runs[0].font.size,12.0)
        @Expect(scaled.ticks[0].topLabel.getOrThrow().prepared.geometry.parsed.runs[0].font.size,12.0)
        let customFonts = parse(largeFontSource.replace("fontSize: 42,",
            "fontSize: 42, themeCSS: 'text.gantt-axis{font-size:14px} text.gantt-title{font-size:20px}',"))
        let custom = layout(customFonts, width:360.0)
        @Expect(custom.title.prepared.geometry.parsed.runs[0].font.size,20.0)
        let customAxis = custom.ticks[0]
        @Expect(customAxis.label.prepared.geometry.parsed.runs[0].font.size,14.0)
        @Expect(customAxis.topLabel.getOrThrow().prepared.geometry.parsed.runs[0].font.size,14.0)

        let cached = MermaidRenderer()
        let clock = 1709251200000
        let baseline = cached.renderSvg(largeFontSource, options:MermaidRenderOptions(nowMillis:clock, timeZone:"UTC"))
        let host = MermaidConfig()
        host.fontSize = 24.0
        let withHostFont = MermaidRenderOptions(config:host, nowMillis:clock, timeZone:"UTC")
        let enlarged = cached.renderSvg(largeFontSource, options:withHostFont)
        @Expect(baseline.supported && enlarged.supported,true)
        @Expect(baseline.svg != enlarged.svg,true)
        @Expect(enlarged.svg,MermaidRenderer().renderSvg(largeFontSource, options:withHostFont).svg)
        @Expect(result.tasks[1].y-result.tasks[0].y>=result.barHeight,true)
        let svg=GanttSvgWriter().write(parsed.diagram,MermaidRenderOptions(availableWidth:360.0).withSourceContext(parsed.context))
        @Expect(mermaidTestSvgLabelText(svg).contains("第一行"),true);@Expect(mermaidTestSvgLabelText(svg).contains("第二行"),true)
    }
    @TestCase
    func legacyMinuteExtremesAvoidOverflowAndParsedMissingDatesStayUnsupported() {
        let empty=layoutDiagram(GanttDiagram(""),MermaidRenderOptions())
        @Expect(empty.tasks.isEmpty(),true);@Expect(empty.width>0.0,true);@Expect(empty.height>0.0,true)
        let parsedEmpty=parse("gantt\n")
        @Expect(parsedEmpty.hasErrors(),false)
        let narrowEmpty=layout(parsedEmpty,width:360.0)
        @Expect(narrowEmpty.tasks.isEmpty(),true);@Expect(narrowEmpty.width,17.0)
        @Expect(narrowEmpty.height,17.0)
        @Expect(narrowEmpty.physical.getOrThrow().leaves.isEmpty(),true)
        let tasks=ArrayList<GanttTask>();tasks.add(GanttTask("Manual","","m",Int64.Min,Int64.Max,0))
        let manual=layoutDiagram(GanttDiagram("",tasks:tasks),MermaidRenderOptions())
        @Expect(manual.calendarAxis,false)
        @Expect(manual.tasks[0].x1>manual.tasks[0].x0,true)
        @Expect(tasks[0].start,Int64.Min);@Expect(tasks[0].end,Int64.Max)
        let adjacent=ArrayList<GanttTask>();adjacent.add(GanttTask("Adjacent","","adjacent",Int64.Max-1,Int64.Max,0))
        let nearMax=layoutDiagram(GanttDiagram("",tasks:adjacent),MermaidRenderOptions())
        @Expect(nearMax.tasks[0].x1>nearMax.tasks[0].x0,true)
        @Expect(nearMax.stop-nearMax.start,1.0)
        let parsed=parse("gantt\ndateFormat x\nA:a,8640000000000001,1h\n")
        @Expect(parsed.hasErrors(),false)
        var rejected=false
        try{layout(parsed)}catch(_:Exception){rejected=true}
        @Expect(rejected,true)
        let zero=parse("---\nconfig: {gantt: {barHeight: 0, barGap: 0}}\n---\ngantt\ntodayMarker off\nA:a,2024-01-01,1d\nB:b,after a,1d\n")
        @Expect(zero.hasErrors(),false);@Expect(layout(zero).barHeight,0.0)
        @Expect(layout(zero).tasks[0].inside,true)
        let large=parse("---\nconfig: {gantt: {barHeight: 600, barGap: 500}}\n---\ngantt\ntodayMarker off\nA:a,2024-01-01,1d\nB:b,after a,1d\n")
        @Expect(large.hasErrors(),false)
        let full=layout(large);@Expect(full.barHeight,600.0)
        @Expect(full.tasks[1].y-full.tasks[0].y,1100.0)
    }
    @TestCase
    func includesOverrideWeekendMasksAndRenderEndControlsOnlyBarPaint() {
        let parsed=parse("gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nexcludes weekends\nincludes 2024-03-02\nA:a,2024-03-01,3d\n")
        @Expect(parsed.hasErrors(),false)
        let task=parsed.diagram.tasks[0];let before=task.scheduledEnd
        task.renderEndTime=Some(task.scheduledStart.getOrThrow()+86400000)
        let result=layout(parsed)
        @Expect(task.scheduledEnd,before)
        @Expect(result.tasks[0].x1,result.x(Float64(task.scheduledStart.getOrThrow()+86400000)))
        @Expect(result.excluded.isEmpty(),false)
        let included=result.x(1709337600000.0+43200000.0)
        for(mask in result.excluded){@Expect(included>mask[0]&&included<mask[1],false)}
        let marker=parse("gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\nM:milestone,m,2024-03-01,2d\n")
        let milestone=marker.diagram.tasks[0];let unmodified=layout(marker)
        milestone.renderEndTime=milestone.scheduledStart.map({value=>value+86400000})
        let located=layout(marker)
        @Expect((located.tasks[0].x0+located.tasks[0].x1)/2.0,(unmodified.tasks[0].x0+unmodified.tasks[0].x1)/2.0)

    }
    @TestCase
    func linksDuplicateAuthorIdsAndMetadataUseSafeIndependentDomIdentity() {
        let tasks=ArrayList<GanttTask>();let first=GanttTask("A","","same",0,10,0)
        first.href=Some("https://example.com/a?x=1&y=2");first.classes.add("author-one author-two")
        let second=GanttTask("B","","same",10,20,1);second.href=Some("javascript:alert(1)")
        tasks.add(first);tasks.add(second)
        let options=MermaidRenderOptions(idPrefix:"g18",tokens:ThemeTokens(foreground:"red",surface:"currentColor"))
        let result=GanttSvgWriter().writeMeasured(GanttDiagram("",title:"Title & plain",tasks:tasks),options)
        @Expect(result[0].contains("id=\"g18-gantt-task-0\""),true)
        @Expect(result[0].contains("id=\"g18-gantt-task-1\""),true)
        @Expect(result[0].contains("https://example.com/a?x=1&amp;y=2"),true)
        @Expect(result[0].contains("javascript:"),false)
        @Expect(result[0].contains("author-one author-two"),true)
        @Expect(result[0].contains("Title &amp; plain"),true)
        @Expect(result[0].contains("currentColor"),false)
        @Expect(result[1].isEmpty(),false)
        let authored=parse("---\nconfig: {themeCSS: '.gantt-bar{stroke-width:12px;transform:translate(20px,10px)}'}\n---\ngantt\ntodayMarker off\nA:a,2024-01-01,1d\nM:milestone,m,2024-01-02,0d\n")
        @Expect(authored.hasErrors(),false)
        let plan=layout(authored);let primitive=plan.tasks[0].shape.getOrThrow()
        @Expect(primitive.ink[0],min(plan.tasks[0].x0,plan.tasks[0].x1)-6.0+20.0)
        @Expect(primitive.ink[1],plan.tasks[0].y-plan.barHeight/2.0-6.0+10.0)
        @Expect(primitive.ink[0]+primitive.ink[2]<=plan.width+plan.viewX,true)
        @Expect(primitive.ink[1]+primitive.ink[3]<=plan.height+plan.viewY,true)
        let painted=GanttSvgWriter().write(authored.diagram,MermaidRenderOptions().withSourceContext(authored.context))
        @Expect(painted.contains("stroke-width:12px"),true)
        @Expect(painted.contains("matrix(1,0,0,1,20,10)"),true)
        let faded=parse("---\nconfig: {themeCSS: '.gantt-tasks{opacity:0.5}.gantt-task{visibility:visible}'}\n---\ngantt\ntodayMarker off\nA:a,2024-01-01,1d\n")
        let fadedSvg=GanttSvgWriter().write(faded.diagram,MermaidRenderOptions().withSourceContext(faded.context))
        @Expect(fadedSvg.contains("opacity:0.5"),true)
        let expanded=parse("---\nconfig: {themeCSS: '.gantt-tasks{transform:translate(24px,8px);opacity:0.5}.gantt-bar{stroke-width:12px}.gantt-grid path{stroke-width:8px}.gantt-verts path{stroke-width:10px}.gantt-section-band{stroke:#333;stroke-width:4px}'}\n---\ngantt\ntodayMarker off\nsection Work\nA:a,2024-01-01,1d\nGate:vert,v,2024-01-02,0d\n")
        @Expect(expanded.hasErrors(),false)
        let physical=layout(expanded);@Expect(physical.physical.isSome(),true)
        let drawn=GanttSvgWriter().write(expanded.diagram,MermaidRenderOptions().withSourceContext(expanded.context))
        @Expect(drawn.contains("matrix(1,0,0,1,24,8)"),true)
        @Expect(drawn.contains("stroke-width:8px"),true);@Expect(drawn.contains("stroke-width:10px"),true)
        let noAlternation=parse("---\nconfig: {gantt: {numberSectionStyles: 0}}\n---\ngantt\ntodayMarker off\nsection A\nOne:a,2024-01-01,1d\nsection B\nTwo:b,2024-01-02,1d\n")
        @Expect(noAlternation.context.config.gantt.numberSectionStyles,Some(0))
        let oneStyle=GanttSvgWriter().write(noAlternation.diagram,MermaidRenderOptions().withSourceContext(noAlternation.context))
        @Expect(oneStyle.contains("section0"),true);@Expect(oneStyle.contains("section1"),false)



    }
    @TestCase
    func firstWrappedTaskAndVertLinesKeepTheOriginalModelAndPaintOnlyThePrefix() {
        let words=StringBuilder()
        for(_ in 0..120){words.append("measured ")}
        let task="TASK_PREFIX "+words.toString()+"END_UNSHOWN"
        let vert="VERT_PREFIX "+words.toString()+"END_UNSHOWN"
        let source="gantt\ndateFormat YYYY-MM-DD\ntodayMarker off\n"+
            task+":a,2024-03-01,1d\n"+vert+":vert,v,2024-03-01,0d\n"
        let parsed=parse(source)
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.source,source)
        @Expect(parsed.diagram.tasks[0].label,task)
        @Expect(parsed.diagram.tasks[1].label,vert)
        // One Gantt plan measures both inputs once; text placement/writing below
        // consumes that prepared prefix without another family render/measurement.
        let result=layout(parsed)
        @Expect(result.tasks.size,1);@Expect(result.verts.size,1)
        let labels=[result.tasks[0].label,result.verts[0].label]
        let prefixes=["TASK_PREFIX measured","VERT_PREFIX measured"]
        for(i in 0..labels.size){
            let label=labels[i]
            @Expect(label.prepared.geometry.lines.size,1)
            @Expect(label.prepared.geometry.parsed.plainText().contains("END_UNSHOWN"),true)
            @Expect(label.height,17.0) // Retain the original multi-line13px ×1.3 spacing.
            @Expect(label.width>0.0&&label.width<=4000.01,true)
            let atoms=label.prepared.geometry.styledPlan.getOrThrow().atoms
            @Expect(atoms.size<label.prepared.geometry.parsed.plainText().size,true)
            let retained=StringBuilder()
            for(j in 0..atoms.size){@Expect(atoms[j].index,j);retained.append(atoms[j].text)}
            @Expect(retained.toString().startsWith(prefixes[i]),true)
            @Expect(retained.toString().contains("END_UNSHOWN"),false)
            let placed=MermaidLabelLayout.placeStyled(label.prepared,label.element,inherited:label.inherited)
            let visible=mermaidTestSvgLabelText(MermaidSvgText.write(placed))
            @Expect(visible.contains(prefixes[i]),true)
            @Expect(visible.contains("END_UNSHOWN"),false)
        }
        @Expect(parsed.diagram.source,source)
        @Expect(parsed.diagram.tasks[0].label,task)
        @Expect(parsed.diagram.tasks[1].label,vert)
    }

}
