package mermaid4cj.tests

import std.collection.{ArrayList, HashMap}
import std.math.abs
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.StateDiagramParser
import mermaid4cj.layout.{GraphDirection, GraphNodeBox, StateLayoutKind, StateLayoutPlan, layoutStateDiagram}
import mermaid4cj.svg.StateSvgWriter
import mermaid4cj.svg.{stateEdgeCurvePath, MermaidCurveCommand}
import mermaid4cj.layout.{GraphPoint, GraphRoute}

private func state24Plan(source: String, width!: ?Float64 = None<Float64>): StateLayoutPlan {
    let parsed = StateDiagramParser().parse(source)
    if (parsed.hasErrors()) { throw IllegalStateException(String.join(parsed.diagnostics, delimiter: "\n")) }
    return layoutStateDiagram(parsed.diagram, MermaidRenderOptions(availableWidth: width).withSourceContext(parsed.context))
}
private func state24Author(plan: StateLayoutPlan, id: String): Int64 {
    for (i in 0..plan.nodes.size) {
        if (let Some(node) <- plan.nodes[i].source.sourceNode) {
            if (node.id == id && plan.nodes[i].kind != StateLayoutKind.Note && plan.nodes[i].kind != StateLayoutKind.NoteGroup) {
                match (node.identityKind) { case StateIdentityKind.Author => return i; case _ => () }
            }
        }
    }
    throw IllegalStateException("Missing author " + id)
}
private func state24Valid(plan: StateLayoutPlan): Bool {
    if (plan.nodes.size != plan.geometry.nodes.size || plan.edges.size != plan.geometry.routes.size) { return false }
    for (diagnostic in plan.geometry.diagnostics) {
        match (diagnostic.severity) { case MermaidDiagnosticSeverity.Error => return false; case _ => () }
    }
    return true
}
private func state24RouteKey(plan: StateLayoutPlan, index: Int64): String {
    let b = StringBuilder()
    for (point in plan.geometry.routes[index].points) { b.append("${point.x.toBits()}:${point.y.toBits()};") }
    return b.toString()
}
private func state24Contains(parent: GraphNodeBox, child: GraphNodeBox): Bool {
    return child.x >= parent.x - 0.00001 && child.y >= parent.y - 0.00001 &&
        child.x + child.width <= parent.x + parent.width + 0.00001 &&
        child.y + child.height <= parent.y + parent.height + 0.00001
}
private class State24CountingMeasurer <: MermaidTextMeasurer {
    var calls: Int64 = 0
    let base = DefaultMermaidTextMeasurer()
    public func cacheIdentity(): ?String { return Some("state24-counting-font-v1") }
    public func measureText(text: String): Float64 { calls++; return base.measureText(text) }
    public func countLines(text: String): Int64 { return base.countLines(text) }
    public func measureText(text: String, style: MermaidFontStyle): MermaidTextMetrics {
        calls++; return base.measureText(text, style)
    }
    public func measureText(text: String, style: MermaidFontStyle, cssWeight: Float64,
        shaping: MermaidTextShaping): MermaidTextMetrics {
        calls++; return base.measureText(text, style, cssWeight, shaping)
    }
}
@Test
@Tag[MermaidStateLayout]
class MermaidStateLayoutTests {
    @TestCase
    func longExitLabelsLeaveTheCompositeApproachFreeForTheNextTransition() {
        let source = "stateDiagram-v2\n[*] --> State1\n" +
            "State1 --> State2 : Succeeded\nState1 --> [*] : Aborted\n" +
            "State2 --> State3 : Succeeded\nState2 --> [*] : Aborted\n" +
            "state State3 {\nstate \"Accumulate Enough Data\nLong State Name\" as long1\n" +
            "long1 : Just a test\n[*] --> long1\nlong1 --> long1 : New Data\n" +
            "long1 --> ProcessData : Enough Data\n}\nState3 --> State3 : Failed\n" +
            "State3 --> [*] : Succeeded / Save Result\nState3 --> [*] : Aborted\n"
        let plan = state24Plan(source)
        @Expect(state24Valid(plan))
        let second = plan.geometry.nodes[state24Author(plan, "State2")]
        let composite = plan.geometry.nodes[state24Author(plan, "State3")]
        // The first exit spans three ranks. Its label belongs beside State2,
        // leaving the following half-rank clear for the second exit's curve.
        let firstExitLabel = plan.geometry.routes[2].labelCenter.getOrThrow()
        @Expect(abs(firstExitLabel.y - second.y - second.height / 2.0) < 0.000001)
        let secondExit = plan.geometry.routes[4]
        @Expect(secondExit.points.size >= 2)
        @Expect(abs(secondExit.points[1].y - composite.y) < 0.000001)
        @Expect(secondExit.points[1].y > secondExit.points[0].y)
    }

