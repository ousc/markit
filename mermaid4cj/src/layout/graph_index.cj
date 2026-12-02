package mermaid4cj.layout

import std.collection.{ArrayList, HashMap, HashSet}
import std.sort.sort
import mermaid4cj.core.MermaidDiagnostic

internal struct GraphWideFanTrack {
    GraphWideFanTrack(internal let distance: Float64, internal let fromSource: Bool, internal let wide: Bool) {}
}

internal class GraphBoundaryPort {
    internal var path: Array<GraphPoint> = []
    internal var attachment: ?GraphPort = None

    GraphBoundaryPort(internal let edge: Int64, internal let inner: Int64, internal let outgoing: Bool,
        internal let side: GraphSide) {}
}

// Per-call numeric storage. No source IDs/labels/semantic records live here.
internal class GraphIndexedState {
    internal let nodes: Array<GraphNode>
    internal let edges: Array<GraphEdge>
    internal let options: GraphLayoutOptions
    internal let selfLoopsAlreadyMeasured: Bool
    internal let root: Int64
    internal let parents: Array<Int64>
    internal let depths: Array<Int64>
    internal let childOffsets: Array<Int64>
    internal let children: Array<Int64>
    internal let childOrdinal: Array<Int64>
    internal let scopeBoxes: Array<GraphNodeBox>
    internal let outOffsets: Array<Int64>
    internal let outEdges: Array<Int64>
    internal let inOffsets: Array<Int64>
    internal let inEdges: Array<Int64>
    internal let scopeEdges: Array<ArrayList<Int64>>
    internal let scopes: ArrayList<Int64>
    internal let preorder: ArrayList<Int64>
    internal let tin: Array<Int64>
    internal let tout: Array<Int64>
    internal let edgeScopes: Array<Int64>
    internal let entryPortRanks: Array<Bool>
    internal let entryChannels: Array<?GraphPoint>
    internal let incomingBorderPaths: Array<?Array<GraphPoint>>
    internal let boundaryPorts: Array<HashMap<Int64, GraphBoundaryPort>>
    internal let compoundRouted: Array<Bool>
    internal var compoundOrderKeys: Array<?Float64> = []
    internal let boundaryPeerSources: Array<?GraphPort>
    internal let boundaryPeerTargets: Array<?GraphPort>
    internal let legacyBoundaryEntry: Array<Bool>
    internal let legacyBoundaryExit: Array<Bool>
    internal let fanTracks: Array<?GraphWideFanTrack>
    internal let snappedFlowPorts: Array<?(GraphPort, GraphPort)>
    internal let exitPortRanks: Array<Bool>
    internal var pendingBands: ?GraphPendingBands = None<GraphPendingBands>
    internal let guides: Array<ArrayList<GraphPoint>>
    internal let labelGuides: Array<?GraphPoint>
    internal let labelHeadRoomApplied: Array<Bool>
    internal let localRoutes: Array<GraphRoute>
    internal var virtualSlots: Int64 = 0
    internal let directions: Array<GraphDirection>
    internal let algorithms: Array<String>
    internal let widths: Array<Float64>
    internal let heights: Array<Float64>
    internal let xs: Array<Float64>
    internal let ys: Array<Float64>
    internal let ranks: Array<Int64>
    internal let feedback: Array<Bool>
    internal let diagnostics: ArrayList<MermaidDiagnostic>
    internal var obstacleQueries: Int64 = 0

