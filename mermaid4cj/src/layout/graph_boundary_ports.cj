package mermaid4cj.layout

import std.collection.{ArrayList, HashSet}
import std.sort.sort

internal class GraphBoundaryBand {
    GraphBoundaryBand(internal let port: GraphBoundaryPort, internal let inner: Int64,
        internal let leading: Bool, internal let ranks: Array<Float64>, internal let firstSlot: Int64) {}
}

// An aligned boundary port gets a zero-size terminal slot and one pass-through
// slot in each occupied rank that separates the border from its child.
internal func graphBoundaryBands(state: GraphIndexedState, scope: Int64, ranks: Array<Int64>,
    usedRanks: ArrayList<Float64>, firstSlot: Int64): Array<GraphBoundaryBand> {
    if (state.boundaryPorts.isEmpty() || state.boundaryPorts[scope].isEmpty() || usedRanks.isEmpty()) { return [] }
    let order = ArrayList<Float64>()
    for (rank in usedRanks) { order.add(rank) }
    sort(order)
    let ports = ArrayList<GraphBoundaryPort>()
    for ((_, port) in state.boundaryPorts[scope]) {
        if (state.compoundRouted[port.edge]) { ports.add(port) }
    }
    sort(ports, lessThan: {a, b =>
        if (a.edge != b.edge) { a.edge < b.edge } else { a.outgoing && !b.outgoing }
    })
    let direction = state.directions[scope]
    let start = graphSideKey(graphDirectionSide(direction, false))
    let end = graphSideKey(graphDirectionSide(direction, true))
    let result = ArrayList<GraphBoundaryBand>()
    var slot = firstSlot
    for (port in ports) {
        let inner = state.childOrdinal[port.inner]
        let side = graphSideKey(port.side)
        let leading = side == start
        let bandRanks = ArrayList<Float64>()
        if (leading || side == end) {
            let innerRank = Float64(ranks[inner])
            if (leading) { bandRanks.add(order[0] - 1.0) }
            for (rank in order) {
                if ((if (leading) { rank < innerRank } else { rank > innerRank }) &&
                    (bandRanks.isEmpty() || bandRanks[bandRanks.size - 1] != rank)) {
                    bandRanks.add(rank)
                }
            }
            if (!leading) { bandRanks.add(order[order.size - 1] + 1.0) }
        }
        result.add(GraphBoundaryBand(port, inner, leading, bandRanks.toArray(), slot))
        slot += bandRanks.size
    }
    return result.toArray()
}

// For a nested continuation, the settled child boundary supplies the held
// coordinate where this rank's last segment joins the child.
internal func graphBoundaryInnerOffset(state: GraphIndexedState, band: GraphBoundaryBand, horizontal: Bool): Float64 {
    let port = band.port
    if (let Some(inner) <- state.boundaryPort(port.inner, port.edge, port.outgoing) && !inner.path.isEmpty()) {
        return if (horizontal) {
            inner.path[0].y - state.heights[port.inner] / 2.0
        } else { inner.path[0].x - state.widths[port.inner] / 2.0 }
    }
    return 0.0
}

internal func graphAppendBoundaryBands(state: GraphIndexedState, scope: Int64, bands: Array<GraphBoundaryBand>,
    global: ArrayList<Int64>, modelOrder: ArrayList<Int64>, ranks: ArrayList<Float64>, widths: ArrayList<Float64>,
    heights: ArrayList<Float64>, sources: ArrayList<Int64>, targets: ArrayList<Int64>, offsets: ArrayList<Float64>,
    sourceKinds: ArrayList<Int64>, targetKinds: ArrayList<Int64>): Unit {
    let sideways = graphHorizontal(state.directions[scope])
    for (band in bands) {
        if (band.ranks.isEmpty()) { continue }
        let held = state.boundaryPort(band.port.inner, band.port.edge, band.port.outgoing).isSome()
        let offset = graphBoundaryInnerOffset(state, band, sideways)
        let kind: Int64 = if (held) { 0 } else if (band.port.outgoing) { 1 } else { 2 }
        var previous = if (band.leading) { -1 } else { band.inner }
        for (rank in band.ranks) {
            let slot = global.size
            global.add(-1)
            modelOrder.add(band.port.edge)
            ranks.add(rank)
            widths.add(0.0)
            heights.add(0.0)
            if (previous >= 0) {
                sources.add(previous)
                targets.add(slot)
                sourceKinds.add(if (previous == band.inner) { kind } else { 0 })
                targetKinds.add(0)
                offsets.add(if (previous == band.inner) { offset } else { 0.0 })
            }
            previous = slot
        }
        if (band.leading) {
            sources.add(previous)
            targets.add(band.inner)
            sourceKinds.add(0)
            targetKinds.add(kind)
            offsets.add(-offset)
        }
    }
}

