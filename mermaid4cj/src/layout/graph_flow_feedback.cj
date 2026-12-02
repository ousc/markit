package mermaid4cj.layout

import std.collection.ArrayList

private func graphUsesFlowFeedbackLayout(state: GraphIndexedState, scope: Int64): Bool {
    return state.options.spreadSidePortsFirst && state.algorithms[scope] == "dagre" &&
        state.options.ranker == "network-simplex" && state.options.layeringStrategy.isNone() &&
        state.options.cycleBreakingStrategy.isNone() && state.options.nodePlacementStrategy.isNone() &&
        state.options.containerPlacementStrategy.isNone() && state.options.nodePlacementAlignment.isNone() &&
        !state.options.forceNodeModelOrder && !state.options.keepEntryNodeOnTop
}

// A directed pair between two held compound boundaries needs the same
// half-rank and balanced placement as a labelled pair of ordinary nodes.
internal func graphUsesCompoundFeedbackBands(state: GraphIndexedState, graph: GraphLocalGraph, scope: Int64): Bool {
    if (!graphUsesFlowFeedbackLayout(state, scope) || !state.options.orderContainersByMembers ||
        state.compoundRouted.isEmpty()) { return false }
    for (edge in graph.edges) {
        if (!edge.sourceHeld || !edge.targetHeld || !state.compoundRouted[edge.original] ||
            !state.feedback[edge.original] || state.edges[edge.original].labelWidth <= 0.0) { continue }
        for (peerIndex in graph.outgoing[edge.target]) {
            let peer = graph.edges[peerIndex]
            if (peer.target == edge.source && peer.sourceHeld && peer.targetHeld &&
                state.compoundRouted[peer.original] && !state.feedback[peer.original]) { return true }
        }
    }
    return false
}

// Turning a compound flow changes its axis, while the shared border bands
// still own the ranks occupied by the feedback and its sibling departures.
// Their real nodes must be measured together before trying tighter gaps.
internal func graphPreserveTurnedFeedbackRanks(state: GraphIndexedState, scope: Int64): Bool {
    if (!graphUsesFlowFeedbackLayout(state, scope) || scope == state.root ||
        !graphHorizontal(state.options.direction) || graphHorizontal(state.directions[state.root]) ||
        graphHorizontal(state.directions[scope]) || state.boundaryPorts.isEmpty()) {
        return false
    }
    for ((_, port) in state.boundaryPorts[scope]) {
        if (state.feedback[port.edge]) { return true }
    }
    return false
}

// A depth-first back edge is reversed for layout in declaration order. Keep
// that orientation only for cyclic Flowchart scopes using the default ranker.
internal func graphFlowFeedbackRanks(state: GraphIndexedState, graph: GraphLocalGraph, scope: Int64): ?Array<Int64> {
    if (!graphUsesFlowFeedbackLayout(state, scope)) { return None }
    let count = graph.global.size
    let active = Array<Int64>(count, repeat: 0)
    let next = Array<Int64>(count, repeat: 0)
    let stack = ArrayList<Int64>()
    let reversed = Array<Bool>(graph.edges.size, repeat: false)
    var cyclic = false
    for (root in 0..count) {
        if (active[root] != 0) { continue }
        stack.add(root)
        active[root] = 1
        while (!stack.isEmpty()) {
            let node = stack[stack.size - 1]
            let step = next[node]
            if (step == graph.outgoing[node].size) {
                active[node] = 2
                stack.remove(at: stack.size - 1)
                continue
            }
            let edge = graph.outgoing[node][step]
            next[node]++
            let target = graph.edges[edge].target
            if (active[target] == 1) {
                reversed[edge] = true
                cyclic = true
            } else if (active[target] == 0) {
                active[target] = 1
                stack.add(target)
            }
        }
    }
    if (!cyclic) { return None }

    let sources = Array<Int64>(graph.edges.size, {i => if (reversed[i]) { graph.edges[i].target } else { graph.edges[i].source }})
    let targets = Array<Int64>(graph.edges.size, {i => if (reversed[i]) { graph.edges[i].source } else { graph.edges[i].target }})
    let incoming = Array<ArrayList<Int64>>(count, {_ => ArrayList<Int64>()})
    let outgoing = Array<ArrayList<Int64>>(count, {_ => ArrayList<Int64>()})
    for (i in 0..graph.edges.size) {
        incoming[targets[i]].add(i)
        outgoing[sources[i]].add(i)
    }
    let pending = Array<Int64>(count, {i => incoming[i].size})
    let ranks = Array<Int64>(count, repeat: 0)
    let order = ArrayList<Int64>()
    for (i in 0..count) {
        if (pending[i] == 0) { order.add(i) }
    }
    var head = 0
    while (head < order.size) {
        let source = order[head]
        head++
        for (edge in outgoing[source]) {
            let target = targets[edge]
            ranks[target] = max(ranks[target], ranks[source] + max(1, graph.edges[edge].length))
            pending[target]--
            if (pending[target] == 0) { order.add(target) }
        }
    }
    if (order.size != count) { return None }

    // After longest-path ranking, move each node towards the side with
    // more neighbours without violating either side's rank constraints.
    for (_ in 0..8) {
        var moved = false
        for (i in 0..count) {
            let node = order[count - 1 - i]
            let enters = incoming[node]
            let leaves = outgoing[node]
            var rank = ranks[node]
            if (!leaves.isEmpty() && leaves.size > enters.size) {
                let first = leaves[0]
                rank = ranks[targets[first]] - max(1, graph.edges[first].length)
                for (i in 1..leaves.size) {
                    let edge = leaves[i]
                    rank = min(rank, ranks[targets[edge]] - max(1, graph.edges[edge].length))
                }
            } else if (!enters.isEmpty() && enters.size > leaves.size) {
                let first = enters[0]
                rank = ranks[sources[first]] + max(1, graph.edges[first].length)
                for (i in 1..enters.size) {
                    let edge = enters[i]
                    rank = max(rank, ranks[sources[edge]] + max(1, graph.edges[edge].length))
                }
            }
            if (rank != ranks[node]) {
                ranks[node] = rank
                moved = true
            }
        }
        if (!moved) { break }
    }
    var first = ranks[0]
    for (rank in ranks) { first = min(first, rank) }
    for (i in 0..count) {
        ranks[i] -= first
        state.ranks[graph.global[i]] = ranks[i]
    }
    for (i in 0..graph.edges.size) { state.feedback[graph.edges[i].original] = reversed[i] }
    return Some(ranks)
}

