// Gantt layout adapted from reference render.ts; canonical dates are not changed.
// Copyright (c) 2026 kepano. MIT.
package mermaid4cj.layout

import mermaid4cj.core.*
import mermaid4cj.core.{MermaidTextRole, mermaidTextPresentation, mermaidJsNumberString, mermaidDecodeEntities,
    mermaidSafeHref, ThemePaints, MermaidStaticColorFacts, MermaidAffineTransform, mermaidCssTransform,
    mermaidCssTransformOrigin}
import mermaid4cj.parser.GanttCalendar
import std.collection.{ArrayList, HashMap}
import std.math.{ceil, floor, sqrt}
import std.sort.*

// Each subtree stores its earliest free time. Descending left first preserves
// the compact layout's lowest-available-row rule even when several rows are free.
private class GanttCompactRows {
    private var capacity: Int64 = 1
    private var earliest = Array<Float64>(2, repeat: -Float64.Inf)

    func assign(start: Float64, end: Float64): Int64 {
        if (earliest[1] > start) {
            let larger = Array<Float64>(4 * capacity, repeat: -Float64.Inf)
            // The old tree becomes the left subtree of the new root.
            var level: Int64 = 1
            while (level <= capacity) {
                for (offset in 0..level) {
                    larger[2 * level + offset] = earliest[level + offset]
                }
                level *= 2
            }
            capacity *= 2
            earliest = larger
        }
        var slot: Int64 = 1
        while (slot < capacity) {
            slot *= 2
            if (earliest[slot] > start) {
                slot++
            }
        }
        let row = slot - capacity
        earliest[slot] = end
        while (slot > 1) {
            slot /= 2
            earliest[slot] = min(earliest[2 * slot], earliest[2 * slot + 1])
        }
        return row
    }
}

// reference render.ts oneLine visual producer: BR is a space in task/vert labels.
// Only the request-local display input changes; author model and source spans remain canonical.
private func ganttTaskVisualText(raw: String): String {
    let out = StringBuilder()
    var copied: Int64 = 0
    var i: Int64 = 0
    while (i + 3 < raw.size) {
        if (raw[i] == 60 && (raw[i + 1] == 98 || raw[i + 1] == 66) && (raw[i + 2] == 114 || raw[i + 2] == 82)) {
            var end = i + 3
            while (end < raw.size) {
                var spaceBytes: Int64 = 0
                if (raw[end] == 32 || (raw[end] >= 9 && raw[end] <= 13)) {
                    spaceBytes = 1
                } else {
                    // The exact remaining ECMAScript whitespace scalars (not std Unicode \s).
                    for (space in ["\u{A0}", "\u{1680}", "\u{2000}", "\u{2001}", "\u{2002}", "\u{2003}", "\u{2004}",
                        "\u{2005}", "\u{2006}", "\u{2007}", "\u{2008}", "\u{2009}", "\u{200A}", "\u{2028}", "\u{2029}",
                        "\u{202F}", "\u{205F}", "\u{3000}", "\u{FEFF}"]) {
                        if (raw[end..raw.size].startsWith(space)) {
                            spaceBytes = space.size
                            break
                        }
                    }
                }
                if (spaceBytes == 0) {
                    break
                }
                end += spaceBytes
            }
            if (end < raw.size && raw[end] == 47) {
                end++
            }
            if (end < raw.size && raw[end] == 62) {
                out.append(raw[copied..i])
                out.append(" ")
                i = end + 1
                copied = i
                continue
            }
        }
        i++
    }
    out.append(raw[copied..raw.size])
    return out.toString()
}

// Same-request paint work; never retain these prepared objects in a model/cache.
protected class GanttLayoutText {
    protected GanttLayoutText(protected let prepared: MermaidPreparedLabel, protected let element: MermaidStyleElement,
        protected let inherited: MermaidComputedStyle, protected let profile: MermaidLabelProfile,
        protected let widthLimit: ?Float64, protected let declarations: HashMap<String, Array<MermaidConfigDeclaration>>,
        protected let firstLineOnly!: Bool = false) {}
    protected prop width: Float64 {
        get() {
            return prepared.logicalCellWidth
        }
    }
    protected prop height: Float64 {
        get() {
            return prepared.logicalCellHeight
        }
    }
}

protected class GanttLayoutTask {
    protected GanttLayoutTask(protected let taskIndex: Int64, protected let row: Int64, protected let x0: Float64,
        protected let x1: Float64, protected let y: Float64, protected let labelX: Float64,
        protected let labelY: Float64, protected let label: GanttLayoutText, protected let inside: Bool,
        protected let labelLane: Int64, protected let reversed: Bool, protected let shape!: ?GanttLayoutShape = None) {}
}
// The same request-local primitive supplies SVG attributes, selected style and
// transformed ink. No semantic task coordinate is changed by author CSS.
protected class GanttLayoutShape {
    protected GanttLayoutShape(protected let element: MermaidStyleElement, protected let style: MermaidComputedStyle,
        protected let attributes: HashMap<String, String>, protected let transform: MermaidAffineTransform,
        protected let ink: (Float64, Float64, Float64, Float64), protected let geometry: String,
        protected let fillInk: (Float64, Float64, Float64, Float64), protected let baseX: Float64,
        protected let baseY: Float64, protected let baseWidth: Float64, protected let baseHeight: Float64,
        protected let diamond: Bool, protected let presentation: HashMap<String, String>,
        protected let viewportWidth: Float64, protected let viewportHeight: Float64,
        protected let inlineStyle!: String = "", protected let sourceSpan!: ?MermaidSourceSpan = None) {}
}

private func ganttShapeFailure(style: MermaidComputedStyle, property: String, code: String, message: String): IllegalArgumentException {
    let position = style.propertySourceSpan(property).map({span => " [bytes ${span.startByte}..${span.endByte}]"}) ??
        " (unpositioned)"
    return IllegalArgumentException(code + position + ": " + message)
}