internal func graphBoundaryReserve(bands: Array<GraphBoundaryBand>, leading: Bool): Bool {
    return bands.iterator().any({band => !band.ranks.isEmpty() && band.leading == leading})
}

internal func graphLegacyBoundaryReserve(state: GraphIndexedState, scope: Int64, leading: Bool): Bool {
    let legacy = if (leading) { state.legacyBoundaryEntry } else { state.legacyBoundaryExit }
    if (!legacy.isEmpty()) { return legacy[scope] }
    let raw = if (leading) { state.entryPortRanks } else { state.exitPortRanks }
    return !raw.isEmpty() && raw[scope]
}

// A direct group endpoint and a farther held endpoint share the fork's
// axis. The balanced solver spaces the long edge's slot beside the near
// group, using the mixed node-and-edge gap.
internal func graphHeldCompoundForkEdge(state: GraphIndexedState, scope: Int64): Int64 {
    if (!state.options.orderContainersByMembers || !state.options.spreadSidePortsFirst ||
        state.algorithms[scope] != "dagre" || !graphHorizontal(state.directions[scope]) ||
        state.childOffsets[scope + 1] - state.childOffsets[scope] != 3 || state.scopeEdges[scope].size != 2) {
        return -1
    }
    let first = state.scopeEdges[scope][0]
    let second = state.scopeEdges[scope][1]
    let a = state.edges[first]
    let b = state.edges[second]
    if (a.source != b.source || state.parents[a.source] != scope || state.nodes[a.source].container ||
        state.feedback[first] || state.feedback[second] || a.labelWidth > 0.0 || b.labelWidth > 0.0 ||
        !graphAutoPort(a.sourcePort.side) || !graphAutoPort(b.sourcePort.side) ||
        !graphAutoPort(a.targetPort.side) || !graphAutoPort(b.targetPort.side) ||
        state.parents[a.target] == scope && state.parents[b.target] == scope) { return -1 }
    let direct = if (state.parents[a.target] == scope) { a } else { b }
    let held = if (state.parents[a.target] == scope) { b } else { a }
    let heldId = if (state.parents[a.target] == scope) { second } else { first }
    if (state.parents[direct.target] != scope || !state.nodes[direct.target].container ||
        direct.minRankLength != 1 || held.minRankLength <= direct.minRankLength) { return -1 }
    let owner = state.childInScope(held.target, scope)
    if (owner == direct.target || owner == held.target || state.algorithms[owner] != "dagre") { return -1 }
    return heldId
}

internal func graphUseHeldCompoundFork(state: GraphIndexedState, scope: Int64, work: GraphLayerWork): Bool {
    if (work.global.size == work.originalCount) { return false }
    let heldId = graphHeldCompoundForkEdge(state, scope)
    if (heldId < 0) { return false }
    let owner = state.childInScope(state.edges[heldId].target, scope)
    if (let Some(port) <- state.boundaryPort(owner, heldId, false)) { return !port.path.isEmpty() }
    return false
}

internal func graphUsesProjectedCompoundBank(state: GraphIndexedState, scope: Int64): Bool {
    if (state.compoundRouted.isEmpty() || state.algorithms[scope] != "dagre") { return false }
    for (id in state.scopeEdges[scope]) {
        if (!state.compoundRouted[id] || !state.feedback[id]) { continue }
        let edge = state.edges[id]
        let source = state.childInScope(edge.source, scope)
        let target = state.childInScope(edge.target, scope)
        if (source < 0 || target < 0 || source == target || !state.nodes[source].container ||
            !state.nodes[target].container || source != edge.source || target == edge.target ||
            edge.labelWidth > 0.0) { continue }
        // The ordinary forward link shares its physical side with the held
        // return, even though the semantic endpoints differ.
        for (slot in state.outOffsets[target]..state.outOffsets[target + 1]) {
            let peer = state.outEdges[slot]
            let link = state.edges[peer]
            if (link.target == source && !state.feedback[peer] && link.labelWidth == 0.0 &&
                graphAutoPort(link.sourcePort.side) && graphAutoPort(link.targetPort.side)) { return true }
        }
    }
    return false
}

