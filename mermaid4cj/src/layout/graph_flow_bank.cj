package mermaid4cj.layout

import std.collection.ArrayList
import std.sort.sort

// A forward bank needs two real, adjacent ranks and no external port,
// feedback edge, or label band. Its settled cross-axis ports can therefore
// be measured before assigning the distance between ranks.
private func graphIsFlatFlowBank(state: GraphIndexedState, scope: Int64, graph: GraphLocalGraph,
    work: GraphLayerWork): Bool {
    if (state.fanTracks.isEmpty() || state.algorithms[scope] != "dagre" ||
        !state.options.spreadSidePortsFirst || !state.options.orderContainersByMembers ||
        work.layers.size != 2 || work.layerValues[1] - work.layerValues[0] != 1.0 ||
        graph.edges.size < 2 || graph.edges.size > 400 || graph.edges.size != state.scopeEdges[scope].size ||
        work.global.size != graph.global.size || work.incomingBorderEdge >= 0 || !work.boundaryBands.isEmpty() ||
        (!state.entryPortRanks.isEmpty() && (state.entryPortRanks[scope] || state.exitPortRanks[scope]))) {
        return false
    }
    for (i in 0..graph.global.size) {
        if (state.nodes[graph.global[i]].container || graph.selfLoops[i]) { return false }
    }
    for (local in graph.edges) {
        let edge = state.edges[local.original]
        if (work.ranks[local.source] != work.layerValues[0] || work.ranks[local.target] != work.layerValues[1] ||
            local.sourceHeld || local.targetHeld || state.feedback[local.original] ||
            !graphAutoPort(edge.sourcePort.side) || !graphAutoPort(edge.targetPort.side) ||
            edge.labelWidth > 0.0 || edge.sourceLabelWidth > 0.0 || edge.targetLabelWidth > 0.0) {
            return false
        }
    }
    return true
}

// A detached node contributes width but never a crossing. Keep the renderer’s DFS
// declaration order when the connected edges in the gap do not intersect.
internal func graphTryDetachedFlowOrder(state: GraphIndexedState, scope: Int64, graph: GraphLocalGraph,
    work: GraphLayerWork): Bool {
    if (!graphIsFlatFlowBank(state, scope, graph, work) || state.options.forceNodeModelOrder ||
        state.options.considerModelOrder != "NODES_AND_EDGES" || state.options.nodePlacementStrategy.isSome() ||
        (scope != state.root && state.options.containerPlacementStrategy.isSome()) ||
        !(0..graph.global.size).iterator().any({node =>
            work.incoming[node].isEmpty() && work.outgoing[node].isEmpty()
        })) {
        return false
    }
    let initial = Array<Array<Int64>>(2, {i => work.layers[i].toArray()})
    graphSweepOrder(work, false)
    let position = Array<Int64>(work.global.size, repeat: 0)
    for (i in 0..work.layers[1].size) { position[work.layers[1][i]] = i }
    var previous = -1
    for (node in work.layers[0]) {
        var highest = previous
        for (target in work.outgoing[node]) {
            if (position[target] < previous) {
                for (rank in 0..2) {
                    work.layers[rank].clear()
                    for (item in initial[rank]) { work.layers[rank].add(item) }
                }
                return false
            }
            highest = max(highest, position[target])
        }
        previous = highest
    }
    return true
}

private struct GraphFlowBankPiece {
    GraphFlowBankPiece(let edge: Int64, let from: Float64, let to: Float64, let low: Float64, let high: Float64) {}
}

private func graphFlowBankOverlap(a: GraphFlowBankPiece, b: GraphFlowBankPiece): Bool {
    return a.low < b.high - 0.5 && b.low < a.high - 0.5
}

private func graphFlowBankClash(a: GraphFlowBankPiece, b: GraphFlowBankPiece): Bool {
    return graphFlowBankOverlap(a, b) && graphAbs(a.from - b.from) >= 0.5 && graphAbs(a.to - b.to) >= 0.5
}

private func graphFlowBankWithin(value: Float64, piece: GraphFlowBankPiece): Int64 {
    return if (value >= piece.low - 0.5 && value <= piece.high + 0.5) { 1 } else { 0 }
}

