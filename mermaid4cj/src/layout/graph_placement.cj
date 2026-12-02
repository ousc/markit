package mermaid4cj.layout

import std.collection.{ArrayList, HashMap, HashSet}
import std.math.{ceil, floor}
import std.sort.sort

// Virtual entries are measured routing/label slots, never public semantic nodes.
internal class GraphLayerWork {
    internal let global: Array<Int64>
    internal let ranks: Array<Float64>
    internal let widths: Array<Float64>
    internal let heights: Array<Float64>
    internal let layers: Array<ArrayList<Int64>>
    internal let layerValues: Array<Float64>
    internal let incoming: Array<ArrayList<Int64>>
    internal let outgoing: Array<ArrayList<Int64>>
    internal let incomingOffsets: Array<ArrayList<Float64>>
    internal let outgoingOffsets: Array<ArrayList<Float64>>
    internal let edgeChains: Array<ArrayList<Int64>>
    internal let labelSlots: Array<Int64>
    internal let outgoingSourceKinds: Array<ArrayList<Int64>>
    internal let outgoingTargetKinds: Array<ArrayList<Int64>>
    internal let edgeModelOrder: Array<Int64>
    internal let originalCount: Int64
    internal let occupiedBand: Array<Bool>
    internal let labelOnlyBand: Array<Bool>
    internal let incomingBorderEdge: Int64
    internal let incomingBorderSlots: ArrayList<Int64>
    internal let boundaryBands: Array<GraphBoundaryBand>
    internal let flowFeedbackBands: Bool
    internal let compoundFeedbackBands: Bool

    GraphLayerWork(state: GraphIndexedState, graph: GraphLocalGraph, ranks: Array<Int64>, scope: Int64,
        flowFeedbackBands!: Bool = false) {
        this.flowFeedbackBands = flowFeedbackBands
        this.compoundFeedbackBands = graphUsesCompoundFeedbackBands(state, graph, scope)
        this.originalCount = graph.global.size
        let global = ArrayList<Int64>()
        let rankValues = ArrayList<Float64>()
        let widths = ArrayList<Float64>()
        let heights = ArrayList<Float64>()
        let edgeSources = ArrayList<Int64>()
        let edgeTargets = ArrayList<Int64>()
        let edgeOffsets = ArrayList<Float64>()
        let sourceKinds = ArrayList<Int64>()
        let targetKinds = ArrayList<Int64>()
        let occupied = ArrayList<Float64>()
        let modelOrder = ArrayList<Int64>()
        for (i in 0..ranks.size) {
            global.add(graph.global[i])
            modelOrder.add(9223372036854775807)
            rankValues.add(Float64(ranks[i]))
            var right = 0.0
            var bottom = 0.0
            var ordinal: Int64 = 0
            let owner = graph.global[i]
            // A renderer can include the loop envelope in the node dimensions.
            let loopEnd = if (state.selfLoopsAlreadyMeasured && !state.nodes[owner].container) {
                state.outOffsets[owner]
            } else { state.outOffsets[owner + 1] }
            for (slot in state.outOffsets[owner]..loopEnd) {
                let edge = state.edges[state.outEdges[slot]]
                if (edge.source != edge.target) {
                    continue
                }
                ordinal++
                right = graphMax(right,
                    state.options.edgeSpacing * Float64(ordinal + 1) + edge.labelWidth + edge.labelSpacing)
                bottom = graphMax(bottom,
                    state.options.edgeSpacing * Float64(ordinal + 1) + edge.labelHeight + edge.labelSpacing)
            }
            widths.add(state.widths[owner] + right)
            heights.add(state.heights[owner] + bottom)
            occupied.add(Float64(ranks[i]))
        }
        sort(occupied)
        let unique = ArrayList<Float64>()
        for (rank in occupied) {
            if (unique.isEmpty() || unique[unique.size - 1] != rank) {
                unique.add(rank)
            }
        }
        var sourceAligned = state.options.orderedRelationPorts && state.algorithms[scope] == "dagre";
        var halfRanks = false
        for (node in graph.global) {
            if (state.nodes[node].sideSpan.isSome()) {
                sourceAligned = true
            }
        }
        let seenPairs = HashMap<Int64, Bool>()
        for (edge in graph.edges) {
            let low = if (edge.source < edge.target) {
                edge.source
            } else {
                edge.target
            }
            let high = if (edge.source < edge.target) {
                edge.target
            } else {
                edge.source
            }
            let pair = low * graph.global.size + high
            if (state.edges[edge.original].labelWidth > 0.0 || seenPairs.contains(pair)) {
                halfRanks = true
            }
            seenPairs[pair] = true
        }
        let useLabelRanks = sourceAligned && halfRanks && graphPlacementPolicy(state, scope) == "BRANDES_KOEPF"
        let flowLabelRanks = sourceAligned && halfRanks && state.options.spreadSidePortsFirst &&
            state.algorithms[scope] == "dagre"
        let projectedHalfRanks = compoundFeedbackBands && graphHorizontal(state.directions[scope])
        if ((useLabelRanks || ((flowFeedbackBands || projectedHalfRanks) && halfRanks)) && !unique.isEmpty()) {
            // reference step=2 is global for this flat graph, not just the
            // labelled/parallel edge: every integer and half-integer band.
            let first = unique[0]
            let last = unique[unique.size - 1]
            unique.clear()
            var band = first
            while (band <= last) {
                unique.add(band)
                band += 0.5
            }
        }
        this.edgeChains = Array<ArrayList<Int64>>(graph.edges.size, {_ => ArrayList<Int64>()})
        this.labelSlots = Array<Int64>(graph.edges.size, repeat: -1)
        this.incomingBorderEdge = graphIncomingBorderEdge(state, scope, graph)
        this.incomingBorderSlots = ArrayList<Int64>()
        for (i in 0..graph.edges.size) {
            let edge = graph.edges[i]
            if (edge.original < modelOrder[edge.source]) {
                modelOrder[edge.source] = edge.original
            }
            if (edge.original < modelOrder[edge.target]) {
                modelOrder[edge.target] = edge.original
            }
            let reversed = state.feedback[edge.original]
            let source = if (reversed) {
                edge.target
            } else {
                edge.source
            }
            let target = if (reversed) {
                edge.source
            } else {
                edge.target
            }
            let low = Float64(ranks[source])
            let high = Float64(ranks[target])
            let measured = state.edges[edge.original]
            let hasLabel = measured.labelWidth > 0.0 && measured.labelHeight > 0.0
            var middle = low + (high - low) / 2.0
            // the renderer layered.ts348-351 puts a long edge's label beside a real
            // node rank, choosing the midpoint nearest its original source.
            // Our real ranks are single units; the renderer uses doubled integers.
            if (hasLabel && (useLabelRanks || flowLabelRanks) && high - low >= 2.0) {
                middle = if (reversed) { ceil(middle) } else { floor(middle) }
            }
            let intermediate = ArrayList<Float64>()
            var first: Int64 = 0
            var last = unique.size
            while (first < last) {
                let at = first + (last - first) / 2
                if (unique[at] <= low) {
                    first = at + 1
                } else {
                    last = at
                }
            }
            while (first < unique.size && unique[first] < high) {
                intermediate.add(unique[first])
                first++
            }
            if (hasLabel) {
                var found = false
                for (rank in intermediate) {
                    if (rank == middle) {
                        found = true
                    }
                }
                if (!found) {
                    intermediate.add(middle)
                }
            }
            sort(intermediate)
            var previous = source
            for (rank in intermediate) {
                let index = global.size
                global.add(-1)
                modelOrder.add(edge.original)
                rankValues.add(rank)
                let label = hasLabel && rank == middle
                widths.add(if (label) {
                    measured.labelWidth
                } else {
                    0.0
                })
                heights.add(if (label) {
                    measured.labelHeight
                } else {
                    0.0
                })
                if (label) {
                    labelSlots[i] = index
                }
                edgeChains[i].add(index)
                edgeSources.add(previous)
                edgeTargets.add(index)
                sourceKinds.add(if (previous == source && !(if (reversed) {
                    edge.targetHeld
                } else {
                    edge.sourceHeld
                })) {
                    if (reversed) {
                        2
                    } else {
                        1
                    }
                } else {
                    0
                })
                targetKinds.add(0)
                edgeOffsets.add(if (previous == source) {
                    if (reversed) {
                        edge.targetCrossOffset
                    } else {
                        edge.sourceCrossOffset
                    }
                } else {
                    0.0
                })
                previous = index
            }
            edgeSources.add(previous)
            edgeTargets.add(target)
            sourceKinds.add(if (previous == source && !(if (reversed) {
                edge.targetHeld
            } else {
                edge.sourceHeld
            })) {
                if (reversed) {
                    2
                } else {
                    1
                }
            } else {
                0
            })
            targetKinds.add(if (if (reversed) {
                edge.sourceHeld
            } else {
                edge.targetHeld
            }) {
                0
            } else {
                if (reversed) {
                    1
                } else {
                    2
                }
            })
            edgeOffsets.add((if (previous == source) {
                if (reversed) {
                    edge.targetCrossOffset
                } else {
                    edge.sourceCrossOffset
                }
            } else {
                0.0
            }) - (if (reversed) {
                edge.sourceCrossOffset
            } else {
                edge.targetCrossOffset
            }))
        }
        this.boundaryBands = graphBoundaryBands(state, scope, ranks, rankValues, global.size)
        graphAppendBoundaryBands(state, scope, boundaryBands, global, modelOrder, rankValues, widths, heights,
            edgeSources, edgeTargets, edgeOffsets, sourceKinds, targetKinds)
        if (incomingBorderEdge >= 0 && !unique.isEmpty()) {
            let target = state.childOrdinal[state.edges[incomingBorderEdge].target]
            let last = Float64(ranks[target])
            let laneRanks = ArrayList<Float64>()
            laneRanks.add(unique[0] - 1.0)
            for (rank in unique) {
                if (rank >= last) { break }
                laneRanks.add(rank)
            }
            for (rank in laneRanks) {
                let slot = global.size
                global.add(-1)
                modelOrder.add(incomingBorderEdge)
                rankValues.add(rank)
                widths.add(0.0)
                heights.add(0.0)
                if (!incomingBorderSlots.isEmpty()) {
                    edgeSources.add(incomingBorderSlots[incomingBorderSlots.size - 1])
                    edgeTargets.add(slot)
                    sourceKinds.add(0)
                    targetKinds.add(0)
                    edgeOffsets.add(0.0)
                }
                incomingBorderSlots.add(slot)
            }
            edgeSources.add(incomingBorderSlots[incomingBorderSlots.size - 1])
            edgeTargets.add(target)
            sourceKinds.add(0)
            targetKinds.add(2)
            edgeOffsets.add(0.0)
        }
        this.global = global.toArray()
        this.edgeModelOrder = modelOrder.toArray()
        this.ranks = rankValues.toArray()
        this.widths = widths.toArray()
        this.heights = heights.toArray()
        let orderedRanks = ArrayList<Float64>()
        for (value in rankValues) {
            orderedRanks.add(value)
        }
        sort(orderedRanks)
        let values = ArrayList<Float64>()
        for (rank in orderedRanks) {
            if (values.isEmpty() || values[values.size - 1] != rank) {
                values.add(rank)
            }
        }
        this.layerValues = values.toArray()
        this.layers = Array<ArrayList<Int64>>(values.size, {_ => ArrayList<Int64>()})
        let indexByRank = HashMap<Float64, Int64>()
        for (i in 0..values.size) {
            indexByRank[values[i]] = i
        }
        for (i in 0..global.size) {
            layers[indexByRank[this.ranks[i]]].add(i)
        }
        this.occupiedBand = Array<Bool>(global.size, repeat: false)
        this.labelOnlyBand = Array<Bool>(global.size, repeat: false)
        for (layer in layers) {
            var real = false;
            var label = false
            for (node in layer) {
                real = real || this.global[node] >= 0
                label = label || (this.widths[node] > 0.0 && this.heights[node] > 0.0 && this.global[node] < 0)
            }
            for (node in layer) {
                occupiedBand[node] = real || label
                labelOnlyBand[node] = !real && label
            }
        }
        this.incoming = Array<ArrayList<Int64>>(global.size, {_ => ArrayList<Int64>()})
        this.outgoing = Array<ArrayList<Int64>>(global.size, {_ => ArrayList<Int64>()})
        this.incomingOffsets = Array<ArrayList<Float64>>(global.size, {_ => ArrayList<Float64>()})
        this.outgoingOffsets = Array<ArrayList<Float64>>(global.size, {_ => ArrayList<Float64>()})
        this.outgoingSourceKinds = Array<ArrayList<Int64>>(global.size, {_ => ArrayList<Int64>()})
        this.outgoingTargetKinds = Array<ArrayList<Int64>>(global.size, {_ => ArrayList<Int64>()})
        for (i in 0..edgeSources.size) {
            incoming[edgeTargets[i]].add(edgeSources[i])
            outgoing[edgeSources[i]].add(edgeTargets[i])
            incomingOffsets[edgeTargets[i]].add(edgeOffsets[i])
            outgoingOffsets[edgeSources[i]].add(-edgeOffsets[i])
            outgoingSourceKinds[edgeSources[i]].add(sourceKinds[i])
            outgoingTargetKinds[edgeSources[i]].add(targetKinds[i])
        }
    }
}