internal func graphCompoundSideSpan(state: GraphIndexedState, projected: Bool, node: Int64,
    crossSize: Float64): ?Float64 {
    let body = state.nodes[node]
    if (projected && body.container) { return Some(graphMax(0.0, crossSize - 2.0 * body.padding)) }
    return body.sideSpan
}

private struct GraphProjectedEnd {
    GraphProjectedEnd(let local: Int64, let source: Bool, let held: Bool, let cross: Float64, let guide: Float64) {}
}

// Keep the measured guided lanes fixed. A compound moves only when its
// nearby ends agree on one translation and the measured rank still fits.
internal func graphSnapProjectedCompoundBank(state: GraphIndexedState, scope: Int64, boxes: Array<GraphNodeBox>,
    settled: (Array<GraphPort>, Array<GraphPort>)): Unit {
    if (state.options.availableWidth.isSome()) { return }
    let horizontal = graphHorizontal(state.directions[scope])
    let direction = state.directions[scope]
    let ids = state.scopeEdges[scope]
    let shifts = Array<Float64>(state.nodes.size, repeat: 0.0)
    for (slot in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
        let owner = state.children[slot]
        if (!state.nodes[owner].container) { continue }
        let box = boxes[owner]
        let origin = if (horizontal) { box.y } else { box.x }
        let size = if (horizontal) { box.height } else { box.width }
        let span = graphCompoundSideSpan(state, true, owner, size) ?? 0.0
        if (span <= 0.0) { continue }
        var shift: ?Float64 = None
        var agrees = true
        var votes = 0
        for (forward in [false, true]) {
            let bank = ArrayList<GraphProjectedEnd>()
            let side = graphDirectionSide(direction, forward)
            for (local in 0..ids.size) {
                let id = ids[local]
                let edge = state.edges[id]
                let source = (forward != state.feedback[id])
                let endpoint = if (source) { edge.source } else { edge.target }
                if (state.childInScope(endpoint, scope) != owner) { continue }
                let guides = state.guides[id]
                if (guides.isEmpty()) { continue }
                let guide = guides[if (source) { 0 } else { guides.size - 1 }]
                let aim = if (horizontal) { guide.y } else { guide.x }
                if (endpoint != owner) {
                    if (let Some(port) <- state.boundaryPort(owner, id, source) && !port.path.isEmpty()) {
                        let point = port.path[0]
                        let cross = origin + (if (horizontal) { point.y } else { point.x })
                        bank.add(GraphProjectedEnd(local, source, true, cross, aim))
                    }
                    continue
                }
                let authored = if (source) { edge.sourcePort } else { edge.targetPort }
                if (!graphAutoPort(authored.side)) { continue }
                let port = if (source) { settled[0][local] } else { settled[1][local] }
                let point = graphPortPosition(box, state.nodes[owner].outline, port, graphCenter(box))
                bank.add(GraphProjectedEnd(local, source, false, if (horizontal) { point.y } else { point.x }, aim))
            }
            var free = 0
            for (end in bank) {
                if (!end.held) { free++ }
            }
            for (end in bank) {
                var cross = end.cross
                if (!end.held && free == 1) {
                    let mid = origin + size / 2.0
                    var low = mid - span / 2.0
                    var high = mid + span / 2.0
                    for (held in bank) {
                        if (!held.held) { continue }
                        if (held.guide < end.guide) { low = graphMax(low, held.cross + 16.0) }
                        else { high = graphMin(high, held.cross - 16.0) }
                    }
                    if (low <= high) {
                        cross = graphMax(low, graphMin(high, cross))
                        let port = GraphPort(side, offset: (cross - origin) / size)
                        if (end.source) { settled[0][end.local] = port }
                        else { settled[1][end.local] = port }
                    }
                }
                let delta = end.guide - cross
                if (graphAbs(delta) > 12.0) { continue }
                if (let Some(previous) <- shift && graphAbs(previous - delta) > 0.02) { agrees = false }
                shift = Some(delta)
                votes++
            }
        }
        if (agrees && votes >= 2 && let Some(delta) <- shift && graphAbs(delta) >= 0.01 &&
            graphCanSnapCompound(state, scope, owner, box, boxes, shifts, delta, horizontal)) {
            shifts[owner] = delta
        }
    }
    let padding = if (scope == state.root) { state.options.padding } else { state.nodes[scope].padding }
    for (slot in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
        let node = state.children[slot]
        if (shifts[node] == 0.0) { continue }
        if (horizontal) {
            state.ys[node] += shifts[node]
            state.heights[scope] = graphMax(state.heights[scope], state.ys[node] + state.heights[node] + padding)
        } else {
            state.xs[node] += shifts[node]
            state.widths[scope] = graphMax(state.widths[scope], state.xs[node] + state.widths[node] + padding)
        }
    }
}