private func graphFlatFlowBankEnds(state: GraphIndexedState, scope: Int64, graph: GraphLocalGraph,
    work: GraphLayerWork, cross: Array<Float64>, horizontal: Bool):
    (Array<(Float64, Float64)>, Array<GraphPort>, Array<GraphPort>) {
    let boxes = state.scopeBoxes
    for (i in 0..graph.global.size) {
        boxes[graph.global[i]] = if (horizontal) { GraphNodeBox(0.0, cross[i], work.widths[i], work.heights[i]) }
            else { GraphNodeBox(cross[i], 0.0, work.widths[i], work.heights[i]) }
    }
    let (sourcePorts, targetPorts) = graphSlidingPorts(state, scope, boxes)
    let ids = state.scopeEdges[scope]
    let ends = Array<(Float64, Float64)>(ids.size, {i =>
        let edge = state.edges[ids[i]]
        let a = graphPortPosition(boxes[edge.source], state.nodes[edge.source].outline, sourcePorts[i],
            graphCenter(boxes[edge.target]))
        let b = graphPortPosition(boxes[edge.target], state.nodes[edge.target].outline, targetPorts[i],
            graphCenter(boxes[edge.source]))
        if (horizontal) { (a.y, b.y) } else { (a.x, b.x) }
    })
    return (ends, sourcePorts, targetPorts)
}

private func graphJoinFlatFlowBlocks(blocks: Array<Int64>, members: Array<ArrayList<Int64>>,
    source: Int64, target: Int64): Unit {
    let a = blocks[source]
    let b = blocks[target]
    if (a == b) { return }
    let keep = if (members[a].size >= members[b].size) { a } else { b }
    let drop = if (keep == a) { b } else { a }
    for (node in members[drop]) {
        blocks[node] = keep
        members[keep].add(node)
    }
    members[drop].clear()
}

// the renderer snaps nearby settled ports before assigning levels. Aligned nodes
// move together only if every member can keep the separation in its rank.
private func graphSnapFlatFlowBank(state: GraphIndexedState, graph: GraphLocalGraph, work: GraphLayerWork,
    cross: Array<Float64>, horizontal: Bool, ends: Array<(Float64, Float64)>): Bool {
    let count = work.global.size
    let original = cross.clone()
    let blocks = Array<Int64>(count, {i => i})
    let members = Array<ArrayList<Int64>>(count, {i =>
        let nodes = ArrayList<Int64>()
        nodes.add(i)
        nodes
    })
    let near = ArrayList<Int64>()
    let difference = {i: Int64 =>
        let edge = graph.edges[i]
        ends[i][1] - ends[i][0] + (cross[edge.target] - original[edge.target]) -
            (cross[edge.source] - original[edge.source])
    }
    for (i in 0..graph.edges.size) {
        let delta = graphAbs(difference(i))
        if (delta < 0.01) {
            let edge = graph.edges[i]
            graphJoinFlatFlowBlocks(blocks, members, edge.source, edge.target)
        } else if (delta <= 12.0) {
            near.add(i)
        }
    }
    if (near.isEmpty()) { return false }
    sort(near, lessThan: {a, b => graphAbs(difference(a)) < graphAbs(difference(b))}, stable: true)
    let previous = Array<Int64>(count, repeat: -1)
    let next = Array<Int64>(count, repeat: -1)
    for (layer in work.layers) {
        for (i in 1..layer.size) {
            previous[layer[i]] = layer[i - 1]
            next[layer[i - 1]] = layer[i]
        }
    }
    let gap = state.options.nodeSpacing
    let fits = {id: Int64, delta: Float64 =>
        !members[id].iterator().any({node =>
            let before = previous[node]
            let after = next[node]
            (before >= 0 && blocks[before] != id &&
                cross[node] + delta < cross[before] + graphCrossSize(work, before, horizontal) + gap - 0.01) ||
            (after >= 0 && blocks[after] != id &&
                cross[node] + delta + graphCrossSize(work, node, horizontal) + gap - 0.01 > cross[after])
        })
    }
    var moved = false
    for (i in near) {
        let edge = graph.edges[i]
        let a = blocks[edge.source]
        let b = blocks[edge.target]
        if (a == b) { continue }
        let delta = difference(i)
        if (graphAbs(delta) < 0.01) {
            graphJoinFlatFlowBlocks(blocks, members, edge.source, edge.target)
            continue
        }
        if (graphAbs(delta) > 12.0) { continue }
        let first = if (members[a].size <= members[b].size) { a } else { b }
        let second = if (first == a) { b } else { a }
        for (id in [first, second]) {
            let shift = if (id == a) { delta } else { -delta }
            if (!fits(id, shift)) { continue }
            for (node in members[id]) { cross[node] += shift }
            graphJoinFlatFlowBlocks(blocks, members, edge.source, edge.target)
            moved = true
            break
        }
    }
    if (moved) {
        var left = cross[0]
        for (value in cross) { left = min(left, value) }
        for (i in 0..cross.size) { cross[i] -= left }
    }
    return moved
}

