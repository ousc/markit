package mermaid4cj

import mermaid4cj.core.*
import mermaid4cj.svg.{SvgEscaper, familySvgDocument}
import mermaid4cj.parser.kanbanMetadata
import std.math.{floor, ceil}
import std.collection.ArrayList
import std.regex.Regex

// upstream's common/outline grammar, kanban/db.ts and kanban/render.ts.
private class KanbanItem {
    var label: String
    var priority = ""
    var ticket = ""
    var assigned = ""
    var classes = ""
    var icon = ""
    let cards = ArrayList<KanbanItem>()
    let id: String
    KanbanItem(id: String, label: String) {
        this.id = id
        this.label = label
    }
}

private func kanbanParse(src: String): Array<KanbanItem> {
    let tokens = kanbanOutline(src)
    let sections = ArrayList<KanbanItem>()
    var i: Int64 = 0
    var level: Int64 = 0
    var last: ?KanbanItem = None
    var misplaced: ?KanbanItem = None
    func token(): String {
        return tokens[i].kind
    }
    func stop(): Bool {
        return token() == "nl" || token() == "empty" || token() == "eof"
    }
    func take(kind: String): String {
        if (token() != kind) {
            throw IllegalArgumentException("Expected " + kind + " at offset " + tokens[i].offset.toString())
        }
        i++
        return tokens[i - 1].text
    }
    while (token() == "nl" || token() == "empty") {
        i++
    }
    take("kanban")
    while (token() != "end") {
        while (stop()) {
            i++
        }
        if (token() == "end") {
            break
        }
        var indent: Int64 = 0
        if (token() == "indent") {
            indent = take("indent").toRuneArray().size
        }
        if (stop()) {
            continue
        }
        if (token() == "class" || token() == "icon") {
            let kind = token();
            let v = take(kind)
            if (let Some(n) <- last) {
                if (kind == "class") {
                    n.classes = Regex("[^A-Za-z0-9_-]+").replaceAll(v, " ").trimAscii()
                } else {
                    n.icon = v
                }
            }
            if (!stop()) {
                throw IllegalArgumentException("Expected end of decoration")
            }
            continue
        }
        var id = if (token() == "id") {
            take("id")
        } else {
            ""
        }
        var label = id
        if (token() == "open") {
            i++;
            label = take("label")
            take("close")
            if (id.isEmpty()) {
                id = label
            }
        } else if (id.isEmpty()) {
            throw IllegalArgumentException("Expected node at offset " + tokens[i].offset.toString())
        }
        var meta: ?String = None
        if (token() == "data") {
            let data = StringBuilder()
            while (token() == "data") {
                data.append(take("data"))
            }
            meta = Some(data.toString())
        }
        if (!stop()) {
            if (meta.isSome() && token()=="end") {
                throw IllegalArgumentException(chartParseMessage(src,src.size,"'SPACELINE', 'NL', 'EOF', 'SHAPE_DATA'","1",false))
            }
            throw IllegalArgumentException("Expected end of node at offset " + tokens[i].offset.toString())
        }
        if (let Some(prior) <- misplaced) {
            throw IllegalArgumentException("Items without section detected, found section (\"" + prior.label + "\")")
        }
        let node = KanbanItem(id, label)
        if (let Some(yaml) <- meta) {
            let data = kanbanMetadata(id, yaml)
            let shape = data.get("shape") ?? ""
            if (shape != shape.toAsciiLower() || shape.contains("_")) {
                throw IllegalArgumentException("No such shape: " + shape + ". Shape names should be lowercase.")
            }
            node.label = data.get("label") ?? label
            node.icon = data.get("icon") ?? ""
            node.ticket = data.get("ticket") ?? ""
            node.assigned = data.get("assigned") ?? ""
            node.priority = (data.get("priority") ?? "").trimAscii().toAsciiLower()
        }
        if (sections.isEmpty()) {
            level = indent
        }
        if (indent == level) {
            sections.add(node)
        } else {
            sections[sections.size - 1].cards.add(node);
            if (indent < level) {
                misplaced = Some(node)
            }
        }
        last = Some(node)
    }
    return sections.toArray()
}

private class KanbanCard {
    KanbanCard(let item: KanbanItem, let label: ChartText, let ticket: ChartText, let assigned: ChartText,
        let meta: Float64, let height: Float64) {}
}

