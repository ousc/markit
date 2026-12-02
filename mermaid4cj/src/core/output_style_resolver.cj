package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}
import std.convert.*
import std.sort.*

internal class MermaidStyleCandidate {
    let value: String
    let important: Bool
    let specificity: MermaidCssSpecificity
    let local: Bool
    let order: Int64
    let span: ?MermaidSourceSpan
    MermaidStyleCandidate(value: String, important: Bool, specificity: MermaidCssSpecificity, local: Bool, order: Int64,
        span: ?MermaidSourceSpan) {
        this.value = value
        this.important = important
        this.specificity = specificity
        this.local = local
        this.order = order
        this.span = span
    }
    func wins(previous: MermaidStyleCandidate): Bool {
        if (important != previous.important) {
            return important
        }
        if (local != previous.local) {
            return local
        }
        if (specificity.greater(previous.specificity)) {
            return true
        }
        if (previous.specificity.greater(specificity)) {
            return false
        }
        return order >= previous.order
    }
}

internal class MermaidStyleDeclaration {
    let selector: String
    let order: Int64
    let span: ?MermaidSourceSpan
    let declaration: MermaidCssDeclaration
    let condition: ?Bool
    let compiled: MermaidCssSelectorSet
    MermaidStyleDeclaration(selector: String, order: Int64, span: ?MermaidSourceSpan,
        declaration: MermaidCssDeclaration, condition!: ?Bool = Some(true)) {
        this.selector = selector
        this.order = order
        this.span = span
        this.declaration = declaration
        this.condition = condition
        compiled = MermaidCssSelectorSet(selector)
    }
}

// Presentation dependencies identify the value's origin, never the label span.
// Multiple/absent declarations intentionally stay unpositioned.
internal func mermaidStylePresentationSpan(name: String, facts: ?HashMap<String, Array<MermaidConfigDeclaration>>,
    fallback: ?MermaidSourceSpan): ?MermaidSourceSpan {
    if (let Some(properties) <- facts) {
        if (let Some(declarations) <- properties.get(name)) {
            if (declarations.size == 1) {
                return declarations[0].span
            }
        }
        return None
    }
    return fallback
}

internal func mermaidStyleInherited(name: String): Bool {
    return name.startsWith("--") || name == "font-family" || name == "font-size" || name == "font-weight" || name ==
        "font-style" || name == "font-kerning" || name == "line-height" || name == "letter-spacing" || name == "color" ||
        name == "fill" || name == "stroke" || name == "stroke-width" || name == "visibility" || name == "text-anchor" ||
        name == "dominant-baseline" || name == "fill-opacity" || name == "stroke-opacity" || name == "stroke-dasharray"
}

internal func mermaidStyleGeometry(name: String): Bool {
    return mermaidConfigGeometryProperty(name) ||
        ["display", "x", "y", "dx", "dy", "cx", "cy", "r", "rx", "ry", "d", "points", "transform-origin",
        "transform-box", "dominant-baseline", "alignment-baseline", "writing-mode", "direction", "unicode-bidi",
        "word-spacing", "text-transform", "text-decoration", "text-decoration-line", "stroke-ink-enabled"].contains(
        name)
}
// Stroke color is paint, but its none/non-none presence contributes ink. This
// read predicate does not include the color in any geometry key or snapshot.
private func mermaidStyleGeometryRead(name: String): Bool {
    return mermaidStyleGeometry(name) || name == "stroke"
}

// The producer's typed original span is authoritative. Manual/host facts can
// lack byte coordinates; retain an unpositioned warning instead of inventing one.
internal func mermaidStyleWarning(diagnostics: ArrayList<MermaidDiagnostic>, unpositioned: ArrayList<String>,
    code: String, message: String, span: ?MermaidSourceSpan): Unit {
    if (let Some(original) <- span) {
        diagnostics.add(MermaidDiagnostic(code, message, original, MermaidDiagnosticSeverity.Warning))
    } else {
        unpositioned.add("warning " + code + ": " + message)
    }
}

internal func mermaidStyleProperties(font: MermaidFontStyle): HashMap<String, String> {
    let result = HashMap<String, String>()
    result["font-family"] = font.family
    result["font-size"] = mermaidJsNumberString(font.size) + "px"
    result["font-weight"] = "${font.weight}"
    result["font-style"] = if (font.italic) {
        "italic"
    } else {
        "normal"
    }
    result["line-height"] = mermaidJsNumberString(font.lineHeight)
    result["letter-spacing"] = mermaidJsNumberString(font.letterSpacing) + "px"
    result["baseline-shift"] = mermaidJsNumberString(-font.baselineShift) + "px"
    result["font-kerning"] = "auto"
    result["fill"] = "black"
    result["stroke"] = "none"
    result["color"] = "black"
    return result
}

