package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.{MermaidRenderer, MermaidRenderCache}
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor
import mermaid4cj.svg.{mermaidSvgMetadata, mermaidSvgMetadataIdentity}
import mermaid4cj.svg.xml.XmlWriter

@Test
@Tag[MermaidOutputTitle]
class MermaidOutputTitleTests {
    @TestCase
    func xmlWriterEscapesValuesAndWritesNestedAndEmptyElements() {
        let out = StringBuilder()
        let writer = XmlWriter(out)
        writer.start("svg")
        writer.attribute("xml:lang", "zh")
        writer.attribute("data-value", "\"&'\t\n\r")
        writer.identifier("data-id", "\"&'")
        writer.start("title")
        writer.text("A & < B > C\r\n中文\u{0001}")
        writer.end()
        writer.start("rect")
        writer.end()
        writer.end()
        @Expect(out.toString(), "<svg xml:lang=\"zh\" data-value=\"&quot;&amp;&#39;&#9;&#10;&#13;\" data-id=\"&quot;&amp;'\">" +
            "<title>A &amp; &lt; B &gt; C&#13;\n中文\u{FFFD}</title><rect/></svg>")
    }

    @TestCase
    func sharedEnvelopeKeepsMetadataInCachedAndTypedOutput() {
        let renderer = MermaidRenderer(cache: Some(MermaidRenderCache()))
        let options = MermaidRenderOptions(idPrefix: "doc&\"", title: Some("A & B"),
            nowMillis: 1704110400000, timeZone: "UTC")
        let cases = [
            (DiagramKind.Gantt, "gantt\naccDescr: Host description\ndateFormat YYYY-MM-DD\ntodayMarker off\nsection Work\nA:a,2024-01-01,1d"),
            (DiagramKind.Pie, "pie\naccDescr: Host description\n\"A\": 3"),
            (DiagramKind.Mindmap, "mindmap\n  Root\n    Branch"),
            (DiagramKind.State, "stateDiagram-v2\naccDescr: Host description\n  A --> B"),
            (DiagramKind.Er, "erDiagram\naccDescr: Host description\n  A ||--o{ B : owns")
        ]
        for ((kind, source) in cases) {
            let raw = renderer.renderSvg(source, options: options)
            @Expect(raw.supported, true)
            @Expect(renderer.renderSvg(source, options: options).svg, raw.svg)
            let typed = match (kind) {
                case DiagramKind.Gantt => renderer.renderGanttSvg(renderer.parseGantt(source), options: options)
                case DiagramKind.Pie => renderer.renderPieSvg(renderer.parsePie(source), options: options)
                case DiagramKind.Mindmap => renderer.renderMindmapSvg(renderer.parseMindmap(source), options: options)
                case DiagramKind.State => renderer.renderStateSvg(renderer.parseStateDiagram(source), options: options)
                case _ => renderer.renderErSvg(renderer.parseErDiagram(source), options: options)
            }
            @Expect(typed.supported, true)
            let html = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(title: Some("A & B"),
                idPrefix: "doc&\"", nowMillis: 1704110400000, timeZone: "UTC"))
            @Expect(html.supported, true)
            let role = match (kind) {
                case DiagramKind.Gantt => "role=\"graphics-document document\" aria-roledescription=\"gantt\""
                case DiagramKind.Pie => "role=\"graphics-document document\" aria-roledescription=\"pie\""
                case DiagramKind.Mindmap => "role=\"graphics-document document\" aria-roledescription=\"mindmap\""
                case _ => "role=\"img\""
            }
            for ((output, suffix, idSuffix) in [(raw.svg, "", ""), (typed.svg, "", ""), (html.html, "-css", "2d637373")]) {
                let metadataId = "mmd-a11y-646f632622" + idSuffix
                @Expect(output.contains("<svg xmlns=\"http://www.w3.org/2000/svg\" class="), true)
                let outputRole = if (suffix.isEmpty()) {
                    role
                } else {
                    @Expect(output.contains("style=\"max-width:100%;height:auto;"), true)
                    match (kind) {
                        case DiagramKind.State =>
                            @Expect(output.contains("class=\"state-region-dividers\""), false)
                            "role=\"graphics-document document\" aria-roledescription=\"state\""
                        case DiagramKind.Er => "role=\"graphics-document document\" aria-roledescription=\"er\""
                        case _ => role
                    }
                }
                @Expect(output.contains(" " + outputRole), true)
                @Expect(output.contains(" id=\"doc&amp;&quot;${suffix}\""), suffix.isEmpty())
                @Expect(output.contains("aria-labelledby=\"${metadataId}-title\""), true)
                @Expect(output.split("<title id=\"${metadataId}-title\">A &amp; B</title>").size, 2)
                if (let DiagramKind.Mindmap <- kind) {
                    @Expect(output.contains("aria-describedby="), false)
                } else {
                    @Expect(output.contains("aria-describedby=\"${metadataId}-description\""), true)
                    @Expect(output.split("<desc id=\"${metadataId}-description\">Host description</desc>").size, 2)
                }
                @Expect(output.split("</svg>").size, 2)
            }
        }
    }

    @TestCase
    func stateHtmlPreservesExplicitTextAndUsesContrastForEnclosedEdges() {
        let renderer = MermaidRenderer()
        let config = MermaidConfig()
        config.fontFamily = Some("Arial")
        config.fontSize = Some(16.0)
        let options = MermaidHtmlOptions(config: config)
        let labels = renderer.renderMarkitHtml("stateDiagram-v2\nA --> B\nstyle A color:#ffffff", options: options)
        @Expect(labels.supported, true)
        @Expect(labels.html.contains("style=\"fill:#ffffff;\""), true)
        let nested = renderer.renderMarkitHtml("stateDiagram-v2\nstate Active {\n[*] --> A\n}\nstyle Active fill:#111827",
            options: options)
        @Expect(nested.supported, true)
        @Expect(nested.html.contains("style=\"fill:#111827;\""), true)
        @Expect(nested.html.contains("stroke=\"var(--mmd-fg-on-dark,#fff)\" data-id=\"edge0\""), true)
        @Expect(nested.html.contains("fill=\"var(--mmd-fg-on-dark,#fff)\" stroke=\"none\""), true)
    }

    @TestCase
    func stateHtmlUsesNominalRectangularLayoutForAuthoredStroke() {
        let renderer = MermaidRenderer()
        let config = MermaidConfig()
        config.fontFamily = Some("Arial")
        config.fontSize = Some(16.0)
        let source = "stateDiagram-v2\n[*] --> S\nS --> [*]\nclassDef author fill:#faf0e0,stroke:#404040,stroke-width:2px\nclass S author"
        let html = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(config: config))
        @Expect(html.supported, true)
        @Expect(html.html.contains("viewBox=\"0 0 72 180\""), true)
        @Expect(html.html.contains("style=\"fill:#faf0e0;stroke:#404040;stroke-width:2px;\""), true)
        @Expect(html.html.contains("d=\"M36,22L36,59\""), true)
    }

    @TestCase
    func stateHtmlWritesOrdinaryRoutePairsWithoutChangingStandaloneFormat() {
        let renderer = MermaidRenderer()
        let config = MermaidConfig()
        config.fontFamily = Some("Arial")
        config.fontSize = Some(16.0)
        let source = "stateDiagram-v2\n[*] --> Idle\nIdle --> Running : start\nRunning --> Idle : stop\nRunning --> [*]\n"
        let html = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(config: config))
        let svg = renderer.renderSvg(source, options: MermaidRenderOptions(config: config))
        @Expect(html.supported, true)
        @Expect(svg.supported, true)
        @Expect(html.html.contains("d=\"M55.04,22L55.04,59\""), true)
        @Expect(html.html.contains("d=\"M82.46,179L82.46,132C82.46,126.38 63.04,126.38 63.04,120.75L63.04,117\""), true)
        @Expect(html.html.contains("d=\"M55.04,66L51.68,58L58.4,58Z\" fill=\"var(--_l)\" stroke=\"none\""), true)
        @Expect(html.html.count("class=\"state-arrow\""), 4)
        @Expect(html.html.contains("marker-end="), false)
        @Expect(svg.svg.contains("d=\"M55.0361 22L55.0361 59\""), true)
        @Expect(svg.svg.contains("marker-end="), true)
        config.state.arrowMarkerAbsolute = Some(true)
        let absolute = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(config: config,
            baseUri: "https://example.com/state"))
        @Expect(absolute.supported, true)
        @Expect(absolute.html.count("class=\"state-arrow\""), 4)
        @Expect(absolute.html.contains("marker-end="), false)
    }

    @TestCase
    func stateHtmlComposesClassicTitleAboveMeasuredGraph() {
        let config = MermaidConfig()
        config.fontFamily = Some("Arial")
        config.fontSize = Some(16.0)
        let renderer = MermaidRenderer()
        let source = "---\ntitle: Simple sample\n---\nstateDiagram-v2\n" +
            "[*] --> Still\nStill --> [*]\nStill --> Moving\nMoving --> Still\nMoving --> Crash\nCrash --> [*]\n"
        let result = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(config: config))
        @Expect(result.supported, true)
        @Expect(result.html.contains("viewBox=\"0 0 129 392\""), true)
        let title = result.html.indexOf("class=\"state-diagram-title\"").getOrThrow()
        let edge = result.html.indexOf("class=\"state-transition\"").getOrThrow()
        @Expect(title < edge, true)
        @Expect(result.html[title..edge].contains("translate(0.5,36)"), true)
        let standalone = renderer.renderSvg(source, options: MermaidRenderOptions(config: config))
        @Expect(standalone.svg.contains("viewBox=\"-0.5 -36 129 392\""), true)
    }

    @TestCase
    func stateHtmlPreservesCompositeAvoidanceRouteAndMarkerReference() {
        let config = MermaidConfig()
        config.fontFamily = Some("Arial")
        config.fontSize = Some(16.0)
        let source = "stateDiagram-v2\nstate Active {\n  Idle\n}\nInactive --> Idle: ACT\nActive --> Active: LOG\n"
        let result = MermaidRenderer().renderMarkitHtml(source, options: MermaidHtmlOptions(config: config))
        @Expect(result.supported, true)
        @Expect(result.html.contains("viewBox=\"0 0 245 241\""), true)
        @Expect(result.html.contains("d=\"M124.46,52C124.46,78.97 102.34,95.5 66.23,95.5C30.13,95.5 8,108.71 8,130.25C8,151.79 30.13,165 66.23,165C102.34,165 124.46,165.38 124.46,166\""), true)
        @Expect(result.html.contains("d=\"M169.36,169C195.36,161 195.36,193 176.05,187.06\""), true)
        @Expect(result.html.count("class=\"state-arrow\""), 2)
        @Expect(result.html.contains("marker-end="), false)
    }

    @TestCase
    func callerEqualFrontTitleDoesNotAliasLaterBodyFallbackInRawCache() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: Some(cache))
        let source = "---\ntitle: Front A\n---\nsequenceDiagram\ntitle Body B\nA->>B: keep"
        let fallback = renderer.renderSvg(source)
        let explicit = renderer.renderSvg(source, options: MermaidRenderOptions(title: Some("Front A")))
        let repeated = renderer.renderSvg(source)
        @Expect(fallback.supported, true); @Expect(explicit.supported, true)
        @Expect(fallback.svg.contains("-title\">Body B</title>"), true)
        @Expect(explicit.svg.contains("-title\">Front A</title>"), true)
        @Expect(repeated.svg, fallback.svg)
        @Expect(cache.stats.parseCalls, 1)
        @Expect(cache.stats.writerCalls, 2)
    }
    @TestCase
    func optionClonesPreserveOriginalCallerIntentAcrossContextRebinding() {
        let first = MermaidSourcePreprocessor().prepare("---\ntitle: First\n---\nflowchart LR\nA-->B")
        let second = MermaidSourcePreprocessor().prepare("---\ntitle: Second\n---\nflowchart LR\nA-->B")
        let fallback = MermaidRenderOptions().withSourceContext(first)
        let caller = MermaidRenderOptions(title: Some("First")).withSourceContext(first)
        @Expect(fallback.title, Some("First"))
        @Expect(fallback.withSiteConfig(second.siteConfig, Some(second.nowMillis), Some(second.timeZone)).withSourceContext(second).title, Some("Second"))
        @Expect(caller.withSiteConfig(second.siteConfig, Some(second.nowMillis), Some(second.timeZone)).withSourceContext(second).title, Some("First"))
    }
    @TestCase
    func frontMatterAndInlineTitlesReachActualAccessibleSvg() {
        let renderer = MermaidRenderer()
        let front = renderer.renderSvg("---\ntitle: Front only\n---\nflowchart LR\nA-->B")
        let inline = renderer.renderSvg("sequenceDiagram\ntitle Inline only\nA->>B: keep")
        @Expect(front.supported, true); @Expect(inline.supported, true)
        @Expect(front.svg.contains("-title\">Front only</title>"), true)
        @Expect(inline.svg.contains("-title\">Inline only</title>"), true)
    }
    @TestCase
    func repeatedBodySourceOrderAndHtmlCallerFallbackStaySeparate() {
        let renderer = MermaidRenderer(cache: Some(MermaidRenderCache()))
        let source = "---\ntitle: Front A\n---\nsequenceDiagram\ntitle First body\ntitle: Last body\nA->>B: keep"
        let fallback = renderer.renderMarkitHtml(source)
        let explicit = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(title: Some("Front A")))
        let repeated = renderer.renderMarkitHtml(source)
        @Expect(fallback.supported, true); @Expect(explicit.supported, true)
        @Expect(fallback.html.contains("-title\">Last body</title>"), true)
        @Expect(explicit.html.contains("-title\">Front A</title>"), true)
        @Expect(repeated.html, fallback.html)
        @Expect(fallback.html.split("<svg").size, 2)
    }
    @TestCase
    func metadataRestoresOnlyInternalWireMarkersWithoutReinterpretingJoinedText() {
        let input = ["#59;", "&#59;", "&amp;", "ﬂ°°59¶ß", "<b>X</b>", "A & B", "&ﬂ°°59¶ß", "ﬂ°amp¶ß#59;", "ﬂ°°38¶ßamp;"]
        let expected = ["#59;", "&#59;", "&amp;", ";", "<b>X</b>", "A & B", "&;", "&#59;", "&amp;"]
        for (i in 0..input.size) { @Expect(mermaidMetadataPlainText(input[i]), expected[i]) }
        @Expect(mermaidMetadataPlainText("xﬂ°unknown¶ß中文"), "x&unknown;中文")
        @Expect(mermaidMetadataPlainText("ﬂ°°0¶ß"), "�")
        @Expect(mermaidMetadataPlainText("ﬂ°°1114112¶ß"), "�")
        @Expect(mermaidMetadataPlainText("orphan ﬂ°amp"), "orphan &")
        // Expected strings come from27 actual fixed-Mermaid DB-to-DOM controls.
        let officialWire = ["ﬂ°°0¶ß", "ﬂ°°1114112¶ß", "ﬂ°°55296¶ß", "ﬂ°°128¶ß", "ﬂ°°13¶ß", "ﬂ°x80¶ß", "ﬂ°°x80¶ß", "ﬂ°unknown¶ß", "ﬂ°amp", "ﬂ°¶ß", "ﬂ°°¶ß", "ﬂ°°-1¶ß", "ﬂ°°38¶ßamp;", "ﬂ°amp¶ßﬂ°°59¶ß", "ﬂ°notit¶ß", "ﬂ°ampx¶ß", "ﬂ°copyx¶ß", "¶ß", "ﬂ°°123abc¶ß", "ﬂ°°x80z¶ß", "ﬂ°amp x", "ﬂ°°128", "ﬂ°amp;tail", "ﬂ°Nabla;tail¶ß", "ﬂ°°59;tail¶ß", "ﬂ°°59;¶ß", "ﬂ°nabla;tail¶ß"]
        let officialPlain = ["�", "�", "�", "€", "\r", "&x80;", "€", "&unknown;", "&", "&;", "&#;", "&#-1;", "&amp;", "&;", "¬it;", "&x;", "©x;", ";", "{abc;", "€z;", "& x", "€", "&tail", "&Nabla;tail;", ";tail;", ";;", "∇tail;"]
        for (i in 0..officialWire.size) { @Expect(mermaidMetadataPlainText(officialWire[i]), officialPlain[i]) }
        // The existing normal label path retains its own single entity decoding.
        @Expect(MermaidLabelParser.parse("&amp;", MermaidLabelProfile(MermaidLabelSyntax.Plain)).plainText(), "&")
        @Expect(MermaidLabelParser.parse("&amp;", MermaidLabelProfile(MermaidLabelSyntax.Literal)).plainText(), "&amp;")
    }
    @TestCase
    func sameRawCallerMarkerAndMetadataFallbackProduceDifferentCacheEntries() {
        let renderer = MermaidRenderer(cache: Some(MermaidRenderCache()))
        for (value in ["ﬂ°°59¶ß", "ﬂ°amp¶ß#59;"]) {
            let source = "---\ntitle: '" + value + "'\n---\nflowchart LR\nA-->B"
            let fallback = renderer.renderSvg(source)
            let caller = renderer.renderSvg(source, options: MermaidRenderOptions(title: Some(value)))
            @Expect(fallback.supported, true); @Expect(caller.supported, true)
            @Expect(fallback.svg == caller.svg, false)
            @Expect(caller.svg.contains(value), true)
            @Expect(fallback.svg, renderer.renderSvg(source).svg)
        }
    }
    @TestCase
    func sourceAccTitleIncludingEmptyWinsGeneralTitleFallbackAndEscapesOnce() {
        let context = MermaidSourcePreprocessor().prepare("flowchart LR\nA-->B")
            .withMetadata(MermaidMetadata(title: Some("Visible"), accTitle: Some(""), accDescription: Some("&amp; ﬂ°°59¶ß <b>X</b>")))
        let options = MermaidRenderOptions(title: Some("Caller")).withSourceContext(context)
        let svg = mermaidSvgMetadata("<svg><title>Old</title><desc>Old description</desc><g><title>Node tooltip</title><path/></g></svg>", options)
        @Expect(svg.contains("-title\"></title>"), true)
        @Expect(svg.contains("Caller"), false)
        @Expect(svg.contains("Old"), false)
        @Expect(svg.contains("&amp;amp; ; &lt;b&gt;X&lt;/b&gt;"), true)
        @Expect(svg.contains("<title>Node tooltip</title>"), true)
        @Expect(svg.split("<title").size, 3)
        @Expect(svg.split("<desc").size, 2)
    }
    @TestCase
    func accessibleIdsEncodePrefixAndReplaceRootAttributesWithoutTouchingTooltips() {
        let options = MermaidRenderOptions(idPrefix: "a :\"<>中文", title: Some("A & B"))
        let svg = mermaidSvgMetadata("<svg aria-labelledby='old' aria-describedby=\"stale\"><title/><g><title>tip</title></g></svg>", options)
        @Expect(svg.contains("aria-labelledby=\"mmd-a11y-"), true)
        @Expect(svg.contains("aria-describedby"), false)
        @Expect(svg.contains("a :"), false)
        @Expect(svg.contains("-title\">A &amp; B</title>"), true)
        @Expect(svg.contains("<title>tip</title>"), true)
        @Expect(svg.split("aria-labelledby").size, 2)
        @Expect(mermaidSvgMetadataIdentity(options) == mermaidSvgMetadataIdentity(MermaidRenderOptions(title: Some("Different"))), false)
    }
    @TestCase
    func xmlDisallowedMetadataUsesReplacementAndTypedWarningAtItsOriginalSpan() {
        let renderer = MermaidRenderer()
        let original = renderer.parseFlowchart("flowchart LR\nA-->B")
        let span = MermaidSourceSpan(4, 9)
        for (wire in ["ﬂ°°1¶ß", "ﬂ°°31¶ß", "ﬂ°°65534¶ß", "ﬂ°°65535¶ß", "ﬂ°°11¶ß"]) {
            let context = original.context.withMetadata(MermaidMetadata(accTitle: Some(wire), accTitleSpan: Some(span)))
            let parsed = FlowParseResult(original.diagram, context: Some(context))
            let result = renderer.renderFlowchartSvg(parsed)
            @Expect(result.supported, true)
            @Expect(result.svg.contains("-title\">�</title>"), true)
            @Expect(result.diagnostics.size, 1)
            @Expect(result.diagnostics[0].startsWith("warning metadata.xml-codepoint"), true)
            @Expect(result.diagnostics[0].contains("[bytes 4..9;"), true)
        }
        let cr = original.context.withMetadata(MermaidMetadata(accTitle: Some("ﬂ°°13¶ß")))
        let result = renderer.renderFlowchartSvg(FlowParseResult(original.diagram, context: Some(cr)))
        @Expect(result.svg.contains("-title\">&#13;</title>"), true)
    }
    @TestCase
    func rawCachedSvgAndHtmlKeepHostAndMetadataWarningsOnceAndRepairThem() {
        let renderer = MermaidRenderer(cache: Some(MermaidRenderCache()))
        let source = "---\ntitle: 'ﬂ°°1¶ß'\n---\nflowchart LR\nA-->B"
        let invalid = MermaidConfig(); invalid.look = Some("invalid-look")
        let svgOptions = MermaidRenderOptions(config: invalid)
        let htmlOptions = MermaidHtmlOptions(config: invalid)
        let firstSvg = renderer.renderSvg(source, options: svgOptions)
        let firstHtml = renderer.renderMarkitHtml(source, options: htmlOptions)
        let cachedSvg = renderer.renderSvg(source, options: svgOptions)
        let cachedHtml = renderer.renderMarkitHtml(source, options: htmlOptions)
        @Expect(firstSvg.supported, true); @Expect(firstHtml.supported, true)
        @Expect(firstSvg.svg.contains("-title\">�</title>"), true)
        @Expect(firstHtml.html.contains("-title\">�</title>"), true)
        @Expect(firstSvg.diagnostics.size, 2); @Expect(firstHtml.diagnostics.size, 2)
        @Expect(cachedSvg.diagnostics.size, 2); @Expect(cachedHtml.diagnostics.size, 2)
        @Expect(cachedSvg.svg, firstSvg.svg); @Expect(cachedHtml.html, firstHtml.html)
        var metadataSvg: Int64 = 0; var metadataHtml: Int64 = 0
        for (message in firstSvg.diagnostics) {
            @Expect(message.startsWith("warning "), true)
            if (message.startsWith("warning metadata.xml-codepoint")) { metadataSvg++ }
        }
        for (message in firstHtml.diagnostics) {
            @Expect(message.startsWith("warning "), true)
            if (message.startsWith("warning metadata.xml-codepoint")) { metadataHtml++ }
        }
        @Expect(metadataSvg, 1); @Expect(metadataHtml, 1)
        for (i in 0..firstSvg.diagnostics.size) { @Expect(cachedSvg.diagnostics[i], firstSvg.diagnostics[i]) }
        for (i in 0..firstHtml.diagnostics.size) { @Expect(cachedHtml.diagnostics[i], firstHtml.diagnostics[i]) }
        let repairedSvg = renderer.renderSvg(source)
        let repairedHtml = renderer.renderMarkitHtml(source)
        @Expect(repairedSvg.diagnostics.size, 1); @Expect(repairedHtml.diagnostics.size, 1)
        @Expect(repairedSvg.diagnostics[0].startsWith("warning metadata.xml-codepoint"), true)
        @Expect(repairedHtml.diagnostics[0].startsWith("warning metadata.xml-codepoint"), true)
        @Expect(renderer.renderSvg("flowchart LR\nA-->B").diagnostics.size, 0)
        @Expect(renderer.renderMarkitHtml("flowchart LR\nA-->B").diagnostics.size, 0)
    }
    @TestCase
    func errorSvgKeepsItsAccessibleErrorWhenMetadataIsEmpty() {
        let result = MermaidRenderer().renderSvg("not a supported diagram", options: MermaidRenderOptions(title: Some("")))
        @Expect(result.supported, false)
        @Expect(result.svg.contains("<title>Unsupported Mermaid diagram</title>"), true)
        @Expect(result.svg.contains("aria-labelledby"), false)
    }
}