// A single incoming border lane can share the ordinary rank solver without
// needing the outer multi-port ordering pass. A lane entering the first rank
// already lines up with its node and needs no additional cross-axis slots.
private func graphIncomingBorderEdge(state: GraphIndexedState, scope: Int64, graph: GraphLocalGraph): Int64 {
    if (!state.options.orderContainersByMembers || scope == state.root || state.algorithms[scope] != "dagre" ||
        graphDirectionKey(state.directions[scope]) != "TB" || graph.global.size < 2 ||
        state.entryPortRanks.isEmpty() || !state.entryPortRanks[scope] || state.exitPortRanks[scope] ||
        state.outOffsets[scope + 1] > state.outOffsets[scope]) {
        return -1
    }
    var incoming: Int64 = -1
    for (local in 0..graph.global.size) {
        let node = graph.global[local]
        if (state.nodes[node].container) { return -1 }
        for (slot in state.inOffsets[node]..state.inOffsets[node + 1]) {
            let edge = state.inEdges[slot]
            if (state.edgeScopes[edge] == scope || state.edges[edge].source == scope) { continue }
            if (!state.compoundRouted.isEmpty() && state.compoundRouted[edge]) { continue }
            if (incoming >= 0 || graph.incoming[local].size != 1) { return -1 }
            let source = state.edges[edge].source
            if (state.parents[source] != state.parents[scope] || state.nodes[source].container ||
                !graphAutoPort(state.edges[edge].targetPort.side)) { return -1 }
            incoming = edge
        }
    }
    return incoming
}

// One scope's numeric band-emission work, retained only until its immediately
// following route pass has settled the real endpoints. No source/style/callback.
internal class GraphPendingBands {
    GraphPendingBands(internal let scope: Int64, internal let graph: GraphLocalGraph, internal let work: GraphLayerWork,
        internal let positions: Array<GraphPoint>, internal let shifts: Array<Float64>,
        internal let halves: Array<Float64>, internal let horizontal: Bool,
        internal let terminalLanes: Array<?Float64>, internal let sourceLanes: Array<?Float64>) {}
}

// Wide branches leaving the same side of a state turn on separate levels
// before entering their label band. Reserve room before placing that band.
private func graphSourceLanes(state: GraphIndexedState, graph: GraphLocalGraph, work: GraphLayerWork,
    cross: Array<Float64>, levels: Array<Int64>, centers: Array<Float64>, alongSize: Array<Float64>,
    shifts: Array<Float64>, horizontal: Bool): Array<?Float64> {
    let lanes = Array<?Float64>(graph.edges.size, repeat: None<Float64>)
    let groups = HashMap<Int64, ArrayList<Int64>>()
    let runs = Array<Float64>(graph.edges.size, repeat: 0.0)
    let extra = Array<Float64>(centers.size, repeat: 0.0)
    for (i in 0..graph.edges.size) {
        let edge = graph.edges[i]
        let chain = work.edgeChains[i]
        if (chain.size != 1 || state.feedback[edge.original] || !work.labelOnlyBand[chain[0]]) {
            continue
        }
        let band = chain[0]
        let before = levels[edge.source]
        let after = levels[band]
        if (after != before + 1) {
            continue
        }
        let gap = centers[after] - centers[before] - (alongSize[after] + alongSize[before]) / 2.0 + shifts[band]
        runs[i] = cross[band] + graphCrossSize(work, band, horizontal) / 2.0 -
            (cross[edge.source] + graphCrossSize(work, edge.source, horizontal) / 2.0)
        if (graphAbs(runs[i]) <= 2.0 * gap) {
            continue
        }
        let key = edge.source * 2 + (if (runs[i] < 0.0) { 0 } else { 1 })
        let group = groups.get(key).getOrDefault({=> ArrayList<Int64>()})
        group.add(i)
        groups[key] = group
    }
    for ((_, group) in groups) {
        if (group.size < 2) {
            continue
        }
        let ordered = group.toArray()
        sort(ordered, lessThan: {a, b => graphAbs(runs[a]) > graphAbs(runs[b])}, stable: true)
        let span = Float64(ordered.size - 1) * 12.0
        for (i in 0..ordered.size) {
            lanes[ordered[i]] = Some(Float64(i) * 12.0 - span / 2.0)
        }
        let band = work.edgeChains[ordered[0]][0]
        let after = levels[band]
        let before = after - 1
        let gap = centers[after] - centers[before] - (alongSize[after] + alongSize[before]) / 2.0 + shifts[band]
        extra[after] = graphMax(extra[after], 56.0 + span - gap)
    }
    var shift = 0.0
    for (i in 0..centers.size) {
        shift += extra[i]
        centers[i] += shift
    }
    return lanes
}

// Long parallel turns into a terminal node need separate levels. The rank
// reserves their shared gap before routing so the levels cannot hit the node.
private func graphTerminalLanes(state: GraphIndexedState, graph: GraphLocalGraph, work: GraphLayerWork,
    cross: Array<Float64>, levels: Array<Int64>, horizontal: Bool, gap: Float64): (Array<?Float64>, Float64) {
    let lanes = Array<?Float64>(graph.edges.size, repeat: None<Float64>)
    let last = work.layers.size - 1
    if (last < 1 || work.layers[last].size != 1) {
        return (lanes, 0.0)
    }
    let sink = work.layers[last][0]
    if (work.global[sink] < 0 || !graph.outgoing[sink].isEmpty()) {
        return (lanes, 0.0)
    }
    let target = cross[sink] + graphCrossSize(work, sink, horizontal) / 2.0
    let groups = HashMap<Int64, ArrayList<Int64>>()
    let runs = Array<Float64>(graph.edges.size, repeat: 0.0)
    for (i in graph.incoming[sink]) {
        let edge = graph.edges[i];
        let label = work.labelSlots[i]
        if (label < 0 || levels[label] != last - 1 || state.feedback[edge.original]) {
            continue
        }
        runs[i] = target - cross[label] - graphCrossSize(work, label, horizontal) / 2.0
        if (graphAbs(runs[i]) > 2.0 * gap) {
            let key = edge.source * 2 + (if (runs[i] > 0.0) { 1 } else { 0 })
            let group = groups.get(key).getOrDefault({=> ArrayList<Int64>()})
            group.add(i)
            groups[key] = group
        }
    }
    var extra = 0.0
    for ((_, group) in groups) {
        if (group.size < 2) {
            continue
        }
        let ordered = group.toArray()
        sort(ordered, lessThan: {a, b => graphAbs(runs[a]) < graphAbs(runs[b])}, stable: true)
        let span = Float64(ordered.size - 1) * 12.0
        for (i in 0..ordered.size) {
            lanes[ordered[i]] = Some(Float64(i) * 12.0 - span / 2.0)
        }
        extra = graphMax(extra, 56.0 + span - gap)
    }
    return (lanes, extra)
}

internal func graphOrderLayers(state: GraphIndexedState, work: GraphLayerWork, scope: Int64): Unit {
    if (state.options.forceNodeModelOrder) {
        return
    }
    var sourceAligned = state.options.orderedRelationPorts && state.algorithms[scope] == "dagre"
    for (node in work.global) {
        if (node >= 0 && state.nodes[node].sideSpan.isSome()) {
            sourceAligned = true
        }
    }
    let sourceOrder = ((sourceAligned && graphPlacementPolicy(state, scope) == "BRANDES_KOEPF") ||
        work.incomingBorderEdge >= 0 || !work.boundaryBands.isEmpty() || work.compoundFeedbackBands) &&
        state.options.considerModelOrder == "NODES_AND_EDGES"
    if (sourceOrder) {
        graphSweepOrder(work, state.options.compoundPortSpacing == 0.0)
        if (state.options.minimizeFlatCrossings && work.boundaryBands.isEmpty()) {
            graphOrderOuterByFlatKey(state,work,scope)
            graphOrderFlatRanks(work)
            return
        }
        // Top-down DFS already has zero crossings for disjoint linear
        // components. A reverse sweep would move their short columns.
        if (state.options.orderedRelationPorts && work.global.iterator().all({node => node >= 0}) &&
            work.incoming.iterator().all({neighbors => neighbors.size <= 1}) &&
            work.outgoing.iterator().all({neighbors => neighbors.size <= 1})) {
            return
        }
    }
    if (!graphSelectBoundaryOrder(state, work, {fixed => graphSweepLayers(state, work, sourceOrder, fixed)})) {
        graphSweepLayers(state, work, sourceOrder, [])
    }
}

