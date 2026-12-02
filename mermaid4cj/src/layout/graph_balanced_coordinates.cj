package mermaid4cj.layout

import std.collection.ArrayList
import std.sort.sort

// Pinned the renderer layered.ts2032-2230 position(), on the existing GraphLayerWork.
// Values are numeric only. No new graph, route, source or public option exists.
internal func graphBalancedCoordinates(state: GraphIndexedState, work: GraphLayerWork, horizontal: Bool, alignment: String): Array<Float64> {
    let n = work.global.size
    if (n == 0) {
        return []
    }
    let pos = Array<Int64>(n, repeat: 0)
    for (layer in work.layers) {
        for (i in 0..layer.size) {
            pos[layer[i]] = i
        }
    }
    let ef = ArrayList<Int64>();
    let et = ArrayList<Int64>();
    let delta = ArrayList<Float64>()
    // End kinds follow the original direction even after cycle reversal:
    // 0 held/dummy, 1 leaves, 2 arrives (the renderer End).
    let sourceKinds = ArrayList<Int64>()
    let targetKinds = ArrayList<Int64>()
    let pred = Array<ArrayList<Int64>>(n, {_ => ArrayList<Int64>()})
    let succ = Array<ArrayList<Int64>>(n, {_ => ArrayList<Int64>()})
    for (v in 0..n) {
        for (k in 0..work.outgoing[v].size) {
            let w = work.outgoing[v][k];
            let edge = ef.size
            ef.add(v);
            et.add(w);
            delta.add(-work.outgoingOffsets[v][k])
            sourceKinds.add(work.outgoingSourceKinds[v][k])
            targetKinds.add(work.outgoingTargetKinds[v][k])
            succ[v].add(edge);
            pred[w].add(edge)
        }
    }
    // Fixed source2038: neighbours sorted by the adjacent rank's order.
    for (v in 0..n) {
        sort(succ[v], lessThan: {
            a, b => if (pos[et[a]] == pos[et[b]]) {
                a < b
            } else {
                pos[et[a]] < pos[et[b]]
            }
        })
        sort(pred[v], lessThan: {
            a, b => if (pos[ef[a]] == pos[ef[b]]) {
                a < b
            } else {
                pos[ef[a]] < pos[ef[b]]
            }
        })
    }
    // Pinned layered.ts spread()/sideEnds(), before the four BK passes.
    // Free ports affect alignment, not just the final route endpoints. Held
    // child offsets remain authoritative and are excluded from this spread.
    let scope = state.parents[work.global[0]]
    let projectedBank = graphUsesProjectedCompoundBank(state, scope)
    let endSpreadCount = if (graphDefersFeedbackPortSpread(state, scope)) {
        0
    } else { work.originalCount }
    for (v in 0..endSpreadCount) {
        let crossSize = graphCrossSize(work, v, horizontal)
        let span = graphMin(crossSize, graphCompoundSideSpan(state, projectedBank, work.global[v], crossSize) ?? 0.0)
        if (span <= 0.0) {
            continue
        }
        for (sourceSide in [false, true]) {
            let all = if (sourceSide) {
                succ[v]
            } else {
                pred[v]
            }
            let kinds = if (sourceSide) {
                sourceKinds
            } else {
                targetKinds
            }
            let ids = ArrayList<Int64>()
            for (edge in all) {
                if (kinds[edge] != 0) {
                    ids.add(edge)
                }
            }
            if (ids.size < 2) {
                continue
            }
            let room = Array<Float64>(ids.size, repeat: 0.0)
            var total = Float64(ids.size - 1)
            for (i in 1..ids.size) {
                room[i] = 1.0
            }
            if (span / total < 8.0) {
                total = 0.0
                for (i in 1..ids.size) {
                    room[i] = if (kinds[ids[i]] == 1 && kinds[ids[i - 1]] == 1) {
                        0.5
                    } else {
                        1.0
                    }
                    total += room[i]
                }
            }
            if (span / total < 8.0) {
                total = 0.0
                for (i in 1..ids.size) {
                    room[i] = if (kinds[ids[i]] == kinds[ids[i - 1]]) {
                        0.0
                    } else {
                        1.0
                    }
                    total += room[i]
                }
            }
            if (total == 0.0) {
                continue
            }
            let pitch = graphMin(16.0, span / total)
            var offset = -total * pitch / 2.0
            for (i in 0..ids.size) {
                offset += room[i] * pitch
                let edge = ids[i]
                delta[edge] += if (sourceSide) {
                    offset
                } else {
                    -offset
                }
            }
        }
    }
    let conflict = Array<Bool>(ef.size, repeat: false)
    // Fixed source2045: real edges must not cross dummy-to-dummy alignments.
    for (r in 1..work.layers.size) {
        let prevLen = work.layers[r - 1].size;
        let layer = work.layers[r]
        var k0: Int64 = 0;
        var scan: Int64 = 0
        for (i in 0..layer.size) {
            let v = layer[i]
            let inner = if (work.global[v] < 0 && !pred[v].isEmpty() && work.global[ef[pred[v][0]]] < 0) {
                ef[pred[v][0]]
            } else {
                -1
            }
            let k1 = if (inner >= 0) {
                pos[inner]
            } else {
                prevLen
            }
            if (inner >= 0 || i + 1 == layer.size) {
                for (j in scan..i + 1) {
                    let w = layer[j]
                    for (edge in pred[w]) {
                        let up = pos[ef[edge]]
                        if ((up < k0 || k1 < up) && !(work.global[w] < 0 && work.global[ef[edge]] < 0)) {
                            conflict[edge] = true
                        }
                    }
                }
                scan = i + 1
                k0 = k1
            }
        }
    }
    let gap = Array<Float64>(n, {
        i => graphCrossSize(work, i, horizontal) / 2.0 + (if (work.global[i] >= 0) {
            state.options.nodeSpacing
        } else {
            state.options.edgeSpacing
        }) / 2.0
    })
    let results = ArrayList<Array<Float64>>()
    let root = Array<Int64>(n, repeat: 0);
    let align = Array<Int64>(n, repeat: 0)
    let shift = Array<Float64>(n, repeat: 0.0)
    let eFrom = ArrayList<Int64>();
    let eTo = ArrayList<Int64>();
    let weights = ArrayList<Float64>()
    let indeg = Array<Int64>(n, repeat: 0)
    let out = Array<ArrayList<Int64>>(n, {_ => ArrayList<Int64>()})
    let topo = ArrayList<Int64>();
    let x = Array<Float64>(n, repeat: 0.0)
    // Four directional vertical alignments, with exact held-port differences.
    for ((up, right) in [(true, false), (true, true), (false, false), (false, true)]) {
        for (i in 0..n) {
            root[i] = i
            align[i] = i
            shift[i] = 0.0
            indeg[i] = 0
            x[i] = 0.0
            out[i].clear()
        }
        eFrom.clear();
        eTo.clear();
        weights.clear();
        topo.clear()
        for (step in 0..work.layers.size) {
            let r = if (up) {
                step
            } else {
                work.layers.size - 1 - step
            };
            let layer = work.layers[r]
            let adjacent = if (up) {
                r - 1
            } else {
                r + 1
            }
            let adjacentLast = if (adjacent >= 0 && adjacent < work.layers.size) {
                work.layers[adjacent].size - 1
            } else {
                0
            }
            var prevIdx: Int64 = -1
            for (i in 0..layer.size) {
                let v = layer[if (right) {
                        layer.size - 1 - i
                    } else {
                        i
                    }]
                let list = if (up) {
                    pred[v]
                } else {
                    succ[v]
                }
                let degree = list.size
                if (degree == 0) {
                    continue
                }
                let lo = (degree - 1) / 2;
                let hi = degree / 2
                for (pass in 0..2) {
                    if (pass == 1 && lo == hi) {
                        break
                    }
                    let edge = list[if ((pass == 0) != right) {
                            lo
                        } else {
                            hi
                        }]
                    let w = if (up) {
                        ef[edge]
                    } else {
                        et[edge]
                    }
                    let idx = if (right) {
                        adjacentLast - pos[w]
                    } else {
                        pos[w]
                    }
                    if (align[v] == v && prevIdx < idx && !conflict[edge]) {
                        align[w] = v
                        align[v] = root[w]
                        root[v] = root[w]
                        shift[v] = shift[w] + if (up) {
                            delta[edge]
                        } else {
                            -delta[edge]
                        }
                        prevIdx = idx
                    }
                }
            }
        }
        // Fixed source2141: separation constraints connect whole aligned blocks.
        for (layer in work.layers) {
            for (i in 1..layer.size) {
                let a = if (right) {
                    layer[i]
                } else {
                    layer[i - 1]
                }
                let b = if (right) {
                    layer[i - 1]
                } else {
                    layer[i]
                }
                let edge = eFrom.size
                eFrom.add(root[a]);
                eTo.add(root[b])
                weights.add(if (right) {
                    gap[a] + gap[b] - shift[a] + shift[b]
                } else {
                    gap[a] + gap[b] + shift[a] - shift[b]
                })
                indeg[root[b]]++;
                out[root[a]].add(edge)
            }
        }
        for (i in 0..n) {
            if (root[i] == i && indeg[i] == 0) {
                topo.add(i)
            }
        }
        var q: Int64 = 0
        while (q < topo.size) {
            let v = topo[q]
            for (edge in out[v]) {
                let w = eTo[edge]
                x[w] = graphMax(x[w], x[v] + weights[edge])
                indeg[w]--;
                if (indeg[w] == 0) {
                    topo.add(w)
                }
            }
            q++
        }
        var roots: Int64 = 0
        for (i in 0..n) {
            if (root[i] == i) {
                roots++
            }
        }
        if (topo.size != roots) {
            state
                .diagnostics
                .add(
                    graphDiagnostic("graph-bk-constraint-cycle",
                        "Aligned blocks contain cyclic separation constraints; no partial compaction is accepted."))
            return graphAlignedCoordinates(work, horizontal, state.options.nodeSpacing, false, true)
        }
        q = topo.size
        while (q > 0) {
            q--;
            let v = topo[q];
            var least = 1.0e300
            for (edge in out[v]) {
                least = graphMin(least, x[eTo[edge]] - weights[edge])
            }
            if (least < 1.0e300 && least > x[v]) {
                x[v] = least
            }
        }
        let coordinates = Array<Float64>(n, repeat: 0.0)
        for (i in 0..n) {
            coordinates[i] = (if (right) {
                -x[root[i]]
            } else {
                x[root[i]]
            }) + shift[i]
        }
        results.add(coordinates)
    }
    // Fixed source2185: align each directional result to the narrowest extent.
    var narrowest: Int64 = 0;
    var best = 1.0e300
    let mins = Array<Float64>(4, repeat: 0.0);
    let maxs = Array<Float64>(4, repeat: 0.0)
    for (k in 0..4) {
        var low = 1.0e300;
        var high = -1.0e300
        for (i in 0..n) {
            let half = graphCrossSize(work, i, horizontal) / 2.0;
            low = graphMin(low, results[k][i] - half)
            high = graphMax(high, results[k][i] + half)
        }
        mins[k] = low
        maxs[k] = high
        if (high - low < best) {
            best = high - low
            narrowest = k
        }
    }
    for (k in 0..4) {
        let adjustment = if (k % 2 == 0) {
            mins[narrowest] - mins[k]
        } else {
            maxs[narrowest] - maxs[k]
        }
        for (i in 0..n) {
            results[k][i] += adjustment
        }
    }
    let values = Array<Float64>(n, repeat: 0.0)
    var chosen: Int64 = 0
    match (alignment) {
        case "LEFTDOWN" => chosen = 2
        case "RIGHTUP" => chosen = 1
        case "RIGHTDOWN" => chosen = 3
        case "NONE" => chosen = narrowest
        case _ => ()
    }
    var minimum = 1.0e300
    for (i in 0..n) {
        var center = results[chosen][i]
        if (alignment == "BALANCED") {
            var a = results[0][i];
            var b = results[1][i];
            var c = results[2][i];
            var d = results[3][i];
            var t = 0.0
            if (a > b) {
                t = a
                a = b
                b = t
            };
            if (c > d) {
                t = c
                c = d
                d = t
            };
            if (a > c) {
                t = a
                a = c
                c = t
            };
            if (b > d) {
                t = b
                b = d
                d = t
            };
            if (b > c) {
                t = b
                b = c
                c = t
            }
            center = (b + c) / 2.0
        }
        values[i] = center - graphCrossSize(work, i, horizontal) / 2.0
        minimum = graphMin(minimum, values[i])
    }
    for (i in 0..n) {
        values[i] -= minimum
    }
    return values
}