private func graphCanSnapCompound(state: GraphIndexedState, scope: Int64, owner: Int64, box: GraphNodeBox,
    boxes: Array<GraphNodeBox>, shifts: Array<Float64>, delta: Float64, horizontal: Bool): Bool {
    let origin = (if (horizontal) { box.y } else { box.x }) + delta
    let size = if (horizontal) { box.height } else { box.width }
    let along = if (horizontal) { box.x } else { box.y }
    let length = if (horizontal) { box.width } else { box.height }
    let padding = if (scope == state.root) { state.options.padding } else { state.nodes[scope].padding }
    if (origin < padding) { return false }
    for (slot in state.childOffsets[scope]..state.childOffsets[scope + 1]) {
        let other = state.children[slot]
        if (other == owner || state.ranks[other] != state.ranks[owner]) { continue }
        let peer = boxes[other]
        let start = (if (horizontal) { peer.y } else { peer.x }) + shifts[other]
        let end = start + (if (horizontal) { peer.height } else { peer.width })
        let gap = state.options.nodeSpacing - 0.01
        if (origin < end + gap && origin + size + gap > start) { return false }
    }
    let gap = (state.options.nodeSpacing + state.options.edgeSpacing) / 2.0 - 0.01
    for (id in state.scopeEdges[scope]) {
        for (guide in state.guides[id]) {
            let step = if (horizontal) { guide.x } else { guide.y }
            let at = if (horizontal) { guide.y } else { guide.x }
            if (step > along && step < along + length && at > origin - gap && at < origin + size + gap) { return false }
        }
    }
    return true
}

// Keep an ordinary local end and an aligned boundary end in the same bank.
// Their settled neighbors determine the order used by the layered spread.
private func graphBoundaryPairPort(state: GraphIndexedState, band: GraphBoundaryBand,
    positions: Array<GraphPoint>, box: GraphNodeBox): GraphPort {
    let port = band.port
    let node = port.inner
    let scope = state.parents[node]
    let direction = state.directions[scope]
    let horizontal = graphHorizontal(direction)
    let side = graphSideKey(port.side)
    let middle = GraphPort(port.side)
    if (band.ranks.isEmpty() || state.nodes[node].container ||
        (state.nodes[node].sideSpan ?? 0.0) <= 0.0) { return middle }
    for ((_, other) in state.boundaryPorts[scope]) {
        if (other.edge != port.edge && other.inner == node && graphSideKey(other.side) == side) { return middle }
    }
    var partner: Int64 = -1
    var partnerAtSource = false
    var peer: Int64 = -1
    for (atSource in [true, false]) {
        let offsets = if (atSource) { state.outOffsets } else { state.inOffsets }
        let edges = if (atSource) { state.outEdges } else { state.inEdges }
        for (at in offsets[node]..offsets[node + 1]) {
            let id = edges[at]
            if (id == port.edge || state.edgeScopes[id] != scope) { continue }
            let edge = state.edges[id]
            if (edge.source == edge.target) { return middle }
            let localSide = graphDirectionSide(direction, atSource != state.feedback[id])
            if (graphSideKey(localSide) != side) { continue }
            let ordinaryPort = if (atSource) { edge.sourcePort } else { edge.targetPort }
            let neighbor = if (atSource) { edge.target } else { edge.source }
            if (partner >= 0 || !graphAutoPort(ordinaryPort.side) || state.parents[neighbor] != scope ||
                state.nodes[neighbor].container) { return middle }
            partner = id
            partnerAtSource = atSource
            peer = neighbor
        }
    }
    if (partner < 0) { return middle }
    let nextSlot = if (band.leading) { band.firstSlot + band.ranks.size - 1 } else { band.firstSlot }
    let point = positions[nextSlot]
    let virtualCross = if (horizontal) { point.y } else { point.x }
    let ordinary = if (horizontal) { state.ys[peer] + state.heights[peer] / 2.0 }
        else { state.xs[peer] + state.widths[peer] / 2.0 }
    let size = if (horizontal) { box.height } else { box.width }
    if (size <= 0.0) { return middle }
    let span = graphMin(size, state.nodes[node].sideSpan ?? 0.0)
    // Indistinguishable neighbor centers carry no stable side order.
    if (graphAbs(virtualCross - ordinary) < 0.5) { return middle }
    let amount = graphMin(16.0, span) / (2.0 * size)
    let delta = if (virtualCross < ordinary) { -amount } else { amount }
    let opposite = GraphPort(port.side, offset: 0.5 - delta)
    if (partnerAtSource) { state.boundaryPeerSources[partner] = Some(opposite) }
    else { state.boundaryPeerTargets[partner] = Some(opposite) }
    return GraphPort(port.side, offset: 0.5 + delta)
}