private func graphSweepLayers(state: GraphIndexedState, work: GraphLayerWork, sourceOrder: Bool,
    fixed: Array<Bool>): Unit {
    let order = Array<Float64>(work.global.size, repeat: 0.0)
    let scores = Array<Float64>(work.global.size, repeat: 0.0)
    for (_ in 0..4) {
        for (down in [true, false]) {
            for (step in 0..work.layers.size) {
                let level = if (down) {
                    step
                } else {
                    work.layers.size - 1 - step
                }
                let layer = work.layers[level]
                for (i in 0..layer.size) {
                    order[layer[i]] = Float64(i)
                }
                if (!fixed.isEmpty() && fixed[level]) { continue }
                for (node in layer) {
                    let neighbors = if (down) {
                        work.incoming[node]
                    } else {
                        work.outgoing[node]
                    }
                    var sum = 0.0
                    for (neighbor in neighbors) {
                        sum += order[neighbor]
                    }
                    var score = if (neighbors.isEmpty()) {
                        order[node]
                    } else {
                        sum / Float64(neighbors.size)
                    }
                    if (state.options.considerModelOrder == "PREFER_NODES") {
                        score = score * 0.8 + Float64(node) / Float64(work.global.size + 1) * 0.2
                    }
                    scores[node] = score
                }
                sort(
                    layer,
                    lessThan: {
                        a, b =>
                            if (scores[a] != scores[b]) {
                                return scores[a] < scores[b]
                            }
                            if (state.options.considerModelOrder == "PREFER_EDGES" && work.edgeModelOrder[a] != work
                                .edgeModelOrder[b]) {
                                return work.edgeModelOrder[a] < work.edgeModelOrder[b]
                            }
                            if (state.options.considerModelOrder == "NONE") {
                                return a > b
                            }
                            return if (sourceOrder) {
                                order[a] < order[b]
                            } else {
                                a < b
                            }
                    }
                )
                for (i in 0..layer.size) {
                    order[layer[i]] = Float64(i)
                }
            }
        }
    }
}

internal func graphPlacementPolicy(state: GraphIndexedState, scope: Int64): String {
    if (scope != state.root) {
        if (let Some(policy) <- state.options.containerPlacementStrategy) {
            return policy
        }
    }
    if (let Some(policy) <- state.options.nodePlacementStrategy) {
        return policy
    }
    if (scope == state.root && (state.options.preset == "modelOrder" || state.options.preset == "depthFirst")) {
        return "NETWORK_SIMPLEX"
    }
    return if (state.algorithms[scope] == "dagre" && !state.options.orderedRelationPorts) {
        "NETWORK_SIMPLEX"
    } else {
        "BRANDES_KOEPF"
    }
}

internal func graphAlignmentPolicy(options: GraphLayoutOptions): String {
    if (let Some(value) <- options.nodePlacementAlignment) {
        return value
    }
    return if (options.preset == "default") {
        "BALANCED"
    } else {
        "NONE"
    }
}

internal func graphCrossSize(work: GraphLayerWork, index: Int64, horizontal: Bool): Float64 {
    return if (horizontal) {
        work.heights[index]
    } else {
        work.widths[index]
    }
}

internal func graphCrossExtent(work: GraphLayerWork, values: Array<Float64>, horizontal: Bool): Float64 {
    var low = 0.0
    var high = 0.0
    for (i in 0..values.size) {
        low = graphMin(low, values[i])
        high = graphMax(high, values[i] + graphCrossSize(work, i, horizontal))
    }
    return high - low
}

internal func graphAlignedCoordinates(work: GraphLayerWork, horizontal: Bool, gap: Float64, right: Bool, down: Bool): Array<Float64> {
    var hasHeldOffset = false
    for (offsets in work.incomingOffsets) {
        for (offset in offsets) {
            if (offset != 0.0) {
                hasHeldOffset = true
            }
        }
    }
    let values = Array<Float64>(work.global.size, repeat: 0.0)
    var widest = 0.0
    for (layer in work.layers) {
        var size = 0.0
        for (node in layer) {
            size += graphCrossSize(work, node, horizontal) + gap
        }
        widest = graphMax(widest, size - gap)
    }
    for (step in 0..work.layers.size) {
        let level = if (down) {
            step
        } else {
            work.layers.size - 1 - step
        }
        let layer = work.layers[level]
        var cursor = if (right) {
            widest
        } else {
            0.0
        }
        for (position in 0..layer.size) {
            let node = layer[if (right) {
                    layer.size - 1 - position
                } else {
                    position
                }]
            let width = graphCrossSize(work, node, horizontal)
            let neighbors = if (down) {
                work.incoming[node]
            } else {
                work.outgoing[node]
            }
            var aim = if (right) {
                cursor - width
            } else {
                cursor
            }
            if (!neighbors.isEmpty()) {
                let neighbor = neighbors[if (right) {
                        neighbors.size - 1
                    } else {
                        0
                    }]
                let offsets = if (down) {
                    work.incomingOffsets[node]
                } else {
                    work.outgoingOffsets[node]
                }
                let shift = offsets[if (right) {
                        neighbors.size - 1
                    } else {
                        0
                    }]
                aim = values[neighbor] + graphCrossSize(work, neighbor, horizontal) / 2.0 - width / 2.0 + shift
            }
            // A held child port may put an entire compound rank beyond the
            // initial common cursor. Clipping its first block would destroy
            // the held equality before the four directional results balance.
            let freeFirst = hasHeldOffset && position == 0 && !neighbors.isEmpty()
            if (right) {
                values[node] = if (freeFirst) {
                    aim
                } else {
                    graphMin(aim, cursor - width)
                }
                cursor = values[node] - gap
            } else {
                values[node] = if (freeFirst) {
                    aim
                } else {
                    graphMax(aim, cursor)
                }
                cursor = values[node] + width + gap
            }
        }
    }
    var minimum = 0.0
    for (value in values) {
        minimum = graphMin(minimum, value)
    }
    for (i in 0..values.size) {
        values[i] -= minimum
    }
    return values
}

private func graphUsesBalancedFlowBanks(state: GraphIndexedState, work: GraphLayerWork,
    scope: Int64, policy: String): Bool {
    return policy == "NETWORK_SIMPLEX" && state.options.spreadSidePortsFirst && state.algorithms[scope] == "dagre" &&
        !state.options.forceNodeModelOrder && state.options.nodePlacementStrategy.isNone() &&
        (scope == state.root || state.options.containerPlacementStrategy.isNone()) &&
        work.global.iterator().all({node => node < 0 || !state.nodes[node].container}) &&
        (work.global.iterator().all({node => node >= 0}) ||
            !state.scopeEdges[scope].iterator().any({edge => state.feedback[edge]})) &&
        (work.incoming.iterator().any({neighbors => neighbors.size > 1}) ||
            work.outgoing.iterator().any({neighbors => neighbors.size > 1}))
}

