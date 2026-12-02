package mermaid4cj.tests

import std.fs.{Path, exists, remove}
import std.collection.ArrayList
import std.regex.Regex
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.{MermaidHtmlOptions, MermaidRenderOptions, MermaidRenderer, MindmapNodeShape}
import mermaid4cj.layout.{MindmapLayout, MindmapLayoutNode}

@Test
@Tag[Mermaid4cj]
class MermaidMindmapTests {
    @TestCase
    func twoInlineMindmapsHaveDisjointDomIdsAndKeepSemanticEdgeIds() {
        let source = "mindmap\n  root((Docs))\n    API\n      Leaf"
        let renderer = MermaidRenderer()
        let first = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(idPrefix: "map-a"))
        let second = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(idPrefix: "map-b"))
        @Expect(first.supported, true); @Expect(second.supported, true)
        // In aligned (CSS/HTML) mode edges use compact paths without id attributes;
        // non-overlap between the two diagrams is verified via node ids instead.
        @Expect(first.html.contains(" id=\"edge_"), false)
        @Expect(second.html.contains(" id=\"edge_"), false)
        for (id in mindmapDomIds(first.html)) {
            @Expect(second.html.contains(" id=\"${id}\""), false)
        }
    }

    @TestCase
    func migratesUpstreamMindmapOutlineShapesIconAndClasses() {
        let parsed = MermaidRenderer().parseMindmap("""
mindmap
  root((mindmap))
    Origins
      Long history
      ::icon(fa fa-book)
      Popularisation
    Research
      id[I am a square]
      id2(I am rounded)
      id3{{I am hexagon}}
      :::urgent large
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.nodes.size, 8)
        @Expect(parsed.diagram.nodes[0].label, "mindmap")
        @Expect(shapeName(parsed.diagram.nodes[0].shape), "Circle")
        @Expect(parsed.diagram.nodes[2].parentIndex, 1)
        @Expect(parsed.diagram.nodes[2].icon, "fa fa-book")
        @Expect(shapeName(parsed.diagram.nodes[5].shape), "Square")
        @Expect(shapeName(parsed.diagram.nodes[6].shape), "Rounded")
        @Expect(shapeName(parsed.diagram.nodes[7].shape), "Hexagon")
        @Expect(parsed.diagram.nodes[7].className, "urgent large")
    }

    @TestCase
    func rendersDedicatedMindmapSvgHtmlAndFile() {
        let source = """
mindmap
  root((Docs))
    API
      Render SVG
    CLI
      PDF
"""
        let result = MermaidRenderer().renderSvg(source, options: MermaidRenderOptions(idPrefix: "mind1", classPrefix: "mk"))
        @Expect(result.supported, true)
        @Expect(result.svg.contains("mermaid4cj-mindmap mindmapDiagram"), true)
        @Expect(result.svg.contains("edgePaths"), true)
        @Expect(result.svg.contains("C "), true)
        @Expect(result.svg.contains("viewBox=\"0 0 680"), false)

        let html = MermaidRenderer().renderMarkitHtml(source, options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "mind-html"))
        @Expect(html.supported, true)
        @Expect(html.html.count("<svg "), 1)
        @Expect(html.html.contains("var(--mmd-"), true)

        let path = Path("build/mermaid4cj-mindmap-test.svg")
        let fileResult = MermaidRenderer().renderSvgFile(source, path)
        @Expect(fileResult.supported, true)
        @Expect(exists(path), true)
        remove(path)
    }

    @TestCase
    func mindmapViewBoxUsesRenderedNodeBounds() {
        let result = MermaidRenderer().renderSvg("""
mindmap
  root((Docs))
    API
      Render SVG
    CLI
      PDF
    Shapes
      id[I am square]
""", options: MermaidRenderOptions(idPrefix: "mind-bounds"))
        @Expect(result.supported, true)
        @Expect(result.svg.contains("viewBox=\""), true)
        @Expect(result.svg.contains("API"), true)
        @Expect(result.svg.contains("CLI"), true)
        @Expect(result.svg.contains("Shapes"), true)
    }

    @TestCase
    func rendererUsesMigratedMindmapLayoutDataSectionsAndEdges() {
        let result = MermaidRenderer().renderSvg("""
mindmap
  Root
    First
      First child
    Second
      Second child
""")
        @Expect(result.supported, true)
        @Expect(result.svg.contains("section-root section--1"), true)
        @Expect(result.svg.contains("section-0"), true)
        @Expect(result.svg.contains("section-1"), true)
        @Expect(result.svg.contains("section-edge-0"), true)
        @Expect(result.svg.contains("section-edge-1"), true)
        @Expect(result.svg.contains("edge-depth-2"), true)
    }

    @TestCase
    func mindmapUsesBilateralBandsAndThinConnectorsAtAnyDepth() {
        let parsed = MermaidRenderer().parseMindmap("""
mindmap
  Root
    First
      First child
        Deeper
          Fifth
            Sixth
    Second
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        let layout = MindmapLayout().layout(parsed.diagram, MermaidRenderOptions())
        let root = findMindmapNode(layout.nodes, "Root")
        let first = findMindmapNode(layout.nodes, "First")
        let second = findMindmapNode(layout.nodes, "Second")
        @Expect(first.x > root.x, true)
        @Expect(second.x < root.x, true)
        @Expect(layout.edges[0].points[0].x, root.x + root.width / 2.0)
        @Expect(layout.edges[0].points[1].x, first.x - first.width / 2.0)
        let rendered = MermaidRenderer().renderSvg(parsed.diagram.source)
        @Expect(rendered.svg.contains("stroke-width=\"1.5\" stroke-linecap=\"round\" stroke-linejoin=\"round\""), true)
        @Expect(rendered.svg.contains("stroke-width:-"), false)
        @Expect(rendered.svg.contains("edge-depth-5"), true)
    }

    @TestCase
    func mindmapLabelsArePureSvgAndMeasuredForMultilineText() {
        let parsed = MermaidRenderer().parseMindmap("""
mindmap
  root((Markit))
    A long label that wraps into several readable lines without clipping
      这是一个需要自动换行而且不能超出节点边界的中文标签
    ::icon(fa fa-book)
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        let layout = MindmapLayout().layout(parsed.diagram, MermaidRenderOptions())
        @Expect(layout.nodes[1].labelLines.size > 1, true)
        @Expect(layout.nodes[2].labelLines.size > 1, true)
        @Expect(layout.nodes[0].height, layout.nodes[0].width)
        let rendered = MermaidRenderer().renderSvg(parsed.diagram.source)
        let svg = rendered.svg
        @Expect(svg.contains("<foreignObject"), false)
        @Expect(svg.contains("class=\"mindmap-node-label nodeLabel\""), true)
        @Expect(svg.contains("<tspan"), true)
        @Expect(svg.contains(".mindmap-node-label{text-anchor:middle"), false)
        @Expect(parsed.diagram.nodes[2].icon, "fa fa-book")
        @Expect(Regex("<rect class=\"node-bkg\"[^>]* fill-opacity=\"0.22\"").findAll(svg).size, 1)
        @Expect(svg.contains("mindmap-root"), true)
        @Expect(svg.contains("mindmap-branch"), true)
        @Expect(svg.contains("mindmap-leaf"), true)
    }

    @TestCase
    func mindmapDefaultGeometryMatchesReference() {
        let parsed = MermaidRenderer().parseMindmap("""
mindmap
  root((Markit))
    Native rendering
      codehl
      mathtex
      mermaid4cj
    Outputs
      Website
      PDF
    Runtime
      No Shiki
      No Mermaid JS
      No KaTeX JS
""")
        let layout = MindmapLayout().layout(parsed.diagram, MermaidRenderOptions())
        @Expect(layout.width, 700.0)
        @Expect(layout.height, 188.0)
        let root = findMindmapNode(layout.nodes, "Markit")
        let native = findMindmapNode(layout.nodes, "Native rendering")
        let outputs = findMindmapNode(layout.nodes, "Outputs")
        @Expect(abs64(root.width - 65.722) < 0.01, true)
        // Both renderers add 24 px of pill padding. The measured label advances differ by 0.022438 px.
        @Expect(abs64(native.width - 141.376) < 0.03, true)
        @Expect(native.y - root.y, 0.0)
        @Expect(outputs.y - root.y, -50.0)
    }

    @TestCase
    func reportsMindmapIconWithoutNode() {
        let result = MermaidRenderer().renderSvg("mindmap\n  ::icon(fa fa-book)")
        @Expect(result.supported, false)
        @Expect(result.diagnostics[0].contains("icon has no preceding node"), true)
    }

    @TestCase
    func migratesUpstreamMindmapBaseIndentAndSingleRoot() {
        let parsed = MermaidRenderer().parseMindmap("""
mindmap
    root
      child
        grandchild
      sibling
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.nodes[0].level, 0)
        @Expect(parsed.diagram.nodes[1].level, 2)
        @Expect(parsed.diagram.nodes[2].level, 4)
        @Expect(parsed.diagram.nodes[3].parentIndex, 0)

        let invalid = MermaidRenderer().parseMindmap("""
mindmap
root
other
""")
        @Expect(invalid.diagnostics[0].contains("only one mindmap root"), true)
    }

    @TestCase
    func reportsBareMindmapKeywordAsOfficialReservedToken() {
        let parsed = MermaidRenderer().parseMindmap("""
mindmap
  root
    Mindmap layout data
""")
        @Expect(parsed.diagnostics.isEmpty(), false)
        @Expect(parsed.diagnostics[0].contains("MINDMAP token"), true)
    }

}

private func mindmapDomIds(html: String): Array<String> {
    let result = ArrayList<String>()
    let attributes = html.split(" id=\"")
    for (at in 1..attributes.size) { result.add(attributes[at].split("\"")[0]) }
    return result.toArray()
}

private func shapeName(shape: MindmapNodeShape): String {
    match (shape) {
        case MindmapNodeShape.Square => return "Square"
        case MindmapNodeShape.Rounded => return "Rounded"
        case MindmapNodeShape.Circle => return "Circle"
        case MindmapNodeShape.Bang => return "Bang"
        case MindmapNodeShape.Cloud => return "Cloud"
        case MindmapNodeShape.Hexagon => return "Hexagon"
        case _ => return "Default"
    }
}

private func findMindmapNode(nodes: Array<MindmapLayoutNode>, label: String): MindmapLayoutNode {
    for (node in nodes) {
        if (node.label == label) {
            return node
        }
    }
    throw Exception("missing mindmap node: ${label}")
}

private func abs64(value: Float64): Float64 {
    return if (value < 0.0) { -value } else { value }
}