internal func graphRecordBoundaryPaths(state: GraphIndexedState, bands: Array<GraphBoundaryBand>,
    positions: Array<GraphPoint>, levels: Array<Int64>, sizes: Array<Float64>, width: Float64, height: Float64,
    settledBanks!: Array<GraphFlowBoundaryBank> = []): Unit {
    if (bands.isEmpty()) { return }
    let attachments = Array<GraphPoint>(bands.size, {
        i =>
            let band = bands[i]
            let port = band.port
            let box = GraphNodeBox(state.xs[port.inner], state.ys[port.inner],
                state.widths[port.inner], state.heights[port.inner])
            if (let Some(inner) <- state.boundaryPort(port.inner, port.edge, port.outgoing) && !inner.path.isEmpty()) {
                return GraphPoint(box.x + inner.path[0].x, box.y + inner.path[0].y)
            }
            let local = port.attachment ?? graphFlowBoundaryBankPort(settledBanks, band) ??
                graphBoundaryPairPort(state, band, positions, box)
            graphPortPosition(box, state.nodes[port.inner].outline, local, graphCenter(box))
    })
    let anchors = Array<GraphPoint>(bands.size, {
        i => if (bands[i].ranks.isEmpty()) { attachments[i] } else { positions[graphBoundaryEndSlot(bands[i])] }
    })
    graphAlignBoundaryTerminals(bands, positions, levels, attachments, anchors, width, height)
    for (i in 0..bands.size) {
        let band = bands[i]
        let port = band.port
        let attach = attachments[i]
        let endSlot = graphBoundaryEndSlot(band)
        let anchor = anchors[i]
        let boundary = match (port.side) {
            case GraphSide.Top => GraphPoint(anchor.x, 0.0)
            case GraphSide.Bottom => GraphPoint(anchor.x, height)
            case GraphSide.Left => GraphPoint(0.0, anchor.y)
            case GraphSide.Right => GraphPoint(width, anchor.y)
            case _ => anchor
        }
        let path = ArrayList<GraphPoint>()
        graphAppendPoint(path, boundary)
        for (j in 1..band.ranks.size) {
            let slot = if (band.leading) { endSlot + j } else { endSlot - j }
            let point = positions[slot]
            let half = sizes[levels[slot]] / 2.0
            match (port.side) {
                case GraphSide.Top =>
                    graphAppendPoint(path, GraphPoint(point.x, point.y - half))
                    graphAppendPoint(path, GraphPoint(point.x, point.y + half))
                case GraphSide.Bottom =>
                    graphAppendPoint(path, GraphPoint(point.x, point.y + half))
                    graphAppendPoint(path, GraphPoint(point.x, point.y - half))
                case GraphSide.Left =>
                    graphAppendPoint(path, GraphPoint(point.x - half, point.y))
                    graphAppendPoint(path, GraphPoint(point.x + half, point.y))
                case GraphSide.Right =>
                    graphAppendPoint(path, GraphPoint(point.x + half, point.y))
                    graphAppendPoint(path, GraphPoint(point.x - half, point.y))
                case _ => ()
            }
        }
        graphAppendPoint(path, attach)
        port.path = path.toArray()
    }
}

private func graphBoundaryEndSlot(band: GraphBoundaryBand): Int64 {
    return if (band.leading) { band.firstSlot } else { band.firstSlot + band.ranks.size - 1 }
}