internal func graphPlaceCrossAxis(state: GraphIndexedState, work: GraphLayerWork, scope: Int64, gap: Float64,
    maxCross!: ?Float64 = None): Array<Float64> {
    let horizontal = graphHorizontal(state.directions[scope])
    let policy = graphPlacementPolicy(state, scope)
    let values = Array<Float64>(work.global.size, repeat: 0.0)
    for (layer in work.layers) {
        var cursor = 0.0
        for (node in layer) {
            values[node] = cursor
            cursor += graphCrossSize(work, node, horizontal) + gap
        }
    }
    if (policy == "SIMPLE") {
        return graphProjectCrossBudget(work, values, horizontal, gap, state.options.edgeSpacing, maxCross)
    }
    var sourceAligned = state.options.orderedRelationPorts && state.algorithms[scope] == "dagre"
    for (node in work.global) {
        if (node >= 0 && state.nodes[node].sideSpan.isSome()) {
            sourceAligned = true
        }
    }
    let compoundChannel = !state.entryChannels.isEmpty() &&
        state.scopeEdges[scope].iterator().any({edge => state.entryChannels[edge].isSome()})
    // A flat fork or join uses the balanced four-direction placement. Edge
    // labels introduce virtual slots but stay part of the same flat scope.
    let balancedFlowBanks = graphUsesBalancedFlowBanks(state, work, scope, policy)
    if ((policy == "BRANDES_KOEPF" && (sourceAligned || compoundChannel)) || balancedFlowBanks ||
        work.incomingBorderEdge >= 0 || !work.boundaryBands.isEmpty() ||
        graphUseHeldCompoundFork(state, scope, work) || graphUsesProjectedCompoundBank(state, scope) ||
        (work.compoundFeedbackBands && horizontal)) {
        return graphProjectCrossBudget(work,
            graphBalancedCoordinates(state, work, horizontal, graphAlignmentPolicy(state.options)), horizontal, gap,
            state.options.edgeSpacing, maxCross)
    }
    if (policy == "BRANDES_KOEPF" || policy == "LINEAR_SEGMENTS") {
        let candidates = [graphAlignedCoordinates(work, horizontal, gap, false, true),
            graphAlignedCoordinates(work, horizontal, gap, false, false),
            graphAlignedCoordinates(work, horizontal, gap, true, true),
            graphAlignedCoordinates(work, horizontal, gap, true, false)]
        let alignment = graphAlignmentPolicy(state.options)
        var chosen: Int64 = 0
        match (alignment) {
            case "LEFTDOWN" => chosen = 1
            case "RIGHTUP" => chosen = 2
            case "RIGHTDOWN" => chosen = 3
            case "NONE" => for (i in 1..4) {
                if (graphCrossExtent(work, candidates[i], horizontal) < graphCrossExtent(work, candidates[chosen],
                    horizontal)) {
                    chosen = i
                }
            }
            case _ => ()
        }
        for (i in 0..values.size) {
            values[i] = if (alignment == "BALANCED") {
                (candidates[0][i] + candidates[1][i] + candidates[2][i] + candidates[3][i]) / 4.0
            } else {
                candidates[chosen][i]
            }
        }
    }
    if (policy == "NETWORK_SIMPLEX" || policy == "LINEAR_SEGMENTS") {
        let mixed = graphMixedCompoundEntries(state, scope)
        let alignBorderLanes = state.scopeEdges[scope].iterator().any({edge =>
            (!state.incomingBorderPaths.isEmpty() && state.incomingBorderPaths[edge].isSome()) ||
            (!state.compoundRouted.isEmpty() && state.compoundRouted[edge])
        })
        let targets = ArrayList<Float64>()
        for (_ in 0..8) {
            for (layer in work.layers) {
                for (position in 0..layer.size) {
                    let node = layer[position]
                    let size = graphCrossSize(work, node, horizontal)
                    let mixedBank = if (work.global[node] >= 0 && work.incoming[node].size +
                        work.outgoing[node].size == 2) { mixed.get(work.global[node]) }
                        else { None<GraphMixedCompoundEntry> }
                    let splitEntry = if (let Some(bank) <- mixedBank) {
                        bank.direct.size == 1 && bank.held.size == 1
                    } else { false }
                    targets.clear()
                    for (k in 0..work.incoming[node].size) {
                        let neighbor = work.incoming[node][k]
                        let offset = if (alignBorderLanes ||
                            (horizontal && state.options.orderContainersByMembers && splitEntry)) {
                            work.incomingOffsets[node][k]
                        } else { 0.0 }
                        targets.add(values[neighbor] + graphCrossSize(work, neighbor, horizontal) / 2.0 - size / 2.0 + offset)
                    }
                    for (k in 0..work.outgoing[node].size) {
                        let neighbor = work.outgoing[node][k]
                        let offset = if (alignBorderLanes) { work.outgoingOffsets[node][k] } else { 0.0 }
                        targets.add(values[neighbor] + graphCrossSize(work, neighbor, horizontal) / 2.0 - size / 2.0 + offset)
                    }
                    if (targets.isEmpty()) {
                        continue
                    }
                    sort(targets)
                    var desired = if (splitEntry) {
                        (targets[0] + targets[1]) / 2.0
                    } else { targets[targets.size / 2] }
                    let lower = if (position > 0) {
                        let previous = layer[position - 1]
                        values[previous] + graphCrossSize(work, previous, horizontal) + gap
                    } else {
                        0.0
                    }
                    let upper = if (position + 1 < layer.size) {
                        values[layer[position + 1]] - gap - size
                    } else {
                        1.0e308
                    }
                    desired = graphMax(lower, graphMin(upper, desired))
                    if (upper >= lower) {
                        values[node] = desired
                    }
                }
            }
        }
    }
    if (policy == "LINEAR_SEGMENTS") {
        let inLayer = Array<Int64>(work.global.size, repeat: 0)
        let at = Array<Int64>(work.global.size, repeat: 0)
        for (i in 0..work.layers.size) {
            for (j in 0..work.layers[i].size) {
                inLayer[work.layers[i][j]] = i
                at[work.layers[i][j]] = j
            }
        }
        for (chain in work.edgeChains) {
            if (chain.size < 2) {
                continue
            }
            let aligned = ArrayList<Int64>()
            if (!work.incoming[chain[0]].isEmpty()) {
                aligned.add(work.incoming[chain[0]][0])
            }
            for (node in chain) {
                aligned.add(node)
            }
            let last = chain[chain.size - 1]
            if (!work.outgoing[last].isEmpty()) {
                aligned.add(work.outgoing[last][0])
            }
            var lower = 0.0
            var upper = 1.0e308
            let centers = ArrayList<Float64>()
            for (node in aligned) {
                let layer = work.layers[inLayer[node]]
                let position = at[node]
                let half = graphCrossSize(work, node, horizontal) / 2.0
                let left = if (position == 0) {
                    half
                } else {
                    let previous = layer[position - 1]
                    values[previous] + graphCrossSize(work, previous, horizontal) + gap + half
                }
                let right = if (position + 1 == layer.size) {
                    1.0e308
                } else {
                    values[layer[position + 1]] - gap - half
                }
                lower = graphMax(lower, left)
                upper = graphMin(upper, right)
                centers.add(values[node] + half)
            }
            if (upper >= lower) {
                sort(centers)
                let center = graphMax(lower, graphMin(upper, centers[centers.size / 2]))
                for (node in aligned) {
                    values[node] = center - graphCrossSize(work, node, horizontal) / 2.0
                }
            }
        }
    }
    return graphProjectCrossBudget(work, values, horizontal, gap, state.options.edgeSpacing, maxCross)
}

internal func graphSlotGap(work: GraphLayerWork, a: Int64, b: Int64, nodeGap: Float64, edgeGap: Float64): Float64 {
    return if (work.global[a] >= 0 && work.global[b] >= 0) {
        nodeGap
    } else {
        edgeGap
    }
}

// Project preferred alignments into the real content-width budget, not the SVG
// display size. Sparse virtual routing slots use edge spacing; measured real
// nodes still retain nodeSpacing even when virtual slots occur between them.
internal func graphProjectCrossBudget(work: GraphLayerWork, values: Array<Float64>, horizontal: Bool, nodeGap: Float64,
    edgeGap: Float64, budget: ?Float64): Array<Float64> {
    for (layer in work.layers) {
        let suffix = Array<Float64>(layer.size, repeat: 0.0)
        var next: Int64 = -1
        var nextReal: Int64 = -1
        var at = layer.size
        while (at > 0) {
            at--
            let node = layer[at]
            var required = if (next < 0) {
                0.0
            } else {
                suffix[at + 1] + graphSlotGap(work, node, next, nodeGap, edgeGap)
            }
            if (work.global[node] >= 0 && nextReal >= 0) {
                required = graphMax(required, suffix[nextReal] + nodeGap)
            }
            suffix[at] = required + graphCrossSize(work, node, horizontal)
            if (work.global[node] >= 0) {
                nextReal = at
            }
            next = node
        }
        let fits = if (let Some(width) <- budget) {
            layer.isEmpty() || suffix[0] <= width
        } else {
            true
        }
        var previous: Int64 = -1
        var previousRight = 0.0
        var realRight = 0.0
        var seenReal = false
        for (i in 0..layer.size) {
            let node = layer[i]
            var lower = if (previous < 0) {
                0.0
            } else {
                previousRight + graphSlotGap(work, previous, node, nodeGap, edgeGap)
            }
            if (work.global[node] >= 0 && seenReal) {
                lower = graphMax(lower, realRight + nodeGap)
            }
            let preferred = if (fits) {
                values[node]
            } else {
                lower
            }
            let upper = if (let Some(width) <- budget) {
                if (fits) {
                    width - suffix[i]
                } else {
                    lower
                }
            } else {
                1.0e308
            }
            values[node] = graphMax(lower, graphMin(upper, preferred))
            previousRight = values[node] + graphCrossSize(work, node, horizontal)
            previous = node
            if (work.global[node] >= 0) {
                realRight = previousRight
                seenReal = true
            }
        }
    }
    return values
}

internal func graphConstrainRanksToWidth(state: GraphIndexedState, graph: GraphLocalGraph, ranks: Array<Int64>,
    scope: Int64, width: Float64): Unit {
    if (graphHorizontal(state.directions[scope])) {
        return
    }
    let order = ArrayList<Int64>()
    for (i in 0..ranks.size) {
        order.add(i)
    }
    sort(order, lessThan: {
        a, b => if (ranks[a] == ranks[b]) {
            if (graph.pinned[a] != graph.pinned[b]) {
                graph.pinned[a]
            } else {
                a < b
            }
        } else {
            ranks[a] < ranks[b]
        }
    })
    let used = HashMap<Int64, Float64>()
    let padding = if (scope == state.root) {
        state.options.padding
    } else {
        state.nodes[scope].padding
    }
    // Conservatively reserve distinct long-edge tracks before packing real
    // bodies; the later projection enforces their measured combined footprint.
    let available = graphMax(1.0, width - padding * 2.0 - state.options.edgeSpacing * Float64(graph.edges.size + 2))
    for (node in order) {
        var rank = ranks[node]
        if (graph.componentEntry[node] >= 0 && ranks[graph.componentEntry[node]] > rank) {
            rank = ranks[graph.componentEntry[node]]
        }
        for (e in graph.incoming[node]) {
            let edge = graph.edges[e]
            if (!state.feedback[edge.original]) {
                let minimum = ranks[edge.source] + edge.length
                if (minimum > rank) {
                    rank = minimum
                }
            }
        }
        for (e in graph.outgoing[node]) {
            let edge = graph.edges[e]
            if (state.feedback[edge.original]) {
                let minimum = ranks[edge.target] + edge.length
                if (minimum > rank) {
                    rank = minimum
                }
            }
        }
        let size = state.widths[graph.global[node]]
        while ((used.get(rank) ?? 0.0) > 0.0 && (used.get(rank) ?? 0.0) + state.options.nodeSpacing + size > available) {
            rank++
        }
        let old = used.get(rank) ?? 0.0
        used[rank] = old + (if (old > 0.0) {
            state.options.nodeSpacing
        } else {
            0.0
        }) + size
        ranks[node] = rank
        state.ranks[graph.global[node]] = rank
    }
}

internal func graphPhysicalPoint(cross: Float64, along: Float64, totalAlong: Float64, direction: GraphDirection,
    padding: Float64, header: Float64): GraphPoint {
    match (direction) {
        case GraphDirection.TB => GraphPoint(cross + padding, along + padding + header)
        case GraphDirection.BT => GraphPoint(cross + padding, totalAlong - along + padding + header)
        case GraphDirection.LR => GraphPoint(along + padding, cross + padding + header)
        case GraphDirection.RL => GraphPoint(totalAlong - along + padding, cross + padding + header)
    }
}

private func graphVirtualSlotRoom(node: Int64, cross: Array<Float64>, previous: Array<Int64>, next: Array<Int64>,
    clearBefore: Array<Float64>, clearAfter: Array<Float64>): (Float64, Float64) {
    return (if (previous[node] >= 0) {
            cross[previous[node]] + clearBefore[node]
        } else {
            -1.0e300
        }, if (next[node] >= 0) {
            cross[next[node]] - clearAfter[node]
        } else {
            1.0e300
        })
}

