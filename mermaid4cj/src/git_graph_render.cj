// Adapted from upstream, src/diagrams/git/render.ts (MIT).
package mermaid4cj

import mermaid4cj.core.*
import std.convert.*
import std.sort.sort
import std.regex.Regex
import std.collection.{ArrayList, HashMap}
import std.math.{ceil, floor}

private class GitView {
    var along = 0.0
    var half = 7.0
    var tagHalf = 0.0
    var lead = 0.0
    GitView(let node: GitCommit, let index: Int64, let lane: Int64, let label: NineLabel, let tags: Array<NineLabel>) {}
}
private class GitBounds {
    var x0 = Float64.Inf
    var y0 = Float64.Inf
    var x1 = -Float64.Inf
    var y1 = -Float64.Inf
    func grow(x: Float64, y: Float64, right: Float64, bottom: Float64): Unit {
        x0 = min(x0, x); y0 = min(y0, y); x1 = max(x1, right); y1 = max(y1, bottom)
    }
}
private let gitDiagonal = 0.7071067811865476
private func gitSymbol(kind: Int64, x: Float64, y: Float64, color: String): String {
    let at = "cx=\"${nineNum(x)}\" cy=\"${nineNum(y)}\""
    if (kind == 2) {
        return "<rect x=\"${nineNum(x-8.0)}\" y=\"${nineNum(y-8.0)}\" width=\"16\" height=\"16\" rx=\"2\" fill=\"${color}\"/>"
    }
    if (kind == 3) {
        return "<circle ${at} r=\"6\" fill=\"var(--_bg)\" stroke=\"${color}\" stroke-width=\"2\"/><circle ${at} r=\"2.5\" fill=\"${color}\"/>"
    }
    let dot = "<circle ${at} r=\"7\" fill=\"${color}\"/>"
    if (kind == 1) {
        return dot + "<path d=\"M${nineNum(x-3.0)},${nineNum(y-3.0)}l6,6M${nineNum(x-3.0)},${nineNum(y+3.0)}l6,-6\" fill=\"none\" stroke=\"var(--_bg)\" stroke-width=\"1.5\" stroke-linecap=\"round\"/>"
    }
    if (kind == 4) {
        return dot + "<path d=\"M${nineNum(x-2.6)},${nineNum(y+1.0)}L${nineNum(x+0.8)},${nineNum(y-4.2)}L${nineNum(x+2.6)},${nineNum(y+1.0)}\" fill=\"none\" stroke=\"var(--_bg)\" stroke-linejoin=\"round\"/>" +
            "<circle cx=\"${nineNum(x-2.6)}\" cy=\"${nineNum(y+2.2)}\" r=\"1.8\" fill=\"var(--_bg)\"/><circle cx=\"${nineNum(x+2.6)}\" cy=\"${nineNum(y+2.2)}\" r=\"1.8\" fill=\"var(--_bg)\"/>"
    }
    return dot
}
private class GitCanvas {
    let views = ArrayList<GitView>()
    let byId = HashMap<String, GitView>()
    let names = ArrayList<NineLabel>()
    let bounds = GitBounds()
    let labels: NineText
    let vertical: Bool
    let flip: Bool
    let small: Float64
    let medium: Float64
    let lo: Array<Float64>
    let hi: Array<Float64>
    let cross: Array<Float64>
    let taken: Array<ArrayList<Float64>>
    let rotate: Bool
    let branchesShown: Bool
    var end = 0.0
    GitCanvas(let model: GitModel, let options: MermaidRenderOptions, let direction: String) {
        labels = NineText(options)
        vertical = direction != "LR"
        flip = direction == "BT"
        small = floor(labels.size*0.75+0.5)
        medium = floor(labels.size*0.875+0.5)
        let count = model.lanes.size
        lo = Array<Float64>(count, repeat: 7.0)
        hi = Array<Float64>(count, repeat: 7.0)
        cross = Array<Float64>(count, repeat: 0.0)
        taken = Array<ArrayList<Float64>>(count, {_ => ArrayList<Float64>()})
        rotate = nineFlag(options, "gitGraph", "rotateCommitLabel", true)
        branchesShown = nineFlag(options, "gitGraph", "showBranches", true)
        let showId = nineFlag(options, "gitGraph", "showCommitLabel", true)
        let laneOf = HashMap<String, Int64>()
        for (i in 0..count) {
            let name = model.lanes[i]
            names.add(labels.plain(if (branchesShown) { name } else { "" }, medium, 4000.0))
            laneOf[name] = i
        }
        for (node in model.history) {
            if (model.commits[node.id].seq != node.seq) { continue }
            let text = if (showId && node.kind != 4 && (node.kind != 3 || node.named)) { node.id } else { "" }
            let label = labels.plain(text, small, 4000.0)
            let tags = ArrayList<NineLabel>()
            for (tag in node.tags) {
                let tagLabel = labels.plain(tag, small, 4000.0)
                if (tagLabel.height > 0.0) { tags.add(tagLabel) }
            }
            let view = GitView(node, views.size, laneOf[node.branch], label, tags.toArray())
            views.add(view); byId[node.id] = view
            measure(view)
        }
        let parallel = nineFlag(options, "gitGraph", "parallelCommits", false)
        for (view in views) {
            if (!vertical && view.tagHalf > 0.0) {
                for (id in view.node.parents) {
                    if (let Some(parent) <- byId.get(id)) {
                        if (parent.lane < view.lane) { view.lead = view.tagHalf + 4.0 }
                    }
                }
            }
            if (parallel) {
                for (id in view.node.parents) {
                    if (let Some(parent) <- byId.get(id)) {
                        if (parent.index < view.index) { view.along = max(view.along, parent.along + space(parent, view)) }
                    }
                }
            } else if (view.index > 0) {
                let old = views[view.index-1]
                view.along = old.along + space(old, view)
            }
            end = max(end, view.along)
            taken[view.lane].add(view.along)
        }
        for (i in 0..count) {
            let name = names[i]
            let reach = if (name.height == 0.0) { 0.0 } else if (vertical) { name.width/2.0+8.0 } else { name.height/2.0+2.0 }
            lo[i] = max(lo[i],reach); hi[i] = max(hi[i],reach)
            if (i > 0) { cross[i] = cross[i-1] + max(44.0,hi[i-1]+lo[i]+8.0) }
            if (parallel) { sort(taken[i]) }
        }
    }
    func measure(view: GitView): Unit {
        var tagsMain = 0.0; var tagsCross = 0.0
        for (tag in view.tags) {
            let w = tag.width + 17.0
            tagsMain = max(tagsMain, if (vertical) { tag.height } else { w })
            tagsCross += if (vertical) { w+4.0 } else { tag.height+3.0 }
        }
        var labelMain = 0.0; var labelCross = 0.0
        let label = view.label
        if (label.height > 0.0) {
            if (rotate) { labelCross = 3.0 + gitDiagonal*(label.width+label.height) }
            else {
                labelMain = if (vertical) { label.height } else { label.width }
                labelCross = 6.0 + (if (vertical) { label.width } else { label.height })
            }
        }
        view.half = max(7.0,max(tagsMain,labelMain)/2.0)
        view.tagHalf = tagsMain/2.0
        let tagSide = 7.0 + (if (view.tags.isEmpty()) { 0.0 } else { 6.0+tagsCross })
        let labelSide = 7.0+labelCross
        lo[view.lane] = max(lo[view.lane], if (vertical) { labelSide } else { tagSide })
        hi[view.lane] = max(hi[view.lane], if (vertical) { tagSide } else { labelSide })
    }
    func space(parent: GitView, child: GitView): Float64 {
        return max(max(44.0,parent.half+child.half+8.0),if (child.lead > 0.0) { parent.half+36.0+child.lead } else { 0.0 })
    }
    func px(m: Float64, c: Float64): Float64 { return if (vertical) { c } else { m } }
    func py(m: Float64, c: Float64): Float64 { return if (!vertical) { c } else if (flip) { -m } else { m } }
    func point(m: Float64, c: Float64): String { return nineNum(px(m,c))+","+nineNum(py(m,c)) }
    func busy(lane: Int64, from: Float64, to: Float64): Bool {
        let list = taken[lane]
        var low: Int64 = 0; var high = list.size
        while (low < high) {
            let mid = (low+high)/2
            if (list[mid] <= from) { low = mid+1 } else { high = mid }
        }
        return low < list.size && list[low] < to
    }
    func branches(): String {
        let out = StringBuilder()
        if (!branchesShown) { return "" }
        for (i in 0..names.size) {
            let name = names[i]; let c = cross[i]
            let w = name.width+16.0; let h = name.height+4.0
            let span = if (vertical) { h } else { w }
            let from = if (name.height == 0.0) { -20.0 } else { -20.0-span }
            let cx = px(from+span/2.0,c); let cy = py(from+span/2.0,c)
            bounds.grow(px(-20.0,c),py(-20.0,c),px(-20.0,c),py(-20.0,c))
            bounds.grow(px(end+20.0,c),py(end+20.0,c),px(end+20.0,c),py(end+20.0,c))
            let color = nineColor(i)
            out.append("<g class=\"mermaid4cj-branch\" data-id=\"${nineEsc(model.lanes[i])}\"><path class=\"mermaid4cj-lane\" d=\"M${point(-20.0,c)}L${point(end+20.0,c)}\" stroke=\"${color}\" stroke-dasharray=\"2 4\"/>")
            if (name.height > 0.0) {
                bounds.grow(cx-w/2.0,cy-h/2.0,cx+w/2.0,cy+h/2.0)
                out.append(nineBox(cx-w/2.0,cy-h/2.0,w,h," fill=\"${color}\" style=\"rx:var(--_r)\""))
                out.append(name.svg(cx,cy," class=\"mermaid4cj-label\""+nineInk(options,"gitGraph",i)))
            }
            out.append("</g>")
        }
        return out.toString()
    }
    func edges(): String {
        let curves = StringBuilder(); let lines = StringBuilder()
        for (v in views) {
            let c2 = cross[v.lane]; let m2 = v.along
            for (j in 0..v.node.parents.size) {
                let p = byId.get(v.node.parents[j])
                if (p.isNone()) { continue }
                let parent = p.getOrThrow()
                if (parent.index == v.index) { continue }
                let c1 = cross[parent.lane]; let m1 = parent.along
                var d = "M"+point(m1,c1)
                if (parent.lane == v.lane) {
                    lines.append("<path class=\"mermaid4cj-edge\" d=\"${d}L${point(m2,c2)}\" stroke=\"${nineColor(v.lane)}\"/>")
                    continue
                }
                let merged = j > 0 && v.node.kind == 3
                let picked = j > 0 && !merged
                if (m2 <= m1) {
                    let mid = (m1+m2)/2.0
                    d += "C${point(mid,c1)} ${point(mid,c2)} ${point(m2,c2)}"
                } else if (!merged && !busy(v.lane,m1,m2)) {
                    let s = min(36.0,m2-m1)
                    d += "C${point(m1+s/2.0,c1)} ${point(m1+s/2.0,c2)} ${point(m1+s,c2)}L${point(m2,c2)}"
                } else {
                    let to = if (parent.lane < v.lane && m2-v.lead > m1) { m2-v.lead } else { m2 }
                    var s = min(36.0,to-m1); var along = c1
                    if (!merged || busy(parent.lane,m1,m2)) {
                        along = if (c1 > c2) { c2+hi[v.lane]+4.0 } else { c2-lo[v.lane]-4.0 }
                        s = min(36.0,(to-m1)/2.0)
                        d += "C${point(m1+s/2.0,c1)} ${point(m1+s/2.0,along)} ${point(m1+s,along)}"
                    }
                    d += "L${point(to-s,along)}C${point(to-s/2.0,along)} ${point(to-s/2.0,c2)} ${point(to,c2)}"
                    if (to < m2) { d += "L"+point(m2,c2) }
                }
                let cls = if (merged) { " mermaid4cj-edge-merge" } else if (picked) { " mermaid4cj-edge-cherry-pick" } else { "" }
                let color = nineColor(if (merged) { parent.lane } else { v.lane })
                let dash = if (picked) { " stroke-dasharray=\"4 3\"" } else { "" }
                curves.append("<path class=\"mermaid4cj-edge${cls}\" d=\"${d}\" stroke=\"${color}\"${dash}/>")
            }
        }
        return curves.toString()+lines.toString()
    }
    func commitLabel(label: NineLabel, x: Float64, y: Float64): String {
        let w = label.width; let h = label.height
        var cx = x; var cy = y; var transform = ""
        if (rotate) {
            let k = gitDiagonal*h/2.0
            let ax = if (vertical) { x-10.0-k } else { x+3.0 }
            let ay = if (vertical) { y } else { y+10.0+k }
            let reach = gitDiagonal*w+k
            bounds.grow(ax-reach,if (flip) { ay-reach } else { ay-k },ax+k,if (flip) { ay+k } else { ay+reach })
            cx = ax-w/2.0; cy = ay
            let angle = if (flip) { "45" } else { "-45" }
            transform = " transform=\"rotate(${angle} ${nineNum(ax)} ${nineNum(ay)})\""
        } else {
            cx = if (vertical) { x-13.0-w/2.0 } else { x }
            cy = if (vertical) { y } else { y+13.0+h/2.0 }
            bounds.grow(cx-w/2.0,cy-h/2.0,cx+w/2.0,cy+h/2.0)
        }
        return "<g class=\"mermaid4cj-commit-label\"${transform}>" +
            nineBox(cx-w/2.0-2.0,cy-h/2.0+2.0,w+4.0,h-4.0," rx=\"3\" fill=\"var(--_bg)\"")+label.svg(cx,cy,"")+"</g>"
    }
    func commits(): String {
        let out = StringBuilder()
        for (v in views) {
            let node = v.node
            let x = px(v.along,cross[v.lane]); let y = py(v.along,cross[v.lane])
            let kind = node.customType ?? node.kind
            bounds.grow(x-8.0,y-8.0,x+8.0,y+8.0)
            let cls = ["normal","reverse","highlight","merge","cherry-pick"][kind]
            let extra = if (node.kind == 3 && kind != 3) { " mermaid4cj-commit-merge" } else { "" }
            out.append("<g class=\"mermaid4cj-commit mermaid4cj-commit-${cls}${extra}\" data-id=\"${nineEsc(node.id)}\">")
            if (node.kind < 3 && !node.message.isEmpty()) { out.append("<title>${nineEsc(node.message)}</title>") }
            out.append(gitSymbol(kind,x,y,nineColor(v.lane)))
            if (v.label.height > 0.0) { out.append(commitLabel(v.label,x,y)) }
            var offset = 13.0
            for (index in 0..v.tags.size) {
                let tag = v.tags[if (vertical) { index } else { v.tags.size-1-index }]
                let w = tag.width+17.0; let h = tag.height
                let left = if (vertical) { x+offset } else { x-w/2.0 }
                let cy = if (vertical) { y } else { y-offset-h/2.0 }
                offset += if (vertical) { w+4.0 } else { h+3.0 }
                bounds.grow(left,cy-h/2.0,left+w,cy+h/2.0)
                out.append("<g class=\"mermaid4cj-tag\"><path d=\"M${nineNum(left)},${nineNum(cy)}L${nineNum(left+7.0)},${nineNum(cy-h/2.0)}H${nineNum(left+w)}V${nineNum(cy+h/2.0)}H${nineNum(left+7.0)}Z\" fill=\"var(--_s)\" stroke=\"var(--_b)\" stroke-linejoin=\"round\"/>")
                out.append("<circle cx=\"${nineNum(left+7.0)}\" cy=\"${nineNum(cy)}\" r=\"1.5\" fill=\"var(--_b)\"/>")
                out.append(tag.svg(left+11.0+tag.width/2.0,cy," fill=\"var(--_fg)\"")+"</g>")
            }
            out.append("</g>")
        }
        return out.toString()
    }
    func draw(): NineDrawing {
        let branchBody = branches(); let edgeBody = edges(); let commitBody = commits()
        if (bounds.x0 > bounds.x1) { bounds.grow(0.0,0.0,0.0,0.0) }
        let title = labels.plain(model.title,labels.size,4000.0,bold: true)
        let titleH = if (title.height > 0.0) { title.height+16.0 } else { 0.0 }
        let innerW = max(bounds.x1-bounds.x0,title.width)
        let w = ceil(innerW+16.0); let h = ceil(bounds.y1-bounds.y0+titleH+16.0)
        let dx = 8.0-bounds.x0+(innerW-(bounds.x1-bounds.x0))/2.0
        let dy = 8.0+titleH-bounds.y0
        let out = StringBuilder(title.svg(w/2.0,8.0+title.height/2.0," class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\""))
        out.append("<g transform=\"translate(${nineNum(dx)},${nineNum(dy)})\">")
        if (!branchBody.isEmpty()) { out.append("<g class=\"mermaid4cj-branches\" fill=\"none\" font-size=\"${nineNum(medium)}\">${branchBody}</g>") }
        if (!edgeBody.isEmpty()) { out.append("<g class=\"mermaid4cj-edges\" fill=\"none\" stroke-width=\"2\" stroke-linecap=\"round\">${edgeBody}</g>") }
        if (!commitBody.isEmpty()) { out.append("<g class=\"mermaid4cj-commits\" font-size=\"${nineNum(small)}\" fill=\"var(--_m)\">${commitBody}</g>") }
        out.append("</g>")
        return NineDrawing(w,h,out.toString())
    }
}

