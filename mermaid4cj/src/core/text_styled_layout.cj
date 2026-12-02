package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}
import std.convert.*

// Leaf slots are fixed before selector matching. Trimming and line wrapping may
// empty a slot or change its coordinates; neither operation changes nth-child.
// A link occupies one text-child slot and owns exactly one tspan child.
protected class MermaidStyledTextAtom {
    protected let index: Int64
    let original: String
    protected let href: ?String
    protected let underline: Bool
    protected let strike: Bool
    var frame: ?MermaidLabelStyleFrame
    protected var text: String
    protected var style: MermaidComputedStyle
    var facet: ?MermaidStyleElement
    var advance: Float64 = 0.0
    var canvasKern: Float64 = 0.0
    var drawKern: Float64 = 0.0
    var tracking: Int64 = 0
    var ascent = 0.0
    var descent = 0.0
    protected var approximate = false
    var reserveStroke = false
    protected var x = 0.0
    protected var y = 0.0
    var row: Int64 = 0
    protected var first = false
    protected var positioned = false
    MermaidStyledTextAtom(index: Int64, text: String, href: ?String, frame: MermaidLabelStyleFrame,
        style: MermaidComputedStyle, facet: MermaidStyleElement, underline!: Bool = false, strike!: Bool = false) {
        this.index = index
        original = text
        this.text = text
        this.href = href
        this.frame = Some(frame)
        this.underline = underline
        this.strike = strike
        this.style = style
        this.facet = Some(facet)
    }
    init(source: MermaidStyledTextAtom) {
        index = source.index
        original = source.original
        href = source.href
        underline = source.underline
        strike = source.strike
        frame = None
        facet = None
        text = source.text
        style = source.style
        advance = source.advance
        canvasKern = source.canvasKern
        drawKern = source.drawKern
        tracking = source.tracking
        ascent = source.ascent
        descent = source.descent
        approximate = source.approximate
        reserveStroke = source.reserveStroke
        x = source.x
        y = source.y
        row = source.row
        first = source.first
        positioned = source.positioned
    }
}

protected class MermaidStyledTextPlan {
    protected let atoms: Array<MermaidStyledTextAtom>
    protected let elementId: String
    protected let elementClasses: Array<String>
    protected let elementIndex: Int64
    protected let elementCount: Int64
    protected let rootStyle: MermaidComputedStyle
    let revision: String
    protected let transform: ?MermaidAffineTransform
    protected var writeOriginX: Float64 = 0.0
    protected var writeOriginY: Float64 = 0.0
    protected var logicalCellWidth: Float64 = 0.0
    protected var logicalCellHeight: Float64 = 0.0
    protected var logicalInkBounds: Array<Float64> = [0.0, 0.0, 0.0, 0.0]
    MermaidStyledTextPlan(atoms: Array<MermaidStyledTextAtom>, element: MermaidStyleElement,
        rootStyle: MermaidComputedStyle, revision: String, transform!: ?MermaidAffineTransform = None) {
        this.transform = transform
        this.atoms = atoms
        this.elementId = element.id
        this.elementClasses = element.classes
        this.elementIndex = element.index
        this.elementCount = element.count
        this.rootStyle = rootStyle
        this.revision = revision
    }
}

internal func mermaidStyledWeight(style: MermaidComputedStyle): Float64 {
    return mermaidCssFontWeightValue(MermaidCssNumber.Text(style.readProperty("font-weight").getOrDefault({=> "400"})))
        .getOrDefault({=> Float64(style.font.weight)})
}

internal func mermaidStyledShaping(style: MermaidComputedStyle): MermaidTextShaping {
    return if (mermaidCssKeyword(style.readProperty("font-kerning").getOrDefault({=> "auto"})) == Some("none")) {
        MermaidTextShaping.Unkerned
    } else {
        MermaidTextShaping.Auto
    }
}

internal func mermaidStyledFontKey(style: MermaidComputedStyle): String {
    return MermaidTextIdentity.font(style.font) + "weight:" + "${mermaidStyledWeight(style).toBits()}" + (if (mermaidStyledShaping(
        style) == MermaidTextShaping.Auto) {
        ":auto"
    } else {
        ":none"
    })
}

internal func mermaidStyledTagPresentation(tag: String): HashMap<String, String> {
    let result = HashMap<String, String>()
    if (["b", "strong", "**", "__", "***", "___"].contains(tag)) {
        result["font-weight"] = "700"
    }
    if (["i", "em", "cite", "dfn", "var", "*", "_", "***", "___"].contains(tag)) {
        result["font-style"] = "italic"
    }
    if (["code", "kbd", "samp", "tt", "`"].contains(tag)) {
        result["font-family"] = "'Courier New', monospace"
    }
    if (["u", "ins"].contains(tag)) {
        result["text-decoration"] = "underline"
    }
    if (["s", "del", "strike"].contains(tag)) {
        result["text-decoration"] = "line-through"
    }
    if (tag == "sub" || tag == "sup") {
        result["font-size"] = "smaller"
        result["baseline-shift"] = if (tag == "sub") {
            "sub"
        } else {
            "super"
        }
    }
    return result
}

internal func mermaidStyledInlineDeclarations(frame: MermaidLabelStyleFrame,
    cache: HashMap<Int64, Array<MermaidCssDeclaration>>): Array<MermaidCssDeclaration> {
    if (let Some(found) <- cache.get(frame.key)) {
        return found
    }
    let out = ArrayList<MermaidCssDeclaration>()
    for (declaration in mermaidStyleInlineDeclarations(frame.rawStyle)) {
        out.add(declaration)
        if (declaration.name == "color") {
            out.add(
                MermaidCssDeclaration("", "fill", declaration.value, startByte: declaration.startByte,
                    endByte: declaration.endByte))
        }
    }
    let result = out.toArray();
    cache[frame.key] = result
    return result
}

