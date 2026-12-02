package mermaid4cj.svg

import std.collection.{ArrayList, HashMap}
import std.math.floor
import mermaid4cj.core.*
import mermaid4cj.layout.{GraphPoint, StateLayoutKind, StateLayoutLabel, StateLayoutNode, StateLayoutPlan}
import mermaid4cj.svg.xml.XmlWriter

internal func stateCanAlignBody(plan: StateLayoutPlan, arrows: Array<?String>,
    matrices: ArrayList<MermaidAffineTransform>): Bool {
    for (i in 0..plan.nodes.size) {
        let node = plan.nodes[i]
        if (node.kind == StateLayoutKind.Region || node.kind == StateLayoutKind.NoteGroup) {
            continue
        }
        let physical = plan.physical[i].spec
        if (node.source.look != "classic" ||
            !stateCanWritePaint(node) || physical.sketched ||
            !svgIdentityTransform(physical.group) || !physical.parts.iterator().all({p => svgIdentityTransform(p.matrix)}) ||
            !stateCanWriteLabel(node.label, node) ||
            !node.descriptions.iterator().all({label => stateCanWriteLabel(label, node)})) {
            return false
        }
    }
    for (i in 0..plan.edges.size) {
        let edge = plan.edges[i]
        if ((arrows[i].isNone() && edge.source.pattern != Some("dashed")) ||
            !svgIdentityTransform(matrices[i]) || !statePlainLabel(edge.label)) {
            return false
        }
    }
    return plan.title.map({title => statePlainLabel(title, weight: 700)}).getOrDefault({=> true})
}

private func stateStyleName(style: String): String {
    return style.split(":")[0].trimAscii().toAsciiLower()
}

private func stateCanWritePaint(node: StateLayoutNode): Bool {
    if (node.source.cssStyles.isEmpty() && node.source.cssCompiledStyles.isEmpty()) {
        return true
    }
    if (node.kind != StateLayoutKind.State && node.kind != StateLayoutKind.Described &&
        node.kind != StateLayoutKind.Composite) {
        return node.source.cssStyles.iterator().all({value => stateSvgBoxStyle(stateStyleName(value))}) &&
            node.source.cssCompiledStyles.iterator().all({value => stateSvgBoxStyle(stateStyleName(value))})
    }
    let supported = {value: String =>
        let name = stateStyleName(value)
        stateSvgBoxStyle(name) || ["fill", "stroke", "stroke-width", "color", "font-weight", "font-style"].contains(name)
    }
    return node.source.cssStyles.iterator().all(supported) && node.source.cssCompiledStyles.iterator().all(supported)
}

private func stateSvgBoxStyle(name: String): Bool {
    return name.isEmpty() || name == "background" || name == "border"
}

private func stateHasStyle(node: StateLayoutNode, name: String): Bool {
    return node.source.cssStyles.iterator().any({value => stateStyleName(value) == name}) ||
        node.source.cssCompiledStyles.iterator().any({value => stateStyleName(value) == name})
}

private func stateCanWriteLabel(label: StateLayoutLabel, node: StateLayoutNode): Bool {
    if (!stateHasStyle(node, "font-weight") && !stateHasStyle(node, "font-style") && !stateHasStyle(node, "color")) {
        return statePlainLabel(label) || stateUniformBold(label)
    }
    let geometry = label.prepared.geometry
    if (geometry.styledPlan.flatMap({plan => plan.transform}).isSome()) {
        return false
    }
    let font = stateAlignedTextStyle(label).font
    return geometry.parsed.runs.iterator().all({run => run.href.isNone() && !run.underline &&
        !run.strike && !run.font.monospace && run.font.weight == font.weight && run.font.italic == font.italic &&
        run.font.family == font.family && run.font.size == font.size && run.font.baselineShift == 0.0})
}

