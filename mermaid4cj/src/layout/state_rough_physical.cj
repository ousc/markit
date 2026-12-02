package mermaid4cj.layout

import std.collection.{ArrayList, HashMap}
import mermaid4cj.core.*

// Only request-owned actual g/path facets and computed values. Pure Rough ops
// and boxes cross the package boundary via the family callback, never source,
// style work or a persisted replacement scene.
protected class StateRoughPartFrame {
    protected StateRoughPartFrame(protected let groupElement: MermaidStyleElement,
        protected let groupStyle: MermaidComputedStyle, protected let fillElement: MermaidStyleElement,
        protected let fillStyle: MermaidComputedStyle, protected let outlineElement: MermaidStyleElement,
        protected let outlineStyle: MermaidComputedStyle, protected let groupMatrix: MermaidAffineTransform,
        protected let fillMatrix: MermaidAffineTransform, protected let outlineMatrix: MermaidAffineTransform,
        protected let fillBox: GraphNodeBox, protected let outlineBox: GraphNodeBox, protected let solid: Bool) {}
}

private func stateRoughUnion(a: GraphNodeBox, b: GraphNodeBox): GraphNodeBox {
    let left = min(a.x, b.x);
    let top = min(a.y, b.y)
    return GraphNodeBox(left, top, max(a.x + a.width, b.x + b.width) - left, max(a.y + a.height, b.y + b.height) - top)
}

protected func stateRoughPresentations(logical: MermaidComputedStyle, kind: StateLayoutKind, solid: Bool,
    fallbackFill!: String = "none"): (HashMap<String, String>, HashMap<String, String>) {
    let fill = HashMap<String, String>();
    let outline = HashMap<String, String>()
    let color = logical.properties.get("fill").getOrDefault({=> fallbackFill})
    fill["fill"] = if (solid) {
        color
    } else {
        "none"
    };
    fill["stroke"] = if (solid) {
        "none"
    } else {
        color
    }
    fill["stroke-width"] = if (solid) {
        "0"
    } else if (kind == StateLayoutKind.Composite) {
        "3"
    } else {
        "1.5"
    }
    outline["fill"] = "none"
    outline["stroke"] = logical.properties.get("stroke").getOrDefault({=> "none"})
    outline["stroke-width"] = logical.properties.get("stroke-width").getOrDefault({=> "1.3"})
    return (fill, outline)
}