// Match the port-only rank to its adjacent held points as one bank.
// Moving only some ports could make them cross within the boundary gap.
private func graphAlignBoundaryTerminals(bands: Array<GraphBoundaryBand>, positions: Array<GraphPoint>,
    levels: Array<Int64>, attachments: Array<GraphPoint>, anchors: Array<GraphPoint>, width: Float64, height: Float64): Unit {
    for (leading in [true, false]) {
        let bank = ArrayList<Int64>()
        let owners = HashSet<Int64>()
        for (i in 0..bands.size) {
            let band = bands[i]
            if (band.leading != leading || band.ranks.isEmpty()) { continue }
            bank.add(i)
            owners.add(band.port.inner)
        }
        if (bank.size < 2 || owners.size != bank.size) { continue }
        let first = bands[bank[0]]
        let rank = levels[graphBoundaryEndSlot(first)]
        let side = graphSideKey(first.port.side)
        if (bank.iterator().any({i => graphSideKey(bands[i].port.side) != side ||
            levels[graphBoundaryEndSlot(bands[i])] != rank})) { continue }
        var count: Int64 = 0
        for (level in levels) {
            if (level == rank) { count++ }
        }
        if (count != bank.size) { continue }
        let horizontal = side == "left" || side == "right"
        let extent = if (horizontal) { height } else { width }
        sort(bank, lessThan: {a, b =>
            if (horizontal) { anchors[a].y < anchors[b].y } else { anchors[a].x < anchors[b].x }
        }, stable: true)
        let aligned = ArrayList<Float64>()
        for (i in bank) {
            let band = bands[i]
            let slot = graphBoundaryEndSlot(band)
            let point = if (band.ranks.size > 1) { positions[slot + (if (leading) { 1 } else { -1 })] }
                else { attachments[i] }
            let cross = if (horizontal) { point.y } else { point.x }
            if (cross < 0.0 || cross > extent || (!aligned.isEmpty() && cross < aligned[aligned.size - 1] + 1.0)) {
                break
            }
            aligned.add(cross)
        }
        if (aligned.size != bank.size) { continue }
        for (i in 0..bank.size) {
            let slot = bank[i]
            let previous = anchors[slot]
            anchors[slot] = if (horizontal) { GraphPoint(previous.x, aligned[i]) }
                else { GraphPoint(aligned[i], previous.y) }
        }
    }
}

// Compose the three already-positioned parts in source order. Boundary paths
// themselves are stored border-first to keep the held parent coordinate stable.
internal func graphComposeBoundaryPath(state: GraphIndexedState, scope: Int64, id: Int64,
    boxes: Array<GraphNodeBox>, obstacles: GraphObstacleIndex, source: GraphPoint, target: GraphPoint): Array<GraphPoint> {
    if (state.compoundRouted.isEmpty() || !state.compoundRouted[id]) { return [] }
    let edge = state.edges[id]
    let outerSource = state.childInScope(edge.source, scope)
    let outerTarget = state.childInScope(edge.target, scope)
    let path = ArrayList<GraphPoint>()
    let targetTail = ArrayList<GraphPoint>()
    var group = state.parents[edge.source]
    var found = false
    while (group != scope) {
        if (let Some(port) <- state.boundaryPort(group, id, true) && !port.path.isEmpty()) {
            var i = port.path.size
            while (i > 0) {
                i--
                let point = port.path[i]
                graphAppendPoint(path, GraphPoint(boxes[group].x + point.x, boxes[group].y + point.y))
            }
            found = true
        } else { return [] }
        group = state.parents[group]
    }
    if (!found) { graphAppendPoint(path, source) }
    group = state.parents[edge.target]
    while (group != scope) {
        if (let Some(port) <- state.boundaryPort(group, id, false) && !port.path.isEmpty()) {
            var i = port.path.size
            while (i > 0) {
                i--
                let point = port.path[i]
                graphAppendPoint(targetTail, GraphPoint(boxes[group].x + point.x, boxes[group].y + point.y))
            }
        } else { return [] }
        group = state.parents[group]
    }
    if (targetTail.isEmpty()) { graphAppendPoint(targetTail, target) }
    let direction = state.directions[scope]
    let start = graphAlong(path[path.size - 1], direction)
    let end = graphAlong(targetTail[targetTail.size - 1], direction)
    let after = if (start <= end) { 1.0 } else { -1.0 }
    if (outerSource != outerTarget) {
        for (guide in state.guides[id]) {
            let along = graphAlong(guide, direction)
            if ((along - start) * after > 0.0 && (end - along) * after > 0.0) { graphAppendPoint(path, guide) }
        }
    }
    var right = targetTail.size
    while (right > 0) {
        right--
        graphAppendPoint(path, targetTail[right])
    }
    for (i in 1..path.size) {
        if (obstacles.firstHit(path[i - 1], path[i], id, 0.0, throughGroupTitle: true) >= 0) { return [] }
    }
    return path.toArray()
}