    @TestCase
    func linearAndSteppedRoutesUseTheSameClippedArrowReference() {
        let route = GraphRoute([GraphPoint(0.0, 0.0), GraphPoint(30.0, 40.0)])
        let linear = stateEdgeCurvePath(route, false, curve: "linear")
        @Expect(linear.commands.size, 2)
        match (linear.commands[1]) {
            case MermaidCurveCommand.Line(end) =>
                @Expect(abs(end.x - 25.8) < 0.000001)
                @Expect(abs(end.y - 34.4) < 0.000001)
            case _ => @Expect(false)
        }
        let stepped = stateEdgeCurvePath(route, false, curve: "step")
        var turns: Int64 = 0
        for (command in stepped.commands) {
            match (command) {
                case MermaidCurveCommand.Quadratic(_, _) => turns++
                case _ => ()
            }
        }
        @Expect(turns, 2)
        @Expect(route.points[1].x, 30.0)
        @Expect(route.points[1].y, 40.0)
    }
    @TestCase
    func floatingNotesParseWithoutAddingDrawingNodesInBothStateDialects() {
        for (header in ["stateDiagram", "stateDiagram-v2"]) {
            for (declaration in ["state Foo", "Foo: Description"]) {
                let source = header + "\n" + declaration + "\nnote \"Floating text\" as N1\n"
                let parsed = StateDiagramParser().parse(source)
                let svg = StateSvgWriter().write(parsed.diagram, MermaidRenderOptions().withSourceContext(parsed.context))
                @Expect(!parsed.hasErrors())
                @Expect(parsed.diagram.floatingNotes[0].text, "Floating text")
                @Expect(parsed.diagram.nodes.size, 1)
                @Expect(svg.contains("data-id=\"Foo\""), declaration != "state Foo")
                @Expect(!svg.contains("data-id=\"N1\""))
                @Expect(!svg.contains("class=\"state-transition\""))
            }
        }
    }

    @TestCase
    func transitionStatesLeadIsolatedStatesInTheSameRank() {
        let plan = state24Plan("stateDiagram-v2\n% not a comment\nMoving --> Still %inline\n")
        let moving = plan.geometry.nodes[state24Author(plan, "Moving")]
        let isolated = plan.geometry.nodes[state24Author(plan, "%")]
        @Expect(moving.x < isolated.x)
    }

    @TestCase
    func wideOutgoingBranchesReserveSeparateTurnsBeforeTheirLabels() {
        let plan = state24Plan("stateDiagram-v2\n[*] --> State1\n" +
            "State1 --> State2 : Transition 1\nState1 --> State3 : Transition 2\n" +
            "State1 --> State4 : Transition 3\nState1 --> [*]\n")
        let outer = plan.geometry.routes[1]
        let inner = plan.geometry.routes[2]
        @Expect(outer.labelCenter.getOrThrow().y - outer.points[0].y > 68.0)
        @Expect(abs(inner.points[1].y - outer.points[1].y - 12.0) < 0.000001)
    }