protected func statePrepareRoughParts(kind: StateLayoutKind, width: Float64, height: Float64, radius: Float64,
    endInner: Float64, endOuter: Float64, groupStyle: MermaidComputedStyle, firstStyle: MermaidComputedStyle,
    firstFacet: MermaidStyleElement, presentation: HashMap<String, String>, work: MermaidSvgPaintWork,
    resolver: MermaidStyleResolver, paints: ThemePaints, rootSize: Float64, context: MermaidSourceContext,
    boxes: (StateShapeSpec) -> Array<(GraphNodeBox, GraphNodeBox)>): (Array<StateShapePart>, Array<MermaidComputedStyle>,
    Array<MermaidStyleElement>, Array<StateRoughPartFrame>, Array<String>) {
    let bodies = ArrayList<StateShapeBody>()
    match (kind) {
        case StateLayoutKind.Start => bodies.add(
            StateShapeBody.Circle(MermaidSvgCircleGeometry(width / 2.0, height / 2.0, min(width, height) / 2.0)))
        case StateLayoutKind.End =>
            bodies.add(StateShapeBody.Circle(MermaidSvgCircleGeometry(width / 2.0, height / 2.0, endOuter)))
            bodies.add(StateShapeBody.Circle(MermaidSvgCircleGeometry(width / 2.0, height / 2.0, endInner)))
        case StateLayoutKind.Choice => bodies.add(
            StateShapeBody.Polygon(
                [GraphPoint(width / 2.0, 0.0), GraphPoint(width, height / 2.0), GraphPoint(width / 2.0, height),
                    GraphPoint(0.0, height / 2.0)], true))
        case StateLayoutKind.Note =>
            let fold = min(8.0, min(width / 2.0, height / 2.0))
            bodies.add(
                StateShapeBody.Polygon(
                    [GraphPoint(0.0, 0.0), GraphPoint(width - fold, 0.0), GraphPoint(width, fold),
                        GraphPoint(width, height), GraphPoint(0.0, height)], true))
            bodies.add(
                StateShapeBody.Polygon(
                    [GraphPoint(width - fold, 0.0), GraphPoint(width - fold, fold), GraphPoint(width, fold)], false))
        case _ =>
            let r = if (kind == StateLayoutKind.Fork || kind == StateLayoutKind.Join) {
                2.0
            } else {
                radius
            }
            bodies.add(
                StateShapeBody.Rectangle(
                    MermaidSvgRectGeometry(0.0, 0.0, width, height, min(r, width / 2.0), min(r, height / 2.0))))
    }
    let styles = ArrayList<MermaidComputedStyle>();
    let elements = ArrayList<MermaidStyleElement>()
    let initial = ArrayList<StateShapePart>();
    let warnings = ArrayList<String>()
    for (i in 0..bodies.size) {
        let facet = if (i == 0) {
            firstFacet
        } else {
            MermaidStyleElement("g", classes: [if (kind == StateLayoutKind.End) {
                "state-end-inner"
            } else {
                "state-note-fold"
            }], parent: firstFacet.parent, previousSibling: firstFacet, index: firstFacet.index + 1,
                count: firstFacet.count, pendingAttributes: ["transform"])
        }
        let input = stateShapePresentation(kind, paints, radius, sketched: true, part: i)
        let style = if (i == 0) {
            firstStyle
        } else {
            work.resolveGeometry(resolver, facet, inherited: groupStyle, presentation: input)
        }
        let stroke = mermaidSvgStrokeWidth(style,
            if (kind == StateLayoutKind.End) {
                2.0
            } else if (kind == StateLayoutKind.Start) {
                1.0
            } else {
                1.3
            }, rootSize, context: context)
        for (message in stroke[1]) {
            warnings.add(message)
        }
        styles.add(style);
        elements.add(facet)
        initial.add(StateShapePart(bodies[i], MermaidAffineTransform(), stroke[0], true))
    }
    let raw = boxes(StateShapeSpec(kind, width, height, MermaidAffineTransform(), initial.toArray(), [], sketched: true))
    if (raw.size != bodies.size) {
        throw IllegalArgumentException("State hand-drawn layout requires its numeric Rough geometry provider")
    }
    let parts = ArrayList<StateShapePart>();
    let frames = ArrayList<StateRoughPartFrame>();
    let empty = MermaidSvgPaintWork("")
    for (i in 0..bodies.size) {
        let logical = styles[i];
        let facet = elements[i];
        let fillBox = raw[i][0];
        let outlineBox = raw[i][1]
        let stroke = initial[i].strokeWidth
        let solid = kind == StateLayoutKind.End && i == 1
        let input = stateShapePresentation(kind, paints, radius, sketched: true, part: i)
        let paintsForPaths = stateRoughPresentations(logical, kind, solid, fallbackFill: input["fill"])
        // Outline stroke is inherited in geometry preparation so the parent's
        // pending presence reservation survives. Final producer paint writes
        // its actual resolved value as the real child presentation.
        paintsForPaths[1].remove("stroke")
        let fill = MermaidStyleElement("path", classes: ["state-rough-fill"], attributes: paintsForPaths[0],
            parent: facet, index: 1, count: 2, pendingAttributes: ["d", "transform"])
        let outline = MermaidStyleElement("path", classes: ["state-rough-outline"], attributes: paintsForPaths[1],
            parent: facet, previousSibling: fill, index: 2, count: 2, pendingAttributes: ["d", "transform"])
        let fillStyle = empty.resolveGeometry(resolver, fill, inherited: logical, presentation: paintsForPaths[0])
        let outlineStyle = empty.resolveGeometry(resolver, outline, inherited: logical, presentation: paintsForPaths[1])
        let fillTransform = mermaidSvgShapeTransform(fillStyle, (fillBox.x, fillBox.y, fillBox.width, fillBox.height),
            rootSize, context: context)
        let outlineTransform = mermaidSvgShapeTransform(outlineStyle,
            (outlineBox.x, outlineBox.y, outlineBox.width, outlineBox.height), rootSize, context: context)
        for (message in fillTransform[1]) {
            warnings.add(message)
        };
        for (message in outlineTransform[1]) {
            warnings.add(message)
        }
        let outlineWidth = mermaidSvgStrokeWidth(outlineStyle, stroke, rootSize, context: context)
        let fillWidth = mermaidSvgStrokeWidth(fillStyle, if (solid) {
            0.0
        } else {
            1.5
        }, rootSize, context: context)
        for (message in outlineWidth[1]) {
            warnings.add(message)
        };
        for (message in fillWidth[1]) {
            warnings.add(message)
        }
        let childParts = Array<StateShapePart>(initial.size, {
            j => if (j == i) {
                StateShapePart(bodies[j], outlineTransform[0], outlineWidth[0], true, fillMatrix: fillTransform[0])
            } else {
                initial[j]
            }
        })
        let actualBoxes = boxes(StateShapeSpec(kind, width, height, MermaidAffineTransform(), childParts, [],
            sketched: true))
        let bounds = stateRoughUnion(actualBoxes[i][0], actualBoxes[i][1])
        let rootStroke = max(outlineWidth[0], fillWidth[0])
        let transformed = mermaidSvgShapeTransform(logical, (bounds.x, bounds.y, bounds.width, bounds.height), rootSize,
            strokeBox: (bounds.x - rootStroke / 2.0, bounds.y - rootStroke / 2.0, bounds.width + rootStroke,
                bounds.height + rootStroke), context: context)
        for (message in transformed[1]) {
            warnings.add(message)
        }
        parts.add(
            StateShapePart(bodies[i], transformed[0].then(outlineTransform[0]), outlineWidth[0], true,
                fillMatrix: transformed[0].then(fillTransform[0]), fillStrokeWidth: fillWidth[0],
                outlineVisible: logical.properties.get("display") != Some("none") &&
                    outlineStyle.properties.get("display") != Some("none"),
                fillVisible: logical.properties.get("display") != Some("none") && fillStyle.properties.get("display") !=
                    Some("none")))
        frames.add(
            StateRoughPartFrame(facet, logical, fill, fillStyle, outline, outlineStyle, transformed[0], fillTransform[0],
                outlineTransform[0], fillBox, outlineBox, solid))
    }
    return (parts.toArray(), styles.toArray(), elements.toArray(), frames.toArray(), warnings.toArray())
}