private func stateAlignedTextStyle(label: StateLayoutLabel): MermaidComputedStyle {
    return label.prepared.geometry.styledPlan.map({plan => plan.rootStyle}) ?? label.style
}

private func stateWriteStyle(out: XmlWriter, declarations: String, names: Array<String>, label!: Bool = false): Unit {
    if (declarations.isEmpty()) {
        return
    }
    let css = StringBuilder()
    let lastValues = HashMap<String, String>()
    for ((property, value) in stateSvgAuthoredDeclarations(declarations)) {
        let name = if (label && property == "color") { "fill" } else { property }
        if (names.contains(name) && lastValues.get(name) != Some(value)) {
            lastValues[name] = value
            css.append(name)
            css.append(":")
            css.append(value)
            css.append(";")
        }
    }
    if (css.size > 0) {
        out.attribute("style", css.toString())
    }
}

private func stateSurfaceInk(plan: StateLayoutPlan, index: Int64): ?String {
    let node = plan.nodes[index]
    if (!stateHasStyle(node, "fill")) {
        return None
    }
    let shape = plan.physical[index].shape
    return shape.readProperty("fill").flatMap({fill => mermaidContrastInk(fill, true, shape.properties)})
}

private func stateUniformBold(label: StateLayoutLabel): Bool {
    let runs = label.prepared.geometry.parsed.runs
    return !runs.isEmpty() && statePlainLabel(label, weight: 700) && runs.iterator().all({run => run.font.weight == 700})
}

internal func statePlainLabel(label: StateLayoutLabel, weight!: Int64 = 400): Bool {
    let geometry = label.prepared.geometry
    if (geometry.styledPlan.flatMap({plan => plan.transform}).isSome()) {
        return false
    }
    return geometry.parsed.runs.iterator().all({run => run.href.isNone() && run.color.isNone() && !run.underline &&
        !run.strike && !run.font.italic && !run.font.monospace && (run.font.weight == 400 || run.font.weight == weight)})
}

internal func stateAppendAlignedTitle(out: XmlWriter, plan: StateLayoutPlan, center: Float64): Unit {
    let title = plan.title.getOrThrow()
    stateAlignedLabel(out, title, center, 8.0 + title.height / 2.0, plan.rootStyle.font.size,
        forceSpans: true, attributes: {writer =>
            writer.attribute("class", "state-diagram-title")
            writer.attribute("font-weight", "var(--_tw)")
        })
}

