package mermaid4cj.layout

import std.collection.{ArrayList, HashMap}
import mermaid4cj.core.{StateDataView, StateDirection}

// State validates the original forest before it creates synthetic anchors.
// Number each subtree once so edge endpoints can be compared in constant time.
private class StateAncestorIndex {
    private let entry: Array<Int64>
    private let limit: Array<Int64>

    init(nodes: Array<GraphNode>) {
        let nested = nodes.iterator().any({node => node.parent.isSome()})
        let count = if (nested) { nodes.size } else { 0 }
        entry = Array<Int64>(count, repeat: 0)
        limit = Array<Int64>(count, repeat: 0)
        if (nested) {
            let firstChild = Array<Int64>(count + 1, repeat: -1)
            let nextSibling = Array<Int64>(count, repeat: -1)
            for (node in 0..count) {
                let parent = nodes[node].parent ?? count
                nextSibling[node] = firstChild[parent]
                firstChild[parent] = node
            }
            var node = firstChild[count]
            var position: Int64 = 0
            while (node != -1) {
                entry[node] = position
                position++
                if (firstChild[node] != -1) {
                    node = firstChild[node]
                    continue
                }
                // Close completed subtrees until a sibling is available.
                while (node != -1) {
                    limit[node] = position
                    if (nextSibling[node] != -1) {
                        node = nextSibling[node]
                        break
                    }
                    node = nodes[node].parent ?? -1
                }
            }
        }
    }

    func contains(ancestor: Int64, descendant: Int64): Bool {
        return !entry.isEmpty() && entry[ancestor] < entry[descendant] && entry[descendant] < limit[ancestor]
    }
}

private func stateLoopCopyEdge(edge: GraphEdge, source: Int64, target: Int64): GraphEdge {
    return GraphEdge(source, target, labelWidth: edge.labelWidth, labelHeight: edge.labelHeight,
        minRankLength: edge.minRankLength, sourcePort: edge.sourcePort, targetPort: edge.targetPort,
        sourceLabelWidth: edge.sourceLabelWidth, sourceLabelHeight: edge.sourceLabelHeight,
        targetLabelWidth: edge.targetLabelWidth, targetLabelHeight: edge.targetLabelHeight,
        labelSpacing: edge.labelSpacing, targetClearance: edge.targetClearance, curvedBank: edge.curvedBank)
}

// Fixed State render.ts640-649 extends an ancestor edge from its numeric
// hidden anchor to the real header/content boundary (or the opposite border).
private func stateLoopBoundary(owner: Int64, point: GraphPoint, inward: Bool, boxes: Array<GraphNodeBox>,
    nodes: Array<GraphNode>, fallback: GraphDirection): GraphPoint {
    var direction = fallback;
    var at: ?Int64 = owner;
    var left = nodes.size + 1
    while (let Some(index) <- at) {
        if (let Some(value) <- nodes[index].localDirection) {
            direction = value
            break
        }
        at = nodes[index].parent
        left--;
        if (left <= 0) {
            break
        }
    }
    let near = (match (direction) {
        case GraphDirection.TB | GraphDirection.LR => true;
        case _ => false
    }) == inward
    let box = boxes[owner]
    return if (graphHorizontal(direction)) {
        GraphPoint(if (near) {
            box.x
        } else {
            box.x + box.width
        }, point.y)
    } else {
        GraphPoint(point.x, if (near) {
            box.y + nodes[owner].headerHeight
        } else {
            box.y + box.height
        })
    }
}

private func stateLoopCopyNode(node: GraphNode, width: Float64, height: Float64): GraphNode {
    return GraphNode(width, height, parent: node.parent, container: node.container, outline: node.outline,
        localDirection: node.localDirection, headerWidth: node.headerWidth, headerHeight: node.headerHeight,
        padding: node.padding, initialPosition: node.initialPosition, algorithm: node.algorithm, sideSpan: node.sideSpan)
}

