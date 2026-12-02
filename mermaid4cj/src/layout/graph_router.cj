package mermaid4cj.layout

import std.collection.{ArrayList, HashMap, HashSet}
import std.sort.sort

private struct GraphCompoundEnd {
    GraphCompoundEnd(let local: Int64, let across: Float64) {}
}

internal class GraphMixedCompoundEntry {
    internal let direct = ArrayList<Int64>()
    internal let held = ArrayList<Int64>()
}

// Resolve shared incoming sides before arranging a compound's cross axis.
// An authored link to the border and one to its child share the same bank.
internal func graphMixedCompoundEntries(state: GraphIndexedState, scope: Int64): HashMap<Int64, GraphMixedCompoundEntry> {
    let result = HashMap<Int64, GraphMixedCompoundEntry>()
    if (!state.options.spreadSidePortsFirst || state.options.compoundPortSpacing <= 0.0 ||
        state.algorithms[scope] != "dagre") { return result }
    for (id in state.scopeEdges[scope]) {
        let edge = state.edges[id]
        let owner = state.childInScope(edge.target, scope)
        if (owner < 0 || edge.source == edge.target || state.feedback[id] || !state.nodes[owner].container ||
            state.isAncestor(owner, edge.source) || !graphAutoPort(edge.targetPort.side)) { continue }
        let entry = result.get(owner).getOrDefault({=> GraphMixedCompoundEntry()})
        if (entry.direct.isEmpty() && entry.held.isEmpty()) { result[owner] = entry }
        if (edge.target == owner) { entry.direct.add(id) } else { entry.held.add(id) }
    }
    return result
}

// Ends owned by the group itself settle on the same side as the local
// relationship. Order them by the already placed lanes in that scope.
private func graphSettleCompoundEnds(state: GraphIndexedState, scope: Int64, boxes: Array<GraphNodeBox>,
    sources: Array<GraphPort>, targets: Array<GraphPort>, centerSingle: Bool): Unit {
    let ids = state.scopeEdges[scope]
    let direction = state.directions[scope]
    let horizontal = graphHorizontal(direction)
    for (ownerSlot in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
        let owner = state.children[ownerSlot]
        if (!state.nodes[owner].container) { continue }
        let box = boxes[owner]
        let size = if (horizontal) { box.height } else { box.width }
        if (size <= 28.0) { continue }
        for (forward in [true, false]) {
            let ends = ArrayList<GraphCompoundEnd>()
            for (local in 0..ids.size) {
                let id = ids[local]
                let edge = state.edges[id]
                if (edge.source == edge.target) { continue }
                let atSource = edge.source == owner
                if (!atSource && edge.target != owner) { continue }
                let peer = if (atSource) { edge.target } else { edge.source }
                if (state.isAncestor(owner, peer) || state.isAncestor(peer, owner)) { continue }
                if ((atSource != state.feedback[id]) != forward) { continue }
                let port = if (atSource) { sources[local] } else { targets[local] }
                if (!graphAutoPort(port.side)) { continue }
                let aim = state.labelGuides[id] ?? graphCenter(boxes[peer])
                ends.add(GraphCompoundEnd(local, if (horizontal) { aim.y } else { aim.x }))
            }
            if (ends.isEmpty() || (ends.size == 1 && !centerSingle)) { continue }
            sort(ends, lessThan: {a, b =>
                if (a.across == b.across) { a.local < b.local } else { a.across < b.across }
            })
            let last = Float64(ends.size - 1)
            let pitch = if (last > 0.0) { graphMin(18.0, (size - 28.0) / last) } else { 0.0 }
            let side = graphDirectionSide(direction, forward)
            for (i in 0..ends.size) {
                let local = ends[i].local
                let port = GraphPort(side, offset: 0.5 + (Float64(i) - last / 2.0) * pitch / size)
                if (state.edges[ids[local]].source == owner) {
                    sources[local] = port
                } else {
                    targets[local] = port
                }
            }
        }
    }
}

// Order each bank by the shared rank guides before distributing its ports.
private func graphSettleParallelPorts(state: GraphIndexedState, scope: Int64, boxes: Array<GraphNodeBox>,
    sources: Array<GraphPort>, targets: Array<GraphPort>): HashSet<Int64> {
    let banks = HashMap<Int64, HashMap<Int64, ArrayList<Int64>>>()
    let ids = state.scopeEdges[scope]
    for (local in 0..ids.size) {
        let id = ids[local]
        let edge = state.edges[id]
        if (edge.source == edge.target || state.feedback[id] || state.guides[id].isEmpty() ||
            state.nodes[edge.source].container || state.nodes[edge.target].container ||
            !graphAutoPort(sources[local].side) || !graphAutoPort(targets[local].side)) {
            continue
        }
        let targetsBySource = banks.get(edge.source).getOrDefault({=> HashMap<Int64, ArrayList<Int64>>()})
        let bank = targetsBySource.get(edge.target).getOrDefault({=> ArrayList<Int64>()})
        if (bank.isEmpty()) { targetsBySource[edge.target] = bank }
        banks[edge.source] = targetsBySource
        bank.add(local)
    }
    let settled = HashSet<Int64>()
    let direction = state.directions[scope]
    let horizontal = graphHorizontal(direction)
    for ((source, neighbors) in banks) {
        for ((target, bank) in neighbors) {
            if (bank.size < 2) { continue }
            for (atSource in [true, false]) {
                sort(bank, lessThan: {a, b =>
                    let left = state.guides[ids[a]]
                    let right = state.guides[ids[b]]
                    let p = left[if (atSource) { 0 } else { left.size - 1 }]
                    let q = right[if (atSource) { 0 } else { right.size - 1 }]
                    let x = if (horizontal) { p.y } else { p.x }
                    let y = if (horizontal) { q.y } else { q.x }
                    if (x == y) { a < b } else { x < y }
                })
                let box = boxes[if (atSource) { source } else { target }]
                let size = if (horizontal) { box.height } else { box.width }
                let span = graphMax(0.0, size - 24.0)
                let last = Float64(bank.size - 1)
                let pitch = graphMin(if (horizontal) { 20.0 } else { 24.0 }, span / last)
                let ports = if (atSource) { sources } else { targets }
                let side = graphDirectionSide(direction, atSource)
                for (i in 0..bank.size) {
                    let local = bank[i]
                    let offset = if (size > 0.0) { (Float64(i) - last / 2.0) * pitch / size } else { 0.0 }
                    ports[local] = GraphPort(side, offset: 0.5 + offset)
                    settled.add(ids[local])
                }
            }
        }
    }
    return settled
}

// Forks, joins and namespace links share physical sides. A flat bank
// also centers the solitary endpoint at the other end of each branch.
private func graphSettleOrderedSidePorts(state: GraphIndexedState, scope: Int64, boxes: Array<GraphNodeBox>,
    sources: Array<GraphPort>, targets: Array<GraphPort>): HashSet<Int64> {
    let ids = state.scopeEdges[scope]
    let flat = scope == state.root && ids.iterator().all({id =>
        let edge = state.edges[id]
        state.parents[edge.source] == scope && state.parents[edge.target] == scope
    })
    let fans = HashSet<Int64>()
    let direction = state.directions[scope]
    let horizontal = graphHorizontal(direction)
    for (atSource in [true, false]) {
        let ports = if (atSource) { sources } else { targets }
        let byOwner = HashMap<Int64, ArrayList<Int64>>()
        for (local in 0..ids.size) {
            let id = ids[local]
            let edge = state.edges[id]
            let owner = if (atSource) { edge.source } else { edge.target }
            let sameGroup = state.parents[edge.source] == state.parents[edge.target]
            let fan = flat && sameGroup &&
                (state.outOffsets[edge.source + 1] - state.outOffsets[edge.source] > 1 ||
                state.inOffsets[edge.target + 1] - state.inOffsets[edge.target] > 1)
            if ((sameGroup && !fan) || state.feedback[id] || state.nodes[owner].container ||
                !graphAutoPort(ports[local].side) ||
                state.isAncestor(edge.source, edge.target) || state.isAncestor(edge.target, edge.source)) {
                continue
            }
            if (fan) { fans.add(id) }
            let ends = byOwner.get(owner).getOrDefault({=> ArrayList<Int64>()})
            if (ends.isEmpty()) { byOwner[owner] = ends }
            ends.add(local)
        }
        let peerAcross = {local: Int64 =>
            let edge = state.edges[ids[local]]
            let peer = boxes[if (atSource) { edge.target } else { edge.source }]
            if (horizontal) { peer.y + peer.height / 2.0 } else { peer.x + peer.width / 2.0 }
        }
        for ((owner, ends) in byOwner) {
            sort(ends, lessThan: {a, b =>
                let left = peerAcross(a)
                let right = peerAcross(b)
                if (left == right) { a < b } else { left < right }
            })
            let size = if (horizontal) { boxes[owner].height } else { boxes[owner].width }
            let last = Float64(ends.size - 1)
            let nominal = if (horizontal) { 20.0 } else { 24.0 }
            let step = if (last > 0.0) { graphMin(nominal, graphMax(0.0, size - 24.0) / last) } else { 0.0 }
            let side = graphDirectionSide(direction, atSource)
            for (i in 0..ends.size) {
                let offset = if (size > 0.0) { (Float64(i) - last / 2.0) * step / size } else { 0.0 }
                ports[ends[i]] = GraphPort(side, offset: 0.5 + offset)
            }
        }
    }
    return fans
}

