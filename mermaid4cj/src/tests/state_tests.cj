package mermaid4cj.tests

import std.fs.{Path, exists, remove}
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.{MermaidHtmlOptions, MermaidRenderOptions, MermaidRenderer, StateDirection, StateNodeKind}
import mermaid4cj.parser.StateDiagramParser
import mermaid4cj.core.{MermaidLabelParser, MermaidLabelProfile, MermaidLabelSyntax}
import mermaid4cj.layout.{GraphPoint, StateLayoutPlan, StateLayoutKind, StateShapeBody, layoutStateDiagram}
import std.math.abs

private func state24TestOnOutline(plan: StateLayoutPlan, index: Int64, point: GraphPoint): Bool {
    let shape=plan.physical[index].spec;let origin=plan.origins[index]
    match(shape.parts[0].body){
        case StateShapeBody.Circle(c)=>
            let x=(point.x-origin.x-c.cx)/c.radius;let y=(point.y-origin.y-c.cy)/c.radius
            return abs(x*x+y*y-1.0)<0.00001
        case StateShapeBody.Rectangle(rect)=>
            let x=point.x-origin.x-rect.x;let y=point.y-origin.y-rect.y
            let inside=x>= -0.00001&&x<=rect.width+0.00001&&y>= -0.00001&&y<=rect.height+0.00001
            return inside&&min(min(abs(x),abs(x-rect.width)),min(abs(y),abs(y-rect.height)))<0.00001
        case _=>return false
    }
}


@Test
@Tag[Mermaid4cj]
class MermaidStateDiagramTests {
    @TestCase
    func parsesStateDiagramV2StartEndTransitionsLabelsAndDirection() {
        let parsed = MermaidRenderer().parseStateDiagram("""
stateDiagram-v2
direction LR
[*] --> Still
Still --> Moving : accelerate
Moving --> [*] : stop
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(directionName(parsed.diagram.direction), "LR")
        @Expect(parsed.diagram.nodes.size, 4)
        @Expect(parsed.diagram.transitions.size, 3)
        @Expect(parsed.diagram.transitions[1].source, "Still")
        @Expect(parsed.diagram.transitions[1].label, "accelerate")
    }

    @TestCase
    func parsesCompositeStateBoundary() {
        let parsed = MermaidRenderer().parseStateDiagram("""
stateDiagram-v2
state Running {
  [*] --> Warmup
  Warmup --> Hot
}
Running --> Done
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.nodes.size >= 4, true)
        @Expect(parsed.diagram.transitions.size, 3)
    }

    @TestCase
    func rendersDedicatedStateSvgHtmlAndFile() {
        let source = """
stateDiagram-v2
direction LR
[*] --> Still
Still --> Moving : accelerate
Moving --> [*] : stop
"""
        let result = MermaidRenderer().renderSvg(source, options: MermaidRenderOptions(idPrefix: "state1", classPrefix: "mk"))
        @Expect(result.supported, true)
        @Expect(result.svg.contains("class=\"mk-state mermaid4cj-state\""), true)
        @Expect(result.svg.contains("marker-end=\"url(#state1-state-arrow-mermaid4cj)\""), true)
        @Expect(result.svg.contains("<marker id=\"state1-state-arrow-mermaid4cj\""), true)
        @Expect(mermaidTestSvgLabelText(result.svg).contains("accelerate"), true)

        let html = MermaidRenderer().renderMarkitHtml(source, options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "state-html"))
        @Expect(html.supported, true)
        // In aligned (CSS) mode the SVG root uses fill="var(--_fg)" instead of id="state-html-css"
        @Expect(html.html.contains("fill=\"var(--_fg)\""), true)
        @Expect(html.html.contains("state-html-dark"), false)

        let path = Path("build/mermaid4cj-state-test.svg")
        let fileResult = MermaidRenderer().renderSvgFile(source, path)
        @Expect(fileResult.supported, true)
        @Expect(exists(path), true)
        remove(path)
    }

    @TestCase
    func verticalStateTransitionsStopAtNodeBoundariesAndUseLabelBackgrounds() {
        let source = """
stateDiagram-v2
[*] --> Draft
Draft --> Built : render
Built --> Preview : serve
Preview --> Published : deploy
"""
        let options = MermaidRenderOptions(idPrefix: "state-vertical")
        let result = MermaidRenderer().renderSvg(source, options: options)
        @Expect(result.supported, true)
        let svg = result.svg

        let parsed = StateDiagramParser().parse(source)
        @Expect(!parsed.hasErrors())
        let plan = layoutStateDiagram(parsed.diagram, options.withSourceContext(parsed.context))
        @Expect(plan.edges.size, 4)
        @Expect(svg.count("class=\"state-transition\""), plan.edges.size)
        for (i in 0..plan.edges.size) {
            let route = plan.geometry.routes[i]
            @Expect(route.points.size >= 2)
            @Expect(state24TestOnOutline(plan, plan.edges[i].graph.source, route.points[0]))
            @Expect(state24TestOnOutline(plan, plan.edges[i].graph.target, route.points[route.points.size - 1]))
        }
        @Expect(svg.count("<rect class=\"state-edge-label-bg\""), 3)
        let visible = mermaidTestSvgLabelText(svg)
        for (text in ["Draft", "Built", "Preview", "Published", "render", "serve", "deploy"]) { @Expect(visible.contains(text)) }
    }

    @TestCase
    func horizontalStateTransitionsKeepMeasuredLabelsOnBackgrounds() {
        let result = MermaidRenderer().renderSvg("""
stateDiagram-v2
direction LR
Draft --> Built : render
""", options: MermaidRenderOptions(idPrefix: "state-horizontal"))
        @Expect(result.supported, true)
        let svg = result.svg

        @Expect(svg.count("<rect class=\"state-edge-label-bg\""), 1)
        @Expect(mermaidTestSvgLabelText(svg).contains("render"))
    }

    @TestCase
    func parsesOrdinaryChoiceSpellingTypedChoiceAndNoteModelFacts() {
        // Original ordinary-ID and note sources retained; full note/choice drawing is Task24.
        let ordinary = StateDiagramParser().parse("stateDiagram-v2\nchoice c")
        @Expect(ordinary.hasErrors(), false)
        @Expect(ordinary.diagram.nodes.size, 2)
        @Expect(ordinary.diagram.nodes[0].id, "choice")
        @Expect(ordinary.diagram.nodes[1].id, "c")
        let choice = StateDiagramParser().parse("stateDiagram-v2\nstate c <<choice>>\n")
        @Expect(choice.hasErrors(), false)
        @Expect(match (choice.diagram.nodes[0].kind) { case StateNodeKind.Choice => true; case _ => false }, true)

        let note = StateDiagramParser().parse("stateDiagram-v2\nnote right of A: hi")
        @Expect(note.hasErrors(), false)
        @Expect(note.diagram.nodes[0].id, "A")
        @Expect(note.diagram.nodes[0].facts.getOrThrow().declarations[0].note.getOrThrow().text, "hi")
    }
}

private func directionName(value: StateDirection): String {
    match (value) {
        case StateDirection.TB => return "TB"
        case StateDirection.BT => return "BT"
        case StateDirection.LR => return "LR"
        case StateDirection.RL => return "RL"
    }
}