// Render already measured classic states in paint order. Node primitives use
// local coordinates, labels draw over the edge group, and arrow tips keep the
// same geometry as the trimmed routes.
internal func stateAppendAlignedBody(out: XmlWriter, plan: StateLayoutPlan, paths: ArrayList<MermaidCurvePath>,
    arrows: Array<?String>, titleBodyOffset: ?GraphPoint, appendDividers: () -> Unit): Unit {
    if (let Some(offset) <- titleBodyOffset) {
        stateAppendAlignedTitle(out, plan, plan.titleOrigin.x)
        out.start("g")
        out.attribute("transform", "translate(${svgRouteCoordinate(offset.x)},${svgRouteCoordinate(offset.y)})")
    }
    let roots = ArrayList<Int64>()
    let count = plan.nodes.size
    let children = Array<ArrayList<Int64>>(count, {_ => ArrayList<Int64>()})
    let wrapped = Array<Bool>(count, repeat: false)
    for (edge in plan.edges) {
        let i = edge.graph.source
        if (i == edge.graph.target && plan.nodes[i].kind == StateLayoutKind.Composite) {
            wrapped[i] = true
        }
    }
    // A composite with a loop occupies a hidden layout group. Its painted
    // nodes are visited one level below the regular members of that scope.
    for (hidden in [false, true]) {
        for (i in 0..count) {
            if (wrapped[i] != hidden) {
                continue
            }
            let entry = if (hidden) { count + i } else { i }
            if (let Some(parent) <- plan.nodes[i].parent) {
                children[parent].add(entry)
            } else {
                roots.add(entry)
            }
        }
    }
    let regionIds = Array<?String>(plan.nodes.size, {_ => None<String>})
    var dividerCount: Int64 = 0
    for (node in plan.nodes) {
        if (node.kind == StateLayoutKind.Region && !node.source.id.startsWith("state-region-")) {
            dividerCount++
        }
    }
    for (i in 0..plan.nodes.size) {
        if (plan.nodes[i].kind == StateLayoutKind.Region && plan.nodes[i].source.id.startsWith("state-region-")) {
            dividerCount++
            regionIds[i] = Some("divider-id-" + dividerCount.toString())
        }
    }
    let order = ArrayList<Int64>()
    var index: Int64 = 0
    while (index < roots.size) {
        let entry = roots[index]
        if (entry >= count) {
            roots.add(entry - count)
        } else {
            order.add(entry)
            for (child in children[entry]) {
                roots.add(child)
            }
        }
        index++
    }
    if (order.iterator().any({i => plan.nodes[i].kind == StateLayoutKind.Composite})) {
        out.start("g")
        out.attribute("class", "state-composites")
        for (i in order) {
            if (plan.nodes[i].kind == StateLayoutKind.Composite) {
                stateAlignedNode(out, plan, i)
            }
        }
        out.end()
    }
    appendDividers()
    if (!plan.edges.isEmpty()) {
        out.start("g")
        out.attribute("class", "state-transitions")
        out.attribute("fill", "none")
        out.attribute("stroke", plan.paints.line)
        out.attribute("stroke-linecap", "round")
        for (i in 0..plan.edges.size) {
            let edge = plan.edges[i]
            out.start("g")
            out.attribute("class", "state-transition-group")
            let contrast = stateRouteInk(plan, i, paths[i])
            if (edge.source.pattern == Some("dashed")) {
                out.attribute("stroke", contrast ?? plan.paints.border)
                out.attribute("stroke-dasharray", "3 4")
            } else if (let Some(ink) <- contrast) {
                out.attribute("stroke", ink)
            }
            out.attribute("data-id", edge.source.id)
            out.start("path")
            out.attribute("class", "state-transition")
            out.attribute("d", paths[i].svg(routePairs: true))
            out.end()
            if (let Some(arrow) <- arrows[i]) {
                out.start("path")
                out.attribute("class", "state-arrow")
                out.attribute("d", arrow)
                out.attribute("fill", contrast ?? plan.paints.line)
                out.attribute("stroke", "none")
                out.end()
            }
            out.end()
        }
        out.end()
    }
    let small = floor(plan.rootStyle.font.size * 0.875 + 0.5)
    var hasLabels = false
    for (i in 0..plan.edges.size) {
        let label = plan.edges[i].label
        if (let Some(center) <- plan.geometry.routes[i].labelCenter && label.width > 0.0 && label.height > 0.0) {
            if (!hasLabels) {
                out.start("g")
                out.attribute("class", "state-edge-labels")
                out.attribute("font-size", svgRouteCoordinate(small))
                hasLabels = true
            }
            out.start("g")
            out.attribute("class", "state-edge-label")
            out.attribute("data-id", plan.edges[i].source.id)
            stateAlignedRect(out, center.x - label.width / 2.0 - 4.0, center.y - label.height / 2.0,
                label.width + 8.0, label.height, 3.0, plan.paints.background, None<String>, classes: "state-edge-label-bg")
            stateAlignedLabel(out, label, center.x, center.y, small)
            out.end()
        }
    }
    if (hasLabels) {
        out.end()
    }
    out.start("g")
    out.attribute("class", "state-nodes")
    out.finishStart()
    for (i in order) {
        let kind = plan.nodes[i].kind
        if (kind != StateLayoutKind.Composite && kind != StateLayoutKind.Note && kind != StateLayoutKind.NoteGroup &&
            kind != StateLayoutKind.Region) {
            let id = if (let Some(parent) <- plan.nodes[i].parent && let Some(region) <- regionIds[parent]) {
                match (kind) {
                    case StateLayoutKind.Start => Some(region + "_start")
                    case StateLayoutKind.End => Some(region + "_end")
                    case _ => None<String>
                }
            } else {
                None<String>
            }
            stateAlignedNode(out, plan, i, id: id)
        }
    }
    for (i in order) {
        if (plan.nodes[i].kind == StateLayoutKind.Note) {
            stateAlignedNode(out, plan, i)
        }
    }
    out.end()
    if (titleBodyOffset.isSome()) {
        out.end()
    }
}

