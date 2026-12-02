package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.layout.*

private func graphTestAbs(value: Float64): Float64 {
    return if (value < 0.0) {
        -value
    } else {
        value
    }
}

@Test
@Tag[MermaidGraphGeometry]
class MermaidGraphGeometryTests {
    @TestCase
    func measuredBoxAndPolygonCoordinatesUseOneConvention() {
        let box = GraphNodeBox(10.0, 20.0, 100.0, 80.0)
        let right = graphOutlineIntersection(box, GraphOutline.Rectangle, GraphPoint(260.0, 60.0))
        @Expect(graphTestAbs(right.x - 110.0) < 0.0000001, true)
        @Expect(graphTestAbs(right.y - 60.0) < 0.0000001, true)
        let ellipse = graphOutlineIntersection(box, GraphOutline.Ellipse, GraphPoint(160.0, 140.0))
        let ex = (ellipse.x - 60.0) / 50.0
        let ey = (ellipse.y - 60.0) / 40.0
        @Expect(graphTestAbs(ex * ex + ey * ey - 1.0) < 0.0000001, true)
        let diamond = GraphOutline.Polygon(
            [GraphPoint(0.5, 0.0), GraphPoint(1.0, 0.5), GraphPoint(0.5, 1.0), GraphPoint(0.0, 0.5)])
        let hit = graphOutlineIntersection(box, diamond, GraphPoint(160.0, 140.0))
        @Expect(graphTestAbs(hit.x - 85.0) < 0.0000001, true)
        @Expect(graphTestAbs(hit.y - 80.0) < 0.0000001, true)
        let asymmetric = GraphOutline.Polygon(
            [GraphPoint(0.0, 0.0), GraphPoint(1.0, 0.0), GraphPoint(0.6, 1.0), GraphPoint(0.2, 1.0)])
        let skew = graphOutlineIntersection(box, asymmetric, GraphPoint(260.0, 60.0))
        @Expect(graphTestAbs(skew.x - 90.0) < 0.0000001, true)
        @Expect(graphTestAbs(skew.y - 60.0) < 0.0000001, true)
    }

    @TestCase
    func physicalPortOffsetsAreNotClockwiseOrRankRotated() {
        let box = GraphNodeBox(10.0, 20.0, 100.0, 80.0)
        let ignoredPeer = GraphPoint(999.0, 999.0)
        let top = graphPortPosition(box, GraphOutline.Rectangle, GraphPort(GraphSide.Top, offset: 0.25), ignoredPeer)
        let bottom = graphPortPosition(box, GraphOutline.Rectangle, GraphPort(GraphSide.Bottom, offset: 0.25),
            ignoredPeer)
        let left = graphPortPosition(box, GraphOutline.Rectangle, GraphPort(GraphSide.Left, offset: 0.25), ignoredPeer)
        let right = graphPortPosition(box, GraphOutline.Rectangle, GraphPort(GraphSide.Right, offset: 0.25), ignoredPeer)
        @Expect(top.x, 35.0)
        @Expect(top.y, 20.0)
        @Expect(bottom.x, 35.0)
        @Expect(bottom.y, 100.0)
        @Expect(left.x, 10.0)
        @Expect(left.y, 40.0)
        @Expect(right.x, 110.0)
        @Expect(right.y, 40.0)
    }

    @TestCase
    func invalidParentsAndEndpointsProduceStructuredDiagnosticsBeforeIndexing() {
        let bad = validateGraphLayout([GraphNode(10.0, 10.0)], [GraphEdge(0, 2)])
        @Expect(bad.size, 1)
        @Expect(bad[0].code, "graph-edge-index")
        let cycle = validateGraphLayout(
            [GraphNode(10.0, 10.0, parent: Some(1), container: true),
                GraphNode(10.0, 10.0, parent: Some(0), container: true)], [])
        @Expect(cycle.size, 1)
        @Expect(cycle[0].code, "graph-parent-cycle")
        let valid = validateGraphLayout([GraphNode(0.0, 0.0, container: true), GraphNode(40.0, 20.0, parent: Some(0))],
            [GraphEdge(0, 1), GraphEdge(1, 1)])
        @Expect(valid.size, 0)
    }
}
