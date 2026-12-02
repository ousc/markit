package mermaid4cj.layout

import std.collection.{ArrayList, HashMap}
import std.sort.sort
import std.math.{sqrt, cos, sin}

internal func graphAllocation(state: GraphIndexedState, node: Int64): GraphNodeBox {
    var right = 0.0
    var bottom = 0.0
    var count: Int64 = 0
    for (slot in state.outOffsets[node]..state.outOffsets[node + 1]) {
        let edge = state.edges[state.outEdges[slot]]
        if (edge.source != edge.target) {
            continue
        }
        count++
        right = graphMax(right, state.options.edgeSpacing * Float64(count + 1) + edge.labelWidth + edge.labelSpacing)
        bottom = graphMax(bottom, state.options.edgeSpacing * Float64(count + 1) + edge.labelHeight + edge.labelSpacing)
    }
    return GraphNodeBox(0.0, 0.0, state.widths[node] + right, state.heights[node] + bottom)
}

internal func graphStoreScope(state: GraphIndexedState, scope: Int64, global: Array<Int64>, points: Array<GraphPoint>,
    allocations: Array<GraphNodeBox>): Unit {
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
    var left = 0.0
    var top = 0.0
    var right = 0.0
    var bottom = 0.0
    for (i in 0..points.size) {
        left = graphMin(left, points[i].x)
        top = graphMin(top, points[i].y)
        right = graphMax(right, points[i].x + allocations[i].width)
        bottom = graphMax(bottom, points[i].y + allocations[i].height)
    }
    var width = right - left + padding * 2.0
    var height = bottom - top + padding * 2.0 + header
    if (scope < state.root) {
        width = graphMax(width, graphMax(state.nodes[scope].width, state.nodes[scope].headerWidth + padding * 2.0))
        height = graphMax(height, state.nodes[scope].height)
    }
    for (i in 0..global.size) {
        state.xs[global[i]] = points[i].x - left + padding
        state.ys[global[i]] = points[i].y - top + padding + header
    }
    state.widths[scope] = width
    state.heights[scope] = height
}

internal func graphPackedScope(state: GraphIndexedState, scope: Int64, widthTarget: ?Float64, rectangle: Bool): Unit {
    let graph = GraphLocalGraph(state, scope)
    let n = graph.global.size
    let boxes = Array<GraphNodeBox>(n, {i => graphAllocation(state, graph.global[i])})
    let horizontal = graphHorizontal(state.directions[scope])
    let logicalWidths = Array<Float64>(n, {
        i => if (horizontal) {
            boxes[i].height
        } else {
            boxes[i].width
        }
    })
    let logicalHeights = Array<Float64>(n, {
        i => if (horizontal) {
            boxes[i].width
        } else {
            boxes[i].height
        }
    })
    let order = ArrayList<Int64>()
    var area = 0.0
    for (i in 0..n) {
        order.add(i);
        area += (boxes[i].width + state.options.nodeSpacing) * (boxes[i].height + state.options.nodeSpacing)
    }
    if (rectangle) {
        sort(
            order,
            lessThan: {
                a, b =>
                    let left = boxes[a].width * boxes[a].height
                    let right = boxes[b].width * boxes[b].height
                    return if (left == right) {
                        a < b
                    } else {
                        left > right
                    }
            }
        )
    }
    let gap = state.options.nodeSpacing
    let padding = if (scope == state.root) {
        state.options.padding
    } else {
        state.nodes[scope].padding
    }
    let target = if (let Some(width) <- widthTarget) {
        if (horizontal) {
            var column = 0.0
            for (value in logicalWidths) {
                column += value + gap
            }
            graphMax(1.0, column)
        } else {
            graphMax(1.0, width - padding * 2.0)
        }
    } else {
        graphMax(1.0, sqrt(area) * (if (rectangle) {
            1.0
        } else {
            1.6
        }))
    }
    let rowWidths = ArrayList<Float64>()
    let rowHeights = ArrayList<Float64>()
    let rows = ArrayList<ArrayList<Int64>>()
    for (node in order) {
        var chosen: Int64 = -1
        var remaining = 1.0e308
        if (rectangle) {
            for (row in 0..rows.size) {
                let nextWidth = rowWidths[row] + gap + logicalWidths[node]
                if (nextWidth <= target && target - nextWidth < remaining) {
                    chosen = row
                    remaining = target - nextWidth
                }
            }
        } else if (!rows.isEmpty() && rowWidths[rows.size - 1] + gap + logicalWidths[node] <= target) {
            chosen = rows.size - 1
        }
        if (chosen < 0) {
            chosen = rows.size
            rows.add(ArrayList<Int64>())
            rowWidths.add(0.0)
            rowHeights.add(0.0)
        }
        rows[chosen].add(node)
        rowWidths[chosen] += (if (rowWidths[chosen] > 0.0) {
            gap
        } else {
            0.0
        }) + logicalWidths[node]
        rowHeights[chosen] = graphMax(rowHeights[chosen], logicalHeights[node])
    }
    let points = Array<GraphPoint>(n, {_ => GraphPoint(0.0, 0.0)})
    var y = 0.0
    for (row in 0..rows.size) {
        var x = 0.0
        for (node in rows[row]) {
            points[node] = GraphPoint(x, y)
            x += logicalWidths[node] + gap
        }
        y += rowHeights[row] + gap
    }
    let total = graphMax(0.0, y - gap)
    for (i in 0..n) {
        let point = points[i]
        points[i] = match (state.directions[scope]) {
            case GraphDirection.TB => point
            case GraphDirection.BT => GraphPoint(point.x, total - point.y - boxes[i].height)
            case GraphDirection.LR => GraphPoint(point.y, point.x)
            case GraphDirection.RL => GraphPoint(total - point.y - boxes[i].width, point.x)
        }
    }
    graphStoreScope(state, scope, graph.global, points, boxes)
}

