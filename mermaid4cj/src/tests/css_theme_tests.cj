package mermaid4cj.tests

import std.fs.{File, Path, remove}
import std.io.{ByteBuffer, readToEnd}
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.ThemeTokens

private func themeFixtures(): Array<String> {
    return ["flowchart LR\nA[Start] --> B[End]", "sequenceDiagram\nA->>B: hello\nNote over A: note",
        "mindmap\n  root((Root))\n    Branch\n      Leaf", "classDiagram\nclass A\nclass B\nA --> B",
        "stateDiagram-v2\n[*] --> Ready\nReady --> [*]", "erDiagram\nCUSTOMER ||--o{ ORDER : places",
        "pie\n\"One\": 30\n\"Two\": 70", "gantt\nsection Build\nTask :active, a1, 2024-01-01, 2d"]
}
private func themeViewBox(svg: String): String { return svg.split("viewBox=\"")[1].split("\"")[0] }

@Test
@Tag[MermaidCssTheme]
class MermaidCssThemeTests {
    @TestCase
    func everyDiagramUsesInheritedCssColorsWithoutChangingGeometry() {
        let renderer = MermaidRenderer()
        for (source in themeFixtures()) {
            let inline = renderer.renderSvg(source, options: MermaidRenderOptions(idPrefix: "same").withCssVariables(true))
            let light = renderer.renderSvg(source, options: MermaidRenderOptions(idPrefix: "same"))
            let dark = renderer.renderSvg(source, options: MermaidRenderOptions(tokens:ThemeTokens(surface:"#374151",foreground:"#f9fafb"),idPrefix:"same"))
            @Expect(inline.supported, true); @Expect(light.supported, true); @Expect(dark.supported, true)
            @Expect(inline.svg.contains("var(--mmd-"), true)
            @Expect(inline.svg.contains("--mmd-text:"), false)
            @Expect(light.svg.contains("var(--mmd-"), false); @Expect(dark.svg.contains("var(--mmd-"), false)
            let inlineDark = renderer.renderSvg(source, options: MermaidRenderOptions(tokens: ThemeTokens(surface: "#374151", foreground: "#f9fafb"), idPrefix: "same").withCssVariables(true))
            @Expect(inlineDark.supported, true)
            @Expect(themeViewBox(inline.svg), themeViewBox(inlineDark.svg))
            @Expect(themeViewBox(light.svg), themeViewBox(dark.svg))
            let html = renderer.renderMarkitHtml(source)
            @Expect(html.html.count("<svg"), 1)
            @Expect(html.html.contains("data-mermaid4cj-theme=\"css\""), true)
            @Expect(html.html.contains("mmd-theme-dark"), false)
            let output = ByteBuffer()
            let streamed = renderer.renderMarkitHtmlToStream(source, output)
            @Expect(streamed.html, html.html)
            @Expect(String.fromUtf8(readToEnd(output)), html.html)
            @Expect(streamed.html.count("<svg"), 1)
        }
    }

    @TestCase
    func cssAndLiteralOutputsHaveDistinctCacheKeysButShareParseAndLayout() {
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: cache)
        let source = "flowchart LR\nA --> B"
        let first = renderer.renderMarkitHtml(source)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.layoutCalls, 1); @Expect(cache.stats.writerCalls, 1)
        @Expect(renderer.renderMarkitHtml(source).html, first.html)
        @Expect(cache.stats.writerCalls, 1)
        let light = renderer.renderSvg(source, options: MermaidRenderOptions(idPrefix: "mmd-css"))
        @Expect(light.svg.contains("var(--mmd-"), false)
        @Expect(cache.stats.parseCalls, 1); @Expect(cache.stats.layoutCalls, 1); @Expect(cache.stats.writerCalls, 2)
        @Expect(renderer.renderMarkitHtml(source).html, first.html)
    }

    @TestCase
    func sourceAuthoredStylesStayExplicitInCssOutput() {
        let source = "flowchart LR\nA[Custom] --> B[Default]\nstyle A fill:#123456,stroke:#654321,color:#fedcba"
        let result = MermaidRenderer().renderSvg(source, options: MermaidRenderOptions().withCssVariables(true))
        @Expect(result.supported, true)
        @Expect(result.svg.contains("#123456"), true); @Expect(result.svg.contains("#654321"), true)
        @Expect(result.svg.contains("#fedcba"), true); @Expect(result.svg.contains("var(--_s"), true)
    }

    @TestCase
    func exportedFileAndStreamResolveCssToLiteralLightColors() {
        let renderer = MermaidRenderer(); let options = MermaidRenderOptions(idPrefix: "export").withCssVariables(true)
        let source = "pie\n\"One\": 30\n\"Two\": 70"
        let path = Path("build/mermaid-css-export-test.svg")
        let file = renderer.renderSvgFile(source, path, options: options)
        try {
            @Expect(file.svg.contains("var("), false)
            @Expect(String.fromUtf8(File.readFrom(path)), file.svg)
            let out = ByteBuffer(); let stream = renderer.renderSvgToStream(source, out, options: options)
            @Expect(stream.svg, file.svg); @Expect(String.fromUtf8(readToEnd(out)), file.svg)
        } finally { remove(path) }
    }
}