private let gitSpaces = Regex("[\\t ]{2,}")
private func gitMetadata(context: MermaidSourceContext): MermaidSourceContext {
    let m = context.metadata
    let descr = m.accDescription.map({value =>
        let lines = ArrayList<String>()
        for (line in value.split("\n", removeEmpty: false)) {
            let clean = gitSpaces.replaceAll(line.trimAscii()," ")
            if (!clean.isEmpty()) { lines.add(clean) }
        }
        String.join(lines.toArray(), delimiter: "\n")
    })
    return context.withMetadata(MermaidMetadata(accTitle: m.accTitle.map({v => gitSpaces.replaceAll(v.trimAscii()," ")}),
        accTitleSpan: m.accTitleSpan,accDescription: descr,accDescriptionSpan: m.accDescriptionSpan))
}
internal func prepareGitGraph(context: MermaidSourceContext): MermaidPreparedRender {
    let kind = DiagramKind.GitGraph
    let mainBranch = nineConfig(context,"gitGraph","mainBranchName") ?? "main"
    let order = Float64.tryParse(nineConfig(context,"gitGraph","mainBranchOrder") ?? "0") ?? 0.0
    try {
        let model = parseGitGraph(context,mainBranch,order)
        return MermaidPreparedRender(kind,context.body.size,{ opts =>
            let drawing = if (model.direction == "LR") {
                nineTurn(opts,{ down => GitCanvas(model,opts,if (down) { "TB" } else { "LR" }).draw() })
            } else { GitCanvas(model,opts,model.direction).draw() }
            MermaidRenderResult(nineDoc("gitGraph",drawing,opts),kind: kind,diagnostics: model.warnings.toArray())
        },binding: gitMetadata)
    } catch (e: Exception) { return nineError(context,kind,e.message) }
}