    GraphIndexedState(nodes: Array<GraphNode>, edges: Array<GraphEdge>, options: GraphLayoutOptions,
        diagnostics: ArrayList<MermaidDiagnostic>, rootDirection!: ?GraphDirection = None,
        selfLoopsAlreadyMeasured!: Bool = false) {
        this.nodes = nodes
        this.edges = edges
        this.options = options
        this.selfLoopsAlreadyMeasured = selfLoopsAlreadyMeasured
        this.diagnostics = diagnostics
        let n = nodes.size
        this.root = n
        this.parents = Array<Int64>(n, {i => nodes[i].parent ?? n})
        this.depths = Array<Int64>(n + 1, repeat: -1)
        this.childOffsets = Array<Int64>(n + 2, repeat: 0)
        this.children = Array<Int64>(n, repeat: 0)
        this.childOrdinal = Array<Int64>(n, repeat: 0)
        this.scopeBoxes = Array<GraphNodeBox>(n, {_ => GraphNodeBox(0.0, 0.0, 0.0, 0.0)})
        this.outOffsets = Array<Int64>(n + 1, repeat: 0)
        this.outEdges = Array<Int64>(edges.size, repeat: 0)
        this.inOffsets = Array<Int64>(n + 1, repeat: 0)
        this.inEdges = Array<Int64>(edges.size, repeat: 0)
        this.scopeEdges = Array<ArrayList<Int64>>(n + 1, {_ => ArrayList<Int64>()})
        this.scopes = ArrayList<Int64>()
        this.preorder = ArrayList<Int64>()
        this.tin = Array<Int64>(n + 1, repeat: 0)
        this.tout = Array<Int64>(n + 1, repeat: 0)
        this.edgeScopes = Array<Int64>(edges.size, repeat: n)
        let portScopes = if (options.compoundPortSpacing > 0.0) { n + 1 } else { 0 }
        this.entryPortRanks = Array<Bool>(portScopes, repeat: false)
        this.entryChannels = Array<?GraphPoint>(if (portScopes > 0) { edges.size } else { 0 }, {_ => None})
        this.incomingBorderPaths = Array<?Array<GraphPoint>>(
            if (options.orderContainersByMembers && portScopes > 0) { edges.size } else { 0 }, {_ => None})
        let sharedBoundaries = options.orderContainersByMembers && options.spreadSidePortsFirst && portScopes > 0 &&
            nodes.iterator().any({node => node.container})
        this.boundaryPorts = Array<HashMap<Int64, GraphBoundaryPort>>(
            if (sharedBoundaries) { n + 1 } else { 0 }, {_ => HashMap<Int64, GraphBoundaryPort>()})
        this.compoundRouted = Array<Bool>(if (sharedBoundaries) { edges.size } else { 0 }, repeat: false)
        this.boundaryPeerSources = Array<?GraphPort>(compoundRouted.size, {_ => None})
        this.boundaryPeerTargets = Array<?GraphPort>(compoundRouted.size, {_ => None})
        this.legacyBoundaryEntry = Array<Bool>(if (sharedBoundaries) { n + 1 } else { 0 }, repeat: false)
        this.legacyBoundaryExit = Array<Bool>(legacyBoundaryEntry.size, repeat: false)
        let fanTrackCount = if (options.wideFanTracks) { edges.size } else { 0 }
        this.fanTracks = Array<?GraphWideFanTrack>(fanTrackCount, {_ => None})
        this.snappedFlowPorts = Array<?(GraphPort, GraphPort)>(fanTrackCount, {_ => None})
        this.exitPortRanks = Array<Bool>(portScopes, repeat: false)
        this.guides = Array<ArrayList<GraphPoint>>(edges.size, {_ => ArrayList<GraphPoint>()})
        this.labelGuides = Array<?GraphPoint>(edges.size, {_ => None})
        this.labelHeadRoomApplied = Array<Bool>(if (sharedBoundaries) { edges.size } else { 0 }, repeat: false)
        this.localRoutes = Array<GraphRoute>(edges.size, {_ => GraphRoute([])})
        this.directions = Array<GraphDirection>(n + 1, repeat: rootDirection ?? options.direction)
        this.algorithms = Array<String>(n + 1, repeat: graphResolveAlgorithm(options.layout, diagnostics))
        this.widths = Array<Float64>(n + 1, {
            i => if (i < n) {
                nodes[i].width
            } else {
                0.0
            }
        })
        this.heights = Array<Float64>(n + 1, {
            i => if (i < n) {
                nodes[i].height
            } else {
                0.0
            }
        })
        this.xs = Array<Float64>(n, repeat: 0.0)
        this.ys = Array<Float64>(n, repeat: 0.0)
        this.ranks = Array<Int64>(n, repeat: 0)
        this.feedback = Array<Bool>(edges.size, repeat: false)
        for (i in 0..n) {
            childOffsets[parents[i] + 1]++
        }
        for (i in 0..n + 1) {
            childOffsets[i + 1] += childOffsets[i]
        }
        let childNext = Array<Int64>(n + 1, {i => childOffsets[i]})
        for (i in 0..n) {
            childOrdinal[i] = childNext[parents[i]] - childOffsets[parents[i]]
            children[childNext[parents[i]]] = i
            childNext[parents[i]]++
        }
        for (edge in edges) {
            outOffsets[edge.source + 1]++
            inOffsets[edge.target + 1]++
        }
        for (i in 0..n) {
            outOffsets[i + 1] += outOffsets[i]
            inOffsets[i + 1] += inOffsets[i]
        }
        let outNext = Array<Int64>(n, {i => outOffsets[i]})
        let inNext = Array<Int64>(n, {i => inOffsets[i]})
        for (i in 0..edges.size) {
            outEdges[outNext[edges[i].source]] = i
            outNext[edges[i].source]++
            inEdges[inNext[edges[i].target]] = i
            inNext[edges[i].target]++
        }
        scopes.add(n)
        var cursor = 0
        while (cursor < scopes.size) {
            let scope = scopes[cursor]
            for (j in childOffsets[scope]..childOffsets[scope + 1]) {
                let child = children[j]
                depths[child] = depths[scope] + 1
                if (nodes[child].container) {
                    directions[child] = nodes[child].localDirection ?? directions[scope]
                    algorithms[child] = if (let Some(name) <- nodes[child].algorithm) {
                        graphResolveAlgorithm(name, diagnostics, context: "container ${child}")
                    } else {
                        if (algorithms[scope] == "swimlane") {
                            "elk"
                        } else {
                            algorithms[scope]
                        }
                    }
                    scopes.add(child)
                } else if (nodes[child].algorithm.isSome()) {
                    diagnostics.add(
                        graphDiagnostic("graph-leaf-algorithm",
                            "Node ${child} has no child domain; its algorithm is inapplicable.", error: false))
                }
            }
            cursor++
        }
        if (options.orderContainersByMembers && scopes.size > 1) {
            orderChildrenByDeclaration()
        }
        let stack = ArrayList<Int64>()
        let positions = ArrayList<Int64>()
        stack.add(n)
        positions.add(childOffsets[n])
        while (!stack.isEmpty()) {
            let at = stack.size - 1
            let node = stack[at]
            if (positions[at] < childOffsets[node + 1]) {
                let child = children[positions[at]]
                positions[at]++
                tin[child] = preorder.size
                preorder.add(child)
                stack.add(child)
                positions.add(childOffsets[child])
            } else {
                tout[node] = preorder.size
                stack.remove(at: at)
                positions.remove(at: at)
            }
        }
        for (i in 0..edges.size) {
            let scope = commonScope(edges[i].source, edges[i].target)
            edgeScopes[i] = scope
            scopeEdges[scope].add(i)
            if (!entryPortRanks.isEmpty() && edges[i].source != edges[i].target &&
                !isAncestor(edges[i].source, edges[i].target) && !isAncestor(edges[i].target, edges[i].source)) {
                markCompoundPortRanks(edges[i].source, scope, exitPortRanks)
                markCompoundPortRanks(edges[i].target, scope, entryPortRanks)
            }
        }
        if (!boundaryPorts.isEmpty()) {
            collectBoundaryPorts()
            compoundOrderKeys = graphPlanBoundaryKeys(this)
            for (id in 0..edges.size) {
                let edge = edges[id]
                if (compoundRouted[id] || edge.source == edge.target || isAncestor(edge.source, edge.target) ||
                    isAncestor(edge.target, edge.source)) { continue }
                markCompoundPortRanks(edge.source, edgeScopes[id], legacyBoundaryExit)
                markCompoundPortRanks(edge.target, edgeScopes[id], legacyBoundaryEntry)
            }
        }
    }

