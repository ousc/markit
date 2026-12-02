package mermaid4cj.tests

import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.{MermaidSourcePreprocessor, FlowchartParser, PieParser}

private func metadataBodySpan(context: MermaidSourceContext, keyword: String, last!: Bool = false): MermaidSourceSpan {
    var start = context.body.indexOf(keyword).getOrThrow()
    if (last) {
        var next = start + keyword.size;
        while (next < context.body.size) {
            if (let Some(found) <- context.body[next..].indexOf(keyword)) {
                start = next + found
                next = start + keyword.size
            } else {
                break
            }
        }
    }
    var end = start
    while (end < context.body.size && context.body[end] != b'\n') {
        end++
    }
    return context.originalSpan(start, end)
}

@Test
@Tag[MermaidMetadataOrder]
class MermaidMetadataOrderTests {
    @TestCase
    func originalUtf8SpansForFrontmatterAndStandaloneMetadata() {
        let source = "\u{FEFF}---\r\ntitle: \"标题😀\"\r\n---\r\npie\r\naccTitle: 可访问😀\r\naccDescr {\r\n描述中文\r\n}\r\n\"A\":1"
        let parsed = PieParser().parse(source)
        @Expect(parsed.hasErrors(), false)
        let context = parsed.context
        let title = context.metadata.titleSpan.getOrThrow()
        let accessible = context.metadata.accTitleSpan.getOrThrow()
        let description = context.metadata.accDescriptionSpan.getOrThrow()
        @Expect(source[title.startByte..title.endByte], "\"标题😀\"")
        @Expect(source[accessible.startByte..accessible.endByte], "accTitle: 可访问😀")
        @Expect(source[description.startByte..description.endByte], "accDescr {\r\n描述中文\r\n}")
        @Expect(context.metadata.title, Some("标题😀"))
    }
    @TestCase
    func originalOrderWinsAcrossInlineAndStandaloneTitleContributions() {
        let first = FlowchartParser().parse("flowchart LR; accTitle: inline1\naccTitle: standalone2\nA-->B").context
        let earlier = metadataBodySpan(first, "accTitle:")
        let a = first.withMetadata(MermaidMetadata(accTitle: Some("inline1"), accTitleSpan: Some(earlier)))
        @Expect(a.metadata.accTitle, Some("standalone2"))
        @Expect(a.metadata.accTitleSpan.getOrThrow().startByte, first.metadata.accTitleSpan.getOrThrow().startByte)
        let second = FlowchartParser()
            .parse("flowchart LR\naccTitle: standalone1\nA; accTitle: inline2\nA-->B")
            .context
        let later = metadataBodySpan(second, "accTitle:", last: true)
        let b = second.withMetadata(MermaidMetadata(accTitle: Some("inline2"), accTitleSpan: Some(later)))
        @Expect(b.metadata.accTitle, Some("inline2"))
        @Expect(b.metadata.accTitleSpan.getOrThrow().startByte, later.startByte)
    }
    @TestCase
    func originalOrderWinsAcrossInlineAndStandaloneDescriptionContributions() {
        let first = FlowchartParser().parse("flowchart LR; accDescr: inline1\naccDescr: standalone2\nA-->B").context
        let a = first.withMetadata(
            MermaidMetadata(accDescription: Some("inline1"),
                accDescriptionSpan: Some(metadataBodySpan(first, "accDescr:"))))
        @Expect(a.metadata.accDescription, Some("standalone2"))
        let second = FlowchartParser()
            .parse("flowchart LR\naccDescr: standalone1\nA; accDescr: inline2\nA-->B")
            .context
        let b = second.withMetadata(
            MermaidMetadata(accDescription: Some("inline2"),
                accDescriptionSpan: Some(metadataBodySpan(second, "accDescr:", last: true))))
        @Expect(b.metadata.accDescription, Some("inline2"))
    }
    @TestCase
    func positionedEmptyValueClearsAndNoneDoesNotErase() {
        let source = "flowchart LR\naccTitle: earlier\nA; accTitle:"
        let actual = FlowchartParser().parse(source)
        @Expect(actual.hasErrors(),false)
        @Expect(actual.context.metadata.accTitle,Some(""))
        let prepared = MermaidSourcePreprocessor().prepare(source)
        let context = prepared.withMetadata(
            MermaidMetadata(accTitle: Some("earlier"), accTitleSpan: Some(metadataBodySpan(prepared, "accTitle:"))))
        let update = MermaidMetadata(accTitle: Some(""),
            accTitleSpan: Some(metadataBodySpan(context, "accTitle:", last: true)))
        let cleared = context.withMetadata(update)
        @Expect(cleared.metadata.accTitle, Some(""))
        @Expect(cleared.withMetadata(MermaidMetadata()).metadata.accTitle, Some(""))
        @Expect(context.metadata.accTitle, Some("earlier"))
    }
    @TestCase
    func metadataCloneRetainsCurrentRequestDiagnosticsConfigAndClock() {
        let host = MermaidConfig();
        host.fontFamily = Some("Arial")
        let colors = HashMap<String, MermaidThemeValue>();
        colors["primaryColor"] = MermaidThemeValue.Text("red")
        host.themeVariables = Some(colors)
        let original = MermaidSourcePreprocessor().prepare("flowchart LR\nA-->B",
            options: MermaidParseOptions(config: host, nowMillis: Some(1234), timeZone: Some("UTC")))
        let warning = MermaidDiagnostic("test.current", "current host warning", MermaidSourceSpan(0, 0),
            MermaidDiagnosticSeverity.Warning)
        let current = original.withDiagnostics([warning])
        let bound = current.withMetadata(MermaidMetadata(accTitle: Some("Manual")))
        @Expect(bound.original, current.original)
        @Expect(bound.body, current.body)
        @Expect(bound.config.fingerprint(), current.config.fingerprint())
        @Expect(bound.siteConfig.fingerprint(), current.siteConfig.fingerprint())
        @Expect(bound.geometryIdentity(), current.geometryIdentity())
        @Expect(bound.paintIdentity(), current.paintIdentity())
        @Expect(bound.isExplicit("fontFamily"), true)
        @Expect(bound.isExplicit("themeVariables.primaryColor"), true)
        @Expect(bound.diagnostics.size, 1)
        @Expect(bound.diagnostics[0].code, "test.current")
        @Expect(bound.hasErrors(), false)
        @Expect(bound.nowMillis, 1234)
        @Expect(bound.timeZone, "UTC")
        @Expect(bound.sourceSegments.size, current.sourceSegments.size)
        @Expect(bound.originalSpan(0, bound.body.size).endByte, current.original.size)
        @Expect(current.metadata.accTitle.isNone(), true)
    }
    @TestCase
    func positionedFactsBeatUnpositionedAndManualValuesKeepCompatibility() {
        let parsed = PieParser().parse("pie\naccTitle: Positioned\n\"A\":1")
        @Expect(parsed.hasErrors(), false)
        let context = parsed.context
        @Expect(context.withMetadata(MermaidMetadata(accTitle: Some("Manual"))).metadata.accTitle, Some("Positioned"))
        let empty = MermaidSourcePreprocessor().prepare("pie\n\"A\":1")
        let first = empty.withMetadata(MermaidMetadata(accTitle: Some("Manual")))
        @Expect(first.metadata.accTitleSpan.isNone(), true)
        @Expect(first.withMetadata(MermaidMetadata(accTitle: Some("New manual"))).metadata.accTitle, Some("New manual"))
        let legacy = MermaidMetadata(title: Some("Legacy"), accTitle: Some("A"), accDescription: Some("D"))
        @Expect(legacy.titleSpan.isNone(), true)
        @Expect(legacy.accTitleSpan.isNone(), true)
        @Expect(legacy.accDescriptionSpan.isNone(), true)
    }
}
