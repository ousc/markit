package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}

internal func mermaidStyledCloneDeclarationFacts(input: ?HashMap<String, Array<MermaidConfigDeclaration>>): ?HashMap<String,
    Array<MermaidConfigDeclaration>> {
    if (let Some(values) <- input) {
        let result = HashMap<String, Array<MermaidConfigDeclaration>>()
        for ((name, declarations) in values) {
            result[name] = declarations.clone()
        }
        return Some(result)
    }
    return None
}

// Request-only compiled work. These instructions contain no source frames or
// selector facets, and never become part of the cacheable measured geometry.
internal enum MermaidStyledPaintStep {
    Enter(Array<MermaidCssDeclaration>, String, MermaidComputedStyle)
    | Leave
    | Leaf(Int64, Array<MermaidCssDeclaration>, String)
}

internal class MermaidStyledPaintWork {
    let rootTag: String
    let resolver: MermaidStyleResolver
    let inherited: ?MermaidComputedStyle
    let rootInline: Array<MermaidCssDeclaration>
    let rootPresentation: HashMap<String, String>
    let span: ?MermaidSourceSpan
    let steps: Array<MermaidStyledPaintStep>
    let rootDeclarationFacts: ?HashMap<String, Array<MermaidConfigDeclaration>>
    MermaidStyledPaintWork(rootTag: String, resolver: MermaidStyleResolver, inherited: ?MermaidComputedStyle,
        rootInline: Array<MermaidCssDeclaration>, rootPresentation: HashMap<String, String>, span: ?MermaidSourceSpan,
        steps: Array<MermaidStyledPaintStep>,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None) {
        this.rootTag = rootTag
        this.resolver = resolver
        this.inherited = inherited
        this.rootInline = rootInline.clone()
        this.rootPresentation = rootPresentation.clone()
        this.span = span
        this.steps = steps
        this.rootDeclarationFacts = mermaidStyledCloneDeclarationFacts(presentationDeclarations)
    }
}

public class MermaidPreparedLabel {
    public let geometry: MermaidMeasuredLabel
    internal let work: MermaidStyledPaintWork
    internal MermaidPreparedLabel(geometry: MermaidMeasuredLabel, work: MermaidStyledPaintWork) {
        this.geometry = geometry
        this.work = work
    }
    protected prop logicalCellWidth: Float64 {
        get() {
            return geometry.styledPlan.getOrThrow().logicalCellWidth
        }
    }
    protected prop logicalCellHeight: Float64 {
        get() {
            return geometry.styledPlan.getOrThrow().logicalCellHeight
        }
    }
    protected prop logicalInkBounds: Array<Float64> {
        get() {
            return geometry.styledPlan.getOrThrow().logicalInkBounds.clone()
        }
    }
}

internal func mermaidStyledAncestorFrames(frame: ?MermaidLabelStyleFrame, out: ArrayList<MermaidLabelStyleFrame>): Unit {
    if (let Some(value) <- frame) {
        mermaidStyledAncestorFrames(value.parent, out)
        out.add(value)
    }
}

internal func mermaidStyledCompilePaint(leaves: Array<MermaidStyledTextAtom>, root: MermaidStyleElement,
    rootStyle: MermaidComputedStyle, resolver: MermaidStyleResolver, inherited: ?MermaidComputedStyle,
    rootInline: Array<MermaidCssDeclaration>, rootPresentation: HashMap<String, String>,
    geometry: HashMap<Int64, MermaidComputedStyle>, css: HashMap<Int64, Array<MermaidCssDeclaration>>,
    span: ?MermaidSourceSpan, presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None): MermaidStyledPaintWork {
    let steps = ArrayList<MermaidStyledPaintStep>();
    let active = ArrayList<MermaidLabelStyleFrame>()
    for (atom in leaves) {
        let frame = atom.frame.getOrThrow();
        let chain = ArrayList<MermaidLabelStyleFrame>()
        mermaidStyledAncestorFrames(frame.parent, chain)
        var shared: Int64 = 0
        while (shared < active.size && shared < chain.size && active[shared].key == chain[shared].key) {
            shared++
        }
        while (active.size > shared) {
            steps.add(MermaidStyledPaintStep.Leave);
            active.remove(at: active.size - 1)
        }
        for (i in shared..chain.size) {
            let value = chain[i]
            let measured = geometry.get(value.key).getOrDefault({=> rootStyle})
            steps.add(MermaidStyledPaintStep.Enter(mermaidStyledInlineDeclarations(value, css), value.tag, measured))
            active.add(value)
        }
        steps.add(MermaidStyledPaintStep.Leaf(atom.index, mermaidStyledInlineDeclarations(frame, css), frame.tag))
    }
    while (!active.isEmpty()) {
        steps.add(MermaidStyledPaintStep.Leave);
        active.remove(at: active.size - 1)
    }
    return MermaidStyledPaintWork(root.tag, resolver, inherited, rootInline, rootPresentation, span, steps.toArray(),
        presentationDeclarations: presentationDeclarations)
}

