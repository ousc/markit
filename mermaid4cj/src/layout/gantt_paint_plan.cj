// Request-local Gantt used-style and transformed ink;not a persistent diagram tree.
package mermaid4cj.layout

import mermaid4cj.core.*
import mermaid4cj.core.{ThemePaints, MermaidStaticColorFacts, MermaidAffineTransform, mermaidCssTransform,
    mermaidCssTransformOrigin, mermaidJsNumberString, mermaidDecodeEntities}
import std.collection.{ArrayList, HashMap}
import std.math.{floor, ceil}
import std.deriving.*

@Derive[Equatable]
protected enum GanttInkKind {
    Section | Mask | Grid | Axis | Vert | Today | TodayArrow
}

protected class GanttInkBox {
    protected GanttInkBox(protected let x: Float64, protected let y: Float64, protected let width: Float64,
        protected let height: Float64) {
        for (v in [x, y, width, height]) {
            if (v.isNaN() || v.isInf()) {
                throw IllegalArgumentException("gantt.style.geometry: selected primitive/ancestor has nonfinite bounds")
            }
        }
    }
    protected func union(v: GanttInkBox): GanttInkBox {
        let a = min(x, v.x);
        let b = min(y, v.y);
        return GanttInkBox(a, b, max(x + width, v.x + v.width) - a, max(y + height, v.y + v.height) - b)
    }
    protected func moved(m: MermaidAffineTransform): GanttInkBox {
        let b = m.bounds(x, y, width, height);
        return GanttInkBox(b[0], b[1], b[2], b[3])
    }
}

protected class GanttContainerPaint {
    protected GanttContainerPaint(protected let element: MermaidStyleElement, protected let style: MermaidComputedStyle,
        protected let matrix: MermaidAffineTransform, protected let depth: Int64) {}
}

protected class GanttPhysicalLeaf {
    protected GanttPhysicalLeaf(protected let kind: GanttInkKind, protected let index: Int64,
        protected let shape: GanttLayoutShape) {}
}

protected class GanttPhysicalPlan {
    protected GanttPhysicalPlan(protected let leaves: Array<GanttPhysicalLeaf>,
        protected let containers: HashMap<String, GanttContainerPaint>, protected let width: Float64,
        protected let height: Float64, protected let viewX: Float64, protected let viewY: Float64) {}
    protected func leaf(kind: GanttInkKind, index: Int64): GanttLayoutShape {
        for (v in leaves) {
            if (v.kind == kind && v.index == index) {
                return v.shape
            }
        };
        throw IllegalStateException("Missing Gantt physical primitive")
    }
}

protected func ganttFacetKey(v: MermaidStyleElement): String {
    return if (v.parent.isNone()) {
        "svg#" + v.id
    } else {
        ganttFacetKey(v.parent.getOrThrow()) + "/" + v.tag + "${v.index}#" + v.id
    }
}

private func ganttBox(v: (Float64, Float64, Float64, Float64)): GanttInkBox {
    return GanttInkBox(v[0], v[1], v[2], v[3])
}

private func ganttInclude(boxes: HashMap<String, GanttInkBox>, key: String, box: GanttInkBox): Unit {
    boxes[key] = boxes.get(key).map({v => v.union(box)}) ?? box
}

