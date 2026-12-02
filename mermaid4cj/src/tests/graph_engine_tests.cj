package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import std.math.abs
import mermaid4cj.layout.*
import mermaid4cj.core.MermaidDiagnosticSeverity

@Test
@Tag[MermaidGraphEngine]
class MermaidGraphEngineTests {
    @TestCase
    func elkReturnArrivalSharesTheForwardFaceSymmetrically() {
        let nodes = [GraphNode(127.27, 48.0, sideSpan: 99.27), GraphNode(96.0, 48.0, sideSpan: 68.0),
            GraphNode(96.0, 48.0, sideSpan: 68.0), GraphNode(110.97, 48.0, sideSpan: 82.97)]
        let edges = [GraphEdge(0, 1, labelWidth: 52.47, labelHeight: 25.0),
            GraphEdge(1, 2, labelWidth: 63.37, labelHeight: 25.0),
            GraphEdge(1, 3, labelWidth: 52.46, labelHeight: 25.0),
            GraphEdge(3, 0, labelWidth: 64.15, labelHeight: 25.0)]
        let result = layoutGraph(nodes, edges, options: GraphLayoutOptions(direction: GraphDirection.LR,
            layout: "elk", nodeSpacing: 48.0, rankSpacing: 64.0, edgeSpacing: 20.0,
            padding: 8.0, alignRankToEdges: false))
        let incoming = result.routes[3]
        @Assert(incoming.feedback && !incoming.points.isEmpty() && !result.routes[0].points.isEmpty())
        let center = result.nodes[0].y + result.nodes[0].height / 2.0
        @Expect(abs(incoming.points[incoming.points.size - 1].y - center - 9.0) < 0.001)
        @Expect(abs(result.routes[0].points[0].y - center + 9.0) < 0.001)
    }

    @TestCase
    func placesCompoundBoundaryEndsBeforeRoutingTheirLanes() {
        let nodes = [
            GraphNode(96.0, 0.0, container: true),
            GraphNode(96.0, 48.0, parent: 0),
            GraphNode(96.0, 0.0, container: true),
            GraphNode(96.0, 48.0, parent: 2),
            GraphNode(96.0, 48.0, parent: 2)
        ]
        let edges = [GraphEdge(0, 2, labelWidth: 32.0, labelHeight: 20.0),
            GraphEdge(0, 4, labelWidth: 32.0, labelHeight: 20.0), GraphEdge(3, 4)]
        let result = layoutGraph(nodes, edges,
            options: GraphLayoutOptions(rankSpacing: 64.0, compoundPortSpacing: 24.0))
        @Assert(result.routes[0].points.size >= 2 && result.routes[1].points.size >= 2)
        let a = result.routes[0].points[0]
        let b = result.routes[1].points[0]
        let group = result.nodes[0]
        @Expect(abs(a.y - group.y - group.height) < 0.001)
        @Expect(abs(b.y - group.y - group.height) < 0.001)
        @Expect(abs(abs(a.x - b.x) - 18.0) < 0.001)
        let incoming = result.routes[0].points
        let target = result.nodes[2]
        @Expect(abs(incoming[incoming.size - 1].x - target.x - target.width / 2.0) < 0.001)
    }

    @TestCase
    func sharesRankGuideOrderBetweenParallelPorts() {
        let nodes = [GraphNode(72.0, 48.0), GraphNode(72.0, 48.0)]
        let edges = [GraphEdge(0, 1, labelWidth: 36.0, labelHeight: 20.0),
            GraphEdge(0, 1, labelWidth: 40.0, labelHeight: 20.0)]
        let result = layoutGraph(nodes, edges, options: GraphLayoutOptions(orderedRelationPorts: true))
        @Assert(result.routes.size == 2 && result.routes[0].points.size > 1 && result.routes[1].points.size > 1)
        let first = result.routes[0].points
        let second = result.routes[1].points
        let sourceGap = second[0].x - first[0].x
        let targetGap = second[second.size - 1].x - first[first.size - 1].x
        @Expect(abs(abs(sourceGap) - 24.0) < 0.001)
        @Expect(abs(targetGap - sourceGap) < 0.001)
    }