protected func ganttLayoutTaskShape(task: GanttTask, facet: MermaidStyleElement, x0: Float64, x1: Float64, y: Float64,
    height: Float64, rootStyle: MermaidComputedStyle, resolver: MermaidStyleResolver, paints: ThemePaints,
    viewportWidth: Float64, viewportHeight: Float64): GanttLayoutShape {
    let props = HashMap<String, String>();
    let attrs = HashMap<String, String>()
    let done = task.done && !task.active;
    let color = if (task.crit) {
        paints.critical
    } else {
        paints.accent
    }
    props["fill"] = if (x0 == x1 && !task.milestone) {
        "none"
    } else if (done) {
        paints.surfaceAlt
    } else {
        color
    }
    props["stroke"] = if (done && !task.crit) {
        paints.border
    } else {
        color
    };
    props["stroke-width"] = "1"
    props["fill-opacity"] = if (task.active) {
        "0.25"
    } else {
        "1"
    }
    let tag = if (task.milestone || x0 == x1) {
        "path"
    } else {
        "rect"
    }
    let sx = min(x0, x1);
    let sy = y - height / 2.0;
    let sw = max(x0, x1) - sx
    if (task.milestone) {
        let cx = (x0 + x1) / 2.0;
        let radius = height / 2.0
        attrs["d"] = "M" + mermaidJsNumberString(cx) + "," + mermaidJsNumberString(sy) + "L" + mermaidJsNumberString(
            cx + radius) + "," + mermaidJsNumberString(y) + "L" + mermaidJsNumberString(cx) + "," +
            mermaidJsNumberString(y + radius) + "L" + mermaidJsNumberString(cx - radius) + "," + mermaidJsNumberString(
            y) + "Z"
    } else if (x0 == x1) {
        attrs["d"] = "M" + mermaidJsNumberString(x0) + "," + mermaidJsNumberString(sy) + "V" + mermaidJsNumberString(
            y + height / 2.0)
    } else {
        for ((name, value) in [("x", sx), ("y", sy), ("width", sw), ("height", height), ("rx", 4.0)]) {
            attrs[name] = mermaidJsNumberString(value)
            props[name] = attrs[name]
        }
    }
    for ((name, value) in props) {
        attrs[name] = value
    }
    attrs["style"] = ""
    attrs["transform"] = ""
    let selected = MermaidStyleElement(tag, id: facet.id, classes: if (x0 == x1 && !task.milestone) {
        ["gantt-bar", "gantt-zero"]
    } else {
        ["gantt-bar"]
    }, parent: facet.parent, previousSibling: facet.previousSibling, index: facet.index, count: facet.count)
    return ganttResolveShape(selected, attrs, props, sx, sy, sw, height, task.milestone, rootStyle, resolver,
        viewportWidth, viewportHeight)
}

protected func ganttResolveShape(facet: MermaidStyleElement, attrs: HashMap<String, String>,
    props: HashMap<String, String>, sx: Float64, sy: Float64, sw: Float64, height: Float64, diamond: Bool,
    rootStyle: MermaidComputedStyle, resolver: MermaidStyleResolver, viewportWidth: Float64, viewportHeight: Float64,
    inlineStyle!: String = "", sourceSpan!: ?MermaidSourceSpan = None): GanttLayoutShape {
    let tag = facet.tag
    let element = MermaidStyleElement(tag, id: facet.id, classes: facet.classes, attributes: attrs, parent: facet.parent,
        previousSibling: facet.previousSibling, index: facet.index, count: facet.count,
        pendingAttributeValues: ["style", "transform"])
    let inherited = GanttLayout().ancestorStyle(element.parent, rootStyle, resolver)
    props["stroke-linejoin"] = inherited.properties.get("stroke-linejoin") ?? "round"
    let style = resolver.resolve(element, inherited: inherited, inlineStyle: inlineStyle, presentation: props,
        span: sourceSpan)
    let values = style.properties
    let length = {
        name: String, fallback: Float64, base: Float64 =>
            let value = style
                .length(name, parentFontSize: inherited.font.size, rootFontSize: rootStyle.font.size, percentBase: base)
                .getOrDefault({=> fallback})
            if (value.isNaN() || value.isInf()) {
                throw ganttShapeFailure(style, name, "gantt.style.geometry", "nonfinite selected " + name)
            };
            value
    }
    let px = if (tag == "rect") {
        length("x", sx, viewportWidth)
    } else {
        sx
    }
    let py = if (tag == "rect") {
        length("y", sy, viewportHeight)
    } else {
        sy
    }
    let width = if (tag == "rect") {
        length("width", sw, viewportWidth)
    } else {
        sw
    }
    let boxHeight = if (tag == "rect") {
        length("height", height, viewportHeight)
    } else {
        height
    }
    if (width < 0.0 || boxHeight < 0.0) {
        throw ganttShapeFailure(style, if (width < 0.0) {
            "width"
        } else {
            "height"
        }, "gantt.style.geometry", "selected negative shape size")
    }
    if (tag == "rect") {
        for ((name, value) in [("x", px), ("y", py), ("width", width), ("height", boxHeight),
            ("rx", max(0.0, length("rx", 0.0, width)))]) {
            attrs[name] = mermaidJsNumberString(value)
        }
    }
    if (values.contains("d") && values["d"] != (attrs.get("d") ?? "")) {
        throw ganttShapeFailure(style, "d", "gantt.style.path",
            "author path replacement requires a resolved path geometry primitive")
    }
    let stroke = if ((values.get("stroke") ?? "none").toAsciiLower() == "none") {
        0.0
    } else {
        length("stroke-width", 1.0, sqrt(viewportWidth * viewportWidth + viewportHeight * viewportHeight) / sqrt(2.0))
    }
    if (stroke < 0.0) {
        throw ganttShapeFailure(style, "stroke-width", "gantt.style.geometry", "negative selected stroke width")
    }
    // A rotated diamond's miter tip extends stroke/sqrt(2);round/bevel use half.
    let extra = stroke * (if (diamond && (values.get("stroke-linejoin") ?? "round") == "miter") {
        0.7071067811865476
    } else {
        0.5
    })
    let raw = values.get("transform") ?? "none";
    let boxName = values.get("transform-box") ?? "view-box";
    let fillBox = boxName == "fill-box" || boxName == "stroke-box";
    let boxPad = if (boxName == "stroke-box") {
        extra
    } else {
        0.0
    }
    let referenceWidth = if (fillBox) {
        width + 2.0 * boxPad
    } else {
        viewportWidth
    };
    let referenceHeight = if (fillBox) {
        boxHeight + 2.0 * boxPad
    } else {
        viewportHeight
    }
    let matrix = mermaidCssTransform(raw, fontSize: style.font.size, width: referenceWidth, height: referenceHeight)
    let origin = mermaidCssTransformOrigin(values.get("transform-origin") ?? "0px 0px", fontSize: style.font.size,
        width: referenceWidth, height: referenceHeight)
    if (matrix.isNone() || origin.isNone()) {
        throw ganttShapeFailure(style, if (matrix.isNone()) {
            "transform"
        } else {
            "transform-origin"
        }, "gantt.style.transform", "selected transform requires resolved finite 2D/reference-box facts")
    }
    let point = origin.getOrThrow();
    let ox = point[0] + (if (fillBox) {
        px - boxPad
    } else {
        0.0
    });
    let oy = point[1] + (if (fillBox) {
        py - boxPad
    } else {
        0.0
    })
    let transform = MermaidAffineTransform(e: ox, f: oy)
        .then(matrix.getOrThrow())
        .then(MermaidAffineTransform(e: -ox, f: -oy))
    let ink = transform.bounds(px - extra, py - extra, width + 2.0 * extra, boxHeight + 2.0 * extra)
    for (value in [ink[0], ink[1], ink[2], ink[3]]) {
        if (value.isNaN() || value.isInf()) {
            throw IllegalArgumentException(
                "gantt.style.geometry (unpositioned): combined selected shape/transform has nonfinite ink bounds")
        }
    }
    let geometry = style.geometryIdentity + "|" + mermaidJsNumberString(px) + "," + mermaidJsNumberString(py) + "," +
        mermaidJsNumberString(width) + "," + mermaidJsNumberString(boxHeight) + "," + mermaidJsNumberString(extra) + "|" +
        transform.css()
    return GanttLayoutShape(element, style, attrs, transform, ink, geometry, transform.bounds(px, py, width, boxHeight),
        sx, sy, sw, height, diamond, props.clone(), viewportWidth, viewportHeight,
        inlineStyle: inlineStyle, sourceSpan: sourceSpan)
}

