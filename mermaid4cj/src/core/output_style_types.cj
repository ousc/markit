package mermaid4cj.core

import std.collection.HashMap

// Raw style facts are projected onto actual SVG targets by the family bridge.
public class MermaidStyleRule {
    public MermaidStyleRule(public let selector: String, public let declarations: String,
        public let span: MermaidSourceSpan, public let order: Int64) {}
}

// An ephemeral selector facet. This is not a second diagram semantic model.
public class MermaidStyleElement {
    private let values: HashMap<String, String>
    public let tag: String
    public let id: String
    private let classNames: Array<String>
    public let parent: ?MermaidStyleElement
    public let previousSibling: ?MermaidStyleElement
    public let index: Int64
    public let count: Int64
    private let pending: Array<String>
    private let pendingValues: Array<String>
    public MermaidStyleElement(tag: String, id!: String = "", classes!: Array<String> = [],
        attributes!: HashMap<String, String> = HashMap<String, String>(), parent!: ?MermaidStyleElement = None,
        previousSibling!: ?MermaidStyleElement = None, index!: Int64 = 1, count!: Int64 = 1,
        pendingAttributes!: Array<String> = [], pendingAttributeValues!: Array<String> = []) {
        this.tag = tag
        this.id = id
        this.classNames = classes.clone()
        values = attributes.clone()
        this.parent = parent
        this.previousSibling = previousSibling
        this.index = index
        this.count = count
        pending = pendingAttributes.clone()
        pendingValues = pendingAttributeValues.clone()
    }
    public prop pendingAttributeValues: Array<String> {
        get() {
            return pendingValues.clone()
        }
    }
    public prop pendingAttributes: Array<String> {
        get() {
            return pending.clone()
        }
    }
    public prop classes: Array<String> {
        get() {
            return classNames.clone()
        }
    }
    public prop attributes: HashMap<String, String> {
        get() {
            return values.clone()
        }
    }
}

public class MermaidComputedStyle {
    private var propertyOrigins = HashMap<String, ?MermaidSourceSpan>()
    protected func propertySourceSpan(name: String): ?MermaidSourceSpan {
        return propertyOrigins.get(name).flatMap({value => value})
    }
    internal func installPropertyOrigins(values: HashMap<String, ?MermaidSourceSpan>): Unit {
        propertyOrigins = values.clone()
    }
    private var specifiedCustom = HashMap<String, String>()
    protected prop specifiedCustomProperties: HashMap<String, String> {
        get() {
            return specifiedCustom.clone()
        }
    }
    internal func installSpecifiedCustomProperties(values: HashMap<String, String>): Unit {
        specifiedCustom = values.clone()
    }

    private var customFacts = HashMap<String, Array<MermaidCustomReadFact>>()
    protected func customReadFacts(): HashMap<String, Array<MermaidCustomReadFact>> {
        let result = HashMap<String, Array<MermaidCustomReadFact>>()
        for ((name, value) in customFacts) {
            result[name] = value.clone()
        }
        return result
    }
    protected func installCustomReadFacts(facts: HashMap<String, Array<MermaidCustomReadFact>>): Unit {
        let result = HashMap<String, Array<MermaidCustomReadFact>>()
        for ((name, value) in facts) {
            result[name] = value.clone()
        }
        customFacts = result
    }
    private let values: HashMap<String, String>
    public let font: MermaidFontStyle
    public let diagnostics: Array<MermaidDiagnostic>
    public let geometryIdentity: String
    public let paintIdentity: String
    protected let dominantBaseline: String
    protected let effectiveBaseline: String
    protected let lineHeightExplicit: Bool
    protected let unpositionedWarnings: Array<String>
    public MermaidComputedStyle(font: MermaidFontStyle, properties: HashMap<String, String>,
        diagnostics!: Array<MermaidDiagnostic> = [], geometryIdentity!: String = "", paintIdentity!: String = "",
        lineHeightExplicit!: Bool = false, unpositionedWarnings!: Array<String> = [],
        dominantBaseline!: String = "alphabetic", effectiveBaseline!: String = "alphabetic") {
        this.dominantBaseline = dominantBaseline
        this.effectiveBaseline = effectiveBaseline
        this.font = font
        this.unpositionedWarnings = unpositionedWarnings.clone()
        this.lineHeightExplicit = lineHeightExplicit
        values = properties.clone()
        this.diagnostics = diagnostics.clone()
        this.geometryIdentity = geometryIdentity
        this.paintIdentity = paintIdentity
    }
    public prop properties: HashMap<String, String> {
        get() {
            return values.clone()
        }
    }
    // Internal single-key reads do not expose the mutable backing map.
    // Public properties continues to return its defensive snapshot.
    protected func readProperty(name: String): ?String {
        return values.get(name)
    }
    public func length(property: String, parentFontSize!: Float64 = 16.0, rootFontSize!: Float64 = 16.0,
        percentBase!: ?Float64 = None): ?Float64 {
        if (let Some(value) <- values.get(property)) {
            return mermaidCssLength(value, parentFontSize: parentFontSize, rootFontSize: rootFontSize,
                percentBase: percentBase, variables: values)
        }
        return None
    }
}