internal func mermaidStyledFramePresentation(frame: MermaidLabelStyleFrame, parent: MermaidComputedStyle,
    underline!: Bool = false, strike!: Bool = false): HashMap<String, String> {
    let presentation = mermaidStyledTagPresentation(frame.tag)
    let ancestor = parent.readProperty("text-decoration-line").getOrDefault({
        => parent.readProperty("text-decoration").getOrDefault({=> ""})
    })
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
        presentation["text-decoration-line"] = line
    }
    return presentation
}

internal func mermaidStyledFrameStyle(frame: MermaidLabelStyleFrame, rootStyle: MermaidComputedStyle,
    resolver: MermaidStyleResolver, cache: HashMap<Int64, MermaidComputedStyle>,
    css: HashMap<Int64, Array<MermaidCssDeclaration>>, span: ?MermaidSourceSpan): MermaidComputedStyle {
    if (let Some(found) <- cache.get(frame.key)) {
        return found
    }
    let parent = if (let Some(previous) <- frame.parent) {
        mermaidStyledFrameStyle(previous, rootStyle, resolver, cache, css, span)
    } else {
        rootStyle
    }
    let local = if (frame.tag.isEmpty() && frame.rawStyle.isEmpty()) {
        parent
    } else {
        resolver.resolveGeometryCompiled(MermaidStyleElement("source-markup"), Some(parent),
            mermaidStyledInlineDeclarations(frame, css), mermaidStyledFramePresentation(frame, parent), span,
            includeRules: false)
    }
    let result = if (frame.parent.map({previous => !previous.tag.isEmpty()}).getOrDefault({=> false})) {
        mermaidStyledFlattenShift(local, parent.font.baselineShift)
    } else {
        local
    }
    cache[frame.key] = result
    return result
}

internal func mermaidStyledFramePaint(frame: MermaidLabelStyleFrame, rootStyle: MermaidComputedStyle,
    resolver: MermaidStyleResolver, geometry: HashMap<Int64, MermaidComputedStyle>,
    paint: HashMap<Int64, MermaidComputedStyle>, css: HashMap<Int64, Array<MermaidCssDeclaration>>,
    span: ?MermaidSourceSpan): MermaidComputedStyle {
    if (frame.tag.isEmpty() && frame.rawStyle.isEmpty()) {
        return rootStyle
    }
    if (let Some(found) <- paint.get(frame.key)) {
        return found
    }
    let parent = if (let Some(previous) <- frame.parent) {
        mermaidStyledFramePaint(previous, rootStyle, resolver, geometry, paint, css, span)
    } else {
        rootStyle
    }
    let measured = geometry.get(frame.key).getOrDefault({=> parent})
    let result = resolver.resolveCompiled(MermaidStyleElement("source-markup"), Some(parent),
        mermaidStyledInlineDeclarations(frame, css), mermaidStyledFramePresentation(frame, parent), span,
        geometry: Some(measured), includeRules: false)
    paint[frame.key] = result
    return result
}

internal func mermaidStyledSpace(text: String): Bool {
    if (text.isEmpty()) {
        return false
    }
    for (r in text.runes()) {
        let n = UInt32(r)
        if (!(n == 0x9 || n == 0xa || n == 0xb || n == 0xc || n == 0xd || n == 0x20 || n == 0xa0 || n == 0x1680 || (n >=
            0x2000 && n <= 0x200a) || n == 0x2028 || n == 0x2029 || n == 0x202f || n == 0x205f || n == 0x3000 || n ==
            0xfeff)) {
            return false
        }
    }
    return true
}

internal func mermaidStyledBreak(text: String): Bool {
    return text == "\n" || text == "\r" || text == "\r\n"
}

internal func mermaidStyledCjk(text: String): Bool {
    for (r in text.runes()) {
        let c = UInt32(r)
        return (c >= 0x2e80 && c <= 0x9fff) || (c >= 0xf900 && c <= 0xfaff) || (c >= 0xff00 && c <= 0xff60)
    }
    return false
}

private func mermaidStyledDiagnosticText(message: MermaidDiagnostic): String {
    return "warning " + message.code + " [bytes ${message.span.startByte}..${message.span.endByte}]: " + message.message
}

// Keep approximate host facts a local Warning at their producer boundary.
// An absent source origin remains unpositioned; never borrow a body-wide span.
internal func mermaidTextApproximationWarning(message: String, span: ?MermaidSourceSpan): String {
    let positioned = ArrayList<MermaidDiagnostic>()
    let unpositioned = ArrayList<String>()
    mermaidStyleWarning(positioned, unpositioned, "text.geometry-approximate", message, span)
    return if (positioned.isEmpty()) {
        unpositioned[0]
    } else {
        mermaidStyledDiagnosticText(positioned[0])
    }
}

internal func mermaidStyledWarnings(style: MermaidComputedStyle, out: ArrayList<String>, seen: HashSet<String>): Unit {
    for (message in style.unpositionedWarnings) {
        if (!seen.contains(message)) {
            seen.add(message);
            out.add(message)
        }
    }
    for (message in style.diagnostics) {
        let text = mermaidStyledDiagnosticText(message)
        if (!seen.contains(text)) {
            seen.add(text);
            out.add(text)
        }
    }
}