internal func mermaidStyleKey(values: HashMap<String, String>, geometry: Bool): String {
    let names = ArrayList<String>()
    for ((name, _) in values) {
        if (!name.startsWith("--") && mermaidStyleGeometry(name) == geometry) {
            names.add(name)
        }
    }
    let ordered = names.toArray();
    sort(ordered)
    let out = StringBuilder()
    for (name in ordered) {
        out.append(mermaidConfigField(name));
        out.append(mermaidConfigField(values[name]))
    }
    return out.toString()
}

// All selectors consume the fixed HTML SVG consumer's case/escape semantics.
// The family supplies actual physical facets before measuring; no DOM is read.
public class MermaidStyleResolver {
    private let declarations = ArrayList<MermaidStyleDeclaration>()
    private let baseFont: MermaidFontStyle
    private let rejectedBaseFamily: Bool
    private let baseFontSpan: ?MermaidSourceSpan
    private let baseLineHeightExplicit: Bool
    private let dynamicPaint: Bool
    private let hostVariables: HashMap<String, String>
    public MermaidStyleResolver(options: MermaidRenderOptions, rules!: Array<MermaidStyleRule> = [],
        baseFont!: MermaidFontStyle = MermaidFontStyle(lineHeight: 1.5), lineHeightExplicit!: Bool = false,
        baseFontSpan!: ?MermaidSourceSpan = None, allowExplicitSvgRoot!: Bool = false) {
        let safeFamily = mermaidStyleFontFamily(baseFont.family)
        this.rejectedBaseFamily = safeFamily.isNone()
        this.baseFontSpan = baseFontSpan
        this.baseFont = mermaidStyleFontWithFamily(baseFont, safeFamily.getOrDefault({=> "Arial"}))
        hostVariables = options.resolvedVariables
        if (!options.cssVariables) {
            for ((name, value) in options.tokens.variables()) {
                if (!hostVariables.contains(name)) {
                    hostVariables[name] = value
                }
            }
        }
        dynamicPaint = options.cssVariables
        baseLineHeightExplicit = lineHeightExplicit
        let context = options.sourceContext
        let config = context.map({item => item.config}).getOrDefault({=> options.config})
        if (let Some(css) <- config.themeCSS) {
            let span: ?MermaidSourceSpan = if (let Some(ctx) <- context) {
                if (let Some(declaration) <- ctx.declaration("themeCSS")) {
                    declaration.span
                } else {
                    None
                }
            } else {
                None
            }
            let entries = mermaidCssDeclarations(css)
            let scheme: ?Bool = config.darkMode
            let namespace = "#" + mermaidCssIdentifier(options.idPrefix)
            var order: Int64 = 0
            for (declaration in entries) {
                var rootAllowed = true
                for (peer in entries) {
                    if (peer.scope == declaration.scope &&
                        !(["font-family", "font-size", "fill"].contains(peer.name) || peer.name.startsWith("--"))) {
                        rootAllowed = false
                    }
                }
                declarations.add(
                    MermaidStyleDeclaration(mermaidCssThemeSelector(declaration.scope, namespace, rootAllowed,
                        allowExplicitSvgRoot: allowExplicitSvgRoot), order,
                        span, declaration,
                        condition: mermaidCssScopeCondition(declaration.scope, options.availableWidth, scheme)))
                order++
            }
        }
        let indices = Array<Int64>(rules.size, {index => index})
        sort(indices, lessThan: {
            left, right => rules[left].order < rules[right].order || (rules[left].order == rules[right].order && left <
                right)
        })
        var nextOrder = Int64(declarations.size)
        for (index in indices) {
            let rule = rules[index]
            for (declaration in mermaidCssDeclarations(".mmd-inline{" + rule.declarations + "}")) {
                if (declaration.scope == mermaidConfigField(".mmd-inline")) {
                    declarations.add(
                        MermaidStyleDeclaration(rule.selector, nextOrder, Some(rule.span),
                            MermaidCssDeclaration("", declaration.name, declaration.value,
                                startByte: declaration.startByte, endByte: declaration.endByte)))
                    nextOrder++
                }
            }
        }
    }
    internal func mayMatchProperty(element: MermaidStyleElement, name: String): Bool {
        for (entry in declarations) {
            if (entry.declaration.name != name || entry.condition == Some(false)) {
                continue
            }
            let result = entry.compiled.matchElement(element)
            if (result.matches || result.pending) {
                return true
            }
        }
        return false
    }
    protected func hasProperty(name: String): Bool {
        for (entry in declarations) {
            if (entry.declaration.name == name) {
                return true
            }
        };
        return false
    }
    public func resolve(element: MermaidStyleElement, inherited!: ?MermaidComputedStyle = None,
        inlineStyle!: String = "", presentation!: HashMap<String, String> = HashMap<String, String>(),
        finalPaint!: Bool = false, span!: ?MermaidSourceSpan = None): MermaidComputedStyle {
        return compute(element, inherited, mermaidStyleInlineDeclarations(inlineStyle), presentation, finalPaint, true,
            span, if (finalPaint) {
                inherited
            } else {
                None
            })
    }
    protected func inlineFrame(inherited: MermaidComputedStyle, inlineStyle: String,
        presentation: HashMap<String, String>, span!: ?MermaidSourceSpan = None): MermaidComputedStyle {
        return compute(MermaidStyleElement("source-markup"), Some(inherited),
            mermaidStyleInlineDeclarations(inlineStyle), presentation, false, false, span, None)
    }
    protected func resolveThemePresentation(element: MermaidStyleElement, properties!: HashMap<String, String>,
        declarations!: HashMap<String, Array<MermaidConfigDeclaration>>, inherited!: ?MermaidComputedStyle = None): MermaidComputedStyle {
        return compute(element, inherited, [], properties, false, true, None, None,
            presentationDeclarations: Some(declarations))
    }
    internal func resolveCompiled(element: MermaidStyleElement, inherited: ?MermaidComputedStyle,
        declarations: Array<MermaidCssDeclaration>, presentation: HashMap<String, String>, span: ?MermaidSourceSpan,
        geometry!: ?MermaidComputedStyle = None, includeRules!: Bool = true,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None): MermaidComputedStyle {
        return compute(element, inherited, declarations, presentation, geometry.isSome(), includeRules, span, geometry,
            presentationDeclarations: presentationDeclarations)
    }
    internal func resolveGeometryCompiled(element: MermaidStyleElement, inherited: ?MermaidComputedStyle,
        declarations: Array<MermaidCssDeclaration>, presentation: HashMap<String, String>, span: ?MermaidSourceSpan,
        includeRules!: Bool = true, presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None): MermaidComputedStyle {
        return compute(element, inherited, declarations, presentation, false, includeRules, span, None,
            geometryPhase: true, presentationDeclarations: presentationDeclarations)
    }
    private func compute(element: MermaidStyleElement, inherited: ?MermaidComputedStyle,
        inlineDeclarations: Array<MermaidCssDeclaration>, presentation: HashMap<String, String>, finalPaint: Bool,
        includeRules: Bool, sourceSpan: ?MermaidSourceSpan, frozen: ?MermaidComputedStyle, geometryPhase!: Bool = false,
        presentationDeclarations!: ?HashMap<String, Array<MermaidConfigDeclaration>> = None): MermaidComputedStyle {
        let rawParentFont = frozen
            .map({value => value.font})
            .getOrDefault({=> inherited.map({value => value.font}).getOrDefault({=> baseFont})})
        let parentFamily = mermaidStyleFontFamily(rawParentFont.family)
        let parentFont = mermaidStyleFontWithFamily(rawParentFont, parentFamily.getOrDefault({=> "Arial"}))
        let initial = mermaidStyleInitialProperties();
        let values = mermaidStyleProperties(baseFont)
        for ((name, value) in hostVariables) {
            if (name.startsWith("--")) {
                values[name] = value
            }
        }
        if (inherited.isSome()) {
            values["baseline-shift"] = "0px"
        }
        if (let Some(parent) <- inherited) {
            for ((name, value) in parent.properties) {
                if (mermaidStyleInherited(name)) {
                    values[name] = value
                }
            }
        }
        if (let Some(geometry) <- frozen) {
            for ((name, value) in geometry.properties) {
                if (mermaidStyleGeometry(name)) {
                    values[name] = value
                }
            }
        }
        let selected = HashMap<String, MermaidStyleCandidate>();
        let pendingVariables = HashMap<String, MermaidStyleCandidate>();
        var reservePendingStroke = false;
        let pendingStroke = HashMap<String, MermaidStyleCandidate>();
        let diagnostics = ArrayList<MermaidDiagnostic>()
        let unpositioned = ArrayList<String>()
        if (rejectedBaseFamily) {
            mermaidStyleWarning(diagnostics, unpositioned, "style.font-family",
                "Invalid base font-family list; retained the valid inherited/default family", baseFontSpan)
        }
        if (parentFamily.isNone()) {
            mermaidStyleWarning(diagnostics, unpositioned, "style.font-family",
                "Invalid inherited font-family facts; retained the default family", None)
        }
        for ((name, value) in presentation) {
            if (geometryPhase && mermaidStyleKnownProperty(name) && !mermaidStyleGeometryRead(name) &&
                !name.startsWith("--")) {
                continue
            }
            if (finalPaint && mermaidStyleGeometry(name)) {
                continue
            }
            if (name == "font-family" && !mermaidStyleSpecifiedValid(name, value)) {
                mermaidStyleWarning(diagnostics, unpositioned, "style.font-family",
                    "Invalid presentation font-family; retained the valid inherited/default family",
                    mermaidStylePresentationSpan(name, presentationDeclarations, sourceSpan))
                continue
            }
            selected[name] = MermaidStyleCandidate(mermaidStyleCanonicalValue(name, value), false,
                MermaidCssSpecificity(0, 0, 0), false, -1,
                mermaidStylePresentationSpan(name, presentationDeclarations, sourceSpan))
        }
        for (entry in declarations) {
            if (!includeRules) {
                break
            }
            let declaration = entry.declaration
            if (geometryPhase && mermaidStyleKnownProperty(declaration.name) &&
                !mermaidStyleGeometryRead(declaration.name) && !declaration.name.startsWith("--")) {
                continue
            }
            // A compiled stylesheet scope is decoded once here; at-rules need
            // explicit static host facts and never survive into output as raw CSS.
            let scope = entry.selector
            let matchResult = entry.compiled.matchElement(element)
            if (!matchResult.valid) {
                mermaidStyleWarning(diagnostics, unpositioned, "style.selector",
                    "Unsupported or invalid static selector: " + scope, entry.span);
                continue
            }
            if (entry.condition == Some(false)) {
                continue
            }
            if (entry.condition.isNone() && (matchResult.matches || matchResult.pending)) {
                mermaidStyleWarning(diagnostics, unpositioned, "style.condition",
                    "Conditional rule requires an unavailable static host fact or unsupported condition", entry.span)
                continue
            }
            if (matchResult.pending) {
                if (geometryPhase && declaration.name == "stroke" && mermaidStyleSpecifiedValid("stroke",
                    declaration.valueWithoutPriority)) {
                    choose(pendingStroke, "stroke",
                        MermaidStyleCandidate(declaration.valueWithoutPriority, declaration.important,
                            matchResult.specificity, false, entry.order, entry.span))
                }
                if (!finalPaint && declaration.name.startsWith("--")) {
                    choose(pendingVariables, declaration.name,
                        MermaidStyleCandidate(declaration.valueWithoutPriority, declaration.important,
                            matchResult.specificity, false, entry.order, entry.span))
                }
                if (mermaidStyleGeometryRead(declaration.name)) {
                    if (!finalPaint && declaration.name != "stroke") {
                        mermaidStyleWarning(diagnostics, unpositioned, "style.selector-layout-attribute",
                            "Geometry declaration depends on a layout-generated selector attribute: " + declaration.name,
                            entry.span)
                    }
                } else if (finalPaint) {
                    mermaidStyleWarning(diagnostics, unpositioned, "style.selector-unresolved",
                        "Paint selector still depends on an unavailable generated attribute: " + declaration.name,
                        entry.span)
                }
                continue
            }
            if (!matchResult.matches || (finalPaint && mermaidStyleGeometry(declaration.name))) {
                continue
            }
            if (!mermaidStyleKnownProperty(declaration.name) && !finalPaint) {
                mermaidStyleWarning(diagnostics, unpositioned, "style.property",
                    "CSS property has no static SVG consumer: " + declaration.name, entry.span)
            }
            let candidate = MermaidStyleCandidate(declaration.valueWithoutPriority, declaration.important,
                matchResult.specificity, false, entry.order, entry.span)
            if (mermaidStyleSpecifiedValid(declaration.name, candidate.value)) {
                choose(selected, declaration.name, candidate)
            } else {
                mermaidStyleWarning(diagnostics, unpositioned, "style.value",
                    "Invalid declaration retained lower cascade value: " + declaration.name, candidate.span)
            }
        }
        for (declaration in inlineDeclarations) {
            let declarationSpan = if (declaration.originalSpanKnown) {
                declaration.originalSpan
            } else {
                sourceSpan
            }
            if (geometryPhase && mermaidStyleKnownProperty(declaration.name) &&
                !mermaidStyleGeometryRead(declaration.name) && !declaration.name.startsWith("--")) {
                continue
            }
            if (finalPaint && mermaidStyleGeometry(declaration.name)) {
                continue
            }
            if (!mermaidStyleKnownProperty(declaration.name) && !finalPaint) {
                mermaidStyleWarning(diagnostics, unpositioned, "style.property",
                    "Inline CSS property has no static SVG consumer: " + declaration.name, declarationSpan)
            }
            let candidate = MermaidStyleCandidate(declaration.valueWithoutPriority, declaration.important,
                MermaidCssSpecificity(0, 0, 0), true, 0, declarationSpan)
            if (mermaidStyleSpecifiedValid(declaration.name, candidate.value)) {
                choose(selected, declaration.name, candidate)
            } else {
                mermaidStyleWarning(diagnostics, unpositioned, "style.value",
                    "Invalid inline declaration retained lower cascade value: " + declaration.name, candidate.span)
            }
        }
        if (geometryPhase) {
            if (let Some(candidate) <- pendingStroke.get("stroke")) {
                let potentialWins = selected
                    .get("stroke")
                    .map({lower => candidate.wins(lower)})
                    .getOrDefault({=> true})
                if (potentialWins && mermaidCssKeyword(candidate.value) != Some("none")) {
                    reservePendingStroke = true
                    mermaidStyleWarning(diagnostics, unpositioned, "style.selector-layout-attribute",
                        "Stroke presence depends on a layout-generated selector attribute", candidate.span)
                }
            }
        }
        // Custom values are computed in their declaring element, before
        // inheritance. The same substitute function records actual read paths.
        let customFacts = mermaidComputeCustomProperties(values, selected, inherited, pendingVariables)
        var strokeInherits = selected.get("stroke").isNone()
        for ((name, candidate) in selected) {
            if (name == "stroke") {
                strokeInherits = false
            }
            if (name.startsWith("--")) {
                continue
            }
            let usedVariables = ArrayList<String>()
            if (let Some(expanded) <- mermaidCssSubstitute(candidate.value, values,
                preserveHostPaint: dynamicPaint && !mermaidStyleGeometry(name) && !(geometryPhase && name == "stroke"),
                usedVariables: Some(usedVariables))) {
                let computed = mermaidCssValueTokens(expanded, mermaidCssTokens(expanded))
                let keyword = mermaidCssKeyword(computed).getOrDefault({=> ""})
                if (keyword == "inherit" || (["unset", "revert", "revert-layer"].contains(keyword) &&
                    mermaidStyleInherited(name))) {
                    if (name == "stroke") {
                        strokeInherits = true
                    }
                    if (let Some(parent) <- inherited) {
                        if (let Some(value) <- parent.properties.get(name)) {
                            values[name] = value
                        } else if (let Some(value) <- initial.get(name)) {
                            values[name] = value
                        } else {
                            values.remove(name)
                        }
                    } else if (let Some(value) <- initial.get(name)) {
                        values[name] = value
                    } else {
                        values.remove(name)
                    }
                } else if (["initial", "unset", "revert", "revert-layer"].contains(keyword)) {
                    if (let Some(value) <- initial.get(name)) {
                        values[name] = value
                    } else {
                        values.remove(name)
                    }
                } else if (mermaidStyleSpecifiedValid(name, computed)) {
                    values[name] = mermaidStyleCanonicalValue(name, computed)
                } else {
                    if (name == "stroke") {
                        strokeInherits = true
                    }
                    // Invalid at computed-value time inherits/initializes; it does
                    // not revive a lower declaration in this element's cascade.
                    mermaidStyleWarning(diagnostics, unpositioned, "style.computed-value",
                        "CSS value became invalid after substitution: " + name, candidate.span)
                }
            } else {
                if (name == "stroke") {
                    strokeInherits = true
                }
                var requiresHostFacts = false
                for (variable in usedVariables) {
                    if (let Some(facts) <- customFacts.get(variable)) {
                        for (fact in facts) {
                            if (fact.code == "style.custom-property-host") {
                                requiresHostFacts = true
                            }
                        }
                    }
                }
                if (geometryPhase && name == "stroke" && requiresHostFacts) {
                    reservePendingStroke = true
                }
                if (!requiresHostFacts) {
                    mermaidStyleWarning(diagnostics, unpositioned, "style.variable",
                        "Unresolved or cyclic CSS value: " + name, candidate.span)
                }
            }
            let warned = HashSet<String>()
            for (variable in usedVariables) {
                if (let Some(facts) <- customFacts.get(variable)) {
                    for (fact in facts) {
                        if (fact.code.startsWith("style.selector-layout-variable") &&
                            !(!finalPaint && mermaidStyleGeometryRead(name))) {
                            continue
                        }
                        if (geometryPhase && name == "stroke" && fact.code.startsWith("style.selector-layout-variable")) {
                            reservePendingStroke = true
                        }
                        let key = mermaidCustomFactKey(fact)
                        if (warned.contains(key)) {
                            continue
                        };
                        warned.add(key)
                        let message = if (fact.code == "style.selector-layout-variable-cycle") {
                            "Geometry reads an invalid/cyclic custom property affected by a potentially winning layout-dependent definition: " +
                                name + " via " + fact.name
                        } else if (fact.code == "style.selector-layout-variable") {
                            "Geometry declaration reads a variable whose winning value depends on a layout-generated selector attribute: " +
                                name + " via " + fact.name
                        } else {
                            "Custom property requires resolved host variable facts before it can be inherited: " + name +
                                " via " + fact.name
                        }
                        mermaidStyleWarning(diagnostics, unpositioned, fact.code, message, fact.span)
                    }
                }
            }
        }
        let rawFamily = values.get("font-family").getOrDefault({=> parentFont.family})
        if (let Some(family) <- mermaidStyleFontFamily(rawFamily)) {
            values["font-family"] = family
        } else {
            values["font-family"] = parentFont.family
            if (parentFamily.isSome() || selected.contains("font-family")) {
                mermaidStyleWarning(diagnostics, unpositioned, "style.font-family",
                    "Invalid computed font-family list; retained the valid inherited/default family",
                    selected.get("font-family").flatMap({candidate => candidate.span}))
            }
        }
        let font = if (finalPaint) {
            parentFont
        } else {
            mermaidStyleFont(values, parentFont, diagnostics, unpositioned, selected)
        }
        let color = values.get("color").getOrDefault({=> "black"})
        for (name in ["fill", "stroke"]) {
            if (let Some(value) <- values.get(name)) {
                if (value.toAsciiLower() == "currentcolor") {
                    values[name] = color
                }
            }
        }
        if (!geometryPhase && !dynamicPaint) {
            // A selected static paint must have a finite concrete projection.
            // Ordinary spellings remain stable; modern functions materialize the
            // accepted shared color math, without another parser/table.
            for (name in ["color", "fill", "stroke", "text-decoration-color"]) {
                if (let Some(value) <- values.get(name)) {
                    let current = if (name == "color") {
                        Some(inherited.flatMap({parent => parent.properties.get("color")}).getOrDefault({=> "black"}))
                    } else {
                        values.get("color")
                    }
                    let resolved = mermaidResolveOutputPaint(value, variables: values,
                        facts: MermaidStaticColorFacts(currentColor: current))
                    if (!resolved.valid || resolved.requiresFacts || resolved.rgba.isNone()) {
                        let origin = selected.get(name).flatMap({candidate => candidate.span})
                        let position = origin
                            .map({span => " [bytes ${span.startByte}..${span.endByte}]"})
                            .getOrDefault({=> ""})
                        throw IllegalArgumentException(
                            "style.paint" + position + ": Selected static " + name + " has no resolved finite paint: " + resolved
                                .reason)
                    }
                    if (!mermaidOutputOrdinaryPaint(value)) {
                        values[name] = resolved.rgba.getOrThrow()
                    }
                }
            }
        }
        let actualStrokePresence = if (mermaidCssKeyword(values.get("stroke").getOrDefault({=> "none"})) == Some("none")) {
            "0"
        } else {
            "1"
        }
        // A child with no own stroke inherits its parent's conservative
        // presence reservation. An explicit none/initial declaration does not.
        if (geometryPhase && strokeInherits &&
            inherited.flatMap({parent => parent.properties.get("stroke-ink-enabled")}) == Some("1")) {
            reservePendingStroke = true
        }
        let reservedStroke = frozen.flatMap({value => value.properties.get("stroke-ink-enabled")})
        if (finalPaint && reservedStroke == Some("0") && actualStrokePresence == "1") {
            // A missed/late inherited paint must not silently escape bounds.
            // This element had no reserved stroke ink; keep the actual output
            // none while reporting the true winning source, if available.
            values["stroke"] = "none"
            mermaidStyleWarning(diagnostics, unpositioned, "style.stroke-layout",
                "Final stroke needs unreserved ink; retained the prepared stroke-free paint",
                if (let Some(candidate) <- selected.get("stroke")) {
                    candidate.span
                } else {
                    inherited.flatMap({parent => parent.propertySourceSpan("stroke")})
                })
        }
        values["stroke-ink-enabled"] = if (geometryPhase && reservePendingStroke) {
            "1"
        } else if (finalPaint) {
            reservedStroke.getOrDefault({=> actualStrokePresence})
        } else {
            actualStrokePresence
        }
        let parentDominant = inherited.map({value => value.dominantBaseline}).getOrDefault({=> "alphabetic"})
        let specifiedDominant = mermaidCssKeyword(values.get("dominant-baseline").getOrDefault({=> "auto"}))
            .getOrDefault({=> "auto"})
        let dominant = if (["auto", "no-change", "reset-size"].contains(specifiedDominant)) {
            parentDominant
        } else if (specifiedDominant == "use-script") {
            "alphabetic"
        } else {
            specifiedDominant
        }
        let alignment = mermaidCssKeyword(values.get("alignment-baseline").getOrDefault({=> "auto"})).getOrDefault(
            {=> "auto"})
        let effective = if (alignment == "auto") {
            dominant
        } else if (alignment == "baseline") {
            parentDominant
        } else {
            alignment
        }
        let result = MermaidComputedStyle(font, values,
            dominantBaseline: frozen.map({value => value.dominantBaseline}).getOrDefault({=> dominant}),
            effectiveBaseline: frozen.map({value => value.effectiveBaseline}).getOrDefault({=> effective}),
            diagnostics: diagnostics.toArray(), unpositionedWarnings: unpositioned.toArray(),
            lineHeightExplicit: selected.contains("line-height") ||
                inherited.map({value => value.lineHeightExplicit}).getOrDefault({=> baseLineHeightExplicit}),
            geometryIdentity: if (finalPaint) {
                frozen.map({value => value.geometryIdentity}).getOrDefault({=> mermaidStyleKey(values, true)})
            } else {
                mermaidStyleKey(values, true) + mermaidConfigField(effective)
            }, paintIdentity: mermaidStyleKey(values, false))
        let propertyOrigins = HashMap<String, ?MermaidSourceSpan>()
        for ((name, candidate) in selected) {
            propertyOrigins[name] = candidate.span
        }
        result.installPropertyOrigins(propertyOrigins)
        result.installCustomReadFacts(customFacts)
        let ownCustom = HashMap<String, String>()
        for ((name, candidate) in selected) {
            if (name.startsWith("--") && !["--_bg", "--_fg", "--_m", "--_l", "--_s", "--_a", "--_b", "--_c"].contains(
                name)) {
                ownCustom[name] = (values.get(name) ?? candidate.value) + if (candidate.important) {
                    "!important"
                } else {
                    ""
                }
            }
        }
        result.installSpecifiedCustomProperties(ownCustom)
        return result
    }
    private func choose(selected: HashMap<String, MermaidStyleCandidate>, name: String, candidate: MermaidStyleCandidate): Unit {
        if (let Some(previous) <- selected.get(name)) {
            if (!candidate.wins(previous)) {
                return
            }
        }
        selected[name] = candidate
    }
}

