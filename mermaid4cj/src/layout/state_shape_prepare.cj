package mermaid4cj.layout

import std.collection.{ArrayList, HashMap}
import mermaid4cj.core.*

// Family-local preparation joins actual SVG primitives with the single Core
// cascade. It never parses source/CSS or retains a second semantic graph.
protected class StateShapePrepared {
    protected StateShapePrepared(protected let spec: StateShapeSpec, protected let group: MermaidComputedStyle,
        protected let shape: MermaidComputedStyle, protected let presentation: HashMap<String, String>,
        protected let warnings: Array<String>, protected let partStyles: Array<MermaidComputedStyle>,
        protected let partElements: Array<MermaidStyleElement>, protected let rough!: Array<StateRoughPartFrame> = [],
        protected let textElements!: Array<MermaidStyleElement> = [],
        protected let titleParent!: ?MermaidComputedStyle = None<MermaidComputedStyle>) {}
}

protected func stateShapePresentation(kind: StateLayoutKind, theme: ThemePaints, radius: Float64,
    sketched!: Bool = false, neo!: Bool = false, part!: Int64 = 0): HashMap<String, String> {
    let values = HashMap<String, String>()
    values["fill"] = match (kind) {
        case StateLayoutKind.Start | StateLayoutKind.Fork | StateLayoutKind.Join => theme.line
        case StateLayoutKind.End => theme.background
        case StateLayoutKind.Note => theme.background
        case StateLayoutKind.Composite =>
            if (neo) {
                theme.surface
            } else {
                theme.surfaceAlt
            }
        case _ => theme.surface
    }
    values["stroke"] = match (kind) {
        case StateLayoutKind.Start | StateLayoutKind.Fork | StateLayoutKind.Join => "none"
        case StateLayoutKind.End => theme.line
        case _ => theme.border
    }
    values["stroke-width"] = "1"
    if (sketched) {
        values["stroke-width"] = if (kind == StateLayoutKind.Start) {
            "1"
        } else if (kind == StateLayoutKind.End) {
            "2"
        } else {
            "1.3"
        }
        if (kind == StateLayoutKind.Start || kind == StateLayoutKind.Fork || kind == StateLayoutKind.Join) {
            values["stroke"] = theme.line
        }
    }
    if (kind == StateLayoutKind.End && part == 1) {
        values["fill"] = theme.line
        values["stroke"] = if (sketched) {
            theme.line
        } else {
            "none"
        }
    }
    if (kind == StateLayoutKind.Note && part == 1) {
        values["fill"] = "none"
    }
    if (kind == StateLayoutKind.Composite) {
        values["fill-opacity"] = if (neo) {
            "1"
        } else {
            "0.5"
        }
    }
    if (kind != StateLayoutKind.Start && kind != StateLayoutKind.End && kind != StateLayoutKind.Choice && kind != StateLayoutKind
        .Note) {
        values["rx"] = mermaidJsNumberString(if (kind == StateLayoutKind.Fork || kind == StateLayoutKind.Join) {
            2.0
        } else {
            radius
        })
        values["ry"] = "auto"
    }
    return values
}

