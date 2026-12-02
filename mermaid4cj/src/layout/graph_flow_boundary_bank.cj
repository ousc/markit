package mermaid4cj.layout

import std.collection.ArrayList

internal class GraphFlowBoundaryBank {
    GraphFlowBoundaryBank(internal let forward: GraphBoundaryBand, internal let feedback: GraphBoundaryBand,
        internal let peer: Int64, internal let local: Int64, internal let localAtSource: Bool,
        internal let pitch: Float64, internal let size: Float64) {}
}

// The projected forward and feedback ends bracket the only local
// continuation. Place all three in their shared adjacent rank before BK.
internal func graphSeedFlowBoundaryBanks(state: GraphIndexedState, graph: GraphLocalGraph, work: GraphLayerWork,
    scope: Int64): Array<GraphFlowBoundaryBank> {
    if (!state.options.spreadSidePortsFirst || !state.options.orderContainersByMembers ||
        state.algorithms[scope] != "dagre" || work.boundaryBands.size < 2) { return [] }
    let banks = ArrayList<GraphFlowBoundaryBank>()
    let horizontal = graphHorizontal(state.directions[scope])
    for (forward in work.boundaryBands) {
        let port = forward.port
        if (state.feedback[port.edge] || forward.ranks.isEmpty() || state.nodes[port.inner].container) { continue }
        let pair = graphFindFlowBoundaryReturn(state, work, forward)
        if (let Some(feedback) <- pair) {
            let owner = forward.inner
            let neighbors = if (forward.leading) { work.incoming[owner] } else { work.outgoing[owner] }
            if (neighbors.size != 3) { continue }
            let connections = if (forward.leading) { graph.incoming[owner] } else { graph.outgoing[owner] }
            if (connections.size != 1) { continue }
            let localIndex = connections[0]
            let localEdge = graph.edges[localIndex]
            let measured = state.edges[localEdge.original]
            if (state.feedback[localEdge.original] || localEdge.sourceHeld || localEdge.targetHeld ||
                !graphAutoPort(measured.sourcePort.side) || !graphAutoPort(measured.targetPort.side) ||
                !work.edgeChains[localIndex].isEmpty()) { continue }
            let peer = if (forward.leading) { localEdge.source } else { localEdge.target }
            if (state.nodes[work.global[peer]].container) { continue }
            let first = graphFlowBankAdjacent(forward)
            let last = graphFlowBankAdjacent(feedback)
            let peerRank = work.ranks[peer]
            if (work.ranks[first] != peerRank || work.ranks[last] != peerRank) { continue }
            let size = graphCrossSize(work, owner, horizontal)
            let span = graphMin(size, state.nodes[port.inner].sideSpan ?? 0.0)
            if (span < 16.0) { continue }
            for (row in work.layers) {
                if (row.size != 3 || !row.iterator().any({node => node == first}) ||
                    !row.iterator().any({node => node == peer}) || !row.iterator().any({node => node == last})) {
                    continue
                }
                row[0] = first
                row[1] = peer
                row[2] = last
                banks.add(GraphFlowBoundaryBank(forward, feedback, peer, localEdge.original, !forward.leading,
                    graphMin(16.0, span / 2.0), size))
                graphOrderFlowBoundaryPair(work, forward, feedback)
                break
            }
        }
    }
    return banks.toArray()
}

private func graphFindFlowBoundaryReturn(state: GraphIndexedState, work: GraphLayerWork,
    forward: GraphBoundaryBand): ?GraphBoundaryBand {
    let port = forward.port
    var result: ?GraphBoundaryBand = None
    let side = graphSideKey(port.side)
    for (other in work.boundaryBands) {
        if (other.port.edge == port.edge || other.inner != forward.inner || graphSideKey(other.port.side) != side) { continue }
        if (result.isSome() || other.ranks.isEmpty() || other.port.outgoing == port.outgoing ||
            !state.feedback[other.port.edge]) { return None }
        result = Some(other)
    }
    if (let Some(other) <- result) {
        let outer = state.edgeScopes[port.edge]
        if (outer != state.edgeScopes[other.port.edge]) { return None }
        let forwardEdge = state.edges[port.edge]
        let returnEdge = state.edges[other.port.edge]
        let remote = if (port.outgoing) { forwardEdge.target } else { forwardEdge.source }
        let otherRemote = if (other.port.outgoing) { returnEdge.target } else { returnEdge.source }
        let group = state.childInScope(remote, outer)
        if (group == remote || group != state.childInScope(otherRemote, outer)) { return None }
    }
    return result
}

private func graphOrderFlowBoundaryPair(work: GraphLayerWork, forward: GraphBoundaryBand, feedback: GraphBoundaryBand): Unit {
    if (forward.ranks.size != feedback.ranks.size) { return }
    for (row in work.layers) {
        if (row.size != 2) { continue }
        let last = row[0]
        let index = last - feedback.firstSlot
        if (index >= 0 && index < feedback.ranks.size && row[1] == forward.firstSlot + index) {
            row[0] = row[1]
            row[1] = last
        }
    }
}