internal func mermaidStyleFont(values: HashMap<String, String>, inherited: MermaidFontStyle,
    diagnostics: ArrayList<MermaidDiagnostic>, unpositioned: ArrayList<String>,
    selected: HashMap<String, MermaidStyleCandidate>): MermaidFontStyle {
    var size = inherited.size;
    var lineHeight = inherited.lineHeight;
    var spacing = inherited.letterSpacing
    var shift = inherited.baselineShift;
    var weight = Float64(inherited.weight)
    if (let Some(raw) <- values.get("font-size")) {
        let absolute = mermaidStyleAbsoluteSize(mermaidCssKeyword(raw).getOrDefault({=> ""}))
        if (let Some(keywordSize) <- absolute) {
            size = keywordSize
        } else if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "smaller") {
            size = inherited.size / 1.2
        } else if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "larger") {
            size = inherited.size * 1.2
        } else if (let Some(v) <- mermaidCssLength(raw, parentFontSize: inherited.size,
            percentBase: Some(inherited.size), variables: values)) {
            size = if (mermaidStyleIsMath(raw)) {
                max(0.0, v)
            } else {
                v
            }
        } else {
            mermaidStyleWarning(diagnostics, unpositioned, "style.font-size",
                "Font size could not be resolved before measurement",
                selected.get("font-size").map({value => value.span}).getOrDefault({=> None}))
        }
    }
    if (let Some(raw) <- values.get("font-weight")) {
        if (let Some(v) <- mermaidCssFontWeightValue(MermaidCssNumber.Text(raw), parentWeight: Float64(inherited.weight))) {
            weight = v
        } else {
            mermaidStyleWarning(diagnostics, unpositioned, "style.font-weight",
                "Font weight could not be resolved before measurement",
                selected.get("font-weight").map({value => value.span}).getOrDefault({=> None}))
        }
    }
    if (let Some(raw) <- values.get("letter-spacing")) {
        if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "normal") {
            spacing = 0.0
        } else if (let Some(v) <- mermaidCssLength(raw, parentFontSize: size, variables: values)) {
            spacing = v
        } else {
            mermaidStyleWarning(diagnostics, unpositioned, "style.letter-spacing",
                "Tracking could not be resolved before measurement",
                selected.get("letter-spacing").map({value => value.span}).getOrDefault({=> None}))
        }
    }
    if (let Some(raw) <- values.get("baseline-shift")) {
        if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "baseline") {
            shift = 0.0
        } else if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "sub" ||
            mermaidCssKeyword(raw).getOrDefault({=> ""}) == "super") {
            // Preserve the keyword for the actual SVG host's font baseline
            // tables. This numeric compatibility projection bounds its ink;
            // exact keyword shaping is not claimed for arbitrary host fonts.
            shift = inherited.size * (if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "sub") {
                0.5
            } else {
                -0.5
            })
        } else if (let Some(v) <- mermaidCssLength(raw, parentFontSize: size, percentBase: Some(size), variables: values)) {
            shift = -v
        } else {
            mermaidStyleWarning(diagnostics, unpositioned, "style.baseline-shift",
                "Baseline shift could not be resolved before measurement",
                selected.get("baseline-shift").map({value => value.span}).getOrDefault({=> None}))
        }
    }
    if (let Some(raw) <- values.get("line-height")) {
        if (mermaidCssKeyword(raw).getOrDefault({=> ""}) == "normal") {
            lineHeight = 1.2
        } else if (let Some(expanded) <- mermaidCssSubstitute(raw, values)) {
            if (let Some(q) <- MermaidCssTokenLengthReader(expanded, size, 16.0, Some(size)).read()) {
                let nonnegative = if (mermaidStyleIsMath(raw)) {
                    max(0.0, q.value)
                } else {
                    q.value
                }
                if (nonnegative >= 0.0) {
                    lineHeight = if (q.dimension == 0) {
                        nonnegative
                    } else if (size == 0.0) {
                        0.0
                    } else {
                        nonnegative / size
                    }
                    values["line-height"] = mermaidJsNumberString(nonnegative) + (if (q.dimension == 0) {
                        ""
                    } else {
                        "px"
                    })
                }
            }
        }
    }
    values["font-size"] = mermaidJsNumberString(size) + "px"
    values["font-weight"] = mermaidJsNumberString(weight)
    values["letter-spacing"] = mermaidJsNumberString(spacing) + "px"
    let baseline = mermaidCssKeyword(values.get("baseline-shift").getOrDefault({=> "baseline"})).getOrDefault({=> ""})
    if (baseline != "sub" && baseline != "super") {
        values["baseline-shift"] = mermaidJsNumberString(-shift) + "px"
    }
    let family = values.get("font-family").getOrDefault({=> inherited.family})
    return MermaidFontStyle(family: family, size: size, weight: Int64(weight),
        italic: mermaidStyleFontKind(values.get("font-style").getOrDefault({=> "normal"})) != "normal",
        monospace: inherited.monospace, lineHeight: lineHeight, letterSpacing: spacing, baselineShift: shift)
}