protected func stateShapePrepare(kind: StateLayoutKind, width: Float64, height: Float64,
    groupStyle: MermaidComputedStyle, shapeStyle: MermaidComputedStyle, presentation: HashMap<String, String>,
    labelBoxes: Array<GraphNodeBox>, rootSize: Float64, context: MermaidSourceContext, endInner: Float64,
    endOuter: Float64, radius: Float64, work: MermaidSvgPaintWork, resolver: MermaidStyleResolver,
    facet: MermaidStyleElement, paints: ThemePaints,
    roughBoxes!: (StateShapeSpec) -> Array<(GraphNodeBox, GraphNodeBox)> = {_ => []}, sketched!: Bool = false): StateShapePrepared {
    if (kind == StateLayoutKind.Region || kind == StateLayoutKind.NoteGroup) {
        return StateShapePrepared(StateShapeSpec(kind, width, height, MermaidAffineTransform(), [], [], sketched: false),
            groupStyle, shapeStyle, presentation, [], [], [])
    }
    let warnings = ArrayList<String>()
    let parts = ArrayList<StateShapePart>()
    let styles = ArrayList<MermaidComputedStyle>();
    styles.add(shapeStyle)
    let elements = ArrayList<MermaidStyleElement>();
    elements.add(facet)
    if (sketched) {
        let prepared = statePrepareRoughParts(kind, width, height, radius, endInner, endOuter, groupStyle, shapeStyle,
            facet, presentation, work, resolver, paints, rootSize, context, roughBoxes)
        let provisional = StateShapeSpec(kind, width, height, MermaidAffineTransform(), prepared[0], labelBoxes,
            sketched: true)
        let ink = stateShapeNominalInk(provisional)
        let actual = roughBoxes(provisional)
        var left = Float64.Inf;
        var top = Float64.Inf;
        var right = -Float64.Inf
        var bottom = -Float64.Inf
        for (pair in actual) {
            for (box in [pair[0], pair[1]]) {
                left = min(left, box.x)
                top = min(top, box.y)
                right = max(right, box.x + box.width)
                bottom = max(bottom, box.y + box.height)
            }
        }
        for (box in labelBoxes) {
            left = min(left, box.x)
            top = min(top, box.y)
            right = max(right, box.x + box.width)
            bottom = max(bottom, box.y + box.height)
        }
        let transformed = mermaidSvgShapeTransform(groupStyle, (left, top, right - left, bottom - top), rootSize,
            strokeBox: (ink.x, ink.y, ink.width, ink.height), context: context)
        for (message in prepared[4]) {
            warnings.add(message)
        };
        for (message in transformed[1]) {
            warnings.add(message)
        }
        return StateShapePrepared(
            StateShapeSpec(kind, width, height, transformed[0], prepared[0], labelBoxes, sketched: true), groupStyle,
            shapeStyle, presentation, warnings.toArray(), prepared[1], prepared[2], rough: prepared[3])
    }
    let strokeValue = mermaidSvgStrokeWidth(shapeStyle, if (sketched) {
        1.3
    } else {
        1.0
    }, rootSize, context: context)
    for (message in strokeValue[1]) {
        warnings.add(message)
    }
    let stroke = if (shapeStyle.properties.get("stroke-ink-enabled") == Some("0")) {
        0.0
    } else {
        strokeValue[0]
    }
    let filled = true
    let body: StateShapeBody = match (kind) {
        case StateLayoutKind.Start | StateLayoutKind.End =>
            let natural = MermaidSvgCircleGeometry(width / 2.0, height / 2.0, if (kind == StateLayoutKind.End) {
                endOuter
            } else {
                min(width, height) / 2.0
            })
            let value = mermaidSvgCircleGeometry(shapeStyle, natural, rootSize, context: context)
            for (w in value[1]) {
                warnings.add(w)
            }
            StateShapeBody.Circle(value[0])
        case StateLayoutKind.Choice => StateShapeBody.Polygon(
            [GraphPoint(width / 2.0, 0.0), GraphPoint(width, height / 2.0), GraphPoint(width / 2.0, height),
                GraphPoint(0.0, height / 2.0)], true)
        case StateLayoutKind.Note =>
            let fold = min(8.0, min(width / 2.0, height / 2.0))
            StateShapeBody.Polygon(
                [GraphPoint(0.0, 0.0), GraphPoint(width - fold, 0.0), GraphPoint(width, fold), GraphPoint(width, height),
                    GraphPoint(0.0, height)], true)
        case _ =>
            let value = mermaidSvgRectGeometry(shapeStyle, MermaidSvgRectGeometry(0.0, 0.0, width, height, 0.0, 0.0),
                rootSize, context: context)
            for (w in value[1]) {
                warnings.add(w)
            }
            StateShapeBody.Rectangle(value[0])
    }
    let box = stateShapeLocalBox(body)
    let fillBox = (box.x, box.y, box.width, box.height)
    let strokeBox = (box.x - stroke / 2.0, box.y - stroke / 2.0, box.width + stroke, box.height + stroke)
    let transformed = mermaidSvgShapeTransform(shapeStyle, fillBox, rootSize, strokeBox: strokeBox, context: context)
    for (w in transformed[1]) {
        warnings.add(w)
    }
    parts.add(StateShapePart(body, transformed[0], stroke, filled))
    if (kind == StateLayoutKind.End || kind == StateLayoutKind.Note) {
        let tag = if (kind == StateLayoutKind.End) {
            "circle"
        } else {
            "path"
        }
        let secondary = MermaidStyleElement(tag, classes: [if (kind == StateLayoutKind.End) {
            "state-end-inner"
        } else {
            "state-note-fold"
        }], parent: facet.parent, previousSibling: facet, index: facet.index + 1, count: facet.count,
            pendingAttributes: ["cx", "cy", "r", "d", "transform"])
        let secondaryInput = stateShapePresentation(kind, paints, 0.0, sketched: sketched, part: 1)
        let secondaryStyle = work.resolveGeometry(resolver, secondary, inherited: groupStyle,
            presentation: secondaryInput)
        styles.add(secondaryStyle);
        elements.add(secondary)
        let strokeResult = mermaidSvgStrokeWidth(secondaryStyle, if (sketched) {
            2.0
        } else {
            1.0
        }, rootSize, context: context)
        for (message in strokeResult[1]) {
            warnings.add(message)
        }
        let secondaryStroke = if (secondaryStyle.properties.get("stroke-ink-enabled") == Some("0")) {
            0.0
        } else {
            strokeResult[0]
        }
        let secondaryBody = if (kind == StateLayoutKind.End) {
            let center = match (body) {
                case StateShapeBody.Circle(c) => (c.cx, c.cy);
                case _ => (width / 2.0, height / 2.0)
            }
            let value = mermaidSvgCircleGeometry(secondaryStyle, MermaidSvgCircleGeometry(center[0], center[1], endInner),
                rootSize, context: context)
            for (message in value[1]) {
                warnings.add(message)
            }
            StateShapeBody.Circle(value[0])
        } else {
            let fold = min(8.0, min(width / 2.0, height / 2.0))
            StateShapeBody.Polygon([GraphPoint(width - fold, 0.0), GraphPoint(width - fold, fold),
                GraphPoint(width, fold)], false)
        }
        let box = stateShapeLocalBox(secondaryBody)
        let transform = mermaidSvgShapeTransform(secondaryStyle, (box.x, box.y, box.width, box.height), rootSize,
            strokeBox: (box.x - secondaryStroke / 2.0, box.y - secondaryStroke / 2.0, box.width + secondaryStroke,
                box.height + secondaryStroke), context: context)
        for (message in transform[1]) {
            warnings.add(message)
        }
        parts.add(StateShapePart(secondaryBody, transform[0], secondaryStroke, kind == StateLayoutKind.End))
    }
    let physicalParts = parts.toArray()
    let anchor = stateShapeLabelAnchor(kind, width, height, physicalParts)
    let dx = anchor.x - width / 2.0
    let dy = anchor.y - height / 2.0
    let labels = if (dx == 0.0 && dy == 0.0) {
        labelBoxes
    } else {
        Array<GraphNodeBox>(labelBoxes.size, {
            i =>
                let box = labelBoxes[i]
                GraphNodeBox(box.x + dx, box.y + dy, box.width, box.height)
        })
    }
    let provisional = StateShapeSpec(kind, width, height, MermaidAffineTransform(), physicalParts, labels,
        sketched: sketched)
    let ink = stateShapeNominalInk(provisional)
    let groupTransform = mermaidSvgShapeTransform(groupStyle, (ink.x, ink.y, ink.width, ink.height), rootSize,
        strokeBox: (ink.x, ink.y, ink.width, ink.height), context: context)
    for (w in groupTransform[1]) {
        warnings.add(w)
    }
    return StateShapePrepared(
        StateShapeSpec(kind, width, height, groupTransform[0], physicalParts, labels, sketched: sketched),
        groupStyle, shapeStyle, presentation, warnings.toArray(), styles.toArray(), elements.toArray())
}

