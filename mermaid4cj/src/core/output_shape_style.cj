package mermaid4cj.core

import std.collection.{HashMap, ArrayList}
import std.math.{abs, sqrt}

// Request-local compiled author input. The single CSS reader/resolver remains
// the only token, cascade, unit, variable and selector implementation. Families
// materialize their own shape/line/text targets before constructing this work.
// Work must not be retained in measured-label or graph geometry memo entries.
protected class MermaidSvgPaintWork {
    private let declarations: Array<MermaidCssDeclaration>

    protected MermaidSvgPaintWork(inlineStyle: String,
        declaredInputs!: ?Array<(String, ?MermaidSourceSpan)> = None<Array<(String, ?MermaidSourceSpan)>>) {
        declarations = if (let Some(inputs) <- declaredInputs) {
            mermaidStyleDeclaredInline(inputs)
        } else {
            mermaidStyleInlineDeclarations(inlineStyle)
        }
    }

    internal init(parsed: Array<MermaidCssDeclaration>) {
        declarations = parsed.clone()
    }

    protected func resolveGeometry(resolver: MermaidStyleResolver, element: MermaidStyleElement,
        inherited!: ?MermaidComputedStyle = None<MermaidComputedStyle>,
        presentation!: HashMap<String, String> = HashMap<String, String>(),
        span!: ?MermaidSourceSpan = None<MermaidSourceSpan>,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None<HashMap<String, Array<MermaidConfigDeclaration>>>): MermaidComputedStyle {
        return resolver.resolveGeometryCompiled(element, inherited, declarations, presentation, span,
            presentationDeclarations: presentationDeclarations)
    }

    // Parent is the current final physical parent; frozen is this element's
    // pre-layout geometry. They are deliberately independent cascade inputs.
    protected func resolvePaint(resolver: MermaidStyleResolver, element: MermaidStyleElement,
        frozen: MermaidComputedStyle, inherited!: ?MermaidComputedStyle = None<MermaidComputedStyle>,
        presentation!: HashMap<String, String> = HashMap<String, String>(),
        span!: ?MermaidSourceSpan = None<MermaidSourceSpan>,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None<HashMap<String, Array<MermaidConfigDeclaration>>>): MermaidComputedStyle {
        return resolver.resolveCompiled(element, inherited, declarations, presentation, span, geometry: frozen,
            presentationDeclarations: presentationDeclarations)
    }
    protected func prepareLabel(source: String, profile: MermaidLabelProfile, element: MermaidStyleElement,
        resolver: MermaidStyleResolver, measurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer(),
        inherited!: ?MermaidComputedStyle = None<MermaidComputedStyle>, availableWidth!: ?Float64 = None<Float64>,
        fontRevision!: String = "", span!: ?MermaidSourceSpan = None<MermaidSourceSpan>,
        reuseGeometry!: ?MermaidMeasuredLabel = None<MermaidMeasuredLabel>,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None<HashMap<String, Array<MermaidConfigDeclaration>>>): MermaidPreparedLabel {
        let capture = ArrayList<MermaidStyledPaintWork>()
        let geometry = mermaidMeasureStyledLabel(source, profile, element, resolver, measurer, inherited, availableWidth,
            fontRevision, span, reuseGeometry, capture: capture, presentationDeclarations: presentationDeclarations,
            compiledInline: declarations)
        return MermaidPreparedLabel(geometry, capture[0])
    }
}

