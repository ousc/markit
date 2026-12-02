package mermaid4cj.layout

import std.collection.ArrayList

// Minimum-weight closure on the tight-edge DAG identifies a feasible joint rank
// shift. This is an exact integer min-span optimizer for the NETWORK_SIMPLEX
// semantic objective, using a min-cut rather than copying a string-key tree basis.
internal func graphMinimizeRankSpans(graph: GraphLocalGraph, sources: Array<Int64>, targets: Array<Int64>,
    ranks: Array<Int64>): Unit {
    let n = ranks.size
    if (n == 0 || graph.edges.isEmpty()) {
        return
    }
    let coefficients = Array<Int64>(n, repeat: 0)
    for (i in 0..graph.edges.size) {
        coefficients[sources[i]]--
        coefficients[targets[i]]++
    }
    while (true) {
        let head = Array<Int64>(n + 2, repeat: -1)
        let arcTo = ArrayList<Int64>()
        let arcNext = ArrayList<Int64>()
        let capacities = ArrayList<Int64>()
        let source = n
        let sink = n + 1
        let infinity = graph.edges.size * 2 + 1
        let addArc = {
            from: Int64, to: Int64, capacity: Int64 =>
                arcTo.add(to)
                capacities.add(capacity)
                arcNext.add(head[from])
                head[from] = arcTo.size - 1
                arcTo.add(from)
                capacities.add(0)
                arcNext.add(head[to])
                head[to] = arcTo.size - 1
        }
        var benefit: Int64 = 0
        for (i in 0..n) {
            if (coefficients[i] < 0) {
                addArc(source, i, -coefficients[i])
                benefit -= coefficients[i]
            } else if (coefficients[i] > 0) {
                addArc(i, sink, coefficients[i])
            }
            if (graph.pinned[i]) {
                addArc(i, sink, infinity)
            }
        }
        if (benefit == 0) {
            return
        }
        for (i in 0..graph.edges.size) {
            if (ranks[targets[i]] - ranks[sources[i]] == graph.edges[i].length) {
                addArc(sources[i], targets[i], infinity)
            }
        }
        var flow: Int64 = 0
        let visited = Array<Bool>(n + 2, repeat: false)
        while (true) {
            for (i in 0..n + 2) {
                visited[i] = false
            }
            let previousNode = Array<Int64>(n + 2, repeat: -1)
            let previousArc = Array<Int64>(n + 2, repeat: -1)
            let queue = ArrayList<Int64>()
            queue.add(source)
            visited[source] = true
            var cursor: Int64 = 0
            while (cursor < queue.size && !visited[sink]) {
                let node = queue[cursor]
                cursor++
                var edge = head[node]
                while (edge >= 0) {
                    let to = arcTo[edge]
                    if (capacities[edge] > 0 && !visited[to]) {
                        visited[to] = true
                        previousNode[to] = node
                        previousArc[to] = edge
                        queue.add(to)
                    }
                    edge = arcNext[edge]
                }
            }
            if (!visited[sink]) {
                break
            }
            var amount = infinity
            var node = sink
            while (node != source) {
                let edge = previousArc[node]
                if (capacities[edge] < amount) {
                    amount = capacities[edge]
                }
                node = previousNode[node]
            }
            node = sink
            while (node != source) {
                let edge = previousArc[node]
                capacities[edge] -= amount
                let reverse = if (edge % 2 == 0) {
                    edge + 1
                } else {
                    edge - 1
                }
                capacities[reverse] += amount
                node = previousNode[node]
            }
            flow += amount
        }
        if (flow >= benefit) {
            return
        }
        var slack: Int64 = 9223372036854775807
        for (i in 0..graph.edges.size) {
            if (visited[sources[i]] && !visited[targets[i]]) {
                let value = ranks[targets[i]] - ranks[sources[i]] - graph.edges[i].length
                if (value < slack) {
                    slack = value
                }
            }
        }
        // A negative-cost closed set always has a finite positive outgoing slack
        // in this translation-invariant graph objective.
        if (slack <= 0 || slack == 9223372036854775807) {
            return
        }
        for (i in 0..n) {
            if (visited[i]) {
                ranks[i] += slack
            }
        }
    }
}
