// Gantt paint/structure adapted from reference;all text uses measured native plans.
// Copyright (c) 2026 kepano. MIT.
package mermaid4cj.svg

import mermaid4cj.core.*
import mermaid4cj.core.{ThemePaints, MermaidStaticColorFacts, MermaidTextRole, mermaidTextPresentation,
    mermaidStyledSvgCss, mermaidSvgFontCss, mermaidDecodeEntities, mermaidSafeHref}
import mermaid4cj.layout.{GanttLayout, GanttLayoutResult, GanttLayoutText, ganttTaskClassNames,
    GanttInkKind, GanttLayoutShape, ganttFinishPhysical, ganttFacetKey, ganttResolveShape}
import std.collection.{ArrayList, HashMap}
import mermaid4cj.svg.xml.XmlWriter

public class GanttSvgWriter {
    public GanttSvgWriter() {}
    public func write(diagram: GanttDiagram, options: MermaidRenderOptions): String {
        return writeMeasured(diagram, options)[0]
    }
    protected func plan(diagram: GanttDiagram, options: MermaidRenderOptions): GanttLayoutResult {
        let engine = GanttLayout();
        let nominal = engine.targetWidth(options)
        let metadata = MermaidSvgText.standaloneElement(options, width: nominal, height: 1.0)
        let attributes = metadata.parent.getOrThrow().attributes
        attributes["class"] = options.classPrefix + "-gantt mermaid4cj-gantt"
        attributes["role"] = "graphics-document document"
        attributes["aria-roledescription"] = "gantt"
        attributes.remove("height");
        attributes.remove("viewBox");
        attributes["style"] = ""
        let root = MermaidStyleElement("svg", id: options.idPrefix,
            classes: [options.classPrefix + "-gantt", "mermaid4cj-gantt"], attributes: attributes,
            pendingAttributeValues: if (options.availableWidth.isSome()) {
                ["height", "viewBox", "style"]
            } else {
                ["width", "height", "viewBox", "style"]
            })
        return ganttFinishPhysical(
            engine.layout(diagram, options, root, metadata.count + 9, metadata.count - 1,
                metadataPrevious: metadata.previousSibling), diagram, options)
    }
    protected func writeMeasured(diagram: GanttDiagram, options: MermaidRenderOptions): (String, Array<String>) {
        let layout = plan(diagram, options)
        let config = options.config
        let compactText = config.themeCSS.isNone()
        let root = layout.rootElement;
        let attributes = root.attributes
        let finalAttributes = attributes.clone();
        finalAttributes["width"] = svgRouteCoordinate(layout.width)
        finalAttributes["height"] = svgRouteCoordinate(layout.height)
        finalAttributes["viewBox"] = svgRouteCoordinate(layout.viewX) + " " + svgRouteCoordinate(layout.viewY) + " " + svgRouteCoordinate(layout.width) + " " + svgRouteCoordinate(
            layout.height)
        let input = mermaidTextPresentation(options, DiagramKind.Gantt, MermaidTextRole.Task, options.tokens)
        let provisional = MermaidStyleElement("svg", id: root.id, classes: root.classes, attributes: finalAttributes,
            pendingAttributeValues: ["style"])
        let rootStyle = MermaidStyleResolver(options).resolveThemePresentation(provisional,
            properties: input.rootProperties, declarations: input.rootDeclarationFacts)
        if (rootStyle.geometryIdentity != layout.rootStyle.geometryIdentity) {
            throw IllegalArgumentException(
                "gantt.style.geometry: finalviewport changes rootgeometry;cyclic selector requires unresolved layout")
        }
        let paints = options
            .tokens
            .resolve(options.cssVariables, variables: rootStyle.properties,
                facts: MermaidStaticColorFacts(currentColor: rootStyle.properties.get("color")),
                declarations: rootStyle.specifiedCustomProperties)
        let alignRequested = options.cssVariables && compactText && options.textMeasurer is DefaultMermaidTextMeasurer
        let font = if (compactText) { ";" + mermaidSvgFontCss(rootStyle) } else { "" }
        let sizing = if (config.gantt.useMaxWidth ?? true) {
            "max-width:100%;height:auto"
        } else {
            ""
        }
        let radius = if (options.cssVariables && compactText && layout.tasks.iterator().any({bar =>
            bar.shape.map({shape => hasDefaultTaskRadius(shape)}) ?? false
        })) { ";--_r:var(--mmd-radius,4px)" } else { "" }
        let paintStyle = paints.rootStyle + radius + font
        let rootCss = if (options.cssVariables && compactText) {
            svgFitFirstStyle(paintStyle, sizing)
        } else if (sizing.isEmpty()) {
            paintStyle
        } else {
            paintStyle + ";" + sizing
        }
        finalAttributes["style"] = rootCss
        let finalRoot = MermaidStyleElement("svg", id: root.id, classes: root.classes, attributes: finalAttributes)
        let warnings = ArrayList<String>();
        for (message in layout.diagnostics) {
            warnings.add(message)
        }
        if (let Some(available) <- options.availableWidth) {
            if (layout.viewX < 0.0 || layout.width > available + 0.01) {
                warnings.add(
                    "warning gantt.layout.available-width: Natural content and selected transformed ink exceed the host width; real bounds are retained")
            }
        }
        let out = StringBuilder(8192 + diagram.source.size)
        let titleText = layout.title.prepared.geometry.parsed.plainText()
        let fallback = if (titleText.isEmpty()) { "Mermaid gantt diagram" } else { titleText }
        let svg = SvgDocument(out, options, attributes["class"], finalAttributes["viewBox"],
            finalAttributes["width"], finalAttributes["height"], rootCss, diagram: "gantt", fallbackTitle: fallback,
            alignedTheme: if (alignRequested) { Some(SvgDocumentTheme(paints, rootStyle.font, sizing != "")) }
                else { None<SvgDocumentTheme> })
        let aligned = svg.usesAlignedTheme
        let document = svg.body
        if (!compactText || !titleText.isEmpty()) {
            if (!aligned) {
                appendGroup(document, layout, 0, finalRoot, rootStyle, options, warnings)
            }
            appendText(document, layout.title, layout.logicalViewX + layout.logicalWidth / 2.0,
                8.0 + layout.title.height / 2.0, finalRoot, rootStyle, options, warnings, compactText,
                aligned: aligned, title: true)
            if (!aligned) {
                document.end()
            }
        }
        if (aligned && layout.tasks.isEmpty() && layout.verts.isEmpty() && layout.ticks.isEmpty()) {
            return (svg.finish(), warnings.toArray())
        }
        let sectionBands = !layout.sections.isEmpty() &&
            (layout.sections.size > 1 || !layout.sections[0].name.isEmpty())
        if (!compactText || sectionBands) {
            appendGroup(document, layout, 1, finalRoot, rootStyle, options, warnings, aligned: aligned)
            if (sectionBands) {
                for (i in 0..layout.sections.size) {
                    appendInk(document, layout, GanttInkKind.Section, i, finalRoot, rootStyle, options, warnings,
                        aligned: aligned)
                }
            }
            document.end()
        }
        if (!compactText || !layout.excluded.isEmpty()) {
            appendGroup(document, layout, 2, finalRoot, rootStyle, options, warnings, aligned: aligned)
            for (i in 0..layout.excluded.size) {
                appendInk(document, layout, GanttInkKind.Mask, i, finalRoot, rootStyle, options, warnings,
                    aligned: aligned)
            }
            document.end()
        }
        appendGroup(document, layout, 3, finalRoot, rootStyle, options, warnings, aligned: aligned)
        let physical = layout.physical.getOrThrow()
        if (!layout.ticks.isEmpty() && (compactText || (1..layout.ticks.size).iterator().all({i =>
            let first = physical.leaf(GanttInkKind.Grid, 0)
            let next = physical.leaf(GanttInkKind.Grid, i)
            first.style.paintIdentity == next.style.paintIdentity &&
                first.style.geometryIdentity == next.style.geometryIdentity &&
                first.transform.css() == next.transform.css()
        }))) {
            let grid = StringBuilder()
            for (i in 0..layout.ticks.size) {
                grid.append(physical.leaf(GanttInkKind.Grid, i).attributes["d"])
            }
            appendSelectedShape(document, physical.leaf(GanttInkKind.Grid, 0), finalRoot, rootStyle, layout,
                options, warnings, pathData: grid.toString(), aligned: aligned, kind: GanttInkKind.Grid)
        } else {
            for (i in 0..layout.ticks.size) {
                appendInk(document, layout, GanttInkKind.Grid, i, finalRoot, rootStyle, options, warnings)
            }
        }
        if (!layout.tasks.isEmpty() || !layout.verts.isEmpty()) {
            appendInk(document, layout, GanttInkKind.Axis, 0, finalRoot, rootStyle, options, warnings, aligned: aligned)
        }
        document.end();
        if (!compactText || !layout.verts.isEmpty()) {
            appendGroup(document, layout, 4, finalRoot, rootStyle, options, warnings, aligned: aligned)
            for (i in 0..layout.verts.size) {
                appendInk(document, layout, GanttInkKind.Vert, i, finalRoot, rootStyle, options, warnings,
                    aligned: aligned)
            }
            document.end()
        }
        if (!compactText || layout.nowX.isSome()) {
            appendGroup(document, layout, 5, finalRoot, rootStyle, options, warnings, aligned: aligned)
            if (layout.nowX.isSome()) {
                appendInk(document, layout, GanttInkKind.Today, 0, finalRoot, rootStyle, options, warnings,
                    aligned: aligned)
                if (diagram.todayMarker.isEmpty()) {
                    appendInk(document, layout, GanttInkKind.TodayArrow, 0, finalRoot, rootStyle, options, warnings,
                        aligned: aligned)
                }
            }
            document.end()
        }
        appendGroup(document, layout, 6, finalRoot, rootStyle, options, warnings, aligned: aligned)
        for (bar in layout.tasks) {
            let task = diagram.tasks[bar.taskIndex]
            document.start("g")
            if (!aligned) {
                document.attribute("id", options.idPrefix + "-gantt-task-${bar.taskIndex}")
            }
            document.attribute("class", String.join(ganttTaskClassNames(task), delimiter: " "))
            document.attribute("data-id", task.id)
            if (!aligned) {
                document.attribute("data-start-ms", task.scheduledStart.map({value => value.toString()}) ?? "unknown")
                document.attribute("data-end-ms", task.scheduledEnd.map({value => value.toString()}) ?? "unknown")
            }
            let labelParent = bar.label.element.parent.getOrThrow()
            if (!aligned) {
                let taskFacet = if (labelParent.tag == "a") { labelParent.parent.getOrThrow() } else { labelParent }
                appendSvgElementPaint(document,
                    containerStyle(layout, finalFacet(taskFacet, finalRoot), rootStyle, options, warnings),
                    compactText, parentColor: rootStyle.readProperty("color"),
                    inherited: {name => ganttParentPaint(layout, taskFacet, name)})
                appendSvgTransform(document, layout.physical.getOrThrow().containers[ganttFacetKey(taskFacet)].matrix,
                    compactText)
                document.finishStart()
            }
            let href = task.href.flatMap({v => mermaidSafeHref(v)})
            if (let Some(link) <- href) {
                document.start("a")
                document.attribute("href", link)
                document.attribute("rel", "noopener noreferrer")
                appendSvgElementPaint(document,
                    containerStyle(layout, finalFacet(labelParent, finalRoot), rootStyle, options, warnings),
                    compactText, parentColor: rootStyle.readProperty("color"),
                    inherited: {name => ganttParentPaint(layout, labelParent, name)})
                appendSvgTransform(document, layout.physical.getOrThrow().containers[ganttFacetKey(labelParent)].matrix,
                    compactText)
                document.finishStart()
            } else if (task.href.isSome()) {
                warnings.add("warning gantt.href: unsafe caller-owned URL omitted (unpositioned)")
            }
            appendSelectedShape(document, bar.shape.getOrThrow(), finalRoot, rootStyle, layout, options, warnings,
                aligned: aligned)
            appendText(document, bar.label, bar.labelX, bar.labelY, finalRoot, rootStyle, options, warnings,
                compactText, aligned: aligned, ink: if (aligned) { cssTaskLabelInk(task, bar.inside, paints) }
                    else { Some(labelInk(task, bar.inside, paints)) })
            if (href.isSome()) {
                document.end()
            };
            document.end()
        }
        document.end();
        appendGroup(document, layout, 7, finalRoot, rootStyle, options, warnings, aligned: aligned)
        for (section in layout.sections) {
            appendText(document, section.label, 16.0 + section.label.width / 2.0, section.y + section.height / 2.0, finalRoot,
                rootStyle, options, warnings, compactText, aligned: aligned, dataId: section.name)
        }
        document.end();
        appendGroup(document, layout, 8, finalRoot, rootStyle, options, warnings, aligned: aligned)
        let topLabelY = layout.gridTop - layout.tickHeight / 2.0 - 2.0
        for (tick in layout.ticks) {
            if (!compactText) {
                let facet = tick.label.element.parent.getOrThrow()
                document.start("g")
                document.attribute("class", "gantt-tick")
                appendSvgElementPaint(document, containerStyle(layout, finalFacet(facet, finalRoot), rootStyle, options,
                    warnings), false)
                appendSvgTransform(document, layout.physical.getOrThrow().containers[ganttFacetKey(facet)].matrix, false)
                document.finishStart()
            }
            if (tick.visible) {
                appendText(document, tick.label, tick.labelX ?? tick.x, layout.bottom + layout.tickHeight / 2.0 + 2.0,
                    finalRoot, rootStyle, options, warnings, compactText, aligned: aligned)
                if (let Some(upper) <- tick.topLabel && !compactText) {
                    appendText(document, upper, tick.labelX ?? tick.x, topLabelY, finalRoot, rootStyle, options,
                        warnings, false)
                }
            }
            if (!compactText) {
                document.end()
            }
        }
        if (compactText) {
            for (tick in layout.ticks) {
                if (let Some(upper) <- tick.topLabel && tick.visible) {
                    appendText(document, upper, tick.labelX ?? tick.x, topLabelY, finalRoot, rootStyle, options,
                        warnings, true, aligned: aligned)
                }
            }
        }

        document.end();
        if (!compactText || !layout.verts.isEmpty()) {
            appendGroup(document, layout, 9, finalRoot, rootStyle, options, warnings, aligned: aligned)
            for (vert in layout.verts) {
                appendText(document, vert.label, vert.labelX, vert.labelY, finalRoot, rootStyle, options, warnings,
                    compactText, aligned: aligned, dataId: diagram.tasks[vert.taskIndex].id)
            }
            document.end()
        }
        return (svg.finish(), warnings.toArray())
    }
    private func styleWarnings(style: MermaidComputedStyle, warnings: ArrayList<String>): Unit {
        for (message in style.unpositionedWarnings) {
            if (!warnings.contains(message)) {
                warnings.add(message)
            }
        }
        for (message in style.diagnostics) {
            let value = "warning " + message.code + " [bytes ${message.span.startByte}..${message.span.endByte}]: " + message
                .message;
            if (!warnings.contains(value)) {
                warnings.add(value)
            }
        }
    }
    private func containerStyle(layout: GanttLayoutResult, element: MermaidStyleElement,
        rootStyle: MermaidComputedStyle, options: MermaidRenderOptions, warnings: ArrayList<String>): String {
        let node = layout.physical.getOrThrow().containers[ganttFacetKey(element)];
        let props = HashMap<String, String>()
        for ((name, value) in element.attributes) {
            if (["font-size", "fill", "stroke", "stroke-width", "stroke-dasharray", "stroke-linejoin"].contains(name)) {
                props[name] = value
            }
        }
        let resolver = MermaidStyleResolver(options);
        let parent = GanttLayout().ancestorStyle(element.parent, rootStyle, resolver)
        let style = resolver.resolve(element, inherited: parent, presentation: props)
        if (style.geometryIdentity != node.style.geometryIdentity) {
            throw IllegalArgumentException(
                "gantt.style.geometry: final ancestor facts change measured primitive/label geometry")
        }
        styleWarnings(style, warnings);
        return mermaidStyledSvgCss(style, "none",
            inheritedFont: if (options.config.themeCSS.isNone()) { Some(parent) } else { None<MermaidComputedStyle> })
    }
    private func appendGroup(out: XmlWriter, layout: GanttLayoutResult, index: Int64, root: MermaidStyleElement,
        rootStyle: MermaidComputedStyle, options: MermaidRenderOptions, warnings: ArrayList<String>,
        aligned!: Bool = false): Unit {
        let facet = finalFacet(layout.groups[index], root);
        out.start("g")
        out.attribute("class", String.join(facet.classes, delimiter: " "))
        if (aligned) {
            if (index == 2 || index == 4) {
                for (name in ["fill", "stroke", "stroke-width", "stroke-dasharray"]) {
                    if (let Some(value) <- facet.attributes.get(name)) {
                        out.attribute(name, value)
                    }
                }
            } else if (index == 3) {
                out.attribute("fill", "none")
            } else if (index >= 6) {
                let role = if (index == 7) { MermaidTextRole.Section } else if (index == 8) {
                    MermaidTextRole.Axis
                } else { MermaidTextRole.Task }
                let presentation = mermaidTextPresentation(options, DiagramKind.Gantt, role, options.tokens).properties
                if (let Some(size) <- presentation.get("font-size")) {
                    out.attribute("font-size", if (size.endsWith("px")) { size[..size.size - 2] } else { size })
                }
                if (index == 8) {
                    out.attribute("fill", presentation["fill"])
                }
            }
            out.finishStart()
            return
        }
        appendSvgElementPaint(out, containerStyle(layout, facet, rootStyle, options, warnings),
            options.config.themeCSS.isNone(), parentColor: rootStyle.readProperty("color"))
        appendSvgTransform(out, layout.physical.getOrThrow().containers[ganttFacetKey(facet)].matrix,
            options.config.themeCSS.isNone())
        out.finishStart()
    }
    private func appendInk(out: XmlWriter, layout: GanttLayoutResult, kind: GanttInkKind, index: Int64,
        root: MermaidStyleElement, rootStyle: MermaidComputedStyle, options: MermaidRenderOptions,
        warnings: ArrayList<String>, aligned!: Bool = false): Unit {
        let original = layout.physical.getOrThrow().leaf(kind, index);
        appendSelectedShape(out, original, root, rootStyle, layout, options, warnings, aligned: aligned, kind: kind)
    }
    private func appendSelectedShape(out: XmlWriter, original: GanttLayoutShape, root: MermaidStyleElement,
        rootStyle: MermaidComputedStyle, layout: GanttLayoutResult, options: MermaidRenderOptions,
        warnings: ArrayList<String>, pathData!: ?String = None, aligned!: Bool = false,
        kind!: ?GanttInkKind = None): Unit {
        // Task lengths were resolved in the logical chart; ink padding may
        // enlarge the emitted viewBox but must not resize the task a second time.
        let shape = ganttResolveShape(finalFacet(original.element, root), original.element.attributes,
            original.presentation.clone(), original.baseX, original.baseY, original.baseWidth, original.baseHeight,
            original.diamond, rootStyle, MermaidStyleResolver(options),
            if (kind.isNone()) { original.viewportWidth } else { layout.width },
            if (kind.isNone()) { original.viewportHeight } else { layout.height },
            inlineStyle: original.inlineStyle, sourceSpan: original.sourceSpan)
        if (shape.geometry != original.geometry) {
            throw IllegalArgumentException("gantt.style.geometry: final viewport changes selected primitive geometry")
        }
        if (aligned) {
            appendCssShape(out, shape, kind, pathData)
            styleWarnings(shape.style, warnings)
            return
        }
        let compact = options.config.themeCSS.isNone()
        let cssRadius = options.cssVariables && compact && hasDefaultTaskRadius(shape)
        out.start(shape.element.tag)
        if (!shape.element.id.isEmpty()) {
            out.attribute("id", taskLeafId(shape.element, "shape"))
        }
        if (!compact || !shape.element.classes.isEmpty()) {
            out.attribute("class", String.join(shape.element.classes, delimiter: " "))
        }
        let emitted = ["d", "x", "y", "width", "height", "rx", "data-id", "fill", "fill-opacity", "stroke",
            "stroke-width", "stroke-linejoin", "stroke-dasharray"]
        for (name in emitted) {
            if (cssRadius && name == "rx") {
                continue
            }
            if (let Some(value) <- shape.attributes.get(name)) {
                let text = if (name == "d") { pathData ?? value } else { value }
                out.attribute(name, if (["d", "x", "y", "width", "height", "rx"].contains(name)) {
                    svgCoordinates(text, compact)
                } else { text })
            }
        }
        appendSvgTransform(out, shape.transform, compact)
        let paintCss = compactSvgPaintCss(shape.style, "none", leaf: true, custom: false)
        appendSvgElementPaint(out, if (cssRadius) { paintCss + "rx:var(--_r)" } else { paintCss },
            compact, existing: {name => if (emitted.contains(name)) {
                shape.attributes.get(name)
            } else { None<String> }}, parentColor: rootStyle.readProperty("color"),
            inherited: {name => ganttParentPaint(layout, shape.element, name)})
        out.end()
        styleWarnings(shape.style, warnings)
    }
    private func appendCssShape(out: XmlWriter, shape: GanttLayoutShape, kind: ?GanttInkKind,
        pathData: ?String): Unit {
        let attrs = shape.attributes
        out.start(shape.element.tag)
        if (!shape.element.classes.isEmpty()) {
            out.attribute("class", String.join(shape.element.classes, delimiter: " "))
        }
        if (let Some(id) <- attrs.get("data-id")) {
            out.attribute("data-id", id)
        }
        for (name in ["d", "x", "y", "width", "height"]) {
            if (let Some(value) <- attrs.get(name)) {
                out.attribute(name, svgCssPath(if (name == "d") { pathData ?? value } else { value }))
            }
        }
        let paintNames: Array<String> = match (kind) {
            case Some(GanttInkKind.Section) | Some(GanttInkKind.TodayArrow) => ["fill"]
            case Some(GanttInkKind.Mask) | Some(GanttInkKind.Vert) => []
            case Some(GanttInkKind.Grid) => ["stroke", "stroke-dasharray"]
            case Some(GanttInkKind.Axis) => ["stroke"]
            case Some(GanttInkKind.Today) => ["fill", "stroke", "stroke-width"]
            case None => ["fill", "fill-opacity", "stroke"]
        }
        for (name in paintNames) {
            let resolvedPaint = if (let Some(v) <- attrs.get(name)) { Some(v) } else { shape.style.readProperty(name) }
            if (let Some(value) <- resolvedPaint) {
                if (name != "fill-opacity" || value != "1") {
                    out.attribute(name, value)
                }
            }
        }
        if (kind.isNone()) {
            if (shape.diamond) {
                out.attribute("stroke-linejoin", "round")
            } else if (hasDefaultTaskRadius(shape)) {
                out.attribute("style", "rx:var(--_r)")
            }
        }
        out.end()
    }
    private func hasDefaultTaskRadius(shape: GanttLayoutShape): Bool {
        return shape.element.tag == "rect" && shape.element.classes.contains("gantt-bar") &&
            shape.attributes.get("rx") == Some("4") && shape.inlineStyle.isEmpty()
    }
    private func ganttParentPaint(layout: GanttLayoutResult, element: MermaidStyleElement, name: String): ?String {
        return element.parent.flatMap({parent => layout.physical.getOrThrow().containers.get(ganttFacetKey(parent))})
            .flatMap({parent => parent.style.readProperty(name)})
    }
    private func num(value: Float64): String {
        return svgRouteCoordinate(value)
    }
    private func labelInk(task: GanttTask, inside: Bool, paints: ThemePaints): String {
        if (inside && !task.active && !task.done) {
            return paints.background
        }
        if (!inside && task.done && !task.active) {
            return paints.muted
        }
        return paints.foreground
    }
    private func cssTaskLabelInk(task: GanttTask, inside: Bool, paints: ThemePaints): ?String {
        let ink = labelInk(task, inside, paints)
        return if (ink == paints.foreground) { None<String> } else { Some(ink) }
    }
    private func finalFacet(value: MermaidStyleElement, root: MermaidStyleElement): MermaidStyleElement {
        if (value.parent.isNone()) {
            return root
        }
        return MermaidStyleElement(value.tag, id: value.id, classes: value.classes, attributes: value.attributes,
            parent: finalFacet(value.parent.getOrThrow(), root),
            previousSibling: value.previousSibling.map({v => finalFacet(v, root)}), index: value.index,
            count: value.count, pendingAttributes: value.pendingAttributes,
            pendingAttributeValues: value.pendingAttributeValues)
    }
    private func appendText(out: XmlWriter, label: GanttLayoutText, cx: Float64, cy: Float64,
        root: MermaidStyleElement, rootStyle: MermaidComputedStyle, options: MermaidRenderOptions,
        warnings: ArrayList<String>, compactText: Bool, ink!: ?String = None, aligned!: Bool = false,
        title!: Bool = false, dataId!: ?String = None): Unit {
        if (label.prepared.geometry.parsed.plainText().isEmpty()) {
            return
        }
        if (aligned) {
            let geometry = label.prepared.geometry
            appendCssLabel(out, geometry, String.join(label.element.classes, delimiter: " "), cx,
                cy - label.prepared.logicalCellHeight / 2.0, fill: ink, dataId: dataId, title: title,
                semanticSpans: supportsSemanticCssLabel(geometry))
            return
        }
        var prepared = label.prepared;
        var element = label.element
        let resolver = MermaidStyleResolver(options)
        let inherited = GanttLayout().ancestorStyle(finalFacet(element, root).parent, rootStyle, resolver)
        if (inherited.geometryIdentity != label.inherited.geometryIdentity) {
            throw IllegalArgumentException("gantt.style.geometry: finalancestor facts change measuredlabel geometry")
        }
        if (let Some(fill) <- ink) {
            let attributes = element.attributes;
            attributes["fill"] = fill
            let declarations = label.declarations.clone();
            declarations["fill"] = []
            element = MermaidStyleElement(element.tag, id: element.id, classes: element.classes, attributes: attributes,
                parent: element.parent, previousSibling: element.previousSibling, index: element.index,
                count: element.count)
            prepared = if (label.firstLineOnly) {
                MermaidLabelLayout.prepareStyledFirstLine(prepared.geometry.parsed.source, label.profile, element,
                    resolver, measurer: options.textMeasurer, inherited: inherited, availableWidth: label.widthLimit,
                    fontRevision: options.fontRevision, reuseGeometry: prepared.geometry,
                    presentationDeclarations: declarations)
            } else {
                MermaidLabelLayout.prepareStyled(prepared.geometry.parsed.source, label.profile, element, resolver,
                    measurer: options.textMeasurer, inherited: inherited, availableWidth: label.widthLimit,
                    fontRevision: options.fontRevision, reuseGeometry: prepared.geometry,
                    presentationDeclarations: declarations)
            }
            if (prepared.geometry.geometryIdentity != label.prepared.geometry.geometryIdentity) {
                throw IllegalArgumentException(
                    "gantt.style.geometry: selected ink changed label geometry;cyclic layout-dependent selector unsupported")
            }
        }
        // Align the logical advance cell; canvas residual padding is ink reserve only.
        let x = cx - prepared.logicalCellWidth / 2.0 - prepared.geometry.contentOffsetX;
        let y = cy - prepared.logicalCellHeight / 2.0 - prepared.geometry.inkPadding
        let placed = MermaidLabelLayout.placeStyled(prepared, finalFacet(element, root), x: x, y: y,
            inherited: inherited)
        let id = if (element.id.isEmpty()) { None<String> } else { Some(taskLeafId(element, "label")) }
        MermaidSvgText.append(out, placed, x: x, y: y, compact: compactText || options.cssVariables,
            inheritedFont: inherited, idOverride: id)
        for (message in placed.diagnostics) {
            let warning = if (message.startsWith("warning ") || message.startsWith("error ")) {
                message
            } else {
                "warning label.measure: " + message
            };
            if (!warnings.contains(warning)) {
                warnings.add(warning)
            }
        }
    }

    private func taskLeafId(element: MermaidStyleElement, suffix: String): String {
        let parent = element.parent.getOrThrow()
        let task = if (parent.tag == "a") { parent.parent.getOrThrow() } else { parent }
        return task.id + "-" + suffix
    }
}
