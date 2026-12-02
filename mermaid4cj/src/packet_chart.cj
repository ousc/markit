package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper, familySvgDocument}
import std.collection.{ArrayList, HashMap}
import std.math.{floor, ceil}

private func packetOption(t: ChartTools, key: String, fallback: Float64, low: Float64, high: Float64): Float64 {
    let value = t.num(key, fallback)
    return if (value >= low) { min(value, high) } else { fallback }
}

private class PacketLabel {
    PacketLabel(let lines: Array<String>, let size: Float64) {}
    prop step: Float64 { get() { return floor(size * 1.5 + 0.5) } }
    prop height: Float64 { get() { return step * Float64(lines.size) } }

    func paint(cx: Float64, cy: Float64): String {
        if (lines.isEmpty()) { return "" }
        let x = chartNum(cx)
        var y = cy - height / 2.0 + step / 2.0 + size * 0.35
        if (lines.size == 1) {
            return "<text x=\"${x}\" y=\"${chartNum(y)}\" text-anchor=\"middle\">${SvgEscaper.text(lines[0])}</text>"
        }
        let out = StringBuilder("<text text-anchor=\"middle\" xml:space=\"preserve\">")
        for (line in lines) {
            out.append("<tspan x=\"${x}\" y=\"${chartNum(y)}\">${SvgEscaper.text(line)}</tspan>")
            y += step
        }
        out.append("</text>")
        return out.toString()
    }
}

private class PacketCanvas {
    let t: ChartTools
    let labelSize: Float64
    let bitSize: Float64
    let minSize: Float64
    let rowHeight: Float64
    let paddingX: Float64
    let paddingY: Float64
    let showBits: Bool
    let descending: Bool
    let down: Bool
    var columns: Int64
    var bitWidth: Float64
    let maxEnd: Int64
    let wrapped = HashMap<String, PacketLabel>()
    let fitted = HashMap<String, (String, Float64)>()

    PacketCanvas(t: ChartTools, model: PacketModel, down: Bool) {
        this.t = t
        this.down = down
        labelSize = floor(t.font.size * 0.875 + 0.5)
        bitSize = floor(t.font.size * 0.625 + 0.5)
        minSize = floor(t.font.size * 0.5 + 0.5)
        columns = Int64(floor(packetOption(t, "bitsPerRow", 32.0, 1.0, 4096.0)))
        bitWidth = packetOption(t, "bitWidth", 32.0, 1.0, 400.0)
        rowHeight = packetOption(t, "rowHeight", 32.0, 1.0, 400.0)
        paddingX = packetOption(t, "paddingX", 5.0, 0.0, 400.0)
        paddingY = packetOption(t, "paddingY", 5.0, 0.0, 400.0)
        showBits = t.flag("showBits")
        descending = t.str("bitOrder") == "descending"
        maxEnd = if (model.fields.isEmpty()) { -1 } else { min(columns * 10000 - 1, model.fields[model.fields.size-1].end) }
        if (down) {
            let room = (t.options.availableWidth ?? 320.0) - 16.0
            var alternate: Int64 = 8
            while (alternate < columns && Float64(alternate * 2) <= room / min(bitWidth, 18.0)) { alternate *= 2 }
            alternate = min(columns, alternate)
            if (maxEnd < alternate * 10000) { columns = alternate }
            bitWidth = min(bitWidth, max(18.0, room / Float64(columns)))
        }
    }

    func measure(value: String, size: Float64): Float64 {
        let style = MermaidFontStyle(family: t.font.family, size: size)
        return t.measurer.measureText(value, style).width
    }

    func wrap(label: String, count: Int64, room: Float64): PacketLabel {
        if (let Some(v) <- wrapped.get(count.toString() + ":" + label)) { return v }
        let lines = ArrayList<String>()
        if (!label.isEmpty()) {
            for (raw in label.split("\n", removeEmpty: false)) {
                let chars = raw.toRuneArray()
                if (chars.isEmpty()) { lines.add("") }
                var from: Int64 = 0
                while (from < chars.size) {
                    var lo: Int64 = 1
                    var hi: Int64 = 1
                    while (hi < chars.size - from && measure(String(chars[from..from+hi]), labelSize) <= room) {
                        hi = min(chars.size - from, hi * 2)
                    }
                    while (lo < hi) {
                        let mid = (lo + hi + 1) / 2
                        if (measure(String(chars[from..from+mid]), labelSize) <= room) { lo = mid } else { hi = mid-1 }
                    }
                    var end = from + lo
                    let wraps = end < chars.size
                    if (wraps && !String(chars[end]).trimAscii().isEmpty()) {
                        var i = end - 1
                        while (i > from && !String(chars[i]).trimAscii().isEmpty()) { i-- }
                        if (i > from) { end = i + 1 }
                    }
                    let line = String(chars[from..end])
                    let trimmed = line.trimAsciiEnd()
                    lines.add(if (wraps && !trimmed.isEmpty()) { trimmed } else { line })
                    from = end
                    while (wraps && from < chars.size && String(chars[from]).trimAscii().isEmpty()) { from++ }
                }
            }
        }
        let result = PacketLabel(lines.toArray(), labelSize)
        wrapped[count.toString() + ":" + label] = result
        return result
    }