    @TestCase
    func fourDirectionsChangeActualRankCoordinates() {
        for (direction in ["TB", "BT", "LR", "RL"]) {
            let p = state24Plan("stateDiagram-v2\ndirection " + direction + "\nA --> B\nB --> C\n")
            @Expect(state24Valid(p))
            let a = p.geometry.nodes[state24Author(p, "A")]
            let c = p.geometry.nodes[state24Author(p, "C")]
            @Expect(if (direction == "TB") { a.y < c.y }
                else if (direction == "BT") { a.y > c.y }
                else if (direction == "LR") { a.x < c.x } else { a.x > c.x })
            for (route in p.geometry.routes) { @Expect(route.points.size >= 2) }
        }
    }
    @TestCase
    func compositeHeaderAndConcurrentRegionsEncloseTheirRealChildren() {
        let p = state24Plan("stateDiagram-v2\nstate Active {\n[*] --> A\nA --> B\n--\n[*] --> C\nC --> D\n}\n")
        @Expect(state24Valid(p))
        var regions: Int64 = 0
        for (i in 0..p.nodes.size) {
            if (p.nodes[i].kind == StateLayoutKind.Region) { regions++ }
            if (let Some(parent) <- p.nodes[i].parent) {
                @Expect(state24Contains(p.geometry.nodes[parent], p.geometry.nodes[i]))
                @Expect(p.geometry.nodes[i].y >= p.geometry.nodes[parent].y + p.nodes[parent].titleHeight)
            }
        }
        @Expect(regions >= 2)
        @Expect(p.nodes[state24Author(p, "Active")].titleHeight > 0.0)
    }
    @TestCase
    func nestedLocalDirectionDoesNotRotateTheOuterHeader() {
        let p = state24Plan("stateDiagram-v2\ndirection TB\nstate Active {\ndirection RL\nA --> B\n}\n[*] --> Active\nActive --> Done\n")
        @Expect(state24Valid(p))
        let a = p.geometry.nodes[state24Author(p, "A")]
        let b = p.geometry.nodes[state24Author(p, "B")]
        @Expect(a.x > b.x)
        let parent = p.geometry.nodes[state24Author(p, "Active")]
        @Expect(state24Contains(parent, a)); @Expect(state24Contains(parent, b))
    }
    @TestCase
    func startEndChoiceAndBarsUseTheirActualOutlines() {
        let p = state24Plan("stateDiagram-v2\nstate c <<choice>>\nstate f <<fork>>\nstate j <<join>>\n[*] --> c\nc --> f\nf --> A\nf --> B\nA --> j\nB --> j\nj --> [*]\n")
        @Expect(state24Valid(p))
        var starts: Int64 = 0; var ends: Int64 = 0
        for (node in p.nodes) {
            if (node.kind == StateLayoutKind.Start) { starts++ }
            if (node.kind == StateLayoutKind.End) { ends++ }
        }
        @Expect(starts, 1); @Expect(ends, 1)
        let choice = p.geometry.nodes[state24Author(p, "c")]
        // reference logical allocation is the30px primitive. Its standard
        //1px stroke is reserved only in actual paint bounds.
        @Expect(choice.width, 30.0); @Expect(choice.height, 30.0)
        for (id in ["f", "j"]) {
            let bar = p.geometry.nodes[state24Author(p, id)]
            @Expect(bar.width >= 72.0); @Expect(bar.height, 8.0)
        }
        let end = p.geometry.routes[0].points[p.geometry.routes[0].points.size - 1]
        let ci=state24Author(p,"c");let primitive=p.physical[ci].spec;let origin=p.origins[ci]
        let normalized = abs((end.x-origin.x-primitive.width/2.0)/(primitive.width/2.0))+
            abs((end.y-origin.y-primitive.height/2.0)/(primitive.height/2.0))
        @Expect(abs(normalized - 1.0) < 0.00001)
    }
    @TestCase
    func selfParallelAndAncestorEdgesHaveDistinctNonzeroRoutes() {
        let p = state24Plan("stateDiagram-v2\nstate Active {\nA --> B\n}\nA --> A: repeat\nA --> B: first\nA --> B: second\nActive --> A: enter\nB --> Active: exit\n")
        @Expect(state24Valid(p))
        for (route in p.geometry.routes) {
            @Expect(route.points.size >= 2)
            var length = 0.0
            for (i in 1..route.points.size) {
                length += abs(route.points[i].x - route.points[i - 1].x) + abs(route.points[i].y - route.points[i - 1].y)
            }
            @Expect(length > 0.01)
        }
        @Expect(state24RouteKey(p, 2) != state24RouteKey(p, 3))
        @Expect(p.geometry.routes[0].labelCenter.isNone())
        for (i in 1..p.geometry.routes.size) { @Expect(p.geometry.routes[i].labelCenter.isSome()) }
    }
    @TestCase
    func realLabelsGrowBoxesAndNarrowWidthReflowsWithoutLosingRuns() {
        let source = "stateDiagram-v2\ndirection LR\nA: A substantially longer title with several words 中文 😀\nA --> B: a longer transition label with spaces\n"
        let natural = state24Plan(source)
        let narrow = state24Plan(source, width: Some(240.0))
        @Expect(state24Valid(natural)); @Expect(state24Valid(narrow))
        for (p in [natural, narrow]) {
            let i = state24Author(p, "A")
            @Expect(p.geometry.nodes[i].width >= p.nodes[i].label.width + 32.0)
            @Expect(p.geometry.nodes[i].height >= p.nodes[i].label.height + 20.0)
            @Expect(p.nodes[i].label.prepared.geometry.parsed.plainText().contains("中文 😀"))
        }
        @Expect(natural.identity != narrow.identity)
    }
    @TestCase
    func narrowHostPreservesVerticalConcurrentRegions() {
        let source = "stateDiagram-v2\n[*] --> Active\nstate Active {\n[*] --> Left\nLeft --> Done\n--\n[*] --> Right\nRight --> Finished\n}\n"
        let natural = state24Plan(source)
        let narrow = state24Plan(source, width: Some(80.0))
        @Expect(state24Valid(natural)); @Expect(state24Valid(narrow))
        @Expect(natural.geometry.bounds.width > 80.0)
        @Expect(natural.geometry.bounds.width, narrow.geometry.bounds.width)
        @Expect(natural.geometry.bounds.height, narrow.geometry.bounds.height)
        for (i in 0..natural.edges.size) {
            @Expect(state24RouteKey(natural, i), state24RouteKey(narrow, i))
        }
    }
    @TestCase
    func onlyAttachedNotesEnterDrawingLayout() {
        let p = state24Plan("stateDiagram-v2\nnote right of [*]: Start note\nnote \"Floating **text**\" as N\n")
        @Expect(state24Valid(p))
        var notes: Int64 = 0; var starts: Int64 = 0
        for (i in 0..p.nodes.size) {
            if (p.nodes[i].kind == StateLayoutKind.Note) {
                notes++; @Expect(p.geometry.nodes[i].width >= p.nodes[i].label.width + 24.0)
                @Expect(p.geometry.nodes[i].height >= p.nodes[i].label.height + 16.0)
            }
            if (p.nodes[i].kind == StateLayoutKind.Start) { starts++ }
        }
        @Expect(notes, 1); @Expect(starts, 1); @Expect(p.edges.size, 1)
    }
    @TestCase
    func liveCanonicalDescriptionChangesInvalidateMeasuredGeometry() {
        let parsed = StateDiagramParser().parse("stateDiagram-v2\nA: Title\nA: First detail\nA --> B\n")
        @Expect(!parsed.hasErrors())
        let options = MermaidRenderOptions().withSourceContext(parsed.context)
        let before = layoutStateDiagram(parsed.diagram, options)
        let i = state24Author(before, "A")
        let facts = before.nodes[i].source.sourceNode.getOrThrow().facts.getOrThrow()
        for (declaration in facts.declarations) {
            if (declaration.description.isSome()) {
                declaration.description = Some(StateDescriptionValue.Text("A much longer changed detail that wraps across lines 中文"))
                break
            }
        }
        let after = layoutStateDiagram(parsed.diagram, options)
        @Expect(state24Valid(after)); @Expect(before.identity != after.identity)
        @Expect(after.nodes[state24Author(after, "A")].label.sourceSpan.isNone())
    }
    @TestCase
    func unsafeAuthorIdsAndLateAuthorCollisionKeepAllDrawnEndpoints() {
        let parsed = StateDiagramParser().parse("stateDiagram-v2\n[*] --> A\nA --> [*]\n")
        @Expect(!parsed.hasErrors())
        parsed.diagram.nodes.add(StateNode("root_start", label: "Late author"))
        parsed.diagram.nodes.add(StateNode("unsafe\"<&😀", label: "Visible Unicode"))
        parsed.diagram.transitions.add(StateTransition("root_start", "unsafe\"<&😀"))
        let options = MermaidRenderOptions(idPrefix: "state24-safe").withSourceContext(parsed.context)
        let p = layoutStateDiagram(parsed.diagram, options)
        @Expect(state24Valid(p)); @Expect(p.edges.size, 3)
        let svg = StateSvgWriter().write(parsed.diagram, options)
        @Expect(svg.contains("data-id=\"unsafe&quot;&lt;&amp;😀\""))
        @Expect(!svg.contains(" id=\"unsafe"))
        @Expect(p.nodes[state24Author(p, "root_start")].label.prepared.geometry.parsed.plainText(), "Late author")
    }
    @TestCase
    func descriptionCompartmentsAndNoteFoldAreActuallyWritten() {
        let parsed = StateDiagramParser().parse("stateDiagram-v2\nA: Title\nA: **Bold detail**\nA: Second detail\nA --> B\nnote right of A: Note body\n")
        @Expect(!parsed.hasErrors())
        let result = StateSvgWriter().writeResult(parsed.diagram,
            MermaidRenderOptions(idPrefix: "state24-shapes").withSourceContext(parsed.context))
        @Expect(result.supported)
        @Expect(result.svg.contains("state-compartment-divider"))
        @Expect(result.svg.contains("state-description"))
        @Expect(result.svg.contains("font-weight=\"var(--_w)\""))
        @Expect(result.svg.contains("statediagram-note")); @Expect(result.svg.contains("stroke-dasharray=\"3 4\""))
    }
    @TestCase
    func paintOnlyRenderUsesFreshPaintAndZeroAdditionalFontMetrics() {
        let source = "stateDiagram-v2\nA: Reusable label\nA --> B: Edge label\n"
        let counter = State24CountingMeasurer()
        let writer = StateSvgWriter()
        let parsed = StateDiagramParser().parse(source)
        @Expect(!parsed.hasErrors())
        let redOptions = MermaidRenderOptions(textMeasurer: counter, idPrefix: "state24-paint",
            tokens: ThemeTokens(surface: "#ff0000")).withSourceContext(parsed.context)
        let red = writer.writeResult(parsed.diagram, redOptions)
        @Expect(red.supported); @Expect(counter.calls > 0)
        counter.calls = 0
        let blueOptions = MermaidRenderOptions(textMeasurer: counter, idPrefix: "state24-paint",
            tokens: ThemeTokens(surface: "#0000ff")).withSourceContext(parsed.context)
        let blue = writer.writeResult(parsed.diagram, blueOptions)
        @Expect(blue.supported); @Expect(counter.calls, 0)
        @Expect(red.svg != blue.svg)
        @Expect(red.svg.replace("#ff0000", "#0000ff"), blue.svg)
    }
    @TestCase
    func fontRevisionAndCurrentManualValuesInvalidateOnlyMeasuredWork() {
        let parsed = StateDiagramParser().parse("stateDiagram-v2\nA --> B\n")
        @Expect(!parsed.hasErrors())
        let counter = State24CountingMeasurer()
        let writer = StateSvgWriter()
        let first = MermaidRenderOptions(textMeasurer: counter, fontRevision: "one").withSourceContext(parsed.context)
        @Expect(writer.writeResult(parsed.diagram, first).supported)
        counter.calls = 0
        let next = MermaidRenderOptions(textMeasurer: counter, fontRevision: "two").withSourceContext(parsed.context)
        @Expect(writer.writeResult(parsed.diagram, next).supported); @Expect(counter.calls > 0)
        counter.calls = 0
        parsed.diagram.nodes.add(StateNode("C", label: "A newly added manual node with a longer label"))
        parsed.diagram.transitions.add(StateTransition("B", "C"))
        @Expect(writer.writeResult(parsed.diagram, next).supported); @Expect(counter.calls > 0)
    }