protected class GanttLayoutVert {
    protected GanttLayoutVert(protected let taskIndex: Int64, protected let x: Float64, protected let labelX: Float64,
        protected let labelY: Float64, protected let label: GanttLayoutText) {}
}

protected class GanttLayoutTick {
    protected GanttLayoutTick(protected let value: Float64, protected let x: Float64,
        protected let label: GanttLayoutText, protected let visible: Bool, protected let labelX!: ?Float64 = None,
        protected let topLabel!: ?GanttLayoutText = None) {}
}

protected class GanttLayoutSection {
    protected GanttLayoutSection(protected let name: String, protected let index: Int64, protected let y: Float64,
        protected let height: Float64, protected let label: GanttLayoutText) {}
}

protected class GanttLayoutResult {
    protected var physical: ?GanttPhysicalPlan = None
    protected GanttLayoutResult(protected let rootElement: MermaidStyleElement,
        protected let rootStyle: MermaidComputedStyle, protected let logicalWidth: Float64,
        protected let logicalHeight: Float64, protected let left: Float64, protected let right: Float64,
        protected let top: Float64, protected let bottom: Float64, protected let gridTop: Float64,
        protected let tickHeight: Float64, protected let barHeight: Float64, protected let start: Float64,
        protected let stop: Float64, protected let calendarAxis: Bool, protected let topAxis: Bool,
        protected let title: GanttLayoutText, protected let tasks: Array<GanttLayoutTask>,
        protected let ticks: Array<GanttLayoutTick>, protected let sections: Array<GanttLayoutSection>,
        protected let nowX: ?Float64, protected let diagnostics: Array<String>,
        protected let verts!: Array<GanttLayoutVert> = [], protected let excluded!: Array<(Float64, Float64)> = [],
        protected let logicalViewX!: Float64 = 0.0, protected let logicalViewY!: Float64 = 0.0,
        protected let groups!: Array<MermaidStyleElement> = []) {}
    protected prop width: Float64 {
        get() {
            return physical.map({v => v.width}) ?? logicalWidth
        }
    }
    protected prop height: Float64 {
        get() {
            return physical.map({v => v.height}) ?? logicalHeight
        }
    }
    protected prop viewX: Float64 {
        get() {
            return physical.map({v => v.viewX}) ?? logicalViewX
        }
    }
    protected prop viewY: Float64 {
        get() {
            return physical.map({v => v.viewY}) ?? logicalViewY
        }
    }

    protected func x(value: Float64): Float64 {
        return if (stop == start) {
            (left + right) / 2.0
        } else {
            left + (value - start) / (stop - start) * (right - left)
        }
    }
}

private func ganttLayoutSetting(options: MermaidRenderOptions, path: String, value: ?Int64, fallback: Float64): Float64 {
    if (!options.isConfigExplicit("gantt." + path)) {
        return fallback
    }
    if (let Some(v) <- value) {
        if (v < 0) {
            throw IllegalArgumentException("gantt.config.range: negative " + path + " cannot form this layout")
        }
        return Float64(v)
    }
    return fallback
}

private func ganttLayoutWarnings(out: ArrayList<String>, messages: Array<String>): Unit {
    for (message in messages) {
        let value = if (message.startsWith("warning ") || message.startsWith("error ")) {
            message
        } else {
            "warning label.measure: " + message
        }
        if (!out.contains(value)) {
            out.add(value)
        }
    }
}

// Both measurement and paint use this one transient class projection.
protected func ganttTaskClassNames(task: GanttTask): Array<String> {
    let out = ArrayList<String>();
    out.add("gantt-task")
    if (task.active) {
        out.add("gantt-task-active");
        out.add("gantt-active");
        out.add("active")
    } else if (task.done) {
        out.add("gantt-task-done");
        out.add("gantt-done");
        out.add("done")
    }
    if (task.crit) {
        out.add("gantt-task-crit");
        out.add("gantt-crit");
        out.add("crit")
    };
    if (task.milestone) {
        out.add("gantt-task-milestone");
        out.add("gantt-milestone");
        out.add("milestone")
    }
    for (value in task.classes) {
        for (name in value.split(" ")) {
            if (!name.isEmpty()) {
                out.add(name)
            }
        }
    }
    return out.toArray()
}