// the renderer alignLabels: a chain follows the endpoint with fewer free ends,
// constrained by its measured neighbours. Ordinary nodes remain fixed.
// The compound ER layout positions rank guides before it spreads the
// physical ends. Keep this separate from the ELK rank strategy itself.
internal func graphDefersFeedbackPortSpread(state: GraphIndexedState, scope: Int64): Bool {
    return !state.options.alignRankToEdges && state.algorithms[scope] == "elk" &&
        graphDirectionKey(state.directions[scope]) == "LR" &&
        graphPlacementPolicy(state, scope) == "BRANDES_KOEPF" &&
        state.scopeEdges[scope].iterator().any({edge => state.feedback[edge]})
}

private func graphAlignVirtualSlots(state: GraphIndexedState, graph: GraphLocalGraph, work: GraphLayerWork,
    cross: Array<Float64>, horizontal: Bool): Unit {
    var enabled = work.compoundFeedbackBands
    for (node in graph.global) {
        if (state.nodes[node].sideSpan.isSome()) {
            enabled = true
        }
    }
    if (!enabled) {
        return
    }
    // A turned compound retains the cross-axis node positions already
    // chosen by width fitting. Use balanced coordinates to rank candidate
    // label anchors while testing their room against the retained boxes.
    let balanced = if (work.compoundFeedbackBands && !horizontal) {
        graphBalancedCoordinates(state, work, horizontal, graphAlignmentPolicy(state.options))
    } else { Array<Float64>(0, repeat: 0.0) }
    let previous = Array<Int64>(work.global.size, repeat: -1)
    let next = Array<Int64>(work.global.size, repeat: -1)
    let clearBefore = Array<Float64>(work.global.size, repeat: 0.0)
    let clearAfter = Array<Float64>(work.global.size, repeat: 0.0)
    for (layer in work.layers) {
        for (i in 0..layer.size) {
            let node = layer[i]
            if (work.global[node] >= 0) {
                continue
            }
            let half = graphCrossSize(work, node, horizontal) / 2.0
            let label = work.widths[node] > 0.0 && work.heights[node] > 0.0
            if (i > 0) {
                let other = layer[i - 1]
                let otherHalf = graphCrossSize(work, other, horizontal) / 2.0
                let same = label == (work.widths[other] > 0.0 && work.heights[other] > 0.0)
                let gap = if (work.global[other] >= 0) {
                    (state.options.nodeSpacing + state.options.edgeSpacing) / 2.0
                } else if (same) {
                    state.options.edgeSpacing
                } else {
                    state.options.edgeSpacing / 2.0
                }
                previous[node] = other
                clearBefore[node] = otherHalf * 2.0 + gap + half
            }
            if (i + 1 < layer.size) {
                let other = layer[i + 1]
                let same = label == (work.widths[other] > 0.0 && work.heights[other] > 0.0)
                let gap = if (work.global[other] >= 0) {
                    (state.options.nodeSpacing + state.options.edgeSpacing) / 2.0
                } else if (same) {
                    state.options.edgeSpacing
                } else {
                    state.options.edgeSpacing / 2.0
                }
                next[node] = other
                clearAfter[node] = gap + half
            }
        }
    }
    let freeOut = Array<Int64>(graph.global.size, repeat: 0)
    let freeIn = Array<Int64>(graph.global.size, repeat: 0)
    for (edge in graph.edges) {
        if (!edge.sourceHeld) {
            if (state.feedback[edge.original]) {
                freeIn[edge.source]++
            } else {
                freeOut[edge.source]++
            }
        }
        if (!edge.targetHeld) {
            if (state.feedback[edge.original]) {
                freeOut[edge.target]++
            } else {
                freeIn[edge.target]++
            }
        }
    }
    for (i in 0..graph.edges.size) {
        let chain = ArrayList<Int64>()
        for (slot in work.edgeChains[i]) {
            if (work.occupiedBand[slot]) {
                chain.add(slot)
            }
        }
        if (chain.isEmpty()) {
            continue
        }
        let edge = graph.edges[i]
        let up = cross[edge.source] + graphCrossSize(work, edge.source, horizontal) / 2.0 + edge.sourceCrossOffset
        let down = cross[edge.target] + graphCrossSize(work, edge.target, horizontal) / 2.0 + edge.targetCrossOffset
        let upCount = if (edge.sourceHeld) {
            0
        } else {
            if (state.feedback[edge.original]) {
                freeIn[edge.source]
            } else {
                freeOut[edge.source]
            }
        }
        let downCount = if (edge.targetHeld) {
            0
        } else {
            if (state.feedback[edge.original]) {
                freeOut[edge.target]
            } else {
                freeIn[edge.target]
            }
        }
        var low = -1.0e300;
        var high = 1.0e300
        for (node in chain) {
            let room = graphVirtualSlotRoom(node, cross, previous, next, clearBefore, clearAfter)
            low = graphMax(low, room[0])
            high = graphMin(high, room[1])
        }
        let current = cross[chain[0]] + graphCrossSize(work, chain[0], horizontal) / 2.0
        let upFirst = if (upCount != downCount) {
            upCount < downCount
        } else if (!balanced.isEmpty() && edge.sourceHeld && edge.targetHeld && state.feedback[edge.original]) {
            let label = chain[0]
            let at = balanced[label] + graphCrossSize(work, label, horizontal) / 2.0
            let from = balanced[edge.source] + graphCrossSize(work, edge.source, horizontal) / 2.0 + edge.sourceCrossOffset
            let to = balanced[edge.target] + graphCrossSize(work, edge.target, horizontal) / 2.0 + edge.targetCrossOffset
            graphAbs(from - at) <= graphAbs(to - at)
        } else {
            graphAbs(up - current) <= graphAbs(down - current)
        }
        let first = if (upFirst) {
            up
        } else {
            down
        }
        let second = if (upFirst) {
            down
        } else {
            up
        }
        if (low <= high) {
            let value = if (first >= low && first <= high) {
                first
            } else if (second >= low && second <= high) {
                second
            } else {
                graphMax(low, graphMin(high, first))
            }
            for (node in chain) {
                cross[node] = value - graphCrossSize(work, node, horizontal) / 2.0
            }
        } else {
            for (node in chain) {
                let room = graphVirtualSlotRoom(node, cross, previous, next, clearBefore, clearAfter)
                if (room[0] <= room[1]) {
                    let value = if (first >= room[0] && first <= room[1]) {
                        first
                    } else if (second >= room[0] && second <= room[1]) {
                        second
                    } else {
                        graphMax(room[0], graphMin(room[1], first))
                    }
                    cross[node] = value - graphCrossSize(work, node, horizontal) / 2.0
                }
            }
        }
    }
}

// Pinned the renderer layered.ts1633-1681 pastLabels, after free-end settling.
// The real source/target arrays and every band point share this scope frame.
internal func graphApplyPastLabels(state: GraphIndexedState, plan: GraphPendingBands, sources: Array<GraphPoint>,
    targets: Array<GraphPoint>): Unit {
    let graph = plan.graph;
    let work = plan.work;
    let positions = plan.positions
    let localByEdge = HashMap<Int64, Int64>()
    for (i in 0..state.scopeEdges[plan.scope].size) {
        localByEdge[state.scopeEdges[plan.scope][i]] = i
    }
    let onLine = Array<Bool>(work.global.size, {i => !work.occupiedBand[i]})
    let levels = Array<Int64>(work.global.size, repeat: 0)
    for (r in 0..work.layers.size) {
        for (v in work.layers[r]) {
            levels[v] = r
        }
    }
    for (ei in 0..graph.edges.size) {
        if (plan.sourceLanes[ei].isSome()) {
            continue
        }
        let chain = work.edgeChains[ei]
        let edge = graph.edges[ei]
        let local = localByEdge[edge.original]
        let reversed = state.feedback[edge.original]
        let firstEnd = if (reversed) {
            targets[local]
        } else {
            sources[local]
        }
        let lastEnd = if (reversed) {
            sources[local]
        } else {
            targets[local]
        }
        for (j in 0..chain.size) {
            let d = chain[j]
            if (!work.labelOnlyBand[d] || work.widths[d] != 0.0 || work.heights[d] != 0.0) {
                continue
            }
            var first = j;
            var last = j
            while (first > 0 && onLine[chain[first - 1]]) {
                first--
            }
            while (last + 1 < chain.size && onLine[chain[last + 1]]) {
                last++
            }
            let above = if (first > 0) {
                positions[chain[first - 1]]
            } else {
                firstEnd
            }
            let below = if (last + 1 < chain.size) {
                positions[chain[last + 1]]
            } else {
                lastEnd
            }
            let from = if (plan.horizontal) {
                above.y
            } else {
                above.x
            }
            let to = if (plan.horizontal) {
                below.y
            } else {
                below.x
            }
            let lo = graphMin(from, to) - state.options.edgeSpacing
            let hi = graphMax(from, to) + state.options.edgeSpacing
            var free = true
            for (label in work.layers[levels[d]]) {
                if (work.global[label] < 0 && work.widths[label] > 0.0 && work.heights[label] > 0.0) {
                    let center = if (plan.horizontal) {
                        positions[label].y
                    } else {
                        positions[label].x
                    }
                    let half = graphCrossSize(work, label, plan.horizontal) / 2.0
                    if (center + half > lo && center - half < hi) {
                        free = false
                        break
                    }
                }
            }
            if (!free) {
                continue
            }
            onLine[d] = true
            let steps = Float64(last - first + 2)
            for (k in first..last + 1) {
                let v = chain[k];
                let point = positions[v]
                let cross = from + (to - from) * Float64(k - first + 1) / steps
                positions[v] = if (plan.horizontal) {
                    GraphPoint(point.x, cross)
                } else {
                    GraphPoint(cross, point.y)
                }
            }
        }
    }
    // Re-emit only these scope-local bands, preserving authored edge order and
    // feedback reversal. Own label bands/labelGuides are never omitted.
    for (i in 0..graph.edges.size) {
        let original = graph.edges[i].original
        let chain = work.edgeChains[i]
        state.guides[original].clear()
        if (let Some(lane) <- plan.sourceLanes[i]) {
            let band = chain[0]
            let point = positions[band]
            let source = sources[localByEdge[original]]
            let sign = match (state.directions[plan.scope]) {
                case GraphDirection.TB | GraphDirection.LR => 1.0
                case _ => -1.0
            }
            let half = plan.halves[band] * if (work.widths[band] == 0.0 && work.heights[band] == 0.0) { 2.0 } else { 1.0 }
            let top = sign * (plan.shifts[band] - half)
            let guides = state.guides[original]
            if (plan.horizontal) {
                let x = (source.x + point.x + top) / 2.0 + sign * lane
                graphAppendPoint(guides, GraphPoint(x, source.y))
                graphAppendPoint(guides, GraphPoint(x, point.y))
            } else {
                let y = (source.y + point.y + top) / 2.0 + sign * lane
                graphAppendPoint(guides, GraphPoint(source.x, y))
                graphAppendPoint(guides, GraphPoint(point.x, y))
            }
        }
        if (state.feedback[original]) {
            var j = chain.size
            while (j > 0) {
                j--
                let node = chain[j]
                if (!onLine[node]) {
                    graphAppendBandGuide(state, work, node, positions[node], plan.scope, original, plan.shifts[node],
                        plan.halves[node], true, true)
                }
            }
        } else {
            for (node in chain) {
                if (!onLine[node]) {
                    graphAppendBandGuide(state, work, node, positions[node], plan.scope, original, plan.shifts[node],
                        plan.halves[node], true, false)
                }
            }
        }
        if (let Some(lane) <- plan.terminalLanes[i]) {
            let guides = state.guides[original]
            if (!guides.isEmpty()) {
                let before = guides[guides.size - 1]
                let end = targets[localByEdge[original]]
                let direction = state.directions[plan.scope]
                let offset = match (direction) {
                    case GraphDirection.TB | GraphDirection.LR => lane
                    case _ => -lane
                }
                if (plan.horizontal) {
                    let x = (before.x + end.x) / 2.0 + offset
                    graphAppendPoint(guides, GraphPoint(x, before.y))
                    graphAppendPoint(guides, GraphPoint(x, end.y))
                } else {
                    let y = (before.y + end.y) / 2.0 + offset
                    graphAppendPoint(guides, GraphPoint(before.x, y))
                    graphAppendPoint(guides, GraphPoint(end.x, y))
                }
            }
        }
    }
}