internal func mermaidStyledFacts(atoms: Array<MermaidStyledTextAtom>, measurer: MermaidTextMeasurer): Unit {
    var start: Int64 = 0
    while (start < atoms.size) {
        if (mermaidStyledBreak(atoms[start].text) || atoms[start].text.isEmpty()) {
            start++;
            continue
        }
        let key = mermaidStyledFontKey(atoms[start].style)
        var end = start + 1
        while (end < atoms.size && !mermaidStyledBreak(atoms[end].text) && !atoms[end].text.isEmpty() &&
                mermaidStyledFontKey(atoms[end].style) == key) {
            end++
        }
        let style = atoms[start].style;
        let font = style.font;
        let weight = mermaidStyledWeight(style)
        let shaping = mermaidStyledShaping(style)
        if (measurer is MermaidAutoTextMeasurer || measurer is DefaultMermaidTextMeasurer) {
            let text = StringBuilder();
            for (i in start..end) {
                text.append(atoms[i].text)
            }
            let facts = ArrayList<MermaidTextClusterFact>()
            let metrics = mermaidRequestedTextMetrics(text.toString(), font, weight, shaping, facts: Some(facts),
                extendedArial: mermaidUsesExtendedArial(measurer))
            if (facts.size == end - start) {
                for (i in start..end) {
                    let fact = facts[i - start];
                    let atom = atoms[i]
                    atom.advance = fact.advance
                    atom.canvasKern = fact.canvasKern
                    atom.drawKern = fact.drawKern
                    atom.tracking = fact.trackingCount
                    atom.approximate = fact.approximate
                    atom.ascent = metrics.ascent
                    atom.descent = metrics.descent
                }
                start = end
                continue
            }
        }
        // Old custom hosts remain valid. Necessary cluster calls happen here,
        // during measurement only. Unknown shaping is conservatively approximate.
        for (i in start..end) {
            let atom = atoms[i]
            let zeroTracking = MermaidFontStyle(family: font.family, size: font.size, weight: font.weight,
                italic: font.italic, monospace: font.monospace, lineHeight: font.lineHeight,
                baselineShift: font.baselineShift)
            let metrics = measurer.measureText(atom.text, zeroTracking, weight, shaping)
            if (!mermaidFinite(metrics.width) || metrics.width < 0.0) {
                throw IllegalArgumentException("Invalid styled host text metrics")
            }
            atom.advance = metrics.width
            atom.tracking = mermaidTextClusters(atom.text)
            atom.ascent = metrics.ascent
            atom.descent = metrics.descent
            atom.approximate = metrics.approximate || shaping == MermaidTextShaping.Auto
            atom.positioned = true
        }
        start = end
    }
}

internal func mermaidStyledAtomWidth(atom: MermaidStyledTextAtom, first: Bool): Float64 {
    return if (atom.text.isEmpty() || atom.style.readProperty("display").getOrDefault({=> "inline"}) == "none") {
        0.0
    } else {
        atom.advance + (if (first) {
            0.0
        } else {
            atom.canvasKern
        }) + Float64(atom.tracking) * atom.style.font.letterSpacing
    }
}

internal func mermaidStyledTrim(atoms: Array<MermaidStyledTextAtom>, from: Int64, end: Int64): Unit {
    var at = from
    while (at < end && mermaidStyledSpace(atoms[at].text)) {
        atoms[at].text = ""
        at++
    }
    at = end
    while (at > from && mermaidStyledSpace(atoms[at - 1].text)) {
        at--;
        atoms[at].text = ""
    }
}

internal func mermaidStyledRowWidth(atoms: Array<MermaidStyledTextAtom>, from: Int64, end: Int64): Float64 {
    var width = 0.0;
    var first = true
    for (i in from..end) {
        if (!atoms[i].text.isEmpty()) {
            width += mermaidStyledAtomWidth(atoms[i], first)
            first = false
        }
    }
    return max(0.0, width)
}

internal func mermaidStyledLineHeight(style: MermaidComputedStyle): Float64 {
    if (let Some(raw) <- style.readProperty("line-height")) {
        if (let Some(quantity) <- MermaidCssTokenLengthReader(raw, style.font.size, 16.0, Some(style.font.size)).read()) {
            return max(0.0, quantity.value * (if (quantity.dimension == 0) {
                style.font.size
            } else {
                1.0
            }))
        }
    }
    return style.font.size * style.font.lineHeight
}

// Wrapping and measurement retain physical atoms for CSS selectors. A
// semantic line writes contiguous text into its span before that span exists.
private class MermaidWrappedSpans {
    private let spans = ArrayList<MermaidLabelRun>()
    private var active: ?MermaidStyledTextAtom = None
    private var text = StringBuilder()

    func append(atom: MermaidStyledTextAtom): Unit {
        if (let Some(previous) <- active) {
            let a = previous.style.font
            let b = atom.style.font
            if (a.weight != b.weight || a.italic != b.italic || a.monospace != b.monospace ||
                a.baselineShift != b.baselineShift || previous.underline != atom.underline ||
                previous.strike != atom.strike || previous.href != atom.href) {
                flush()
            }
        }
        active = atom
        text.append(atom.text)
    }

    func finish(): Array<MermaidLabelRun> {
        flush()
        return spans.toArray()
    }

    private func flush(): Unit {
        if (let Some(atom) <- active) {
            spans.add(MermaidLabelRun(text.toString(), atom.style.font, underline: atom.underline, strike: atom.strike,
                href: atom.href))
            active = None
            text = StringBuilder()
        }
    }
}