internal func graphTreeScope(state: GraphIndexedState, scope: Int64): Unit {
    let graph = GraphLocalGraph(state, scope)
    let n = graph.global.size
    let boxes = Array<GraphNodeBox>(n, {i => graphAllocation(state, graph.global[i])})
    let children = Array<ArrayList<Int64>>(n, {_ => ArrayList<Int64>()})
    let roots = ArrayList<Int64>()
    let order = ArrayList<Int64>()
    let seen = Array<Bool>(n, repeat: false)
    let depth = Array<Int64>(n, repeat: 0)
    for (pass in 0..2) {
        for (root in 0..n) {
            if (seen[root] || (pass == 0 && !graph.incoming[root].isEmpty())) {
                continue
            }
            roots.add(root)
            order.add(root)
            seen[root] = true
            var cursor = order.size - 1
            while (cursor < order.size) {
                let parent = order[cursor]
                cursor++
                for (e in graph.outgoing[parent]) {
                    let edge = graph.edges[e]
                    if (seen[edge.target]) {
                        continue
                    }
                    seen[edge.target] = true
                    children[parent].add(edge.target)
                    depth[edge.target] = depth[parent] + edge.length
                    order.add(edge.target)
                }
            }
        }
    }
    let horizontal = graphHorizontal(state.directions[scope])
    let subtree = Array<Float64>(n, repeat: 0.0)
    var cursor = order.size
    while (cursor > 0) {
        cursor--
        let node = order[cursor]
        var span = 0.0
        for (child in children[node]) {
            span += subtree[child] + state.options.nodeSpacing
        }
        if (!children[node].isEmpty()) {
            span -= state.options.nodeSpacing
        }
        subtree[node] = graphMax(span, if (horizontal) {
            boxes[node].height
        } else {
            boxes[node].width
        })
    }
    let levels = ArrayList<Int64>()
    for (rank in depth) {
        levels.add(rank)
    }
    sort(levels)
    let ranks = ArrayList<Int64>()
    for (rank in levels) {
        if (ranks.isEmpty() || ranks[ranks.size - 1] != rank) {
            ranks.add(rank)
        }
    }
    let along = Array<Float64>(n, repeat: 0.0)
    var previousCenter = 0.0
    var previousSize = 0.0
    for (level in 0..ranks.size) {
        var maximum = 0.0
        for (i in 0..n) {
            if (depth[i] == ranks[level]) {
                maximum = graphMax(maximum, if (horizontal) {
                    boxes[i].width
                } else {
                    boxes[i].height
                })
            }
        }
        let center = if (level == 0) {
            maximum / 2.0
        } else {
            previousCenter + previousSize / 2.0 + graphMax(state.options.rankSpacing, state.options.edgeSpacing * 2.0) *
                Float64(ranks[level] - ranks[level - 1]) + maximum / 2.0
        }
        for (i in 0..n) {
            if (depth[i] == ranks[level]) {
                along[i] = center
                state.ranks[graph.global[i]] = depth[i]
            }
        }
        previousCenter = center
        previousSize = maximum
    }
    let left = Array<Float64>(n, repeat: 0.0)
    var forest = 0.0
    for (root in roots) {
        left[root] = forest
        forest += subtree[root] + state.options.nodeSpacing
    }
    for (node in order) {
        var x = left[node]
        for (child in children[node]) {
            left[child] = x
            x += subtree[child] + state.options.nodeSpacing
        }
    }
    let tidy = if (state.algorithms[scope] == "tidy-tree") {
        graphTidyContours(children, roots, order, depth, boxes, horizontal, state.options.nodeSpacing)
    } else {
        Array<Float64>(0, repeat: 0.0)
    }
    let points = Array<GraphPoint>(n, {_ => GraphPoint(0.0, 0.0)})
    let totalAlong = previousCenter + previousSize / 2.0
    for (i in 0..n) {
        let center = graphPhysicalPoint(if (tidy.isEmpty()) {
            left[i] + subtree[i] / 2.0
        } else {
            tidy[i]
        }, along[i], totalAlong, state.directions[scope], 0.0, 0.0)
        points[i] = GraphPoint(center.x - boxes[i].width / 2.0, center.y - boxes[i].height / 2.0)
    }
    for (edge in graph.edges) {
        state.feedback[edge.original] = depth[edge.source] > depth[edge.target]
    }
    graphStoreScope(state, scope, graph.global, points, boxes)
}