private func graphFlowBankAdjacent(band: GraphBoundaryBand): Int64 {
    return if (band.leading) { band.firstSlot + band.ranks.size - 1 } else { band.firstSlot }
}

// Reuse exactly the offsets the centered order gave BK. If constraints
// pushed the real continuation off-center, leave its current routing alone.
internal func graphSettleFlowBoundaryBanks(state: GraphIndexedState, banks: Array<GraphFlowBoundaryBank>,
    positions: Array<GraphPoint>, horizontal: Bool): Array<GraphFlowBoundaryBank> {
    let settled = ArrayList<GraphFlowBoundaryBank>()
    let center = {slot: Int64 => if (horizontal) { positions[slot].y } else { positions[slot].x }}
    for (bank in banks) {
        let owner = center(bank.forward.inner)
        if (graphAbs(center(bank.peer) - owner) > 0.01 ||
            center(graphFlowBankAdjacent(bank.forward)) > owner - bank.pitch ||
            center(graphFlowBankAdjacent(bank.feedback)) < owner + bank.pitch) { continue }
        let middle = GraphPort(bank.forward.port.side)
        if (bank.localAtSource) { state.boundaryPeerSources[bank.local] = Some(middle) }
        else { state.boundaryPeerTargets[bank.local] = Some(middle) }
        settled.add(bank)
    }
    return settled.toArray()
}

internal func graphFlowBoundaryBankPort(banks: Array<GraphFlowBoundaryBank>, band: GraphBoundaryBand): ?GraphPort {
    for (bank in banks) {
        if (bank.forward.port.edge == band.port.edge && bank.forward.port.inner == band.port.inner) {
            return Some(GraphPort(band.port.side, offset: 0.5 - bank.pitch / bank.size))
        }
        if (bank.feedback.port.edge == band.port.edge && bank.feedback.port.inner == band.port.inner) {
            return Some(GraphPort(band.port.side, offset: 0.5 + bank.pitch / bank.size))
        }
    }
    return None
}

// The first projection in the renderer’s two-end isotonic fit. A boundary guide
// has zero movable span; an ordinary peer may still have free side room.
internal func graphFlowBoundaryPairOffsets(center: Float64, span: Float64, boundaryGoal: Float64,
    ordinaryGoal: Float64, ordinarySpan: Float64): (Float64, Float64) {
    let boundary = graphFlowBoundaryWanted(center, span, boundaryGoal, 0.0)
    let ordinary = graphFlowBoundaryWanted(center, span, ordinaryGoal, ordinarySpan)
    let boundaryFirst = boundaryGoal < ordinaryGoal
    let spacing = graphMin(16.0, span)
    let first = if (boundaryFirst) { boundary } else { ordinary }
    let second = (if (boundaryFirst) { ordinary } else { boundary }) - spacing
    let lower = -span / 2.0
    let upper = span / 2.0 - spacing
    let pooled = (first + second) / 2.0
    let a = graphMax(lower, graphMin(upper, if (first > second) { pooled } else { first }))
    let b = graphMax(lower, graphMin(upper, if (first > second) { pooled } else { second })) + spacing
    return if (boundaryFirst) { (a, b) } else { (b, a) }
}

private func graphFlowBoundaryWanted(center: Float64, span: Float64, point: Float64, peerSpan: Float64): Float64 {
    let low = graphMax(center - span / 2.0, point - peerSpan / 2.0)
    let high = graphMin(center + span / 2.0, point + peerSpan / 2.0)
    if (low > high + 0.5) {
        let lean = graphMax(0.0, span / 2.0 - 40.0)
        return graphMax(-lean, graphMin(lean, point - center))
    }
    let desired = (center * peerSpan + point * span) / (span + peerSpan)
    return graphMax(low, graphMin(high, desired)) - center
}

