package mermaid4cj.layout

import std.collection.{ArrayList, HashSet, HashMap}
import std.sort.sort
import mermaid4cj.core.MermaidDiagnostic

internal func graphPlanBoundaryKeys(state: GraphIndexedState): Array<?Float64> {
    if (state.edges.size > 500 || state.options.forceNodeModelOrder ||
        state.options.considerModelOrder != "NODES_AND_EDGES") { return [] }
    let direction = state.directions[state.root]
    let flow = graphDirectionKey(direction)
    var ports: Int64 = 0
    var orderedBank = false
    for (scope in state.scopes) {
        if (state.algorithms[scope] != "dagre" || graphDirectionKey(state.directions[scope]) != flow) { return [] }
        ports += state.boundaryPorts[scope].size
        let leading = graphSideKey(graphDirectionSide(direction, false))
        let trailing = graphSideKey(graphDirectionSide(direction, true))
        var front = 0
        var back = 0
        for ((_, port) in state.boundaryPorts[scope]) {
            if (!state.compoundRouted[port.edge]) { continue }
            let side = graphSideKey(port.side)
            if (side == leading) { front++ }
            if (side == trailing) { back++ }
        }
        orderedBank = orderedBank || front > 1 || back > 1
    }
    if (!orderedBank || ports > 400) { return [] }
    let flatNodes = ArrayList<GraphNode>()
    let flatIndex = Array<Int64>(state.nodes.size, repeat: -1)
    for (i in 0..state.nodes.size) {
        let node = state.nodes[i]
        if (node.container) { continue }
        flatIndex[i] = flatNodes.size
        flatNodes.add(GraphNode(node.width, node.height))
    }
    let flatEdges = ArrayList<GraphEdge>()
    for (edge in state.edges) {
        let source = flatIndex[edge.source]
        let target = flatIndex[edge.target]
        if (source < 0 || target < 0 || source == target) { continue }
        flatEdges.add(GraphEdge(source, target, labelWidth: edge.labelWidth, labelHeight: edge.labelHeight,
            minRankLength: edge.minRankLength))
    }
    if (flatEdges.isEmpty()) { return [] }
    let options = GraphLayoutOptions(direction: direction, nodeSpacing: state.options.nodeSpacing,
        edgeSpacing: state.options.edgeSpacing, rankSpacing: state.options.rankSpacing,
        compoundPortSpacing: state.options.compoundPortSpacing, orderedRelationPorts: true,
        minimizeFlatCrossings: state.options.minimizeFlatCrossings)
    let flat = GraphIndexedState(flatNodes.toArray(), flatEdges.toArray(), options, ArrayList<MermaidDiagnostic>())
    let graph = GraphLocalGraph(flat, flat.root)
    let ranks = graphAssignRanks(flat, graph, flat.root)
    let work = GraphLayerWork(flat, graph, ranks, flat.root)
    if(state.options.minimizeFlatCrossings){
        graphSweepOrder(work,false)
        graphOrderFlatRanks(work,hierarchy:Some(GraphFlatHierarchy(state,work,flatIndex)))
    }else{graphOrderLayers(flat, work, flat.root)}
    let horizontal = graphHorizontal(direction)
    let positions = graphBalancedCoordinates(flat, work, horizontal, graphAlignmentPolicy(options))
    let keys = Array<?Float64>(state.nodes.size, {_ => None})
    let sums = Array<Float64>(state.nodes.size, repeat: 0.0)
    let counts = Array<Int64>(state.nodes.size, repeat: 0)
    for (node in 0..state.nodes.size) {
        let at = flatIndex[node]
        if (at < 0) { continue }
        let key = positions[at] + graphCrossSize(work, at, horizontal) / 2.0
        keys[node] = Some(key)
        var group = state.parents[node]
        while (group != state.root) {
            sums[group] += key
            counts[group]++
            group = state.parents[group]
        }
    }
    for (node in 0..keys.size) {
        if (counts[node] > 0) { keys[node] = Some(sums[node] / Float64(counts[node])) }
    }
    return keys
}