internal func mermaidMeasureStyledLabel(source: String, profile: MermaidLabelProfile, element: MermaidStyleElement,
    resolver: MermaidStyleResolver, host: MermaidTextMeasurer, inherited: ?MermaidComputedStyle,
    availableWidth: ?Float64, fontRevision: String, span: ?MermaidSourceSpan, reusable: ?MermaidMeasuredLabel,
    capture!: ?ArrayList<MermaidStyledPaintWork> = None,
    presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None,
    inlineDeclarations!: ?Array<(String, ?MermaidSourceSpan)> = None,
    compiledInline!: ?Array<MermaidCssDeclaration> = None, firstLineOnly!: Bool = false): MermaidMeasuredLabel {
    if (let Some(width) <- availableWidth) {
        if (!mermaidFinite(width) || width <= 0.0) {
            throw IllegalArgumentException("Label width must be finite and positive")
        }
    }
    let suppliedAttributes = element.attributes
    let rootAttributes = mermaidStyledPhysicalRootAttributes()
    let rootInline = if (let Some(declarations) <- compiledInline) {
        declarations.clone()
    } else if (let Some(declarations) <- inlineDeclarations) {
        mermaidStyleDeclaredInline(declarations)
    } else {
        mermaidStyleInlineDeclarations(suppliedAttributes.get("style").getOrDefault({=> ""}))
    }
    let rootPresentation = HashMap<String, String>()
    for ((name, value) in suppliedAttributes) {
        if (mermaidStyleKnownProperty(name)) {
            rootPresentation[name] = value
        }
    }
    rootAttributes["style"] = ""
    let rootPending = ArrayList<String>();
    if (resolver.hasProperty("transform") || rootPresentation.contains("transform")) {
        rootPending.add("transform")
    }
    let physicalText = MermaidStyleElement(element.tag, id: element.id, classes: element.classes,
        attributes: rootAttributes, parent: element.parent, previousSibling: element.previousSibling,
        index: element.index, count: element.count, pendingAttributes: rootPending.toArray(),
        pendingAttributeValues: ["style"])
    let rootStyle = resolver.resolveGeometryCompiled(physicalText, inherited, rootInline, rootPresentation, span,
        presentationDeclarations: presentationDeclarations)
    let atoms = ArrayList<MermaidStyledTextAtom>();
    let diagnostics = ArrayList<String>();
    let seen = HashSet<String>()
    mermaidStyledWarnings(rootStyle, diagnostics, seen)
    let frames = HashMap<Int64, MermaidComputedStyle>()
    let inlineCss = HashMap<Int64, Array<MermaidCssDeclaration>>()
    let parsed = MermaidLabelParser.parseStyled(
        source,
        profile,
        rootStyle.font,
        {
            raw, fragments, parserMessages =>
                var total: Int64 = 0
                for (fragment in fragments) {
                    total += mermaidGraphemes(fragment.text).size
                }
                var previous: ?MermaidStyleElement = None
                let runs = ArrayList<MermaidLabelRun>()
                for (fragment in fragments) {
                    let parentStyle = if (let Some(parent) <- fragment.frame.parent) {
                        mermaidStyledFrameStyle(parent, rootStyle, resolver, frames, inlineCss, span)
                    } else {
                        rootStyle
                    }
                    for (cluster in mermaidGraphemes(fragment.text)) {
                        let attributes = HashMap<String, String>();
                        attributes["data-mermaid-atom"] = "${atoms.size}"
                        attributes["style"] = "" // Presence is known; its computed value is deliberately pending.
                        // Every retained slot will emit coordinates. Presence
                        // can match now; numeric values await measurement.
                        attributes["x"] = ""
                        attributes["y"] = ""
                        let href = fragment.run.href
                        let link: ?MermaidStyleElement = if (href.isSome()) {
                            let attr = HashMap<String, String>();
                            attr["href"] = href.getOrThrow()
                            Some(
                                MermaidStyleElement("a", attributes: attr, parent: Some(physicalText),
                                    previousSibling: previous, index: atoms.size + 1, count: total))
                        } else {
                            None
                        }
                        let facet = MermaidStyleElement("tspan", attributes: attributes,
                            parent: if (let Some(anchor) <- link) {
                                Some(anchor)
                            } else {
                                Some(physicalText)
                            }, previousSibling: if (link.isSome()) {
                                None
                            } else {
                                previous
                            }, index: if (link.isSome()) {
                                1
                            } else {
                                atoms.size + 1
                            }, count: if (link.isSome()) {
                                1
                            } else {
                                total
                            }, pendingAttributeValues: ["x", "y", "style"])
                        let presentation = mermaidStyledFramePresentation(fragment.frame, parentStyle,
                            underline: fragment.run.underline, strike: fragment.run.strike)
                        let local = resolver.resolveGeometryCompiled(facet, Some(parentStyle),
                            mermaidStyledInlineDeclarations(fragment.frame, inlineCss), presentation, span)
                        let ancestorShift = if (fragment
                            .frame
                            .parent
                            .map({previous => !previous.tag.isEmpty()})
                            .getOrDefault({=> false})) {
                            parentStyle.font.baselineShift
                        } else {
                            0.0
                        }
                        let style = mermaidStyledFlattenShift(local, ancestorShift)
                        let atom = MermaidStyledTextAtom(atoms.size, cluster, href, fragment.frame, style, facet,
                            underline: fragment.run.underline, strike: fragment.run.strike)
                        atom.reserveStroke = style.readProperty("stroke-ink-enabled").getOrDefault({=> "0"}) == "1" ||
                            resolver.mayMatchProperty(facet, "stroke") || resolver.mayMatchProperty(physicalText,
                            "stroke") || mermaidStyledSourceStroke(fragment.frame, inlineCss) ||
                            rootPresentation.contains("stroke") || mermaidStyledHasStroke(rootInline)
                        atoms.add(atom)
                        runs.add(
                            MermaidLabelRun(cluster, style.font, underline: fragment.run.underline,
                                strike: fragment.run.strike, href: href))
                        previous = if (let Some(outer) <- link) {
                            Some(outer)
                        } else {
                            Some(facet)
                        }
                        mermaidStyledWarnings(style, diagnostics, seen)
                    }
                }
                for (message in parserMessages) {
                    if (!seen.contains(message)) {
                        seen.add(message);
                        diagnostics.add(message)
                    }
                }
                return MermaidParsedLabel(raw, runs.toArray(), diagnostics: parserMessages)
        }
    )
    var leaves = atoms.toArray();
    let measurer = mermaidDefaultTextMeasurer(host)
    var paragraph: Int64 = 0
    for (i in 0..leaves.size) {
        if (mermaidStyledBreak(leaves[i].text)) {
            mermaidStyledTrim(leaves, paragraph, i);
            paragraph = i + 1
        }
    }
    mermaidStyledTrim(leaves, paragraph, leaves.size)
    let identity = StringBuilder("svg-stable-leaf-auto-v4-style-rle" + mermaidConfigField(fontRevision))
    if (firstLineOnly) {
        identity.append("|view:first-wrapped-line")
    }
    identity.append(if (let Some(width) <- availableWidth) {
        "width:${width.toBits()}"
    } else {
        "natural"
    })
    identity.append(mermaidConfigField(measurer.cacheIdentity().getOrDefault({=> "uncacheable"})))
    identity.append(mermaidConfigField(rootStyle.geometryIdentity))
    // Exact, unhashed run encoding. S changes the full style tuple; A retains
    // each original atom as its own UTF-8 length-prefixed field. E ends atoms.
    identity.append("|atoms:${leaves.size};")
    var haveStyle = false
    var previousGeometry = ""
    var previousFont = ""
    var previousStroke = false
    for (atom in leaves) {
        let geometry = atom.style.geometryIdentity
        let font = mermaidStyledFontKey(atom.style)
        if (!haveStyle || geometry != previousGeometry || font != previousFont || atom.reserveStroke != previousStroke) {
            identity.append("S")
            identity.append(mermaidConfigField(geometry))
            identity.append(mermaidConfigField(font))
            identity.append(if (atom.reserveStroke) {
                "1"
            } else {
                "0"
            })
            haveStyle = true
            previousGeometry = geometry
            previousFont = font
            previousStroke = atom.reserveStroke
        }
        identity.append("A")
        identity.append(mermaidConfigField(atom.original))
    }
    identity.append("E")
    if (let Some(box) <- mermaidStyledReferenceBox(physicalText)) {
        for (value in box) {
            identity.append("viewport:${value.toBits()};")
        }
    }
    if (source.isEmpty()) {
        let plan = mermaidStyledFinalize(leaves, physicalText, rootAttributes, rootStyle, resolver, inherited,
            rootInline, rootPresentation, frames, inlineCss, span, 0.0, 0.0, fontRevision, None, diagnostics, seen,
            capture: capture, presentationDeclarations: presentationDeclarations)
        let result = MermaidMeasuredLabel(parsed, [], 0.0, 0.0, 0.0, false, false,
            if (measurer.cacheIdentity().isSome()) {
                Some(identity.toString())
            } else {
                None
            }, diagnostics: diagnostics.toArray())
        result.styledPlan = Some(plan)
        return result
    }
    if (let Some(old) <- reusable) {
        if (measurer.cacheIdentity().isSome() && old.geometryIdentity == Some(identity.toString())) {
            if (let Some(previous) <- old.styledPlan) {
                if (previous.atoms.size == leaves.size || (firstLineOnly && previous.atoms.size < leaves.size)) {
                    // The identity includes the full source/CSS and the first-line view.
                    // Rebind only the retained prefix instead of measuring it again for paint.
                    if (firstLineOnly && previous.atoms.size < leaves.size) {
                        leaves = leaves[0..previous.atoms.size]
                    }
                    for (i in 0..leaves.size) {
                        let next = leaves[i];
                        let prior = previous.atoms[i]
                        next.text = prior.text
                        next.advance = prior.advance
                        next.canvasKern = prior.canvasKern
                        next.drawKern = prior.drawKern
                        next.tracking = prior.tracking
                        next.ascent = prior.ascent
                        next.descent = prior.descent
                        next.approximate = prior.approximate
                        next.x = prior.x
                        next.y = prior.y
                        next.row = prior.row
                        next.first = prior.first
                        next.positioned = prior.positioned
                    }
                    if (let Some(matrix) <- previous.transform) {
                        rootAttributes["transform"] = matrix.css()
                    }
                    let plan = mermaidStyledFinalize(leaves, physicalText, rootAttributes, rootStyle, resolver,
                        inherited, rootInline, rootPresentation, frames, inlineCss, span, old.contentOffsetX,
                        old.inkPadding, fontRevision, previous.transform, diagnostics, seen, capture: capture,
                        presentationDeclarations: presentationDeclarations)
                    plan.logicalCellWidth = previous.logicalCellWidth
                    plan.logicalCellHeight = previous.logicalCellHeight
                    plan.logicalInkBounds = previous.logicalInkBounds.clone()
                    if (old.approximate) {
                        diagnostics.add(
                            mermaidTextApproximationWarning(
                                "Text geometry is approximate for the recorded shaping/font/baseline host facts; provide matching host measurements for exact geometry",
                                span))
                    }
                    let result = MermaidMeasuredLabel(parsed, mermaidStyledReuseLines(old, leaves), old.width,
                        old.height, old.inkPadding, old.approximate, old.overflow, old.geometryIdentity,
                        contentOffsetX: old.contentOffsetX, diagnostics: diagnostics.toArray())
                    result.styledPlan = Some(plan)
                    return result
                }
            }
        }
    }
    mermaidStyledFacts(leaves, measurer)
    let limit = availableWidth.getOrDefault({=> Float64.Inf})
    var ranges = mermaidStyledWrap(leaves, limit, measurer)
    let multiLine = ranges.size > 1
    if (firstLineOnly && !ranges.isEmpty()) {
        let first = ranges[0]
        ranges = [first]
        leaves = leaves[0..first[1]]
    }
    let lines = ArrayList<MermaidMeasuredLine>();
    var top = 0.0;
    var widest = 0.0;
    var approximate = false;
    var overflow = false
    var minInk = 0.0;
    var maxInk = 0.0;
    var minInkY = 0.0;
    var maxInkY = 0.0
    var maxSize = rootStyle.font.size;
    var italic = rootStyle.font.italic;
    var strokeInk = 0.0;
    var row: Int64 = 0
    var baselineApproximate = false
    for ((from, end) in ranges) {
        var step = if (rootStyle.lineHeightExplicit) {
            mermaidStyledLineHeight(rootStyle)
        } else {
            Float64(Int64(rootStyle.font.size * (if (multiLine) {
                1.3
            } else {
                1.5
            }) + 0.5))
        }
        for (i in from..end) {
            let style = leaves[i].style
            let line = if (style.lineHeightExplicit) {
                mermaidStyledLineHeight(style)
            } else {
                Float64(Int64(style.font.size * (if (multiLine) {
                    1.3
                } else {
                    1.5
                }) + 0.5))
            }
            step = max(step, line)
        }
        if (step == 0.0 && from == end) {
            step = Float64(Int64(rootStyle.font.size * 1.5 + 0.5))
        }
        let runs = ArrayList<MermaidMeasuredRun>();
        let spans: ?MermaidWrappedSpans = if (profile.semanticOutput) { Some(MermaidWrappedSpans()) } else { None }
        var cursor = 0.0;
        var draw = 0.0;
        var first = true
        var ascent = 0.0;
        var descent = 0.0
        for (i in from..end) {
            let atom = leaves[i];
            atom.row = row
            atom.first = first && !atom.text.isEmpty()
            let font = atom.style.font
            maxSize = max(maxSize, font.size)
            italic = italic || font.italic
            if (!atom.text.isEmpty() && atom.style.readProperty("display").getOrDefault({=> "inline"}) != "none") {
                if (!first) {
                    cursor += atom.canvasKern
                    draw += atom.drawKern
                }
                atom.x = draw
                atom.y = top + step / 2.0 + rootStyle.font.size * 0.35
                let baseline = atom.style.effectiveBaseline
                let measuredBaseline = mermaidKnownBaselineOffset(font, mermaidStyledWeight(atom.style), baseline)
                var baselineOffset = 0.0;
                var baselineReserve = 0.0
                if (let Some(known) <- measuredBaseline) {
                    baselineOffset = known
                    if (baseline != "alphabetic" && baseline != "auto" && baseline != "baseline") {
                        // The canonical font-table displacement is explicit.
                        // Browser/Typst metric rounding is a separate residual,
                        // demonstrated by the fixed FontFace baseline oracle.
                        baselineReserve = 1.0
                        baselineApproximate = true
                    }
                } else {
                    baselineReserve = font.size
                    baselineApproximate = true
                }
                let physicalShift = rootStyle.font.baselineShift + font.baselineShift
                minInkY = min(minInkY, atom.y + physicalShift + baselineOffset - atom.ascent - baselineReserve)
                maxInkY = max(maxInkY, atom.y + physicalShift + baselineOffset + atom.descent + baselineReserve)
                if (atom.reserveStroke) {
                    if (let Some(stroke) <- atom.style.length("stroke-width", parentFontSize: font.size)) {
                        // Miter joins can extend beyond half a stroke. Families
                        // can use the same conservative extent for path bounds.
                        let miter = mermaidCssTransformNumber(
                            atom.style.readProperty("stroke-miterlimit").getOrDefault({=> "4"})).getOrDefault({=> 4.0})
                        strokeInk = max(strokeInk, max(0.0, stroke) * max(1.0, miter) / 2.0)
                    } else {
                        strokeInk = max(strokeInk, 2.0)
                    }
                }
                atom.positioned = atom.positioned || font.letterSpacing < 0.0 || mermaidEmojiCluster(atom.text)
                ascent = max(ascent, atom.ascent)
                descent = max(descent, atom.descent)
                let advance = atom.advance + Float64(atom.tracking) * font.letterSpacing
                if (let Some(output) <- spans) {
                    output.append(atom)
                }
                runs.add(
                    MermaidMeasuredRun(MermaidLabelRun(atom.text, font, href: atom.href), max(0.0, cursor),
                        MermaidTextMetrics(max(0.0, advance), atom.ascent, atom.descent, step,
                            approximate: atom.approximate)))
                cursor += advance
                draw += advance
                first = false
                let shiftKeyword = atom.style.readProperty("baseline-shift").getOrDefault({=> "baseline"})
                let keywordShift = shiftKeyword == "sub" || shiftKeyword == "super"
                atom.approximate = atom.approximate || keywordShift ||
                    mermaidStyleFontKind(atom.style.readProperty("font-style").getOrDefault({=> "normal"})) == "oblique"
                approximate = approximate || atom.approximate
            } else {
                atom.x = draw
                atom.y = top + step / 2.0 + rootStyle.font.size * 0.35
            }
        }
        // SVG anchors are determined by the first character of each physical
        // text chunk, not by every descendant's computed text-anchor. A new
        // explicit x/y starts a chunk; matching uses the same retained topology.
        var chunk = from
        while (chunk < end) {
            while (chunk < end && leaves[chunk].text.isEmpty()) {
                chunk++
            }
            if (chunk >= end) {
                break
            }
            var until = chunk + 1
            // Emoji spans need an explicit SVG position and font, but still
            // share the logical anchor of the rest of their text line.
            while (until < end && !leaves[until].first &&
                (!leaves[until].positioned || mermaidEmojiCluster(leaves[until].text))) {
                until++
            }
            var last = until - 1
            while (last > chunk && leaves[last].text.isEmpty()) {
                last--
            }
            let tail = leaves[last]
            let drawWidth = max(0.0, tail.x + tail.advance + (if (tail.positioned) {
                0.0
            } else {
                Float64(tail.tracking) * tail.style.font.letterSpacing
            }) - leaves[chunk].x)
            let anchor = leaves[chunk].style.readProperty("text-anchor").getOrDefault({=> "start"})
            let shift = if (anchor == "middle") {
                drawWidth / 2.0
            } else if (anchor == "end") {
                drawWidth
            } else {
                0.0
            }
            for (i in chunk..until) {
                let atom = leaves[i]
                if (!atom.text.isEmpty()) {
                    minInk = min(minInk, atom.x - shift)
                    maxInk = max(maxInk, atom.x - shift + (if (atom.approximate) {
                        max(atom.advance, atom.style.font.size * 2.0)
                    } else {
                        atom.advance
                    }))
                    // All physical leaves have explicit coordinates. Preserve
                    // the original logical anchor chunk, then compensate the
                    // new one-leaf SVG chunk using its own computed anchor.
                    // Auto remains Auto; no host cross-tspan shaping is needed.
                    let ownAnchor = atom.style.readProperty("text-anchor").getOrDefault({=> "start"})
                    let ownWidth = max(0.0, atom.advance + (if (atom.positioned) {
                        0.0
                    } else {
                        Float64(atom.tracking) * atom.style.font.letterSpacing
                    }))
                    atom.x = atom.x - shift + (if (ownAnchor == "middle") {
                        ownWidth / 2.0
                    } else if (ownAnchor == "end") {
                        ownWidth
                    } else {
                        0.0
                    })
                }
            }
            chunk = until
        }
        let width = max(0.0, cursor);
        widest = max(widest, width)
        overflow = overflow || width > limit
        let line = MermaidMeasuredLine(runs.toArray(), width, top + step / 2.0 + rootStyle.font.size * 0.35, ascent,
            descent)
        line.semanticRuns = spans.map({output => output.finish()})
        lines.add(line)
        top += step
        row++
    }
    // The width contract is nonnegative advance. Ink walks can run left under
    // legal negative tracking, so normalize the canvas from the saved same pass.
    let pad = if (minInk == 0.0 && maxInk == 0.0 && widest == 0.0) {
        0.0
    } else {
        max(strokeInk, if (approximate) {
            maxSize * 0.35
        } else {
            max(1.0, if (italic) {
                maxSize * 0.18
            } else {
                1.0
            })
        })
    }
    if (baselineApproximate) {
        approximate = true
        diagnostics.add(
            "warning style.baseline-host-rounding: Canonical font baseline displacement is measured; conservative residual space covers host font-metric rounding")
    }
    let offset = pad - minInk
    let topOffset = pad - minInkY
    var canvasWidth = max(widest, maxInk) - minInk + pad * 2.0
    var canvasHeight = max(top, maxInkY) - minInkY + pad * 2.0
    var transform: ?MermaidAffineTransform = None
    if (let Some(raw) <- rootStyle.readProperty("transform")) {
        if (raw.trimAscii().toAsciiLower() != "none") {
            let reference = mermaidStyledReferenceBox(physicalText)
            let width = reference.map({box => box[2]});
            let height = reference.map({box => box[3]})
            let matrix = mermaidCssTransform(raw, fontSize: rootStyle.font.size, width: width, height: height)
            let origin = mermaidCssTransformOrigin(
                rootStyle.readProperty("transform-origin").getOrDefault({=> "0px 0px"}), fontSize: rootStyle.font.size,
                width: width, height: height)
            if (matrix.isSome() && origin.isSome()) {
                let (ox, oy) = origin.getOrThrow()
                let composed = MermaidAffineTransform(e: ox, f: oy)
                    .then(matrix.getOrThrow())
                    .then(MermaidAffineTransform(e: -ox, f: -oy))
                let (left, top, width, height) = composed.bounds(0.0, 0.0, canvasWidth, canvasHeight)
                let minX = min(0.0, left);
                let minY = min(0.0, top)
                transform = Some(
                    MermaidAffineTransform(a: composed.a, b: composed.b, c: composed.c, d: composed.d,
                        e: composed.e - minX, f: composed.f - minY))
                // Retain the logical cell and its transformed ink. Translation
                // changes its occupied extent; it is not canceled by tight-fit.
                canvasWidth = max(canvasWidth, left + width) - minX
                canvasHeight = max(canvasHeight, top + height) - minY
                rootAttributes["transform"] = transform.getOrThrow().css()
            } else {
                diagnostics.add(
                    "warning style.transform: Transform requires valid2D syntax and an explicit reference viewport for percentages; text is retained without guessing that viewport")
            }
        }
    }
    let plan = mermaidStyledFinalize(leaves, physicalText, rootAttributes, rootStyle, resolver, inherited, rootInline,
        rootPresentation, frames, inlineCss, span, offset, topOffset, fontRevision, transform, diagnostics, seen,
        capture: capture, presentationDeclarations: presentationDeclarations)
    plan.logicalCellWidth = widest
    plan.logicalCellHeight = top
    plan.logicalInkBounds = [minInk, minInkY, maxInk, maxInkY]
    if (approximate) {
        diagnostics.add(
            mermaidTextApproximationWarning(
                "Text geometry is approximate for the recorded shaping/font/baseline host facts; provide matching host measurements for exact geometry",
                span))
    }
    let result = MermaidMeasuredLabel(parsed, lines.toArray(), canvasWidth, canvasHeight, topOffset, approximate,
        overflow, if (measurer.cacheIdentity().isSome()) {
            Some(identity.toString())
        } else {
            None
        }, contentOffsetX: offset, diagnostics: diagnostics.toArray())
    result.styledPlan = Some(plan)
    return result
}

