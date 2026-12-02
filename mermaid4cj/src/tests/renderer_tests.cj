package mermaid4cj.tests

import std.fs.{File, Path, exists, remove}
import std.io.{ByteBuffer, readToEnd}
import std.unittest.*
import std.convert.*
import std.math.abs
import std.unittest.testmacro.*
import mermaid4cj.{DiagramKind, MermaidHtmlOptions, MermaidRenderCache, MermaidRenderOptions, MermaidRenderer, MermaidTextMeasurer, ThemeTokens}
import mermaid4cj.layout.{AnchorPoint, FlowchartLayout}
import mermaid4cj.core.MermaidConfig
import mermaid4cj.parser.FlowchartParser
import mermaid4cj.svg.appendD3BasisPath

class FixedMermaidTextMeasurer <: MermaidTextMeasurer {
    public FixedMermaidTextMeasurer() {}

    public func measureText(text: String): Float64 {
        return Float64(text.size) * 25.0
    }

    public func countLines(text: String): Int64 {
        return 1
    }
}

private class CountingFlowchartMeasurer <: MermaidTextMeasurer {
    var calls: Int64 = 0
    public func cacheIdentity(): ?String { return Some("flowchart-measured-label-tests") }
    public func measureText(text: String): Float64 {
        calls++
        return Float64(text.size) * 8.0
    }
    public func countLines(_: String): Int64 { return 1 }
}

@Test
@Tag[Mermaid4cj]
class MermaidRendererTests {
    @TestCase
    func flowchartRendersAllConfiguredCurveModesWithFinitePaths() {
        let renderer = MermaidRenderer()
        let body = "flowchart LR\nA --> B\nA --> C\nB --> D\nC --> D\nD --> A"
        let modes = ["linear", "basis", "bumpX", "bumpY", "cardinal", "catmullRom", "monotoneX",
            "monotoneY", "natural", "step", "stepAfter", "stepBefore", "rounded"]
        let paths = Array<String>(modes.size, repeat: "")
        for (i in 0..modes.size) {
            let curve = modes[i]
            let result = renderer.renderSvg("---\nconfig:\n  flowchart:\n    curve: " + curve + "\n---\n" + body)
            @Assert(result.supported)
            let edges = result.svg.split("class=\"edgePaths\"")[1].split("</g>")[0]
            @Expect(edges.contains("<path d=\"M"), true)
            @Expect(edges.contains("NaN") || edges.contains("Infinity"), false)
            paths[i] = edges
        }
        @Expect(paths[0] != paths[1], true)
        @Expect(paths[2] != paths[3], true)
        @Expect(paths[9] != paths[10] && paths[10] != paths[11], true)
    }

    @TestCase
    func flowchartReusesMeasuredLabelsAcrossPaintAndInvalidatesAuthoredTitle() {
        let measurer = CountingFlowchartMeasurer()
        let cache = MermaidRenderCache()
        let renderer = MermaidRenderer(cache: cache)
        let source = "flowchart LR\nsubgraph G[Group]\nA[Source] -->|edge| B[Target]\nend"
        let first = renderer.renderSvg(source, options: MermaidRenderOptions(textMeasurer: measurer))
        @Assert(first.supported)
        @Expect(measurer.calls > 0, true)
        let initialCalls = measurer.calls
        let recolored = renderer.renderSvg(source, options: MermaidRenderOptions(textMeasurer: measurer,
            tokens: ThemeTokens(foreground: "#123456")))
        @Assert(recolored.supported)
        @Expect(recolored.svg != first.svg, true)
        @Expect(measurer.calls, initialCalls)
        @Expect(cache.stats.layoutCalls, 1)
        let withTitle = renderer.renderSvg(source, options: MermaidRenderOptions(textMeasurer: measurer,
            title: "Visible authored title"))
        @Assert(withTitle.supported)
        @Expect(withTitle.svg.contains("flowchart-title"), true)
        @Expect(cache.stats.layoutCalls, 2)
    }