    @TestCase
    func ownedNotesUseCrossFlowAxisAndShareTheirOwnerScope() {
        let original="    stateDiagram-v2\n        State1: The state with a note\n        note right of State1\n            Important information! You can write\n            notes.\n        end note\n        State1 --> State2\n        note left of State2 : This is the note to the left.\n"
        let nested="stateDiagram-v2\nstate Container {\n"+original[original.indexOf("\n").getOrThrow()+1..]+"}\n"
        let sources=[original,original.replace("stateDiagram-v2\n","stateDiagram-v2\ndirection BT\n"),
            original.replace("stateDiagram-v2\n","stateDiagram-v2\ndirection LR\n"),
            original.replace("stateDiagram-v2\n","stateDiagram-v2\ndirection RL\n"),nested]
        for(source in sources){
            let parsed=StateDiagramParser().parse(source)
            @Expect(!parsed.hasErrors())
            let plan=layoutStateDiagram(parsed.diagram,MermaidRenderOptions().withSourceContext(parsed.context))
            @Expect(state24Valid(plan))
            var count:Int64=0
            for(i in 0..plan.nodes.size){
                let note=plan.nodes[i]
                if(note.kind!=StateLayoutKind.Note||note.source.sourceNote.isNone()){continue}
                count++
                let ownerId=note.source.sourceNode.getOrThrow().id
                let owner=state24Author(plan,ownerId)
                @Expect(plan.nodes[owner].parent, note.parent)
                @Expect(note.parent.isSome())
                if(let Some(group)<-note.parent){
                    @Expect(plan.nodes[group].kind,StateLayoutKind.NoteGroup)
                    @Expect(plan.nodes[group].parent,plan.nodes[owner].source.parentId.flatMap({id=>
                        var found:?Int64=None<Int64>
                        for(j in 0..plan.nodes.size){if(plan.nodes[j].source.id==id){found=j;break}}
                        found
                    }))
                }
                let a=plan.geometry.nodes[owner];let b=plan.geometry.nodes[i]
                if(match(plan.geometry.effectiveDirection){case GraphDirection.LR|GraphDirection.RL=>true;case _=>false}){
                    @Expect(abs(a.x+a.width/2.0-b.x-b.width/2.0)<0.00001)
                    if(note.source.position==Some("left of")){@Expect(b.y+b.height<a.y)}else{@Expect(b.y>a.y+a.height)}
                }else{
                    @Expect(abs(a.y+a.height/2.0-b.y-b.height/2.0)<0.00001)
                    if(note.source.position==Some("left of")){@Expect(b.x+b.width<a.x)}else{@Expect(b.x>a.x+a.width)}
                }
            }
            @Expect(count,2)
            let output=StateSvgWriter().writeResult(parsed.diagram,
                MermaidRenderOptions().withSourceContext(parsed.context))
            @Expect(output.supported)
            @Expect(output.svg.count("data-id=\"State1\""),1)
            @Expect(output.svg.count("data-id=\"State2\""),1)
        }
    }