// the renderer’s wide-piece bank: a crossing majority keeps plain S curves and
// reserves slope room, while overlapping curves on the same side use levels.
// The existing shared-anchor fan plan has already run before this pass.
internal func graphFlatFlowBankGap(state: GraphIndexedState, scope: Int64, graph: GraphLocalGraph,
    work: GraphLayerWork, cross: Array<Float64>, horizontal: Bool, nominal: Float64): Float64 {
    if (!graphIsFlatFlowBank(state, scope, graph, work) ||
        graph.edges.iterator().any({edge => state.fanTracks[edge.original].isSome()})) {
        return 0.0
    }
    let (initial, sources, targets) = graphFlatFlowBankEnds(state, scope, graph, work, cross, horizontal)
    var ends = initial
    // A detached single-source fan has no second source bank to constrain the
    // same rank. Other banks continue to allocate their levels from the
    // balanced coordinates, including crossed and parallel forks.
    let commonSource = graph.edges[0].source
    let detachedFan = graph.edges.iterator().all({edge => edge.source == commonSource}) &&
        work.layers[0].iterator().any({node => work.outgoing[node].isEmpty()})
    if (detachedFan && graphSnapFlatFlowBank(state, graph, work, cross, horizontal, ends)) {
        let ids = state.scopeEdges[scope]
        for (i in 0..ids.size) {
            state.snappedFlowPorts[ids[i]] = Some((sources[i], targets[i]))
        }
        ends = graphFlatFlowBankEnds(state, scope, graph, work, cross, horizontal)[0]
    }
    let pieces = ArrayList<GraphFlowBankPiece>()
    var widest = 0.0
    for (i in 0..state.scopeEdges[scope].size) {
        let id = state.scopeEdges[scope][i]
        let (from, to) = ends[i]
        let run = graphAbs(to - from)
        widest = max(widest, run)
        if (run > 2.0 * nominal) { pieces.add(GraphFlowBankPiece(id, from, to, min(from, to), max(from, to))) }
    }
    let members = Array<Bool>(pieces.size, repeat: false)
    for (i in 0..pieces.size) {
        for (j in 0..i) {
            if (graphFlowBankClash(pieces[i], pieces[j])) {
                members[i] = true
                members[j] = true
            }
        }
    }
    var crossing = 0
    var alongside = 0
    let levels = ArrayList<GraphFlowBankPiece>()
    for (i in 0..pieces.size) {
        if (!members[i]) { continue }
        let a = pieces[i]
        levels.add(a)
        for (j in 0..i) {
            let b = pieces[j]
            if (!members[j] || !graphFlowBankOverlap(a, b)) { continue }
            if ((a.from < a.to) != (b.from < b.to)) { crossing++ }
            else if (graphFlowBankClash(a, b)) { alongside++ }
        }
    }
    if (crossing > alongside) { return max(0.0, min(3.0 * nominal, widest / 2.0) - nominal) }
    if (levels.size < 2) { return 0.0 }

    // Choose levels only for a single overlapping, same-direction bank.
    // More general banks need the compound track packing pass.
    for (i in 0..levels.size) {
        for (j in 0..i) {
            let a = levels[i]
            let b = levels[j]
            if ((a.from < a.to) != (b.from < b.to) || !graphFlowBankClash(a, b)) { return 0.0 }
        }
    }
    sort(levels, lessThan: {a, b =>
        if (a.high - a.low != b.high - b.low) { a.high - a.low > b.high - b.low }
        else { a.low < b.low }
    }, stable: true)
    let after = Array<ArrayList<Int64>>(levels.size, {_ => ArrayList<Int64>()})
    let waiting = Array<Int64>(levels.size, repeat: 0)
    let placed = Array<Bool>(levels.size, repeat: false)
    for (i in 0..levels.size) {
        let a = levels[i]
        for (j in 0..i) {
            let b = levels[j]
            let ab = graphFlowBankWithin(a.to, b) + graphFlowBankWithin(b.from, a)
            let ba = graphFlowBankWithin(b.to, a) + graphFlowBankWithin(a.from, b)
            if (ab == ba) { continue }
            let first = if (ab < ba) { i } else { j }
            let second = if (ab < ba) { j } else { i }
            waiting[second]++
            after[first].add(second)
        }
    }
    let gap = max(nominal, 56.0 + Float64(levels.size - 1) * 12.0)
    for (i in 0..levels.size) {
        var best = -1
        for (candidate in 0..levels.size) {
            if (placed[candidate]) { continue }
            if (best < 0 || waiting[candidate] < waiting[best]) { best = candidate }
            if (waiting[candidate] == 0) { break }
        }
        placed[best] = true
        for (later in after[best]) { waiting[later]-- }
        let middle = Float64(i) - Float64(levels.size - 1) / 2.0
        state.fanTracks[levels[best].edge] = Some(GraphWideFanTrack(gap / 2.0 + middle * 12.0, true, true))
    }
    return gap - nominal
}