private func graphBlendBoundaryKey(inner: ?Float64, outer: ?Float64, start: Float64, end: Float64,
    rank: Float64): ?Float64 {
    if (let Some(a) <- inner && let Some(b) <- outer && start != end) {
        return Some(a + (b - a) * (rank - start) / (end - start))
    }
    return None
}

// Independent local ordering is the baseline. Keep the shell's keyed port
// order during the candidate sweep, then compare the solved crossing counts.
internal func graphSelectBoundaryOrder(state: GraphIndexedState, work: GraphLayerWork,
    sweep: (Array<Bool>) -> Unit): Bool {
    let globalKeys = state.compoundOrderKeys
    if (globalKeys.isEmpty() || work.boundaryBands.size < 2 || work.layers.size < 2) { return false }
    let keys = Array<?Float64>(work.global.size, {
        i => if (work.global[i] >= 0) { globalKeys[work.global[i]] } else { None }
    })
    let terminalOwners = Array<Int64>(work.global.size, repeat: -1)
    for (band in work.boundaryBands) {
        if (band.ranks.isEmpty()) { continue }
        let port = band.port
        let edge = state.edges[port.edge]
        let remote = if (port.outgoing) { edge.target } else { edge.source }
        let entry = if (band.leading) { 0 } else { band.ranks.size - 1 }
        let anchor = band.ranks[entry]
        terminalOwners[band.firstSlot + entry] = port.inner
        for (i in 0..band.ranks.size) {
            keys[band.firstSlot + i] = if (i == entry) { globalKeys[remote] } else {
                graphBlendBoundaryKey(globalKeys[port.inner], globalKeys[remote], work.ranks[band.inner], anchor,
                    band.ranks[i])
            }
        }
    }
    let fixed = Array<Bool>(work.layers.size, repeat: false)
    for (i in [0, work.layers.size - 1]) {
        let layer = work.layers[i]
        if (layer.size < 2 || !layer.iterator().all({node => terminalOwners[node] >= 0 && keys[node].isSome()})) {
            continue
        }
        // Siblings of one inner node use that node's settled port bank.
        // Remote columns constrain only separable branches.
        let owners = HashSet<Int64>()
        for (node in layer) { owners.add(terminalOwners[node]) }
        fixed[i] = (state.options.minimizeFlatCrossings || owners.size == layer.size) &&
            layer.iterator().any({node => keys[node] != keys[layer[0]]})
    }
    if (!fixed[0] && !fixed[fixed.size - 1]) { return false }
    let seed = Array<Array<Int64>>(work.layers.size, {i => work.layers[i].toArray()})
    sweep([])
    let baseline = Array<Array<Int64>>(work.layers.size, {i => work.layers[i].toArray()})
    let before = graphBoundaryRankCrossings(work)
    graphRestoreBoundaryRanks(work, seed)
    for (layer in work.layers) {
        if (layer.size > 1 && layer.iterator().all({node => keys[node].isSome()})) {
            sort(layer, lessThan: {a, b => keys[a].getOrThrow() < keys[b].getOrThrow()}, stable: true)
        }
    }
    sweep(fixed)
    if (graphBoundaryRankCrossings(work) > before) { graphRestoreBoundaryRanks(work, baseline) }
    return true
}

private func graphRestoreBoundaryRanks(work: GraphLayerWork, order: Array<Array<Int64>>): Unit {
    for (i in 0..order.size) {
        let layer = work.layers[i]
        layer.clear()
        for (node in order[i]) { layer.add(node) }
    }
}