    @TestCase
    func flowchartAuthorCssFontChangesGeometryAndSafeInlineLinksSurvive() {
        let body = "flowchart LR\nA[An authored flowchart label] --> B[End]"
        let renderer = MermaidRenderer()
        let normal = renderer.renderSvg(body)
        let enlarged = renderer.renderSvg("""
---
config:
  themeCSS: |
    .node[data-id='A'] > .nodeLabel { font-size: 32px; }
---
""" + "\n" + body)
        @Assert(normal.supported && enlarged.supported)
        let defaultWidth = Float64.parse(normal.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        let authoredWidth = Float64.parse(enlarged.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        @Expect(authoredWidth > defaultWidth, true)
        let label = enlarged.svg.split("data-id=\"A\"")[1].split("</g>")[0]
        @Expect(label.contains("font-size:32px"), true)
        let links = renderer.renderSvg("""
---
config:
  securityLevel: loose
---
flowchart LR
A["<a href='https://example.com/details'>Details</a>"]
B["<a href='javascript:alert(1)'>Unsafe</a>"]
""")
        @Assert(links.supported)
        @Expect(links.svg.contains("href=\"https://example.com/details\""), true)
        @Expect(links.svg.contains("href=\"javascript:"), false)
    }

    @TestCase
    func flowchartDrawsSeededRoughCurvedContours() {
        let body = """
flowchart LR
A@{ shape: cloud, label: "Cloud" }
B@{ shape: doc, label: "Document" }
C@{ shape: paper-tape, label: "Paper" }
D@{ shape: delay, label: "Delay" }
E@{ shape: curv-trap, label: "Display" }
F[(Database)]
G@{ shape: lin-cyl, label: "Disk" }
H@{ shape: h-cyl, label: "Horizontal cylinder" }
I@{ shape: folder, label: "Folder" }
J@{ shape: bucket, label: "Bucket" }
K@{ shape: bow-rect, label: "Stored data" }
L@{ shape: brace, label: "Left brace" }
M@{ shape: brace-r, label: "Right brace" }
N@{ shape: braces, label: "Both braces" }
O@{ shape: datastore, label: "Data store" }
P@{ shape: person, label: "Person" }
"""
        let renderer = MermaidRenderer()
        let config = "---\nconfig:\n  look: handDrawn\n  handDrawnSeed: 29\n---\n"
        let classic = renderer.renderSvg(body)
        let rough = renderer.renderSvg(config + body)
        let otherSeed = renderer.renderSvg(config.replace("29", "31") + body)
        @Assert(classic.supported && rough.supported && otherSeed.supported)
        @Expect(rough.svg, renderer.renderSvg(config + body).svg)
        @Expect(rough.svg != otherSeed.svg, true)
        @Expect(classic.svg.contains("flow-rough-outline"), false)
        for (id in ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P"]) {
            let body = rough.svg.split("data-id=\"" + id + "\"")[1].split("</g>")[0]
            @Expect(body.contains("class=\"flow-rough-outline\""), true)
            @Expect(body.contains("stroke=\"none\""), true)
        }
    }

    @TestCase
    func flowchartLookDrawsSeededRoughGeometryAndNeoCorners() {
        let body = "flowchart LR\nA[Start] -->|work| B{Done?}"
        let renderer = MermaidRenderer()
        let classic = renderer.renderSvg(body)
        let roughSource = "---\nconfig:\n  look: handDrawn\n  handDrawnSeed: 17\n---\n" + body
        let rough = renderer.renderSvg(roughSource)
        let repeat = renderer.renderSvg(roughSource)
        let otherSeed = renderer.renderSvg(roughSource.replace("17", "23"))
        let neo = renderer.renderSvg("---\nconfig:\n  flowchart:\n    look: neo\n---\n" + body)
        @Assert(classic.supported && rough.supported && repeat.supported && otherSeed.supported && neo.supported)
        @Expect(rough.svg, repeat.svg)
        @Expect(rough.svg.contains("class=\"flow-rough-edge\""), true)
        @Expect(rough.svg.split("class=\"flow-rough-outline\"").size, 3)
        @Expect(rough.svg != otherSeed.svg, true)
        @Expect(rough.svg.contains("marker-end="), true)
        @Expect(rough.svg.contains("data-look=\"handDrawn\""), true)
        @Expect(classic.svg.contains("class=\"flow-rough-outline\""), false)
        @Expect(neo.svg.contains("data-look=\"neo\""), true)
        @Expect(neo.svg.contains("rx=\"6\""), true)
        @Expect(neo.svg.contains("stroke-linecap=\"round\""), true)
    }

    @TestCase
    func flowchartAppliesEdgeStyleDefaultsOverridesAndColoredMarkers() {
        let result = MermaidRenderer().renderSvg("""
flowchart LR
A first@-->|First| B
B second@--> C
C third@--> D
D ~~~ E
linkStyle default stroke:#445566,stroke-width:2px
linkStyle 0 stroke:#912345,stroke-width:4px,stroke-dasharray:5 4,color:#086731
""")
        @Assert(result.supported)
        let edge = {id: String => result.svg.split("data-id=\"" + id + "\"")[1].split("/>")[0]}
        let first = edge("first")
        let second = edge("second")
        let third = edge("third")
        @Expect(first.contains("stroke=\"#912345\""), true)
        @Expect(first.contains("stroke-width=\"4px\"") || first.contains("stroke-width=\"4\""), true)
        @Expect(first.contains("stroke-dasharray=\"5 4\""), true)
        @Expect(second.contains("stroke=\"#445566\""), true)
        @Expect(second.contains("stroke-width=\"2px\"") || second.contains("stroke-width=\"2\""), true)
        @Expect(result.svg.contains("fill=\"#086731\""), true)
        @Expect(result.svg.contains("data-id=\"L_D_E_0\""), false)

        let markerId = {path: String => path.split("marker-end=\"url(#")[1].split(")")[0]}
        @Expect(markerId(first) != markerId(second), true)
        @Expect(markerId(second), markerId(third))
        let firstMarker = result.svg.split("<marker id=\"" + markerId(first) + "\"")[1].split("</marker>")[0]
        @Expect(firstMarker.contains("fill=\"#912345\""), true)
    }

    @TestCase
    func flowchartRendersAuthoredAnimationAsStaticEdges() {
        let renderer = MermaidRenderer()
        let once = renderer.renderSvg("""
flowchart LR
A fastEdge@--> B
B stillEdge@--> C
C --> D
""")
        let source = """
flowchart LR
A fastEdge@--> B
B stillEdge@--> C
C --> D
fastEdge@{ animate: true, animation: fast }
stillEdge@{ animate: false }
"""
        let authored = renderer.renderSvg(source)
        @Assert(once.supported && authored.supported)
        let path = {svg: String, id: String =>
            let beforeId = svg.split("data-id=\"" + id + "\"")[0]
            let afterId = svg.split("data-id=\"" + id + "\"")[1].split("/>")[0]
            let paths = beforeId.split("<path ")
            paths[paths.size - 1] + afterId
        }
        let edges = FlowchartParser().parse(source).diagram.edges
        @Expect(edges[0].facts.animate, Some(true))
        @Expect(edges[0].facts.animation, Some("fast"))
        @Expect(edges[1].facts.animate, Some(false))
        @Expect(authored.svg, once.svg)
        @Expect(path(authored.svg, "fastEdge").contains("marker-end="), true)
        let html = renderer.renderMarkitHtml(source)
        @Assert(html.supported)
        @Expect(html.html.contains("data-animate="), false)
        @Expect(html.html.contains("data-animation="), false)
        @Expect(authored.svg.contains("<animate"), false)
        @Expect(authored.svg.contains("@keyframes"), false)
    }

    @TestCase
    func flowchartDrawsInternalVectorShapesWithRealContours() {
        let result = MermaidRenderer().renderSvg("""
flowchart LR
A@{ shape: anchor, label: "Anchor label is not drawn" }
S@{ shape: state, label: "State label" }
N@{ shape: note, label: "Note label" }
C@{ shape: composite, label: "Composite label" }
A --> S --> N --> C
""")
        @Assert(result.supported)
        let shape = {id: String => result.svg.split("data-id=\"" + id + "\"")[1].split("</g>")[0]}
        @Expect(shape("A").contains("<circle "), true)
        @Expect(shape("A").contains("r=\"1\""), true)
        @Expect(shape("A").contains("Anchor label"), false)
        @Expect(shape("S").contains("rx=\"5\""), true)
        @Expect(shape("N").contains("rx=\"0\""), true)
        @Expect(shape("N").contains("Note label"), true)
        @Expect(shape("C").contains("label-container composite"), true)
    }

    @TestCase
    func flowchartWritesSafeLinksAndTooltipsWithoutCallbacks() {
        let source = """
flowchart LR
A[Safe] --> B[Unsafe]
C[Callback]
click A href "https://example.com/path" "More information" _blank
click B href "javascript:alert(1)" "Unsafe URL"
click C call showDetails("details") "Inert callback"
"""
        let result = MermaidRenderer().renderSvg(source)
        @Assert(result.supported)
        let safe = result.svg.split("data-id=\"A\"")[1].split("</g>")[0]
        @Expect(safe.contains("<title>More information</title>"), true)
        @Expect(safe.contains("<a href=\"https://example.com/path\" target=\"_blank\""), true)
        @Expect(safe.contains("rel=\"noopener noreferrer\""), true)
        @Expect(result.svg.contains("href=\"javascript:"), false)
        let callback = FlowchartParser().parse(source).diagram.nodes[2].facts.callback.getOrThrow()
        @Expect(callback.name, "showDetails")
        @Expect(callback.rawArguments, Some("\"details\""))
        @Expect(result.svg.contains("<title>Inert callback</title>"), true)
        @Expect(result.svg.contains("data-callback"), false)
        @Expect(result.svg.contains("onclick="), false)
    }

    @TestCase
    func flowchartCompactRenderKeepsAssetDimensionsAndSafeLinks() {
        let result = MermaidRenderer().renderMarkitHtml("""
flowchart LR
Picture@{ img: "https://example.test/image.svg", label: "Picture", pos: "t", w: 80, h: 60, constraint: "on" }
Icon@{ icon: "pack:user", form: "circle", label: "User", pos: "b", h: 50 }
Unsafe@{ img: "javascript:alert(1)", label: "Unsafe", w: 80, h: 60 }
click Icon href "https://example.test"
""")
        @Assert(result.supported)
        @Expect(result.html.contains("<image href=\"https://example.test/image.svg\" x=\"-40\" y=\"-15\" width=\"80\" height=\"60\" preserveAspectRatio=\"xMidYMid meet\"/>"), true)
        @Expect(result.html.contains("data-icon=\"pack:user\""), true)
        @Expect(result.html.contains("href=\"https://example.test/\""), true)
        @Expect(result.html.contains("href=\"javascript:"), false)
    }

    @TestCase
    func flowchartProjectsHtmlLabelModeIntoMeasurementAndSvg() {
        let body = "flowchart LR\nA[\"<b>Strong label</b>\"]\nA --> B"
        let disabled = "---\nconfig:\n  htmlLabels: false\n---\n" + body
        let familyEnabled = "---\nconfig:\n  htmlLabels: false\n  flowchart:\n    htmlLabels: true\n---\n" + body
        let renderer = MermaidRenderer()
        let literal = renderer.renderSvg(disabled)
        let rich = renderer.renderSvg(familyEnabled)
        @Assert(literal.supported && rich.supported)
        @Expect(literal.svg.contains("&lt;b&gt;Strong label&lt;/b&gt;"), true)
        @Expect(rich.svg.contains("&lt;b&gt;"), false)
        @Expect(rich.svg.contains("font-weight=\"var(--_w)\""), true)
        let literalWidth = Float64.parse(literal.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        let richWidth = Float64.parse(rich.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        @Expect(literalWidth > richWidth, true)
    }

    @TestCase
    func drawsChoiceWithItsClippingPolygon() {
        let result = MermaidRenderer().renderSvg("flowchart LR\nA@{ shape: choice, label: \"Choice\" }\nA --> B")
        @Assert(result.supported)
        let choice = result.svg.split("data-id=\"A\"")[1].split("</g>")[0]
        @Expect(choice.contains("<polygon "), true)
        @Expect(choice.contains("points=\""), true)
    }

    @TestCase
    func flowchartCascadesClassAndScopedThemePaintOnOutlines() {
        let source = """
---
config:
  themeCSS: |
    svg { --mmd-line: #93c5fd; }
    .node.hot .label-container { fill: #e0243c; stroke: #174ea6; stroke-width: 3px; }
    .node .label-container { fill: #276749; }
---
flowchart LR
A[Styled]:::hot --> B{Default}
classDef hot fill:#fbecb9,stroke:#425c70
"""
        let renderer = MermaidRenderer()
        let result = renderer.renderSvg(source)
        @Assert(result.supported)
        let styled = result.svg.split("data-id=\"A\"")[1].split("</g>")[0]
        let normal = result.svg.split("data-id=\"B\"")[1].split("</g>")[0]
        @Expect(styled.contains("fill=\"#e0243c\""), true)
        @Expect(styled.contains("stroke=\"#174ea6\""), true)
        @Expect(styled.contains("stroke-width=\"3px\"") || styled.contains("stroke-width=\"3\""), true)
        @Expect(normal.contains("fill=\"#276749\""), true)

        let classOnly = renderer.renderSvg("flowchart LR\nA[Styled]:::hot\nclassDef hot fill:#fbecb9,stroke-width:2px")
        @Assert(classOnly.supported)
        @Expect(classOnly.svg.contains("fill=\"#fbecb9\""), true)
        @Expect(classOnly.svg.contains("stroke-width=\"2px\"") || classOnly.svg.contains("stroke-width=\"2\""), true)
    }

    @TestCase
    func flowchartReservesVisibleTitleAndAuthoredPadding() {
        let source = "flowchart LR\nA[Input] --> B[Output]"
        let renderer = MermaidRenderer()
        let renderWith = {padding: String, margin: String =>
            renderer.renderSvg("---\ntitle: Dispatch\nconfig:\n  flowchart:\n    padding: " +
                padding + "\n    titleTopMargin: " + margin + "\n---\n" + source)
        }
        let compact = renderWith("5", "4")
        let spacious = renderWith("20", "18")
        @Assert(compact.supported && spacious.supported)
        let compactTitle = compact.svg.split("class=\"flowchart-title\"")[1].split("</text>")[0]
        let spaciousTitle = spacious.svg.split("class=\"flowchart-title\"")[1].split("</text>")[0]
        @Expect(compactTitle.contains("Dispatch"), true)
        let compactY = Float64.parse(compactTitle.split(" y=\"")[1].split("\"")[0])
        let spaciousY = Float64.parse(spaciousTitle.split(" y=\"")[1].split("\"")[0])
        @Expect(spaciousY - compactY, 14.0)
        let compactWidth = Float64.parse(compact.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        let spaciousWidth = Float64.parse(spacious.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        @Expect(spaciousWidth >= compactWidth + 60.0, true)
    }

    @TestCase
    func flowchartResolvesImplicitNestedDirectionFromInheritDir() {
        let source = """
flowchart BT
subgraph Outer[Explicit direction]
    direction TB
    subgraph Inner[Implicit direction]
        X[First] --> Y[Second]
    end
end
"""
        let renderer = MermaidRenderer()
        let header = "---\nconfig:\n  flowchart:\n    inheritDir: "
        let inherited = renderer.renderSvg(header + "true\n---\n" + source)
        let followsParent = renderer.renderSvg(header + "false\n---\n" + source)
        @Assert(inherited.supported && followsParent.supported)
        let position = {svg: String, id: String =>
            let translation = svg.split("data-id=\"" + id + "\" transform=\"translate(")[1]
            let xy = translation.split(")")[0].split(",")
            (Float64.parse(xy[0].trimAscii()), Float64.parse(xy[1].trimAscii()))
        }
        let inheritedFirst = position(inherited.svg, "X")
        let inheritedSecond = position(inherited.svg, "Y")
        let parentFirst = position(followsParent.svg, "X")
        let parentSecond = position(followsParent.svg, "Y")
        @Expect(inheritedFirst[1] > inheritedSecond[1], true)
        @Expect(parentFirst[0], parentSecond[0])
        @Expect(parentFirst[1] < parentSecond[1], true)
    }

    @TestCase
    func flowchartUsesAuthoredWidthAndDisablesResponsiveMaximum() {
        let source = """
---
config:
  flowchart:
    useWidth: 640
    useMaxWidth: false
---
flowchart LR
A[Input] --> B[Output]
"""
        let result = MermaidRenderer().renderSvg(source)
        @Assert(result.supported)
        let width = Float64.parse(result.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        @Expect(width, 640.0)
        @Expect(result.svg.contains("max-width:none"), true)
        @Expect(result.svg.contains("class=\"root\" transform=\"translate("), true)
    }

    @TestCase
    func flowchartZeroWidthUsesNaturalGeometry() {
        let source = "flowchart LR\nA[Input] --> B[Output]"
        let renderer = MermaidRenderer()
        let natural = renderer.renderSvg(source)
        let zero = renderer.renderSvg("---\nconfig:\n  flowchart:\n    useWidth: 0\n---\n" + source)
        @Assert(natural.supported && zero.supported)
        @Expect(natural.svg.split("viewBox=")[1].split(" width=")[0], zero.svg.split("viewBox=")[1].split(" width=")[0])
    }

    @TestCase
    func flowchartSpacingAndWrappingShiftMeasuredGeometry() {
        let body = """
flowchart TB
A["`A **long** title that wraps at a visible width`"] --> B[Second]
A --> C[Third]
"""
        let renderer = MermaidRenderer()
        let source = {spacing: String, rank: String, wrap: String =>
            "---\nconfig:\n  flowchart:\n    nodeSpacing: " + spacing + "\n    rankSpacing: " + rank +
                "\n    wrappingWidth: " + wrap + "\n---\n" + body
        }
        let baseline = renderer.renderSvg(source("20", "24", "95"))
        let nodes = renderer.renderSvg(source("80", "24", "95"))
        let ranks = renderer.renderSvg(source("20", "96", "95"))
        let wrapped = renderer.renderSvg(source("20", "24", "170"))
        @Assert(baseline.supported && nodes.supported && ranks.supported && wrapped.supported)
        let size = {svg: String =>
            let values = svg.split("viewBox=\"0 0 ")[1].split("\"")[0].split(" ")
            (Float64.parse(values[0]), Float64.parse(values[1]))
        }
        let first = size(baseline.svg)
        @Expect(size(nodes.svg)[0] > first[0], true)
        @Expect(size(ranks.svg)[1] > first[1], true)
        @Expect(size(wrapped.svg)[1] < first[1], true)
        @Expect(wrapped.svg.contains("font-weight=\"700\"") || wrapped.svg.contains("font-weight=\"var(--_w)\""), true)
    }

    @TestCase
    func flowchartCompoundElkKeepsSelfLoopAndGroupPortsSeparate() {
        let source = """
flowchart LR
  subgraph stage[Stage]
    direction TB
    A --> B
    A --> A
  end
  Outside --> stage
  stage -->|first| Outside
  stage -->|second| Outside
"""
        let diagram = FlowchartParser().parse(source).diagram
        let config = MermaidConfig()
        config.layout = Some("elk")
        let layout = FlowchartLayout().layout(diagram, options: MermaidRenderOptions(config: config))
        @Assert(layout.edges.size == 5)
        let loop = layout.edges[1]
        @Expect(loop.source, "A")
        @Expect(loop.target, "A")
        @Expect(loop.points.size > 2 && (loop.x1 != loop.x2 || loop.y1 != loop.y2), true)
        let outward = layout.edges[3]
        let parallel = layout.edges[4]
        let cluster = layout.clusters[0]
        @Expect(outward.source, "stage")
        @Expect(parallel.source, "stage")
        @Expect(outward.x1, cluster.x + cluster.width)
        @Expect(parallel.x1, outward.x1)
        @Expect(parallel.y1 != outward.y1, true)
        let themed = FlowchartLayout().layout(diagram,
            options: MermaidRenderOptions(config: config).withCssVariables(true))
        @Expect(themed.clusters[0].width, 140.0)
        @Expect(themed.clusters[0].height, 204.0)
        @Expect(themed.edges[0].x1, themed.edges[0].x2)
        let rendered = MermaidRenderer().renderSvg("---\nconfig:\n  layout: elk\n---\n" + source)
        @Assert(rendered.supported)
        @Expect(rendered.svg.split("data-edge=\"true\"").size - 1, 5)
    }

    @TestCase
    func flowchartCollapsesNestedGroupsBeforeRoutingAndWriting() {
        let source = """
flowchart LR
subgraph outer[Outer group]
  subgraph inner[Inner group]
    A -->|hidden edge| B
  end
end
Outside -->|outside edge| A
inner@{view: collapsed}
outer@{view: collapsed}
"""
        let diagram = FlowchartParser().parse(source).diagram
        let layout = FlowchartLayout().layout(diagram)
        @Assert(layout.clusters.size == 1 && layout.edges.size == 1)
        @Expect(layout.clusters[0].collapsed, true)
        @Expect(layout.edges[0].target, "outer")
        @Expect(layout.edges[0].x2, layout.clusters[0].x)
        let rendered = MermaidRenderer().renderSvg(source)
        @Assert(rendered.supported)
        @Expect(rendered.svg.contains("class=\"node collapsed-group\""), true)
        @Expect(rendered.svg.contains("data-id=\"inner\"") || rendered.svg.contains("data-id=\"A\"") ||
            rendered.svg.contains("data-id=\"B\"") || rendered.svg.contains("hidden edge"), false)
        @Expect(rendered.svg.contains("outside edge"), true)
    }

    @TestCase
    func flowchartAppliesSubgraphTitleMarginsToLabelAndLayout() {
        let source = "flowchart TB\nsubgraph G[Group]\nA[Input] --> B[Output]\nend"
        let renderer = MermaidRenderer()
        let baseline = renderer.renderSvg(source)
        let expanded = renderer.renderSvg(
            "---\nconfig:\n  flowchart:\n    subGraphTitleMargin:\n      top: 20\n      bottom: 30\n---\n" + source)
        @Assert(baseline.supported && expanded.supported)
        let baselineTitle = baseline.svg.split("class=\"cluster-label\"")[1]
        let expandedTitle = expanded.svg.split("class=\"cluster-label\"")[1]
        let baselineY = Float64.parse(baselineTitle.split(" y=\"")[1].split("\"")[0])
        let expandedY = Float64.parse(expandedTitle.split(" y=\"")[1].split("\"")[0])
        @Expect(expandedY - baselineY, 20.0)
        let baselineHeight = Float64.parse(baseline.svg.split("viewBox=\"0 0 ")[1].split(" ")[1].split("\"")[0])
        let expandedHeight = Float64.parse(expanded.svg.split("viewBox=\"0 0 ")[1].split(" ")[1].split("\"")[0])
        @Expect(expandedHeight >= baselineHeight + 50.0, true)
    }

    @TestCase
    func flowchartConsumesMinimumNodeWidthAndDiagramPadding() {
        let source = "flowchart LR\nA[Input] --> B[Output]"
        let renderer = MermaidRenderer()
        let defaults = renderer.renderSvg(source)
        let sized = renderer.renderSvg(
            "---\nconfig:\n  flowchart:\n    minNodeWidth: 180\n    diagramPadding: 27\n---\n" + source)
        @Assert(defaults.supported && sized.supported)
        let naturalWidth = Float64.parse(defaults.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        let paddedWidth = Float64.parse(sized.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        @Expect(paddedWidth > naturalWidth, true)
        @Expect(paddedWidth >= 2.0 * 180.0 + 2.0 * 27.0, true)
    }

    @TestCase
    func d3BasisPathMatchesOfficialCurveBasisControlPoints() {
        // Expected values come from d3-shape/src/curve/basis.js for:
        // [[0,0],[12,6],[30,18],[42,0],[60,12]]
        let out = StringBuilder()
        appendD3BasisPath(out, [
            AnchorPoint(0.0, 0.0),
            AnchorPoint(12.0, 6.0),
            AnchorPoint(30.0, 18.0),
            AnchorPoint(42.0, 0.0),
            AnchorPoint(60.0, 12.0)
        ])
        let path = out.toString()

        @Expect(path.contains("M 0.000000 0.000000"), true)
        @Expect(path.contains("L 2.000000 1.000000"), true)
        @Expect(path.contains("C 4.000000 2.000000, 8.000000 4.000000, 13.000000 7.000000"), true)
        @Expect(path.contains("C 18.000000 10.000000, 24.000000 14.000000, 29.000000 13.000000"), true)
        @Expect(path.contains("C 34.000000 12.000000, 38.000000 6.000000, 43.000000 5.000000"), true)
        @Expect(path.contains("C 48.000000 4.000000, 54.000000 8.000000, 57.000000 10.000000"), true)
        @Expect(path.contains("L 60.000000 12.000000"), true)
    }

    @TestCase
    func detectsFlowchartHeader() {
        let renderer = MermaidRenderer()
        @Expect(renderer.supportsDiagramKind(renderer.detectDiagramKind("flowchart LR\nA-->B")), true)
        @Expect(renderer.supportsDiagramKind(renderer.detectDiagramKind("graph TD\nA-->B")), true)
    }

    @TestCase
    func rendersSequenceDiagramSvgString() {
        let result = MermaidRenderer().renderSvg("sequenceDiagram\nA->>B: hello")
        @Expect(result.supported, true)
        @Expect(diagramKindName(result.kind), "sequence")
        @Expect(result.svg.contains("class=\"mmd-sequence mermaid4cj-sequence\""), true)
        @Expect(result.svg.contains("hello"), true)
        @Expect(result.svg.contains("marker-end=\"url(#mmd-seq-arrow)\""), true)
    }

    @TestCase
    func unsupportedDiagramReturnsErrorSvg() {
        let result = MermaidRenderer().renderSvg("unrecognizedDiagram\nsection A\nTask: 5: Me")
        @Expect(result.supported, false)
        @Expect(result.svg.contains("mermaid4cj-error"), true)
        @Expect(result.svg.contains("Unsupported Mermaid diagram"), true)
    }

    @TestCase
    func unsupportedDiagramReturnsErrorMarkitHtml() {
        let result = MermaidRenderer().renderMarkitHtml("unrecognizedDiagram\nsection A\nTask: 5: Me")
        @Expect(result.supported, false)
        @Expect(result.html.contains("mermaid4cj-error"), true)
        @Expect(result.html.contains("Unsupported Mermaid diagram"), true)
        @Expect(result.html.contains("data-mermaid4cj-theme=\"css\""), true)
    }

    @TestCase
    func rendersFlowchartSvgStringWithEscapedUnicodeLabel() {
        let source = "flowchart TD\nA[开始 <go>] --> B[结束 & 完成]"
        let result = MermaidRenderer().renderSvg(source, options: MermaidRenderOptions(idPrefix: "case1", title: Some("流程")))
        @Expect(result.supported, true)
        @Expect(result.svg.contains("<svg"), true)
        // Fixed Mermaid sanitizes the unknown raw HTML element before rendering.
        let parsed = FlowchartParser().parse(source)
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.nodes[0].labelText, Some("开始 "))
        @Expect(result.svg.contains("开始 &lt;go&gt;"), false)
        @Expect(result.svg.contains("开始 "), true)
        @Expect(result.svg.contains("结束 &amp; 完成"), true)
        @Expect(result.svg.contains("id=\"case1_flowchart-v2-pointEnd\""), true)

        // An encoded literal tag preserves the existing XML escaping contract.
        let encoded = MermaidRenderer().renderSvg("flowchart TD\nA[开始 &lt;go&gt;] --> B[结束 & 完成]",
            options: MermaidRenderOptions(idPrefix: "case1", title: Some("流程")))
        @Expect(encoded.supported, true)
        @Expect(encoded.svg.contains("开始 &lt;go&gt;"), true)
        @Expect(encoded.svg.contains("结束 &amp; 完成"), true)
        @Expect(encoded.svg.contains("id=\"case1_flowchart-v2-pointEnd\""), true)
    }

    @TestCase
    func renderOptionsCanUseCustomTextMeasurerForCliMeasurementAdapter() {
        let source = "flowchart LR\nA -->|wide| B"
        let parsed = FlowchartParser().parse(source)
        @Expect(parsed.diagnostics.isEmpty(), true)

        let defaultLayout = FlowchartLayout().layout(parsed.diagram)
        let measuredLayout = FlowchartLayout(textMeasurer: FixedMermaidTextMeasurer()).layout(parsed.diagram)
        let result = MermaidRenderer().renderSvg(
            source,
            options: MermaidRenderOptions(textMeasurer: FixedMermaidTextMeasurer())
        )

        @Expect(result.supported, true)
        @Expect(measuredLayout.width > defaultLayout.width, true)
        @Expect(result.svg.contains(">wide</text>"), true)
        @Expect(result.svg.contains("edge-label-bg"), false)
    }

    @TestCase
    func writesSvgToOutputStream() {
        let out = ByteBuffer()
        let result = MermaidRenderer().renderSvgToStream("graph LR\nA --> B", out)
        @Expect(result.supported, true)
        let written = String.fromUtf8(readToEnd(out))
        @Expect(written, result.svg)
    }

    @TestCase
    func writesSvgFile() {
        let path = Path("build/mermaid4cj-test.svg")
        let result = MermaidRenderer().renderSvgFile("graph TD\nA --> B", path)
        @Expect(result.supported, true)
        @Expect(exists(path), true)
        remove(path)
    }

    @TestCase
    func renderMarkitHtmlUsesOneCssThemeClassProtocol() {
        let result = MermaidRenderer().renderMarkitHtml(
            "graph TD\nA[Light] --> B[Dark]",
            options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "diagram-1")
        )
        @Expect(result.supported, true)
        @Expect(result.html.contains("class=\"mk-mermaid-container mermaid4cj-container\""), true)
        @Expect(result.html.contains("data-mermaid4cj=\"native\""), true)
        @Expect(result.html.contains("data-mermaid4cj-theme=\"css\""), true)
        @Expect(result.html.contains("mk-mermaid-theme-css"), true)
        @Expect(result.html.contains("mk-mermaid-theme-dark"), false)
        @Expect(result.html.contains("class=\"edge-marker\""), true)
        @Expect(result.html.contains("id=\"diagram-1-dark_flowchart-v2-pointEnd\""), false)
    }

    @TestCase
    func renderMarkitHtmlSupportsCssThemeSequence() {
        let result = MermaidRenderer().renderMarkitHtml(
            "sequenceDiagram\nparticipant A as Alice\nparticipant B as Bob\nA-->>B: hello",
            options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "seq-1")
        )
        @Expect(result.supported, true)
        @Expect(result.html.contains("data-mermaid4cj-theme=\"css\""), true)
        @Expect(result.html.contains("class=\"edge-marker\""), true)
        @Expect(result.html.contains("seq-1-dark-seq-arrow"), false)
        @Expect(result.html.contains("Alice"), true)
        @Expect(result.html.contains("Bob"), true)
    }

    @TestCase
    func renderMarkitHtmlScopesNonFlowchartSvgStylesByRenderedSvgId() {
        let classResult = MermaidRenderer().renderMarkitHtml(
            "---\nconfig:\n  themeCSS: |\n    .class-box { fill:#ff0; }\n---\n" +
                "classDiagram\nclass Animal\nAnimal : +name\nAnimal : +speak()",
            options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "class-scope")
        )
        @Expect(classResult.supported, true)
        @Expect(classResult.html.count("#class-scope-css .class-box{"), 1)
        @Expect(classResult.html.count("#class-scope-dark .class-box{"), 0)
        @Expect(classResult.html.count("<style>.class-box{"), 0)
        @Expect(classResult.html.count("}.class-box{"), 0)

        let stateResult = MermaidRenderer().renderMarkitHtml(
            "stateDiagram-v2\n[*] --> Ready\nReady --> Done\nDone --> [*]",
            options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "state-scope")
        )
        @Expect(stateResult.supported, true)
        @Expect(stateResult.html.count("--_bg:var(--mmd-bg,#fff)"), 1)
        @Expect(stateResult.html.count("#state-scope-dark{background:"), 0)
        @Expect(stateResult.html.count("<style>svg{background:"), 0)
        @Expect(stateResult.html.count("}.state-node{"), 0)

        let ganttResult = MermaidRenderer().renderMarkitHtml(
            "gantt\ntitle Plan\nsection Build\nTask :a1, 2024-01-01, 2d",
            options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "gantt-scope", nowMillis: Some(0), timeZone: Some("UTC"))
        )
        @Expect(ganttResult.supported, true)
        @Expect(ganttResult.html.count("--_bg:var(--mmd-bg,#fff)"), 1)
        @Expect(ganttResult.html.count("#gantt-scope-dark .gantt-task{"), 0)
        @Expect(ganttResult.html.count("}.gantt-task{"), 0)
    }

    @TestCase
    func renderMarkitHtmlPreservesCustomPrefixesTitleAndEscapedSource() {
        let result = MermaidRenderer().renderMarkitHtml(
            "graph LR\nA[开始 <go>] --> B",
            options: MermaidHtmlOptions(classPrefix: "custom-mmd", idPrefix: "custom-1",
                title: Some("Title <&>"), includeSource: true)
        )
        @Expect(result.supported, true)
        @Expect(result.html.count("<svg"), 1)
        @Expect(result.html.contains("custom-mmd-theme-css"), true)
        @Expect(result.html.contains("class=\"edge-marker\""), true)
        @Expect(result.html.contains("Title &lt;&amp;&gt;"), true)
        @Expect(result.html.contains("开始 &lt;go&gt;"), true)
        @Expect(result.html.contains("<pre class=\"custom-mmd-source\"><code class=\"language-mermaid\">"), true)
    }

    @TestCase
    func renderMarkitHtmlCanIncludeEscapedSourceForFallbackUi() {
        let result = MermaidRenderer().renderMarkitHtml(
            "graph TD\nA[开始 <go>] --> B",
            options: MermaidHtmlOptions(classPrefix: "mmd", includeSource: true)
        )
        @Expect(result.html.contains("<pre class=\"mmd-source\"><code class=\"language-mermaid\">"), true)
        @Expect(result.html.contains("开始 &lt;go&gt;"), true)
    }

    @TestCase
    func exposesInheritedColorVariablesForMarkitWebsite() {
        let css = MermaidRenderer.markitThemeCss()
        @Expect(css.contains("html[data-theme=\"dark\"]{"), true)
        @Expect(css.contains("--mmd-surface:"), true)
        @Expect(css.contains("--mmd-fg:"), true)
        @Expect(css.contains("--mmd-critical:"), true)
        @Expect(css.contains("display:"), false)
    }

    @TestCase
    func renderSvgFileWithExplicitTokensSupportsCliPdfAssets() {
        let path = Path("build/mermaid4cj-dark-test.svg")
        let result = MermaidRenderer().renderSvgFile(
            "graph LR\nA --> B",
            path,
            options: MermaidRenderOptions(idPrefix: "pdf-mermaid", tokens: ThemeTokens(surface:"#374151", foreground:"#f9fafb"))
        )
        @Expect(result.supported, true)
        @Expect(exists(path), true)
        @Expect(String.fromUtf8(File.readFrom(path)).contains("id=\"pdf-mermaid_flowchart-v2-pointEnd\""), true)
        remove(path)
    }

    @TestCase
    func rendersCommonShapesAndEdgeStyles() {
        let source = """
flowchart TD
A([Start]) -. optional .-> B[[Work]]
B ==> C{Decision}
C --- D((End))"""
        let result = MermaidRenderer().renderSvg(source)
        @Expect(result.supported, true)
        let svg = result.svg
        @Expect(svg.contains("stroke-dasharray=\"2\""), true)
        @Expect(svg.contains("stroke-width=\"3.5\""), true)
        @Expect(svg.contains("<circle"), true)
        @Expect(svg.contains("-node-divider"), true)
        @Expect(svg.contains("<polygon"), true)
        @Expect(svg.contains("optional"), true)
    }

    @TestCase
    func rendersMigratedOfficialNodeDataShapes() {
        let result = MermaidRenderer().renderSvg("""
flowchart TD
A@{ shape: hex, label: "Hex" }
B@{ shape: in-out, label: "Input" }
C@{ shape: out-in, label: "Output" }
D@{ shape: trapezoid, label: "Trap" }
E@{ shape: manual, label: "Manual" }
F@{ shape: double-circle, label: "Stop" }
G@{ shape: card, label: "Card" }
H@{ shape: lined-process, label: "Lined" }
I@{ shape: start }
J@{ shape: stop }
K@{ shape: junction }
L@{ shape: fork }
M@{ shape: doc, label: "Doc" }
N@{ shape: stacked-rectangle, label: "Stack" }
O@{ shape: divided-process, label: "Divided" }
P@{ shape: datastore, label: "Store" }
Q@{ shape: triangle, label: "Tri" }
R@{ shape: sloped-rectangle, label: "Slope" }
S@{ shape: crossed-circle }
T@{ shape: tagged-process, label: "Tagged" }
U@{ shape: tagged-document, label: "TagDoc" }
V@{ shape: paper-tape, label: "Tape" }
W@{ shape: hourglass }
X@{ shape: notched-pentagon, label: "Loop" }
Y@{ shape: flipped-triangle, label: "File" }
Z@{ shape: delay, label: "Delay" }
AA@{ shape: curved-trapezoid, label: "Display" }
AB@{ shape: window-pane, label: "Storage" }
AC@{ shape: lined-cylinder, label: "Disk" }
AD@{ shape: horizontal-cylinder, label: "Das" }
AE@{ shape: stacked-document, label: "Docs" }
AF@{ shape: lined-document, label: "LineDoc" }
AG@{ shape: bang, label: "Bang" }
AH@{ shape: cloud, label: "Cloud" }
AI@{ shape: lightning-bolt }
AJ@{ shape: bow-tie-rectangle, label: "Stored" }
AK@{ shape: brace, label: "Note" }
AL@{ shape: text, label: "Plain" }
AM@{ shape: brace-r, label: "Right" }
AN@{ shape: braces, label: "Both" }
""")
        @Expect(result.supported, true)
        let svg = result.svg
        @Expect(svg.contains("outer-circle"), true)
        @Expect(svg.contains("inner-circle"), true)
        @Expect(svg.contains("-node-divider"), true)
        @Expect(svg.contains("-node-inner"), true)
        @Expect(svg.contains("outer-path"), true)
        @Expect(svg.contains("stroke-dasharray=\""), true)
        @Expect(svg.contains("class=\"nodeLabel\""), true)
        @Expect(svg.contains(">Doc</text>"), true)
        @Expect(svg.contains("-node-cross"), true)
        @Expect(svg.contains(">Tape</text>"), true)
        @Expect(svg.contains(">Delay</text>"), true)
        @Expect(svg.contains(">Disk</text>"), true)
        @Expect(svg.contains(">Docs</text>"), true)
        @Expect(svg.contains(">Cloud</text>"), true)
        @Expect(svg.contains(">Bang</text>"), true)
        @Expect(svg.contains(">Stored</text>"), true)
        @Expect(svg.contains(">Note</text>"), true)
        @Expect(svg.contains(">Plain</text>"), true)
        @Expect(svg.contains(">Right</text>"), true)
        @Expect(svg.contains(">Both</text>"), true)
    }

    @TestCase
    func rendersMigratedOldEllipseAndOddShapesWithoutFallbacks() {
        let result = MermaidRenderer().renderSvg("""
flowchart TD
A(-Ellipse text-) --> B>Odd text]
""")
        @Expect(result.supported, true)
        let svg = result.svg
        let ellipseClasses = svg.split("<ellipse ")[1].split("class=\"")[1].split("\"")[0].split(" ")
        @Expect(ellipseClasses.contains("mmd-node"), true)
        @Expect(svg.contains(">Ellipse text</text>"), true)
        @Expect(svg.contains(">Odd text</text>"), true)
        @Expect(svg.contains(" L "), true)
    }

    @TestCase
    func rendersComplexShapesWithOfficialPathFamilies() {
        let result = MermaidRenderer().renderSvg("""
flowchart TD
A@{ shape: cloud, label: "Cloud" }
B@{ shape: bang, label: "Bang" }
C@{ shape: bow-tie-rectangle, label: "Stored" }
D@{ shape: stacked-document, label: "Docs" }
E@{ shape: brace, label: "Note" }
F@{ shape: brace-r, label: "Right" }
G@{ shape: braces, label: "Both" }
""")
        @Expect(result.supported, true)
        let svg = result.svg
        let cloud = svg.split("data-id=\"A\"")[1].split("</g>")[0]
        let bang = svg.split("data-id=\"B\"")[1].split("</g>")[0]
        @Expect(cloud.count(" A") == 4, true)
        let points = bang.split("points=\"")[1].split("\"")[0].split(" ")
        @Expect(points.size, 28)
        @Expect(svg.contains("-node-inner"), true)
        @Expect(svg.contains("fill=\"none\""), true)
        @Expect(svg.contains(">Stored</text>"), true)
        @Expect(svg.contains(">Docs</text>"), true)
        @Expect(svg.contains(">Both</text>"), true)
    }

    @TestCase
    func rendersStadiumRadiusFromHeightLikeOfficialShape() {
        let result = MermaidRenderer().renderSvg("flowchart TD\nA([Start])")

        @Expect(result.supported, true)
        @Expect(result.svg.contains("rx=\"27\""), true)
    }

    @TestCase
    func rendersOfficialFlowchartSvgGroupsAndDataIds() {
        let result = MermaidRenderer().renderSvg(
            "flowchart TD\nA[Start] -->|go| B[Done]\nA e1@--> B",
            options: MermaidRenderOptions(idPrefix: "my-svg")
        )
        @Expect(result.supported, true)
        let svg = result.svg
        @Expect(svg.contains("<g class=\"root\"><g class=\"clusters\"/><g class=\"edgePaths\">"), true)
        @Expect(svg.contains("</g><g class=\"edgeLabels\">"), true)
        @Expect(svg.contains("</g><g class=\"nodes\">"), true)
        @Expect(svg.split(">")[0].contains(" id=\"my-svg\""), true)
        @Expect(svg.contains("#my-svg .nodeLabel,#my-svg .edgeLabel{"), true)
        @Expect(svg.contains("id=\"my-svg-L_A_B_0\""), true)
        @Expect(svg.contains("data-id=\"L_A_B_0\""), true)
        @Expect(svg.contains("id=\"my-svg-e1\""), true)
        @Expect(svg.contains("data-id=\"e1\""), true)
        @Expect(svg.contains("data-edge=\"true\" data-et=\"edge\""), true)
        @Expect(svg.contains("data-look=\"classic\""), true)
        @Expect(svg.contains("id=\"my-svg-flowchart-A-0\" data-id=\"A\" transform=\"translate("), true)
        @Expect(svg.contains("<text class=\"nodeLabel\""), true)
        @Expect(svg.contains("<text class=\"edgeLabel\""), true)
        @Expect(svg.contains(">Start</text>"), true)
        @Expect(svg.contains("class=\"edgeLabel\""), true)
        @Expect(svg.contains(">go</text>"), true)
        @Expect(svg.contains("labelBkg"), false)
        @Expect(svg.contains("edge-label-bg"), false)
    }

    @TestCase
    func rendersClassDefAndStyleSubsetIntoSvg() {
        let source = """
flowchart TD
A[Start]:::hot --> B[Done]
classDef hot fill:#f9f,stroke:#333,color:#111
style B fill:#bbf,stroke:#00f,color:#fff"""
        let result = MermaidRenderer().renderSvg(source)
        @Expect(result.supported, true)
        let svg = result.svg
        @Expect(svg.contains("fill=\"#f9f\""), true)
        @Expect(svg.contains("stroke=\"#333\""), true)
        @Expect(svg.contains("fill=\"#bbf\""), true)
        @Expect(svg.contains("stroke=\"#00f\""), true)
        @Expect(svg.contains("fill=\"#fff\""), true)
        @Expect(svg.contains(">Done</text>"), true)
    }

    @TestCase
    func rendersSubgraphAsClusterFromParsedMembership() {
        let result = MermaidRenderer().renderSvg("""
flowchart TB
subgraph A [Outer]
  subgraph B [Inner]
    c[Child]
  end
  a[Start] --> c
end
""")
        @Expect(result.supported, true)
        @Expect(result.svg.contains("class=\"clusters mmd-subgraphs\""), true)
        @Expect(result.svg.contains("class=\"cluster\" id=\"mmd-A\" data-id=\"A\""), true)
        @Expect(result.svg.contains("class=\"cluster\" id=\"mmd-B\" data-id=\"B\""), true)
        @Expect(result.svg.contains(">Outer</text>"), true)
        @Expect(result.svg.contains(">Inner</text>"), true)
    }

    @TestCase
    func rendersDatabaseShapeAndBidirectionalEdges() {
        let source = "flowchart LR\nDB[(Database)] <--> API[Service]"
        let result = MermaidRenderer().renderSvg(source)
        @Expect(result.supported, true)
        @Expect(result.svg.contains("Database"), true)
        @Expect(result.svg.contains("data-id=\"L_DB_API_0\""), true)
        @Expect(result.svg.count("<marker id="), 2)
        @Expect(result.svg.count("marker-start=\"url(#mmd_flowchart-v2-pointStart)\""), 1)
        @Expect(result.svg.count("marker-end=\"url(#mmd_flowchart-v2-pointEnd)\""), 1)
    }

    @TestCase
    func flowchartPointMarkersOffsetRenderedPathEndpointsLikeOfficialRenderer() {
        let source = "flowchart LR\nA[Write Markdown] --> B[markit-cli render]"
        let renderer = MermaidRenderer()
        let parsed = renderer.parseFlowchart(source)
        @Expect(parsed.diagnostics.isEmpty(), true)
        let result = renderer.renderFlowchartSvg(parsed)
        @Expect(result.supported, true)

        let path = attributeValueForId(result.svg, "mmd-L_A_B_0", "d")
        let segments = path.split("L")
        let end = segments[segments.size - 1].trimAscii().split(" ", removeEmpty: true)
        let nodeId = "mmd-flowchart-B-1"
        let transform = attributeValueForId(result.svg, nodeId, "transform")
        let center = transform.split("(")[1].split(")")[0].split(",")
        let box = result.svg.split("id=\"" + nodeId + "\"")[1].split("<rect ")[1].split("/>")[0]
        let localX = Float64.parse(box.split(" x=\"")[1].split("\"")[0])
        @Expect(abs(Float64.parse(end[0]) - (Float64.parse(center[0]) + localX - 4.0)) < 0.02, true)
        @Expect(abs(Float64.parse(end[1]) - Float64.parse(center[1].trimAscii())) < 0.02, true)
    }

    @TestCase
    func rendersChainedAndMultipleTargetEdges() {
        let result = MermaidRenderer().renderSvg("flowchart TD\nA-->B-->C\nA --> D & E")
        @Expect(result.supported, true)
        @Expect(result.svg.count("class=\"mmd-edge flowchart-link"), 4)
        @Expect(result.svg.contains("edge-thickness-normal"), true)
        @Expect(result.svg.contains("edge-pattern-solid"), true)
        @Expect(result.svg.contains(">E</text>"), true)
    }

    @TestCase
    func rendersNodeDataMultilineLabelsAsHtmlBreaks() {
        let result = MermaidRenderer().renderSvg("""
flowchart TB
A@{
  label: "This is a
    multiline string"
}
""")
        @Expect(result.supported, true)
        @Expect(result.svg.contains(">multiline string</tspan>"), true)
    }

    @TestCase
    func rendersFlowchartLabelsAsPureSvgTextForTypstPdf() {
        let result = MermaidRenderer().renderSvg("""
flowchart TD
A[Start] -->|go| B@{
  label: "Done
    today"
}
""")
        @Expect(result.supported, true)
        let svg = result.svg
        @Expect(svg.contains("<text class=\"nodeLabel\""), true)
        @Expect(svg.contains("<text class=\"edgeLabel\""), true)
        @Expect(svg.contains(">Start</text>"), true)
        @Expect(svg.contains(">go</text>"), true)
        @Expect(svg.contains(">today</tspan>"), true)
        @Expect(svg.contains("<foreignObject"), false)
        @Expect(svg.contains("labelBkg"), false)
        @Expect(svg.contains("edge-label-bg"), false)
    }

    @TestCase
    func rendersUpstreamMarkdownStringLabelsWithoutBacktickDelimiters() {
        let result = MermaidRenderer().renderSvg("""
flowchart TD
A["`The cat in **the** hat`"] -- "`The *bat* in the chat`" --> B["The dog"]
C@{ label: "`Node **data** label`" }
""")
        @Expect(result.supported, true)
        @Expect(result.svg.contains(">the</tspan>"), true)
        @Expect(result.svg.contains(">bat</tspan>"), true)
        @Expect(result.svg.contains(">data</tspan>"), true)
        @Expect(result.svg.contains("`The cat"), false)
    }

    @TestCase
    func rendersUpstreamMarkdownStringSubgraphTitlesWithoutBacktickDelimiters() {
        let result = MermaidRenderer().renderSvg("""
flowchart LR
subgraph "`**Two**`"
  c("`The **cat** in the hat`") -- "`1o **ipa**`" --> d("The dog in the hog")
end
""")
        @Expect(result.supported, true)
        @Expect(result.svg.contains(">Two<"), true)
        @Expect(result.svg.contains(">cat</tspan>"), true)
        @Expect(result.svg.contains(">ipa</tspan>"), true)
        @Expect(result.svg.contains("`**Two**`"), false)
    }

    @TestCase
    func migratesUpstreamSelfLoopRenderingAsOneSvgPath() {
        let result = MermaidRenderer().renderSvg("""
flowchart TD
A[Christmas] -->|Get money| B(Go shopping)
C --> C""")
        @Expect(result.supported, true)
        @Expect(result.svg.count("class=\"mmd-edge flowchart-link"), 2)
        @Expect(result.svg.contains("cyclic-special"), false)
        @Expect(result.svg.contains("data-id=\"L_C_C_0\""), true)
        @Expect(result.svg.contains("L_C_C_0\" class=\"mmd-edge flowchart-link"), true)
        let loop = attributeValueForId(result.svg, "mmd-L_C_C_0", "d")
        @Expect(loop.startsWith("M") && loop.count("C") + loop.count("L") >= 2, true)
    }

    @TestCase
    func parsedFlowchartCanRenderMultipleThemesWithoutReparse() {
        let renderer = MermaidRenderer()
        let parsed = renderer.parseFlowchart("flowchart TD\nA[Start] --> B[Done]")
        @Expect(parsed.diagnostics.isEmpty(), true)
        let light = renderer.renderFlowchartSvg(parsed, options: MermaidRenderOptions(idPrefix: "parsed-light"))
        let dark = renderer.renderFlowchartSvg(parsed, options: MermaidRenderOptions(tokens:ThemeTokens(surface:"#374151",foreground:"#f9fafb"), idPrefix: "parsed-dark"))
        @Expect(light.supported, true)
        @Expect(dark.supported, true)
        @Expect(light.svg.contains("id=\"parsed-light_flowchart-v2-pointEnd\""), true)
        @Expect(dark.svg.contains("id=\"parsed-dark_flowchart-v2-pointEnd\""), true)
    }

    private func diagramKindName(kind: DiagramKind): String {
        match (kind) {
            case DiagramKind.Sequence => return "sequence"
            case DiagramKind.Flowchart => return "flowchart"
            case DiagramKind.Mindmap => return "mindmap"
            case DiagramKind.Class => return "class"
            case DiagramKind.Er => return "er"
            case DiagramKind.Pie => return "pie"
            case DiagramKind.State => return "state"
            case _ => return "unsupported"
        }
    }

    private func attributeValueForId(svg: String, id: String, attribute: String): String {
        let idNeedle = "id=\"" + id + "\""
        let idPosition = svg.indexOf(idNeedle).getOrThrow()
        var elementStart = idPosition
        while (elementStart > 0 && svg[elementStart] != b'<') {
            elementStart--
        }
        let elementEnd = svg.indexOf(b'>', idPosition).getOrThrow()
        let attrNeedle = attribute + "=\""
        let attrPosition = svg.indexOf(attrNeedle, elementStart).getOrThrow()
        if (attrPosition >= elementEnd) {
            return ""
        }
        let valueStart = attrPosition + attrNeedle.size
        let valueEnd = svg.indexOf(b'"', valueStart).getOrThrow()
        return svg[valueStart..valueEnd]
    }

}