// Use a filled composite's contrasting ink only when the entire route and
// both endpoints are inside it. Walk inner scopes before their enclosing fills.
private func stateRouteInk(plan: StateLayoutPlan, i: Int64, path: MermaidCurvePath): ?String {
    let edge = plan.edges[i]
    var parent = plan.nodes[edge.graph.source].parent
    while (let Some(index) <- parent) {
        let node = plan.nodes[index]
        if (node.kind == StateLayoutKind.Composite && let Some(ink) <- stateSurfaceInk(plan, index)) {
            let origin = plan.origins[index]
            let spec = plan.physical[index].spec
            let inside = {point: GraphPoint => point.x >= origin.x && point.x <= origin.x + spec.width &&
                point.y >= origin.y && point.y <= origin.y + spec.height}
            let route = plan.geometry.routes[i]
            if (!route.points.isEmpty() && inside(route.points[0]) && inside(route.points[route.points.size - 1]) &&
                path.commands.iterator().all({command => match (command) {
                    case MermaidCurveCommand.Move(point) => inside(point)
                    case MermaidCurveCommand.Line(point) => inside(point)
                    case MermaidCurveCommand.Cubic(a, b, end) => inside(a) && inside(b) && inside(end)
                    case MermaidCurveCommand.Quadratic(a, end) => inside(a) && inside(end)
                    case _ => false
                }})) {
                return Some(ink)
            }
        }
        parent = node.parent
    }
    return None
}