    @TestCase
    func longEdgeLabelsChooseTheRealMidpointRankNearestTheirOriginalSource() {
        let nodes = Array<GraphNode>(4, {_ => GraphNode(80.0, 40.0, sideSpan: 56.0)})
        let edges = [GraphEdge(0, 1), GraphEdge(1, 2), GraphEdge(2, 3),
            GraphEdge(0, 3, labelWidth: 36.0, labelHeight: 12.0),
            GraphEdge(3, 0, labelWidth: 36.0, labelHeight: 12.0)]
        let result = layoutGraph(nodes, edges, options: GraphLayoutOptions(nodePlacementStrategy: "BRANDES_KOEPF",
            cycleBreakingStrategy: "MODEL_ORDER", nodeSpacing: 40.0, rankSpacing: 80.0))
        @Expect(result.nodes.size, 4)
        @Expect(result.ranks[3] - result.ranks[0], 3)
        @Expect(!result.routes[3].feedback)
        @Expect(result.routes[4].feedback)
        let forward = result.routes[3].labelCenter.getOrThrow()
        let backward = result.routes[4].labelCenter.getOrThrow()
        @Expect(abs(forward.y - result.nodes[1].y - result.nodes[1].height / 2.0) < 0.000001)
        @Expect(abs(backward.y - result.nodes[2].y - result.nodes[2].height / 2.0) < 0.000001)
    }

    @TestCase
    func adjacentRankLabelsRetainTheirHalfRankBetweenTheMeasuredBoxes() {
        let nodes = [GraphNode(80.0, 40.0, sideSpan: 56.0), GraphNode(80.0, 40.0, sideSpan: 56.0)]
        let result = layoutGraph(nodes, [GraphEdge(0, 1, labelWidth: 36.0, labelHeight: 12.0)],
            options: GraphLayoutOptions(nodePlacementStrategy: "BRANDES_KOEPF", rankSpacing: 80.0))
        @Expect(result.ranks[1] - result.ranks[0], 1)
        let center = result.routes[0].labelCenter.getOrThrow()
        let gapMiddle = (result.nodes[0].y + result.nodes[0].height + result.nodes[1].y) / 2.0
        @Expect(abs(center.y - gapMiddle) < 0.000001)
    }

    @TestCase
    func otherPlacementModesKeepTheLongEdgeLabelBetweenItsMidpointRanks() {
        for (span in [None<Float64>, Some(56.0)]) {
            let nodes = Array<GraphNode>(4, {_ => GraphNode(80.0, 40.0, sideSpan: span)})
            let strategy = if (span.isSome()) { "NETWORK_SIMPLEX" } else { "BRANDES_KOEPF" }
            let result = layoutGraph(nodes,
                [GraphEdge(0, 1), GraphEdge(1, 2), GraphEdge(2, 3), GraphEdge(0, 3, labelWidth: 36.0, labelHeight: 12.0)],
                options: GraphLayoutOptions(nodePlacementStrategy: strategy, nodeSpacing: 40.0, rankSpacing: 80.0))
            @Expect(result.ranks[3] - result.ranks[0], 3)
            let center = result.routes[3].labelCenter.getOrThrow()
            @Expect(center.y > result.nodes[1].y + result.nodes[1].height)
            @Expect(center.y < result.nodes[2].y)
        }
    }

    @TestCase
    func frozenTwoArgumentConstructorsRemainUsable() {
        let node = GraphNode(100.0, 40.0)
        let edge = GraphEdge(0, 0)
        let route = GraphRoute([GraphPoint(100.0, 20.0), GraphPoint(120.0, 20.0), GraphPoint(100.0, 30.0)])
        let result = GraphLayoutResult([GraphNodeBox(0.0, 0.0, node.width, node.height)], [route],
            GraphNodeBox(0.0, 0.0, 120.0, 40.0))
        @Expect(result.nodes.size, 1)
        @Expect(result.routes[edge.source].points.size, 3)
    }

    @TestCase
    func relationDrivenRanksRetainEveryMeasuredNodeAndRealEdge() {
        let nodes = [GraphNode(184.0, 71.0), GraphNode(208.0, 93.0), GraphNode(232.0, 115.0)]
        let edges = [GraphEdge(0, 1), GraphEdge(1, 2), GraphEdge(0, 2, minRankLength: 2)]
        let result = layoutGraph(nodes, edges)
        @Expect(result.diagnostics.size, 0)
        @Expect(result.nodes.size, 3)
        @Expect(result.routes.size, 3)
        @Expect(result.ranks[2] - result.ranks[0] >= 2, true)
        @Expect(result.statistics.adjacencySlots, 6)
        @Expect(result.nodes[0].width, 184.0)
        @Expect(result.nodes[2].height, 115.0)
        @Expect(result.nodes[1].y >= result.nodes[0].y + result.nodes[0].height, true)
    }

    @TestCase
    func malformedGraphReturnsOneGraphDiagnosticWithoutIndexingOrProcessExit() {
        let result = layoutGraph([GraphNode(70.0, 40.0)], [GraphEdge(0, 2)])
        @Expect(result.nodes.isEmpty(), true)
        @Expect(result.routes.isEmpty(), true)
        @Expect(result.diagnostics[0].code, "graph-edge-index")
        let error = match (result.diagnostics[0].severity) {
            case MermaidDiagnosticSeverity.Error => true
            case _ => false
        }
        @Expect(error, true)
        @Expect(result.diagnostics[0].span.startByte, 0)
        let next = layoutGraph([GraphNode(70.0, 40.0)], [])
        @Expect(next.nodes.size, 1)
    }