private func graphBoundaryRankCrossings(work: GraphLayerWork): Int64 {
    let levels = Array<Int64>(work.global.size, repeat: 0)
    let offsets = Array<Int64>(work.global.size, repeat: 0)
    for (i in 0..work.layers.size) {
        let row = work.layers[i]
        for (j in 0..row.size) {
            levels[row[j]] = i
            offsets[row[j]] = j + 1
        }
    }
    var crossings: Int64 = 0
    for (i in 1..work.layers.size) {
        if (work.layers[i - 1].size < 2 || work.layers[i].size < 2) { continue }
        let counts = Array<Int64>(work.layers[i].size + 1, repeat: 0)
        var seen: Int64 = 0
        for (source in work.layers[i - 1]) {
            let ends = work.outgoing[source]
            for (target in ends) {
                if (levels[target] != i) { continue }
                var at = offsets[target]
                var preceding: Int64 = 0
                while (at > 0) {
                    preceding += counts[at]
                    at -= at & -at
                }
                crossings += seen - preceding
            }
            // Ends with the same source or target do not cross each other.
            for (target in ends) {
                if (levels[target] != i) { continue }
                var at = offsets[target]
                while (at < counts.size) {
                    counts[at]++
                    at += at & -at
                }
                seen++
            }
        }
    }
    return crossings
}

// Flat graphs without compound ports use the two alternating barycenter sweeps
// in the renderer’s reduceCrossings. A node without neighbors on the swept side stays put.
internal func graphOrderFlatRanks(work: GraphLayerWork,hierarchy!:?GraphFlatHierarchy=None): Unit {
    if(let Some(tree)<-hierarchy){
        let key=Array<Float64>(work.global.size,repeat:0.0)
        for(row in work.layers){for(i in 0..row.size){key[row[i]]=Float64(i)};tree.order(row,key)}
    }
    let initial = Array<Array<Int64>>(work.layers.size, {i => work.layers[i].toArray()})
    let declared = graphBoundaryRankCrossings(work)
    if (declared == 0) { return }
    let small = work.global.size <= 600
    var chosen = initial
    var best = declared
    var bestInversions = Int64.Max
    let pos = Array<Int64>(work.global.size, repeat: 0)
    let bary = Array<Float64>(work.global.size, repeat: 0.0)
    for (attempt in 0..(if (small) { 2 } else { 1 })) {
        graphRestoreBoundaryRanks(work, initial)
        for (row in work.layers) {
            for (i in 0..row.size) { pos[row[i]] = i }
        }
        var found = declared
        var saved = initial
        var stale = 0
        for (pass in 0..24) {
            let down = (pass + attempt) % 2 == 0
            let right = pass % 4 >= 2
            for (step in 1..work.layers.size) {
                let row = work.layers[if (down) { step } else { work.layers.size - 1 - step }]
                if (row.size < 2) { continue }
                let movable = ArrayList<Int64>()
                let slots = ArrayList<Int64>()
                for (i in 0..row.size) {
                    let v = row[i]
                    let neighbors = if (down) { work.incoming[v] } else { work.outgoing[v] }
                    if (neighbors.isEmpty()) {
                        if(hierarchy.isSome()){
                            let current=if(down){step}else{work.layers.size-1-step}
                            let near=if(down){current-1}else{current+1}
                            bary[v]=Float64(i)*Float64(work.layers[near].size)/Float64(row.size)
                        }
                        continue
                    }
                    var sum = 0.0
                    for (u in neighbors) { sum += Float64(pos[u]) }
                    bary[v] = sum / Float64(neighbors.size)
                    movable.add(v)
                    slots.add(i)
                }
                if(let Some(tree)<-hierarchy){
                    tree.order(row,bary)
                    for(i in 0..row.size){pos[row[i]]=i}
                    continue
                }
                sort(movable, lessThan: {a, b =>
                    if (bary[a] != bary[b]) { bary[a] < bary[b] }
                    else if (right) { pos[a] > pos[b] } else { pos[a] < pos[b] }
                })
                for (i in 0..slots.size) {
                    row[slots[i]] = movable[i]
                    pos[movable[i]] = slots[i]
                }
            }
            let score = graphBoundaryRankCrossings(work)
            if (score < found) {
                found = score
                saved = Array<Array<Int64>>(work.layers.size, {i => work.layers[i].toArray()})
                stale = 0
                if (found == 0) { break }
            }
            stale++
            if (stale >= 4) { break }
        }
        var inversions: Int64 = 0
        if (small) {
            for (row in saved) {
                for (i in 0..row.size where row[i] < work.originalCount) {
                    for (j in i+1..row.size where row[j] < row[i]) { inversions++ }
                }
            }
        }
        if (found < best || (found == best && inversions < bestInversions)) {
            best = found
            bestInversions = inversions
            chosen = saved
        }
    }
    graphRestoreBoundaryRanks(work, chosen)
}