// A flat unlabelled return can share an unobstructed straight channel across
// its intermediate ranks. Compound, held and competing returns need their own
// port constraints and remain with the ordinary solver.
internal func graphFlatFlowFeedbackEdge(state: GraphIndexedState, graph: GraphLocalGraph, scope: Int64): ?Int64 {
    if (!graphUsesFlowFeedbackLayout(state, scope) || scope != state.root ||
        state.options.considerModelOrder != "NODES_AND_EDGES" ||
        graph.global.iterator().any({owner => state.nodes[owner].container}) ||
        graph.edges.size != state.scopeEdges[scope].size) {
        return None
    }
    var result: ?Int64 = None
    for (i in 0..graph.edges.size) {
        let edge = graph.edges[i]
        let measured = state.edges[edge.original]
        if (edge.sourceHeld || edge.targetHeld || !graphAutoPort(measured.sourcePort.side) ||
            !graphAutoPort(measured.targetPort.side)) {
            return None
        }
        if (!state.feedback[edge.original]) { continue }
        if (result.isSome() || measured.labelWidth > 0.0 || measured.sourceLabelWidth > 0.0 || measured.targetLabelWidth > 0.0 ||
            state.ranks[graph.global[edge.source]] - state.ranks[graph.global[edge.target]] < 2) {
            return None
        }
        result = Some(i)
    }
    return result
}

// Preserve the renderer’s depth-first order if it has no crossings and the real
// vertices are already in declaration order. Otherwise leave the caller's
// ordinary reduction in charge.
internal func graphSeedFlatFlowFeedbackOrder(work: GraphLayerWork): Bool {
    let initial = Array<Array<Int64>>(work.layers.size, {i => work.layers[i].toArray()})
    graphSweepOrder(work, false)
    if (graphFlatFlowFeedbackOrderIsClear(work)) { return true }
    for (i in 0..work.layers.size) {
        work.layers[i].clear()
        for (node in initial[i]) { work.layers[i].add(node) }
    }
    return false
}

private func graphFlatFlowFeedbackOrderIsClear(work: GraphLayerWork): Bool {
    let position = Array<Int64>(work.global.size, repeat: 0)
    for (layer in work.layers) {
        var previous = -1
        for (i in 0..layer.size) {
            let node = layer[i]
            position[node] = i
            if (work.global[node] < 0) { continue }
            if (node < previous) { return false }
            previous = node
        }
    }
    for (layer in work.layers) {
        var rightmost = -1
        for (node in layer) {
            let neighbors = work.outgoing[node]
            var next = rightmost
            for (other in neighbors) {
                if (position[other] < rightmost) { return false }
                next = max(next, position[other])
            }
            rightmost = next
        }
    }
    return true
}

// The balanced candidate is useful only when the return's occupied bands
// share a lane and both ends can stay on that lane after side settlement.
internal func graphFlatFlowFeedbackLaneFits(state: GraphIndexedState, graph: GraphLocalGraph, work: GraphLayerWork,
    feedback: Int64, cross: Array<Float64>, horizontal: Bool): Bool {
    var lane: ?Float64 = None
    for (slot in work.edgeChains[feedback]) {
        if (!work.occupiedBand[slot]) { continue }
        let center = cross[slot] + graphCrossSize(work, slot, horizontal) / 2.0
        if (let Some(previous) <- lane && graphAbs(previous - center) > 0.01) { return false }
        lane = Some(center)
    }
    if (let Some(center) <- lane) {
        let edge = graph.edges[feedback]
        return graphFlatFlowEndFits(state, work, cross, edge.source, work.incoming[edge.source].size, center, horizontal) &&
            graphFlatFlowEndFits(state, work, cross, edge.target, work.outgoing[edge.target].size, center, horizontal)
    }
    return false
}

private func graphFlatFlowEndFits(state: GraphIndexedState, work: GraphLayerWork, cross: Array<Float64>,
    node: Int64, ends: Int64, lane: Float64, horizontal: Bool): Bool {
    let size = graphCrossSize(work, node, horizontal)
    let center = cross[node] + size / 2.0
    let room = if (ends > 1) { min(size, state.nodes[work.global[node]].sideSpan ?? 0.0) / 2.0 } else { 0.0 }
    return graphAbs(lane - center) <= room + 0.01
}