private func stateAlignedNode(out: XmlWriter, plan: StateLayoutPlan, index: Int64, id!: ?String = None): Unit {
    let node = plan.nodes[index]
    let spec = plan.physical[index].spec
    let origin = plan.origins[index]
    let center = GraphPoint(origin.x + spec.labelAnchor.x, origin.y + spec.labelAnchor.y)
    let width = spec.width
    let height = spec.height
    let theme = plan.paints
    let size = plan.rootStyle.font.size
    let ink = stateSurfaceInk(plan, index)
    let labelClass = {writer: XmlWriter => writer.attribute("class", "state-label")}
    let shapeStyle = {writer: XmlWriter => stateWriteStyle(writer, node.styleInput.shapeRaw, ["fill", "stroke", "stroke-width"])}
    let labelStyle = {writer: XmlWriter, label: StateLayoutLabel =>
        let style = stateAlignedTextStyle(label)
        if (!stateHasStyle(node, "color") && let Some(value) <- ink) {
            writer.attribute("fill", value)
        }
        stateWriteStyle(writer, node.styleInput.labelRaw, ["fill", "font-weight", "font-style"], label: true)
        if (stateUniformBold(label) || (stateHasStyle(node, "font-weight") && style.font.weight >= 700)) {
            writer.attribute("font-weight", "var(--_w)")
        }
        if (stateHasStyle(node, "font-style") && style.font.italic) {
            writer.attribute("font-style", "italic")
        }
    }
    let font = stateAlignedTextStyle(node.label).font
    let styledSpans = stateUniformBold(node.label) || stateHasStyle(node, "font-weight") && font.weight >= 700 ||
        stateHasStyle(node, "font-style") && font.italic
    out.start("g")
    out.attribute("class", String.join(node.groupElement.classes, delimiter: " "))
    out.attribute("data-id", id ?? node.source.id)
    if (node.kind != StateLayoutKind.Composite) {
        out.attribute("transform", "translate(${svgRouteCoordinate(center.x)},${svgRouteCoordinate(center.y)})")
    }
    let href = node.groupElement.attributes.get("href")
    if (let Some(url) <- href) {
        out.start("a")
        out.attribute("href", url)
        out.attribute("target", "_blank")
        out.attribute("rel", "noopener noreferrer")
    }
    if (let Some(link) <- node.link) {
        let tooltip = mermaidDecodeEntities(link.tooltip)
        if (!tooltip.isEmpty()) {
            out.start("title")
            out.text(tooltip)
            out.end()
        }
    }
    match (node.kind) {
        case StateLayoutKind.Start => stateAlignedCircle(out, node.startRadius, theme.line, None<String>)
        case StateLayoutKind.End =>
            stateAlignedCircle(out, node.endOuterRadius, theme.background, theme.line)
            stateAlignedCircle(out, node.endInnerRadius, theme.line, None<String>)
        case StateLayoutKind.Fork | StateLayoutKind.Join =>
            stateAlignedRect(out, -width / 2.0, -height / 2.0, width, height, 2.0, theme.line, None<String>)
        case StateLayoutKind.Choice =>
            let w = svgRouteCoordinate(width / 2.0)
            let h = svgRouteCoordinate(height / 2.0)
            out.start("polygon")
            out.attribute("points", "0,-${h} ${w},0 0,${h} -${w},0")
            out.attribute("fill", theme.surface)
            out.attribute("stroke", theme.border)
            out.end()
        case StateLayoutKind.Note =>
            let (outline, crease) = svgFoldedNotePaths(width, height)
            stateAlignedRule(out, outline, theme.background, theme.border)
            stateAlignedRule(out, crease, "none", theme.border)
            let small = floor(size * 0.875 + 0.5)
            stateAlignedLabel(out, node.label, 0.0, 0.0, small, attributes: {writer =>
                labelClass(writer)
                writer.attribute("font-size", svgRouteCoordinate(small))
                writer.attribute("fill", theme.muted)
            })
        case StateLayoutKind.Composite =>
            stateAlignedRect(out, origin.x, origin.y, width, height, node.radius, theme.surfaceAlt, theme.border,
                opacity: if (stateHasStyle(node, "fill")) { None<String> } else { Some("0.5") }, attributes: shapeStyle)
            if (node.titleHeight > 0.0) {
                let y = origin.y + node.titleHeight
                stateAlignedRule(out, "M${svgRouteCoordinate(origin.x)},${svgRouteCoordinate(y)}H${svgRouteCoordinate(origin.x + width)}",
                    "none", theme.border, attributes: {writer => stateWriteStyle(writer, node.styleInput.shapeRaw, ["stroke", "stroke-width"])})
                stateAlignedLabel(out, node.label, center.x, origin.y + node.titleHeight / 2.0 + node.titleShift, size,
                    forceSpans: styledSpans, attributes: {writer => labelClass(writer); labelStyle(writer, node.label)})
            }
        case _ =>
            stateAlignedRect(out, -width / 2.0, -height / 2.0, width, height, min(node.radius, height / 2.0),
                theme.surface, theme.border, attributes: shapeStyle)
            if (node.kind == StateLayoutKind.Described) {
                var y = node.padY - height / 2.0 + node.label.height
                stateAlignedRule(out,
                    "M${svgRouteCoordinate(-width / 2.0)},${svgRouteCoordinate(y + 6.0)}H${svgRouteCoordinate(width / 2.0)}",
                    "none", theme.border, attributes: {writer => stateWriteStyle(writer, node.styleInput.shapeRaw, ["stroke", "stroke-width"])})
                stateAlignedLabel(out, node.label, 0.0, y - node.label.height / 2.0, size,
                    forceSpans: styledSpans, attributes: {writer => labelClass(writer); labelStyle(writer, node.label)})
                y += 14.0
                let small = floor(size * 0.875 + 0.5)
                for (line in node.descriptions) {
                    stateAlignedLabel(out, line, 0.0, y + line.height / 2.0, small, forceSpans: styledSpans, attributes: {writer =>
                        writer.attribute("class", "state-description")
                        writer.attribute("font-size", svgRouteCoordinate(small))
                        labelStyle(writer, line)
                    })
                    y += line.height
                }
            } else {
                stateAlignedLabel(out, node.label, 0.0, 0.0, size,
                    forceSpans: styledSpans, attributes: {writer => labelClass(writer); labelStyle(writer, node.label)})
            }
    }
    if (href.isSome()) {
        out.end()
    }
    out.end()
}

