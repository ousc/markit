package mermaid4cj.layout

import std.collection.{ArrayList, HashMap}
import std.sort.sort

internal struct GraphLocalEdge {
    GraphLocalEdge(internal let source: Int64, internal let target: Int64, internal let original: Int64,
        internal let length: Int64, internal let sourceHeld!: Bool = false, internal let targetHeld!: Bool = false,
        internal let sourceCrossOffset!: Float64 = 0.0, internal let targetCrossOffset!: Float64 = 0.0) {}
}

internal class GraphLocalGraph {
    internal let global: Array<Int64>
    internal let edges: Array<GraphLocalEdge>
    internal let outgoing: Array<ArrayList<Int64>>
    internal let incoming: Array<ArrayList<Int64>>
    internal let selfLoops: Array<Bool>
    internal let externalIncoming: Array<Bool>
    internal let pinned: Array<Bool>
    internal let componentEntry: Array<Int64>

    GraphLocalGraph(state: GraphIndexedState, scope: Int64) {
        let start = state.childOffsets[scope]
        let count = state.childOffsets[scope + 1] - start
        this.global = Array<Int64>(count, {i => state.children[start + i]})
        this.selfLoops = Array<Bool>(count, repeat: false)
        this.externalIncoming = Array<Bool>(count, repeat: false)
        if (state.options.keepEntryNodeOnTop && scope < state.root) {
            for (local in 0..count) {
                let child = global[local]
                for (at in state.tin[child]..state.tout[child]) {
                    let descendant = state.preorder[at]
                    for (slot in state.inOffsets[descendant]..state.inOffsets[descendant + 1]) {
                        let source = state.edges[state.inEdges[slot]].source
                        if (source == scope || !state.isAncestor(scope, source)) {
                            externalIncoming[local] = true
                        }
                    }
                }
            }
        }
        this.pinned = Array<Bool>(count, repeat: false)
        this.componentEntry = Array<Int64>(count, repeat: -1)
        let collected = ArrayList<GraphLocalEdge>()
        for (index in state.scopeEdges[scope]) {
            let edge = state.edges[index]
            let source = state.childInScope(edge.source, scope)
            let target = state.childInScope(edge.target, scope)
            if (source >= 0 && source == target && edge.source == edge.target) {
                selfLoops[state.childOrdinal[source]] = true
            }
            if (source >= 0 && target >= 0 && source != target) {
                let compound = state.options.orderedRelationPorts && state.algorithms[scope] == "dagre" &&
                    ((source != edge.source && target != edge.target) ||
                    (source != edge.source && state.parents[edge.source] != source) ||
                    (target != edge.target && state.parents[edge.target] != target))
                let sourceHeld = source != edge.source && (compound || state.nodes[edge.source].sideSpan.isSome() ||
                    state.boundaryPort(source, index, true).isSome())
                let targetHeld = target != edge.target && (compound || state.nodes[edge.target].sideSpan.isSome() ||
                    state.boundaryPort(target, index, false).isSome())
                collected.add(
                    GraphLocalEdge(state.childOrdinal[source], state.childOrdinal[target], index, edge.minRankLength,
                        sourceHeld: sourceHeld, targetHeld: targetHeld,
                        sourceCrossOffset: if (sourceHeld) {
                            graphLocalCrossOffset(state, edge.source, source, scope, edge.sourcePort, true, index)
                        } else { 0.0 },
                        targetCrossOffset: if (targetHeld) {
                            graphLocalCrossOffset(state, edge.target, target, scope, edge.targetPort, false, index)
                        } else { 0.0 }))
            }
        }
        if (!state.entryChannels.isEmpty()) {
            // Parallel projected edges follow the ordered ports of the
            // child scope, including the child group's own endpoint.
            for (i in 0..collected.size) {
                let edge = collected[i]
                if (state.entryChannels[edge.original].isNone()) { continue }
                for (j in 0..i) {
                    let peer = collected[j]
                    if (peer.source == edge.source && peer.target == edge.target &&
                        peer.targetCrossOffset > edge.targetCrossOffset) {
                        let moved = collected.remove(at: i)
                        collected.add(moved, at: j)
                        break
                    }
                }
            }
        }
        this.edges = collected.toArray()
        this.outgoing = Array<ArrayList<Int64>>(count, {_ => ArrayList<Int64>()})
        this.incoming = Array<ArrayList<Int64>>(count, {_ => ArrayList<Int64>()})
        for (i in 0..edges.size) {
            outgoing[edges[i].source].add(i)
            incoming[edges[i].target].add(i)
        }
    }
}