// At the outermost level compound.ts also seeds its real nodes and long-edge
// dummies from the order-only flat layout. Its root has no external port bands.
internal func graphOrderOuterByFlatKey(state:GraphIndexedState,work:GraphLayerWork,scope:Int64):Unit{
    if(scope!=state.root || state.compoundOrderKeys.isEmpty()){return}
    let flat=state.compoundOrderKeys
    let keys=Array<?Float64>(work.global.size,{i=>if(work.global[i]>=0){flat[work.global[i]]}else{None}})
    for(chain in work.edgeChains where !chain.isEmpty()){
        let a=chain[0];let b=chain[chain.size-1]
        if(work.incoming[a].size!=1 || work.outgoing[b].size!=1){continue}
        let source=work.incoming[a][0];let target=work.outgoing[b][0]
        for(slot in chain){keys[slot]=graphBlendBoundaryKey(keys[source],keys[target],work.ranks[source],work.ranks[target],work.ranks[slot])}
    }
    for(row in work.layers where row.size>1 && row.iterator().all({i=>keys[i].isSome()})){
        sort(row,lessThan:{a,b=>keys[a].getOrThrow()<keys[b].getOrThrow()},stable:true)
    }
}

// Source compound.ts supplies a hierarchy to orderOnly: each group must
// remain contiguous during every barycentre sweep of the flat graph.
internal class GraphFlatHierarchy{
    let paths:Array<Array<Int64>>
    GraphFlatHierarchy(state:GraphIndexedState,work:GraphLayerWork,flatIndex:Array<Int64>){
        let parents=Array<Int64>(work.global.size,repeat:state.root)
        for(i in 0..flatIndex.size where flatIndex[i]>=0){parents[flatIndex[i]]=state.parents[i]}
        for(chain in work.edgeChains where !chain.isEmpty()){
            let start=chain[0];let finish=chain[chain.size-1]
            if(work.incoming[start].size!=1 || work.outgoing[finish].size!=1){continue}
            var a=parents[work.incoming[start][0]];var b=parents[work.outgoing[finish][0]]
            let seen=HashSet<Int64>()
            while(a!=state.root){seen.add(a);a=state.parents[a]}
            while(b!=state.root && !seen.contains(b)){b=state.parents[b]}
            for(slot in chain){parents[slot]=b}
        }
        paths=Array<Array<Int64>>(work.global.size,{i=>
            let chain=ArrayList<Int64>();chain.add(i)
            var group=parents[i]
            while(group!=state.root){chain.add(work.global.size+group);group=state.parents[group]}
            Array<Int64>(chain.size,{j=>chain[chain.size-j-1]})
        })
    }
    func order(row:ArrayList<Int64>,key:Array<Float64>):Unit{
        if(row.size<2){return}
        let mean=HashMap<Int64,Float64>();let count=HashMap<Int64,Int64>();let first=HashMap<Int64,Int64>()
        for(i in 0..row.size){
            let v=row[i]
            for(item in paths[v]){
                if(!first.contains(item)){first[item]=i}
                mean[item]=(mean.get(item) ?? 0.0)+key[v]
                count[item]=(count.get(item) ?? 0)+1
            }
        }
        sort(row,lessThan:{a,b=>
            let pa=paths[a];let pb=paths[b];var pos=0
            while(pos+1<pa.size && pos+1<pb.size && pa[pos]==pb[pos]){pos++}
            let ia=pa[pos];let ib=pb[pos];let x=mean[ia]/Float64(count[ia]);let y=mean[ib]/Float64(count[ib])
            if(x!=y){x<y}else{first[ia]<first[ib]}
        },stable:true)
    }
}