internal class GraphRandom {
    private var state: Int64
    GraphRandom(seed: Int64) {
        let reduced = seed % 2147483647
        this.state = if (reduced <= 0) {
            reduced + 2147483646
        } else {
            reduced
        }
    }
    internal func next(): Float64 {
        state = state * 48271 % 2147483647
        return Float64(state) / 2147483647.0
    }
}

internal func graphResolveRectangleCollisions(points: Array<GraphPoint>, boxes: Array<GraphNodeBox>, gap: Float64,
    widthTarget: ?Float64): Bool {
    for (i in 0..points.size) {
        if (let Some(width) <- widthTarget) {
            points[i] = GraphPoint(graphMax(0.0, graphMin(points[i].x, width - boxes[i].width)), points[i].y)
        }
        // Monotone right/down insertion permanently escapes each encountered
        // rectangle; it terminates without a node-count limit or dropping nodes.
        var changed = true
        while (changed) {
            changed = false
            for (j in 0..i) {
                let a = GraphNodeBox(points[i].x, points[i].y, boxes[i].width, boxes[i].height)
                let b = GraphNodeBox(points[j].x, points[j].y, boxes[j].width, boxes[j].height)
                if (!graphBoxesOverlap(a, b, clearance: gap)) {
                    continue
                }
                let right = b.x + b.width + gap
                let down = b.y + b.height + gap
                let withinWidth = if (let Some(width) <- widthTarget) {
                    right + a.width <= width
                } else {
                    true
                }
                let previous = points[i]
                if (withinWidth && right - a.x <= down - a.y) {
                    points[i] = GraphPoint(right, a.y)
                } else {
                    points[i] = GraphPoint(a.x, down)
                }
                if (points[i].x == previous.x && points[i].y == previous.y) {
                    return false
                }
                changed = true
            }
        }
    }
    return true
}