// A compound endpoint is held at its already-laid-out child's port. This is
// transient numeric geometry, not a second semantic endpoint or graph.
private func graphLocalCrossOffset(state: GraphIndexedState, endpoint: Int64, representative: Int64, scope: Int64,
    port: GraphPort, source: Bool, edge: Int64): Float64 {
    if (let Some(boundary) <- state.boundaryPort(representative, edge, source) && !boundary.path.isEmpty()) {
        let point = boundary.path[0]
        return if (graphHorizontal(state.directions[scope])) {
            point.y - state.heights[representative] / 2.0
        } else { point.x - state.widths[representative] / 2.0 }
    }
    if (!source && !state.incomingBorderPaths.isEmpty() && state.parents[endpoint] == representative &&
        let Some(path) <- state.incomingBorderPaths[edge]) {
        return path[0].x - state.widths[representative] / 2.0
    }
    if (!source && !state.entryChannels.isEmpty() && state.parents[endpoint] == representative &&
        let Some(channel) <- state.entryChannels[edge]) {
        return channel.x - state.widths[representative] / 2.0
    }
    var x = 0.0;
    var y = 0.0;
    var at = endpoint
    while (at != representative && at < state.root) {
        x += state.xs[at]
        y += state.ys[at]
        at = state.parents[at]
    }
    if (at != representative) {
        return 0.0
    }
    let box = GraphNodeBox(x, y, state.widths[endpoint], state.heights[endpoint])
    let actual = if (graphAutoPort(port.side)) {
        GraphPort(graphDirectionSide(state.directions[scope], source))
    } else {
        port
    }
    let point = graphPortPosition(box, state.nodes[endpoint].outline, actual, graphCenter(box))
    return if (graphHorizontal(state.directions[scope])) {
        point.y - state.heights[representative] / 2.0
    } else {
        point.x - state.widths[representative] / 2.0
    }
}

internal func graphPresetCycle(options: GraphLayoutOptions): String {
    if (let Some(value) <- options.cycleBreakingStrategy) {
        return value
    }
    match (options.preset) {
        case "legacy" => "GREEDY"
        case "modelOrder" => "GREEDY_MODEL_ORDER"
        case _ => "DEPTH_FIRST"
    }
}

internal func graphAlong(point: GraphPoint, direction: GraphDirection): Float64 {
    match (direction) {
        case GraphDirection.TB => point.y
        case GraphDirection.BT => -point.y
        case GraphDirection.LR => point.x
        case GraphDirection.RL => -point.x
    }
}