protected func stateLayoutFinalFacet(original: MermaidStyleElement, attributes: HashMap<String, String>,
    parent!: ?MermaidStyleElement = None<MermaidStyleElement>): MermaidStyleElement {
    return MermaidStyleElement(original.tag, id: original.id, classes: original.classes, attributes: attributes,
        parent: if (parent.isSome()) {
            parent
        } else {
            original.parent
        }, previousSibling: original.previousSibling, index: original.index, count: original.count)
}

protected func stateShapeGeometryAttributes(values: HashMap<String, String>, body: StateShapeBody, origin: GraphPoint): Unit {
    match (body) {
        case StateShapeBody.Rectangle(r) =>
            values["x"] = mermaidJsNumberString(origin.x + r.x)
            values["y"] = mermaidJsNumberString(origin.y + r.y)
            values["width"] = mermaidJsNumberString(r.width)
            values["height"] = mermaidJsNumberString(r.height)
            values["rx"] = mermaidJsNumberString(r.rx)
            values["ry"] = mermaidJsNumberString(r.ry)
        case StateShapeBody.Circle(c) =>
            values["cx"] = mermaidJsNumberString(origin.x + c.cx)
            values["cy"] = mermaidJsNumberString(origin.y + c.cy)
            values["r"] = mermaidJsNumberString(c.radius)
        case StateShapeBody.Polygon(points, _) =>
            let value = StringBuilder()
            for (p in points) {
                value.append(mermaidJsNumberString(origin.x + p.x) + "," + mermaidJsNumberString(origin.y + p.y) + " ")
            }
            values["points"] = value.toString()
    }
}