// Numeric request facts only. The canonical nodes/edges and original order stay
// owned by StateDataView; the core receives only the real non-loop topology.
internal class StateLoopLayout {
    internal let count: Array<Int64>
    internal let totalHeight: Array<Float64>
    internal let width: Array<Float64>
    internal let room: Array<GraphPoint>
    internal let graphNodes: Array<GraphNode>
    internal let containerRoom: Array<GraphPoint>
    internal let sourceAnchor: Array<Int64>
    internal let targetAnchor: Array<Int64>
    internal let bodyCount: Int64
    internal let heldEnds: Array<(Bool, Bool)>

    internal init(nodes: Array<StateLayoutNode>, edges: Array<StateLayoutEdge>, data: StateDataView,
        indices: HashMap<String, Int64>, initial: Array<GraphNode>) {
        this.count = Array<Int64>(nodes.size, repeat: 0)
        this.totalHeight = Array<Float64>(nodes.size, repeat: 0.0)
        this.width = Array<Float64>(nodes.size, repeat: 0.0)
        for (edge in edges) {
            let node = edge.graph.source
            if (node != edge.graph.target) {
                continue
            }
            count[node]++;
            totalHeight[node] += edge.label.height
            width[node] = graphMax(width[node], if (edge.label.width > 0.0) {
                edge.label.width + 12.0
            } else {
                0.0
            })
        }
        this.room = Array<GraphPoint>(nodes.size, repeat: GraphPoint(0.0, 0.0))
        this.containerRoom = Array<GraphPoint>(nodes.size, repeat: GraphPoint(0.0, 0.0))
        this.bodyCount = nodes.size
        let collected = ArrayList<GraphNode>()
        for (node in initial) {
            collected.add(node)
        }
        for (i in 0..nodes.size) {
            if (count[i] == 0) {
                continue
            }
            let reach = 26.0 + 8.0 * Float64(count[i] - 1)
            let horizontal = stateLoopHorizontal(data, i, indices)
            let value = if (horizontal) {
                reach * 0.75 + 4.0 + totalHeight[i]
            } else {
                reach + width[i]
            }
            room[i] = if (horizontal) {
                GraphPoint(0.0, value)
            } else {
                GraphPoint(value, 0.0)
            }
            let node = nodes[i].graph
            if (node.container) {
                containerRoom[i] = room[i]
            } else {
                collected[i] = stateLoopCopyNode(node, (if (horizontal) {
                    graphMax(node.width, width[i])
                } else {
                    node.width
                }) + 2.0 * room[i].x, (if (horizontal) {
                    node.height
                } else {
                    graphMax(node.height, totalHeight[i])
                }) + 2.0 * room[i].y)
            }
        }
        this.sourceAnchor = Array<Int64>(edges.size, repeat: -1)
        this.targetAnchor = Array<Int64>(edges.size, repeat: -1)
        this.heldEnds = Array<(Bool, Bool)>(edges.size, repeat: (false, false))
        let ancestors = StateAncestorIndex(initial)
        for (i in 0..edges.size) {
            let edge = edges[i].graph
            if (edge.source == edge.target) {
                continue
            }
            if (ancestors.contains(edge.source, edge.target)) {
                sourceAnchor[i] = collected.size
                collected.add(GraphNode(0.0, 0.0, parent: edge.source, container: true, padding: 0.0, sideSpan: 0.0))
                heldEnds[i] = (true, false)
            } else if (ancestors.contains(edge.target, edge.source)) {
                targetAnchor[i] = collected.size
                collected.add(GraphNode(0.0, 0.0, parent: edge.target, container: true, padding: 0.0, sideSpan: 0.0))
                heldEnds[i] = (false, true)
            }
        }
        this.graphNodes = collected.toArray()
    }

    internal func identity(): String {
        let b = StringBuilder("state-loops-v1;")
        for (i in 0..count.size) {
            b.append(
                "${count[i]};${totalHeight[i].toBits()};${width[i].toBits()};${room[i].x.toBits()};${room[i].y.toBits()};")
        }
        return b.toString()
    }