internal func mermaidStyleAbsoluteSize(value: String): ?Float64 {
    return match (value) {
        case "xx-small" => Some(9.0)
        case "x-small" => Some(10.0)
        case "small" => Some(13.0)
        case "medium" => Some(16.0)
        case "large" => Some(18.0)
        case "x-large" => Some(24.0)
        case "xx-large" => Some(32.0)
        case "xxx-large" => Some(48.0)
        case _ => None
    }
}

internal func mermaidStyleInlineDeclarations(raw: String): Array<MermaidCssDeclaration> {
    let result = ArrayList<MermaidCssDeclaration>()
    for (declaration in mermaidCssDeclarations(".mmd-inline{" + raw + "}")) {
        if (declaration.scope == mermaidConfigField(".mmd-inline")) {
            result.add(declaration)
        }
    }
    return result.toArray()
}

internal func mermaidStyleInitialProperties(): HashMap<String, String> {
    let result = mermaidStyleProperties(MermaidFontStyle())
    result["font-family"] = "serif"
    result["line-height"] = "normal"
    result["dominant-baseline"] = "auto"
    result["alignment-baseline"] = "auto"
    result["text-anchor"] = "start"
    result["opacity"] = "1"
    result["visibility"] = "visible"
    result["display"] = "inline"
    return result
}

internal func mermaidStyleDeclaredInline(inputs: Array<(String, ?MermaidSourceSpan)>): Array<MermaidCssDeclaration> {
    let result = ArrayList<MermaidCssDeclaration>()
    for (input in inputs) {
        for (declaration in mermaidStyleInlineDeclarations(input[0])) {
            result.add(
                MermaidCssDeclaration(declaration.scope, declaration.name, declaration.value,
                    startByte: declaration.startByte, endByte: declaration.endByte, originalSpan: input[1],
                    originalSpanKnown: true))
        }
    }
    return result.toArray()
}