// Only the geometry grammar consumed by the current SVG primitives. The main
// cascade calls this before selecting a winning author declaration; returning
// false there preserves the lower valid declaration instead of losing it here.
internal func mermaidSvgGeometrySpecified(name: String, value: String): ?Bool {
    let keyword = mermaidCssKeyword(value).getOrDefault({=> ""})
    if (name == "transform") {
        return keyword == "none" || mermaidCssTransform(value, width: 1.0, height: 1.0).isSome()
    }
    if (name == "transform-origin") {
        return mermaidCssTransformOrigin(value, width: 1.0, height: 1.0).isSome()
    }
    if (name == "transform-box") {
        return ["content-box", "border-box", "fill-box", "stroke-box", "view-box"].contains(keyword)
    }
    let positive = ["width", "height", "r", "rx", "ry", "stroke-width"].contains(name)
    let position = ["x", "y", "cx", "cy", "dx", "dy"].contains(name)
    if (!positive && !position) {
        return None<Bool>
    }
    if (keyword == "auto") {
        return ["width", "height", "rx", "ry"].contains(name)
    }
    if (let Some(q) <- MermaidCssTokenLengthReader(value, 16.0, 16.0, 1.0).read()) {
        return (q.dimension == 0 || q.dimension == 1) && (position || q.value >= 0.0 || mermaidStyleIsMath(value))
    }
    return false
}

protected class MermaidSvgRectGeometry {
    protected MermaidSvgRectGeometry(protected let x: Float64, protected let y: Float64, protected let width: Float64,
        protected let height: Float64, protected let rx: Float64, protected let ry: Float64) {}
}

protected class MermaidSvgCircleGeometry {
    protected MermaidSvgCircleGeometry(protected let cx: Float64, protected let cy: Float64,
        protected let radius: Float64) {}
}

private class MermaidSvgGeometryReader {
    let style: MermaidComputedStyle
    let rootSize: Float64
    let context: ?MermaidSourceContext
    let diagnostics = ArrayList<String>()
    MermaidSvgGeometryReader(style: MermaidComputedStyle, rootSize: Float64, context: ?MermaidSourceContext) {
        this.style = style
        this.rootSize = rootSize
        this.context = context
    }
    func warning(property: String, message: String): Unit {
        let code = "style.shape-geometry"
        if (let Some(span) <- style.propertySourceSpan(property)) {
            if (let Some(ctx) <- context) {
                let diagnostic = MermaidDiagnostic(code, message, span, MermaidDiagnosticSeverity.Warning)
                for (text in ctx.withDiagnostics([diagnostic]).formattedDiagnostics([])) {
                    if (text.startsWith("warning " + code + " ")) {
                        diagnostics.add(text)
                    }
                }
                return
            }
        }
        diagnostics.add("warning " + code + ": " + message)
    }
    func length(name: String, natural: Float64, reference: ?Float64, nonnegative!: Bool = false): Float64 {
        if (let Some(raw) <- style.properties.get(name)) {
            if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "auto") {
                if (name == "width" || name == "height") {
                    return 0.0
                }
                return natural
            }
            if (let Some(value) <- style.length(name, parentFontSize: style.font.size, rootFontSize: rootSize,
                percentBase: reference)) {
                if (!value.isNaN() && !value.isInf()) {
                    return if (nonnegative) {
                        max(0.0, value)
                    } else {
                        value
                    }
                }
            }
            warning(name,
                "Shape " + name +
                    " needs finite length and explicit percentage reference facts; retained the measured geometry")
        }
        return natural
    }
}