internal func graphForceScope(state: GraphIndexedState, scope: Int64, widthTarget: ?Float64, algorithm: String): Unit {
    let graph = GraphLocalGraph(state, scope)
    let n = graph.global.size
    let boxes = Array<GraphNodeBox>(n, {i => graphAllocation(state, graph.global[i])})
    let points = Array<GraphPoint>(n, {_ => GraphPoint(0.0, 0.0)})
    let random = GraphRandom(state.options.seed % 2147483647 + scope % 2147483647)
    var average = 0.0
    for (box in boxes) {
        average += graphMax(box.width, box.height)
    }
    average = if (n > 0) {
        average / Float64(n) + state.options.nodeSpacing
    } else {
        1.0
    }
    for (i in 0..n) {
        if (let Some(position) <- state.nodes[graph.global[i]].initialPosition) {
            points[i] = position
        } else {
            let angle = 6.283185307179586 * (Float64(i) + random.next() * 0.1) / Float64(n + 1)
            let radius = average * sqrt(Float64(n + 1))
            points[i] = GraphPoint(cos(angle) * radius - boxes[i].width / 2.0, sin(angle) * radius - boxes[i].height /
                2.0)
        }
    }
    if (algorithm == "elk.sporeOverlap") {
        let resolved = graphResolveRectangleCollisions(points, boxes, state.options.nodeSpacing, widthTarget)
        graphStoreScope(state, scope, graph.global, points, boxes)
        if (!resolved) {
            state
                .diagnostics
                .add(
                    graphDiagnostic("graph-position-precision",
                        "Scope ${scope} cannot separate measured rectangles at the supplied Float64 position precision."))
        }
        return
    }
    // Public initialPosition uses the same top-left convention as GraphNodeBox.
    // Spring/stress integration works on centers, so translate only locally.
    for (i in 0..n) {
        points[i] = GraphPoint(points[i].x + boxes[i].width / 2.0, points[i].y + boxes[i].height / 2.0)
    }
    let distances = Array<Array<Int64>>(if (algorithm == "elk.stress") {
        n
    } else {
        0
    }, {_ => Array<Int64>(n, repeat: -1)})
    if (algorithm == "elk.stress") {
        for (source in 0..n) {
            distances[source][source] = 0
            let queue = ArrayList<Int64>()
            queue.add(source)
            var cursor: Int64 = 0
            while (cursor < queue.size) {
                let node = queue[cursor]
                cursor++
                for (e in graph.outgoing[node]) {
                    let target = graph.edges[e].target
                    if (distances[source][target] < 0) {
                        distances[source][target] = distances[source][node] + 1
                        queue.add(target)
                    }
                }
                for (e in graph.incoming[node]) {
                    let target = graph.edges[e].source
                    if (distances[source][target] < 0) {
                        distances[source][target] = distances[source][node] + 1
                        queue.add(target)
                    }
                }
            }
        }
    }
    let iterations: Int64 = if (algorithm == "elk.stress") {
        80
    } else {
        100
    }
    let fx = Array<Float64>(n, repeat: 0.0)
    let fy = Array<Float64>(n, repeat: 0.0)
    for (iteration in 0..iterations) {
        // Dispatch before either pair loop: stress has a full n-by-n table;
        // spring/repulsion never accesses a zero-row table. Keeping this
        // invariant explicit also avoids speculative row loads in optimized
        // conditional-array loops; see the fixed O0/O2 numeric reproducer.
        if (algorithm == "elk.stress") {
            for (i in 0..n) {
                for (j in i + 1..n) {
                    var dx = points[j].x - points[i].x
                    var dy = points[j].y - points[i].y
                    var length = sqrt(dx * dx + dy * dy)
                    if (length < 0.001) {
                        dx = 1.0
                        dy = 0.5
                        length = sqrt(1.25)
                    }
                    var force = 0.0
                    if (distances[i][j] > 0) {
                        let ideal = average * Float64(distances[i][j])
                        force = (length - ideal) / Float64(distances[i][j] * distances[i][j]) * 0.08
                    } else {
                        let ideal = (graphMax(boxes[i].width, boxes[i].height) + graphMax(boxes[j].width,
                            boxes[j].height)) / 2.0 + state.options.nodeSpacing
                        force = -ideal * ideal / graphMax(1.0, length * length) * 3.0
                    }
                    fx[i] += dx / length * force
                    fy[i] += dy / length * force
                    fx[j] -= dx / length * force
                    fy[j] -= dy / length * force
                }
            }
        } else {
            for (i in 0..n) {
                for (j in i + 1..n) {
                    var dx = points[j].x - points[i].x
                    var dy = points[j].y - points[i].y
                    var length = sqrt(dx * dx + dy * dy)
                    if (length < 0.001) {
                        dx = 1.0
                        dy = 0.5
                        length = sqrt(1.25)
                    }
                    var force = 0.0
                    let ideal = (graphMax(boxes[i].width, boxes[i].height) + graphMax(boxes[j].width, boxes[j].height)) /
                        2.0 + state.options.nodeSpacing
                    force = -ideal * ideal / graphMax(1.0, length * length) * 3.0
                    fx[i] += dx / length * force
                    fy[i] += dy / length * force
                    fx[j] -= dx / length * force
                    fy[j] -= dy / length * force
                }
            }
        }
        if (algorithm != "elk.stress") {
            for (edge in graph.edges) {
                let i = edge.source
                let j = edge.target
                let dx = points[j].x - points[i].x
                let dy = points[j].y - points[i].y
                let length = graphMax(0.001, sqrt(dx * dx + dy * dy))
                let ideal = average * (if (algorithm == "cose-bilkent") {
                    1.25
                } else {
                    1.0
                })
                let force = (length - ideal) * 0.04
                fx[i] += dx / length * force
                fy[i] += dy / length * force
                fx[j] -= dx / length * force
                fy[j] -= dy / length * force
            }
        }
        let cooling = 1.0 - Float64(iteration) / Float64(iterations)
        for (i in 0..n) {
            let gravity = if (algorithm == "cose-bilkent") {
                0.012
            } else {
                0.002
            }
            let x = points[i].x + graphMax(-average / 4.0, graphMin(average / 4.0, fx[i] - points[i].x * gravity)) *
                cooling
            let y = points[i].y + graphMax(-average / 4.0, graphMin(average / 4.0, fy[i] - points[i].y * gravity)) *
                cooling
            points[i] = GraphPoint(x, y)
            fx[i] = 0.0
            fy[i] = 0.0
        }
    }
    for (i in 0..n) {
        points[i] = GraphPoint(points[i].x - boxes[i].width / 2.0, points[i].y - boxes[i].height / 2.0)
    }
    let resolved = graphResolveRectangleCollisions(points, boxes, state.options.nodeSpacing, widthTarget)
    graphStoreScope(state, scope, graph.global, points, boxes)
    if (!resolved) {
        state
            .diagnostics
            .add(
                graphDiagnostic("graph-position-precision",
                    "Scope ${scope} cannot separate measured rectangles at the supplied Float64 position precision."))
    }
}