    @TestCase
    func unknownRegisteredNameBoundaryWarnsAndReturnsCompleteFallback() {
        let result = layoutGraph([GraphNode(70.0, 40.0), GraphNode(90.0, 50.0)], [GraphEdge(0, 1)],
            options: GraphLayoutOptions(layout: "elk.layered"))
        @Expect(result.effectiveLayout, "dagre")
        @Expect(result.nodes.size, 2)
        @Expect(result.routes.size, 1)
        @Expect(result.diagnostics[0].code, "graph-unknown-layout")
    }

    @TestCase
    func geometryIdentityRetainsSubPrintPrecisionAndActualPortWidthOptions() {
        let a = graphGeometryIdentity([GraphNode(100.0000001, 40.0)], [])
        let b = graphGeometryIdentity([GraphNode(100.0000002, 40.0)], [])
        @Expect(a != b, true)
        let nodes = [GraphNode(100.0, 40.0), GraphNode(100.0, 40.0)]
        let edges = [GraphEdge(0, 1)]
        let natural = graphGeometryIdentity(nodes, edges)
        @Expect(natural != graphGeometryIdentity(nodes, edges, options: GraphLayoutOptions(availableWidth: Some(320.0))), true)
        @Expect(natural != graphGeometryIdentity(nodes, [GraphEdge(0, 1, sourcePort: GraphPort(GraphSide.Top))]), true)
        @Expect(natural != graphGeometryIdentity(nodes, [GraphEdge(0, 1, sourceLabelWidth: 20.0, sourceLabelHeight: 10.0)]), true)
    }
    @TestCase
    func layerBoundBridgePreservesActualElkCountSemanticsWithoutTruncation() {
        @Expect(graphSourceLayerBound(2.0, 9), 2)
        @Expect(graphSourceLayerBound(4.0, 9), 4)
        @Expect(graphSourceLayerBound(2.5, 9), 9)
        @Expect(graphSourceLayerBound(0.5, 9), 9)
        @Expect(graphSourceLayerBound(-1.5, 9), 9)
        @Expect(graphSourceLayerBound(0.0, 9), 1)
        @Expect(graphSourceLayerBound(-1.0, 9), 1)
        @Expect(graphSourceLayerBound(1.0e300, 9), 9)
        @Expect(graphSourceLayerBound(-1.0e300, 9), 9)
        @Expect(graphSourceLayerBound(Float64.Inf, 9), 9)
        @Expect(graphSourceLayerBound(Float64.NaN, 9), 9)
        @Expect(graphSourceLayerBound(-2147483648.0, 9), 1)
        @Expect(graphSourceLayerBound(-2147483649.0, 9), 9)
        @Expect(graphSourceLayerBound(2147483647.0, 20000000000), 2147483647)
        @Expect(graphSourceLayerBound(10000000000.0, 20000000000), 20000000000)
        @Expect(graphSourceLayerBound(2.0, 0), 1)
    }
    @TestCase
    func dynamicForceAndCompoundSpringKeepEveryMeasuredGeometryItem() {
        let nodes = Array<GraphNode>(10, {
            i => GraphNode(86.0 + Float64(i % 3) * 18.0, 38.0 + Float64(i % 2) * 12.0,
                initialPosition: Some(GraphPoint(Float64(i % 3) * 150.0, Float64((i * 5) % 7) * 75.0)))
        })
        let edges = [GraphEdge(0, 3), GraphEdge(1, 3), GraphEdge(1, 4), GraphEdge(2, 4), GraphEdge(3, 5), GraphEdge(4, 6),
            GraphEdge(5, 7), GraphEdge(6, 7), GraphEdge(0, 7, minRankLength: 2, labelWidth: 86.0, labelHeight: 20.0),
            GraphEdge(4, 1), GraphEdge(8, 7)]
        for (algorithm in ["elk.force", "cose-bilkent"]) {
            let result = layoutGraph(nodes, edges, options: GraphLayoutOptions(layout: algorithm))
            @Expect(result.effectiveLayout, algorithm)
            @Expect(result.nodes.size, 10)
            @Expect(result.routes.size, 11)
            @Expect(result.statistics.adjacencySlots, 22)
            @Expect(result.routes[8].labelCenter.isSome(), true)
            for (diagnostic in result.diagnostics) {
                let isError = match (diagnostic.severity) {
                    case MermaidDiagnosticSeverity.Error => true
                    case _ => false
                }
                @Expect(isError, false)
            }
            for (i in 0..nodes.size) {
                @Expect(result.nodes[i].width, nodes[i].width)
                @Expect(result.nodes[i].height, nodes[i].height)
                @Expect(result.nodes[i].x.isNaN() || result.nodes[i].x.isInf(), false)
                @Expect(result.nodes[i].y.isNaN() || result.nodes[i].y.isInf(), false)
            }
            for (route in result.routes) {
                @Expect(route.points.size >= 2, true)
            }
        }
    }
    @TestCase
    func endpointFactsKeepExactMemoIdentityAndRejectInvalidCoordinates() {
        let edges = [GraphEdge(0, 1)]
        let nodes = [GraphNode(100.0, 40.0), GraphNode(100.0, 40.0)]
        let automatic = graphGeometryIdentity(nodes, edges)
        let centered = graphGeometryIdentity([GraphNode(100.0, 40.0, sideSpan: 0.0), nodes[1]], edges)
        let spread = graphGeometryIdentity([GraphNode(100.0, 40.0, sideSpan: 32.0000001), nodes[1]], edges)
        let nextSpread = graphGeometryIdentity([GraphNode(100.0, 40.0, sideSpan: 32.0000002), nodes[1]], edges)
        @Expect(automatic != centered, true)
        @Expect(centered != spread, true)
        @Expect(spread != nextSpread, true)
        let marker = graphGeometryIdentity(nodes, [GraphEdge(0, 1, targetClearance: 7.0000001)])
        let nextMarker = graphGeometryIdentity(nodes, [GraphEdge(0, 1, targetClearance: 7.0000002)])
        @Expect(automatic != marker, true)
        @Expect(marker != nextMarker, true)
        @Expect(validateGraphLayout(nodes, edges).isEmpty(), true)
        @Expect(validateGraphLayout([GraphNode(100.0, 40.0, sideSpan: 0.0), nodes[1]],
            [GraphEdge(0, 1, targetClearance: 7.0)]).isEmpty(), true)
        for (invalid in [-1.0, Float64.NaN, Float64.Inf]) {
            let spanError = validateGraphLayout([GraphNode(100.0, 40.0, sideSpan: invalid), nodes[1]], edges)
            let markerError = validateGraphLayout(nodes, [GraphEdge(0, 1, targetClearance: invalid)])
            @Expect(spanError.isEmpty(), false)
            @Expect(markerError.isEmpty(), false)
            @Expect(spanError[0].code, "graph-node-side-span")
            @Expect(markerError[0].code, "graph-edge-target-clearance")
            let spanIsError = match (spanError[0].severity) {
                case MermaidDiagnosticSeverity.Error => true
                case _ => false
            }
            let markerIsError = match (markerError[0].severity) {
                case MermaidDiagnosticSeverity.Error => true
                case _ => false
            }
            @Expect(spanIsError, true)
            @Expect(markerIsError, true)
        }
    }
    @TestCase
    func targetMarkerRoomMovesOnlyUnobstructedLabelTowardSource() {
        // A single labelled chain has no competing rank label or obstacle relocation.
        // Fixed physical ports isolate marker room from automatic endpoint projection.
        let nodes = [GraphNode(80.0, 40.0), GraphNode(80.0, 40.0)]
        let plain = layoutGraph(nodes, [GraphEdge(0, 1, labelWidth: 20.0, labelHeight: 12.0,
            sourcePort: GraphPort(GraphSide.Bottom), targetPort: GraphPort(GraphSide.Top))],
            options: GraphLayoutOptions(direction: GraphDirection.TB, nodeSpacing: 40.0, rankSpacing: 80.0))
        let marker = layoutGraph(nodes, [GraphEdge(0, 1, labelWidth: 20.0, labelHeight: 12.0,
            sourcePort: GraphPort(GraphSide.Bottom), targetPort: GraphPort(GraphSide.Top), targetClearance: 7.0)],
            options: GraphLayoutOptions(direction: GraphDirection.TB, nodeSpacing: 40.0, rankSpacing: 80.0))
        @Expect(plain.diagnostics.isEmpty(), true)
        @Expect(marker.diagnostics.isEmpty(), true)
        @Expect(plain.nodes.size, 2)
        @Expect(marker.nodes.size, 2)
        for (i in 0..2) {
            @Expect(plain.nodes[i].x, marker.nodes[i].x)
            @Expect(plain.nodes[i].y, marker.nodes[i].y)
            @Expect(plain.nodes[i].width, marker.nodes[i].width)
            @Expect(plain.nodes[i].height, marker.nodes[i].height)
            @Expect(plain.ranks[i], marker.ranks[i])
        }
        @Expect(plain.routes[0].labelCenter.isSome(), true)
        @Expect(marker.routes[0].labelCenter.isSome(), true)
        let before = plain.routes[0].labelCenter.getOrThrow()
        let after = marker.routes[0].labelCenter.getOrThrow()
        @Expect(before.x, after.x)
        let shift = after.y - before.y
        @Expect(shift > -3.5000001 && shift < -3.4999999, true)
    }
}