// viewport is the actual SVG reference box, not availableWidth or guessed
// content dimensions. Absent facts keep dependent lengths explicitly deferred.
protected func mermaidSvgRectGeometry(style: MermaidComputedStyle, natural: MermaidSvgRectGeometry,
    rootFontSize: Float64,
    viewport!: ?(Float64, Float64, Float64, Float64) = None<(Float64, Float64, Float64, Float64)>,
    context!: ?MermaidSourceContext = None<MermaidSourceContext>): (MermaidSvgRectGeometry, Array<String>) {
    let reader = MermaidSvgGeometryReader(style, rootFontSize, context)
    let vw = viewport.map({v => v[2]});
    let vh = viewport.map({v => v[3]})
    let x = reader.length("x", natural.x, vw);
    let y = reader.length("y", natural.y, vh)
    let w = reader.length("width", natural.width, vw, nonnegative: true)
    let h = reader.length("height", natural.height, vh, nonnegative: true)
    let values = style.properties
    let ax = values.get("rx").map({v => mermaidCssKeyword(v).getOrDefault({=> ""}) == "auto"}).getOrDefault({=> false})
    let ay = values.get("ry").map({v => mermaidCssKeyword(v).getOrDefault({=> ""}) == "auto"}).getOrDefault({=> false})
    let rawX = reader.length("rx", natural.rx, vw, nonnegative: true)
    let rawY = reader.length("ry", natural.ry, vh, nonnegative: true)
    let rx = if (ax && ay) {
        0.0
    } else if (ax) {
        rawY
    } else {
        rawX
    }
    let ry = if (ax && ay) {
        0.0
    } else if (ay) {
        rawX
    } else {
        rawY
    }
    return (MermaidSvgRectGeometry(x, y, w, h, min(rx, w / 2.0), min(ry, h / 2.0)), reader.diagnostics.toArray())
}

private func mermaidSvgNormalizedDiagonal(width: Float64, height: Float64): Float64 {
    let scale = max(abs(width), abs(height))
    if (scale == 0.0) {
        return 0.0
    }
    let x = width / scale;
    let y = height / scale
    return scale * sqrt((x * x + y * y) / 2.0)
}

protected func mermaidSvgStrokeWidth(style: MermaidComputedStyle, natural: Float64, rootFontSize: Float64,
    viewport!: ?(Float64, Float64, Float64, Float64) = None<(Float64, Float64, Float64, Float64)>,
    context!: ?MermaidSourceContext = None<MermaidSourceContext>): (Float64, Array<String>) {
    let reader = MermaidSvgGeometryReader(style, rootFontSize, context)
    let reference = viewport.map({v => mermaidSvgNormalizedDiagonal(v[2], v[3])})
    return (reader.length("stroke-width", natural, reference, nonnegative: true), reader.diagnostics.toArray())
}

protected func mermaidSvgCircleGeometry(style: MermaidComputedStyle, natural: MermaidSvgCircleGeometry,
    rootFontSize: Float64,
    viewport!: ?(Float64, Float64, Float64, Float64) = None<(Float64, Float64, Float64, Float64)>,
    context!: ?MermaidSourceContext = None<MermaidSourceContext>): (MermaidSvgCircleGeometry, Array<String>) {
    let reader = MermaidSvgGeometryReader(style, rootFontSize, context)
    let vw = viewport.map({v => v[2]});
    let vh = viewport.map({v => v[3]})
    let diagonal = viewport.map({v => mermaidSvgNormalizedDiagonal(v[2], v[3])})
    return (MermaidSvgCircleGeometry(reader.length("cx", natural.cx, vw), reader.length("cy", natural.cy, vh),
            reader.length("r", natural.radius, diagonal, nonnegative: true)), reader.diagnostics.toArray())
}