// A measured virtual label occupies a rank band. Routes enter its top and
// leave its bottom; its centre is the text anchor, not an orthogonal bend.
private func graphAppendBandGuide(state: GraphIndexedState, work: GraphLayerWork, node: Int64, point: GraphPoint,
    scope: Int64, edge: Int64, shift: Float64, bandHalf: Float64, sliding: Bool, reversed: Bool): Unit {
    if (!sliding) {
        state.guides[edge].add(point);
        return
    }
    if (!work.occupiedBand[node]) {
        return
    }
    let half = bandHalf
    for (offset in if (reversed) {
        [half + shift, -half + shift]
    } else {
        [-half + shift, half + shift]
    }) {
        let band = match (state.directions[scope]) {
            case GraphDirection.TB => GraphPoint(point.x, point.y + offset)
            case GraphDirection.BT => GraphPoint(point.x, point.y - offset)
            case GraphDirection.LR => GraphPoint(point.x + offset, point.y)
            case GraphDirection.RL => GraphPoint(point.x - offset, point.y)
        }
        graphAppendPoint(state.guides[edge], band)
    }
}

private func graphCurvedBankGaps(state: GraphIndexedState, scope: Int64, graph: GraphLocalGraph, work: GraphLayerWork,
    cross: Array<Float64>, horizontal: Bool, base: Float64): Array<Float64> {
    if (state.algorithms[scope] != "elk" || state.options.mergeEdges || graph.edges.size < 2 ||
        graph.edges.size != state.scopeEdges[scope].size) {
        return []
    }
    // The unlabelled bank has no virtual guides, and sliding ports depend
    // only on cross-axis positions. Measure these before choosing rank gaps.
    for (edge in graph.edges) {
        if (!graphUsesCurvedBank(state, scope, edge.original)) {
            return []
        }
    }
    let boxes = state.scopeBoxes
    for (i in 0..graph.global.size) {
        boxes[graph.global[i]] = if (horizontal) {
            GraphNodeBox(0.0, cross[i], work.widths[i], work.heights[i])
        } else {
            GraphNodeBox(cross[i], 0.0, work.widths[i], work.heights[i])
        }
    }
    let (sources, targets) = graphSlidingPorts(state, scope, boxes)
    let level = Array<Int64>(work.global.size, repeat: 0)
    let banks = Array<ArrayList<(Float64, Float64)>>(work.layers.size, {_ => ArrayList<(Float64, Float64)>()})
    for (i in 0..work.layers.size) {
        for (node in work.layers[i]) {
            level[node] = i
        }
    }
    for (i in 0..graph.edges.size) {
        let edge = state.edges[state.scopeEdges[scope][i]]
        let a = graphPortPosition(boxes[edge.source], state.nodes[edge.source].outline, sources[i],
            graphCenter(boxes[edge.target]))
        let b = graphPortPosition(boxes[edge.target], state.nodes[edge.target].outline, targets[i],
            graphCenter(boxes[edge.source]))
        banks[level[graph.edges[i].target]].add(if (horizontal) { (a.y, b.y) } else { (a.x, b.x) })
    }
    let extra = Array<Float64>(banks.size, repeat: 0.0)
    for (k in 0..banks.size) {
        let bank = banks[k]
        // the renderer’s crossed bank leaves routes smooth when more long,
        // overlapping pieces cross than run together. Reserve room based on
        // physical port displacement, limited to three nominal rank gaps.
        if (bank.size > 400) {
            continue
        }
        var opposing = 0
        var alongside = 0
        var widest = 0.0
        for (i in 0..bank.size) {
            let a = bank[i]
            widest = graphMax(widest, graphAbs(a[1] - a[0]))
            if (graphAbs(a[1] - a[0]) <= base * 2.0) {
                continue
            }
            for (j in 0..i) {
                let b = bank[j]
                if (graphAbs(b[1] - b[0]) <= base * 2.0 || graphMin(a[0], a[1]) >= graphMax(b[0], b[1]) - 0.5 ||
                    graphMin(b[0], b[1]) >= graphMax(a[0], a[1]) - 0.5) {
                    continue
                }
                if ((a[0] < a[1]) != (b[0] < b[1])) {
                    opposing++
                } else if (graphAbs(a[0] - b[0]) >= 0.5 && graphAbs(a[1] - b[1]) >= 0.5) {
                    alongside++
                }
            }
        }
        if (opposing > alongside) {
            extra[k] = graphMax(0.0, graphMin(base * 3.0, widest / 2.0) - base)
        }
    }
    return extra
}

// the renderer separates long nested curves in an adjacent-rank fan with levels.
private func graphWideFanGap(state: GraphIndexedState, scope: Int64, graph: GraphLocalGraph, work: GraphLayerWork,
    cross: Array<Float64>, horizontal: Bool, nominal: Float64): Float64 {
    if (state.fanTracks.isEmpty() || state.algorithms[scope] != "dagre" || !state.options.spreadSidePortsFirst ||
        !state.options.orderContainersByMembers || work.layers.size != 2 || graph.edges.size < 3 ||
        graph.edges.size != state.scopeEdges[scope].size || graph.global.size != graph.edges.size + 1 ||
        work.layerValues[1] - work.layerValues[0] != 1.0 ||
        (!state.entryPortRanks.isEmpty() && (state.entryPortRanks[scope] || state.exitPortRanks[scope]))) {
        return 0.0
    }
    let first = graph.edges[0]
    let fromSource = graph.edges.iterator().all({edge => edge.source == first.source})
    if (!fromSource && graph.edges.iterator().any({edge => edge.target != first.target})) { return 0.0 }
    let peers = HashSet<Int64>()
    for (local in graph.edges) {
        let edge = state.edges[local.original]
        let peer = if (fromSource) { edge.target } else { edge.source }
        if (peers.contains(peer) || state.feedback[local.original] ||
            edge.labelWidth > 0.0 || edge.sourceLabelWidth > 0.0 || edge.targetLabelWidth > 0.0 ||
            !graphAutoPort(edge.sourcePort.side) || !graphAutoPort(edge.targetPort.side)) {
            return 0.0
        }
        peers.add(peer)
    }
    let boxes = state.scopeBoxes
    for (i in 0..graph.global.size) {
        let node = graph.global[i]
        if (state.nodes[node].container || graph.selfLoops[i]) { return 0.0 }
        boxes[node] = if (horizontal) { GraphNodeBox(0.0, cross[i], work.widths[i], work.heights[i]) }
            else { GraphNodeBox(cross[i], 0.0, work.widths[i], work.heights[i]) }
    }
    let (sourcePorts, targetPorts) = graphSlidingPorts(state, scope, boxes)
    let runs = Array<Float64>(graph.edges.size, repeat: 0.0)
    var common = 0.0
    for (i in 0..graph.edges.size) {
        let edge = state.edges[state.scopeEdges[scope][i]]
        let a = graphPortPosition(boxes[edge.source], state.nodes[edge.source].outline, sourcePorts[i],
            graphCenter(boxes[edge.target]))
        let b = graphPortPosition(boxes[edge.target], state.nodes[edge.target].outline, targetPorts[i],
            graphCenter(boxes[edge.source]))
        let source = if (horizontal) { a.y } else { a.x }
        let target = if (horizontal) { b.y } else { b.x }
        let anchor = if (fromSource) { source } else { target }
        if (i == 0) { common = anchor }
        if (graphAbs(anchor - common) >= 0.5) { return 0.0 }
        runs[i] = if (fromSource) { target - source } else { source - target }
    }
    let margin = 28.0
    let pitch = 12.0
    var most: Int64 = 0
    for (sign in [-1.0, 1.0]) {
        let pieces = ArrayList<Int64>()
        var wideCount: Int64 = 0
        for (i in 0..runs.size) {
            let run = runs[i] * sign
            if (run < 0.5) { continue }
            if (run > 2.0 * nominal) { wideCount++ }
            pieces.add(i)
        }
        if (wideCount < 2) { continue }
        sort(pieces, lessThan: {a, b => graphAbs(runs[a]) > graphAbs(runs[b])}, stable: true)
        most = max(most, pieces.size)
        for (i in 0..pieces.size) {
            let wide = i < wideCount
            let track = if (wide) { i } else { i - 1 }
            let id = state.scopeEdges[scope][pieces[i]]
            state.fanTracks[id] = Some(GraphWideFanTrack(margin + Float64(track) * pitch, fromSource, wide))
        }
    }
    return if (most > 0) { graphMax(0.0, 2.0 * margin + Float64(most - 1) * pitch - nominal) } else { 0.0 }
}

