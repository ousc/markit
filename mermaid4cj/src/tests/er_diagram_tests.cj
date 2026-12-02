package mermaid4cj.tests

import std.convert.*
import std.fs.{Path, exists, remove}
import std.math.abs
import std.regex.Regex
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.{ErCardinality, ErDirection, MermaidHtmlOptions, MermaidRenderOptions, MermaidRenderer}
import mermaid4cj.core.MermaidConfig

@Test
@Tag[Mermaid4cj]
class MermaidErDiagramTests {
    @TestCase
    func nestedGroupsFollowTheOrderOfTheirFirstMember() {
        let source = "erDiagram\nsubgraph outer\nA\nB\nsubgraph inner\nC\nend\nend"
        let result = MermaidRenderer().renderMarkitHtml(source)
        @Assert(result.supported)
        let group = erSvgBetween(result.html, "data-id=\"inner\">", "</g>")
        let box = erSvgBetween(group, "<rect", ">")
        let a = erSvgBetween(result.html, "data-id=\"A\" transform=\"translate(", ",")
        let b = erSvgBetween(result.html, "data-id=\"B\" transform=\"translate(", ",")
        let ax = Float64.parse(a[(a.indexOf("(").getOrThrow() + 1)..])
        let bx = Float64.parse(b[(b.indexOf("(").getOrThrow() + 1)..])
        @Expect(ax < bx && bx < erSvgNumber(box, "x"))
    }

    @TestCase
    func centersAnIsolatedEntityBesideATallEntityInTheSameRank() {
        let source = "erDiagram\nA {\n string one\n string two\n string three\n}\nB\nA ||--|| C : links"
        let result = MermaidRenderer().renderMarkitHtml(source)
        @Assert(result.supported)
        let a = erSvgBetween(result.html, "data-id=\"A\" transform=", ">")
        let b = erSvgBetween(result.html, "data-id=\"B\" transform=", ">")
        @Expect(a.split(",")[1], b.split(",")[1])
    }

    @TestCase
    func alignedAuthorPaintPreservesStrokeWidthAndUsesContrastInk() {
        let source = "erDiagram\nA ||--|| B : links\nstyle A fill:#abcdef,stroke:#ff0000,stroke-width:4px\n"
        let result = MermaidRenderer().renderMarkitHtml(source)
        @Expect(result.supported)
        @Expect(result.html.contains("style=\"rx:var(--_r);fill:#abcdef;stroke:#ff0000;stroke-width:4px;\""))
        @Expect(result.html.contains("fill=\"var(--mmd-fg-on-light,#1f1f1f)\""))
    }

    @TestCase
    func alignedRelationsShareTheirIdentityWithLabelsAndKeepRichSpans() {
        let source = "erDiagram\n  \"This **is** _Markdown_\" ||--o{ ITEM : \"owns **many**\"\n"
        let result = MermaidRenderer().renderMarkitHtml(source)
        @Expect(result.supported)
        @Expect(result.html.contains("<tspan font-weight=\"var(--_w)\">many</tspan>"))
        @Expect(result.html.contains("<tspan font-weight=\"var(--_w)\">is</tspan>"))
        @Expect(result.html.contains("<tspan font-style=\"italic\">Markdown</tspan>"))
        let id = "data-id=\"id_entity-This **is** _Markdown_-0_entity-ITEM-1_0\""
        @Expect(result.html.count(id), 2)
    }