protected func mermaidSvgShapeTransform(style: MermaidComputedStyle, fillBox: (Float64, Float64, Float64, Float64),
    rootFontSize: Float64,
    viewport!: ?(Float64, Float64, Float64, Float64) = None<(Float64, Float64, Float64, Float64)>,
    strokeBox!: ?(Float64, Float64, Float64, Float64) = None<(Float64, Float64, Float64, Float64)>,
    context!: ?MermaidSourceContext = None<MermaidSourceContext>): (MermaidAffineTransform, Array<String>) {
    let reader = MermaidSvgGeometryReader(style, rootFontSize, context)
    let values = style.properties;
    let raw = values.get("transform").getOrDefault({=> "none"})
    if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "none") {
        return (MermaidAffineTransform(), [])
    }
    let box = values.get("transform-box").getOrDefault({=> "view-box"})
    let reference = if (box == "stroke-box" || box == "border-box") {
        strokeBox
    } else if (box == "fill-box" || box == "content-box") {
        Some(fillBox)
    } else {
        viewport
    }
    let width = reference.map({v => v[2]});
    let height = reference.map({v => v[3]})
    let matrix = mermaidCssTransform(raw, fontSize: style.font.size, width: width, height: height)
    let origin = mermaidCssTransformOrigin(values.get("transform-origin").getOrDefault({=> "0px 0px"}),
        fontSize: style.font.size, width: width, height: height)
    if (matrix.isNone() || origin.isNone()) {
        reader.warning("transform",
            "Shape transform requires valid2D syntax and an explicit reference box for percentages; retained untransformed ink")
        return (MermaidAffineTransform(), reader.diagnostics.toArray())
    }
    let offset = reference.map({v => (v[0], v[1])}).getOrDefault({=> (0.0, 0.0)})
    let ox = origin.getOrThrow()[0] + offset[0];
    let oy = origin.getOrThrow()[1] + offset[1]
    let composed = MermaidAffineTransform(e: ox, f: oy)
        .then(matrix.getOrThrow())
        .then(MermaidAffineTransform(e: -ox, f: -oy))
    let maximum = max(max(abs(composed.a), abs(composed.b)), max(abs(composed.c), abs(composed.d)))
    let determinant = if (maximum == 0.0) {
        0.0
    } else {
        (composed.a / maximum) * (composed.d / maximum) - (composed.b / maximum) * (composed.c / maximum)
    }
    if (determinant == 0.0) {
        reader.warning("transform",
            "Singular2D transform collapses the shape; edge attachments use the actual collapsed boundary")
    }
    return (composed, reader.diagnostics.toArray())
}

// Normalized inverse ray avoids constructing a potentially overflowing inverse
// matrix. The actual07 clip is performed in a unit primitive box by the family.
protected func mermaidSvgShapeInverseRay(matrix: MermaidAffineTransform, width: Float64, height: Float64, dx: Float64,
    dy: Float64): ?(Float64, Float64) {
    let a = matrix.a * width;
    let b = matrix.b * width;
    let c = matrix.c * height;
    let d = matrix.d * height
    let scale = max(max(abs(a), abs(b)), max(abs(c), abs(d)))
    if (scale == 0.0 || scale.isNaN() || scale.isInf()) {
        return None<(Float64, Float64)>
    }
    let an = a / scale;
    let bn = b / scale;
    let cn = c / scale;
    let dn = d / scale
    let determinant = an * dn - bn * cn
    if (determinant == 0.0) {
        return None<(Float64, Float64)>
    }
    let magnitude = max(abs(dx), abs(dy));
    let qx = if (magnitude == 0.0) {
        1.0
    } else {
        dx / magnitude
    };
    let qy = if (magnitude == 0.0) {
        0.0
    } else {
        dy / magnitude
    }
    let sign = if (determinant < 0.0) {
        -1.0
    } else {
        1.0
    }
    let ux = (dn * qx - cn * qy) * sign;
    let uy = (-bn * qx + an * qy) * sign;
    let norm = max(abs(ux), abs(uy))
    if (norm == 0.0 || norm.isNaN() || norm.isInf()) {
        return None<(Float64, Float64)>
    }
    return (ux / norm, uy / norm)
}

// Materialize only computed paint and custom-property facts. Geometry is emitted
// from the family's frozen numeric primitives, not parsed a second time here.
protected func mermaidSvgPaintCss(style: MermaidComputedStyle, fallbackFill: String,
    overrides!: HashMap<String, String> = HashMap<String, String>()): String {
    let properties = style.properties
    for ((name, value) in overrides) {
        properties[name] = value
    }
    let output = MermaidComputedStyle(style.font, properties)
    let out = StringBuilder(mermaidStyledSvgCss(output, fallbackFill))
    for ((name, value) in style.properties) {
        if (name.startsWith("--")) {
            out.append(mermaidCssIdentifier(name) + ":" + mermaidCssColorText(value) + ";")
        }
    }
    return out.toString()
}