// Balance the two incoming lanes at a terminal rank. An edge entering
// from a parent's rank occupies a zero-width slot beside the preceding
// node, with half the node separation and half the edge separation.
private func graphBalanceEntryChannel(state: GraphIndexedState, scope: Int64, graph: GraphLocalGraph,
    work: GraphLayerWork, cross: Array<Float64>): (Int64, Float64) {
    if (scope == state.root || state.entryPortRanks.isEmpty() || !state.entryPortRanks[scope] ||
        graph.global.size != 2 || graph.edges.size != 1 ||
        graphDirectionKey(state.directions[scope]) != "TB") {
        return (-1, 0.0)
    }
    let relation = graph.edges[0]
    let target = graph.global[relation.target]
    let source = graph.global[relation.source]
    if (state.feedback[relation.original] || state.nodes[source].container || state.nodes[target].container) {
        return (-1, 0.0)
    }
    var incoming: Int64 = -1
    for (slot in state.inOffsets[target]..state.inOffsets[target + 1]) {
        let id = state.inEdges[slot]
        if (state.edgeScopes[id] != scope) {
            if (incoming >= 0) { return (-1, 0.0) }
            incoming = id
        }
    }
    if (incoming < 0) { return (-1, 0.0) }
    let outer = state.edges[incoming].source
    let parent = state.parents[scope]
    if (state.parents[outer] != parent || !state.nodes[outer].container ||
        graphDirectionKey(state.directions[parent]) != "TB") {
        return (-1, 0.0)
    }
    var parallel = false
    for (slot in state.outOffsets[outer]..state.outOffsets[outer + 1]) {
        parallel = parallel || state.edges[state.outEdges[slot]].target == scope
    }
    if (!parallel) { return (-1, 0.0) }
    let gap = (state.options.nodeSpacing + state.options.edgeSpacing) / 2.0
    let middle = cross[relation.target] + work.widths[relation.target] / 2.0
    let offset = (work.widths[relation.source] / 2.0 + gap) / 2.0
    let center = middle + offset
    cross[relation.source] = center - work.widths[relation.source] / 2.0
    if (work.labelSlots[0] >= 0) {
        let label = work.labelSlots[0]
        cross[label] = center - work.widths[label] / 2.0
    }
    return (incoming, middle - offset)
}

// the renderer leaves enough along-flow room for shallow transfers between
// held compound ports. Measure the run before placing the rank bands.
private func graphHeldTransferGaps(state: GraphIndexedState, graph: GraphLocalGraph,
    work: GraphLayerWork, cross: Array<Float64>, horizontal: Bool, rankGap: Float64): Array<Float64> {
    let gaps = Array<Float64>(work.layers.size, repeat: 0.0)
    let levels = Array<Int64>(work.global.size, repeat: 0)
    for (i in 0..work.layers.size) {
        for (v in work.layers[i]) { levels[v] = i }
    }
    let sourceBanks = HashMap<Int64, ArrayList<Int64>>()
    let laneCenters = Array<Float64>(graph.edges.size, repeat: 0.0)
    let borderOffsets = Array<Float64>(graph.edges.size, repeat: 0.0)
    for (i in 0..graph.edges.size) {
        let edge = graph.edges[i]
        let chain = work.edgeChains[i]
        if (!edge.sourceHeld || !edge.targetHeld || state.feedback[edge.original] || chain.size != 1) { continue }
        let band = chain[0]
        laneCenters[i] = cross[band] + graphCrossSize(work, band, horizontal) / 2.0
        let owner = state.edges[edge.original].source
        let bank = sourceBanks.get(owner).getOrDefault({=> ArrayList<Int64>()})
        if (bank.isEmpty()) { sourceBanks[owner] = bank }
        bank.add(i)
    }
    // As in a port-only child rank, ports are spaced in lane order
    // before measuring the runs between outer ranks.
    for ((_, bank) in sourceBanks) {
        sort(bank, lessThan: {a, b => laneCenters[a] < laneCenters[b]}, stable: true)
        for (i in 0..bank.size) {
            borderOffsets[bank[i]] = (Float64(i) - Float64(bank.size - 1) / 2.0) * 16.0
        }
    }
    for (i in 0..graph.edges.size) {
        let edge = graph.edges[i]
        let chain = work.edgeChains[i]
        if (!edge.sourceHeld || !edge.targetHeld || state.feedback[edge.original] || chain.size != 1) {
            continue
        }
        let band = chain[0]
        let from = levels[edge.source]
        let next = levels[band]
        if (next != from + 1) { continue }
        let origin = cross[edge.source] + graphCrossSize(work, edge.source, horizontal) / 2.0 + edge.sourceCrossOffset
        let run = graphAbs(origin + borderOffsets[i] - laneCenters[i])
        let nominal = rankGap * (work.layerValues[next] - work.layerValues[from])
        let required = graphMin(nominal * 3.0, run * 0.125)
        gaps[next] = graphMax(gaps[next], required - nominal)
    }
    return gaps
}

private func graphFlatFlowFeedbackWork(state: GraphIndexedState, graph: GraphLocalGraph, ranks: Array<Int64>,
    scope: Int64, horizontal: Bool, crossBudget: ?Float64): ?(GraphLayerWork, Array<Float64>) {
    if (let Some(edge) <- graphFlatFlowFeedbackEdge(state, graph, scope)) {
        let candidate = GraphLayerWork(state, graph, ranks, scope, flowFeedbackBands: true)
        if (graphSeedFlatFlowFeedbackOrder(candidate)) {
            let cross = graphProjectCrossBudget(candidate, graphBalancedCoordinates(state, candidate, horizontal, "BALANCED"),
                horizontal, state.options.nodeSpacing, state.options.edgeSpacing, crossBudget)
            if (graphFlatFlowFeedbackLaneFits(state, graph, candidate, edge, cross, horizontal)) {
                return Some((candidate, cross))
            }
        }
    }
    return None
}