// Settle a fork and a feedback entry while the common rank coordinates are
// still mutable. A straight branch can bring its collinear boundary slots
// with it, so the parent measures the settled border, not the old node centre.
internal func graphSettleFlowBoundaryForks(state: GraphIndexedState, graph: GraphLocalGraph, work: GraphLayerWork,
    scope: Int64, cross: Array<Float64>, horizontal: Bool): Unit {
    if (!state.options.orderContainersByMembers || state.algorithms[scope] != "dagre" ||
        work.boundaryBands.size < 2) { return }
    let center = {node: Int64 => cross[node] + graphCrossSize(work, node, horizontal) / 2.0}
    let span = {node: Int64 =>
        graphMin(graphCrossSize(work, node, horizontal), state.nodes[work.global[node]].sideSpan ?? 0.0)
    }
    for (reverse in work.boundaryBands) {
        let end = reverse.inner
        if (!reverse.leading || !reverse.port.outgoing || reverse.ranks.isEmpty() ||
            !state.feedback[reverse.port.edge] || graph.incoming[end].size != 1) { continue }
        let branchIndex = graph.incoming[end][0]
        let branch = graph.edges[branchIndex]
        let start = branch.source
        if (graph.outgoing[start].size != 2 || work.incoming[start].size != 1 ||
            work.incoming[end].size != 2) { continue }
        let otherIndex = if (graph.outgoing[start][0] == branchIndex) { graph.outgoing[start][1] }
            else { graph.outgoing[start][0] }
        let other = graph.edges[otherIndex]
        let peer = other.target
        if (peer == end || work.ranks[peer] != work.ranks[end] || work.incoming[peer].size != 1 ||
            !work.edgeChains[branchIndex].isEmpty() || !work.edgeChains[otherIndex].isEmpty() ||
            state.feedback[branch.original] || state.feedback[other.original] || other.targetHeld ||
            branch.targetHeld || span(start) <= 0.0 || span(end) <= 0.0 || span(peer) <= 0.0) { continue }
        let departure = state.edges[branch.original]
        let sibling = state.edges[other.original]
        if (!graphAutoPort(departure.sourcePort.side) || !graphAutoPort(departure.targetPort.side) ||
            !graphAutoPort(sibling.sourcePort.side) || !graphAutoPort(sibling.targetPort.side)) { continue }

        let outer = state.edgeScopes[reverse.port.edge]
        let remote = state.childInScope(state.edges[reverse.port.edge].target, outer)
        if (!work.boundaryBands.iterator().any({forward =>
            forward.inner == start && forward.leading && !forward.port.outgoing && !forward.ranks.isEmpty() &&
            !state.feedback[forward.port.edge] && state.edgeScopes[forward.port.edge] == outer &&
            state.childInScope(state.edges[forward.port.edge].source, outer) == remote
        })) { continue }

        let lane = graphFlowBankAdjacent(reverse)
        let (returnAcross, arrivalAcross) = graphFlowBoundaryPairOffsets(center(end), span(end), center(lane),
            center(start), 0.0)
        let (straightAcross, branchAcross) = graphFlowBoundaryPairOffsets(center(start), span(start), center(peer),
            center(end), span(end))
        let startSize = graphCrossSize(work, start, horizontal)
        let endSize = graphCrossSize(work, end, horizontal)
        let outgoingSide = graphDirectionSide(state.directions[scope], true)
        state.boundaryPeerSources[other.original] = Some(GraphPort(outgoingSide, offset: 0.5 + straightAcross / startSize))
        state.boundaryPeerSources[branch.original] = Some(GraphPort(outgoingSide, offset: 0.5 + branchAcross / startSize))
        state.boundaryPeerTargets[branch.original] = Some(GraphPort(reverse.port.side, offset: 0.5 + arrivalAcross / endSize))
        reverse.port.attachment = Some(GraphPort(reverse.port.side, offset: 0.5 + returnAcross / endSize))

        let straightShift = center(peer) - (center(start) + straightAcross)
        graphSnapFlowBoundaryBlock(state, work, cross, horizontal, start, straightShift)
        let returnShift = center(end) + returnAcross - center(lane)
        graphSnapFlowBoundaryBlock(state, work, cross, horizontal, lane, returnShift)
    }
}

// Move a real center and its already straight zero-size boundary chain
// together. The shift is allowed only within every occupied rank's room.
internal func graphSnapFlowBoundaryBlock(state: GraphIndexedState, work: GraphLayerWork, cross: Array<Float64>,
    horizontal: Bool, owner: Int64, shift: Float64): Bool {
    if (graphAbs(shift) > 12.0 || graphAbs(shift) < 0.01) { return false }
    let centers = Array<Float64>(work.global.size, {i => cross[i] + graphCrossSize(work, i, horizontal) / 2.0})
    let moving = Array<Bool>(work.global.size, repeat: false)
    let block = ArrayList<Int64>()
    block.add(owner)
    moving[owner] = true
    var at = 0
    while (at < block.size) {
        let node = block[at]
        at++
        for (neighbors in [work.incoming[node], work.outgoing[node]]) {
            for (other in neighbors) {
                if (!moving[other] && work.global[other] < 0 && work.widths[other] == 0.0 &&
                    work.heights[other] == 0.0 && graphAbs(centers[owner] - centers[other]) < 0.01) {
                    moving[other] = true
                    block.add(other)
                }
            }
        }
    }
    for (row in work.layers) {
        for (i in 1..row.size) {
            let a = row[i - 1]
            let b = row[i]
            if (moving[a] == moving[b]) { continue }
            let aSpace = if (work.global[a] >= 0) { state.options.nodeSpacing } else { state.options.edgeSpacing }
            let bSpace = if (work.global[b] >= 0) { state.options.nodeSpacing } else { state.options.edgeSpacing }
            let aRight = cross[a] + graphCrossSize(work, a, horizontal) + (if (moving[a]) { shift } else { 0.0 })
            let bLeft = cross[b] + (if (moving[b]) { shift } else { 0.0 })
            if (bLeft - aRight < (aSpace + bSpace) / 2.0 - 0.01) { return false }
        }
    }
    for (node in block) { cross[node] += shift }
    return true
}