// A stable linear ordering makes every internal forward orientation acyclic.
// Original source/target indices remain untouched for final routes and arrows.
internal func graphCycleOrder(state: GraphIndexedState, graph: GraphLocalGraph, scope: Int64): Array<Int64> {
    let n = graph.global.size
    let policy = graphPresetCycle(state.options)
    let order = ArrayList<Int64>()
    if (policy == "MODEL_ORDER" || policy == "INTERACTIVE") {
        for (i in 0..n) {
            order.add(i)
        }
        if (policy == "INTERACTIVE") {
            let hints = Array<Float64>(n, {
                i => if (let Some(position) <- state.nodes[graph.global[i]].initialPosition) {
                    graphAlong(position, state.directions[scope])
                } else {
                    Float64(i)
                }
            })
            sort(order, lessThan: {
                a, b => if (hints[a] == hints[b]) {
                    a < b
                } else {
                    hints[a] < hints[b]
                }
            })
        }
    } else if (policy == "GREEDY" || policy == "GREEDY_MODEL_ORDER") {
        let active = Array<Bool>(n, repeat: true)
        let ins = Array<Int64>(n, {i => graph.incoming[i].size})
        let outs = Array<Int64>(n, {i => graph.outgoing[i].size})
        let right = ArrayList<Int64>()
        for (_ in 0..n) {
            var selected: Int64 = -1
            var sink = false
            for (i in 0..n) {
                if (active[i] && outs[i] == 0) {
                    selected = i
                    sink = true
                    break
                }
            }
            if (selected < 0) {
                for (i in 0..n) {
                    if (active[i] && ins[i] == 0) {
                        selected = i
                        break
                    }
                }
            }
            if (selected < 0) {
                var score: Int64 = -9223372036854775807
                for (i in 0..n) {
                    if (!active[i]) {
                        continue
                    }
                    let value = outs[i] - ins[i]
                    if (value > score || (value == score && policy == "GREEDY")) {
                        score = value
                        selected = i
                    }
                }
            }
            active[selected] = false
            if (sink) {
                right.add(selected)
            } else {
                order.add(selected)
            }
            for (e in graph.outgoing[selected]) {
                ins[graph.edges[e].target]--
            }
            for (e in graph.incoming[selected]) {
                outs[graph.edges[e].source]--
            }
        }
        var i = right.size
        while (i > 0) {
            i--;
            order.add(right[i])
        }
    } else {
        let seen = Array<Bool>(n, repeat: false)
        let next = Array<Int64>(n, repeat: 0)
        let finish = ArrayList<Int64>()
        for (root in 0..n) {
            if (seen[root]) {
                continue
            }
            let stack = ArrayList<Int64>()
            stack.add(root)
            seen[root] = true
            while (!stack.isEmpty()) {
                let node = stack[stack.size - 1]
                if (next[node] >= graph.outgoing[node].size) {
                    finish.add(node)
                    stack.remove(at: stack.size - 1)
                    continue
                }
                let e = graph.outgoing[node][next[node]]
                next[node]++
                let target = graph.edges[e].target
                if (!seen[target]) {
                    seen[target] = true
                    stack.add(target)
                }
            }
        }
        var i = finish.size
        while (i > 0) {
            i--;
            order.add(finish[i])
        }
    }
    if (state.options.keepEntryNodeOnTop && n > 0) {
        graphPinCyclicEntries(graph)
        let pinnedOrder = ArrayList<Int64>()
        for (i in 0..n) {
            if (graph.pinned[i]) {
                pinnedOrder.add(i)
            }
        }
        for (node in order) {
            if (!graph.pinned[node]) {
                pinnedOrder.add(node)
            }
        }
        return pinnedOrder.toArray()
    }
    return order.toArray()
}

internal func graphLayerStrategy(state: GraphIndexedState, scope: Int64): String {
    if (let Some(value) <- state.options.layeringStrategy) {
        return value
    }
    if (state.algorithms[scope] == "dagre") {
        match (state.options.ranker) {
            case "longest-path" => "LONGEST_PATH"
            case "tight-tree" => "TIGHT_TREE"
            case _ => "NETWORK_SIMPLEX"
        }
    } else {
        "NETWORK_SIMPLEX"
    }
}