    func fit(label: String, count: Int64, room: Float64): (String, Float64) {
        if (let Some(v) <- fitted.get(count.toString() + ":" + label)) { return v }
        var text = label
        var size = labelSize
        if (room <= 0.0) { text = "" }
        let naturalWidth = measure(text, size)
        if (naturalWidth > room && !text.isEmpty()) {
            size = max(minSize, floor(size * room / naturalWidth))
            while (size >= minSize && measure(text, size) > room) { size -= 1.0 }
            if (size < minSize) {
                size = minSize
                let chars = text.toRuneArray()
                var lo: Int64 = 0
                var hi = chars.size - 1
                while (lo < hi) {
                    let mid = (lo + hi + 1) / 2
                    if (measure(String(chars[..mid]).trimAsciiEnd() + "…", size) <= room) { lo = mid } else { hi = mid - 1 }
                }
                text = if (lo == 0) { "" } else { String(chars[..lo]).trimAsciiEnd() + "…" }
            }
        }
        fitted[count.toString() + ":" + label] = (text,size)
        return (text,size)
    }

    func draw(model: PacketModel): NineDrawing {
        let rows = ArrayList<ArrayList<PacketField>>()
        for (field in model.fields) {
            var start = field.start
            while (start <= min(maxEnd, field.end)) {
                let index = start / columns
                let end = min(field.end, (index + 1) * columns - 1)
                if (index == rows.size) { rows.add(ArrayList<PacketField>()) }
                rows[index].add(PacketField(start, end, field.label))
                start = end + 1
            }
        }
        let gap = min(paddingX, bitWidth - 1.0)
        let width = if (rows.isEmpty()) { 0.0 } else { Float64(columns) * bitWidth - gap }
        let titleRoom = if (down) { max(80.0, (t.options.availableWidth ?? 320.0) - 16.0) } else { 4000.0 }
        let title = t.text(model.title, t.font.size, titleRoom, bold: true)
        let left = 8.0 + max(0.0, (title.width - width) / 2.0)
        let fields = StringBuilder()
        let bits = StringBuilder()
        let numbers = if (showBits) { bitSize + 4.0 } else { 0.0 }
        var rowTop = 8.0
        for (row in rows) {
            let y = rowTop + numbers
            var height = rowHeight
            if (down) {
                for (f in row) {
                    let count = f.end - f.start + 1
                    let w = Float64(count) * bitWidth - gap
                    height = max(height, wrap(f.label, count, max(1.0, w-6.0)).height + 10.0)
                }
            }
            for (f in row) {
                let count = f.end - f.start + 1
                let first = f.start % columns
                let x = left + Float64(if (descending) { columns - first - count } else { first }) * bitWidth
                let w = Float64(count) * bitWidth - gap
                let cx = x + w / 2.0
                let cy = y + height / 2.0
                fields.append("<g class=\"mermaid4cj-node\" data-id=\"${f.start}-${f.end}\">")
                fields.append(nineBox(x,y,w,height," fill=\"var(--_s)\" stroke=\"var(--_b)\" style=\"rx:var(--_r)\""))
                if (down) {
                    fields.append(wrap(f.label, count, max(1.0,w-6.0)).paint(cx,cy))
                } else {
                    let (value, size) = fit(f.label, count, w - 6.0)
                    if (!value.isEmpty() && size <= height) {
                        let attr = if (size == labelSize) { "" } else { " font-size=\"${chartNum(size)}\"" }
                        fields.append("<text x=\"${chartNum(cx)}\" y=\"${chartNum(cy+size*0.35)}\"${attr}>${SvgEscaper.text(value)}</text>")
                    }
                }
                fields.append("</g>")
                if (showBits) {
                    let by = chartNum(y-4.0)
                    if (count == 1) {
                        bits.append("<text x=\"${chartNum(cx)}\" y=\"${by}\" text-anchor=\"middle\">${f.start}</text>")
                    } else {
                        let lead = if (descending) { f.end } else { f.start }
                        let trail = if (descending) { f.start } else { f.end }
                        bits.append("<text x=\"${chartNum(x)}\" y=\"${by}\">${lead}</text>")
                        bits.append("<text x=\"${chartNum(x+w)}\" y=\"${by}\" text-anchor=\"end\">${trail}</text>")
                    }
                }
            }
            rowTop = y + height + paddingY
        }
        let rowsHeight = if (rows.isEmpty()) { 0.0 } else { rowTop - 8.0 - paddingY }
        let titleGap = if (title.height > 0.0 && rowsHeight > 0.0) { 12.0 } else { 0.0 }
        let totalW = ceil(max(width, title.width) + 16.0)
        let totalH = ceil(rowsHeight + title.height + titleGap + 16.0)
        let out = StringBuilder()
        if (!rows.isEmpty()) {
            out.append("<g class=\"mermaid4cj-packet-fields\" font-size=\"${chartNum(labelSize)}\" text-anchor=\"middle\">${fields.toString()}</g>")
        }
        if (showBits && !rows.isEmpty()) {
            out.append("<g class=\"mermaid4cj-packet-bits\" font-size=\"${chartNum(bitSize)}\" fill=\"var(--_m)\">${bits.toString()}</g>")
        }
        out.append(title.paint(totalW/2.0,totalH-8.0-title.height/2.0,attrs:" class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\""))
        return NineDrawing(totalW,totalH,out.toString())
    }
}

internal func preparePacket(context: MermaidSourceContext): MermaidPreparedRender {
    let kind = DiagramKind.Packet
    try {
        let model = parsePacket(context)
        return MermaidPreparedRender(kind, context.body.size, {opts =>
            let t = ChartTools(opts, kind, "packet")
            let drawing = nineTurn(opts, {down => PacketCanvas(t, model, down).draw(model)})
            MermaidRenderResult(familySvgDocument(opts, kind, "packet", drawing.width, drawing.height, drawing.content), kind: kind)
        }, binding: {fresh => fresh.withMetadata(MermaidMetadata(accTitle: model.accTitle, accDescription: model.accDescription))})
    } catch (e: Exception) { return chartFailed(context, kind, e.message) }
}
