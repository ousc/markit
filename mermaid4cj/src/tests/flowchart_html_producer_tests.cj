package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.core.mermaidNormalizeHtmlFragment
import mermaid4cj.parser.FlowchartParser

private func htmlProducerNodeText(node: FlowNode): String {
    return match (node.facts.labelValue.getOrThrow()) {
        case FlowLabelValue.Text(text) => text
        case _ => throw IllegalStateException("Expected canonical string label")
    }
}

@Test
@Tag[MermaidFlowHtmlProducer]
class FlowHtmlProducerTests {
    @TestCase
    func classicLabelsNormalizeButTypedMetadataLabelsKeepTheirOwnFactsAndSourceSpans() {
        let source = "flowchart LR\nA[<a>]\nB(<)\nC@{label: '<a>'}"
        let parsed = FlowchartParser().parse(source)
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.nodes.size, 3)
        @Expect(htmlProducerNodeText(parsed.diagram.nodes[0]), "<a></a>")
        @Expect(htmlProducerNodeText(parsed.diagram.nodes[1]), "&lt;")
        @Expect(htmlProducerNodeText(parsed.diagram.nodes[2]), "<a>")
        @Expect(parsed.diagram.nodes[1].labelText, Some("<"))
        @Expect(parsed.context.original, source)
        let label = parsed.diagram.nodes[0].facts.labelSpan.getOrThrow()
        @Expect(source[label.startByte..label.endByte], "<a>")
        let typed = parsed.diagram.nodes[2].facts.labelSpan.getOrThrow()
        @Expect(source[typed.startByte..typed.endByte], "<a>")
        // Four dispatch sites and the direct typed path are independently
        // observed in html-producer-dispatch-controls.json, both profiles.
        let edge = FlowchartParser().parse("flowchart LR\nA-->|<a>|B")
        @Expect(edge.hasErrors(), false)
        @Expect(edge.diagram.edges[0].facts.text, "<a></a>")
        let group = FlowchartParser().parse("flowchart LR\nsubgraph G [<a>]\nA\nend")
        @Expect(group.hasErrors(), false)
        @Expect(group.diagram.subgraphDefs[0].facts.titleText, Some("<a></a>"))
        let tooltip = FlowchartParser().parse("flowchart LR\nA\nclick A href \"https://example.test\" \"<a>\"")
        @Expect(tooltip.hasErrors(), false)
        @Expect(tooltip.diagram.nodes[0].facts.tooltip, Some("<a></a>"))
        let metadata = FlowchartParser().parse("flowchart LR\naccTitle: <a>\nA-->B")
        @Expect(metadata.hasErrors(), false)
        @Expect(metadata.context.metadata.accTitle, Some("<a>"))
        let targetSource = "flowchart LR\nA[\"<a href='https://example.test' target='_blank'>X</a>\"]"
        for (labels in [false, true]) {
            let config = MermaidConfig(); config.htmlLabels = Some(labels); config.securityLevel = Some("strict")
            let target = FlowchartParser().parse(targetSource, options: MermaidParseOptions(config: config))
            @Expect(target.hasErrors(), false)
            @Expect(htmlProducerNodeText(target.diagram.nodes[0]), if (labels) {
                "<a href=\"https://example.test\" rel=\"noopener\" target=\"_blank\">X</a>"
            } else { "<a href=\"https://example.test\">X</a>" })
        }
    }
    @TestCase
    func legacyConvenienceRestoresOnlyOneHtmlReferenceLayerAfterLiteralBreaks() {
        let rows: Array<(String, String)> = [
            ("&lt;", "<"), ("&amp;", "&"), ("&amp;lt;", "&lt;"),
            ("&amp;amp;", "&amp;"), ("a<br/>b", "a\nb"),
            ("a&lt;br&gt;b", "a<br>b"), ("中😀", "中😀"),
            ("ﬂ°°60¶ßbrﬂ°°62¶ß", "ﬂ°°60¶ßbrﬂ°°62¶ß"),
            ("&ﬂ°°128512¶ß", "&ﬂ°°128512¶ß")
        ]
        for ((canonical, expected) in rows) {
            let node = FlowNode("A", TextRange(0, 0), facts: FlowNodeFacts(labelValue: Some(FlowLabelValue.Text(canonical))))
            @Expect(node.labelText, Some(expected))
            @Expect(htmlProducerNodeText(node), canonical)
        }
        // Existing explicit legacy constructors remain verbatim without typed facts.
        @Expect(FlowNode("M", TextRange(0, 0), labelText: Some("&lt;")).labelText, Some("&lt;"))
    }
    @TestCase
    func mutableCanonicalArrayProjectionStaysLiveWithoutAnotherTextAuthority() {
        let labels: Array<FlowLabelAtom> = [FlowLabelAtom.Text("&lt;"), FlowLabelAtom.Number(7.0)]
        let facts = FlowNodeFacts(labelValue: Some(FlowLabelValue.Lines(labels)))
        let node = FlowNode("A", TextRange(0, 0), facts: facts)
        let reference = FlowNodeRef("A", TextRange(0, 0), facts: facts)
        @Expect(node.labelText, Some("<"))
        @Expect(reference.labelText, Some("<"))
        labels[0] = FlowLabelAtom.Text("a&lt;br&gt;b")
        @Expect(node.labelText, Some("a<br>b"))
        @Expect(reference.labelText, Some("a<br>b"))
        labels[0] = FlowLabelAtom.Text("a<br>b")
        @Expect(node.labelText, Some("a\nb"))
        @Expect(reference.labelText, Some("a\nb"))
        labels[0] = FlowLabelAtom.Number(3.0)
        @Expect(node.labelText.isNone(), true)
        @Expect(reference.labelText.isNone(), true)
    }

    @TestCase
    func initialHeadDecodedWhitespaceAndActualSafeHtmlTwoPassPreserveBodySemantics() {
        let rawRows: Array<(String, String, Bool)> = [
            ("<script>discard()</script> kept()", "kept()", false),
            ("<script>x</script>\u{9}kept()", "kept()", false),
            ("<script>x</script> \u{a}\u{c}kept()", "kept()", false),
            ("<style>discard</style> kept()", "kept()", false),
            ("<title>head</title> kept()", "kept()", false),
            ("<meta name='x' content='y'> kept()", "kept()", false),
            ("<head><script>x</script></head> kept()", "kept()", false),
            ("<!--comment--> kept()", "kept()", false),
            ("<!doctype html> kept()", "kept()", false),
            ("<b>f()</b> kept()", "<b>f()</b> kept()", false),
            ("<body> kept()", " kept()", false),
            ("<div> kept()</div>", "<div> kept()</div>", false),
            ("<script>x</script>&#32;kept()", "kept()", false),
            ("<script>x</script> &#x20;\u{9}kept()", "kept()", false),
            ("<script>x</script>&nbsp;kept()", "&nbsp;kept()", false),
            ("<script>x</script>\u{b}kept()", "\u{b}kept()", false),
            ("   <script>x</script> kept()", "   kept()", false),
            ("  text<b>x</b>", "  text<b>x</b>", false),
            ("&#32; <b>x</b>", "<b>x</b>", false),
            ("<b>x</b>&#32; kept()", "<b>x</b>  kept()", false),
            ("<table>&Tab;<tr><td>x</td></tr></table>", "<table>\u{9}<tbody><tr><td>x</td></tr></tbody></table>", false),
            ("<table>&#32;<tr><td>x</td></tr></table>", "<table> <tbody><tr><td>x</td></tr></tbody></table>", false),
            ("<table>&nbsp;<tr><td>x</td></tr></table>", "&nbsp;<table><tbody><tr><td>x</td></tr></tbody></table>", false),
            ("<body><title>head</title> kept()", "<title>head</title> kept()", false),
            ("<body><title>head</title> kept()", "<title>head</title> kept()", false),
            ("<body><title>head</title> kept()", "<title>head</title> kept()", false),
            ("<body><title>head</title> kept()", "kept()", true),
            ("<body><style>x</style> kept()", " kept()", false),
            ("<body><style>x</style> kept()", " kept()", false),
            ("<body><style>x</style> kept()", " kept()", false),
            ("<body><style>x</style> kept()", "kept()", true),
            ("<body><script>x</script> kept()", " kept()", false),
            ("<body><script>x</script> kept()", " kept()", false),
            ("<body><script>x</script> kept()", " kept()", false),
            ("<body><script>x</script> kept()", " kept()", true)
        ]
        for ((raw, expected, safeHtml) in rawRows) {
            @Expect(mermaidNormalizeHtmlFragment(raw, preserveLinkTarget: safeHtml), expected)
        }
        let publicRows: Array<(String, Bool, String, String)> = [
            ("flowchart TD\u{a}A[\"<script>discard()</script> kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<script>discard()</script> kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script>\u{9}kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script>\u{9}kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script> \u{a}\u{c}kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script> \u{a}\u{c}kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<style>discard</style> kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<style>discard</style> kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<title>head</title> kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<title>head</title> kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<meta name='x' content='y'> kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<meta name='x' content='y'> kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<head><script>x</script></head> kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<head><script>x</script></head> kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<!--comment--> kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<!--comment--> kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<!doctype html> kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<!doctype html> kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"<b>f()</b> kept()\"]\u{a}", false, "loose", "<b>f()</b> kept()"),
            ("flowchart TD\u{a}A[\"<b>f()</b> kept()\"]\u{a}", true, "loose", "<b>f()</b> kept()"),
            ("flowchart TD\u{a}A[\"<body> kept()\"]\u{a}", false, "loose", " kept()"),
            ("flowchart TD\u{a}A[\"<body> kept()\"]\u{a}", true, "loose", " kept()"),
            ("flowchart TD\u{a}A[\"<div> kept()</div>\"]\u{a}", false, "loose", "<div> kept()</div>"),
            ("flowchart TD\u{a}A[\"<div> kept()</div>\"]\u{a}", true, "loose", "<div> kept()</div>"),
            ("flowchart TD\u{a}A[\"<script>x</script>&#32;kept()\"]\u{a}", false, "loose", "&amp;\u{fb02}\u{b0}\u{b0}32\u{b6}\u{df}kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script>&#32;kept()\"]\u{a}", true, "loose", "&amp;\u{fb02}\u{b0}\u{b0}32\u{b6}\u{df}kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script> &#x20;\u{9}kept()\"]\u{a}", false, "loose", "&amp;\u{fb02}\u{b0}x20\u{b6}\u{df}\u{9}kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script> &#x20;\u{9}kept()\"]\u{a}", true, "loose", "&amp;\u{fb02}\u{b0}x20\u{b6}\u{df}\u{9}kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script>&nbsp;kept()\"]\u{a}", false, "loose", "&nbsp;kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script>&nbsp;kept()\"]\u{a}", true, "loose", "&nbsp;kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script>\u{b}kept()\"]\u{a}", false, "loose", "\u{b}kept()"),
            ("flowchart TD\u{a}A[\"<script>x</script>\u{b}kept()\"]\u{a}", true, "loose", "\u{b}kept()"),
            ("flowchart TD\u{a}A[\"   <script>x</script> kept()\"]\u{a}", false, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"   <script>x</script> kept()\"]\u{a}", true, "loose", "kept()"),
            ("flowchart TD\u{a}A[\"  text<b>x</b>\"]\u{a}", false, "loose", "text<b>x</b>"),
            ("flowchart TD\u{a}A[\"  text<b>x</b>\"]\u{a}", true, "loose", "text<b>x</b>"),
            ("flowchart TD\u{a}A[\"&#32; <b>x</b>\"]\u{a}", false, "loose", "&amp;\u{fb02}\u{b0}\u{b0}32\u{b6}\u{df} <b>x</b>"),
            ("flowchart TD\u{a}A[\"&#32; <b>x</b>\"]\u{a}", true, "loose", "&amp;\u{fb02}\u{b0}\u{b0}32\u{b6}\u{df} <b>x</b>"),
            ("flowchart TD\u{a}A[\"<b>x</b>&#32; kept()\"]\u{a}", false, "loose", "<b>x</b>&amp;\u{fb02}\u{b0}\u{b0}32\u{b6}\u{df} kept()"),
            ("flowchart TD\u{a}A[\"<b>x</b>&#32; kept()\"]\u{a}", true, "loose", "<b>x</b>&amp;\u{fb02}\u{b0}\u{b0}32\u{b6}\u{df} kept()"),
            ("flowchart TD\u{a}A[\"<table>&Tab;<tr><td>x</td></tr></table>\"]\u{a}", false, "loose", "<table>\u{9}<tbody><tr><td>x</td></tr></tbody></table>"),
            ("flowchart TD\u{a}A[\"<table>&Tab;<tr><td>x</td></tr></table>\"]\u{a}", true, "loose", "<table>\u{9}<tbody><tr><td>x</td></tr></tbody></table>"),
            ("flowchart TD\u{a}A[\"<table>&#32;<tr><td>x</td></tr></table>\"]\u{a}", false, "loose", "&amp;\u{fb02}\u{b0}\u{b0}32\u{b6}\u{df}<table><tbody><tr><td>x</td></tr></tbody></table>"),
            ("flowchart TD\u{a}A[\"<table>&#32;<tr><td>x</td></tr></table>\"]\u{a}", true, "loose", "&amp;\u{fb02}\u{b0}\u{b0}32\u{b6}\u{df}<table><tbody><tr><td>x</td></tr></tbody></table>"),
            ("flowchart TD\u{a}A[\"<table>&nbsp;<tr><td>x</td></tr></table>\"]\u{a}", false, "loose", "&nbsp;<table><tbody><tr><td>x</td></tr></tbody></table>"),
            ("flowchart TD\u{a}A[\"<table>&nbsp;<tr><td>x</td></tr></table>\"]\u{a}", true, "loose", "&nbsp;<table><tbody><tr><td>x</td></tr></tbody></table>"),
            ("flowchart TD\u{a}A[\"<body><title>head</title> kept()\"]\u{a}", false, "loose", "<title>head</title> kept()"),
            ("flowchart TD\u{a}A[\"<body><title>head</title> kept()\"]\u{a}", true, "loose", "<title>head</title> kept()"),
            ("flowchart TD\u{a}A[\"<body><title>head</title> kept()\"]\u{a}", false, "strict", "<title>head</title> kept()"),
            ("flowchart TD\u{a}A[\"<body><title>head</title> kept()\"]\u{a}", true, "strict", "kept()"),
            ("flowchart TD\u{a}A[\"<body><style>x</style> kept()\"]\u{a}", false, "loose", " kept()"),
            ("flowchart TD\u{a}A[\"<body><style>x</style> kept()\"]\u{a}", true, "loose", " kept()"),
            ("flowchart TD\u{a}A[\"<body><style>x</style> kept()\"]\u{a}", false, "strict", " kept()"),
            ("flowchart TD\u{a}A[\"<body><style>x</style> kept()\"]\u{a}", true, "strict", "kept()"),
            ("flowchart TD\u{a}A[\"<body><script>x</script> kept()\"]\u{a}", false, "loose", " kept()"),
            ("flowchart TD\u{a}A[\"<body><script>x</script> kept()\"]\u{a}", true, "loose", " kept()"),
            ("flowchart TD\u{a}A[\"<body><script>x</script> kept()\"]\u{a}", false, "strict", " kept()"),
            ("flowchart TD\u{a}A[\"<body><script>x</script> kept()\"]\u{a}", true, "strict", " kept()")
        ]
        for ((source, html, security, expected) in publicRows) {
            let config = MermaidConfig(); config.securityLevel = Some(security); config.htmlLabels = Some(html)
            let parsed = FlowchartParser().parse(source, options: MermaidParseOptions(config: config))
            @Expect(parsed.hasErrors(), false)
            @Expect(htmlProducerNodeText(parsed.diagram.nodes[0]), expected)
            @Expect(parsed.context.original, source)
        }
    }
}
