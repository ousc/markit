package mermaid4cj.layout

import mermaid4cj.core.MermaidDiagnostic

// Internal measured geometry contract: coordinates are CSS px, boxes use top-left origins.
public struct GraphPoint {
    public GraphPoint(public let x: Float64, public let y: Float64) {}
}

// Polygon vertices use the node's unit box [0, 1] x [0, 1].
public enum GraphOutline {
    Rectangle | Ellipse | Polygon(Array<GraphPoint>)
}

public enum GraphSide {
    Auto | Top | Right | Bottom | Left
}

public enum GraphDirection {
    TB | BT | LR | RL
}

// Physical canvas sides: Top/Bottom offsets run left to right, Left/Right top to bottom.
// The side point is projected from the center onto the actual outline. Auto aims at the peer.
public struct GraphPort {
    public GraphPort(public let side: GraphSide, public let offset!: Float64 = 0.5) {}
}

public class GraphNode {
    public GraphNode(
        public let width: Float64,
        public let height: Float64,
        public let parent!: ?Int64 = None,
        public let container!: Bool = false,
        public let outline!: GraphOutline = GraphOutline.Rectangle,
        public let localDirection!: ?GraphDirection = None,
        public let headerWidth!: Float64 = 0.0,
        public let headerHeight!: Float64 = 0.0,
        public let padding!: Float64 = 12.0,
        public let initialPosition!: ?GraphPoint = None,
        public let algorithm!: ?String = None,
        // Cross-flow side length available to edge ends; None preserves automatic ports.
        public let sideSpan!: ?Float64 = None
    ) {}
}

public struct GraphEdge {
    public GraphEdge(
        public let source: Int64,
        public let target: Int64,
        public let labelWidth!: Float64 = 0.0,
        public let labelHeight!: Float64 = 0.0,
        public let minRankLength!: Int64 = 1,
        public let sourcePort!: GraphPort = GraphPort(GraphSide.Auto),
        public let targetPort!: GraphPort = GraphPort(GraphSide.Auto),
        public let sourceLabelWidth!: Float64 = 0.0,
        public let sourceLabelHeight!: Float64 = 0.0,
        public let targetLabelWidth!: Float64 = 0.0,
        public let targetLabelHeight!: Float64 = 0.0,
        public let labelSpacing!: Float64 = 6.0,
        // Visible target-marker room for along-flow label positioning, not node ranking.
        public let targetClearance!: Float64 = 0.0,
        public let curvedBank!: Bool = false
    ) {}
}

public struct GraphNodeBox {
    public GraphNodeBox(
        public let x: Float64,
        public let y: Float64,
        public let width: Float64,
        public let height: Float64
    ) {}
}

public enum GraphHopKind {
    Arc | Gap
}

public struct GraphHop {
    public GraphHop(
        public let center: GraphPoint,
        public let segment: Int64,
        public let kind: GraphHopKind,
        public let radius!: Float64 = 4.0
    ) {}
}

public class GraphRoute {
    public GraphRoute(
        public let points: Array<GraphPoint>,
        public let labelCenter!: ?GraphPoint = None,
        public let sourceLabelCenter!: ?GraphPoint = None,
        public let targetLabelCenter!: ?GraphPoint = None,
        public let hops!: Array<GraphHop> = [],
        public let feedback!: Bool = false
    ) {}
}

// One core consumes geometry/indices only. Source configuration is decoded by its owner.
public class GraphLayoutOptions {
    public GraphLayoutOptions(
        public let direction!: GraphDirection = GraphDirection.TB,
        public let layout!: String = "dagre",
        public let ranker!: String = "network-simplex",
        public let nodeSpacing!: Float64 = 30.0,
        public let rankSpacing!: Float64 = 50.0,
        public let edgeSpacing!: Float64 = 12.0,
        public let padding!: Float64 = 16.0,
        public let availableWidth!: ?Float64 = None,
        public let allowDirectionAdaptation!: Bool = true,
        public let preset!: String = "default",
        public let nodePlacementStrategy!: ?String = None,
        public let containerPlacementStrategy!: ?String = None,
        public let nodePlacementAlignment!: ?String = None,
        public let layeringStrategy!: ?String = None,
        public let layeringLayerBound!: Int64 = 4,
        public let cycleBreakingStrategy!: ?String = None,
        public let forceNodeModelOrder!: Bool = false,
        public let considerModelOrder!: String = "NODES_AND_EDGES",
        public let mergeEdges!: Bool = false,
        public let straightenEdges!: Bool = true,
        public let lineHops!: String = "arc",
        public let keepEntryNodeOnTop!: Bool = false,
        public let orientFeedbackEdges!: Bool = true,
        // Layout stability seed; independent of source handDrawnSeed (paint only).
        public let seed!: Int64 = 1,
        public let alignRankToEdges!: Bool = true,
        public let compoundPortSpacing!: Float64 = 0.0,
        public let orderedRelationPorts!: Bool = false,
        public let minimizeFlatCrossings!: Bool = false,
        public let spreadSidePortsFirst!: Bool = false,
        public let orderContainersByMembers!: Bool = false,
        public let wideFanTracks!: Bool = false
    ) {}
}

public struct GraphLayoutStatistics {
    public GraphLayoutStatistics(
        public let nodeCount: Int64,
        public let edgeCount: Int64,
        public let adjacencySlots: Int64,
        public let scopeCount: Int64,
        public let feedbackEdges: Int64,
        public let obstacleQueries: Int64,
        public let retainedIndexBytes: Int64,
        public let workingIndexBytesLowerBound!: Int64 = 0
    ) {}
}

public class GraphLayoutResult {
    public GraphLayoutResult(
        public let nodes: Array<GraphNodeBox>,
        public let routes: Array<GraphRoute>,
        public let bounds: GraphNodeBox,
        public let diagnostics!: Array<MermaidDiagnostic> = [],
        public let ranks!: Array<Int64> = [],
        public let effectiveDirection!: GraphDirection = GraphDirection.TB,
        public let effectiveLayout!: String = "dagre",
        public let statistics!: GraphLayoutStatistics = GraphLayoutStatistics(0, 0, 0, 0, 0, 0, 0)
    ) {}
}