internal struct GraphObstacle {
    GraphObstacle(internal let box: GraphNodeBox, internal let owner: Int64, internal let header: Bool,
        internal let edgeOwner!: Int64 = -1, internal let labelOnly!: Bool = false) {}
}

// Dual sorted x/y boundaries and prefix far extents prune the tighter query range.
// All queries use indices and the preorder ancestor intervals, never source IDs.
internal class GraphObstacleIndex {
    internal let state: GraphIndexedState
    internal let boxes: ArrayList<GraphObstacle>
    internal let order: ArrayList<Int64>
    internal let prefixRight: ArrayList<Float64>
    internal let orderY: ArrayList<Int64>
    internal let prefixBottom: ArrayList<Float64>

    GraphObstacleIndex(state: GraphIndexedState, scope: Int64, positions: Array<GraphNodeBox>) {
        this.state = state
        this.boxes = ArrayList<GraphObstacle>()
        this.order = ArrayList<Int64>()
        this.prefixRight = ArrayList<Float64>()
        this.orderY = ArrayList<Int64>()
        this.prefixBottom = ArrayList<Float64>()
        for (i in state.tin[scope]..state.tout[scope]) {
            let node = state.preorder[i]
            if (node == scope) {
                continue
            }
            boxes.add(GraphObstacle(positions[node], node, false))
            if (state.nodes[node].container && state.nodes[node].headerHeight > 0.0) {
                let box = positions[node]
                boxes.add(GraphObstacle(GraphNodeBox(box.x, box.y, box.width, state.nodes[node].headerHeight), node,
                    true))
            }
        }
        // Completed child domains are rigid. Their labels and line corridors
        // remain obstacles/reservations when a cross-boundary edge is routed.
        for (at in state.tin[scope]..state.tout[scope]) {
            let childScope = state.preorder[at]
            if (childScope == scope || !state.nodes[childScope].container) {
                continue
            }
            let origin = positions[childScope]
            for (edgeIndex in state.scopeEdges[childScope]) {
                let route = state.localRoutes[edgeIndex]
                let edge = state.edges[edgeIndex]
                let centers = [route.labelCenter, route.sourceLabelCenter, route.targetLabelCenter]
                let widths = [edge.labelWidth, edge.sourceLabelWidth, edge.targetLabelWidth]
                let heights = [edge.labelHeight, edge.sourceLabelHeight, edge.targetLabelHeight]
                for (j in 0..3) {
                    if (let Some(point) <- centers[j]) {
                        addLabel(graphLabelBox(GraphPoint(point.x + origin.x, point.y + origin.y), widths[j], heights[j]),
                            edgeIndex)
                    }
                }
                for (j in 1..route.points.size) {
                    addStub(graphTranslatePoint(route.points[j - 1], origin.x, origin.y),
                        graphTranslatePoint(route.points[j], origin.x, origin.y))
                }
            }
        }
        rebuildIndex()
    }

    internal func rebuildIndex(): Unit {
        order.clear();
        orderY.clear()
        for (i in 0..boxes.size) {
            if (!boxes[i].labelOnly) {
                order.add(i);
                orderY.add(i)
            }
        }
        sort(order, lessThan: {a, b => boxes[a].box.x < boxes[b].box.x})
        sort(orderY, lessThan: {a, b => boxes[a].box.y < boxes[b].box.y})
        rebuildPrefix()
    }

    internal func rebuildPrefix(): Unit {
        prefixRight.clear()
        var right = -1.0e308
        for (i in order) {
            right = graphMax(right, boxes[i].box.x + boxes[i].box.width)
            prefixRight.add(right)
        }
        prefixBottom.clear()
        var bottom = -1.0e308
        for (i in orderY) {
            bottom = graphMax(bottom, boxes[i].box.y + boxes[i].box.height)
            prefixBottom.add(bottom)
        }
    }

    internal func addLabel(box: GraphNodeBox, edge: Int64): Unit {
        boxes.add(GraphObstacle(box, -1, false, edgeOwner: edge))
    }

    internal func addStub(a: GraphPoint, b: GraphPoint): Unit {
        let box = GraphNodeBox(graphMin(a.x, b.x) - 1.0, graphMin(a.y, b.y) - 1.0, graphAbs(a.x - b.x) + 2.0,
            graphAbs(a.y - b.y) + 2.0)
        // Label reservation only: line crossings remain legal and are handled
        // by hops, so these corridors do not pollute the routing range index.
        boxes.add(GraphObstacle(box, -2, false, labelOnly: true))
    }

    internal func ignored(obstacle: GraphObstacle, edge: Int64): Bool {
        if (obstacle.labelOnly || obstacle.edgeOwner == edge) {
            return true
        }
        if (obstacle.owner < 0) {
            return false
        }
        let input = state.edges[edge]
        if (obstacle.header) {
            return false
        }
        return state.nodes[obstacle.owner].container && (state.isAncestor(obstacle.owner, input.source) ||
            state.isAncestor(obstacle.owner, input.target))
    }