private func kanbanRender(sections: Array<KanbanItem>, opts: MermaidRenderOptions): String {
    let tools = ChartTools(opts, DiagramKind.Kanban, "kanban")
    let size = tools.font.size;
    let small = floor(size * 0.875 + 0.5)
    let line = floor(size * 1.5 + 0.5);
    let smallLine = floor(small * 1.5 + 0.5)
    let preferred = tools.num("sectionWidth", 200.0)
    let own = if (preferred > 0.0) {
        max(80.0, min(2000.0, preferred))
    } else {
        200.0
    }
    let available = opts.availableWidth ?? 0.0
    let room = if (available > 0.0) {
        available - 16.0
    } else {
        1.0e100
    }
    let fits = Float64(sections.size) * (own + 12.0) - 12.0 <= room
    let perRow = if (fits) {
        max(1, sections.size)
    } else {
        max(1, Int64(floor((room + 12.0) / (own + 12.0))))
    }
    let column = if (fits) {
        own
    } else {
        max(0.0, max(min(own, room), min(floor((room + 12.0) / Float64(perRow)) - 12.0, own * 2.0)))
    }
    let baseUrl = tools.str("ticketBaseUrl");
    let cardWidth = column - 16.0;
    let textWidth = cardWidth - 20.0
    let titles = ArrayList<ChartText>();
    let cards = ArrayList<Array<KanbanCard>>();
    let bodies = ArrayList<Float64>()
    var head = line
    for (s in sections) {
        let count = tools.text(s.cards.size.toString(), small, 4000.0)
        let title = tools.fit(s.label, size, cardWidth - 20.0 - count.width, bold: true, md: true)
        titles.add(title);
        head = max(head, title.height)
        let list = ArrayList<KanbanCard>();
        var height = 0.0
        for (item in s.cards) {
            let label = tools.fit(item.label, small, textWidth, md: true)
            let ticket = tools.fit(item.ticket, small, textWidth);
            let assigned = tools.fit(item.assigned, small, textWidth)
            let meta = if (ticket.width + assigned.width + 8.0 > textWidth) {
                ticket.height + assigned.height
            } else {
                max(ticket.height, assigned.height)
            }
            let h = 20.0 + max(label.height, smallLine) + (if (meta > 0.0) {
                4.0 + meta
            } else {
                0.0
            })
            list.add(KanbanCard(item, label, ticket, assigned, meta, h));
            height += h + 8.0
        }
        cards.add(list.toArray());
        bodies.add(height)
    }
    head += 16.0
    let rowHeights = ArrayList<Float64>();
    let rowTops = ArrayList<Float64>()
    var first: Int64 = 0;
    var boardHeight = 0.0
    while (first < sections.size) {
        var tallest = 8.0
        for (i in first..min(first + perRow, sections.size)) {
            tallest = max(tallest, bodies[i])
        }
        rowTops.add(boardHeight);
        rowHeights.add(head + tallest);
        boardHeight += head + tallest
        first += perRow
        if (first < sections.size) {
            boardHeight += 12.0
        }
    }
    let title = tools.text(opts.sourceContext.flatMap({c => c.metadata.title}) ?? "", size, if (available > 0.0) {
        max(80.0, available - 16.0)
    } else {
        4000.0
    }, bold: true)
    let titleHeight = if (title.height > 0.0) {
        title.height + 16.0
    } else {
        0.0
    }
    let boardWidth = max(0.0, Float64(min(sections.size, perRow)) * (column + 12.0) - 12.0)
    let width = max(boardWidth, title.width);
    let left = 8.0 + (width - boardWidth) / 2.0
    let out = StringBuilder();
    let rounded = " style=\"rx:var(--_r)\""
    for (index in 0..sections.size) {
        let s = sections[index]
        let row = index / perRow
        let cls = if (s.classes.isEmpty()) {
            ""
        } else {
            " " + s.classes
        }
        out.append(
            "<g class=\"mermaid4cj-cluster mermaid4cj-column" + cls + "\" data-id=\"" + SvgEscaper.attribute(s.id) +
                "\" transform=\"translate(" + chartNum(left + Float64(index % perRow) * (column + 12.0)) + "," +
                chartNum(8.0 + titleHeight + rowTops[row]) + ")\">")
        out.append(
            "<rect width=\"" + chartNum(column) + "\" height=\"" + chartNum(rowHeights[row]) + "\" fill=\"var(--_s)\"" +
                rounded + "/>")
        out.append(
            titles[index].paint(12.0, 8.0 + titles[index].height / 2.0,
                attrs: " class=\"mermaid4cj-cluster-label\" font-weight=\"var(--_hw)\"", anchor: "start", block: true))
        out.append(
            "<text class=\"mermaid4cj-count\" x=\"" + chartNum(column - 12.0) + "\" y=\"" + chartNum(
                8.0 + line / 2.0 + small * 0.35) + "\" text-anchor=\"end\" font-size=\"" + chartNum(small) +
                "\" fill=\"var(--_m)\">" + s.cards.size.toString() + "</text>")
        var y = head
        for (card in cards[index]) {
            let item = card.item
            let mark = match (item.priority) {
                case "very high" => "stroke=\"var(--mmd-critical,#e45756)\""
                case "high" => "stroke=\"var(--mmd-critical,#e45756)\" opacity=\"0.5\""
                case "low" => "stroke=\"var(--_m)\" opacity=\"0.5\""
                case "very low" => "stroke=\"var(--_m)\""
                case _ => ""
            }
            let pc = if (mark.isEmpty()) {
                ""
            } else {
                " mermaid4cj-priority-" + item.priority.replace(" ", "-")
            }
            let classes = if (item.classes.isEmpty()) {
                ""
            } else {
                " " + item.classes
            }
            out.append(
                "<g class=\"mermaid4cj-node mermaid4cj-card" + pc + classes + "\" data-id=\"" + SvgEscaper.attribute(item.id) +
                    "\" transform=\"translate(8," + chartNum(y) + ")\" font-size=\"" + chartNum(small) + "\">")
            out.append(
                "<rect width=\"" + chartNum(cardWidth) + "\" height=\"" + chartNum(card.height) +
                    "\" fill=\"var(--_bg)\" stroke=\"var(--_b)\"" + rounded + "/>")
            if (!mark.isEmpty()) {
                out.append(
                    "<path class=\"mermaid4cj-priority\" d=\"M2.5,5V" + chartNum(card.height - 5.0) + "\" fill=\"none\" " +
                        mark + " stroke-width=\"3\" stroke-linecap=\"round\"/>")
            }
            out.append(
                card
                    .label
                    .paint(10.0, 10.0 + card.label.height / 2.0, attrs: " class=\"mermaid4cj-label\"", anchor: "start",
                        block: true))
            if (!item.ticket.isEmpty()) {
                let href = if (baseUrl.isEmpty()) {
                    None<String>
                } else {
                    mermaidSafeHref(baseUrl.replace("#TICKET#", item.ticket))
                }
                let color = if (href.isSome()) {
                    "var(--_c)"
                } else {
                    "var(--_m)"
                }
                if (let Some(url) <- href) {
                    out.append("<a href=\"" + SvgEscaper.attribute(url) + "\" target=\"_blank\" rel=\"noopener\">")
                }
                out.append(
                    card
                        .ticket
                        .paint(10.0, card.height - 10.0 - card.meta + card.ticket.height / 2.0,
                            attrs: " class=\"mermaid4cj-ticket\" fill=\"" + color + "\"", anchor: "start", block: true))
                if (href.isSome()) {
                    out.append("</a>")
                }
            }
            if (!item.assigned.isEmpty()) {
                out.append(
                    card
                        .assigned
                        .paint(cardWidth - 10.0, card.height - 10.0 - card.assigned.height / 2.0,
                            attrs: " class=\"mermaid4cj-assigned\" fill=\"var(--_m)\"", anchor: "end", block: true))
            }
            out.append("</g>");
            y += card.height + 8.0
        }
        out.append("</g>")
    }
    let total = ceil(width + 16.0)
    let content = title.paint(total / 2.0, 8.0 + title.height / 2.0,
        attrs: " class=\"mermaid4cj-title\" font-weight=\"var(--_tw)\"") + out.toString()
    return familySvgDocument(opts, DiagramKind.Kanban, "kanban", total, ceil(boardHeight + titleHeight + 16.0), content)
}

internal func prepareKanban(context: MermaidSourceContext): MermaidPreparedRender {
    try {
        let model = kanbanParse(context.body)
        return MermaidPreparedRender(DiagramKind.Kanban, context.body.size, {
            opts => MermaidRenderResult(kanbanRender(model, opts), kind: DiagramKind.Kanban)
        })
    } catch (e: Exception) {
        return chartFailed(context, DiagramKind.Kanban, e.message)
    }
}