    @TestCase
    func forkAndJoinGiveBranchesDistinctPhysicalPortsInEveryDirection() {
        let original="stateDiagram-v2\n state forkState <<fork>>\n state joinState <<join>>\n [*] --> forkState\n forkState --> A\n forkState --> B\n A --> joinState\n B --> joinState\n joinState --> [*]\n"
        for(direction in ["TB","BT","LR","RL"]){
            let source=original.replace("stateDiagram-v2\n","stateDiagram-v2\ndirection "+direction+"\n")
            let plan=state24Plan(source)
            @Expect(state24Valid(plan))
            let fork=state24Author(plan,"forkState");let join=state24Author(plan,"joinState")
            let starts=ArrayList<GraphNodeBox>();let ends=ArrayList<GraphNodeBox>()
            for(i in 0..plan.edges.size){
                let edge=plan.edges[i].graph;let route=plan.geometry.routes[i]
                if(edge.source==fork){let p=route.points[0];starts.add(GraphNodeBox(p.x,p.y,0.0,0.0))}
                if(edge.target==join){let p=route.points[route.points.size-1];ends.add(GraphNodeBox(p.x,p.y,0.0,0.0))}
            }
            @Expect(starts.size,2);@Expect(ends.size,2)
            if(starts.size==2&&ends.size==2){
                @Expect(abs(starts[0].x-starts[1].x)+abs(starts[0].y-starts[1].y)>1.0)
                @Expect(abs(ends[0].x-ends[1].x)+abs(ends[0].y-ends[1].y)>1.0)
                let f=plan.geometry.nodes[fork];let j=plan.geometry.nodes[join]
                if(direction=="TB"||direction=="BT"){
                    for(p in starts){@Expect(p.x>=f.x+5.0&&p.x<=f.x+f.width-5.0)}
                    for(p in ends){@Expect(p.x>=j.x+5.0&&p.x<=j.x+j.width-5.0)}
                }else{
                    for(p in starts){@Expect(p.y>=f.y+5.0&&p.y<=f.y+f.height-5.0)}
                    for(p in ends){@Expect(p.y>=j.y+5.0&&p.y<=j.y+j.height-5.0)}
                }
            }
        }
    }