    internal func startBound(maximum: Float64, vertical: Bool): Int64 {
        let indices = if (vertical) {
            orderY
        } else {
            order
        }
        var low: Int64 = 0
        var high = indices.size
        while (low < high) {
            let middle = low + (high - low) / 2
            let box = boxes[indices[middle]].box
            let start = if (vertical) {
                box.y
            } else {
                box.x
            }
            if (start < maximum) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }

    internal func prefixBound(minimum: Float64, vertical: Bool): Int64 {
        let extents = if (vertical) {
            prefixBottom
        } else {
            prefixRight
        }
        var low: Int64 = 0
        var high = extents.size
        while (low < high) {
            let middle = low + (high - low) / 2
            if (extents[middle] <= minimum) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }

    internal func firstHit(a: GraphPoint, b: GraphPoint, edge: Int64, clearance: Float64,
        corridor!: Bool = false, throughGroupTitle!: Bool = false): Int64 {
        state.obstacleQueries++
        let left = graphMin(a.x, b.x) - clearance
        let right = graphMax(a.x, b.x) + clearance
        let top = graphMin(a.y, b.y) - clearance
        let bottom = graphMax(a.y, b.y) + clearance
        let xHigh = startBound(right, false)
        let xLow = prefixBound(left, false)
        let yHigh = startBound(bottom, true)
        let yLow = prefixBound(top, true)
        let xCost = if (xHigh > xLow) {
            xHigh - xLow
        } else {
            0
        }
        let yCost = if (yHigh > yLow) {
            yHigh - yLow
        } else {
            0
        }
        let vertical = yCost < xCost
        let indices = if (vertical) {
            orderY
        } else {
            order
        }
        let low = if (vertical) {
            yLow
        } else {
            xLow
        }
        var at = if (vertical) {
            yHigh
        } else {
            xHigh
        }
        while (at > low) {
            at--
            let obstacle = boxes[indices[at]]
            if (ignored(obstacle, edge)) {
                continue
            }
            let box = obstacle.box
            if (throughGroupTitle && obstacle.header && graphAbs(a.x - b.x) < 0.01 &&
                (state.isAncestor(obstacle.owner, state.edges[edge].source) ||
                 state.isAncestor(obstacle.owner, state.edges[edge].target))) {
                let owner = state.nodes[obstacle.owner]
                // Compact titles use the side inset (padding - 6) and a
                // four-pixel exclusion area around the painted text.
                let room = if (state.options.orderContainersByMembers) { graphMax(0.0, owner.padding - 6.0) + 4.0 }
                    else { 20.0 }
                let leftRoom = graphMin(a.x, b.x) - box.x
                let rightRoom = box.x + box.width - graphMax(a.x, b.x)
                if (graphMax(leftRoom, rightRoom) >= owner.headerWidth + room) { continue }
            }
            if (box.x >= right || box.x + box.width <= left || box.y >= bottom || box.y + box.height <= top) {
                continue
            }
            if (corridor) {
                return indices[at]
            }
            if (a.x == b.x) {
                if (a.x > box.x - clearance && a.x < box.x + box.width + clearance && graphMax(a.y, b.y) > box.y -
                    clearance && graphMin(a.y, b.y) < box.y + box.height + clearance) {
                    return indices[at]
                }
            } else if (a.y == b.y) {
                if (a.y > box.y - clearance && a.y < box.y + box.height + clearance && graphMax(a.x, b.x) > box.x -
                    clearance && graphMin(a.x, b.x) < box.x + box.width + clearance) {
                    return indices[at]
                }
            } else {
                // Exact open-interior slab intersection. The sorted AABB is
                // only a broad phase: a diagonal may miss a rectangle corner.
                var near = 0.0
                var far = 1.0
                let dx = b.x - a.x
                let dy = b.y - a.y
                let x1 = (box.x - clearance - a.x) / dx
                let x2 = (box.x + box.width + clearance - a.x) / dx
                near = graphMax(near, graphMin(x1, x2))
                far = graphMin(far, graphMax(x1, x2))
                let y1 = (box.y - clearance - a.y) / dy
                let y2 = (box.y + box.height + clearance - a.y) / dy
                near = graphMax(near, graphMin(y1, y2))
                far = graphMin(far, graphMax(y1, y2))
                if (near < far) {
                    return indices[at]
                }
            }
        }
        return -1
    }

    internal func labelFree(box: GraphNodeBox, edge: Int64): Bool {
        for (obstacle in boxes) {
            if (obstacle.owner >= 0 && !obstacle.header && state.nodes[obstacle.owner].container) {
                let input = state.edges[edge]
                if (state.isAncestor(obstacle.owner, input.source) || state.isAncestor(obstacle.owner, input.target)) {
                    continue
                }
            }
            if (graphBoxesOverlap(box, obstacle.box, clearance: 1.0)) {
                return false
            }
        }
        return true
    }
}

internal func graphContainerPort(node: GraphNode, height: Float64): GraphPort {
    return GraphPort(GraphSide.Left, offset: graphMin(1.0, 0.5 + node.headerHeight / (2.0 * graphMax(1.0, height))))
}

internal func graphDirectionSide(direction: GraphDirection, outgoing: Bool): GraphSide {
    match (direction) {
        case GraphDirection.TB =>
            if (outgoing) {
                GraphSide.Bottom
            } else {
                GraphSide.Top
            }
        case GraphDirection.BT =>
            if (outgoing) {
                GraphSide.Top
            } else {
                GraphSide.Bottom
            }
        case GraphDirection.LR =>
            if (outgoing) {
                GraphSide.Right
            } else {
                GraphSide.Left
            }
        case GraphDirection.RL =>
            if (outgoing) {
                GraphSide.Left
            } else {
                GraphSide.Right
            }
    }
}

internal func graphAutoPort(side: GraphSide): Bool {
    match (side) {
        case GraphSide.Auto => true
        case _ => false
    }
}

internal func graphPointEqual(a: GraphPoint, b: GraphPoint): Bool {
    return graphAbs(a.x - b.x) < 1.0e-8 && graphAbs(a.y - b.y) < 1.0e-8
}

internal func graphAppendPoint(points: ArrayList<GraphPoint>, point: GraphPoint): Unit {
    if (points.isEmpty() || !graphPointEqual(points[points.size - 1], point)) {
        points.add(point)
    }
}

internal func graphCompactPoints(points: ArrayList<GraphPoint>, straighten: Bool,
    removeRetraces!: Bool = false): Array<GraphPoint> {
    let result = ArrayList<GraphPoint>()
    for (point in points) {
        if (!result.isEmpty() && graphPointEqual(result[result.size - 1], point)) {
            continue
        }
        while (straighten && result.size >= 2) {
            let a = result[result.size - 2]
            let b = result[result.size - 1]
            // A shortcut along the same line stays within the two already
            // routed segments, even when the intermediate point overshoots.
            if ((a.x == b.x && b.x == point.x && (removeRetraces || (b.y - a.y) * (point.y - b.y) >= 0.0)) ||
                (a.y == b.y && b.y == point.y && (removeRetraces || (b.x - a.x) * (point.x - b.x) >= 0.0))) {
                result.remove(at: result.size - 1)
            } else {
                break
            }
        }
        graphAppendPoint(result, point)
    }
    return result.toArray()
}

internal func graphElbow(index: GraphObstacleIndex, a: GraphPoint, b: GraphPoint, edge: Int64, clearance: Float64): ?GraphPoint {
    let horizontal = GraphPoint(b.x, a.y)
    if (index.firstHit(a, horizontal, edge, clearance) < 0 && index.firstHit(horizontal, b, edge, clearance) < 0) {
        return Some(horizontal)
    }
    let vertical = GraphPoint(a.x, b.y)
    if (index.firstHit(a, vertical, edge, clearance) < 0 && index.firstHit(vertical, b, edge, clearance) < 0) {
        return Some(vertical)
    }
    return None
}

// Rectilinear visibility through obstacle corners. Adjacency is computed lazily;
// there is no retained NxN visibility matrix or arbitrary graph-size cutoff.
internal func graphVisiblePath(index: GraphObstacleIndex, start: GraphPoint, finish: GraphPoint, edge: Int64,
    clearance: Float64): Array<GraphPoint> {
    if (let Some(elbow) <- graphElbow(index, start, finish, edge, clearance)) {
        let result = ArrayList<GraphPoint>()
        graphAppendPoint(result, start);
        graphAppendPoint(result, elbow);
        graphAppendPoint(result, finish)
        return result.toArray()
    }
    let vertices = ArrayList<GraphPoint>()
    vertices.add(start);
    vertices.add(finish)
    for (obstacle in index.boxes) {
        if (index.ignored(obstacle, edge)) {
            continue
        }
        let b = obstacle.box
        vertices.add(GraphPoint(b.x - clearance, b.y - clearance))
        vertices.add(GraphPoint(b.x + b.width + clearance, b.y - clearance))
        vertices.add(GraphPoint(b.x - clearance, b.y + b.height + clearance))
        vertices.add(GraphPoint(b.x + b.width + clearance, b.y + b.height + clearance))
    }
    let distance = Array<Float64>(vertices.size, repeat: 1.0e308)
    let previous = Array<Int64>(vertices.size, repeat: -1)
    let turns = Array<GraphPoint>(vertices.size, {_ => start})
    let visited = Array<Bool>(vertices.size, repeat: false)
    distance[0] = 0.0
    for (_ in 0..vertices.size) {
        var best: Int64 = -1
        for (i in 0..vertices.size) {
            if (!visited[i] && (best < 0 || distance[i] < distance[best])) {
                best = i
            }
        }
        if (best < 0 || distance[best] == 1.0e308) {
            break
        }
        visited[best] = true
        if (best == 1) {
            break
        }
        for (i in 0..vertices.size) {
            if (visited[i]) {
                continue
            }
            let candidate = distance[best] + graphAbs(vertices[best].x - vertices[i].x) + graphAbs(
                vertices[best].y - vertices[i].y)
            if (candidate >= distance[i]) {
                continue
            }
            if (let Some(elbow) <- graphElbow(index, vertices[best], vertices[i], edge, clearance)) {
                distance[i] = candidate
                previous[i] = best
                turns[i] = elbow
            }
        }
    }
    if (previous[1] < 0) {
        index
            .state
            .diagnostics
            .add(
                graphDiagnostic("graph-route-blocked",
                    "Edge ${edge} has no free orthogonal route between its required ports."))
        return [start, finish]
    }
    let reversed = ArrayList<Int64>()
    var current: Int64 = 1
    while (current != 0) {
        reversed.add(current);
        current = previous[current]
    }
    let result = ArrayList<GraphPoint>()
    result.add(start)
    var at = reversed.size
    while (at > 0) {
        at--
        let node = reversed[at]
        graphAppendPoint(result, turns[node]);
        graphAppendPoint(result, vertices[node])
    }
    return result.toArray()
}

internal func graphScopeBoxes(state: GraphIndexedState, scope: Int64): Array<GraphNodeBox> {
    let result = state.scopeBoxes
    for (i in state.tin[scope]..state.tout[scope]) {
        let node = state.preorder[i]
        if (node == scope) {
            continue
        }
        let parent = state.parents[node]
        let parentBox = if (parent == scope) {
            GraphNodeBox(0.0, 0.0, 0.0, 0.0)
        } else {
            result[parent]
        }
        result[node] = GraphNodeBox(parentBox.x + state.xs[node], parentBox.y + state.ys[node], state.widths[node],
            state.heights[node])
    }
    if (scope < state.root) {
        result[scope] = GraphNodeBox(0.0, 0.0, state.widths[scope], state.heights[scope])
    }
    return result
}

internal func graphCenter(box: GraphNodeBox): GraphPoint {
    return GraphPoint(box.x + box.width / 2.0, box.y + box.height / 2.0)
}

internal func graphLabelBox(center: GraphPoint, width: Float64, height: Float64): GraphNodeBox {
    return GraphNodeBox(center.x - width / 2.0, center.y - height / 2.0, width, height)
}

internal func graphPlaceLabel(index: GraphObstacleIndex, preferred: GraphPoint, width: Float64, height: Float64,
    edge: Int64, gap: Float64): ?GraphPoint {
    if (width <= 0.0 || height <= 0.0) {
        return None
    }
    let candidates = [preferred, GraphPoint(preferred.x, preferred.y - height - gap),
        GraphPoint(preferred.x, preferred.y + height + gap), GraphPoint(preferred.x + width + gap, preferred.y),
        GraphPoint(preferred.x - width - gap, preferred.y)]
    for (point in candidates) {
        let box = graphLabelBox(point, width, height)
        if (index.labelFree(box, edge)) {
            index.addLabel(box, edge);
            return Some(point)
        }
    }
    var right = preferred.x
    for (obstacle in index.boxes) {
        right = graphMax(right, obstacle.box.x + obstacle.box.width)
    }
    let point = GraphPoint(right + gap + width / 2.0, preferred.y)
    index.addLabel(graphLabelBox(point, width, height), edge)
    return Some(point)
}

internal func graphOutward(box: GraphNodeBox, point: GraphPoint, distance: Float64, inward: Bool,
    side!: GraphSide = GraphSide.Auto): GraphPoint {
    match (side) {
        case GraphSide.Top => return GraphPoint(point.x, if (inward) {
            point.y + distance
        } else {
            box.y - distance
        })
        case GraphSide.Bottom => return GraphPoint(point.x, if (inward) {
            point.y - distance
        } else {
            box.y + box.height + distance
        })
        case GraphSide.Left => return GraphPoint(if (inward) {
            point.x + distance
        } else {
            box.x - distance
        }, point.y)
        case GraphSide.Right => return GraphPoint(if (inward) {
            point.x - distance
        } else {
            box.x + box.width + distance
        }, point.y)
        case _ => ()
    }
    let center = graphCenter(box)
    let dx = point.x - center.x
    let dy = point.y - center.y
    if (graphAbs(dx) / graphMax(1.0, box.width) >= graphAbs(dy) / graphMax(1.0, box.height)) {
        if (inward) {
            return GraphPoint(point.x + (if (dx < 0.0) {
                distance
            } else {
                -distance
            }), point.y)
        }
        return GraphPoint(if (dx < 0.0) {
            box.x - distance
        } else {
            box.x + box.width + distance
        }, point.y)
    }
    if (inward) {
        return GraphPoint(point.x, point.y + (if (dy < 0.0) {
            distance
        } else {
            -distance
        }))
    }
    return GraphPoint(point.x, if (dy < 0.0) {
        box.y - distance
    } else {
        box.y + box.height + distance
    })
}

// Parallel compound links use one rank-guided order on both facing sides.
private func graphSharesCompoundPortBank(state: GraphIndexedState, scope: Int64): Bool {
    return state.algorithms[scope] == "elk" && state.options.orderedRelationPorts &&
        state.options.spreadSidePortsFirst && state.options.compoundPortSpacing > 0.0
}

// Numeric side settling on the existing route graph. None preserves the
// pre-existing automatic port policy; explicit ports always take precedence.
internal func graphSlidingPorts(state: GraphIndexedState, scope: Int64, boxes: Array<GraphNodeBox>): (Array<GraphPort>,
    Array<GraphPort>) {
    let ids = state.scopeEdges[scope]
    let source = Array<GraphPort>(ids.size, {i => state.edges[ids[i]].sourcePort})
    let target = Array<GraphPort>(ids.size, {i => state.edges[ids[i]].targetPort})
    let horizontal = graphHorizontal(state.directions[scope])
    let compoundBank = graphUsesProjectedCompoundBank(state, scope) || graphSharesCompoundPortBank(state, scope)
    let localByEdge = Array<Int64>(state.edges.size, repeat: -1)
    let owners = ArrayList<Int64>();
    let seenOwners = HashSet<Int64>()
    let freeForward = Array<Int64>(state.nodes.size, repeat: 0)
    let freeBackward = Array<Int64>(state.nodes.size, repeat: 0)
    for (i in 0..ids.size) {
        localByEdge[ids[i]] = i
        let edge = state.edges[ids[i]]
        if (edge.source == edge.target) {
            continue
        }
        for (atSource in [true, false]) {
            let v = if (atSource) {
                edge.source
            } else {
                edge.target
            }
            if (!seenOwners.contains(v)) {
                seenOwners.add(v);
                owners.add(v)
            }
            let port = if (atSource) {
                edge.sourcePort
            } else {
                edge.targetPort
            }
            if (!graphAutoPort(port.side)) {
                continue
            }
            let forward = if (atSource) {
                !state.feedback[ids[i]]
            } else {
                state.feedback[ids[i]]
            }
            if (forward) {
                freeForward[v]++
            } else {
                freeBackward[v]++
            }
        }
    }
    let sourceOffsets = Array<Float64>(ids.size, repeat: 0.0)
    let targetOffsets = Array<Float64>(ids.size, repeat: 0.0)
    let wants = Array<Float64>(ids.size * 2, repeat: 0.0)
    let keys = Array<Float64>(ids.size * 2, repeat: 0.0)
    let spreadFirst = state.options.spreadSidePortsFirst
    let passes = if (spreadFirst) { 7 } else { 6 }
    for (pass in 0..passes) {
        let seed = spreadFirst && pass == 0
        var moved = false
        for (v in owners) {
            let box = boxes[v]
            let size = if (horizontal) {
                box.height
            } else {
                box.width
            }
            let sideSpan = graphCompoundSideSpan(state, compoundBank, v, size)
            if (sideSpan.isNone()) { continue }
            let middle = if (horizontal) {
                box.y + size / 2.0
            } else {
                box.x + size / 2.0
            }
            let span = graphMin(size, sideSpan.getOrThrow())
            // End membership is physical side, not authored source/target:
            // a feedback arrival and forward departure may share one side.
            for (forwardSide in [false, true]) {
                let ends = ArrayList<Int64>()
                for (atSource in [true, false]) {
                    let first = if (atSource) {
                        state.outOffsets[v]
                    } else {
                        state.inOffsets[v]
                    }
                    let last = if (atSource) {
                        state.outOffsets[v + 1]
                    } else {
                        state.inOffsets[v + 1]
                    }
                    for (slot in first..last) {
                        let edgeIndex = if (atSource) {
                            state.outEdges[slot]
                        } else {
                            state.inEdges[slot]
                        }
                        let i = localByEdge[edgeIndex]
                        if (i < 0) {
                            continue
                        }
                        let edge = state.edges[edgeIndex]
                        if (edge.source == edge.target) {
                            continue
                        }
                        let forward = if (atSource) {
                            !state.feedback[edgeIndex]
                        } else {
                            state.feedback[edgeIndex]
                        }
                        let port = if (atSource) {
                            edge.sourcePort
                        } else {
                            edge.targetPort
                        }
                        if (forward != forwardSide || !graphAutoPort(port.side)) {
                            continue
                        }
                        let key = i * 2 + if (atSource) {
                            0
                        } else {
                            1
                        }
                        ends.add(key)
                        let other = if (atSource) {
                            edge.target
                        } else {
                            edge.source
                        }
                        let otherBox = boxes[other]
                        let otherSize = if (horizontal) {
                            otherBox.height
                        } else {
                            otherBox.width
                        }
                        let otherMiddle = if (horizontal) {
                            otherBox.y + otherSize / 2.0
                        } else {
                            otherBox.x + otherSize / 2.0
                        }
                        let guides = state.guides[edgeIndex]
                        let point = if (!guides.isEmpty()) {
                            let guide = guides[if (atSource) {
                                    0
                                } else {
                                    guides.size - 1
                                }]
                            if (horizontal) {
                                guide.y
                            } else {
                                guide.x
                            }
                        } else {
                            otherMiddle + if (atSource) {
                                targetOffsets[i]
                            } else {
                                sourceOffsets[i]
                            }
                        }
                        if (pass == 0) {
                            keys[key] = if (seed && guides.isEmpty()) { otherMiddle } else { point }
                        }
                        let otherForward = !forwardSide
                        let otherCount = if (otherForward) {
                            freeForward[other]
                        } else {
                            freeBackward[other]
                        }
                        let otherSpan = if (guides.isEmpty() && otherCount >= 2) {
                            graphMin(otherSize, graphCompoundSideSpan(state, compoundBank, other, otherSize) ?? 0.0)
                        } else {
                            0.0
                        }
                        let otherAim = if (otherSpan > 0.0) {
                            otherMiddle
                        } else {
                            point
                        }
                        let low = graphMax(middle - span / 2.0, otherAim - otherSpan / 2.0)
                        let high = graphMin(middle + span / 2.0, otherAim + otherSpan / 2.0)
                        wants[key] = if ((!spreadFirst || pass > 1) && graphAbs(point - middle) <= span / 2.0 + 0.5) {
                            graphMax(-span / 2.0, graphMin(span / 2.0, point - middle))
                        } else if (low > high + 0.5) {
                            let lean = graphMax(0.0, span / 2.0 - 40.0)
                            graphMax(-lean, graphMin(lean, point - middle))
                        } else if (span + otherSpan > 0.0) {
                            graphMax(low, graphMin(high, (middle * otherSpan + otherAim * span) / (otherSpan + span))) -
                                middle
                        } else {
                            0.0
                        }
                    }
                }
                if (ends.isEmpty()) {
                    continue
                }
                sort(ends, lessThan: {
                    a, b => if (keys[a] == keys[b]) {
                        a < b
                    } else {
                        keys[a] < keys[b]
                    }
                })
                // Where a return enters the forward-facing side of its
                // destination, distribute the ends around that face's center
                // in lane order, as ER does after placing the ranks.
                let centerReturn = graphDefersFeedbackPortSpread(state, scope) && ends.size > 1 && size > 28.0
                let room = Array<Float64>(ends.size, repeat: 0.0)
                var total = Float64(ends.size - 1)
                for (j in 1..ends.size) {
                    room[j] = 1.0
                }
                if (!centerReturn && total > 0.0 && span / total < 8.0) {
                    total = 0.0
                    for (j in 1..ends.size) {
                        room[j] = if (ends[j] % 2 == 0 && ends[j - 1] % 2 == 0) {
                            0.5
                        } else {
                            1.0
                        }
                        total += room[j]
                    }
                }
                if (!centerReturn && total > 0.0 && span / total < 8.0) {
                    total = 0.0
                    for (j in 1..ends.size) {
                        room[j] = if (ends[j] % 2 == ends[j - 1] % 2) {
                            0.0
                        } else {
                            1.0
                        };
                        total += room[j]
                    }
                }
                let pitch = if (centerReturn) {
                    graphMin(18.0, graphMin(span, size - 28.0) / total)
                } else if (total > 0.0) {
                    graphMin(16.0, span / total)
                } else {
                    0.0
                }
                for (j in 1..ends.size) {
                    room[j] *= pitch
                }
                let sums = ArrayList<Float64>();
                let counts = ArrayList<Int64>()
                var before = 0.0
                for (j in 0..ends.size) {
                    before += room[j]
                    sums.add((if (centerReturn) {
                        (Float64(j) - total / 2.0) * pitch
                    } else if (seed) {
                        before - total * pitch / 2.0
                    } else if (ends.size == 1) {
                        0.0
                    } else {
                        wants[ends[j]]
                    }) - before);
                    counts.add(1)
                    var together = j > 0 && room[j] == 0.0
                    while (sums.size > 1 && (together || sums[sums.size - 2] / Float64(counts[counts.size - 2]) >
                            sums[sums.size - 1] / Float64(counts[counts.size - 1]))) {
                        together = false
                        let last = sums.size - 1;
                        sums[last - 1] += sums[last]
                        counts[last - 1] += counts[last]
                        sums.remove(at: last);
                        counts.remove(at: last)
                    }
                }
                let low = -span / 2.0;
                let high = span / 2.0 - before
                var j: Int64 = 0;
                before = 0.0
                for (block in 0..sums.size) {
                    let mean = graphMax(low, graphMin(high, sums[block] / Float64(counts[block])))
                    for (_ in 0..counts[block]) {
                        before += room[j]
                        let offset = mean + before;
                        let key = ends[j];
                        let i = key / 2
                        let value = GraphPort(graphDirectionSide(state.directions[scope], forwardSide),
                            offset: if (size > 0.0) {
                                0.5 + offset / size
                            } else {
                                0.5
                            })
                        if (key % 2 == 0) {
                            moved = moved || graphAbs(sourceOffsets[i] - offset) > 0.01
                            sourceOffsets[i] = offset
                            source[i] = value
                        } else {
                            moved = moved || graphAbs(targetOffsets[i] - offset) > 0.01
                            targetOffsets[i] = offset
                            target[i] = value
                        }
                        j++
                    }
                }
            }
        }
        if (spreadFirst && !seed && !moved) { break }
    }
    // Flat Flowchart snap moves the already settled node/port blocks.
    // A second fit would undo the near-vertical wire that justified the move.
    if (!state.snappedFlowPorts.isEmpty()) {
        for (i in 0..ids.size) {
            if (let Some((start, stop)) <- state.snappedFlowPorts[ids[i]]) {
                source[i] = start
                target[i] = stop
            }
        }
    }
    return (source, target)
}

internal func graphUsesCurvedBank(state: GraphIndexedState, scope: Int64, edgeIndex: Int64): Bool {
    let edge = state.edges[edgeIndex]
    if (!(edge.curvedBank && state.algorithms[scope] == "elk" && !state.options.mergeEdges &&
        !state.feedback[edgeIndex] && state.parents[edge.source] == scope && state.parents[edge.target] == scope &&
        state.ranks[edge.target] == state.ranks[edge.source] + 1 && !state.nodes[edge.source].container &&
        !state.nodes[edge.target].container && (state.nodes[edge.source].sideSpan ?? 0.0) > 0.0 &&
        (state.nodes[edge.target].sideSpan ?? 0.0) > 0.0 && graphAutoPort(edge.sourcePort.side) &&
        graphAutoPort(edge.targetPort.side) && edge.labelWidth == 0.0 && edge.sourceLabelWidth == 0.0 &&
        edge.targetLabelWidth == 0.0)) {
        return false
    }
    for (at in state.outOffsets[edge.source]..state.outOffsets[edge.source + 1]) {
        let other = state.outEdges[at]
        if (other != edgeIndex && state.edges[other].target == edge.target) {
            return false
        }
    }
    return true
}

private func graphWideFanRoute(state: GraphIndexedState, scope: Int64, edgeIndex: Int64,
    index: GraphObstacleIndex, source: GraphPoint, target: GraphPoint): Array<GraphPoint> {
    if (state.fanTracks.isEmpty()) { return [] }
    if (let Some(track) <- state.fanTracks[edgeIndex]) {
        let direction = state.directions[scope]
        let from = graphAlong(source, direction)
        let to = graphAlong(target, direction)
        let level = if (track.fromSource) { from + track.distance } else { to - track.distance }
        if (level <= from || level >= to) { return [] }
        let (sourceCut, targetCut) = match (direction) {
            case GraphDirection.TB => (GraphPoint(source.x, level), GraphPoint(target.x, level))
            case GraphDirection.BT => (GraphPoint(source.x, -level), GraphPoint(target.x, -level))
            case GraphDirection.LR => (GraphPoint(level, source.y), GraphPoint(level, target.y))
            case GraphDirection.RL => (GraphPoint(-level, source.y), GraphPoint(-level, target.y))
        }
        let points = if (track.wide) { [source, sourceCut, targetCut, target] }
            else if (track.fromSource) { [source, sourceCut, target] }
            else { [source, targetCut, target] }
        for (i in 1..points.size) {
            if (index.firstHit(points[i - 1], points[i], edgeIndex, 0.0, corridor: true) >= 0) {
                return []
            }
        }
        return points
    }
    return []
}

// A feedback lane uses the outside of the rank crossed by the return
// edge. Keep a straight run across that rank and join it on either side.
private func graphFeedbackLane(state: GraphIndexedState, scope: Int64, edgeIndex: Int64,
    boxes: Array<GraphNodeBox>, index: GraphObstacleIndex, source: GraphPoint, target: GraphPoint): Array<GraphPoint> {
    if (state.options.alignRankToEdges || state.algorithms[scope] != "elk" || !state.feedback[edgeIndex] ||
        graphDirectionKey(state.directions[scope]) != "LR") { return [] }
    let edge = state.edges[edgeIndex]
    if (state.parents[edge.source] != scope || state.parents[edge.target] != scope) { return [] }
    var left = source.x
    var right = target.x
    let a = boxes[edge.source]
    let b = boxes[edge.target]
    // The label's virtual slot is the baseline of the return lane. Only
    // intermediate obstacles can push it farther out.
    var y = state.labelGuides[edgeIndex].map({point => point.y}) ?? graphMax(a.y + a.height, b.y + b.height)
    for (slot in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
        let node = state.children[slot]
        let box = boxes[node]
        if (box.x > target.x && box.x + box.width < source.x) {
            left = graphMin(left, box.x)
            right = graphMax(right, box.x + box.width)
            y = graphMax(y, box.y + box.height + 6.0)
        }
    }
    if (left >= right) { return [] }
    let points = [source, GraphPoint(right, y), GraphPoint(left, y), target]
    for (i in 1..points.size) {
        if (index.firstHit(points[i - 1], points[i], edgeIndex, 0.0, corridor: true) >= 0) { return [] }
    }
    return points
}

internal func graphRouteScope(state: GraphIndexedState, scope: Int64): Unit {
    // Consume once even for an empty scope; this never survives into the next
    // scope or the returned graph result/memo.
    let pendingBands = state.pendingBands
    state.pendingBands = None<GraphPendingBands>
    if (state.scopeEdges[scope].isEmpty()) {
        return
    }
    let boxes = graphScopeBoxes(state, scope)
    let count = state.scopeEdges[scope].size
    let hasEntryChannel = !state.entryChannels.isEmpty() &&
        state.scopeEdges[scope].iterator().any({edge => state.entryChannels[edge].isSome()})
    var markerRoomInGuides = false
    for (at in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
        if (state.nodes[state.children[at]].sideSpan.isSome()) {
            markerRoomInGuides = true
        }
    }
    let settledPorts = graphSlidingPorts(state, scope, boxes)
    let projected = graphUsesProjectedCompoundBank(state, scope)
    if (projected) {
        graphSnapProjectedCompoundBank(state, scope, boxes, settledPorts)
        graphScopeBoxes(state, scope)
    }
    let index = GraphObstacleIndex(state, scope, boxes)
    let heldFork = graphHeldCompoundForkEdge(state, scope)
    if (state.options.compoundPortSpacing > 0.0 && !projected && !graphSharesCompoundPortBank(state, scope)) {
        graphSettleCompoundEnds(state, scope, boxes, settledPorts[0], settledPorts[1], hasEntryChannel || heldFork >= 0)
    }
    let directCompoundEntries = HashSet<Int64>()
    if (heldFork >= 0) {
        for (id in state.scopeEdges[scope]) {
            if (id != heldFork) { directCompoundEntries.add(id) }
        }
    }
    let heldCompoundEntries = HashSet<Int64>()
    let mixedEntries = graphMixedCompoundEntries(state, scope)
    let flow = state.directions[scope]
    let sideways = graphHorizontal(flow)
    let leading = graphDirectionSide(flow, false)
    if (!state.incomingBorderPaths.isEmpty()) {
        for (local in 0..count) {
            let id = state.scopeEdges[scope][local]
            let edge = state.edges[id]
            if (!graphAutoPort(edge.targetPort.side)) { continue }
            let box = boxes[edge.target]
            if (box.width <= 0.0) { continue }
            let center = box.x + box.width / 2.0
            let span = graphMin(box.width, state.nodes[edge.target].sideSpan ?? 0.0)
            let pitch = graphMin(span, state.options.edgeSpacing) / 2.0
            for (slot in state.inOffsets[edge.target]..state.inOffsets[edge.target + 1]) {
                let borderEdge = state.inEdges[slot]
                if (let Some(path) <- state.incomingBorderPaths[borderEdge]) {
                    let owner = state.parents[edge.target]
                    let first = path[path.size - 1].x + (if (scope == owner) { 0.0 } else { boxes[owner].x })
                    let before = first < center
                    let offset = graphMax(0.0, pitch) * (if (before == (borderEdge == id)) { -1.0 } else { 1.0 })
                    settledPorts[1][local] = GraphPort(GraphSide.Top, offset: 0.5 + offset / box.width)
                    break
                }
            }
        }
    }
    for ((owner, entry) in mixedEntries) {
        if (entry.direct.size != 1 || entry.held.size != 1) { continue }
        let direct = entry.direct[0]
        let held = entry.held[0]
        let border = boxes[owner]
        let inner = graphCenter(boxes[state.edges[held].target])
        let directPeer = graphCenter(boxes[state.edges[direct].source])
        let heldPeer = graphCenter(boxes[state.edges[held].source])
        let start = if (sideways) { border.y } else { border.x }
        let size = if (sideways) { border.height } else { border.width }
        if (size <= 0.0) { continue }
        let localPoint = (if (sideways) { inner.y } else { inner.x }) - start
        let before = if (sideways) { directPeer.y < heldPeer.y } else { directPeer.x < heldPeer.x }
        let pitch = state.options.edgeSpacing
        let offset = graphMax(0.0, graphMin(size, localPoint + (if (before) { -pitch } else { pitch }))) / size
        for (i in 0..count) {
            let id = state.scopeEdges[scope][i]
            if (id != direct && id != held) { continue }
            if (graphAutoPort(settledPorts[0][i].side)) {
                settledPorts[0][i] = GraphPort(graphDirectionSide(flow, true))
            }
            settledPorts[1][i] = if (id == direct) { GraphPort(leading, offset: offset) } else { GraphPort(leading) }
        }
        directCompoundEntries.add(direct)
        heldCompoundEntries.add(held)
    }
    let ordered = state.options.orderedRelationPorts && state.algorithms[scope] == "dagre"
    let orderedBanks = if (ordered) {
        graphSettleParallelPorts(state, scope, boxes, settledPorts[0], settledPorts[1])
    } else { HashSet<Int64>() }
    let orderedFans = if (ordered) {
        graphSettleOrderedSidePorts(state, scope, boxes, settledPorts[0], settledPorts[1])
    } else { HashSet<Int64>() }
    let parallels = Array<Int64>(count, repeat: 0)
    let sources = Array<GraphPoint>(count, {_ => GraphPoint(0.0, 0.0)})
    let targets = Array<GraphPoint>(count, {_ => GraphPoint(0.0, 0.0)})
    let starts = Array<GraphPoint>(count, {_ => GraphPoint(0.0, 0.0)})
    let finishes = Array<GraphPoint>(count, {_ => GraphPoint(0.0, 0.0)})
    let preferredLabels = Array<GraphPoint>(count, {_ => GraphPoint(0.0, 0.0)})
    let chains = Array<ArrayList<GraphPoint>>(count, {_ => ArrayList<GraphPoint>()})
    let middleLabels = Array<?GraphPoint>(count, {_ => None})
    let sourceLabels = Array<?GraphPoint>(count, {_ => None})
    let targetLabels = Array<?GraphPoint>(count, {_ => None})
    let clearance = graphMax(1.0, graphMin(state.options.edgeSpacing / 4.0, state.options.nodeSpacing / 4.0))
    for (local in 0..count) {
        let edgeIndex = state.scopeEdges[scope][local]
        let edge = state.edges[edgeIndex]
        let sourceBox = boxes[edge.source]
        let targetBox = boxes[edge.target]
        let sourceCenter = graphCenter(sourceBox)
        let targetCenter = graphCenter(targetBox)
        var parallel: Int64 = 0
        for (slot in state.outOffsets[edge.source]..state.outOffsets[edge.source + 1]) {
            let other = state.outEdges[slot]
            if (other >= edgeIndex) {
                break
            }
            if (state.edges[other].target == edge.target) {
                parallel++
            }
        }
        if (orderedBanks.contains(edgeIndex)) { parallel = 0 }
        parallels[local] = parallel
        let lane = state.options.edgeSpacing * Float64(parallel + 1)
        var sourcePort = settledPorts[0][local]
        var targetPort = settledPorts[1][local]
        let ancestorSource = edge.source != edge.target && state.isAncestor(edge.source, edge.target)
        let ancestorTarget = edge.source != edge.target && state.isAncestor(edge.target, edge.source)
        if (state.options.mergeEdges && !ancestorSource && graphAutoPort(sourcePort.side) &&
            state.outOffsets[edge.source + 1] - state.outOffsets[edge.source] > 1) {
            sourcePort = GraphPort(graphDirectionSide(state.directions[scope], true))
        }
        if (state.options.mergeEdges && !ancestorTarget && graphAutoPort(targetPort.side) &&
            state.inOffsets[edge.target + 1] - state.inOffsets[edge.target] > 1) {
            targetPort = GraphPort(graphDirectionSide(state.directions[scope], false))
        }
        if (ancestorSource && graphAutoPort(sourcePort.side)) {
            sourcePort = graphContainerPort(state.nodes[edge.source], sourceBox.height)
        }
        if (ancestorTarget && state.options.orientFeedbackEdges && graphAutoPort(targetPort.side)) {
            targetPort = graphContainerPort(state.nodes[edge.target], targetBox.height)
        }
        if (!state.boundaryPeerSources.isEmpty()) {
            if (graphAutoPort(edge.sourcePort.side)) { sourcePort = state.boundaryPeerSources[edgeIndex] ?? sourcePort }
            if (graphAutoPort(edge.targetPort.side)) { targetPort = state.boundaryPeerTargets[edgeIndex] ?? targetPort }
        }
        var sourceAim = targetCenter
        var targetAim = sourceCenter
        if (!state.options.mergeEdges) {
            if (graphHorizontal(state.directions[scope])) {
                sourceAim = GraphPoint(targetCenter.x, targetCenter.y + Float64(parallel) * state.options.edgeSpacing)
                targetAim = GraphPoint(sourceCenter.x, sourceCenter.y + Float64(parallel) * state.options.edgeSpacing)
            } else {
                sourceAim = GraphPoint(targetCenter.x + Float64(parallel) * state.options.edgeSpacing, targetCenter.y)
                targetAim = GraphPoint(sourceCenter.x + Float64(parallel) * state.options.edgeSpacing, sourceCenter.y)
            }
        }
        var source = graphPortPosition(sourceBox, state.nodes[edge.source].outline, sourcePort, sourceAim)
        var target = graphPortPosition(targetBox, state.nodes[edge.target].outline, targetPort, targetAim)
        var start = graphOutward(sourceBox, source, clearance * 2.0,
            ancestorSource && source.y >= sourceBox.y + state.nodes[edge.source].headerHeight, side: sourcePort.side)
        var finish = graphOutward(targetBox, target, clearance * 2.0,
            ancestorTarget && state.options.orientFeedbackEdges && target.y >= targetBox.y + state
                .nodes[edge
                    .target]
                .headerHeight, side: targetPort.side)
        let waypoints = chains[local]
        waypoints.add(start)
        var preferred = state.labelGuides[edgeIndex] ?? GraphPoint((source.x + target.x) / 2.0,
            (source.y + target.y) / 2.0)
        let headRoomApplied = !state.labelHeadRoomApplied.isEmpty() && state.labelHeadRoomApplied[edgeIndex]
        if (edge.targetClearance > 0.0 && edge.source != edge.target && (!markerRoomInGuides ||
            state.labelGuides[edgeIndex].isNone()) && !headRoomApplied) {
            let shift = edge.targetClearance / 2.0
            let reverse = if (state.feedback[edgeIndex]) {
                -1.0
            } else {
                1.0
            }
            preferred = match (state.directions[scope]) {
                case GraphDirection.TB => GraphPoint(preferred.x, preferred.y - shift * reverse)
                case GraphDirection.BT => GraphPoint(preferred.x, preferred.y + shift * reverse)
                case GraphDirection.LR => GraphPoint(preferred.x - shift * reverse, preferred.y)
                case GraphDirection.RL => GraphPoint(preferred.x + shift * reverse, preferred.y)
            }
        }
        if (edge.source == edge.target) {
            source = graphPortPosition(sourceBox, state.nodes[edge.source].outline,
                GraphPort(GraphSide.Right, offset: 0.3), targetCenter)
            target = graphPortPosition(sourceBox, state.nodes[edge.source].outline,
                GraphPort(GraphSide.Bottom, offset: 0.7), targetCenter)
            start = GraphPoint(sourceBox.x + sourceBox.width + lane, source.y)
            finish = GraphPoint(target.x, sourceBox.y + sourceBox.height + lane)
            waypoints.clear();
            waypoints.add(start)
            waypoints.add(GraphPoint(start.x, finish.y))
            preferred = GraphPoint(start.x + edge.labelWidth / 2.0 + edge.labelSpacing, (source.y + finish.y) / 2.0)
        }
        waypoints.add(finish)
        sources[local] = source
        targets[local] = target
        starts[local] = start
        finishes[local] = finish
        preferredLabels[local] = preferred
        chains[local] = waypoints
        index.addStub(source, start);
        index.addStub(target, finish)
    }
    let laneEdges = HashSet<Int64>()
    if (let Some(plan) <- pendingBands) {
        if (plan.scope == scope) {
            graphApplyPastLabels(state, plan, sources, targets)
            for (i in 0..plan.terminalLanes.size) {
                if (plan.terminalLanes[i].isSome() || plan.sourceLanes[i].isSome()) {
                    laneEdges.add(plan.graph.edges[i].original)
                }
            }
        }
    }
    // Endpoints are final before the band pass; build route chains only once
    // from the resulting guides. Stub reservations do not obstruct paths.
    for (local in 0..count) {
        let edgeIndex = state.scopeEdges[scope][local]
        let edge = state.edges[edgeIndex]
        if (edge.source == edge.target) {
            continue
        }
        let parallel = parallels[local]
        let waypoints = chains[local]
        waypoints.clear()
        waypoints.add(starts[local])
        for (point in state.guides[edgeIndex]) {
            let adjusted = GraphPoint(point.x + (if (state.options.mergeEdges) {
                0.0
            } else {
                Float64(parallel) * state.options.edgeSpacing
            }), point.y)
            if (index.firstHit(adjusted, adjusted, edgeIndex, clearance) < 0) {
                waypoints.add(adjusted)
            }
        }
        if (parallel > 0 && state.guides[edgeIndex].isEmpty()) {
            let sourceBox = boxes[edge.source];
            let targetBox = boxes[edge.target]
            let lane = state.options.edgeSpacing * Float64(parallel + 1)
            waypoints.add(
                GraphPoint(graphMax(sourceBox.x + sourceBox.width, targetBox.x + targetBox.width) + lane,
                    (starts[local].y + finishes[local].y) / 2.0))
            preferredLabels[local] = waypoints[waypoints.size - 1]
        }
        waypoints.add(finishes[local])
        chains[local] = waypoints
    }
    // Plan every label before any path, so an earlier edge cannot later be
    // hidden by another edge's label. Stub corridors also stay label-free.
    let feedbackLanes = Array<Array<GraphPoint>>(count, {_ => []})
    for (local in 0..count) {
        let edgeIndex = state.scopeEdges[scope][local]
        let edge = state.edges[edgeIndex]
        let lane = graphFeedbackLane(state, scope, edgeIndex, boxes, index, sources[local], targets[local])
        feedbackLanes[local] = lane
        let preferred = if (lane.isEmpty()) { preferredLabels[local] } else {
            GraphPoint(preferredLabels[local].x, lane[1].y)
        }
        let middle = graphPlaceLabel(index, preferred, edge.labelWidth, edge.labelHeight, edgeIndex,
            edge.labelSpacing)
        middleLabels[local] = middle
        if (let Some(label) <- middle) {
            let chain = chains[local]
            var at: Int64 = -1
            for (j in 1..chain.size - 1) {
                if (graphPointEqual(chain[j], preferredLabels[local])) {
                    at = j
                }
            }
            if (at >= 0) {
                chain[at] = label
            } else {
                chain.add(label, at: chain.size / 2)
            }
        }
        let start = starts[local];
        let finish = finishes[local]
        sourceLabels[local] = graphPlaceLabel(index,
            GraphPoint(start.x + edge.labelSpacing + edge.sourceLabelWidth / 2.0,
                start.y - edge.labelSpacing - edge.sourceLabelHeight / 2.0), edge.sourceLabelWidth,
            edge.sourceLabelHeight, edgeIndex, edge.labelSpacing)
        targetLabels[local] = graphPlaceLabel(index,
            GraphPoint(finish.x + edge.labelSpacing + edge.targetLabelWidth / 2.0,
                finish.y + edge.labelSpacing + edge.targetLabelHeight / 2.0), edge.targetLabelWidth,
            edge.targetLabelHeight, edgeIndex, edge.labelSpacing)
    }
    index.rebuildIndex()
    for (local in 0..count) {
        let edgeIndex = state.scopeEdges[scope][local]
        let edge = state.edges[edgeIndex]
        let source = sources[local]
        let target = targets[local]
        let feedbackLane = feedbackLanes[local]
        if (!feedbackLane.isEmpty()) {
            state.localRoutes[edgeIndex] = GraphRoute(feedbackLane, labelCenter: middleLabels[local],
                sourceLabelCenter: sourceLabels[local], targetLabelCenter: targetLabels[local], feedback: true)
            continue
        }
        let fan = graphWideFanRoute(state, scope, edgeIndex, index, source, target)
        if (!fan.isEmpty()) {
            state.localRoutes[edgeIndex] = GraphRoute(fan)
            continue
        }
        let assembled = graphComposeBoundaryPath(state, scope, edgeIndex, boxes, index, source, target)
        if (!assembled.isEmpty()) {
            state.localRoutes[edgeIndex] = GraphRoute(assembled, labelCenter: middleLabels[local],
                sourceLabelCenter: sourceLabels[local], targetLabelCenter: targetLabels[local], feedback: state.feedback[edgeIndex])
            continue
        }
        if (!state.incomingBorderPaths.isEmpty() && let Some(path) <- state.incomingBorderPaths[edgeIndex]) {
            let owner = boxes[state.parents[edge.target]]
            let points = ArrayList<GraphPoint>()
            graphAppendPoint(points, source)
            for (point in state.guides[edgeIndex]) {
                if (point.y > source.y && point.y < owner.y) { graphAppendPoint(points, point) }
            }
            for (point in path) {
                graphAppendPoint(points, GraphPoint(owner.x + point.x, owner.y + point.y))
            }
            graphAppendPoint(points, target)
            var clear = true
            for (j in 1..points.size) {
                if (index.firstHit(points[j - 1], points[j], edgeIndex, 0.0, throughGroupTitle: true) >= 0) {
                    clear = false
                    break
                }
            }
            if (clear) {
                state.localRoutes[edgeIndex] = GraphRoute(points.toArray(), labelCenter: middleLabels[local],
                    sourceLabelCenter: sourceLabels[local], targetLabelCenter: targetLabels[local])
                continue
            }
        }
        if (!state.entryChannels.isEmpty() && let Some(channel) <- state.entryChannels[edgeIndex]) {
            let child = boxes[state.parents[edge.target]]
            let x = child.x + channel.x
            let points = ArrayList<GraphPoint>()
            graphAppendPoint(points, source)
            for (point in state.guides[edgeIndex]) {
                if (point.y > source.y && point.y < child.y) { graphAppendPoint(points, point) }
            }
            graphAppendPoint(points, GraphPoint(x, child.y))
            graphAppendPoint(points, GraphPoint(x, child.y + channel.y))
            graphAppendPoint(points, target)
            var clear = true
            for (j in 1..points.size) {
                if (index.firstHit(points[j - 1], points[j], edgeIndex, 0.0, throughGroupTitle: true) >= 0) {
                    clear = false
                    break
                }
            }
            if (clear) {
                state.localRoutes[edgeIndex] = GraphRoute(points.toArray(), labelCenter: middleLabels[local])
                continue
            }
        }
        if (state.options.compoundPortSpacing > 0.0 && state.parents[edge.source] != state.parents[edge.target] &&
            !state.isAncestor(edge.source, edge.target) && !state.isAncestor(edge.target, edge.source) &&
            source.x == target.x && source.y != target.y &&
            index.firstHit(source, target, edgeIndex, 0.0, throughGroupTitle: true) < 0) {
            state.localRoutes[edgeIndex] = GraphRoute([source, target], labelCenter: middleLabels[local],
                sourceLabelCenter: sourceLabels[local], targetLabelCenter: targetLabels[local],
                feedback: state.feedback[edgeIndex])
            continue
        }
        // The State S-curve stays inside the port-to-port rectangle.
        // Only use the bank if that whole corridor is clear.
        if (graphUsesCurvedBank(state, scope, edgeIndex) && state.guides[edgeIndex].isEmpty() &&
            index.firstHit(source, target, edgeIndex, 0.0, corridor: true) < 0) {
            state.localRoutes[edgeIndex] = GraphRoute([source, target])
            continue
        }
        // The layered source/virtual-band/target chain is already the route.
        // Keep its smooth segments where the same obstacle index certifies
        // them; obstructed, self and compound-boundary paths retain
        // the original visibility router and its outward safety stubs.
        let direct = ArrayList<GraphPoint>()
        let sameContainer = state.parents[edge.source] == state.parents[edge.target]
        let sliding = (state.nodes[edge.source].sideSpan.isSome() && state.nodes[edge.target].sideSpan.isSome()) ||
            ((hasEntryChannel || projected) && state.nodes[edge.source].container && state.nodes[edge.target].container)
        let crossGroup = (ordered || heldCompoundEntries.contains(edgeIndex)) && !sameContainer && !state.feedback[edgeIndex]
        var clear = (orderedBanks.contains(edgeIndex) || orderedFans.contains(edgeIndex) ||
            directCompoundEntries.contains(edgeIndex) || crossGroup ||
            (sliding && sameContainer)) && state.algorithms[scope] ==
            "dagre" && edge.source != edge.target && !state.isAncestor(edge.source, edge.target) &&
            !state.isAncestor(edge.target, edge.source)
        if (clear) {
            graphAppendPoint(direct, source)
            // A projected edge leaves a child scope along its port axis before
            // joining the guides of the lowest common scope.
            let direction = state.directions[scope]
            let child = if (crossGroup) { state.childInScope(edge.source, scope) } else { edge.source }
            var exit = graphAlong(source, direction)
            if (child >= 0 && child != edge.source && state.nodes[child].container) {
                let boundary = graphPortPosition(boxes[child], state.nodes[child].outline,
                    GraphPort(graphDirectionSide(direction, true)), target)
                let port = if (graphHorizontal(direction)) { GraphPoint(boundary.x, source.y) }
                    else { GraphPoint(source.x, boundary.y) }
                if (graphAlong(port, direction) > exit && graphAlong(port, direction) < graphAlong(target, direction) &&
                    index.firstHit(source, port, edgeIndex, 0.0, throughGroupTitle: true) < 0) {
                    graphAppendPoint(direct, port)
                    exit = graphAlong(port, direction)
                }
            }
            // Use the same held axis from the outer border down to the
            // terminal port when the intervening namespace levels are clear.
            let targetChild = if (crossGroup) { state.childInScope(edge.target, scope) } else { edge.target }
            var entry = None<GraphPoint>
            if (targetChild >= 0 && targetChild != edge.target &&
                (state.parents[edge.target] != targetChild || state.guides[edgeIndex].isEmpty())) {
                let boundary = graphPortPosition(boxes[targetChild], state.nodes[targetChild].outline,
                    GraphPort(graphDirectionSide(direction, false)), source)
                let port = if (graphHorizontal(direction)) { GraphPoint(boundary.x, target.y) }
                    else { GraphPoint(target.x, boundary.y) }
                if (graphAlong(port, direction) > exit && graphAlong(port, direction) < graphAlong(target, direction) &&
                    index.firstHit(port, target, edgeIndex, 0.0, throughGroupTitle: true) < 0) {
                    entry = Some(port)
                }
            }
            for (guide in state.guides[edgeIndex]) {
                let along = graphAlong(guide, direction)
                if (crossGroup && along < exit) { continue }
                if (let Some(port) <- entry && along >= graphAlong(port, direction)) { break }
                graphAppendPoint(direct, guide)
                if (crossGroup) {
                    let aligned = if (graphHorizontal(direction)) { guide.y == target.y } else { guide.x == target.x }
                    if (aligned && index.firstHit(guide, target, edgeIndex, 0.0, throughGroupTitle: true) < 0) {
                        entry = None<GraphPoint>
                        break
                    }
                }
            }
            if (let Some(port) <- entry) { graphAppendPoint(direct, port) }
            graphAppendPoint(direct, target)
            for (j in 1..direct.size) {
                // Zero expansion keeps an endpoint on its own exact boundary;
                // other measured nodes/labels remain authoritative obstacles.
                if (index.firstHit(direct[j - 1], direct[j], edgeIndex, 0.0, throughGroupTitle: crossGroup) >= 0) {
                    clear = false
                    break
                }
            }
        }
        if (clear) {
            // Keep the label-band boundaries that control the rounded turns.
            let straighten = state.options.straightenEdges && !laneEdges.contains(edgeIndex)
            state.localRoutes[edgeIndex] = GraphRoute(graphCompactPoints(direct, straighten),
                labelCenter: middleLabels[local], sourceLabelCenter: sourceLabels[local],
                targetLabelCenter: targetLabels[local], feedback: state.feedback[edgeIndex])
            continue
        }
        let points = ArrayList<GraphPoint>()
        graphAppendPoint(points, sources[local]);
        graphAppendPoint(points, starts[local])
        let waypoints = ArrayList<GraphPoint>()
        let chain = chains[local]
        for (j in 0..chain.size) {
            if (j == 0 || j + 1 == chain.size || index.firstHit(chain[j], chain[j], edgeIndex, clearance) < 0) {
                graphAppendPoint(waypoints, chain[j])
            }
        }
        for (j in 1..waypoints.size) {
            for (point in graphVisiblePath(index, waypoints[j - 1], waypoints[j], edgeIndex, clearance)) {
                graphAppendPoint(points, point)
            }
        }
        graphAppendPoint(points, targets[local])
        let ancestorTarget = edge.source != edge.target && state.isAncestor(edge.target, edge.source)
        let removeRetraces = state.feedback[edgeIndex] && !state.options.alignRankToEdges &&
            state.algorithms[scope] == "elk"
        state.localRoutes[edgeIndex] = GraphRoute(graphCompactPoints(points, state.options.straightenEdges,
            removeRetraces: removeRetraces),
            labelCenter: middleLabels[local], sourceLabelCenter: sourceLabels[local],
            targetLabelCenter: targetLabels[local], feedback: state.feedback[edgeIndex] || ancestorTarget)
    }
    graphEncloseRoutes(state, scope)
}

internal func graphTranslatePoint(point: GraphPoint, dx: Float64, dy: Float64): GraphPoint {
    return GraphPoint(point.x + dx, point.y + dy)
}

internal func graphTranslateOptional(point: ?GraphPoint, dx: Float64, dy: Float64): ?GraphPoint {
    if (let Some(value) <- point) {
        return Some(graphTranslatePoint(value, dx, dy))
    }
    return None
}

internal func graphTranslateRoute(route: GraphRoute, dx: Float64, dy: Float64): GraphRoute {
    return GraphRoute(Array<GraphPoint>(route.points.size, {i => graphTranslatePoint(route.points[i], dx, dy)}),
        labelCenter: graphTranslateOptional(route.labelCenter, dx, dy),
        sourceLabelCenter: graphTranslateOptional(route.sourceLabelCenter, dx, dy),
        targetLabelCenter: graphTranslateOptional(route.targetLabelCenter, dx, dy), feedback: route.feedback)
}

internal func graphEncloseRoutes(state: GraphIndexedState, scope: Int64): Unit {
    let padding = if (scope == state.root) {
        state.options.padding
    } else {
        state.nodes[scope].padding
    }
    let header = if (scope == state.root) {
        0.0
    } else {
        state.nodes[scope].headerHeight
    }
    var left = padding
    var top = padding + header
    var right = state.widths[scope] - padding
    var bottom = state.heights[scope] - padding
    for (i in state.scopeEdges[scope]) {
        let edge = state.edges[i]
        if (state.selfLoopsAlreadyMeasured && edge.source == edge.target && !state.nodes[edge.source].container) {
            continue
        }
        let route = state.localRoutes[i]
        for (point in route.points) {
            left = graphMin(left, point.x)
            top = graphMin(top, point.y)
            right = graphMax(right, point.x)
            bottom = graphMax(bottom, point.y)
        }
        let centers = [route.labelCenter, route.sourceLabelCenter, route.targetLabelCenter]
        let widths = [edge.labelWidth, edge.sourceLabelWidth, edge.targetLabelWidth]
        let heights = [edge.labelHeight, edge.sourceLabelHeight, edge.targetLabelHeight]
        for (j in 0..3) {
            if (let Some(point) <- centers[j]) {
                left = graphMin(left, point.x - widths[j] / 2.0)
                top = graphMin(top, point.y - heights[j] / 2.0)
                right = graphMax(right, point.x + widths[j] / 2.0)
                bottom = graphMax(bottom, point.y + heights[j] / 2.0)
            }
        }
    }
    let dx = graphMax(0.0, padding - left)
    let dy = graphMax(0.0, padding + header - top)
    for (at in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
        state.xs[state.children[at]] += dx
        state.ys[state.children[at]] += dy
    }
    state.widths[scope] = graphMax(state.widths[scope], right + dx + padding)
    state.heights[scope] = graphMax(state.heights[scope], bottom + dy + padding)
    for (i in state.scopeEdges[scope]) {
        let route = graphTranslateRoute(state.localRoutes[i], dx, dy)
        state.localRoutes[i] = route
    }
}