internal func graphAssignRanks(state: GraphIndexedState, graph: GraphLocalGraph, scope: Int64): Array<Int64> {
    if (let Some(ranks) <- graphFlowFeedbackRanks(state, graph, scope)) { return ranks }
    let n = graph.global.size
    let order = graphCycleOrder(state, graph, scope)
    let position = Array<Int64>(n, repeat: 0)
    for (i in 0..n) {
        position[order[i]] = i
    }
    let forward = Array<ArrayList<Int64>>(n, {_ => ArrayList<Int64>()})
    let backward = Array<ArrayList<Int64>>(n, {_ => ArrayList<Int64>()})
    let sources = Array<Int64>(graph.edges.size, repeat: 0)
    let targets = Array<Int64>(graph.edges.size, repeat: 0)
    for (i in 0..graph.edges.size) {
        let edge = graph.edges[i]
        let reverse = position[edge.source] > position[edge.target]
        sources[i] = if (reverse) {
            edge.target
        } else {
            edge.source
        }
        targets[i] = if (reverse) {
            edge.source
        } else {
            edge.target
        }
        state.feedback[edge.original] = reverse
        forward[sources[i]].add(i)
        backward[targets[i]].add(i)
    }
    let ranks = Array<Int64>(n, repeat: 0)
    for (node in order) {
        for (e in backward[node]) {
            let minimum = ranks[sources[e]] + graph.edges[e].length
            if (minimum > ranks[node]) {
                ranks[node] = minimum
            }
        }
    }
    let strategy = graphLayerStrategy(state, scope)
    var maxRank: Int64 = 0
    for (rank in ranks) {
        if (rank > maxRank) {
            maxRank = rank
        }
    }
    if (strategy == "LONGEST_PATH") {
        let distance = Array<Int64>(n, repeat: 0)
        var i = n
        while (i > 0) {
            i--
            let node = order[i]
            for (e in forward[node]) {
                let value = distance[targets[e]] + graph.edges[e].length
                if (value > distance[node]) {
                    distance[node] = value
                }
            }
        }
        for (i in 0..n) {
            ranks[i] = maxRank - distance[i]
        }
    } else if (strategy == "COFFMAN_GRAHAM" || strategy == "MIN_WIDTH" || strategy == "STRETCH_WIDTH") {
        let bound = if (strategy == "COFFMAN_GRAHAM") {
            state.options.layeringLayerBound
        } else if (strategy == "MIN_WIDTH") {
            if (n > 4) {
                2
            } else {
                1
            }
        } else {
            if (n > 0) {
                n
            } else {
                1
            }
        }
        let counts = HashMap<Int64, Int64>()
        for (node in order) {
            var rank: Int64 = if (graph.componentEntry[node] >= 0) {
                ranks[graph.componentEntry[node]]
            } else {
                0
            }
            for (e in backward[node]) {
                let minimum = ranks[sources[e]] + graph.edges[e].length
                if (minimum > rank) {
                    rank = minimum
                }
            }
            while ((counts.get(rank) ?? 0) >= bound) {
                rank++
            }
            counts[rank] = (counts.get(rank) ?? 0) + 1
            ranks[node] = rank
        }
    } else if (strategy == "NETWORK_SIMPLEX") {
        graphMinimizeRankSpans(graph, sources, targets, ranks)
    } else if (strategy == "TIGHT_TREE") {
        // One feasible tight-tree compaction sweep; exact min-span is the separate closure optimizer.
        let passes = 1
        for (_ in 0..passes) {
            var changed = false
            for (node in order) {
                var lower: Int64 = 0
                var upper = maxRank
                for (e in backward[node]) {
                    let value = ranks[sources[e]] + graph.edges[e].length
                    if (value > lower) {
                        lower = value
                    }
                }
                for (e in forward[node]) {
                    let value = ranks[targets[e]] - graph.edges[e].length
                    if (value < upper) {
                        upper = value
                    }
                }
                let desired = if (backward[node].size > forward[node].size) {
                    lower
                } else if (backward[node].size < forward[node].size) {
                    upper
                } else {
                    ranks[node]
                }
                if (desired >= lower && desired <= upper && desired != ranks[node]) {
                    ranks[node] = desired
                    changed = true
                }
            }
            if (!changed) {
                break
            }
        }
    } else if (strategy == "INTERACTIVE") {
        let hinted = ArrayList<Int64>()
        let hints = Array<Float64>(n, {
            i => if (let Some(point) <- state.nodes[graph.global[i]].initialPosition) {
                graphAlong(point, state.directions[scope])
            } else {
                Float64(i)
            }
        })
        for (i in 0..n) {
            hinted.add(i)
        }
        sort(hinted, lessThan: {
            a, b => if (hints[a] == hints[b]) {
                a < b
            } else {
                hints[a] < hints[b]
            }
        })
        var hintRank: Int64 = 0
        for (i in 0..n) {
            if (i > 0 && hints[hinted[i]] != hints[hinted[i - 1]]) {
                hintRank++
            }
            if (hintRank > ranks[hinted[i]]) {
                ranks[hinted[i]] = hintRank
            }
        }
        for (node in order) {
            for (e in backward[node]) {
                let minimum = ranks[sources[e]] + graph.edges[e].length
                if (minimum > ranks[node]) {
                    ranks[node] = minimum
                }
            }
        }
    }

    if (strategy != "COFFMAN_GRAHAM" && strategy != "MIN_WIDTH" && strategy != "STRETCH_WIDTH") {
        for (i in 0..n) {
            if (graph.pinned[i]) {
                ranks[i] = 0
            }
        }
    }
    var minimum: Int64 = if (n > 0) {
        ranks[0]
    } else {
        0
    }
    for (rank in ranks) {
        if (rank < minimum) {
            minimum = rank
        }
    }
    for (i in 0..n) {
        ranks[i] -= minimum
        state.ranks[graph.global[i]] = ranks[i]
    }
    return ranks
}