protected class GanttLayout {
    protected GanttLayout() {}
    protected func targetWidth(options: MermaidRenderOptions): Float64 {
        var target = 800.0
        if (let Some(width) <- options.config.gantt.useWidth) {
            if (options.isConfigExplicit("gantt.useWidth")) {
                if (width.isNaN() || width.isInf() || width <= 0.0) {
                    throw IllegalArgumentException("gantt.layout.use-width: finite positive width required")
                };
                target = width
            }
        }
        if (let Some(width) <- options.availableWidth) {
            if (width.isNaN() || width.isInf() || width <= 0.0) {
                throw IllegalArgumentException("Invalid Gantt availableWidth")
            };
            target = min(target, width)
        }
        return target
    }
    protected func ancestorStyle(element: ?MermaidStyleElement, rootStyle: MermaidComputedStyle,
        resolver: MermaidStyleResolver): MermaidComputedStyle {
        if (element.isNone()) {
            return rootStyle
        };
        let value = element.getOrThrow()
        if (value.parent.isNone()) {
            return rootStyle
        }
        let inherited = ancestorStyle(value.parent, rootStyle, resolver)
        let presentation = HashMap<String, String>()
        for (name in ["stroke-linejoin", "font-size", "fill", "stroke", "stroke-width", "stroke-dasharray"]) {
            if (let Some(raw) <- value.attributes.get(name)) {
                presentation[name] = raw
            }
        }
        return resolver.resolve(value, inherited: inherited, presentation: presentation)
    }
    private func metadataSibling(value: ?MermaidStyleElement, root: MermaidStyleElement, count: Int64): ?MermaidStyleElement {
        if (value.isNone()) {
            return None<MermaidStyleElement>
        };
        let item = value.getOrThrow()
        return MermaidStyleElement(item.tag, id: item.id, classes: item.classes, attributes: item.attributes,
            parent: root, previousSibling: metadataSibling(item.previousSibling, root, count), index: item.index,
            count: count)
    }
    private func measureLabel(options: MermaidRenderOptions, parent: MermaidComputedStyle,
        resolver: MermaidStyleResolver, text: String, role: MermaidTextRole, element: MermaidStyleElement,
        width: ?Float64, literal: Bool): GanttLayoutText {
        let input = mermaidTextPresentation(options, DiagramKind.Gantt, role, options.tokens)
        let attributes = element.attributes;
        for ((key, value) in input.properties) {
            attributes[key] = value
        }
        let facet = MermaidStyleElement(element.tag, id: element.id, classes: element.classes, attributes: attributes,
            parent: element.parent, previousSibling: element.previousSibling, index: element.index, count: element.count)
        let profile = if (literal) {
            MermaidLabelProfile(MermaidLabelSyntax.Literal)
        } else {
            let rich = MermaidLabelProfile.forKind(DiagramKind.Gantt)
            if (role == MermaidTextRole.Task && options.cssVariables && options.config.themeCSS.isNone() &&
                text.contains("<")) {
                rich.withSemanticSpans()
            } else {
                rich
            }
        }
        let inherited = ancestorStyle(facet.parent, parent, resolver)
        let firstLineOnly = role == MermaidTextRole.Task
        let prepared = if (firstLineOnly) {
            MermaidLabelLayout.prepareStyledFirstLine(text, profile, facet, resolver, measurer: options.textMeasurer,
                inherited: inherited, availableWidth: width, fontRevision: options.fontRevision,
                presentationDeclarations: input.declarationFacts)
        } else {
            MermaidLabelLayout.prepareStyled(text, profile, facet, resolver, measurer: options.textMeasurer,
                inherited: inherited, availableWidth: width, fontRevision: options.fontRevision,
                presentationDeclarations: input.declarationFacts)
        }
        return GanttLayoutText(prepared, facet, inherited, profile, width, input.declarationFacts,
            firstLineOnly: firstLineOnly)
    }
    // The writer supplies its real root facet/topology before the first measure.
    protected func layout(diagram: GanttDiagram, options: MermaidRenderOptions, root: MermaidStyleElement,
        rootChildCount: Int64, metadataChildren: Int64, metadataPrevious!: ?MermaidStyleElement = None): GanttLayoutResult {
        let config = options.config.gantt;
        let target = targetWidth(options);
        let pad = 8.0
        let resolver = MermaidStyleResolver(options)
        let base = mermaidTextPresentation(options, DiagramKind.Gantt, MermaidTextRole.Task, options.tokens)
        let parent = resolver.resolveThemePresentation(root, properties: base.rootProperties,
            declarations: base.rootDeclarationFacts)
        let paints = options
            .tokens
            .resolve(options.cssVariables, variables: parent.properties,
                facts: MermaidStaticColorFacts(currentColor: parent.properties.get("color")),
                declarations: parent.specifiedCustomProperties)
        let groups = ["gantt-title", "gantt-sections", "gantt-excluded", "gantt-grid", "gantt-verts", "gantt-today",
            "gantt-tasks", "gantt-section-labels", "gantt-axis", "gantt-vert-labels"]
        let facets = ArrayList<MermaidStyleElement>()
        var previousGroup = metadataSibling(metadataPrevious, root, rootChildCount)
        for (slot in 0..groups.size) {
            let classes = if (slot == 2) {
                [groups[slot], "exclude-range"]
            } else {
                [groups[slot]]
            }
            let attributes = HashMap<String, String>();
            attributes["style"] = ""
            attributes["transform"] = ""
            if (slot == 2) {
                attributes["fill"] = paints.surfaceAlt
            }
            if (slot == 3) {
                attributes["fill"] = "none"
                attributes["stroke-dasharray"] = "1 3"
                attributes["stroke"] = paints.border
            }
            if (slot == 4) {
                attributes["fill"] = "none"
                attributes["stroke-width"] = "1.5"
                attributes["stroke-dasharray"] = "4 3"
                attributes["stroke"] = paints.line
            }
            if (slot == 6) {
                attributes["stroke-linejoin"] = "round"
                attributes["font-size"] = base.properties.get("font-size") ?? "13px"
            }
            let item = MermaidStyleElement("g", classes: classes, attributes: attributes, parent: root,
                previousSibling: previousGroup, index: metadataChildren + 1 + slot, count: rootChildCount,
                pendingAttributeValues: ["style", "transform"])
            facets.add(item);
            previousGroup = Some(item)
        }
        let group = {slot: Int64 => facets[slot]}
        let messages = ArrayList<String>()
        let titleText = if (diagram.titleSourceSpan.isSome()) {
            mermaidMetadataPlainText(diagram.title ?? "")
        } else {
            diagram.title ?? ""
        }
        let title = measureLabel(options, parent, resolver, titleText, MermaidTextRole.Title,
            MermaidStyleElement("text", classes: ["gantt-title", "titleText"], parent: group(0)), 4000.0, true)
        ganttLayoutWarnings(messages, title.prepared.geometry.diagnostics)
        let n = diagram.tasks.size;
        var hasCanonical = false
        for (task in diagram.tasks) {
            if (task.scheduledStart.isSome() || task.scheduledEnd.isSome() || task.renderEndTime.isSome()) {
                hasCanonical = true
            }
        }
        let canonical = hasCanonical
        let starts = Array<Float64>(n, {_ => 0.0});
        let ends = Array<Float64>(n, {_ => 0.0})
        var draftStart = Float64.Inf;
        var draftStop = -Float64.Inf
        for (i in 0..n) {
            let task = diagram.tasks[i]
            if (canonical) {
                // Genuine legacy constructor minutes have an exact epoch-minute projection.
                // Parsed unresolved dates clear those slots and remain unsupported.
                let project = {
                    minutes: ?Int64 =>
                        if (minutes.isNone()) {
                            throw IllegalArgumentException(
                                "gantt.date.unrepresentable: task has no finite canonical interval")
                        }
                        let projected = Float64(minutes.getOrThrow()) * 60000.0
                        if (projected < -8640000000000000.0 || projected > 8640000000000000.0) {
                            throw IllegalArgumentException(
                                "gantt.date.unrepresentable: legacy minutes cannot share this calendar domain")
                        }
                        Int64(projected)
                }
                let a = task.scheduledStart.getOrDefault({=> project(task.legacyStart)})
                let b = task.scheduledEnd.getOrDefault({=> project(task.legacyEnd)})
                if (a < -8640000000000000 || a > 8640000000000000 || b < -8640000000000000 || b > 8640000000000000) {
                    throw IllegalArgumentException("gantt.date.unrepresentable: canonical endpoint outside JS TimeClip")
                }
                if (let Some(render) <- task.renderEndTime) {
                    if (render < -8640000000000000 || render > 8640000000000000) {
                        throw IllegalArgumentException(
                            "gantt.date.unrepresentable: canonical renderEndTime outside JS TimeClip")
                    }
                }
                starts[i] = Float64(a)
                ends[i] = Float64(b)
            } else {
                if (task.legacyStart.isNone() || task.legacyEnd.isNone()) {
                    throw IllegalArgumentException(
                        "gantt.date.unrepresentable: unresolved task has no legacy coordinate")
                }
                // Preserve full Int64 constructor domain without minute*60000 overflow.
                starts[i] = Float64(task.legacyStart.getOrThrow())
                ends[i] = Float64(task.legacyEnd.getOrThrow())
            }
            draftStart = min(draftStart, min(starts[i], ends[i]))
            draftStop = max(draftStop, max(starts[i], ends[i]))
            if (ends[i] < starts[i]) {
                messages.add(
                    "warning gantt.interval.reversed: task " + task.id + " retains its reversed canonical endpoints")
            }
        }
        // Normalize legacy minutes before Float64 conversion. Int64-adjacent
        // coordinates near either extreme must not collapse to a zero interval.
        var minuteOrigin: Int64 = 0;
        var minuteStop: Int64 = 0
        if (!canonical && n > 0) {
            minuteOrigin = diagram.tasks[0].legacyStart.getOrThrow()
            minuteStop = minuteOrigin
            for (task in diagram.tasks) {
                let a = task.legacyStart.getOrThrow();
                let b = task.legacyEnd.getOrThrow()
                minuteOrigin = min(minuteOrigin, min(a, b))
                minuteStop = max(minuteStop, max(a, b))
            }
            let minuteBase = minuteOrigin
            let difference = {
                value: Int64 => if (minuteBase < 0 && value >= 0) {
                    Float64(value) + Float64(-(minuteBase + 1)) + 1.0
                } else {
                    Float64(value - minuteBase)
                }
            }
            for (i in 0..n) {
                starts[i] = difference(diagram.tasks[i].legacyStart.getOrThrow())
                ends[i] = difference(diagram.tasks[i].legacyEnd.getOrThrow())
            }
            draftStart = 0.0
            draftStop = difference(minuteStop)
        }
        let start = draftStart;
        let stop = draftStop
        let originMinutes = minuteOrigin;
        let lastMinutes = minuteStop
        let rowOf = Array<Int64>(n, {_ => -1});
        let rowSections = ArrayList<String>();
        let names = ArrayList<String>()
        let categories = HashMap<String, Int64>();
        let rows = ArrayList<Int64>();
        let verts = ArrayList<Int64>()
        let compact = diagram.displayMode == "compact" || config.displayMode == Some("compact")
        let sectionRows = ArrayList<ArrayList<Int64>>()
        for (i in 0..n) {
            let t = diagram.tasks[i];
            if (t.vert) {
                verts.add(i);
                continue
            };
            rows.add(i)
            if (!categories.contains(t.section)) {
                categories[t.section] = names.size
                names.add(t.section)
                if (compact) {
                    sectionRows.add(ArrayList<Int64>())
                }
            }
            if (compact) {
                sectionRows[categories[t.section]].add(i)
            }
        }
        if (compact) {
            for (sectionIndex in 0..names.size) {
                let section = names[sectionIndex]
                let sorted = sectionRows[sectionIndex].toArray()
                sort(sorted, lessThan: {
                    a, b => starts[a] < starts[b] || (starts[a] == starts[b] && (diagram.tasks[a].order < diagram
                        .tasks[b]
                        .order || (diagram.tasks[a].order == diagram.tasks[b].order && a < b)))
                })
                let allocation = GanttCompactRows()
                let offset = rowSections.size
                for (i in sorted) {
                    let row = allocation.assign(starts[i], ends[i])
                    if (offset + row == rowSections.size) {
                        rowSections.add(section)
                    }
                    rowOf[i] = offset + row
                }
            }
        } else {
            for (i in rows) {
                rowOf[i] = rowSections.size
                rowSections.add(diagram.tasks[i].section)
            }
        }
        let titleGap = ganttLayoutSetting(options, "titleTopMargin", config.titleTopMargin, 16.0)
        let titleHeight = if (title.height > 0.0) {
            title.height + titleGap
        } else {
            0.0
        }
        if (n == 0) {
            let width = ceil(max(1.0, title.width) + 2.0 * pad)
            return GanttLayoutResult(root, parent, width, ceil(max(1.0, title.height) + 2.0 * pad), pad, pad, pad, pad,
                pad, 0.0, 0.0, 0.0, 0.0, false, false, title, [], [], [], None<Float64>, messages.toArray(),
                groups: facets.toArray())
        }
        // Only SourceContext samples missing request facts, once. This local
        // fallback is not a configuration/metadata authority and is not rebound
        // into options. A legacy minute axis consumes neither zone nor clock.
        let fallbackContext: ?MermaidSourceContext = if (canonical && options.sourceContext.isNone() && (options
            .timeZone
            .isNone() || options.nowMillis.isNone())) {
            Some(mermaidBodyContext(diagram.source))
        } else {
            None<MermaidSourceContext>
        }
        let requestContext = if (options.sourceContext.isSome()) {
            options.sourceContext
        } else {
            fallbackContext
        }
        let clock = if (options.nowMillis.isSome()) {
            options.nowMillis
        } else {
            requestContext.map({c => c.nowMillis})
        }
        let zone: ?String = if (canonical) {
            Some(options.timeZone.getOrDefault({=> requestContext.getOrThrow().timeZone}))
        } else {
            None<String>
        }
        let axis = zone.map({value => GanttTimeAxis(value)})
        let axisFormat = if (!diagram.axisFormat.isEmpty()) {
            mermaidDecodeEntities(diagram.axisFormat)
        } else if (diagram.dateFormat == "D") {
            "%d"
        } else {
            config.axisFormat ?? "%Y-%m-%d"
        }
        let tickText = {
            v: Float64 => if (canonical) {
                axis.getOrThrow().format(Int64(v), axisFormat)
            } else if (v == start) {
                originMinutes.toString() + " min"
            } else if (v == stop) {
                lastMinutes.toString() + " min"
            } else if (originMinutes < -9007199254740991 || originMinutes > 9007199254740991) {
                originMinutes.toString() + " + " + (if (v > 9007199254740991.0) {
                    "≈"
                } else {
                    ""
                }) + mermaidJsNumberString(v) + " min"
            } else {
                let absolute = Float64(originMinutes) + v;
                (if (absolute < -9007199254740991.0 || absolute > 9007199254740991.0) {
                    "≈"
                } else {
                    ""
                }) + mermaidJsNumberString(absolute) + " min"
            }
        }
        let axisLimit: ?Float64 = None<Float64>
        let sampleStart = measureLabel(options, parent, resolver, tickText(start), MermaidTextRole.Axis,
            MermaidStyleElement("text", classes: ["gantt-axis"], parent: group(8)), axisLimit, true)
        let sampleStop = measureLabel(options, parent, resolver, tickText(stop), MermaidTextRole.Axis,
            MermaidStyleElement("text", classes: ["gantt-axis"], parent: group(8)), axisLimit, true)
        let sampleWidth = max(sampleStart.width, sampleStop.width)
        let bandSpecs = ArrayList<(String, Int64, Int64)>();
        var bandRow: Int64 = 0
        while (bandRow < rowSections.size) {
            let section = rowSections[bandRow];
            var end = bandRow + 1
            while (end < rowSections.size && rowSections[end] == section) {
                end++
            };
            bandSpecs.add((section, bandRow, end));
            bandRow = end
        }
        let bandLabels = ArrayList<GanttLayoutText>();
        var sectionWidth = 0.0;
        var previousSection: ?MermaidStyleElement = None<MermaidStyleElement>
        for (position in 0..bandSpecs.size) {
            let section = bandSpecs[position][0]
            let facet = MermaidStyleElement("text", classes: ["gantt-section", "sectionTitle"], parent: group(7),
                previousSibling: previousSection, index: position + 1, count: bandSpecs.size)
            let label = measureLabel(options, parent, resolver, section, MermaidTextRole.Section, facet, 180.0,
                !canonical)
            previousSection = Some(facet)
            bandLabels.add(label);
            sectionWidth = max(sectionWidth, label.width)
            ganttLayoutWarnings(messages, label.prepared.geometry.diagnostics)
        }
        let left = pad + ganttLayoutSetting(options, "leftPadding", config.leftPadding,
            max(if (sectionWidth > 0.0) {
                sectionWidth + 24.0
            } else {
                0.0
            }, sampleWidth / 2.0))
        let rightPad = ganttLayoutSetting(options, "rightPadding", config.rightPadding, max(16.0, sampleWidth / 2.0))
        let plotWidth = max(240.0, target - left - rightPad - pad)
        let right = left + plotWidth
        let x = {
            v: Float64 => if (stop == start) {
                left + plotWidth / 2.0
            } else {
                left + (v - start) / (stop - start) * plotWidth
            }
        }
        let topAxis = diagram.topAxis || config.topAxis.getOrDefault({=> false})
        let count = Int64(min(10.0, max(2.0, floor(plotWidth / (sampleWidth + 24.0)))));
        let ticks = ArrayList<GanttLayoutTick>();
        let tickValues = ArrayList<Float64>()
        if (canonical) {
            let calendar = axis.getOrThrow();
            let interval = if (!diagram.tickInterval.isEmpty()) {
                diagram.tickInterval
            } else {
                config.tickInterval ?? ""
            }
            let weekday = if (diagram.weekdayDeclared.getOrDefault({=> true})) {
                diagram.weekday
            } else {
                config.weekday ?? diagram.weekday
            }
            let ticks = if (interval.isEmpty()) {
                None<Array<Int64>>
            } else {
                let limit = ceil(plotWidth / 3.0)
                if (limit >= 9223372036854775807.0) {
                    throw IllegalArgumentException(
                        "gantt.axis.tick-budget: viewport-derived interval budget is unrepresentable")
                }
                calendar.intervalTicks(interval, weekday, Int64(start), Int64(stop), Int64(max(1.0, limit)))
            }
            let values = ticks.getOrDefault({=> calendar.autoTicks(Int64(start), Int64(stop), count)})
            for (value in values) {
                tickValues.add(Float64(value))
            }
        } else {
            if (start == stop) {
                tickValues.add(start)
            } else {
                for (i in 0..(count + 1)) {
                    tickValues.add(start + (stop - start) * Float64(i) / Float64(count))
                }
            }
        }
        var lastRight = -Float64.Inf
        var lastLabel = "";
        var tickExtent = right + rightPad
        var previousTick: ?MermaidStyleElement = None<MermaidStyleElement>
        for (position in 0..tickValues.size) {
            let value = tickValues[position];
            let text = tickText(value)
            let tickAttributes = HashMap<String, String>();
            tickAttributes["style"] = ""
            tickAttributes["transform"] = ""
            let tickGroup = MermaidStyleElement("g", classes: ["gantt-tick"], attributes: tickAttributes,
                parent: group(8), previousSibling: previousTick, index: position + 1, count: tickValues.size,
                pendingAttributeValues: ["style", "transform"])
            previousTick = Some(tickGroup)
            let lower = MermaidStyleElement("text", classes: ["gantt-axis", "gantt-axis-bottom"], parent: tickGroup,
                index: 1, count: if (topAxis) {
                    2
                } else {
                    1
                })
            let measured = measureLabel(options, parent, resolver, text, MermaidTextRole.Axis, lower, axisLimit, true)
            let upper: ?GanttLayoutText = if (topAxis) {
                Some(
                    measureLabel(options, parent, resolver, text, MermaidTextRole.Axis,
                        MermaidStyleElement("text", classes: ["gantt-axis", "gantt-axis-top"], parent: tickGroup,
                            previousSibling: lower, index: 2, count: 2), axisLimit, true))
            } else {
                None<GanttLayoutText>
            }
            let width = max(measured.width, upper.map({v => v.width}).getOrDefault({=> 0.0}))
            let tx = x(value)
            let center = tx
            let visible = center - width / 2.0 >= lastRight + 8.0 && text != lastLabel
            if (visible) {
                lastRight = center + width / 2.0
                lastLabel = text
                tickExtent = max(tickExtent, lastRight)
            }
            ticks.add(GanttLayoutTick(value, tx, measured, visible, labelX: center, topLabel: upper))
            ganttLayoutWarnings(messages, measured.prepared.geometry.diagnostics)
            if (let Some(label) <- upper) {
                ganttLayoutWarnings(messages, label.prepared.geometry.diagnostics)
            }
        }
        let taskProbe = measureLabel(options, parent, resolver, "M", MermaidTextRole.Task,
            MermaidStyleElement("text", parent: group(6)), None<Float64>, false)
        let labelSize = if (taskProbe.prepared.geometry.parsed.runs.isEmpty()) {
            13.0
        } else {
            taskProbe.prepared.geometry.parsed.runs[0].font.size
        }
        let barHeight = ganttLayoutSetting(options, "barHeight", config.barHeight, floor(labelSize * 1.85 + 0.5))
        let gap = ganttLayoutSetting(options, "barGap", config.barGap, floor(barHeight / 4.0 + 0.5));
        let baseRow = barHeight + gap
        let tickSize = if (sampleStart.prepared.geometry.parsed.runs.isEmpty()) {
            12.0
        } else {
            sampleStart.prepared.geometry.parsed.runs[0].font.size
        }
        let tickHeight = floor(tickSize * 1.75 + 0.5)
        let head = pad + titleHeight + (if (topAxis) {
            tickHeight
        } else {
            0.0
        })
        let top = ganttLayoutSetting(options, "topPadding", config.topPadding, head);
        let plotTop = max(head, top)
        let gridStart = ganttLayoutSetting(options, "gridLineStartPadding", config.gridLineStartPadding, top)
        let lead = if (options.isConfigExplicit("gantt.topPadding") && options.isConfigExplicit(
            "gantt.gridLineStartPadding")) {
            max(0.0, min(top - gridStart, plotTop - head))
        } else {
            0.0
        }
        let rowHeights = Array<Float64>(max(1, rowSections.size), {_ => baseRow})
        let labels = Array<GanttLayoutText>(n, {_ => taskProbe});
        let x0 = Array<Float64>(n, {_ => 0.0});
        let x1 = Array<Float64>(n, {_ => 0.0});
        let labelX = Array<Float64>(n, {_ => 0.0});
        let inside = Array<Bool>(n, {_ => false})
        var extent = tickExtent
        var previousTask: ?MermaidStyleElement = None<MermaidStyleElement>
        for (position in 0..rows.size) {
            let i = rows[position];
            let task = diagram.tasks[i]
            let taskAttributes = HashMap<String, String>();
            taskAttributes["style"] = ""
            taskAttributes["transform"] = ""
            taskAttributes["data-id"] = task.id
            taskAttributes["data-start-ms"] = task.scheduledStart.map({v => v.toString()}) ?? "unknown"
            taskAttributes["data-end-ms"] = task.scheduledEnd.map({v => v.toString()}) ?? "unknown"
            let taskGroup = MermaidStyleElement("g", id: options.idPrefix + "-gantt-task-${i}",
                classes: ganttTaskClassNames(task), attributes: taskAttributes, parent: group(6),
                previousSibling: previousTask, index: position + 1, count: rows.size,
                pendingAttributeValues: ["style", "transform"])
            previousTask = Some(taskGroup)
            let safeLink = task.href.flatMap({v => mermaidSafeHref(v)})
            let linkAttributes = HashMap<String, String>()
            if (let Some(link) <- safeLink) {
                linkAttributes["href"] = link
                linkAttributes["rel"] = "noopener noreferrer"
                linkAttributes["style"] = ""
                linkAttributes["transform"] = ""
            }
            let container = if (safeLink.isSome()) {
                MermaidStyleElement("a", attributes: linkAttributes, parent: taskGroup,
                    pendingAttributeValues: ["style", "transform"])
            } else {
                taskGroup
            }
            let sourceId = if (options.config.themeCSS.isSome()) { task.id } else { "" }
            let shape = MermaidStyleElement(if (task.milestone) {
                "path"
            } else {
                "rect"
            }, id: sourceId, classes: ["gantt-bar"], parent: container, index: 1, count: 2)
            let text = MermaidStyleElement("text", id: if (sourceId.isEmpty()) { "" } else { sourceId + "-text" },
                classes: ["gantt-task-label", "taskText"], parent: container,
                previousSibling: shape, index: 2, count: 2)
            labels[i] = measureLabel(options, parent, resolver, ganttTaskVisualText(task.label), MermaidTextRole.Task,
                text, 4000.0, !canonical)
            ganttLayoutWarnings(messages, labels[i].prepared.geometry.diagnostics)
            x0[i] = x(starts[i])
            x1[i] = max(x(if (canonical) {
                task.renderEndTime.map({v => Float64(v)}).getOrDefault({=> ends[i]})
            } else {
                ends[i]
            }), x0[i] + if (task.milestone) {
                0.0
            } else {
                2.0
            })
            if (task.milestone) {
                let mid = (x0[i] + x(ends[i])) / 2.0;
                x0[i] = mid - barHeight / 2.0
                x1[i] = mid + barHeight / 2.0
            }
            inside[i] = !task.milestone && labels[i].width + 16.0 <= x1[i] - x0[i]
            labelX[i] = (x0[i] + x1[i]) / 2.0
            if (!inside[i]) {
                let fitsRight = x1[i] + 8.0 + labels[i].width <= right + rightPad;
                let fitsLeft = x0[i] - 8.0 - labels[i].width >= left
                labelX[i] = if (fitsRight || !fitsLeft) {
                    x1[i] + 8.0 + labels[i].width / 2.0
                } else {
                    x0[i] - 8.0 - labels[i].width / 2.0
                }
            }
            extent = max(extent, labelX[i] + labels[i].width / 2.0)
        }
        let offsets = Array<Float64>(rowHeights.size + 1, {_ => 0.0});
        for (row in 0..rowHeights.size) {
            offsets[row + 1] = offsets[row] + rowHeights[row]
        }
        let bottom = plotTop + offsets[offsets.size - 1];
        let sections = ArrayList<GanttLayoutSection>()
        for (position in 0..bandSpecs.size) {
            let band = bandSpecs[position]
            sections.add(
                GanttLayoutSection(band[0], categories[band[0]], plotTop + offsets[band[1]],
                    offsets[band[2]] - offsets[band[1]], bandLabels[position]))
        }
        let orderedVerts = verts.toArray();
        sort(orderedVerts, lessThan: {a, b => starts[a] < starts[b] || (starts[a] == starts[b] && a < b)})
        let vertEnds = ArrayList<Float64>();
        let vertHeights = ArrayList<Float64>();
        let vertLabels = ArrayList<GanttLayoutText>()
        let vertX = ArrayList<Float64>();
        let vertLanes = ArrayList<Int64>()
        for (position in 0..orderedVerts.size) {
            let i = orderedVerts[position]
            let label = measureLabel(options, parent, resolver, ganttTaskVisualText(diagram.tasks[i].label),
                MermaidTextRole.Task,
                MermaidStyleElement("text", classes: ["gantt-vert-label"], parent: group(9), index: position + 1,
                    count: orderedVerts.size), 4000.0, !canonical)
            ganttLayoutWarnings(messages, label.prepared.geometry.diagnostics)
            let cx = max(pad + label.width / 2.0, x(starts[i]))
            var line: Int64 = 0;
            while (line < vertEnds.size && cx - label.width / 2.0 < vertEnds[line] + 8.0) {
                line++
            }
            if (line == vertEnds.size) {
                vertEnds.add(cx + label.width / 2.0);
                vertHeights.add(ceil(label.height))
            } else {
                vertEnds[line] = cx + label.width / 2.0
                vertHeights[line] = max(vertHeights[line], ceil(label.height))
            }
            vertLabels.add(label);
            vertX.add(cx);
            vertLanes.add(line);
            extent = max(extent, cx + label.width / 2.0)
        }
        let vertOffsets = Array<Float64>(vertHeights.size + 1, {_ => 0.0});
        for (i in 0..vertHeights.size) {
            vertOffsets[i + 1] = vertOffsets[i] + vertHeights[i]
        }
        let vertical = ArrayList<GanttLayoutVert>()
        for (position in 0..orderedVerts.size) {
            let i = orderedVerts[position];
            let line = vertLanes[position]
            vertical.add(
                GanttLayoutVert(i, x(starts[i]), vertX[position],
                    bottom + tickHeight + 4.0 + vertOffsets[line] + vertHeights[line] / 2.0, vertLabels[position]))
        }
        let excluded = ArrayList<(Float64, Float64)>()
        if (canonical && (!diagram.excludes.isEmpty() || !diagram.includes.isEmpty())) {
            let calendar = axis.getOrThrow()
            if (stop - start < 6.0 * 366.0 * 86400000.0) {
                // The accepted17 formatter is reused;no second Dayjs/date parser.
                // Its seed is requestclock when available;format never reads now.
                let format = GanttCalendar(clock.getOrThrow(), zone.getOrThrow());
                var day = Int64(start);
                var runStart: ?Int64 = None<Int64>;
                var runEnd = day
                while (Float64(day) <= stop) {
                    let formatted = format.format(day, diagram.dateFormat);
                    let iso = format.format(day, "YYYY-MM-DD")
                    let included = diagram.includes.contains(formatted) || diagram.includes.contains(iso)
                    let dow = calendar.weekdayNumber(day);
                    let weekend = if (diagram.weekend == "friday") {
                        dow == 5 || dow == 6
                    } else {
                        dow == 6 || dow == 0
                    }
                    let invalid = !included && (diagram.excludes.contains(formatted) || diagram.excludes.contains(iso) ||
                        diagram.excludes.contains(calendar.weekdayName(day)) || (diagram.excludes.contains("weekends") &&
                        weekend))
                    if (invalid) {
                        if (runStart.isNone()) {
                            runStart = Some(day)
                        };
                        runEnd = day
                    } else if (let Some(first) <- runStart) {
                        let a = max(left, x(Float64(calendar.dayStart(first))));
                        let b = min(right, x(Float64(calendar.dayStart(calendar.addDays(runEnd, 1)) - 1)));
                        if (b > a) {
                            excluded.add((a, b))
                        };
                        runStart = None<Int64>
                    }
                    let next = calendar.addDays(day, 1);
                    if (next <= day) {
                        break
                    };
                    day = next
                }
                if (let Some(first) <- runStart) {
                    let a = max(left, x(Float64(calendar.dayStart(first))));
                    let b = min(right, x(Float64(calendar.dayStart(calendar.addDays(runEnd, 1)) - 1)));
                    if (b > a) {
                        excluded.add((a, b))
                    }
                }
            } else {
                messages.add(
                    "warning gantt.excludes.mask-range: six-year mask budget reached;canonical scheduling remains unchanged")
            }
        }
        let now = clock
        var nowX: ?Float64 = None<Float64>
        if (canonical && diagram.todayMarker != "off" && stop > start) {
            if (let Some(value) <- now) {
                if (Float64(value) >= start && Float64(value) <= stop) {
                    nowX = Some(x(Float64(value)))
                }
            } else {
                messages.add(
                    "warning gantt.today-marker.clock: No request clock facts supplied; marker was not fabricated")
            }
        }
        var inkLeft = min(0.0, left - sampleWidth / 2.0);
        var inkTop = 0.0
        var inkBottom = bottom + tickHeight + (if (vertical.isEmpty()) {
            0.0
        } else {
            4.0 + vertOffsets[vertOffsets.size - 1]
        }) + pad
        let viewportWidth = ceil(max(extent, pad + title.width) + pad - min(0.0, inkLeft))
        let viewportHeight = ceil(inkBottom)
        let bars = ArrayList<GanttLayoutTask>()
        for (i in rows) {
            let row = rowOf[i];
            let cy = plotTop + offsets[row] + baseRow / 2.0
            let primitive = ganttLayoutTaskShape(diagram.tasks[i], labels[i].element.previousSibling.getOrThrow(), x0[i],
                x1[i], cy, barHeight, parent, resolver, paints, viewportWidth, viewportHeight)
            ganttLayoutWarnings(messages, primitive.style.unpositionedWarnings)
            for (diagnostic in primitive.style.diagnostics) {
                messages.add(
                    "warning " + diagnostic.code + " [bytes ${diagnostic.span.startByte}..${diagnostic.span.endByte}]: " +
                        diagnostic.message)
            }
            let label = labels[i]
            let labelGeometry = label.prepared.geometry
            let labelStyle = labelGeometry.styledPlan.getOrThrow().rootStyle
            let baseline = labelStyle.length("y", parentFontSize: label.inherited.font.size,
                rootFontSize: parent.font.size, percentBase: viewportHeight)
            let labelY = if (let Some(y) <- baseline && !labelGeometry.lines.isEmpty()) {
                y + label.height / 2.0 - labelGeometry.lines[0].baseline
            } else {
                cy
            }
            bars.add(
                GanttLayoutTask(i, row, x0[i], x1[i], cy, labelX[i], labelY, label, inside[i], 0, ends[i] < starts[i],
                    shape: primitive))
        }
        for (bar in bars) {
            // Selected shape coordinates, stroke and the exact same matrix emitted by
            // the writer determine occupied ink;canonical task endpoints remain.
            let box = bar.shape.getOrThrow().ink
            inkLeft = min(inkLeft, box[0])
            extent = max(extent, box[0] + box[2])
            inkTop = min(inkTop, box[1])
            inkBottom = max(inkBottom, box[1] + box[3])
            inkLeft = min(inkLeft, bar.labelX - bar.label.width / 2.0)
        }
        let viewX = if (inkLeft < 0.0) {
            floor(inkLeft - pad)
        } else {
            0.0
        }
        let viewY = if (inkTop < 0.0) {
            floor(inkTop - pad)
        } else {
            0.0
        }
        let naturalWidth = ceil(max(extent, pad + title.width) + pad - viewX)
        let outputWidth = naturalWidth
        return GanttLayoutResult(root, parent, outputWidth, ceil(inkBottom - viewY), left, right, plotTop, bottom,
            plotTop - lead, tickHeight, barHeight, start, stop, canonical, topAxis, title, bars.toArray(),
            ticks.toArray(), sections.toArray(), nowX, messages.toArray(), verts: vertical.toArray(),
            excluded: excluded.toArray(), logicalViewX: viewX, logicalViewY: viewY, groups: facets.toArray())
    }
}