internal func mermaidStyledPaintPresentation(tag: String, parent: MermaidComputedStyle, underline!: Bool = false,
    strike!: Bool = false): HashMap<String, String> {
    let result = mermaidStyledTagPresentation(tag)
    let ancestor = parent
        .readProperty("text-decoration-line")
        .getOrDefault({=> parent.readProperty("text-decoration").getOrDefault({=> ""})})
    let line = (if (underline || ancestor.contains("underline")) {
        "underline "
    } else {
        ""
    }) + (if (strike || ancestor.contains("line-through")) {
        "line-through"
    } else {
        ""
    })
    if (!line.isEmpty()) {
        result["text-decoration-line"] = line
    }
    return result
}

internal func mermaidPlaceStyledLabel(prepared: MermaidPreparedLabel, element: MermaidStyleElement, x: Float64,
    y: Float64, inherited: ?MermaidComputedStyle): MermaidMeasuredLabel {
    if (!mermaidFinite(x) || !mermaidFinite(y)) {
        throw IllegalArgumentException("Styled label placement must be finite")
    }
    let old = prepared.geometry;
    let previous = old.styledPlan.getOrThrow();
    let work = prepared.work
    if (element.tag != work.rootTag || element.id != previous.elementId ||
        !mermaidStyledSameClasses(element.classes, previous.elementClasses) || element.index != previous.elementIndex ||
        element.count != previous.elementCount) {
        throw IllegalArgumentException(
            "Styled label placement must preserve the measured root tag, ID, classes and physical leaf slots")
    }
    let diagnostics = ArrayList<String>();
    let seen = HashSet<String>()
    for (message in old.diagnostics) {
        if (!seen.contains(message)) {
            seen.add(message);
            diagnostics.add(message)
        }
    }
    let attributes = mermaidStyledPhysicalRootAttributes()
    // This is the same physical used-style projection as the writer. Its value
    // stays pending for selectors: self-dependent computed style has no invented
    // paint/geometry fixed point. Known coordinate values are supplied below.
    attributes["style"] = mermaidStyledSvgCss(previous.rootStyle, "#222222", root: true)
    if (let Some(matrix) <- previous.transform) {
        attributes["transform"] = MermaidAffineTransform(a: matrix.a, b: matrix.b, c: matrix.c, d: matrix.d,
            e: matrix.e + x, f: matrix.f + y).css()
    }
    let root = MermaidStyleElement(element.tag, id: element.id, classes: element.classes, attributes: attributes,
        parent: element.parent, previousSibling: element.previousSibling, index: element.index, count: element.count,
        pendingAttributeValues: ["style"])
    let parent = if (inherited.isSome()) {
        inherited
    } else {
        work.inherited
    }
    let finalRoot = work
        .resolver
        .resolveCompiled(root, parent, work.rootInline, work.rootPresentation, work.span,
            geometry: Some(previous.rootStyle), presentationDeclarations: work.rootDeclarationFacts)
    mermaidStyledWarnings(finalRoot, diagnostics, seen)
    let atoms = Array<MermaidStyledTextAtom>(previous.atoms.size, {i => MermaidStyledTextAtom(previous.atoms[i])})
    let parents = ArrayList<MermaidComputedStyle>();
    parents.add(finalRoot)
    var sibling: ?MermaidStyleElement = None
    for (step in work.steps) {
        match (step) {
            case MermaidStyledPaintStep.Enter(declarations, tag, measured) =>
                let parentStyle = parents[parents.size - 1]
                let computed = work
                    .resolver
                    .resolveCompiled(MermaidStyleElement("source-markup"), Some(parentStyle), declarations,
                        mermaidStyledPaintPresentation(tag, parentStyle), work.span, geometry: Some(measured),
                        includeRules: false)
                parents.add(computed);
                mermaidStyledWarnings(computed, diagnostics, seen)
            case MermaidStyledPaintStep.Leave =>
                if (parents.size <= 1) {
                    throw IllegalStateException("Unbalanced compiled styled paint program")
                }
                parents.remove(at: parents.size - 1)
            case MermaidStyledPaintStep.Leaf(index, declarations, tag) =>
                let atom = atoms[index];
                let leafAttributes = HashMap<String, String>()
                leafAttributes["data-mermaid-atom"] = index.toString()
                leafAttributes["x"] = mermaidJsNumberString(
                    atom.x + old.contentOffsetX + (if (previous.transform.isSome()) {
                        0.0
                    } else {
                        x
                    }))
                leafAttributes["y"] = mermaidJsNumberString(
                    atom.y + old.inkPadding + (if (previous.transform.isSome()) {
                        0.0
                    } else {
                        y
                    }))
                leafAttributes["style"] = mermaidStyledSvgCss(atom.style, "#222222", positioned: atom.positioned,
                    emoji: mermaidEmojiCluster(atom.text))
                let anchor: ?MermaidStyleElement = if (let Some(href) <- atom.href) {
                    let linkAttributes = HashMap<String, String>();
                    linkAttributes["href"] = href
                    Some(
                        MermaidStyleElement("a", attributes: linkAttributes, parent: Some(root),
                            previousSibling: sibling, index: index + 1, count: atoms.size))
                } else {
                    None
                }
                let facet = MermaidStyleElement("tspan", attributes: leafAttributes,
                    parent: if (anchor.isSome()) {
                        anchor
                    } else {
                        Some(root)
                    }, previousSibling: if (anchor.isSome()) {
                        None
                    } else {
                        sibling
                    }, index: if (anchor.isSome()) {
                        1
                    } else {
                        index + 1
                    }, count: if (anchor.isSome()) {
                        1
                    } else {
                        atoms.size
                    }, pendingAttributeValues: ["style"])
                let parentStyle = parents[parents.size - 1]
                atom.style = work
                    .resolver
                    .resolveCompiled(facet, Some(parentStyle), declarations,
                        mermaidStyledPaintPresentation(tag, parentStyle, underline: atom.underline, strike: atom.strike),
                        work.span, geometry: Some(atom.style))
                mermaidStyledWarnings(atom.style, diagnostics, seen)
                sibling = if (anchor.isSome()) {
                    anchor
                } else {
                    Some(facet)
                }
        }
    }
    if (parents.size != 1) {
        throw IllegalStateException("Unbalanced compiled styled paint program")
    }
    for (atom in atoms) {
        atom.style = mermaidStyledStyleSnapshot(atom.style)
    }
    let plan = MermaidStyledTextPlan(atoms, root, mermaidStyledStyleSnapshot(finalRoot), previous.revision,
        transform: previous.transform)
    plan.writeOriginX = x
    plan.writeOriginY = y
    plan.logicalCellWidth = previous.logicalCellWidth
    plan.logicalCellHeight = previous.logicalCellHeight
    plan.logicalInkBounds = previous.logicalInkBounds.clone()
    let result = MermaidMeasuredLabel(old.parsed, mermaidStyledReuseLines(old, atoms), old.width, old.height,
        old.inkPadding, old.approximate, old.overflow, old.geometryIdentity, contentOffsetX: old.contentOffsetX,
        diagnostics: diagnostics.toArray())
    result.styledPlan = Some(plan)
    return result
}

internal func mermaidStyledHasStroke(declarations: Array<MermaidCssDeclaration>): Bool {
    for (value in declarations) {
        if (value.name == "stroke") {
            return true
        }
    }
    return false
}

internal func mermaidStyledSourceStroke(frame: MermaidLabelStyleFrame, css: HashMap<Int64, Array<MermaidCssDeclaration>>): Bool {
    if (mermaidStyledHasStroke(mermaidStyledInlineDeclarations(frame, css))) {
        return true
    }
    if (let Some(parent) <- frame.parent) {
        return mermaidStyledSourceStroke(parent, css)
    }
    return false
}

internal func mermaidStyledSameClasses(left: Array<String>, right: Array<String>): Bool {
    if (left.size != right.size) {
        return false
    }
    for (i in 0..left.size) {
        if (left[i] != right[i]) {
            return false
        }
    }
    return true
}
