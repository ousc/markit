// upstream architecture/layout.ts. Nodes precede group items in every item-indexed array.
package mermaid4cj

import std.collection.{ArrayList, HashMap}
import std.math.{ceil, sqrt}
import std.sort.*

internal let archDX: Array<Int64> = [-1,1,0,0]
internal let archDY: Array<Int64> = [0,0,-1,1]
private class ArchLink {
    ArchLink(let a: Int64, let b: Int64, let sa: Int64, let sb: Int64, let ia: Int64, let ib: Int64) {}
}
internal class ArchGrid {
    let n: Int64
    let g: Int64
    let x: Array<Int64>
    let y: Array<Int64>
    let w: Array<Int64>
    let h: Array<Int64>
    let parent: Array<Int64>
    let kids: Array<ArrayList<Int64>>
    private let depth: Array<Int64>
    private let hints: Array<ArrayList<ArchLink>>
    private let edges: Array<ArrayList<ArchLink>>
    private let placed: Array<Bool>
    private let order = ArrayList<Int64>()
    private let cells = HashMap<Int64, Int64>()
    private let large = ArrayList<Int64>()
    private let reach = HashMap<String, Int64>()
    private var first: Int64 = 0
    ArchGrid(model: ArchModel) {
        n = model.nodes.size; g = model.groups.size
        let length = model.nodes.size + model.groups.size
        x = Array<Int64>(length, repeat: 0); y = Array<Int64>(length, repeat: 0)
        w = Array<Int64>(length, repeat: 1); h = Array<Int64>(length, repeat: 1)
        parent = Array<Int64>(length, repeat: model.groups.size); depth = Array<Int64>(model.groups.size+1, repeat: 0)
        kids = Array<ArrayList<Int64>>(model.groups.size+1,{_ => ArrayList<Int64>()})
        hints = Array<ArrayList<ArchLink>>(length,{_ => ArrayList<ArchLink>()})
        edges = Array<ArrayList<ArchLink>>(length,{_ => ArrayList<ArchLink>()})
        placed = Array<Bool>(length, repeat: false)
        for (i in 0..g) {
            parent[n+i] = model.groupIndex.get(model.groups[i].parent) ?? g
            depth[i] = depth[parent[n+i]]+1
        }
        for (i in 0..n) {
            parent[i] = model.groupIndex.get(model.nodes[i].parent) ?? g
            kids[parent[i]].add(i)
        }
        for (i in 0..g) { kids[parent[n+i]].add(n+i) }
        for ((row, ids) in model.hints) {
            for (i in 1..ids.size) {
                link(model.nodeIndex[ids[i-1]],model.nodeIndex[ids[i]],if (row) {1} else {3},if (row) {0} else {2},hints)
            }
        }
        for (same in [false,true]) {
            for (e in model.edges where (e.a == e.b) == same) { link(model.nodeIndex[e.lhs],model.nodeIndex[e.rhs],e.a,e.b,edges) }
        }
        var i = g
        while (i > 0) { i--; arrange(i) }
        arrange(g)
        for (p in 0..g) { let k = n+p; if (parent[k] < g) { x[k] += x[n+parent[k]]; y[k] += y[n+parent[k]] } }
        for (k in 0..n) { if (parent[k] < g) { x[k] += x[n+parent[k]]; y[k] += y[n+parent[k]] } }
    }
    private func link(a: Int64,b: Int64,sa: Int64,sb: Int64,lists: Array<ArrayList<ArchLink>>): Unit {
        if (a == b) { return }
        var ia = a; var ib = b; var ca = parent[a]; var cb = parent[b]
        while (ca != cb) {
            if (depth[ca] >= depth[cb]) { ia = n+ca; ca = parent[ia] } else { ib = n+cb; cb = parent[ib] }
        }
        let l = ArchLink(a,b,sa,sb,ia,ib); lists[ia].add(l); lists[ib].add(l)
    }
    private func anchor(node: Int64,item: Int64): (Int64,Int64) {
        var ax: Int64 = 0; var ay: Int64 = 0; var k = node
        while (k != item) { ax += x[k]; ay += y[k]; k = n+parent[k] }
        return (ax,ay)
    }
    private func put(k: Int64,px: Int64,py: Int64): Unit {
        x[k] = px; y[k] = py; placed[k] = true; order.add(k)
        if (w[k]*h[k] > 64) { large.add(k); return }
        for (cy in py..py+h[k]) { for (cx in px..px+w[k]) { cells[(cx+33554432)*67108864+cy+33554432] = k } }
    }
    private func overlaps(k: Int64,rx: Int64,ry: Int64,rw: Int64,rh: Int64): Bool {
        return x[k] < rx+rw && rx < x[k]+w[k] && y[k] < ry+rh && ry < y[k]+h[k]
    }
    private func collide(rx: Int64,ry: Int64,rw: Int64,rh: Int64): Int64 {
        if (rw*rh > 64) {
            for (i in first..order.size where overlaps(order[i],rx,ry,rw,rh)) { return order[i] }
            return -1
        }
        for (cy in ry..ry+rh) { for (cx in rx..rx+rw) {
            if (let Some(k) <- cells.get((cx+33554432)*67108864+cy+33554432)) { return k }
        } }
        for (k in large where overlaps(k,rx,ry,rw,rh)) { return k }
        return -1
    }
    private func slide(rx: Int64,ry: Int64,rw: Int64,rh: Int64,sx: Int64,sy: Int64): Int64 {
        let key = "${rx},${ry},${rw},${rh},${sx},${sy}"
        var distance = reach.get(key) ?? 0
        while (true) {
            let hit = collide(rx+distance*sx,ry+distance*sy,rw,rh)
            if (hit < 0) { break }
            distance = if (sx>0) { x[hit]+w[hit]-rx } else if (sx<0) { rx+rw-x[hit] }
                else if (sy>0) { y[hit]+h[hit]-ry } else { ry+rh-y[hit] }
        }
        reach[key] = distance; return distance
    }
    private func follow(from: Int64,l: ArchLink): Unit {
        let forward = l.ia == from
        let to = if (forward) { l.ib } else { l.ia }
        if (placed[to]) { return }
        let sp = if (forward) {l.sa} else {l.sb}; let sq = if (forward) {l.sb} else {l.sa}
        let (px,py) = anchor(if (forward) {l.a} else {l.b},from)
        let (qx,qy) = anchor(if (forward) {l.b} else {l.a},to)
        var dx = archDX[sp]; var dy = archDY[sp]; var shiftX: Int64 = 0; var shiftY: Int64 = 0
        let facing = dx+archDX[sq] == 0 && dy+archDY[sq] == 0
        if (sp == sq) { dx = if (dx == 0) {1} else {0}; dy = 1-dx }
        else if (!facing) { shiftX = -archDX[sq]; shiftY = -archDY[sq] }
        var bx = if (dx>0) { x[from]+w[from] } else if (dx<0) { x[from]-w[to] } else { x[from]+px+shiftX-qx }
        var by = if (dy>0) { y[from]+h[from] } else if (dy<0) { y[from]-h[to] } else { y[from]+py+shiftY-qy }
        if (facing) {
            let wanted = ArrayList<Int64>()
            if (edges[to].size > 1) {
                for (j in edges[to]) {
                    let atB = j.ib == to; let other = if (atB) {j.ia} else {j.ib}
                    if (!placed[other] || (if (atB) {j.sa} else {j.sb}) != sp || (if (atB) {j.sb} else {j.sa}) != sq) { continue }
                    let (ox,oy) = anchor(if (atB) {j.a} else {j.b},other)
                    let (tx,ty) = anchor(if (atB) {j.b} else {j.a},to)
                    wanted.add(if (dx!=0) { y[other]+oy-ty } else { x[other]+ox-tx })
                }
            }
            if (wanted.size>1) { let sorted = wanted.toArray(); sort(sorted); let med = sorted[(sorted.size-1)/2]; if (dx!=0) {by=med} else {bx=med} }
            let sx: Int64 = if (dx==0) {1} else {0}; let sy = 1-sx
            let forth = slide(bx,by,w[to],h[to],sx,sy)
            let back = if (forth==0) {0} else {slide(bx,by,w[to],h[to],-sx,-sy)}
            let nearest = if (forth<=back) {forth} else {-back}; bx+=sx*nearest; by+=sy*nearest
        } else { let far = slide(bx,by,w[to],h[to],dx,dy); bx+=dx*far; by+=dy*far }
        put(to,bx,by)
    }
    private func arrange(container: Int64): Unit {
        if (kids[container].isEmpty()) { return }
        order.clear()
        let starts = ArrayList<Int64>()
        for (k in kids[container] where !placed[k]) {
            first=order.size; starts.add(first); cells.clear(); large.clear(); reach.clear(); put(k,0,0)
            var hintAt=first; var edgeAt=first; var linkAt: Int64=0
            while (true) {
                if (hintAt<order.size) {
                    let item=order[hintAt]; hintAt++; for (l in hints[item]) { follow(item,l) }; continue
                }
                if (edgeAt>=order.size) {break}
                let item=order[edgeAt]
                if (linkAt>=edges[item].size) {edgeAt++; linkAt=0; continue}
                let l=edges[item][linkAt]; linkAt++; follow(item,l)
            }
        }
        starts.add(order.size)
        let parts=ArrayList<(Int64,Int64,Int64,Int64)>(); var area: Int64=0; var widest: Int64=0
        for (p in 0..starts.size-1) {
            let k=order[starts[p]]; var x0=x[k]; var x1=x[k]+w[k]; var y0=y[k]; var y1=y[k]+h[k]
            for (i in starts[p]+1..starts[p+1]) {
                let j=order[i]; x0=min(x0,x[j]); x1=max(x1,x[j]+w[j]); y0=min(y0,y[j]); y1=max(y1,y[j]+h[j])
            }
            parts.add((x0,y0,x1-x0,y1-y0)); area+=(x1-x0)*(y1-y0); widest=max(widest,x1-x0)
        }
        let limit=max(widest,Int64(ceil(sqrt(Float64(area*2)))))
        var cx: Int64=0; var cy: Int64=0; var shelf: Int64=0; var width: Int64=0
        for (p in 0..parts.size) {
            let (x0,y0,pw,ph)=parts[p]
            if (cx>0 && cx+pw>limit) {cy+=shelf; cx=0; shelf=0}
            for (i in starts[p]..starts[p+1]) {x[order[i]]+=cx-x0; y[order[i]]+=cy-y0}
            cx+=pw; shelf=max(shelf,ph); width=max(width,cx)
        }
        if (container<g) {w[n+container]=width; h[n+container]=cy+shelf}
    }
}