// Ordered-tree contour merging: only shared sparse depth levels constrain the
// sibling shift; empty space at other levels can interleave without overlap.
internal func graphTidyContours(children: Array<ArrayList<Int64>>, roots: ArrayList<Int64>, order: ArrayList<Int64>,
    depth: Array<Int64>, boxes: Array<GraphNodeBox>, horizontal: Bool, gap: Float64): Array<Float64> {
    let n = children.size
    let low = Array<HashMap<Int64, Float64>>(n, {_ => HashMap<Int64, Float64>()})
    let high = Array<HashMap<Int64, Float64>>(n, {_ => HashMap<Int64, Float64>()})
    let shifts = Array<Float64>(n, repeat: 0.0)
    var at = order.size
    while (at > 0) {
        at--
        let node = order[at]
        for (child in children[node]) {
            var shift = 0.0
            for ((level, value) in low[child]) {
                let rank = level + depth[child] - depth[node]
                if (let Some(previous) <- high[node].get(rank)) {
                    shift = graphMax(shift, previous + gap - value)
                }
            }
            shifts[child] = shift
            for ((level, value) in low[child]) {
                let rank = level + depth[child] - depth[node]
                low[node][rank] = graphMin(low[node].get(rank) ?? (value + shift), value + shift)
                high[node][rank] = graphMax(high[node].get(rank) ?? (high[child][level] + shift),
                    high[child][level] + shift)
            }
            // Consume child contours after merging; only offsets survive.
            low[child].clear()
            high[child].clear()
        }
        let center = if (children[node].isEmpty()) {
            0.0
        } else {
            (shifts[children[node][0]] + shifts[children[node][children[node].size - 1]]) / 2.0
        }
        let levels = ArrayList<Int64>()
        for ((level, _) in low[node]) {
            levels.add(level)
        }
        for (level in levels) {
            low[node][level] -= center
            high[node][level] -= center
        }
        for (child in children[node]) {
            shifts[child] -= center
        }
        let half = (if (horizontal) {
            boxes[node].height
        } else {
            boxes[node].width
        }) / 2.0
        low[node][0] = -half
        high[node][0] = half
    }
    let forest = HashMap<Int64, Float64>()
    for (root in roots) {
        var shift = 0.0
        for ((level, value) in low[root]) {
            if (let Some(previous) <- forest.get(level)) {
                shift = graphMax(shift, previous + gap - value)
            }
        }
        shifts[root] = shift
        for ((level, value) in high[root]) {
            forest[level] = graphMax(forest.get(level) ?? (value + shift), value + shift)
        }
    }
    let result = Array<Float64>(n, repeat: 0.0)
    for (node in order) {
        result[node] += shifts[node]
        for (child in children[node]) {
            result[child] = result[node]
        }
    }
    return result
}
