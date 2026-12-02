package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.StateDiagramParser
import mermaid4cj.layout.{StateLayoutPlan, layoutStateDiagram}
import mermaid4cj.svg.StateSvgWriter

@Test
@Tag[Mermaid4cj]
class MermaidStateNeoComponentTests {
    private func prepare(look: String, padding!: ?Float64 = None<Float64>, radius!: ?Float64 = None<Float64>):
        (StateParseResult, MermaidRenderOptions, StateLayoutPlan) {
        let host = MermaidConfig()
        host.look = "classic"
        host.state.look = look
        host.fontFamily = "Arial"
        host.fontSize = 16.0
        host.state.padding = padding
        host.state.radius = radius
        host.themeCSS = "[data-look=\"neo\"] > .state-label {font-size:20px}"
        let source = "stateDiagram-v2\nstate Container {\nA --> B\n}\n"
        let parsed = StateDiagramParser().parse(source,
            options: MermaidParseOptions(config: host, nowMillis: 0, timeZone: "UTC"))
        let options = MermaidRenderOptions(idPrefix: "state-neo-components", nowMillis: 0, timeZone: "UTC",
            tokens: ThemeTokens(surface: "#ffeedd", surfaceAlt: "#112233")).withSourceContext(parsed.context)
        return (parsed, options, layoutStateDiagram(parsed.diagram, options))
    }
    private func author(plan: StateLayoutPlan, id: String): Int64 {
        for (i in 0..plan.nodes.size) {
            if (let Some(node) <- plan.nodes[i].source.sourceNode) {
                if (node.id == id) { return i }
            }
        }
        return -1
    }
    @TestCase
    func neoUsesPhysicalPaddingAndTheSameMeasuredAndWrittenLookFact() {
        let classic = prepare("classic")
        let neo = prepare("neo")
        @Expect(!classic[0].hasErrors())
        @Expect(!neo[0].hasErrors())
        let a = author(neo[2], "A")
        let before = author(classic[2], "A")
        let container = author(neo[2], "Container")
        let classicContainer = author(classic[2], "Container")
        @Expect(a >= 0 && before >= 0 && container >= 0 && classicContainer >= 0)
        if (a >= 0 && before >= 0 && container >= 0 && classicContainer >= 0) {
            @Expect(classic[2].nodes[before].naturalWidth, 56.0)
            @Expect(classic[2].nodes[before].padY, 10.0)
            @Expect(neo[2].nodes[a].padY, 12.0)
            @Expect(neo[2].nodes[a].radius, 10.0)
            @Expect(neo[2].nodes[a].groupElement.attributes["data-look"], "neo")
            @Expect(classic[2].nodes[before].groupElement.attributes["data-look"], "classic")
            // This selector must already match during measurement, not only
            // after the writer has serialized a new attribute.
            @Expect(neo[2].nodes[a].label.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size, 20.0)
            @Expect(classic[2].nodes[before].label.prepared.geometry.styledPlan.getOrThrow().rootStyle.font.size, 16.0)
            @Expect(neo[2].nodes[container].preparedShape.presentation["fill"], neo[2].paints.surface)
            @Expect(neo[2].nodes[container].preparedShape.presentation["fill-opacity"], "1")
            @Expect(classic[2].nodes[classicContainer].preparedShape.presentation["fill"], classic[2].paints.surfaceAlt)
            @Expect(classic[2].nodes[classicContainer].preparedShape.presentation["fill-opacity"], "0.5")
        }
        let padded = prepare("neo", padding: 4.5, radius: 7.0)
        let p = author(padded[2], "A")
        @Expect(p >= 0)
        if (p >= 0) {
            @Expect(padded[2].nodes[p].padY, 4.5)
            @Expect(padded[2].nodes[p].radius, 7.0)
            @Expect(padded[2].nodes[p].preparedShape.presentation["rx"], "7")
        }
        let zero = prepare("neo", padding: 0.0)
        let z = author(zero[2], "A")
        @Expect(z >= 0)
        if (z >= 0) { @Expect(zero[2].nodes[z].padY, 0.0) }
        // Exactly one actual SVG serialization, with the same physical look
        // fact. This is not a repeated same-input render/cacheEqual loop.
        let written = StateSvgWriter().writeResult(neo[0].diagram, neo[1])
        @Expect(written.supported)
        @Expect(written.svg.contains("data-look=\"neo\""))
        @Expect(written.svg.contains("font-size:20px"))
    }
}
