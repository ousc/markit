package mermaid4cj.tests

import std.collection.{ArrayList, HashMap}
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.{FlowchartParser, MermaidSourcePreprocessor}

private func flowContractArrow(value: FlowEdge): String {
    return match (value.arrowType) {
        case FlowArrowType.Open => "open"
        case FlowArrowType.Point => "point"
        case FlowArrowType.Circle => "circle"
        case FlowArrowType.Cross => "cross"
        case FlowArrowType.DoublePoint => "double-point"
        case FlowArrowType.DoubleCircle => "double-circle"
        case FlowArrowType.DoubleCross => "double-cross"
        case FlowArrowType.Mixed => "mixed"
        case FlowArrowType.Invalid => "invalid"
    }
}
private func flowContractDiagram(node: FlowNode): FlowchartDiagram {
    let nodes = ArrayList<FlowNode>(); nodes.add(node)
    return FlowchartDiagram("flowchart LR\nA", FlowDirection.LR, nodes, ArrayList<FlowEdge>())
}

@Test
@Tag[FlowSemanticContract]
class FlowSemanticContractTests {
    @TestCase
    func derivesArrowsFromExistingCanonicalMarkerPair() {
        @Expect(flowContractArrow(FlowEdge("A", "B")), "point")
        @Expect(flowContractArrow(FlowEdge("A", "B", directed: false)), "open")
        @Expect(flowContractArrow(FlowEdge("A", "B", markerEnd: FlowEdgeMarker.Circle)), "circle")
        @Expect(flowContractArrow(FlowEdge("A", "B", markerEnd: FlowEdgeMarker.Cross)), "cross")
        @Expect(flowContractArrow(FlowEdge("A", "B", markerStart: FlowEdgeMarker.Point)), "double-point")
        @Expect(flowContractArrow(FlowEdge("A", "B", markerStart: FlowEdgeMarker.Circle, markerEnd: FlowEdgeMarker.Circle)), "double-circle")
        @Expect(flowContractArrow(FlowEdge("A", "B", markerStart: FlowEdgeMarker.Cross, markerEnd: FlowEdgeMarker.Cross)), "double-cross")
        @Expect(flowContractArrow(FlowEdge("A", "B", markerStart: FlowEdgeMarker.Circle)), "mixed")
        let legacy = FlowEdge("A", "B", markerStart: FlowEdgeMarker.Cross, directed: false)
        @Expect(flowContractArrow(legacy), "mixed")
        @Expect(match (legacy.markerStart) { case FlowEdgeMarker.Cross => true; case _ => false }, true)
        @Expect(match (legacy.markerEnd) { case FlowEdgeMarker.None => true; case _ => false }, true)
        @Expect(flowContractArrow(FlowEdge("A", "B", facts: FlowEdgeFacts(invalidLink: true))), "invalid")
    }
    @TestCase
    func currentMutableClassMapIsTheOnlyAssignedClassAuthority() {
        let node = FlowNode("A", TextRange(13, 14), className: Some("inline inline"))
        let diagram = flowContractDiagram(node)
        diagram.nodeClasses["A"] = "a\tb a\n中\r\u{000C}x\u{00A0}y"
        let first = diagram.classesFor(node)
        @Expect(first.size, 7); @Expect(first[0], "inline"); @Expect(first[1], "inline")
        @Expect(first[2], "a"); @Expect(first[3], "b"); @Expect(first[4], "a")
        @Expect(first[5], "中"); @Expect(first[6], "x\u{00A0}y")
        diagram.nodeClasses["A"] = "replacement"
        @Expect(diagram.classesFor(node).size, 3); @Expect(diagram.classesFor(node)[2], "replacement")
        diagram.nodeClasses.remove("A")
        @Expect(diagram.classesFor(node).size, 2)
        diagram.nodeClasses["A"] = "a,b"
        @Expect(diagram.classesFor(node)[2], "a,b")
    }
    @TestCase
    func mutableStyleMapReplacementAndRemovalTakeImmediateEffect() {
        let diagram = flowContractDiagram(FlowNode("A", TextRange(13, 14)))
        diagram.classStyles["a"] = FlowNodeStyle(declarations: ["font-size:20px", "fill:red"], textDeclarations: ["color:blue"])
        @Expect(diagram.classDeclarations("a").size, 3)
        @Expect(diagram.classDeclarations("a")[0], "font-size:20px")
        @Expect(diagram.classDeclarations("a")[2], "color:blue")
        diagram.classStyles["a"] = FlowNodeStyle(fill: Some("green"))
        @Expect(diagram.classDeclarations("a").size, 1)
        @Expect(diagram.classDeclarations("a")[0], "fill:green")
        diagram.nodeStyles["A"] = FlowNodeStyle(stroke: Some("black"), declarations: ["stroke-width:4px"])
        @Expect(diagram.nodeDeclarations("A").size, 2)
        @Expect(diagram.nodeDeclarations("A")[1], "stroke:black")
        diagram.classStyles.remove("a"); diagram.nodeStyles.remove("A")
        @Expect(diagram.classDeclarations("a").isEmpty(), true)
        @Expect(diagram.nodeDeclarations("A").isEmpty(), true)
    }
    @TestCase
    func withSourceKeepsCanonicalMutableContainersAndProvenance() {
        let node = FlowNode("A", TextRange(13, 14))
        let nodes = ArrayList<FlowNode>(); nodes.add(node)
        let classes = HashMap<String, FlowNodeStyle>()
        let diagram = FlowchartDiagram("old", FlowDirection.BR, nodes, ArrayList<FlowEdge>(), classStyles: classes,
            classDefinitions: [FlowClassDefinition("a", MermaidSourceSpan(1, 5), 0)])
        let rebound = diagram.withSource("new")
        @Expect(rebound.source, "new"); @Expect(diagram.source, "old")
        classes["a"] = FlowNodeStyle(fill: Some("orange"))
        @Expect(rebound.classDeclarations("a")[0], "fill:orange")
        rebound.nodes.add(FlowNode("B", TextRange(0, 1)))
        @Expect(diagram.nodes.size, 2)
        @Expect(rebound.classDefinitions[0].id, "a")
        @Expect(match (rebound.direction) { case FlowDirection.BR => true; case _ => false }, true)
    }
    @TestCase
    func typedWarningDoesNotBecomeLegacySyntaxErrorWhenRebound() {
        let source = "flowchart LR\nA-->B"
        let old = mermaidBodyContext(source).withMetadata(MermaidMetadata(accTitle: Some("body accessible")))
        let warning = MermaidDiagnostic("flow.provider", "static provider metadata retained", MermaidSourceSpan(13, 14), MermaidDiagnosticSeverity.Warning)
        let edges = ArrayList<FlowEdge>(); edges.add(FlowEdge("A", "B"))
        let parsed = FlowParseResult(FlowchartDiagram(source, FlowDirection.LR, ArrayList<FlowNode>(), edges),
            context: Some(old), bodyDiagnostics: [warning, warning])
        @Expect(parsed.hasErrors(), false); @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.structuredDiagnostics.size, 1)
        let host = MermaidConfig(); host.fontFamily = Some("Arial")
        let fresh = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: host, nowMillis: Some(9), timeZone: Some("UTC")))
        let rebound = parsed.rebind(fresh)
        @Expect(rebound.context.nowMillis, 9); @Expect(rebound.context.isExplicit("fontFamily"), true)
        @Expect(rebound.context.metadata.accTitle, Some("body accessible"))
        @Expect(rebound.structuredDiagnostics.size, 1); @Expect(rebound.hasErrors(), false)
        @Expect(rebound.structuredDiagnostics[0].code, "flow.provider")
    }
    @TestCase
    func severityAndLegacyErrorsAreNotDeduplicatedAgainstWarnings() {
        let source = "flowchart LR\nA"
        let span = MermaidSourceSpan(13, 14)
        let warning = MermaidDiagnostic("flow.same", "same message", span, MermaidDiagnosticSeverity.Warning)
        let error = MermaidDiagnostic("flow.same", "same message", span, MermaidDiagnosticSeverity.Error)
        let prepared = mermaidBodyContext(source).withDiagnostics([warning])
        let parsed = FlowParseResult(flowContractDiagram(FlowNode("A", TextRange(13, 14))), context: Some(prepared), bodyDiagnostics: [error, error])
        @Expect(parsed.structuredDiagnostics.size, 2); @Expect(parsed.context.diagnostics.size, 2)
        @Expect(parsed.hasErrors(), true); @Expect(parsed.diagnostics.size, 1)
        let mixed = FlowParseResult(parsed.diagram, context: Some(prepared), diagnostics: ["Line 2: legacy invalid"], bodyDiagnostics: [warning])
        @Expect(mixed.structuredDiagnostics.size, 2); @Expect(mixed.diagnostics.size, 1)
    }
    @TestCase
    func oldParserWrapperRetainsSourceContextWithoutInventingNewSyntax() {
        let source = "\u{FEFF}---\r\ntitle: 标题😀\r\n---\r\nflowchart LR\r\nA-->B"
        let parsed = FlowchartParser().parse(source)
        @Expect(parsed.hasErrors(), false); @Expect(parsed.diagram.nodes.size, 2)
        @Expect(parsed.context.original, source); @Expect(parsed.context.metadata.title, Some("标题😀"))
        @Expect(parsed.context.originalSpan(parsed.context.body.size, parsed.context.body.size).endByte, source.size)
        let fresh = MermaidSourcePreprocessor().prepare(source)
        let bound = parsed.rebind(fresh)
        @Expect(bound.diagram.edges.size, 1); @Expect(bound.context.metadata.title, Some("标题😀"))
    }
    @TestCase
    func extendedSourceFactsRemainTypedAndLegacyConstructorsRemainAvailable() {
        let label = FlowLabelValue.Lines([FlowLabelAtom.Text("one"), FlowLabelAtom.Text("two")])
        let facts = FlowNodeFacts(shapeName: Some("folder"), labelValue: Some(label), icon: Some("fa:user"),
            callback: Some(FlowCallback("handler", rawArguments: Some("\"A,B\""), arguments: ["A,B"])))
        let node = FlowNode("rawID", TextRange(0, 5), shape: FlowNodeShape.Folder, facts: facts)
        @Expect(node.facts.shapeName, Some("folder")); @Expect(node.facts.callback.getOrThrow().arguments[0], "A,B")
        @Expect(FlowNode("old", TextRange(0, 3)).facts.shapeName.isNone(), true)
        let group = FlowSubgraph("G", TextRange(0, 1), facts: FlowSubgraphFacts(members: ["A", "B"], view: Some("collapsed"), algorithm: Some("elk.box")))
        @Expect(group.facts.members.size, 2); @Expect(group.facts.view, Some("collapsed"))
        @Expect(group.facts.algorithm, Some("elk.box"))
    }
}