private func stateAlignedCircle(out: XmlWriter, radius: Float64, fill: String, stroke: ?String): Unit {
    out.start("circle")
    out.attribute("class", "state-node")
    out.attribute("r", svgRouteCoordinate(radius))
    out.attribute("fill", fill)
    if (let Some(value) <- stroke) {
        out.attribute("stroke", value)
    }
    out.end()
}

private func stateAlignedRect(out: XmlWriter, x: Float64, y: Float64, w: Float64, h: Float64, radius: Float64,
    fill: String, stroke: ?String, opacity!: ?String = None, classes!: String = "state-node", attributes!: (XmlWriter) -> Unit = {_ => ()}): Unit {
    out.start("rect")
    out.attribute("class", classes)
    out.attribute("x", svgRouteCoordinate(x))
    out.attribute("y", svgRouteCoordinate(y))
    out.attribute("width", svgRouteCoordinate(w))
    out.attribute("height", svgRouteCoordinate(h))
    out.attribute("rx", svgRouteCoordinate(radius))
    out.attribute("fill", fill)
    if (let Some(value) <- opacity) {
        out.attribute("fill-opacity", value)
    }
    if (let Some(value) <- stroke) {
        out.attribute("stroke", value)
    }
    attributes(out)
    out.end()
}

private func stateAlignedRule(out: XmlWriter, path: String, fill: String, stroke: String,
    attributes!: (XmlWriter) -> Unit = {_ => ()}): Unit {
    out.start("path")
    out.attribute("class", "state-compartment-divider")
    out.attribute("d", path)
    out.attribute("fill", fill)
    out.attribute("stroke", stroke)
    attributes(out)
    out.end()
}

private func stateAlignedLabel(out: XmlWriter, label: StateLayoutLabel, x: Float64, center: Float64, size: Float64,
    forceSpans!: Bool = false, attributes!: (XmlWriter) -> Unit = {_ => ()}): Unit {
    let lines = label.prepared.geometry.lines
    if (lines.isEmpty()) {
        return
    }
    let shift = size * 0.35
    if (lines.size == 1 && !forceSpans) {
        let text = String.join(Array<String>(lines[0].runs.size, {i => lines[0].runs[i].run.text}), delimiter: "")
        appendSvgCenteredLabel(out, text, x, center + shift, attributes: attributes)
        return
    }
    let lineHeight = label.height / Float64(lines.size)
    let top = center - label.height / 2.0
    out.start("text")
    attributes(out)
    out.attribute("text-anchor", "middle")
    out.attribute("xml:space", "preserve")
    for (i in 0..lines.size) {
        out.start("tspan")
        out.attribute("x", svgRouteCoordinate(x))
        out.attribute("y", svgRouteCoordinate(top + (Float64(i) + 0.5) * lineHeight + shift))
        let line = lines[i]
        if (line.runs.isEmpty()) {
            out.text(" ")
        } else {
            for (run in line.runs) {
                out.text(run.run.text)
            }
        }
        out.end()
    }
    out.end()
}
