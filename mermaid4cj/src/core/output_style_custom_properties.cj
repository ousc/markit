package mermaid4cj.core

import std.collection.{ArrayList, HashMap, HashSet}

// Flat computed read provenance, not a variable graph. These request-only facts
// are stripped from every cacheable styled label snapshot after preparation.
protected class MermaidCustomReadFact {
    protected let code: String
    protected let name: String
    protected let span: ?MermaidSourceSpan
    protected MermaidCustomReadFact(code: String, name: String, span: ?MermaidSourceSpan) {
        this.code = code
        this.name = name
        this.span = span
    }
}

internal func mermaidCustomFactKey(value: MermaidCustomReadFact): String {
    return mermaidConfigField(if (value.code.startsWith("style.selector-layout-variable")) {
        "style.selector-layout-variable"
    } else {
        value.code
    }) + mermaidConfigField(value.name) + value
        .span
        .map({span => "${span.startByte}:${span.endByte}"})
        .getOrDefault({=> "unpositioned"})
}

internal func mermaidCustomAppendFacts(target: ArrayList<MermaidCustomReadFact>, facts: Array<MermaidCustomReadFact>): Unit {
    for (fact in facts) {
        var found = false
        for (previous in target) {
            if (mermaidCustomFactKey(previous) == mermaidCustomFactKey(fact)) {
                found = true
                break
            }
        }
        if (!found) {
            target.add(fact)
        }
    }
}

internal func mermaidComputeCustomProperties(values: HashMap<String, String>,
    selected: HashMap<String, MermaidStyleCandidate>, inherited: ?MermaidComputedStyle,
    pending: HashMap<String, MermaidStyleCandidate>): HashMap<String, Array<MermaidCustomReadFact>> {
    let inheritedFacts = inherited
        .map({parent => parent.customReadFacts()})
        .getOrDefault({=> HashMap<String, Array<MermaidCustomReadFact>>()})
    let facts = inheritedFacts.clone()
    let local = HashSet<String>()
    for ((name, candidate) in selected) {
        if (name.startsWith("--")) {
            facts.remove(name)
            let keyword = mermaidCssKeyword(candidate.value).getOrDefault({=> ""})
            if (["inherit", "unset", "revert", "revert-layer"].contains(keyword)) {
                if (let Some(parent) <- inherited) {
                    if (let Some(value) <- parent.properties.get(name)) {
                        values[name] = value
                    } else {
                        values.remove(name)
                    }
                    if (let Some(read) <- inheritedFacts.get(name)) {
                        facts[name] = read.clone()
                    }
                } else {
                    values.remove(name)
                }
            } else if (keyword == "initial") {
                values.remove(name)
            } else {
                values[name] = candidate.value
                local.add(name)
            }
        }
    }
    // CSS cycles invalidate the specified local graph before substitution.
    // Every local computation reads this same snapshot, never an iteration's
    // partially computed results. Inherited values were computed by the parent.
    let beforeCycles = values.clone()
    let baseFacts = facts.clone()
    let eligiblePending = HashMap<String, MermaidStyleCandidate>()
    for ((name, candidate) in pending) {
        let mayWin = selected.get(name).map({known => candidate.wins(known)}).getOrDefault({=> true})
        if (mayWin) {
            eligiblePending[name] = candidate
            let read = ArrayList<MermaidCustomReadFact>()
            if (let Some(previous) <- baseFacts.get(name)) {
                mermaidCustomAppendFacts(read, previous)
            }
            mermaidCustomAppendFacts(read, [MermaidCustomReadFact("style.selector-layout-variable", name, candidate.span)])
            baseFacts[name] = read.toArray()
        }
    }
    for ((name, _) in beforeCycles) {
        if (name.startsWith("--")) {
            let traversed = HashSet<String>()
            if (mermaidCssVariableCycle(name, name, beforeCycles, HashSet<String>(), readNames: Some(traversed))) {
                values.remove(name)
                // Preserve only provenance encountered by the existing cycle walk.
                // An invalidated alias must not hide a layout-dependent definition.
                let read = ArrayList<MermaidCustomReadFact>()
                if (let Some(previous) <- baseFacts.get(name)) {
                    mermaidCustomAppendFacts(read, previous)
                }
                for ((dependency, candidate) in eligiblePending) {
                    if (traversed.contains(dependency)) {
                        mermaidCustomAppendFacts(read,
                            [MermaidCustomReadFact("style.selector-layout-variable-cycle", dependency, candidate.span)])
                    }
                }
                if (!read.isEmpty()) {
                    baseFacts[name] = read.toArray()
                }
            }
        }
    }
    let specified = values.clone()
    for (name in local) {
        let read = ArrayList<MermaidCustomReadFact>()
        if (let Some(own) <- baseFacts.get(name)) {
            mermaidCustomAppendFacts(read, own)
        }
        let used = ArrayList<String>()
        let raw = specified.get(name)
        let computed = if (let Some(text) <- raw) {
            mermaidCssSubstitute(text, specified, usedVariables: Some(used))
        } else {
            None<String>
        }
        for (variable in used) {
            if (let Some(origin) <- baseFacts.get(variable)) {
                mermaidCustomAppendFacts(read, origin)
            }
            if (mermaidThemePaintVariable(variable) && !specified.contains(variable)) {
                mermaidCustomAppendFacts(read,
                    [MermaidCustomReadFact("style.custom-property-host", variable, selected[name].span)])
            }
        }
        var requiresHostFacts = false
        for (fact in read) {
            if (fact.code == "style.custom-property-host") {
                requiresHostFacts = true
            }
        }
        // A missing parent host value cannot be rebound by a child's local
        // definition. Retain the read fact, not an apparently computed alias.
        if (!requiresHostFacts) {
            if (let Some(value) <- computed) {
                values[name] = mermaidCssValueTokens(value, mermaidCssTokens(value))
            } else {
                values.remove(name)
            }
        } else {
            values.remove(name)
        }
        if (read.isEmpty()) {
            facts.remove(name)
        } else {
            facts[name] = read.toArray()
        }
    }
    // Potential local definitions also matter when the current value is missing
    // and a later consumer would otherwise silently select a var() fallback.
    for ((name, _) in pending) {
        let read = ArrayList<MermaidCustomReadFact>()
        if (let Some(current) <- facts.get(name)) {
            mermaidCustomAppendFacts(read, current)
        }
        if (let Some(potential) <- baseFacts.get(name)) {
            mermaidCustomAppendFacts(read, potential)
        }
        if (!read.isEmpty()) {
            facts[name] = read.toArray()
        }
    }
    return facts
}

internal func mermaidStyledStyleSnapshot(style: MermaidComputedStyle): MermaidComputedStyle {
    let properties = style.properties
    for ((name, _) in style.properties) {
        if (name.startsWith("--")) {
            properties.remove(name)
        }
    }
    return MermaidComputedStyle(style.font, properties, diagnostics: style.diagnostics,
        geometryIdentity: style.geometryIdentity, paintIdentity: style.paintIdentity,
        lineHeightExplicit: style.lineHeightExplicit, unpositionedWarnings: style.unpositionedWarnings,
        dominantBaseline: style.dominantBaseline, effectiveBaseline: style.effectiveBaseline)
}
