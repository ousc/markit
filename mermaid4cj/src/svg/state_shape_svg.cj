package mermaid4cj.svg

import std.collection.HashMap
import mermaid4cj.core.*
import mermaid4cj.layout.{StateShapeBody, StateShapeSpec, StateShapePrepared, StateLayoutKind, GraphPoint}
import mermaid4cj.svg.xml.XmlWriter

private func stateShapeWorldMatrix(origin: GraphPoint, local: MermaidAffineTransform): MermaidAffineTransform {
    return MermaidAffineTransform(e: origin.x, f: origin.y)
        .then(local)
        .then(MermaidAffineTransform(e: -origin.x, f: -origin.y))
}

private func stateShapeSvgPath(body: StateShapeBody, origin: GraphPoint): MermaidCurvePath {
    let out = MermaidCurvePath()
    match (body) {
        case StateShapeBody.Polygon(points, closed) =>
            if (!points.isEmpty()) {
                out.move(GraphPoint(points[0].x + origin.x, points[0].y + origin.y))
                for (i in 1..points.size) {
                    out.line(GraphPoint(points[i].x + origin.x, points[i].y + origin.y))
                }
                if (closed) {
                    out.commands.add(MermaidCurveCommand.Close)
                }
            }
        case _ => ()
    }
    return out
}

internal func stateAppendShape(out: XmlWriter, prepared: StateShapePrepared, origin: GraphPoint,
    theme: ThemePaints, paintScope: SvgPaintScope, omitIdentity: Bool,
    rough!: ?Array<MermaidRoughDrawable> = None<Array<MermaidRoughDrawable>>): Unit {
    let spec = prepared.spec
    for (i in 0..spec.parts.size) {
        let part = spec.parts[i]
        let style = prepared.partStyles[i]
        let filled = style.properties.get("fill") != Some("none")
        let fill = style.properties.get("fill").getOrDefault({=> theme.surface})
        let stroke = style.properties.get("stroke").getOrDefault({=> theme.border})
        let partPaint = HashMap<String, String>()
        partPaint["fill"] = if (filled) {
            fill
        } else {
            "none"
        };
        partPaint["stroke"] = stroke
        let matrix = stateShapeWorldMatrix(origin, part.matrix)
        if (let Some(drawables) <- rough) {
            let drawable = drawables[i];
            let frame = prepared.rough[i]
            out.start("g")
            out.attribute("class", String.join(frame.groupElement.classes, delimiter: " "))
            appendSvgTransform(out, MermaidAffineTransform(e: origin.x, f: origin.y).then(frame.groupMatrix),
                omitIdentity)
            appendSvgElementPaint(out, compactSvgPaintCss(frame.groupStyle, fill, scope: paintScope,
                inheritedFont: prepared.group), omitIdentity, parentColor: prepared.group.readProperty("color"))
            for (child in 0..2) {
                let element = if (child == 0) {
                    frame.fillElement
                } else {
                    frame.outlineElement
                }
                let paint = if (child == 0) {
                    frame.fillStyle
                } else {
                    frame.outlineStyle
                }
                let path = if (child == 0) {
                    drawable.fill
                } else {
                    drawable.outline
                }
                let local = if (child == 0) {
                    frame.fillMatrix
                } else {
                    frame.outlineMatrix
                }
                out.start("path")
                out.attribute("class", String.join(element.classes, delimiter: " "))
                out.attribute("d", svgCoordinates(path.svg(), omitIdentity))
                appendSvgTransform(out, local, omitIdentity)
                appendSvgElementPaint(out, compactSvgPaintCss(paint, "none", scope: paintScope, leaf: true), omitIdentity,
                    existing: {name => if (["fill", "stroke", "stroke-width"].contains(name)) {
                        element.attributes.get(name)
                    } else { None<String> }}, parentColor: frame.groupStyle.readProperty("color"))
                for (name in ["fill", "stroke", "stroke-width"]) {
                    if (let Some(value) <- element.attributes.get(name)) {
                        out.attribute(name, value)
                    }
                }
                out.end()
            }
            out.end()
            continue
        }
        out.start(match (part.body) {
            case StateShapeBody.Rectangle(_) => "rect";
            case StateShapeBody.Circle(_) => "circle";
            case _ => "path"
        })
        out.attribute("class", String.join(prepared.partElements[i].classes, delimiter: " "))
        appendSvgElementPaint(out, compactSvgPaintCss(style, fill, scope: paintScope, leaf: true, overrides: partPaint),
            omitIdentity, existing: {name => partPaint.get(name)}, parentColor: prepared.group.readProperty("color"),
            inherited: {name => prepared.group.readProperty(name) ?? svgDefaultPaint(name)})
        appendSvgTransform(out, matrix, omitIdentity)
        let num = {value: Float64 => svgCoordinate(value, compact: omitIdentity)}
        match (part.body) {
            case StateShapeBody.Rectangle(r) =>
                out.attribute("x", num(origin.x + r.x))
                out.attribute("y", num(origin.y + r.y))
                out.attribute("width", num(r.width))
                out.attribute("height", num(r.height))
                out.attribute("rx", num(r.rx))
                out.attribute("ry", num(r.ry))
            case StateShapeBody.Circle(c) =>
                if (!omitIdentity || origin.x + c.cx != 0.0) {
                    out.attribute("cx", num(origin.x + c.cx))
                }
                if (!omitIdentity || origin.y + c.cy != 0.0) {
                    out.attribute("cy", num(origin.y + c.cy))
                }
                out.attribute("r", num(c.radius))
            case _ => out.attribute("d", svgCoordinates(stateShapeSvgPath(part.body, origin).svg(), omitIdentity))
        }
        out.attribute("fill", if (filled) {
            fill
        } else {
            "none"
        })
        if (!omitIdentity || (prepared.group.readProperty("stroke") ?? "none") != stroke) {
            out.attribute("stroke", stroke)
        }
        out.end()
    }
}