protected func stateFinalRoughFrame(before: StateRoughPartFrame, logicalElement: MermaidStyleElement,
    logical: MermaidComputedStyle, sources: (String, String), kind: StateLayoutKind, resolver: MermaidStyleResolver): StateRoughPartFrame {
    let inputs = stateRoughPresentations(logical, kind, before.solid)
    let fillAttrs = inputs[0].clone();
    fillAttrs["d"] = sources[0]
    fillAttrs["transform"] = before.fillMatrix.css()
    let outlineAttrs = inputs[1].clone();
    outlineAttrs["d"] = sources[1]
    outlineAttrs["transform"] = before.outlineMatrix.css()
    let fill = MermaidStyleElement("path", classes: before.fillElement.classes, attributes: fillAttrs,
        parent: logicalElement, index: 1, count: 2)
    let outline = MermaidStyleElement("path", classes: before.outlineElement.classes, attributes: outlineAttrs,
        parent: logicalElement, previousSibling: fill, index: 2, count: 2)
    let empty = MermaidSvgPaintWork("")
    let fillStyle = empty.resolvePaint(resolver, fill, before.fillStyle, inherited: logical, presentation: inputs[0])
    let outlineStyle = empty.resolvePaint(resolver, outline, before.outlineStyle, inherited: logical,
        presentation: inputs[1])
    return StateRoughPartFrame(logicalElement, logical, fill, fillStyle, outline, outlineStyle, before.groupMatrix,
        before.fillMatrix, before.outlineMatrix, before.fillBox, before.outlineBox, before.solid)
}