internal func mermaidStyledReferenceBox(element: MermaidStyleElement): ?Array<Float64> {
    var current = element.parent
    while (let Some(parent) <- current) {
        if (parent.tag.toAsciiLower() == "svg") {
            if (let Some(raw) <- parent.attributes.get("viewBox")) {
                let parts = mermaidCssTransformArguments(raw.replace(",", " "))
                if (parts.size == 4) {
                    try {
                        return Some(Array<Float64>(4, {i => Float64.parse(parts[i])}))
                    } catch (_: Exception) {
                        return None
                    }
                }
            };
            return None
        };
        current = parent.parent
    };
    return None
}

internal func mermaidStyledFinalize(leaves: Array<MermaidStyledTextAtom>, physicalText: MermaidStyleElement,
    rootAttributes: HashMap<String, String>, rootStyle: MermaidComputedStyle, resolver: MermaidStyleResolver,
    inherited: ?MermaidComputedStyle, rootInline: Array<MermaidCssDeclaration>,
    rootPresentation: HashMap<String, String>, frames: HashMap<Int64, MermaidComputedStyle>,
    inlineCss: HashMap<Int64, Array<MermaidCssDeclaration>>, span: ?MermaidSourceSpan, offset: Float64,
    topOffset: Float64, fontRevision: String, transform: ?MermaidAffineTransform, diagnostics: ArrayList<String>,
    seen: HashSet<String>, capture!: ?ArrayList<MermaidStyledPaintWork> = None,
    presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None): MermaidStyledTextPlan {
    if (let Some(sink) <- capture) {
        sink.add(
            mermaidStyledCompilePaint(leaves, physicalText, rootStyle, resolver, inherited, rootInline, rootPresentation,
                frames, inlineCss, span, presentationDeclarations: presentationDeclarations))
        for ((_, frame) in frames) {
            mermaidStyledWarnings(frame, diagnostics, seen)
        }
        for (atom in leaves) {
            atom.frame = None
            atom.facet = None
            atom.style = mermaidStyledStyleSnapshot(atom.style)
        }
        // Preparation stops at geometry. Only placeStyled may match final
        // coordinates and produce paint diagnostics for the actual origin.
        return MermaidStyledTextPlan(leaves, physicalText, mermaidStyledStyleSnapshot(rootStyle), fontRevision,
            transform: transform)
    }
    // Paint reads the final, fixed coordinate attributes once. Geometry never
    // sees this pass, and the writer consumes this exact materialized plan.
    let finalText = MermaidStyleElement(physicalText.tag, id: physicalText.id, classes: physicalText.classes,
        attributes: rootAttributes, parent: physicalText.parent, previousSibling: physicalText.previousSibling,
        index: physicalText.index, count: physicalText.count, pendingAttributeValues: ["style"])
    let finalRoot = resolver.resolveCompiled(finalText, inherited, rootInline, rootPresentation, span,
        geometry: Some(rootStyle), presentationDeclarations: presentationDeclarations)
    mermaidStyledWarnings(finalRoot, diagnostics, seen)
    let framePaint = HashMap<Int64, MermaidComputedStyle>()
    var previous: ?MermaidStyleElement = None
    for (atom in leaves) {
        let originalFacet = atom.facet.getOrThrow()
        let attributes = originalFacet.attributes
        attributes["x"] = mermaidJsNumberString(atom.x + offset)
        attributes["y"] = mermaidJsNumberString(atom.y + topOffset)
        let oldParent = if (atom.href.isSome()) {
            let originalAnchor = originalFacet.parent.getOrThrow()
            Some(
                MermaidStyleElement("a", attributes: originalAnchor.attributes, parent: Some(finalText),
                    previousSibling: previous, index: originalAnchor.index, count: originalAnchor.count))
        } else {
            Some(finalText)
        }
        let facet = MermaidStyleElement("tspan", attributes: attributes, parent: oldParent,
            previousSibling: if (atom.href.isSome()) {
                None
            } else {
                previous
            }, index: originalFacet.index, count: originalFacet.count, pendingAttributeValues: ["style"])
        let sourceFrame = atom.frame.getOrThrow()
        let parent = if (let Some(ancestor) <- sourceFrame.parent) {
            mermaidStyledFramePaint(ancestor, finalRoot, resolver, frames, framePaint, inlineCss, span)
        } else {
            finalRoot
        }
        atom.style = resolver.resolveCompiled(facet, Some(parent),
            mermaidStyledInlineDeclarations(sourceFrame, inlineCss),
            mermaidStyledFramePresentation(sourceFrame, parent, underline: atom.underline, strike: atom.strike), span,
            geometry: Some(atom.style))
        // Source frames/facets are call-local; the retained linear draw plan
        // contains no markup parent chain or second selector/semantic AST.
        atom.frame = None
        atom.facet = None
        previous = if (atom.href.isSome()) {
            oldParent
        } else {
            Some(facet)
        }
        mermaidStyledWarnings(atom.style, diagnostics, seen)
    }
    for ((_, frame) in frames) {
        mermaidStyledWarnings(frame, diagnostics, seen)
    }
    for ((_, frame) in framePaint) {
        mermaidStyledWarnings(frame, diagnostics, seen)
    }
    return MermaidStyledTextPlan(leaves, finalText, finalRoot, fontRevision, transform: transform)
}