    @TestCase
    func migratesUpstreamDocsOrderExampleRelations() {
        let parsed = MermaidRenderer().parseErDiagram("""
erDiagram
    CUSTOMER ||--o{ ORDER : places
    ORDER ||--|{ LINE-ITEM : contains
    CUSTOMER }|..|{ DELIVERY-ADDRESS : uses
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.entities.size, 4)
        @Expect(parsed.diagram.relationships.size, 3)
        @Expect(parsed.diagram.relationships[0].source, "CUSTOMER")
        @Expect(parsed.diagram.relationships[0].target, "ORDER")
        @Expect(cardinalityName(parsed.diagram.relationships[0].sourceCardinality), "ExactlyOne")
        @Expect(cardinalityName(parsed.diagram.relationships[0].targetCardinality), "ZeroOrMore")
        @Expect(parsed.diagram.relationships[0].identifying, true)
        @Expect(parsed.diagram.relationships[2].identifying, false)
        @Expect(parsed.diagram.relationships[2].label, "uses")
    }

    @TestCase
    func migratesUpstreamEntityAttributesKeysCommentsAndAliases() {
        let parsed = MermaidRenderer().parseErDiagram("""
erDiagram
    p[Person] {
        string driversLicense PK "The license #"
        string? middleName
        string phone UK
    }
    a["Customer Account"] {
        string email
    }
    p ||--o| a : has
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.entities.size, 2)
        @Expect(parsed.diagram.entities[0].id, "p")
        @Expect(parsed.diagram.entities[0].label, "Person")
        @Expect(parsed.diagram.entities[1].label, "Customer Account")
        @Expect(parsed.diagram.entities[0].attributes.size, 3)
        @Expect(parsed.diagram.entities[0].attributes[0].attributeType, "string")
        @Expect(parsed.diagram.entities[0].attributes[0].name, "driversLicense")
        @Expect(parsed.diagram.entities[0].attributes[0].key, "PK")
        @Expect(parsed.diagram.entities[0].attributes[0].comment, "The license #")
        @Expect(parsed.diagram.entities[0].attributes[1].attributeType, "string?")
        @Expect(cardinalityName(parsed.diagram.relationships[0].targetCardinality), "ZeroOrOne")
    }

