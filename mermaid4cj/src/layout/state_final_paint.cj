package mermaid4cj.layout

import std.collection.{ArrayList, HashMap, HashSet}
import mermaid4cj.core.*

// Serialize already-computed used font facts. No declaration is parsed or
// cascaded a second time; the final facet exposes the exact emitted style.
protected func stateRootSvgStyle(style: MermaidComputedStyle, paint: String): String {
    let out = StringBuilder(paint);
    out.append(";")
    for (name in ["font-family", "font-size", "font-weight", "font-style", "font-kerning", "font-variant-ligatures",
        "letter-spacing", "line-height"]) {
        if (let Some(value) <- style.readProperty(name)) {
            out.append(name);
            out.append(":");
            out.append(mermaidCssColorText(value));
            out.append(";")
        }
    }
    return out.toString()
}

// Called once after actual numeric curve and rough ink bounds are known. No
// topology/text measurement is repeated; CSS geometry remains the prepared
// geometry while selectors see the final SVG viewport and primitive attrs.
protected func stateLayoutFinalPaint(plan: StateLayoutPlan, options: MermaidRenderOptions, bounds: GraphNodeBox,
    paths: Array<(String, GraphNodeBox, ?String)>, pathMatrices: Array<MermaidAffineTransform>,
    roughSources: Array<Array<(String, String)>>): StateLayoutPlan {
    let warnings = ArrayList<String>();
    let seen = HashSet<String>()
    for (message in plan.warnings) {
        warnings.add(message);
        seen.add(message)
    }
    let attributes = plan.rootElement.attributes
    attributes["width"] = mermaidJsNumberString(max(1.0, bounds.width))
    attributes["height"] = mermaidJsNumberString(max(1.0, bounds.height))
    attributes["viewBox"] = mermaidJsNumberString(bounds.x) + " " + mermaidJsNumberString(bounds.y) + " " + attributes["width"] +
        " " + attributes["height"]
    attributes["role"] = "img"
    attributes["style"] = stateRootSvgStyle(plan.rootStyle, plan.paints.rootStyle)
    let metadata = mermaidOutputMetadataPlan(options)
    if (metadata[0].isSome()) {
        attributes["aria-labelledby"] = mermaidOutputMetadataId(options.idPrefix) + "-title"
    }
    if (metadata[1].isSome()) {
        attributes["aria-describedby"] = mermaidOutputMetadataId(options.idPrefix) + "-description"
    }
    let root = stateLayoutFinalFacet(plan.rootElement, attributes)
    let input = stateRenderRootPresentation(options)
    let rootStyle = MermaidSvgPaintWork("").resolvePaint(plan.resolver, root, plan.rootStyle,
        presentation: input.rootProperties, presentationDeclarations: input.rootDeclarationFacts)
    let paints = options
        .tokens
        .resolve(options.cssVariables, variables: rootStyle.properties,
            declarations: rootStyle.specifiedCustomProperties,
            facts: MermaidStaticColorFacts(currentColor: rootStyle.properties.get("color")))
    let context = options.sourceContext
    let collect = {
        style: MermaidComputedStyle =>
            for (message in style.unpositionedWarnings) {
                if (!seen.contains(message)) {
                    seen.add(message);
                    warnings.add(message)
                }
            }
            if (let Some(ctx) <- context) {
                for (diagnostic in style.diagnostics) {
                    for (message in ctx.withDiagnostics([diagnostic]).formattedDiagnostics([])) {
                        if (!seen.contains(message)) {
                            seen.add(message);
                            warnings.add(message)
                        }
                    }
                }
            }
    }
    collect(rootStyle)
    // Rebind the actual root sibling chain after viewport/metadata finalization.
    // CSS sibling and ancestor selectors must see these physical facets, not
    // the pre-layout pending viewport.
    let nodeGroups = Array<?MermaidStyleElement>(plan.nodes.size, {_ => None<MermaidStyleElement>})
    let edgeGroups = Array<?MermaidStyleElement>(plan.edges.size, {_ => None<MermaidStyleElement>})
    let total = if (plan.nodes.isEmpty() && plan.edges.isEmpty()) {
        0
    } else {
        if (!plan.nodes.isEmpty()) {
            plan.nodes[0].groupElement.count
        } else {
            plan.edges[0].element.count
        }
    }
    var previous: ?MermaidStyleElement = None<MermaidStyleElement>
    var cursor: Int64 = 0
    if (metadata[0].isSome()) {
        cursor++;
        previous = MermaidStyleElement("title", parent: root, index: cursor, count: total)
    }
    if (metadata[1].isSome()) {
        cursor++;
        previous = MermaidStyleElement("desc", parent: root, previousSibling: previous, index: cursor, count: total)
    }
    cursor++;
    previous = MermaidStyleElement("defs", parent: root, previousSibling: previous, index: cursor, count: total)
    for (i in 0..plan.nodes.size) {
        if (plan.nodes[i].kind == StateLayoutKind.Composite) {
            let old = plan.nodes[i].groupElement;
            let own = old.attributes;
            let point = plan.origins[i];
            let transform = plan.physical[i].spec.group
            own["transform"] = MermaidAffineTransform(e: point.x, f: point.y)
                .then(transform)
                .then(MermaidAffineTransform(e: -point.x, f: -point.y))
                .css()
            cursor++
            let group = MermaidStyleElement(old.tag, id: old.id, classes: old.classes, attributes: own, parent: root,
                previousSibling: previous, index: cursor, count: total)
            nodeGroups[i] = group
            previous = group
        }
    }
    cursor++;
    previous = MermaidStyleElement("g", classes: ["state-region-dividers"], parent: root, previousSibling: previous,
        index: cursor, count: total)
    for (i in 0..plan.edges.size) {
        let old = plan.edges[i].element;
        let own = old.attributes
        cursor++
        let group = MermaidStyleElement(old.tag, id: old.id, classes: old.classes, attributes: old.attributes,
            parent: root, previousSibling: previous, index: cursor, count: total)
        edgeGroups[i] = group
        previous = group
    }
    for (i in 0..plan.nodes.size) {
        let node = plan.nodes[i]
        if (node.kind != StateLayoutKind.Composite && node.kind != StateLayoutKind.Region && node.kind != StateLayoutKind
            .NoteGroup) {
            let old = node.groupElement;
            let own = old.attributes;
            let point = plan.origins[i];
            let transform = plan.physical[i].spec.group
            own["transform"] = MermaidAffineTransform(e: point.x, f: point.y)
                .then(transform)
                .then(MermaidAffineTransform(e: -point.x, f: -point.y))
                .css()
            cursor++
            let group = MermaidStyleElement(old.tag, id: old.id, classes: old.classes, attributes: own, parent: root,
                previousSibling: previous, index: cursor, count: total)
            nodeGroups[i] = group
            previous = group
        }
    }
    let physical = ArrayList<StateShapePrepared>()
    for (i in 0..plan.nodes.size) {
        let node = plan.nodes[i];
        let before = plan.physical[i];
        let origin = plan.origins[i]
        if (before.spec.parts.isEmpty()) {
            physical.add(before);
            continue
        }
        let groupAttributes = node.groupElement.attributes
        let neo = groupAttributes.get("data-look") == Some("neo")
        groupAttributes["transform"] = MermaidAffineTransform(e: origin.x, f: origin.y)
            .then(before.spec.group)
            .then(MermaidAffineTransform(e: -origin.x, f: -origin.y))
            .css()
        let chain = nodeGroups[i].getOrDefault({=> node.groupElement})
        let groupElement = MermaidStyleElement(chain.tag, id: chain.id, classes: chain.classes,
            attributes: groupAttributes, parent: root, previousSibling: chain.previousSibling, index: chain.index,
            count: chain.count)
        let groupPaint = node
            .styleInput
            .group
            .resolvePaint(plan.resolver, groupElement, before.group, inherited: rootStyle)
        let styles = ArrayList<MermaidComputedStyle>();
        let facets = ArrayList<MermaidStyleElement>();
        let rough = ArrayList<StateRoughPartFrame>()
        var titleParent: ?MermaidComputedStyle = None
        for (j in 0..before.spec.parts.size) {
            let shapeAttributes = before.partElements[j].attributes
            if (before.rough.isEmpty()) {
                stateShapeGeometryAttributes(shapeAttributes, before.spec.parts[j].body, origin)
            } else {
                shapeAttributes["transform"] = MermaidAffineTransform(e: origin.x, f: origin.y)
                    .then(before.rough[j].groupMatrix)
                    .css()
            }
            let shapeElement = MermaidStyleElement(before.partElements[j].tag, id: before.partElements[j].id,
                classes: before.partElements[j].classes, attributes: shapeAttributes, parent: groupElement,
                previousSibling: if (j > 0) {
                    facets[j - 1]
                } else {
                    before.partElements[j].previousSibling.map({
                        old => MermaidStyleElement(old.tag, id: old.id, classes: old.classes, attributes: old.attributes,
                            parent: groupElement, index: old.index, count: old.count)
                    })
                }, index: before.partElements[j].index, count: before.partElements[j].count)
            let presentation = stateShapePresentation(node.kind, paints, node.radius, sketched: before.spec.sketched,
                neo: neo, part: j)
            var shapePaint = node
                .styleInput
                .shape
                .resolvePaint(plan.resolver, shapeElement, before.partStyles[j], inherited: groupPaint,
                    presentation: presentation)
            if (node.kind == StateLayoutKind.Composite && j == 0) {
                if (let Some(fill) <- shapePaint.readProperty("fill")) {
                    if (Some(fill) != presentation.get("fill") || shapePaint.propertySourceSpan("fill").isSome()) {
                        // The translucent surface is the default for an unstyled group.
                        // CSS still overrides this presentation value and the title color.
                        presentation["fill-opacity"] = "1"
                        shapePaint = node.styleInput.shape.resolvePaint(plan.resolver, shapeElement,
                            before.partStyles[j], inherited: groupPaint, presentation: presentation)
                        if (let Some(ink) <- mermaidContrastInk(fill, options.cssVariables, shapePaint.properties,
                            currentColor: shapePaint.readProperty("color"))) {
                            let properties = groupPaint.properties
                            properties["color"] = ink
                            titleParent = MermaidComputedStyle(groupPaint.font, properties,
                                lineHeightExplicit: groupPaint.lineHeightExplicit, dominantBaseline: groupPaint.dominantBaseline,
                                effectiveBaseline: groupPaint.effectiveBaseline)
                        }
                    }
                }
            }
            collect(shapePaint);
            styles.add(shapePaint);
            facets.add(shapeElement)
            if (!before.rough.isEmpty()) {
                let frame = stateFinalRoughFrame(before.rough[j], shapeElement, shapePaint, roughSources[i][j],
                    node.kind, plan.resolver)
                collect(frame.fillStyle);
                collect(frame.outlineStyle);
                rough.add(frame)
            }
        }
        collect(groupPaint)
        let presentation = stateShapePresentation(node.kind, paints, node.radius, sketched: before.spec.sketched,
            neo: neo)
        let textElements = ArrayList<MermaidStyleElement>()
        var beforeText: ?MermaidStyleElement = facets[facets.size - 1]
        if (node.kind == StateLayoutKind.Composite) {
            let rule = HashMap<String, String>();
            rule["d"] = "M" + mermaidJsNumberString(origin.x) + " " + mermaidJsNumberString(origin.y + node.titleHeight) +
                "L" + mermaidJsNumberString(origin.x + before.spec.width) + " " + mermaidJsNumberString(
                origin.y + node.titleHeight)
            beforeText = MermaidStyleElement("path", classes: ["state-compartment-divider"], attributes: rule,
                parent: groupElement, previousSibling: beforeText, index: node.label.element.index - 1,
                count: node.label.element.count)
        }
        let text = MermaidStyleElement("text", classes: node.label.element.classes,
            attributes: node.label.element.attributes, parent: groupElement, previousSibling: beforeText,
            index: node.label.element.index, count: node.label.element.count)
        textElements.add(text);
        beforeText = text
        if (node.kind == StateLayoutKind.Described) {
            let at = origin.y + node.padY + max(node.label.height, node.minimumRowHeight) + node.descriptionGap / 2.0
            let attrs = HashMap<String, String>();
            attrs["d"] = "M" + mermaidJsNumberString(origin.x) + " " + mermaidJsNumberString(at) + "L" +
                mermaidJsNumberString(origin.x + before.spec.width) + " " + mermaidJsNumberString(at)
            beforeText = MermaidStyleElement("path", classes: ["state-compartment-divider"], attributes: attrs,
                parent: groupElement, previousSibling: beforeText, index: node.label.element.index + 1,
                count: node.label.element.count)
            for (line in node.descriptions) {
                let facet = MermaidStyleElement("text", classes: line.element.classes,
                    attributes: line.element.attributes, parent: groupElement, previousSibling: beforeText,
                    index: line.element.index, count: line.element.count)
                textElements.add(facet);
                beforeText = facet
            }
        }
        physical.add(
            StateShapePrepared(before.spec, groupPaint, styles[0], presentation, before.warnings, styles.toArray(),
                facets.toArray(), rough: rough.toArray(), textElements: textElements.toArray(), titleParent: titleParent))
    }
    let edges = Array<StateLayoutEdge>(
        plan.edges.size,
        {
            i =>
                let edge = plan.edges[i]
                let group = edgeGroups[i].getOrThrow()
                let parent = MermaidSvgPaintWork("").resolvePaint(plan.resolver, group,
                    edge.textParent.getOrDefault({=> edge.label.style}), inherited: rootStyle)
                let attrs = HashMap<String, String>();
                attrs["d"] = paths[i][0]
                attrs["transform"] = pathMatrices[i].css()
                attrs["fill"] = "none"
                attrs["stroke"] = if (edge.source.note.isSome()) {
                    paints.border
                } else {
                    paints.line
                }
                attrs["stroke-width"] = "1"
                if (let Some(dashes) <- paths[i][2]) {
                    attrs["stroke-dasharray"] = dashes
                }
                let path = MermaidStyleElement("path", classes: ["state-transition"], attributes: attrs, parent: group,
                    index: 1, count: 3)
                let presentation = HashMap<String, String>();
                presentation["fill"] = "none"
                presentation["stroke"] = if (edge.source.note.isSome()) {
                    paints.border
                } else {
                    paints.line
                }
                presentation["stroke-width"] = "1"
                if (let Some(dashes) <- paths[i][2]) {
                    presentation["stroke-dasharray"] = dashes
                }
                let style = MermaidSvgPaintWork("").resolvePaint(plan.resolver, path, edge.style, inherited: parent,
                    presentation: presentation)
                collect(style)
                let background = MermaidStyleElement("rect", classes: ["state-edge-label-bg"], parent: group,
                    previousSibling: path, index: 2, count: 3)
                let labelElement = MermaidStyleElement("text", classes: edge.label.element.classes,
                    attributes: edge.label.element.attributes, parent: group, previousSibling: background, index: 3,
                    count: 3)
                StateLayoutEdge(edge.source, edge.graph,
                    StateLayoutLabel(edge.label.prepared, labelElement, edge.label.style, edge.label.sourceSpan), group,
                    style, textParent: parent)
        }
    )
    let beforeTitle = previous
    let title = plan.title.map(
        {
            label =>
                let old = label.element
                let element = MermaidStyleElement(old.tag, id: old.id, classes: old.classes, attributes: old.attributes,
                    parent: root, previousSibling: beforeTitle, index: old.index, count: old.count)
                StateLayoutLabel(label.prepared, element, label.style, label.sourceSpan)
        }
    )
    return StateLayoutPlan(plan.data, plan.nodes, edges, plan.geometry, root, rootStyle, plan.resolver, plan.identity,
        title, plan.paintBounds, GraphPoint(bounds.x + bounds.width / 2.0, plan.titleOrigin.y), warnings.toArray(),
        paints, physical.toArray(), plan.origins, loops: plan.loops)
}