    @TestCase
    func explicitMinimumWidthIsPlainRectLabelAreaAndKeepsDescribedPath() {
        let host=MermaidConfig();host.state.minNodeWidth=145.5
        let parsed=StateDiagramParser().parse("stateDiagram-v2\nA: Title\nA: Row\nA --> Ready\n",options:MermaidParseOptions(config:host))
        @Expect(!parsed.hasErrors())
        let plan=layoutStateDiagram(parsed.diagram,MermaidRenderOptions().withSourceContext(parsed.context))
        @Expect(state24Valid(plan))
        let ready=state24Author(plan,"Ready");let described=state24Author(plan,"A")
        @Expect(plan.nodes[ready].naturalWidth,177.5)
        @Expect(plan.geometry.nodes[ready].width,177.5)
        @Expect(plan.nodes[described].kind,StateLayoutKind.Described)
        @Expect(plan.nodes[described].naturalWidth<177.5)
    }

    @TestCase
    func fixedFeedbackChainKeepsLongEdgeBesideItsStates() {
        let p=state24Plan("stateDiagram\n    [*] --> Still\n    Still --> [*]\n    Still --> Moving\n    Moving --> Still\n    Moving --> Crash\n    Crash --> [*]\n")
        @Expect(state24Valid(p))
        let still=p.geometry.nodes[state24Author(p,"Still")]
        let moving=p.geometry.nodes[state24Author(p,"Moving")]
        let crash=p.geometry.nodes[state24Author(p,"Crash")]
        // Pinned DOC-state-002 default Arial16 geometry, not implementation
        // constants: the long edge is to the left, with Moving/Crash aligned.
        @Expect(abs(still.x+still.width/2.0-48.84)<0.04)
        @Expect(abs(moving.x+moving.width/2.0-77.79)<0.04)
        @Expect(abs(crash.x+crash.width/2.0-moving.x-moving.width/2.0)<0.04)
        @Expect(abs(moving.y-154.0)<0.04)
        @Expect(abs(crash.y-242.0)<0.04)
        @Expect(p.geometry.routes[1].points.size>=2)
    }