internal func graphLayeredScope(state: GraphIndexedState, scope: Int64, widthTarget: ?Float64): Unit {
    let graph = GraphLocalGraph(state, scope)
    let ranks = graphAssignRanks(state, graph, scope)
    let scopeWidthTarget = if (graphPreserveTurnedFeedbackRanks(state, scope)) { None<Float64> } else { widthTarget }
    if (let Some(width) <- scopeWidthTarget) {
        graphConstrainRanksToWidth(state, graph, ranks, scope, width)
    }
    let horizontal = graphHorizontal(state.directions[scope])
    let targetPadding = if (scope == state.root) {
        state.options.padding
    } else {
        state.nodes[scope].padding
    }
    let crossBudget: ?Float64 = if (let Some(width) <- scopeWidthTarget) {
        if (!horizontal) {
            Some(graphMax(1.0, width - targetPadding * 2.0 - state.options.edgeSpacing * 2.0))
        } else {
            None
        }
    } else {
        None
    }
    var boundaryBanks: Array<GraphFlowBoundaryBank> = []
    let (work, cross) = if (let Some(candidate) <- graphFlatFlowFeedbackWork(state, graph, ranks, scope, horizontal, crossBudget)) {
        candidate
    } else {
        let work = GraphLayerWork(state, graph, ranks, scope)
        if (!graphTryDetachedFlowOrder(state, scope, graph, work)) {
            graphOrderLayers(state, work, scope)
        }
        boundaryBanks = graphSeedFlowBoundaryBanks(state, graph, work, scope)
        (work, graphPlaceCrossAxis(state, work, scope, state.options.nodeSpacing, maxCross: crossBudget))
    }
    if (!graphDefersFeedbackPortSpread(state, scope)) {
        graphAlignVirtualSlots(state, graph, work, cross, horizontal)
    }
    graphSettleFlowBoundaryForks(state, graph, work, scope, cross, horizontal)
    var sliding = work.compoundFeedbackBands || (state.options.orderedRelationPorts && state.algorithms[scope] == "dagre") ||
        (!state.entryChannels.isEmpty() &&
        state.scopeEdges[scope].iterator().any({edge => state.entryChannels[edge].isSome()}))
    for (node in graph.global) {
        if (state.nodes[node].sideSpan.isSome()) {
            sliding = true
        }
    }
    // Balanced directional candidates need one common origin after averaging.
    // reference's minX pass includes measured real and virtual slot bounds.
    if (sliding && !cross.isEmpty()) {
        var minimum = cross[0]
        for (value in cross) {
            minimum = graphMin(minimum, value)
        }
        for (i in 0..cross.size) {
            cross[i] -= minimum
        }
    }
    let (channel, channelX) = graphBalanceEntryChannel(state, scope, graph, work, cross)
    let alongSize = Array<Float64>(work.layers.size, repeat: 0.0)
    let centers = Array<Float64>(work.layers.size, repeat: 0.0)
    let rankGap = graphMax(state.options.rankSpacing, state.options.edgeSpacing * 2.0)
    let starGap = graphWideFanGap(state, scope, graph, work, cross, horizontal, rankGap)
    let fanGap = if (starGap > 0.0) { starGap } else {
        graphFlatFlowBankGap(state, scope, graph, work, cross, horizontal, rankGap)
    }
    let bankGaps = if (state.options.orderedRelationPorts && state.algorithms[scope] == "dagre") {
        graphHeldTransferGaps(state, graph, work, cross, horizontal, rankGap)
    } else {
        graphCurvedBankGaps(state, scope, graph, work, cross, horizontal, rankGap)
    }
    for (i in 0..work.layers.size) {
        for (node in work.layers[i]) {
            alongSize[i] = graphMax(alongSize[i], if (horizontal) {
                work.widths[node]
            } else {
                work.heights[node]
            })
        }
        centers[i] = if (i == 0) {
            alongSize[i] / 2.0
        } else {
            let distance = work.layerValues[i] - work.layerValues[i - 1]
            let extra = graphMax(fanGap, if (bankGaps.isEmpty()) { 0.0 } else { bankGaps[i] })
            let portGap = (i == 1 && (work.incomingBorderEdge >= 0 || graphBoundaryReserve(work.boundaryBands, true))) ||
                (i == work.layers.size - 1 && graphBoundaryReserve(work.boundaryBands, false))
            let separation = if (portGap) { state.options.compoundPortSpacing } else { rankGap }
            centers[i - 1] + alongSize[i - 1] / 2.0 + separation * distance + alongSize[i] / 2.0 + extra
        }
    }
    // reference626-629: a real-node or mixed-arrow rank keeps its centre.
    let levelByNode = Array<Int64>(work.global.size, repeat: 0)
    let hasReal = Array<Bool>(work.layers.size, repeat: false)
    let forwardHead = Array<Bool>(work.layers.size, repeat: false)
    let backwardHead = Array<Bool>(work.layers.size, repeat: false)
    let headRoom = Array<Float64>(work.layers.size, repeat: 0.0)
    for (level in 0..work.layers.size) {
        for (node in work.layers[level]) {
            levelByNode[node] = level
            if (work.global[node] >= 0) {
                hasReal[level] = true
            }
        }
    }
    for (i in 0..graph.edges.size) {
        let slot = work.labelSlots[i]
        if (slot >= 0) {
            let level = levelByNode[slot];
            let edge = graph.edges[i].original
            if (state.feedback[edge]) {
                backwardHead[level] = true
            } else {
                forwardHead[level] = true
            }
            headRoom[level] = graphMax(headRoom[level], state.edges[edge].targetClearance)
        }
    }
    let bandShift = Array<Float64>(work.global.size, repeat: 0.0)
    for (node in 0..work.global.size) {
        let level = levelByNode[node]
        if (sliding && !hasReal[level] && forwardHead[level] != backwardHead[level]) {
            bandShift[node] = headRoom[level] / 2.0 * if (backwardHead[level]) {
                1.0
            } else {
                -1.0
            }
        }
    }
    let useLabelBands = sliding && graphPlacementPolicy(state, scope) == "BRANDES_KOEPF"
    let sourceLanes: Array<?Float64> = if (useLabelBands) {
        graphSourceLanes(state, graph, work, cross, levelByNode, centers, alongSize, bandShift, horizontal)
    } else {
        []
    }
    var terminalLanes = Array<?Float64>(graph.edges.size, repeat: None<Float64>)
    if (useLabelBands && centers.size >= 2) {
        let last = centers.size - 1
        let gap = centers[last] - centers[last - 1] - (alongSize[last] + alongSize[last - 1]) / 2.0 +
            (if (forwardHead[last - 1] && !backwardHead[last - 1]) { headRoom[last - 1] / 2.0 } else { 0.0 })
        let (lanes, extra) = graphTerminalLanes(state, graph, work, cross, levelByNode, horizontal, gap)
        terminalLanes = lanes
        centers[last] += extra
    }
    let leadingPort = if (graphLegacyBoundaryReserve(state, scope, true) && work.incomingBorderEdge < 0 &&
        !graphBoundaryReserve(work.boundaryBands, true)) {
        state.options.compoundPortSpacing
    } else { 0.0 }
    let trailingPort = if (graphLegacyBoundaryReserve(state, scope, false) &&
        !graphBoundaryReserve(work.boundaryBands, false)) {
        state.options.compoundPortSpacing
    } else { 0.0 }
    let totalAlong = if (centers.isEmpty()) {
        0.0
    } else {
        centers[centers.size - 1] + alongSize[alongSize.size - 1] / 2.0 + leadingPort + trailingPort
    }
    var totalCross = 0.0
    for (i in 0..cross.size) {
        totalCross = graphMax(totalCross, cross[i] + graphCrossSize(work, i, horizontal))
    }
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
    var width = (if (horizontal) {
        totalAlong
    } else {
        totalCross
    }) + padding * 2.0
    var height = (if (horizontal) {
        totalCross
    } else {
        totalAlong
    }) + padding * 2.0 + header
    if (scope < state.root) {
        // Compound titles reserve the same inset as their painted position,
        // six pixels inside each of the two ordinary padding edges.
        let titlePadding = if (state.options.compoundPortSpacing > 0.0) {
            graphMax(0.0, padding - 6.0)
        } else { padding }
        width = graphMax(width, graphMax(state.nodes[scope].width, state.nodes[scope].headerWidth + titlePadding * 2.0))
        height = graphMax(height, state.nodes[scope].height)
    }
    let extraX = (width - ((if (horizontal) {
        totalAlong
    } else {
        totalCross
    }) + padding * 2.0)) / 2.0
    if (channel >= 0) {
        let source = graph.edges[0].source
        let y = centers[0] + work.heights[source] / 2.0 + leadingPort + padding + header
        state.entryChannels[channel] = GraphPoint(channelX + padding + extraX, y)
    }
    let positions = Array<GraphPoint>(work.global.size, {_ => GraphPoint(0.0, 0.0)})
    let dockDetachedGroups = state.options.spreadSidePortsFirst && state.algorithms[scope] == "dagre"
    // Keep the leading faces of a receive-only band and trailing faces of a
    // send-only band on the boundary used by the route solver.
    let dockFlowBanks = graphUsesBalancedFlowBanks(state, work, scope, graphPlacementPolicy(state, scope)) &&
        !graph.selfLoops.iterator().any({present => present})
    let projectedCompoundBank = !state.compoundRouted.isEmpty() &&
        state.scopeEdges[scope].iterator().any({edge => state.compoundRouted[edge]})
    for (i in 0..work.layers.size) {
        var arrives = false;
        var leaves = false
        var groupArrives = false
        var groupLeaves = false
        let detachedGroupBand = dockDetachedGroups && work.layers[i].iterator().any({node =>
            let owner = work.global[node]
            owner >= 0 && state.nodes[owner].container && work.incoming[node].isEmpty() && work.outgoing[node].isEmpty()
        })
        if ((useLabelBands || dockFlowBanks || detachedGroupBand) && state.options.alignRankToEdges) {
            for (node in work.layers[i]) {
                let owner = work.global[node]
                if (owner < 0) { continue }
                if (detachedGroupBand && state.nodes[owner].container) {
                    groupArrives = groupArrives || !work.incoming[node].isEmpty()
                    groupLeaves = groupLeaves || !work.outgoing[node].isEmpty()
                } else {
                    arrives = arrives || !work.incoming[node].isEmpty()
                    leaves = leaves || !work.outgoing[node].isEmpty()
                }
            }
        }
        for (node in work.layers[i]) {
            let owner = work.global[node]
            let detached = owner >= 0 && detachedGroupBand && state.nodes[owner].container &&
                work.incoming[node].isEmpty() && work.outgoing[node].isEmpty()
            // A detached box aligns to the rank face without moving a connected shell.
            let dockGroup = projectedCompoundBank && detached
            let incoming = if (dockGroup) { arrives || groupArrives } else { arrives }
            let outgoing = if (dockGroup) { leaves || groupLeaves } else { leaves }
            let along = if (owner >= 0 && incoming != outgoing &&
                (dockGroup || !detachedGroupBand || !state.nodes[owner].container)) {
                let size = if (horizontal) { work.widths[node] } else { work.heights[node] }
                centers[i] + (alongSize[i] - size) / 2.0 * (if (outgoing) { 1.0 } else { -1.0 })
            } else {
                centers[i]
            }
            let point = graphPhysicalPoint(cross[node] + graphCrossSize(work, node, horizontal) / 2.0, along + leadingPort,
                totalAlong, state.directions[scope], padding, header)
            positions[node] = GraphPoint(point.x + extraX, point.y)
            if (work.global[node] >= 0) {
                let original = work.global[node]
                // A self-loop's reserved rectangle extends right/bottom of the actual node.
                state.xs[original] = point.x + extraX - work.widths[node] / 2.0
                state.ys[original] = point.y - work.heights[node] / 2.0
            }
        }
    }
    let settledBanks = graphSettleFlowBoundaryBanks(state, boundaryBanks, positions, horizontal)
    graphRecordBoundaryPaths(state, work.boundaryBands, positions, levelByNode, alongSize, width, height,
        settledBanks: settledBanks)
    if (work.incomingBorderEdge >= 0) {
        let slots = work.incomingBorderSlots
        let path = ArrayList<GraphPoint>()
        path.add(GraphPoint(positions[slots[0]].x, 0.0))
        for (i in 1..slots.size) {
            let node = slots[i]
            let point = positions[node]
            let half = alongSize[levelByNode[node]] / 2.0
            path.add(GraphPoint(point.x, point.y - half))
            if (half > 0.0) { path.add(GraphPoint(point.x, point.y + half)) }
        }
        state.incomingBorderPaths[work.incomingBorderEdge] = Some(path.toArray())
    }
    for (i in 0..graph.edges.size) {
        let original = graph.edges[i].original
        let chain = work.edgeChains[i]
        if (state.feedback[original]) {
            var j = chain.size
            while (j > 0) {
                j--;
                graphAppendBandGuide(state, work, chain[j], positions[chain[j]], scope, original, bandShift[chain[j]],
                    alongSize[levelByNode[chain[j]]] * (if (work.labelOnlyBand[chain[j]] && work.heights[chain[j]] == 0.0 &&
                        work.widths[chain[j]] == 0.0) {
                        0.25
                    } else {
                        0.5
                    }), sliding, true)
            }
        } else {
            for (node in chain) {
                // A label in another edge's half-rank affects spacing without
                // forcing this edge to enter its otherwise empty slot.
                if ((work.flowFeedbackBands || work.compoundFeedbackBands) &&
                    work.labelOnlyBand[node] && node != work.labelSlots[i]) { continue }
                graphAppendBandGuide(state, work, node, positions[node], scope, original, bandShift[node],
                    alongSize[levelByNode[node]] * (if (work.labelOnlyBand[node] && work.heights[node] == 0.0 &&
                        work.widths[node] == 0.0) {
                        0.25
                    } else {
                        0.5
                    }), sliding, false)
            }
        }
        if (work.labelSlots[i] >= 0) {
            let slot = work.labelSlots[i];
            let p = positions[slot];
            let shift = bandShift[slot]
            if (work.compoundFeedbackBands && shift != 0.0) {
                state.labelHeadRoomApplied[original] = true
            }
            state.labelGuides[original] = if (sliding) {
                Some(match (state.directions[scope]) {
                    case GraphDirection.TB => GraphPoint(p.x, p.y + shift)
                    case GraphDirection.BT => GraphPoint(p.x, p.y - shift)
                    case GraphDirection.LR => GraphPoint(p.x + shift, p.y)
                    case GraphDirection.RL => GraphPoint(p.x - shift, p.y)
                })
            } else {
                Some(p)
            }
        }
    }
    if (useLabelBands) {
        let halves = Array<Float64>(work.global.size, {
            node => alongSize[levelByNode[node]] * if (work.labelOnlyBand[node] && work.heights[node] == 0.0 &&
                work.widths[node] == 0.0) {
                0.25
            } else {
                0.5
            }
        })
        state.pendingBands = GraphPendingBands(scope, graph, work, positions, bandShift, halves, horizontal,
            terminalLanes, sourceLanes)
    }
    state.widths[scope] = width
    state.heights[scope] = height
    state.virtualSlots += work.global.size - work.originalCount
}