    @TestCase
    func migratesUpstreamAliasCardinalityAndDirection() {
        let parsed = MermaidRenderer().parseErDiagram("""
erDiagram
    direction LR
    CAR 1 to zero or more NAMED-DRIVER : allows
    PERSON many(0) optionally to 0+ NAMED-DRIVER : is
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(directionName(parsed.diagram.direction), "LR")
        @Expect(parsed.diagram.relationships.size, 2)
        @Expect(cardinalityName(parsed.diagram.relationships[0].sourceCardinality), "ExactlyOne")
        @Expect(cardinalityName(parsed.diagram.relationships[0].targetCardinality), "ZeroOrMore")
        @Expect(parsed.diagram.relationships[0].identifying, true)
        @Expect(cardinalityName(parsed.diagram.relationships[1].sourceCardinality), "ZeroOrMore")
        @Expect(cardinalityName(parsed.diagram.relationships[1].targetCardinality), "ZeroOrMore")
        @Expect(parsed.diagram.relationships[1].identifying, false)
    }

    @TestCase
    func rendersDedicatedErSvgAndMarkitInterfaces() {
        let source = """
erDiagram
direction LR
CUSTOMER ||--o{ ORDER : places
ORDER {
  int orderNumber PK
  string deliveryAddress
}
CUSTOMER {
  string name
  string custNumber UK
}
"""
        let result = MermaidRenderer().renderSvg(source, options: MermaidRenderOptions(idPrefix: "er1", classPrefix: "mk"))
        @Expect(result.supported, true)
        @Expect(result.svg.count("class=\"mk-er mermaid4cj-er\""), 1)
        @Expect(result.svg.count("class=\"er-entity-box\""), 2)
        @Expect(result.svg.count("class=\"er-attribute-key\""), 2)
        @Expect(result.svg.count("marker-start=\"url(#er1-er-onlyOneStart)\""), 1)
        @Expect(result.svg.count("marker-end=\"url(#er1-er-zeroOrMoreEnd)\""), 1)
        let optionalMany = erSvgBetween(result.svg, "<marker id=\"er1-er-zeroOrMoreEnd\"", "</marker>")
        @Expect(optionalMany.contains("markerUnits=\"userSpaceOnUse\""), true)
        @Expect(optionalMany.contains("<path "), true)
        @Expect(optionalMany.contains("<circle "), true)
        @Expect(erSvgText(erSvgLabelContents(result.svg, "er-relationship-label")), "places")

        let html = MermaidRenderer().renderMarkitHtml(source, options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "er-html"))
        @Expect(html.supported, true)
        // In aligned (CSS) mode the SVG root uses fill="var(--_fg)" instead of id; the
        // container wrapper still confirms the HTML render succeeded.
        @Expect(html.html.count("mk-mermaid-container") > 0, true)
        @Expect(html.html.count("er-html-dark") > 0, false)

        let path = Path("build/mermaid4cj-er-test.svg")
        let fileResult = MermaidRenderer().renderSvgFile(source, path, options: MermaidRenderOptions(idPrefix: "er-file"))
        @Expect(fileResult.supported, true)
        @Expect(exists(path), true)
        remove(path)
    }

    @TestCase
    func reportsMalformedErAttributesClearly() {
        let result = MermaidRenderer().renderSvg("""
erDiagram
PERSON {
  string
}
""")
        @Expect(result.supported, false)
        @Expect(result.diagnostics[0].contains("malformed erDiagram attribute"), true)
    }

    @TestCase
    func configuredDirectionAndMinimumEntitySizeYieldToExplicitBodyDirection() {
        let config = """
---
config:
  er:
    layoutDirection: RL
    minEntityWidth: 166
    minEntityHeight: 104
---
erDiagram
"""
        let body = """
A ||--|| B : owns
"""
        let renderer = MermaidRenderer()
        let configured = renderer.renderSvg(config + "\n" + body)
        let explicit = renderer.renderSvg(config + "\ndirection LR\n" + body)
        @Assert(configured.supported && explicit.supported)

        let a = erSvgEntityBox(configured.svg, "A")
        let b = erSvgEntityBox(configured.svg, "B")
        @Expect(erSvgNumber(b, "x") + erSvgNumber(b, "width") < erSvgNumber(a, "x"))
        for (box in [a, b]) {
            @Expect(erSvgNumber(box, "width") >= 166.0)
            @Expect(erSvgNumber(box, "height") >= 104.0)
        }
        let left = erSvgEntityBox(explicit.svg, "A")
        let right = erSvgEntityBox(explicit.svg, "B")
        @Expect(erSvgNumber(left, "x") + erSvgNumber(left, "width") < erSvgNumber(right, "x"))
    }

    @TestCase
    func connectsManyCardinalityRelationshipToActualEntityBorders() {
        let result = MermaidRenderer().renderSvg("""
erDiagram
direction LR
A ||--|{ B : owns
""", options: MermaidRenderOptions(idPrefix: "er-boundary"))

        @Assert(result.supported)
        let path = erSvgBetween(result.svg, "<path class=\"er-relationship\"", ">")
        @Expect(erSvgAttribute(path, "marker-end"), "url(#er-boundary-er-oneOrMoreEnd)")
        let coordinates = Regex("-?[0-9]+(?:\\.[0-9]+)?(?:[eE][+-]?[0-9]+)?").findAll(erSvgAttribute(path, "d"))
        @Assert(coordinates.size >= 4)
        let startX = Float64.parse(coordinates[0].matchString())
        let startY = Float64.parse(coordinates[1].matchString())
        let endX = Float64.parse(coordinates[coordinates.size - 2].matchString())
        let endY = Float64.parse(coordinates[coordinates.size - 1].matchString())
        let source = erSvgEntityBox(result.svg, "A")
        let target = erSvgEntityBox(result.svg, "B")
        let sourceTop = erSvgNumber(source, "y")
        let targetTop = erSvgNumber(target, "y")
        @Expect(abs(startX - erSvgNumber(source, "x") - erSvgNumber(source, "width")) < 0.001)
        @Expect(abs(endX - erSvgNumber(target, "x")) < 0.001)
        @Expect(startY > sourceTop && startY < sourceTop + erSvgNumber(source, "height"))
        @Expect(endY > targetTop && endY < targetTop + erSvgNumber(target, "height"))
    }

    @TestCase
    func reservesSymmetricLayoutRoomForAnErEntityLoop() {
        let config = MermaidConfig()
        config.fontFamily = Some("Arial")
        config.fontSize = Some(16.0)
        let result = MermaidRenderer().renderSvg("erDiagram\nA ||--o{ A : parent", options: MermaidRenderOptions(config: config))
        @Assert(result.supported)
        let svg = erSvgBetween(result.svg, "<svg", ">")
        @Expect(erSvgAttribute(svg, "viewBox"), "0 0 290 64")
        let node = erSvgEntityBox(result.svg, "A")
        let right = erSvgNumber(node, "x") + erSvgNumber(node, "width")
        @Expect(erSvgNumber(node, "width"), 96.0)
        @Expect(erSvgNumber(node, "height"), 48.0)
        @Expect(abs(right - 192.6963) < 0.01)
        let path = erSvgBetween(result.svg, "<path class=\"er-relationship\"", ">")
        let p = erSvgPathCoordinates(path)
        @Assert(p.size >= 12)
        @Expect(abs(p[0] - right) < 0.001)
        @Expect(abs(p[2] - p[0] - 18.0) < 0.001)
        @Expect(abs(p[p.size - 2] - right) < 0.001)
        @Expect(p[p.size - 1] - p[1], 26.0)
    }

    @TestCase
    func preservesMixedLoopPortsAndUsesContainingErDirection() {
        let source = "erDiagram\ndirection LR\nHUB ||--|| NORTH : assigns\nHUB ||--|| CENTER : owns\n" +
            "HUB ||--|| SOUTH : schedules\nHUB ||--o{ HUB : parent"
        let mixed = MermaidRenderer().renderSvg(source)
        @Assert(mixed.supported)
        let hub = erSvgEntityBox(mixed.svg, "HUB")
        let paths = Regex("<path class=\"er-relationship\"[^>]*>").findAll(mixed.svg)
        @Assert(paths.size == 4)
        let right = erSvgNumber(hub, "x") + erSvgNumber(hub, "width")
        let bottom = erSvgNumber(hub, "y") + erSvgNumber(hub, "height")
        var previousY = erSvgNumber(hub, "y") - 1.0
        for (i in 0..3) {
            let p = erSvgPathCoordinates(paths[i].matchString())
            @Assert(p.size >= 4)
            @Expect(abs(p[0] - right) < 0.001)
            @Expect(p[1] > previousY && p[1] < bottom)
            @Expect(p[2] - p[0] >= 18.0)
            previousY = p[1]
        }
        let loop = erSvgPathCoordinates(paths[3].matchString())
        @Expect(abs(loop[1] - bottom) < 0.001)
        @Expect(abs(loop[loop.size - 1] - bottom) < 0.001)

        let nested = MermaidRenderer().renderSvg("erDiagram\nsubgraph G [Group]\ndirection LR\nA\nend\nA ||--o{ A : inside")
        @Assert(nested.supported)
        let a = erSvgEntityBox(nested.svg, "A")
        let local = erSvgPathCoordinates(erSvgBetween(nested.svg, "<path class=\"er-relationship\"", ">"))
        @Expect(abs(local[1] - erSvgNumber(a, "y") - erSvgNumber(a, "height")) < 0.001)
        @Expect(local[3] - local[1], 18.0)
    }

    @TestCase
    func keepsDenseErPortsDistinctOnTheVisibleLoopOwner() {
        let source = StringBuilder("erDiagram\ndirection LR\n")
        for (i in 0..8) {
            source.append("HUB ||--|| N${i} : branch${i}\n")
        }
        source.append("HUB ||--o{ HUB : parent")
        let result = MermaidRenderer().renderSvg(source.toString())
        @Assert(result.supported)
        let hub = erSvgEntityBox(result.svg, "HUB")
        let top = erSvgNumber(hub, "y")
        let bottom = top + erSvgNumber(hub, "height")
        let right = erSvgNumber(hub, "x") + erSvgNumber(hub, "width")
        let paths = Regex("<path class=\"er-relationship\"[^>]*>").findAll(result.svg)
        @Assert(paths.size == 9)
        var previousY = top - 1.0
        for (i in 0..8) {
            let p = erSvgPathCoordinates(paths[i].matchString())
            @Expect(abs(p[0] - right) < 0.001)
            @Expect(p[1] > previousY && p[1] <= bottom + 0.001)
            previousY = p[1]
        }
    }

    @TestCase
    func wrapsAttributeCommentsWithinNarrowEntity() {
        let source = """
erDiagram
    CUSTOMER {
        string deliveryAddress "订单配送说明附带长英文 Shipping instructions for the selected delivery address"
    }
"""
        let result = MermaidRenderer().renderSvg(source, options: MermaidRenderOptions(availableWidth: 200.0))
        @Assert(result.supported)
        let svg = erSvgBetween(result.svg, "<svg", ">")
        @Expect(erSvgNumber(svg, "width") <= 200.0)
        let comment = erSvgLabelContents(result.svg, "er-attribute-comment")
        @Expect(erSvgText(comment).replace(" ", ""), "订单配送说明附带长英文Shippinginstructionsfortheselecteddeliveryaddress")
        let baselines = Regex(" y=\"[^\"]+\"").findAll(comment)
        @Assert(baselines.size > 1)
        @Expect(baselines[0].matchString() != baselines[baselines.size - 1].matchString())
    }
}

private func erSvgBetween(svg: String, marker: String, close: String): String {
    let start = svg.indexOf(marker).getOrThrow()
    let end = svg.indexOf(close, start + marker.size).getOrThrow()
    return svg[start..end]
}

private func erSvgAttribute(tag: String, name: String): String {
    let marker = " " + name + "=\""
    return erSvgBetween(tag, marker, "\"")[marker.size..]
}

private func erSvgNumber(tag: String, name: String): Float64 {
    return Float64.parse(erSvgAttribute(tag, name))
}

private func erSvgPathCoordinates(path: String): Array<Float64> {
    let values = Regex("-?[0-9]+(?:\\.[0-9]+)?(?:[eE][+-]?[0-9]+)?").findAll(erSvgAttribute(path, "d"))
    return Array<Float64>(values.size, {i => Float64.parse(values[i].matchString())})
}

private func erSvgEntityBox(svg: String, id: String): String {
    let entity = erSvgBetween(svg, "data-id=\"" + id + "\">", "</g>")
    return erSvgBetween(entity, "<rect class=\"er-entity-box\"", ">")
}

private func erSvgLabelContents(svg: String, role: String): String {
    let label = erSvgBetween(svg, "class=\"" + role + "\"", "</text>")
    return label[(label.indexOf(">").getOrThrow() + 1)..]
}

private func erSvgText(markup: String): String {
    return Regex("<[^>]+>").replaceAll(markup, "")
}

private func cardinalityName(value: ErCardinality): String {
    match (value) {
        case ErCardinality.ZeroOrOne => return "ZeroOrOne"
        case ErCardinality.ExactlyOne => return "ExactlyOne"
        case ErCardinality.ZeroOrMore => return "ZeroOrMore"
        case ErCardinality.OneOrMore => return "OneOrMore"
        case ErCardinality.MdParent => return "MdParent"
    }
}

private func directionName(value: ErDirection): String {
    match (value) {
        case ErDirection.TB => return "TB"
        case ErDirection.BT => return "BT"
        case ErDirection.LR => return "LR"
        case ErDirection.RL => return "RL"
    }
}
