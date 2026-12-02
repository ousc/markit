package mermaid4cj.tests

import std.collection.HashMap
import std.fs.{File, Path}
import std.io.{ByteBuffer, readToEnd}
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*
import mermaid4cj.parser.*

private func entryWrapped(body: String): String {
    return "---\ntitle: Front title\nconfig: {fontFamily: Arial}\n---\n%%{init:{\"flowchart\":{\"nodeSpacing\":90}}}%%\n" +
        body
}

private func checkEntryContext(context: MermaidSourceContext): Unit {
    @Expect(context.original.startsWith("---"), true)
    @Expect(context.body.contains("config:"), false)
    @Expect(context.body.contains("%%{init"), false)
    @Expect(context.config.fontFamily, Some("Arial"))
    @Expect(context.metadata.title, Some("Front title"))
    @Expect(context.isExplicit("fontFamily"), true)
}

@Test
@Tag[MermaidConfigEntries]
class MermaidConfigEntryTests {
    @TestCase
    func allEightPublicParsersAndRendererParseMethodsShareOneContextContract() {
        let renderer = MermaidRenderer()
        let flow = entryWrapped("flowchart LR\nA-->B");
        let sequence = entryWrapped("sequenceDiagram\nA->>B: Hi")
        let classes = entryWrapped("classDiagram\nclass A");
        let er = entryWrapped("erDiagram\nA ||--|| B : relates")
        let gantt = entryWrapped("gantt\ndateFormat YYYY-MM-DD\nTask :a,2024-01-01,1d");
        let pie = entryWrapped("pie\n\"A\":1")
        let mind = entryWrapped("mindmap\n root\n  Leaf");
        let state = entryWrapped("stateDiagram-v2\nA-->B")
        checkEntryContext(FlowchartParser().parse(flow).context);
        checkEntryContext(renderer.parseFlowchart(flow).context)
        checkEntryContext(SequenceParser().parse(sequence).context);
        checkEntryContext(renderer.parseSequence(sequence).context)
        checkEntryContext(ClassDiagramParser().parse(classes).context);
        checkEntryContext(renderer.parseClassDiagram(classes).context)
        checkEntryContext(ErDiagramParser().parse(er).context);
        checkEntryContext(renderer.parseErDiagram(er).context)
        checkEntryContext(GanttParser().parse(gantt).context);
        checkEntryContext(renderer.parseGantt(gantt).context)
        checkEntryContext(PieParser().parse(pie).context);
        checkEntryContext(renderer.parsePie(pie).context)
        checkEntryContext(MindmapParser().parse(mind).context);
        checkEntryContext(renderer.parseMindmap(mind).context)
        checkEntryContext(StateDiagramParser().parse(state).context);
        checkEntryContext(renderer.parseStateDiagram(state).context)
        @Expect(renderer.parseFlowchart(flow).diagram.nodes.size, 2)
        @Expect(renderer.parsePie(pie).diagram.slices.size, 1)
        @Expect(renderer.parseMindmap(mind).diagram.nodes.size, 2)
        @Expect(renderer.parseSequence(sequence).diagram.title, Some("Front title"))
        for (source in [flow, sequence, classes, er, gantt, pie, mind, state]) {
            @Expect(renderer.renderSvg(source).supported, true)
            @Expect(renderer.renderMarkitHtml(source).supported, true)
        }
    }
    @TestCase
    func originalSpansAndLegacyRenderDiagnosticsUseOriginalBytesAndLines() {
        let source = "\u{FEFF}---\r\nconfig: {fontFamily: Arial}\r\n---\r\n%%{wrap}%%\r\nflowchart LR\r\nA -->\r\n"
        let renderer = MermaidRenderer();
        let parsed = renderer.parseFlowchart(source)
        @Expect(parsed.hasErrors(), true)
        let details = parsed.structuredDiagnostics
        @Expect(details[0].code, "flow.syntax")
        @Expect(details[0].span.startByte, source.size)
        @Expect(details[0].span.endByte, source.size)
        let result = renderer.renderSvg(source)
        @Expect(result.supported, false)
        @Expect(result.diagnostics[0].contains("flow.syntax [bytes"), true)
        @Expect(result.diagnostics[0].contains("line 7, column 1"), true)
        let plain = renderer.renderSvg("flowchart LR\nA -->")
        @Expect(plain.diagnostics[0].contains("flow.syntax [bytes"), true)
        @Expect(plain.diagnostics[0].contains("line 2, column 6"), true)
    }
    @TestCase
    func metadataLookingStringsNotesAndMembersRemainIntact() {
        let preprocessor = MermaidSourcePreprocessor()
        let flow = "flowchart TD\nA[\"line1\naccTitle: literal\nline3\"]"
        let note = "stateDiagram-v2\nstate A\nnote right of A\naccTitle: literal\nend note"
        let member = "classDiagram\nclass A {\naccTitle: literal\n}"
        for (source in [flow, note, member]) {
            let context = preprocessor.prepare(source)
            @Expect(context.body, source)
            @Expect(context.metadata.accTitle.isNone(), true)
        }
        let literal = "flowchart TD\nA[\"%%{init: {'fontSize':99}}%%\"]"
        let context = preprocessor.prepare(literal)
        @Expect(context.body, literal)
        @Expect(context.config.fontSize, Some(16.0))
        @Expect(context.isExplicit("fontSize"), false)
        @Expect(context.hasErrors(), false)
    }
    @TestCase
    func warningDoesNotFailChartAndSourceMetadataDoesNotBecomeNodes() {
        let source = "---\nconfig: {unknownOption: null}\n---\nflowchart LR\naccTitle : Caption\nA-->B"
        let parsed = MermaidRenderer().parseFlowchart(source)
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.nodes.size, 2)
        @Expect(parsed.context.metadata.accTitle, Some("Caption"))
        @Expect(parsed.structuredDiagnostics[0].code, "config.unknown")
        let result = MermaidRenderer().renderSvg(source)
        @Expect(result.supported, true)
        @Expect(result.diagnostics[0].startsWith("warning config.unknown [bytes"), true)
    }
    @TestCase
    func allOutputEntrypointsAndGenerationWrappersRetainConfiguration() {
        let source = entryWrapped("pie\n\"A\":1");
        let renderer = MermaidRenderer()
        let options = MermaidRenderOptions(idPrefix: "entry-pie", nowMillis: Some(0), timeZone: Some("UTC"))
        let svg = renderer.renderSvg(source, options: options)
        let out = ByteBuffer();
        let streamed = renderer.renderSvgToStream(source, out, options: options)
        @Expect(streamed.svg, svg.svg)
        @Expect(String.fromUtf8(readToEnd(out)), svg.svg)
        let file = renderer.renderSvgFile(source,
            Path("target/test-output/config-entry.svg"), options: options)
        @Expect(file.svg, svg.svg)
        @Expect(String.fromUtf8(File.readFrom(Path("target/test-output/config-entry.svg"))), svg.svg)
        let htmlOptions = MermaidHtmlOptions(idPrefix: "entry-pie", nowMillis: Some(0), timeZone: Some("UTC"))
        let html = renderer.renderMarkitHtml(source, options: htmlOptions)
        let htmlOut = ByteBuffer();
        let htmlStream = renderer.renderMarkitHtmlToStream(source, htmlOut, options: htmlOptions)
        @Expect(htmlStream.html, html.html)
        @Expect(String.fromUtf8(readToEnd(htmlOut)), html.html)
        @Expect(renderer.renderSvgIfCurrent(source, options, {=>true}).getOrThrow().svg, svg.svg)
        @Expect(renderer.renderMarkitHtmlIfCurrent(source, htmlOptions, {=>true}).getOrThrow().html, html.html)
        @Expect(renderer.renderSvgIfCurrent(source, options, {=>false}).isNone(), true)
    }
    @TestCase
    func hostLimitsAndBadGraphsAreIsolatedBetweenGoodGraphs() {
        let renderer = MermaidRenderer();
        let host = MermaidConfig();
        host.maxEdges = Some(0)
        let limited = renderer.renderSvg("flowchart LR\nA-->B",
            options: MermaidRenderOptions(config: host, errorSvg: false))
        @Expect(limited.supported, false)
        @Expect(limited.svg, "")
        @Expect(limited.diagnostics[0].contains("source.max-edges"), true)
        let bad = renderer.renderSvg("---\nconfig: {x: 1, x: 2}\n---\npie\n\"A\":1")
        @Expect(bad.supported, false)
        @Expect(renderer.renderSvg("pie\n\"Good before\":1").supported, true)
        @Expect(renderer.renderSvg("pie\n\"Good after\":1").supported, true)
        let invalidWidth = renderer.renderSvg("flowchart LR\nA-->B",
            options: MermaidRenderOptions(availableWidth: Some(0.0)))
        @Expect(invalidWidth.supported, false)
        @Expect(invalidWidth.diagnostics[0].contains("render.available-width"), true)
    }
    @TestCase
    func sameBodyDifferentOriginalMetadataAndDiagnosticsNeverLeak() {
        let cache = MermaidRenderCache();
        let renderer = MermaidRenderer(cache: cache)
        let first = "---\ntitle: Alpha\n---\npie\n\"X\":1"
        let second = "---\ntitle: Beta\n---\npie\n\"X\":1"
        let third = "---\ntitle: Beta\n---\n%%{init:{\"unknownMeta\":1}}%%\npie\n\"X\":1"
        let a = renderer.renderSvg(first);
        let b = renderer.renderSvg(second);
        let c = renderer.renderSvg(third)
        @Expect(a.svg.contains("Alpha"), true)
        @Expect(b.svg.contains("Beta"), true)
        @Expect(c.diagnostics[0].contains("config.unknown"), true)
        @Expect(renderer.renderSvg(first).diagnostics.isEmpty(), true)
        @Expect(cache.stats.parseCalls, 3)
        let html = renderer.renderMarkitHtml(second)
        @Expect(html.html.count("<svg"), 1)
        @Expect(html.html.contains("var(--mmd-"), true)
        @Expect(renderer.renderSvg(first).svg, a.svg)
    }
    @TestCase
    func sameOriginalHostPaintFontRevisionAndWidthInvalidateOnlyRequiredLayers() {
        let cache = MermaidRenderCache();
        let renderer = MermaidRenderer(cache: cache);
        let source = "flowchart LR\nA-->B"
        renderer.renderSvg(source)
        let red = MermaidConfig();
        let colors = HashMap<String, MermaidThemeValue>();
        colors["primaryColor"] = MermaidThemeValue.Text("red")
        red.themeVariables = Some(colors)
        renderer.renderSvg(source, options: MermaidRenderOptions(config: red))
        @Expect(cache.stats.parseCalls, 1)
        @Expect(cache.stats.layoutCalls, 1)
        @Expect(cache.stats.writerCalls, 2)
        colors["primaryColor"] = MermaidThemeValue.Text("blue")
        red.themeVariables = Some(colors)
        renderer.renderSvg(source, options: MermaidRenderOptions(config: red))
        @Expect(cache.stats.parseCalls, 1)
        @Expect(cache.stats.layoutCalls, 1)
        @Expect(cache.stats.writerCalls, 3)
        renderer.renderSvg(source, options: MermaidRenderOptions(config: red, availableWidth: Some(320.0)))
        @Expect(cache.stats.layoutCalls, 2)
        renderer.renderSvg(source,
            options: MermaidRenderOptions(config: red, availableWidth: Some(320.0), fontRevision: "font-v2"))
        @Expect(cache.stats.parseCalls, 1)
        @Expect(cache.stats.layoutCalls, 3)
    }
    @TestCase
    func transientWarningsAreNotStuckInHtmlOrSvgCache() {
        let renderer = MermaidRenderer(cache: MermaidRenderCache());
        let source = "flowchart LR\nA-->B"
        @Expect(renderer.renderMarkitHtml(source).diagnostics.isEmpty(), true)
        let invalid = MermaidConfig();
        invalid.look = Some("invalid-look")
        @Expect(renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(config: invalid)).diagnostics.isEmpty(), false)
        @Expect(renderer.renderMarkitHtml(source).diagnostics.isEmpty(), true)
        @Expect(renderer.renderSvg(source, options: MermaidRenderOptions(config: invalid)).diagnostics.isEmpty(), false)
        @Expect(renderer.renderSvg(source).diagnostics.isEmpty(), true)
    }
    @TestCase
    func repairedHostTimeZoneDoesNotReuseCachedSourceErrorsAndCssStaysCss() {
        let renderer = MermaidRenderer(cache: MermaidRenderCache());
        let source = "flowchart LR\nA-->B"
        let invalid = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(timeZone: Some("NoSuch/Zone")))
        @Expect(invalid.supported, false)
        let valid = renderer.renderMarkitHtml(source)
        @Expect(valid.supported, true)
        @Expect(valid.diagnostics.isEmpty(), true)
        let theme = MermaidConfig();
        theme.theme = Some("dark")
        let explicitTheme = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(config: theme))
        @Expect(explicitTheme.html.count("<svg"), 1)
        @Expect(explicitTheme.html.contains("var(--mmd-"), true)
    }
}