    @TestCase
    func unequalCompoundsKeepTheirParentAtTheChildMidpointAndNotePaintCascades() {
        let p=state24Plan("stateDiagram-v2\n[*] --> First\nstate First {\n[*] --> second\nsecond --> [*]\n}\n[*] --> NamedComposite\nNamedComposite: Another Composite\nstate NamedComposite {\n[*] --> namedSimple\nnamedSimple --> [*]\nnamedSimple: Another simple\n}\n")
        @Expect(state24Valid(p))
        let first=p.geometry.nodes[state24Author(p,"First")]
        let second=p.geometry.nodes[state24Author(p,"NamedComposite")]
        var start:Int64 = -1
        for(i in 0..p.nodes.size){
            if(p.nodes[i].parent.isNone() && p.nodes[i].kind==StateLayoutKind.Start){start=i}
        }
        @Expect(start>=0)
        if(start>=0){
            let b=p.geometry.nodes[start]
            @Expect(abs(b.x+b.width/2.0-(first.x+first.width/2.0+second.x+second.width/2.0)/2.0)<0.04)
        }
        for(author in [false,true]){
            let host=MermaidConfig();host.fontFamily="Arial"
            if(author){host.themeCSS=".state-label {fill:#ff0000}"}
            let parsed=StateDiagramParser().parse("stateDiagram-v2\nA --> B\nnote right of A: Important note\n",
                options:MermaidParseOptions(config:host))
            @Expect(!parsed.hasErrors())
            let options=MermaidRenderOptions().withSourceContext(parsed.context)
            let notes=layoutStateDiagram(parsed.diagram,options)
            var found=false
            for(node in notes.nodes){
                if(node.kind==StateLayoutKind.Note){
                    found=true
                    @Expect(MermaidLabelLayout.placeStyled(node.label.prepared,node.label.element,inherited:node.label.style)
                        .styledPlan.getOrThrow().rootStyle.readProperty("fill").getOrDefault({=>""}),
                        if(author){"#ff0000"}else{notes.paints.muted})
                }
            }
            @Expect(found)
        }
    }