    private func collectBoundaryPorts(): Unit {
        let domains = HashSet<Int64>()
        let bank = ArrayList<Int64>()
        for (id in 0..edges.size) {
            let edge = edges[id]
            let scope = edgeScopes[id]
            if (edge.source == edge.target || isAncestor(edge.source, edge.target) || isAncestor(edge.target, edge.source) ||
                (parents[edge.source] == scope && parents[edge.target] == scope) ||
                !graphAutoPort(edge.sourcePort.side) || !graphAutoPort(edge.targetPort.side) ||
                !boundaryUsesDagre(edge.source, scope) || !boundaryUsesDagre(edge.target, scope)) { continue }
            domains.add(scope)
            bank.add(id)
        }
        // Orient each enclosing domain before sizing its child scopes.
        for (scope in domains) {
            let graph = GraphLocalGraph(this, scope)
            if (graphFlowFeedbackRanks(this, graph, scope).isSome()) { continue }
            let order = graphCycleOrder(this, graph, scope)
            let position = Array<Int64>(order.size, repeat: 0)
            for (i in 0..order.size) { position[order[i]] = i }
            for (edge in graph.edges) { feedback[edge.original] = position[edge.source] > position[edge.target] }
        }
        for (id in bank) {
            let edge = edges[id]
            let scope = edgeScopes[id]
            addBoundaryPorts(edge.source, scope, id, true)
            addBoundaryPorts(edge.target, scope, id, false)
        }
        for (id in bank) {
            let edge = edges[id]
            let scope = edgeScopes[id]
            let sourceParent = parents[edge.source]
            let targetParent = parents[edge.target]
            // A lone aligned boundary can keep the ordinary one-port route.
            // Use the shared banks for opposed directions, several ports, or
            // an edge that continues through both sides of the parent.
            compoundRouted[id] = (sourceParent != scope && targetParent != scope) ||
                (sourceParent != scope && boundaryNeedsBank(sourceParent, scope, id)) ||
                (targetParent != scope && (boundaryNeedsBank(targetParent, scope, id) ||
                    graphHeldCompoundForkEdge(this, scope) == id))
        }
    }