// reference layered.ts443-463 seeds ranks by top-down depth-first traversal.
// In particular a long edge's virtual chain keeps its declared subtree place.
internal func graphSweepOrder(work: GraphLayerWork, connectedFirst: Bool): Unit {
    let level = Array<Int64>(work.global.size, repeat: 0)
    let byRank = ArrayList<Int64>()
    let ordered = Array<ArrayList<Int64>>(work.layers.size, {_ => ArrayList<Int64>()})
    for (r in 0..work.layers.size) {
        for (v in work.layers[r]) {
            level[v] = r
            if (!connectedFirst || !work.incoming[v].isEmpty() || !work.outgoing[v].isEmpty()) {
                byRank.add(v)
            }
        }
        // Lay out the connected flow first; isolated nodes keep their order
        // alongside it instead of splitting a transition's starting rank.
        if (connectedFirst) {
            for (v in work.layers[r]) {
                if (work.incoming[v].isEmpty() && work.outgoing[v].isEmpty()) {
                    byRank.add(v)
                }
            }
        }
    }
    let visited = Array<Bool>(work.global.size, repeat: false)
    let stack = ArrayList<Int64>()
    for (seed in byRank) {
        if (visited[seed]) {
            continue
        }
        stack.add(seed)
        while (!stack.isEmpty()) {
            let v = stack[stack.size - 1];
            stack.remove(at: stack.size - 1)
            if (visited[v]) {
                continue
            }
            visited[v] = true
            ordered[level[v]].add(v)
            var j = work.outgoing[v].size
            while (j > 0) {
                j--;
                let w = work.outgoing[v][j];
                if (!visited[w]) {
                    stack.add(w)
                }
            }
        }
    }
    for (r in 0..work.layers.size) {
        work.layers[r].clear();
        for (v in ordered[r]) {
            work.layers[r].add(v)
        }
    }
}