internal func mermaidStyledReuseLines(old: MermaidMeasuredLabel, leaves: Array<MermaidStyledTextAtom>): Array<MermaidMeasuredLine> {
    let result = ArrayList<MermaidMeasuredLine>()
    for (row in 0..old.lines.size) {
        let line = old.lines[row];
        let runs = ArrayList<MermaidMeasuredRun>();
        let spans = line.semanticRuns.map({_ => MermaidWrappedSpans()})
        var index: Int64 = 0
        for (atom in leaves) {
            if (atom.row != row || atom.text.isEmpty() ||
                atom.style.readProperty("display").getOrDefault({=> "inline"}) == "none") {
                continue
            }
            if (index < line.runs.size) {
                if (let Some(output) <- spans) {
                    output.append(atom)
                }
                let previous = line.runs[index];
                index++
                runs.add(
                    MermaidMeasuredRun(
                        MermaidLabelRun(atom.text, atom.style.font, underline: atom.underline, strike: atom.strike,
                            href: atom.href), previous.x, previous.metrics, glyphs: previous.glyphs,
                        inkMinX: previous.inkMinX, inkMaxX: previous.inkMaxX))
            }
        }
        let measured = MermaidMeasuredLine(runs.toArray(), line.width, line.baseline, line.ascent, line.descent)
        measured.semanticRuns = spans.map({output => output.finish()})
        result.add(measured)
    };
    return result.toArray()
}

// Source-markup ancestors do not exist in the physical SVG. Their visual
// baseline displacement must therefore be materialized once on the leaf.
// Physical text-root displacement remains on the root and is not duplicated.
internal func mermaidStyledFlattenShift(local: MermaidComputedStyle, parentShift: Float64): MermaidComputedStyle {
    if (parentShift == 0.0) {
        return local
    }
    let font = mermaidFontChange(local.font, shift: parentShift);
    let properties = local.properties
    properties["baseline-shift"] = mermaidJsNumberString(-font.baselineShift) + "px"
    let result = MermaidComputedStyle(font, properties, diagnostics: local.diagnostics,
        unpositionedWarnings: local.unpositionedWarnings, lineHeightExplicit: local.lineHeightExplicit,
        dominantBaseline: local.dominantBaseline, effectiveBaseline: local.effectiveBaseline,
        geometryIdentity: local.geometryIdentity + mermaidConfigField("source-baseline:${parentShift.toBits()}"),
        paintIdentity: local.paintIdentity)
    result.installCustomReadFacts(local.customReadFacts())
    return result
}