    private func boundaryNeedsBank(parent: Int64, scope: Int64, edge: Int64): Bool {
        return parents[parent] != scope || boundaryPorts[parent].size > 1 ||
            graphDirectionKey(directions[parent]) != graphDirectionKey(directions[scope]) || feedback[edge]
    }

    private func boundaryUsesDagre(endpoint: Int64, scope: Int64): Bool {
        var at = parents[endpoint]
        while (at != scope) {
            if (algorithms[at] != "dagre") { return false }
            at = parents[at]
        }
        return algorithms[scope] == "dagre"
    }

    private func addBoundaryPorts(endpoint: Int64, scope: Int64, id: Int64, outgoing: Bool): Unit {
        let side = graphDirectionSide(directions[scope], outgoing != feedback[id])
        var inner = endpoint
        while (parents[inner] != scope) {
            let owner = parents[inner]
            boundaryPorts[owner][id * 2 + (if (outgoing) { 0 } else { 1 })] =
                GraphBoundaryPort(id, inner, outgoing, side)
            inner = owner
        }
    }

    internal func boundaryPort(scope: Int64, edge: Int64, outgoing: Bool): ?GraphBoundaryPort {
        if (boundaryPorts.isEmpty() || !compoundRouted[edge]) { return None }
        return boundaryPorts[scope].get(edge * 2 + (if (outgoing) { 0 } else { 1 }))
    }

    private func orderChildrenByDeclaration(): Unit {
        // A nonempty container is declared where its first member is declared.
        let sequence = Array<Int64>(nodes.size, {i => i})
        var level = scopes.size
        while (level > 0) {
            level--
            let scope = scopes[level]
            let start = childOffsets[scope]
            let end = childOffsets[scope + 1]
            if (start == end) { continue }
            var earliest = sequence[children[start]]
            var sorted = true
            for (slot in start + 1..end) {
                earliest = min(earliest, sequence[children[slot]])
                if (sequence[children[slot - 1]] > sequence[children[slot]]) { sorted = false }
            }
            if (scope != root) { sequence[scope] = earliest }
            if (sorted || algorithms[scope] != "dagre") { continue }
            let ordered = Array<Int64>(end - start, {i => children[start + i]})
            sort(ordered, lessThan: {a, b =>
                sequence[a] < sequence[b] || (sequence[a] == sequence[b] && a < b)
            })
            for (i in 0..ordered.size) {
                children[start + i] = ordered[i]
                childOrdinal[ordered[i]] = i
            }
        }
    }

    private func markCompoundPortRanks(endpoint: Int64, scope: Int64, ranks: Array<Bool>): Unit {
        let flow = graphDirectionKey(directions[scope])
        var parent = parents[endpoint]
        while (parent != scope) {
            // A side port in a differently oriented scope has no separate flow rank.
            if (graphDirectionKey(directions[parent]) == flow) {
                ranks[parent] = true
            }
            parent = parents[parent]
        }
    }

    internal func isAncestor(ancestor: Int64, descendant: Int64): Bool {
        return ancestor == root || (tin[ancestor] <= tin[descendant] && tout[ancestor] > tin[descendant])
    }

    internal func commonScope(source: Int64, target: Int64): Int64 {
        var a = source
        var b = target
        while (depths[a] > depths[b]) {
            a = parents[a]
        }
        while (depths[b] > depths[a]) {
            b = parents[b]
        }
        while (a != b) {
            a = parents[a]
            b = parents[b]
        }
        // A container boundary endpoint belongs to its enclosing domain. This
        // keeps an explicit outer-side port stable while the inner domain is
        // sized, and lets a return edge choose an inward route when appropriate.
        if (a == source || a == target) {
            return parents[a]
        }
        return a
    }

    internal func childInScope(node: Int64, scope: Int64): Int64 {
        if (node == scope) {
            return -1
        }
        var child = node
        while (parents[child] != scope) {
            child = parents[child]
        }
        return child
    }
}

internal func graphResolveAlgorithm(name: String, diagnostics: ArrayList<MermaidDiagnostic>, context!: String = "root"): String {
    for (known in ["dagre", "elk", "elk.stress", "elk.force", "elk.mrtree", "elk.sporeOverlap", "elk.box",
        "elk.rectpacking", "cose-bilkent", "swimlane", "tidy-tree"]) {
        if (known == name) {
            return name
        }
    }
    diagnostics.add(
        graphDiagnostic("graph-unknown-layout", "${context}: unregistered layout '${name}' falls back to dagre.",
            error: false))
    return "dagre"
}