    @TestCase
    func elkHopsSplitCurvesAtTheSamePhysicalCrossings() {
        let diagram = "stateDiagram-v2\ndirection LR\nA --> D\nA --> E\nA --> F\nB --> D\nB --> E\nB --> F\nC --> D\nC --> E\nC --> F\n"
        let source = "---\nconfig: {layout: elk, elk: {lineHops: "
        let disabled = state24Plan(source + "false}}\n---\n" + diagram)
        @Expect(state24Valid(disabled))
        @Expect(disabled.geometry.routes.size, 9)
        var longest = 0.0
        for (route in disabled.geometry.routes) {
            @Expect(route.points.size, 2)
            @Expect(route.hops.isEmpty())
            longest = max(longest, abs(route.points[1].y - route.points[0].y))
        }
        let longestRoute = disabled.geometry.routes[2].points
        @Expect(abs(longestRoute[1].x - longestRoute[0].x - longest / 2.0) < 0.001)

        let paths = Array<Array<String>>(3, {i =>
            let mode = ["false", "arc", "gap"][i]
            let parsed = StateDiagramParser().parse(source + mode + "}}\n---\n" + diagram)
            let svg = StateSvgWriter().write(parsed.diagram, MermaidRenderOptions().withSourceContext(parsed.context))
            let edges = svg.split("class=\"state-transition\"")
            Array<String>(edges.size - 1, {j => edges[j + 1].split(" d=\"")[1].split("\"")[0]})
        })
        @Expect(paths[0].size, 9)
        @Expect(paths[1].size, paths[0].size)
        @Expect(paths[2].size, paths[0].size)
        var curves = 0
        var arcs = 0
        var gaps = 0
        for (i in 0..paths[0].size) {
            let base = paths[0][i]
            let arc = paths[1][i]
            let gap = paths[2][i]
            curves += base.count("C")
            arcs += arc.count("A")
            gaps += gap.count("M") - 1
            @Expect(base.count("M"), 1)
            @Expect(base.count("A"), 0)
            @Expect(arc.count("A"), gap.count("M") - 1)
            let end = base.split("L")
            @Expect(arc.endsWith("L" + end[end.size - 1]))
            @Expect(gap.endsWith("L" + end[end.size - 1]))
        }
        @Expect(curves, 6)
        // Three of these transitions share the central crossing.
        @Expect(arcs, 7)
        @Expect(gaps, 7)
    }

    @TestCase
    func ancestorPortsReserveRanksAtTheHeaderAndExitWithoutGhosts() {
        let p=state24Plan("stateDiagram-v2\nstate Active {\nA --> B\n}\nA --> A: repeat\nA --> B: first\nA --> B: second\nActive --> A: enter\nB --> Active: exit\n")
        @Expect(state24Valid(p))
        let owner=state24Author(p,"Active")
        let a=state24Author(p,"A");let b=state24Author(p,"B")
        let box=p.geometry.nodes[owner]
        @Expect(p.geometry.nodes.size,p.nodes.size)
        @Expect(p.geometry.ranks.size,p.nodes.size)
        @Expect(p.geometry.routes.size,p.edges.size)
        @Expect(p.geometry.statistics.nodeCount,p.nodes.size+2)
        @Expect(p.geometry.statistics.edgeCount,p.edges.size-1)
        @Expect(abs(box.height-363.0)<0.04)
        @Expect(abs(p.geometry.nodes[a].y-129.0)<0.04)
        @Expect(abs(p.geometry.nodes[b].y-242.0)<0.04)
        // Bare A->B passes the corner of the measured first-label rectangle:
        // its segment AABB overlaps, but the actual diagonal does not. Keep
        // the four original layered guide points, not visibility-router stubs.
        let bare=p.geometry.routes[0].points
        @Expect(bare.size,4)
        if(bare.size==4){
            @Expect(abs(bare[0].x-113.6962890625)<0.04)
            @Expect(abs(bare[1].x-104.42041015625)<0.04)
            @Expect(abs(bare[1].y-197.75)<0.04)
            @Expect(abs(bare[2].y-210.25)<0.04)
            @Expect(abs(bare[3].y-242.0)<0.04)
        }
        var enter=false;var exit=false
        for(i in 0..p.edges.size){
            let edge=p.edges[i].graph;let route=p.geometry.routes[i]
            if(edge.source==owner && edge.target==a){
                enter=true
                @Expect(route.points.size>=2)
                @Expect(abs(route.points[0].y-box.y-p.nodes[owner].titleHeight)<0.04)
            }
            if(edge.source==b && edge.target==owner){
                exit=true
                @Expect(route.points.size>=2)
                @Expect(abs(route.points[route.points.size-1].y-box.y-box.height)<0.04)
            }
            for(hop in route.hops){@Expect(hop.segment>=0 && hop.segment+1<route.points.size)}
        }
        @Expect(enter && exit)
    }

}