// Iterative Kosaraju: entry policy applies per source-free SCC, including a
// cyclic domain next to an unrelated natural-source component.
internal func graphPinCyclicEntries(graph: GraphLocalGraph): Unit {
    let n = graph.global.size
    let seen = Array<Bool>(n, repeat: false)
    let next = Array<Int64>(n, repeat: 0)
    let finish = ArrayList<Int64>()
    for (root in 0..n) {
        if (seen[root]) {
            continue
        }
        let stack = ArrayList<Int64>()
        stack.add(root)
        seen[root] = true
        while (!stack.isEmpty()) {
            let node = stack[stack.size - 1]
            if (next[node] == graph.outgoing[node].size) {
                finish.add(node);
                stack.remove(at: stack.size - 1);
                continue
            }
            let edge = graph.outgoing[node][next[node]]
            next[node]++
            let target = graph.edges[edge].target
            if (!seen[target]) {
                seen[target] = true
                stack.add(target)
            }
        }
    }
    let component = Array<Int64>(n, repeat: -1)
    var count: Int64 = 0
    var cursor = finish.size
    while (cursor > 0) {
        cursor--
        let root = finish[cursor]
        if (component[root] >= 0) {
            continue
        }
        let queue = ArrayList<Int64>()
        queue.add(root)
        component[root] = count
        var position: Int64 = 0
        while (position < queue.size) {
            let node = queue[position]
            position++
            for (edge in graph.incoming[node]) {
                let source = graph.edges[edge].source
                if (component[source] < 0) {
                    component[source] = count
                    queue.add(source)
                }
            }
        }
        count++
    }
    let sizes = Array<Int64>(count, repeat: 0)
    let first = Array<Int64>(count, repeat: n)
    let external = Array<Bool>(count, repeat: false)
    let cyclic = Array<Bool>(count, repeat: false)
    for (i in 0..n) {
        sizes[component[i]]++
        if (i < first[component[i]]) {
            first[component[i]] = i
        }
        if (graph.selfLoops[i]) {
            cyclic[component[i]] = true
        }
        if (graph.externalIncoming[i]) {
            external[component[i]] = true
        }
    }
    for (edge in graph.edges) {
        if (component[edge.source] != component[edge.target]) {
            external[component[edge.target]] = true
        }
    }
    for (i in 0..count) {
        if ((sizes[i] > 1 || cyclic[i]) && !external[i]) {
            graph.pinned[first[i]] = true
        }
    }
    for (i in 0..n) {
        if (graph.pinned[first[component[i]]]) {
            graph.componentEntry[i] = first[component[i]]
        }
    }
}