    internal func layout(edges: Array<GraphEdge>, options: GraphLayoutOptions): GraphLayoutResult {
        let validation = validateGraphLayout(graphNodes, edges, options: options)
        if (graphHasErrors(validation)) {
            return GraphLayoutResult([], [], GraphNodeBox(0.0, 0.0, 0.0, 0.0), diagnostics: validation,
                effectiveDirection: options.direction)
        }
        let topology = ArrayList<GraphEdge>();
        let original = ArrayList<Int64>()
        for (i in 0..edges.size) {
            if (edges[i].source != edges[i].target) {
                topology.add(
                    stateLoopCopyEdge(edges[i], if (sourceAnchor[i] >= 0) {
                        sourceAnchor[i]
                    } else {
                        edges[i].source
                    }, if (targetAnchor[i] >= 0) {
                        targetAnchor[i]
                    } else {
                        edges[i].target
                    }));
                original.add(i)
            }
        }
        let raw = graphLayoutReserved(graphNodes, topology.toArray(), options, containerRoom, compactToWidth: false)
        if (raw.nodes.size != graphNodes.size || raw.routes.size != topology.size) {
            return raw
        }
        let visible = ArrayList<GraphNodeBox>()
        for (i in 0..bodyCount) {
            visible.add(raw.nodes[i])
        }
        let boxes = visible.toArray()
        for (i in 0..boxes.size) {
            if (graphNodes[i].container) {
                let b = boxes[i];
                let r = containerRoom[i]
                boxes[i] = GraphNodeBox(b.x + r.x, b.y + r.y, b.width - 2.0 * r.x, b.height - 2.0 * r.y)
            }
        }
        let routes = Array<GraphRoute>(edges.size, {_ => GraphRoute([])})
        for (i in 0..original.size) {
            let index = original[i];
            let old = raw.routes[i]
            let points = ArrayList<GraphPoint>()
            var prefix: Int64 = 0
            if (sourceAnchor[index] >= 0 && !old.points.isEmpty()) {
                let boundary = stateLoopBoundary(edges[index].source, old.points[0], true, boxes, graphNodes,
                    raw.effectiveDirection)
                points.add(boundary)
                if (!graphPointEqual(boundary, old.points[0])) {
                    prefix = 1
                }
            }
            for (point in old.points) {
                graphAppendPoint(points, point)
            }
            if (targetAnchor[index] >= 0 && !old.points.isEmpty()) {
                graphAppendPoint(points,
                    stateLoopBoundary(edges[index].target, old.points[old.points.size - 1], false, boxes, graphNodes,
                        raw.effectiveDirection))
            }
            let hops = ArrayList<GraphHop>()
            for (hop in old.hops) {
                hops.add(GraphHop(hop.center, hop.segment + prefix, hop.kind, radius: hop.radius))
            }
            routes[index] = GraphRoute(points.toArray(), labelCenter: old.labelCenter,
                sourceLabelCenter: old.sourceLabelCenter, targetLabelCenter: old.targetLabelCenter, hops: hops.toArray(),
                feedback: old.feedback)
        }
        // Statistics are the actual allocated core topology, not inflated to
        // pretend the omitted loops occupied adjacency/index slots.
        let ranks = ArrayList<Int64>()
        for (i in 0..bodyCount) {
            ranks.add(raw.ranks[i])
        }
        return GraphLayoutResult(boxes, routes, raw.bounds, diagnostics: raw.diagnostics, ranks: ranks.toArray(),
            effectiveDirection: raw.effectiveDirection, effectiveLayout: raw.effectiveLayout, statistics: raw.statistics)
    }
}

// A loop follows its owner's containing scope, matching fixed across(i).
internal func stateLoopHorizontal(data: StateDataView, index: Int64, indices: HashMap<String, Int64>): Bool {
    var at = data.nodes[index].parentId.flatMap({id => indices.get(id)})
    var left = data.nodes.size + 1
    while (let Some(i) <- at) {
        if (let Some(direction) <- data.nodes[i].direction) {
            return match (direction) {
                case StateDirection.LR | StateDirection.RL => true;
                case _ => false
            }
        }
        at = data.nodes[i].parentId.flatMap({id => indices.get(id)})
        left--
        if (left <= 0) {
            break
        }
    }
    return match (data.direction) {
        case StateDirection.LR | StateDirection.RL => true;
        case _ => false
    }
}