private func ganttContainerMatrix(style: MermaidComputedStyle, box: GanttInkBox, fillBox: GanttInkBox, width: Float64,
    height: Float64): MermaidAffineTransform {
    let props = style.properties;
    let name = props.get("transform-box") ?? "view-box";
    let fill = name == "fill-box" || name == "stroke-box";
    let reference = if (name == "fill-box") {
        fillBox
    } else {
        box
    };
    let w = if (fill) {
        reference.width
    } else {
        width
    };
    let h = if (fill) {
        reference.height
    } else {
        height
    }
    let matrix = mermaidCssTransform(props.get("transform") ?? "none", fontSize: style.font.size, width: w, height: h)
    let origin = mermaidCssTransformOrigin(props.get("transform-origin") ?? "0px 0px", fontSize: style.font.size,
        width: w, height: h)
    if (matrix.isNone() || origin.isNone()) {
        throw IllegalArgumentException(
            "gantt.style.transform: selected ancestor requires finite resolved2D/reference-box facts")
    }
    let p = origin.getOrThrow();
    let x = p[0] + (if (fill) {
        reference.x
    } else {
        0.0
    });
    let y = p[1] + (if (fill) {
        reference.y
    } else {
        0.0
    })
    return MermaidAffineTransform(e: x, f: y).then(matrix.getOrThrow()).then(MermaidAffineTransform(e: -x, f: -y))
}
// All primitives use the same resolver and matrix used for emitted SVG;no SVG path parser.
protected func ganttFinishPhysical(layout: GanttLayoutResult, diagram: GanttDiagram, options: MermaidRenderOptions): GanttLayoutResult {
    let resolver = MermaidStyleResolver(options);
    let root = layout.rootElement;
    let parent = layout.rootStyle
    let paints = options
        .tokens
        .resolve(options.cssVariables, variables: parent.properties,
            facts: MermaidStaticColorFacts(currentColor: parent.properties.get("color")),
            declarations: parent.specifiedCustomProperties)
    let leaves = ArrayList<GanttPhysicalLeaf>();
    let facets = HashMap<String, MermaidStyleElement>();
    let boxes = HashMap<String, GanttInkBox>();
    let fills = HashMap<String, GanttInkBox>();
    let depths = HashMap<String, Int64>()
    let register = {
        element: MermaidStyleElement, box: GanttInkBox, fill: GanttInkBox =>
            var selected = element.parent;
            var depth: Int64 = 0;
            var at = element.parent
            while (let Some(v) <- at) {
                if (v.parent.isNone()) {
                    break
                };
                depth++;
                at = v.parent
            }
            while (let Some(v) <- selected) {
                if (v.parent.isNone()) {
                    break
                };
                let key = ganttFacetKey(v);
                facets[key] = v
                depths[key] = depth
                selected = v.parent
                depth--
            }
            if (let Some(v) <- element.parent) {
                ganttInclude(boxes, ganttFacetKey(v), box);
                ganttInclude(fills, ganttFacetKey(v), fill)
            }
    }
    let add = {
        kind: GanttInkKind, index: Int64, tag: String, classes: Array<String>, attributes: HashMap<String, String>,
            presentation: HashMap<String, String>, container: MermaidStyleElement, position: Int64, count: Int64, x: Float64,
            y: Float64, w: Float64, h: Float64, inlineCss: String, span: ?MermaidSourceSpan =>
            let attrs = attributes.clone();
            for ((k, v) in presentation) {
                attrs[k] = v
            };
            attrs["style"] = ""
            attrs["transform"] = ""
            let facet = MermaidStyleElement(tag, classes: classes, attributes: attrs, parent: container, index: position,
                count: count, pendingAttributeValues: ["style", "transform"])
            let physical = ganttResolveShape(facet, attrs, presentation.clone(), x, y, w, h, false, parent, resolver,
                layout.logicalWidth, layout.logicalHeight, inlineStyle: inlineCss, sourceSpan: span)
            leaves.add(GanttPhysicalLeaf(kind, index, physical));
            register(physical.element, ganttBox(physical.ink), ganttBox(physical.fillInk))
    }
    let num = {v: Float64 => mermaidJsNumberString(v)}
    let rect = {
        kind: GanttInkKind, index: Int64, classes: Array<String>, container: MermaidStyleElement, pos: Int64, count: Int64,
            x: Float64, y: Float64, w: Float64, h: Float64, fill: ?String =>
            let attrs = HashMap<String, String>();
            for ((k, v) in [("x", x), ("y", y), ("width", w), ("height", h)]) {
                attrs[k] = num(v)
            }
            let props = attrs.clone();
            if (let Some(v) <- fill) {
                props["fill"] = v
            };
            add(kind, index, "rect", classes, attrs, props, container, pos, count, x, y, w, h, "",
                None<MermaidSourceSpan>)
    }
    let path = {
        kind: GanttInkKind, index: Int64, classes: Array<String>, container: MermaidStyleElement, pos: Int64, count: Int64,
            d: String, x: Float64, y: Float64, w: Float64, h: Float64, props: HashMap<String, String>, inlineCss: String,
            span: ?MermaidSourceSpan =>
            let attrs = HashMap<String, String>();
            attrs["d"] = d
            if (kind == GanttInkKind.Vert) {
                attrs["data-id"] = diagram.tasks[layout.verts[index].taskIndex].id
            };
            add(kind, index, "path", classes, attrs, props, container, pos, count, x, y, w, h, inlineCss, span)
    }
    let sectionCount = max(1, options.config.gantt.numberSectionStyles ?? 4)
    for (i in 0..layout.sections.size) {
        let section = layout.sections[i];
        if (section.name.isEmpty() && layout.sections.size == 1) {
            continue
        };
        let index = section.index % sectionCount
        rect(GanttInkKind.Section, i, ["gantt-section-band", "section", "section${index}"], layout.groups[1], i + 1,
            layout.sections.size, layout.logicalViewX, section.y, layout.logicalWidth, section.height,
            if (index % 2 == 0) {
                paints.surface
            } else {
                "none"
            })
    }
    for (i in 0..layout.excluded.size) {
        let v = layout.excluded[i];
        rect(GanttInkKind.Mask, i, [], layout.groups[2], i + 1, layout.excluded.size, v[0], layout.top, v[1] - v[0],
            layout.bottom - layout.top, None<String>)
    }
    let empty = HashMap<String, String>()
    for (i in 0..layout.ticks.size) {
        let tick = layout.ticks[i];
        path(GanttInkKind.Grid, i, [], layout.groups[3], i + 1, layout.ticks.size + 1,
            "M" + num(tick.x) + "," + num(layout.gridTop) + "V" + num(layout.bottom), tick.x, layout.gridTop, 0.0,
            layout.bottom - layout.gridTop, empty, "", None<MermaidSourceSpan>)
    }
    if (!layout.tasks.isEmpty() || !layout.verts.isEmpty()) {
        let axisProps = HashMap<String, String>();
        axisProps["stroke-dasharray"] = "none"
        let axis = "M" + num(layout.left) + "," + num(layout.bottom) + "H" + num(layout.right) + (if (layout.topAxis) {
            "M" + num(layout.left) + "," + num(layout.gridTop) + "H" + num(layout.right)
        } else {
            ""
        })
        path(GanttInkKind.Axis, 0, ["gantt-axis-line"], layout.groups[3], layout.ticks.size + 1, layout.ticks.size + 1,
            axis, layout.left, layout.gridTop, layout.right - layout.left, layout.bottom - layout.gridTop, axisProps, "",
            None<MermaidSourceSpan>)
    }
    for (i in 0..layout.verts.size) {
        let v = layout.verts[i];
        path(GanttInkKind.Vert, i, ["gantt-vert", "vert"], layout.groups[4], i + 1, layout.verts.size,
            "M" + num(v.x) + "," + num(layout.gridTop) + "V" + num(layout.bottom), v.x, layout.gridTop, 0.0,
            layout.bottom - layout.gridTop, empty, "", None<MermaidSourceSpan>)
    }
    if (let Some(x) <- layout.nowX) {
        let props = HashMap<String, String>();
        props["fill"] = "none"
        props["stroke"] = paints.accent
        props["stroke-width"] = "2"
        path(GanttInkKind.Today, 0, ["gantt-today-line", "today"], layout.groups[5], 1,
            if (diagram.todayMarker.isEmpty()) {
                2
            } else {
                1
            }, "M" + num(x) + "," + num(layout.gridTop) + "V" + num(layout.bottom), x, layout.gridTop, 0.0,
            layout.bottom - layout.gridTop, props, mermaidDecodeEntities(diagram.todayMarker).replace(",", ";"),
            diagram.todayMarkerSourceSpan)
        if (diagram.todayMarker.isEmpty()) {
            let ink = HashMap<String, String>();
            ink["fill"] = paints.accent
            ink["stroke"] = "none"
            path(GanttInkKind.TodayArrow, 0, [], layout.groups[5], 2, 2,
                "M" + num(x - 4.0) + "," + num(layout.gridTop - 5.0) + "H" + num(x + 4.0) + "L" + num(x) + "," + num(
                    layout.gridTop + 1.0) + "Z", x - 4.0, layout.gridTop - 5.0, 8.0, 6.0, ink, "",
                None<MermaidSourceSpan>)
        }
    }
    let text = {
        label: GanttLayoutText, cx: Float64, cy: Float64 => if (!label.prepared.geometry.parsed.plainText().isEmpty()) {
            let cellX = cx - label.width / 2.0;
            let cellY = cy - label.height / 2.0;
            let x = cellX - label.prepared.geometry.contentOffsetX;
            let y = cellY - label.prepared.geometry.inkPadding;
            let raw = label.prepared.logicalInkBounds
            let local = GanttInkBox(raw[0] + label.prepared.geometry.contentOffsetX,
                raw[1] + label.prepared.geometry.inkPadding, raw[2] - raw[0], raw[3] - raw[1])
            let moved = label.prepared.geometry.styledPlan.getOrThrow().transform.map({v => local.moved(v)}) ?? local
            register(label.element, GanttInkBox(cellX, cellY, label.width, label.height),
                GanttInkBox(x + moved.x, y + moved.y, moved.width, moved.height))
        }
    }
    text(layout.title, layout.logicalViewX + layout.logicalWidth / 2.0, 8.0 + layout.title.height / 2.0)
    for (bar in layout.tasks) {
        register(bar.shape.getOrThrow().element, ganttBox(bar.shape.getOrThrow().ink),
            ganttBox(bar.shape.getOrThrow().fillInk));
        text(bar.label, bar.labelX, bar.labelY)
    }
    for (section in layout.sections) {
        text(section.label, 16.0 + section.label.width / 2.0, section.y + section.height / 2.0)
    }
    for (tick in layout.ticks) {
        // Invisible labels still emit a real empty tick group in the writer.
        let tickGroup = tick.label.element.parent.getOrThrow()
        let tickKey = ganttFacetKey(tickGroup)
        facets[tickKey] = tickGroup
        depths[tickKey] = 2
        if (tick.visible) {
            text(tick.label, tick.labelX ?? tick.x, layout.bottom + layout.tickHeight / 2.0 + 2.0);
            if (let Some(t) <- tick.topLabel) {
                text(t, tick.labelX ?? tick.x, layout.gridTop - layout.tickHeight / 2.0 - 2.0)
            }
        }
    }
    for (v in layout.verts) {
        text(v.label, v.labelX, v.labelY)
    }
    // Empty real groups remain real selector slots even if they contain no ink.
    for (group in layout.groups) {
        let key = ganttFacetKey(group);
        facets[key] = group
        depths[key] = 1
    }
    let containers = HashMap<String, GanttContainerPaint>();
    var depth: Int64 = 5
    while (depth > 0) {
        for ((key, facet) in facets) {
            if (depths[key] != depth) {
                continue
            }
            let props = HashMap<String, String>();
            for ((name, value) in facet.attributes) {
                if (["font-size", "fill", "stroke", "stroke-width", "stroke-dasharray", "stroke-linejoin"].contains(
                    name)) {
                    props[name] = value
                }
            }
            let style = resolver.resolve(facet, inherited: GanttLayout().ancestorStyle(facet.parent, parent, resolver),
                presentation: props)
            let box = boxes.get(key) ?? GanttInkBox(0.0, 0.0, 0.0, 0.0);
            let fill = fills.get(key) ?? box;
            let matrix = ganttContainerMatrix(style, box, fill, layout.logicalWidth, layout.logicalHeight)
            containers[key] = GanttContainerPaint(facet, style, matrix, depth)
            if (boxes.contains(key) && (style.properties.get("display") ?? "inline") != "none") {
                if (let Some(v) <- facet.parent) {
                    ganttInclude(boxes, ganttFacetKey(v), box.moved(matrix));
                    ganttInclude(fills, ganttFacetKey(v), fill.moved(matrix))
                }
            }
        };
        depth--
    }
    let base = GanttInkBox(layout.logicalViewX, layout.logicalViewY, layout.logicalWidth, layout.logicalHeight);
    let all = boxes.get(ganttFacetKey(root)).map({v => base.union(v)}) ?? base
    let viewX = if (all.x < base.x) {
        floor(all.x - 8.0)
    } else {
        base.x
    };
    let viewY = if (all.y < base.y) {
        floor(all.y - 8.0)
    } else {
        base.y
    }
    let width = ceil(
        max(base.x + base.width, all.x + all.width + (if (all.x + all.width > base.x + base.width) {
            8.0
        } else {
            0.0
        })) - viewX)
    let height = ceil(
        max(base.y + base.height, all.y + all.height + (if (all.y + all.height > base.y + base.height) {
            8.0
        } else {
            0.0
        })) - viewY)
    for ((key, node) in containers) {
        let referenceBox = boxes.get(key) ?? GanttInkBox(0.0, 0.0, 0.0, 0.0)
        if (ganttContainerMatrix(node.style, referenceBox, fills.get(key) ?? referenceBox, width, height).css() !=
            node.matrix.css()) {
            throw IllegalArgumentException(
                "gantt.style.geometry: ancestor percentage/reference geometry changes with auto viewport")
        }
    }
    layout.physical = GanttPhysicalPlan(leaves.toArray(), containers, width, height, viewX, viewY)
    return layout
}
