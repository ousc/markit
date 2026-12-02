package mermaid4cj.svg

import std.collection.HashMap

// Shared vocabulary for family writers. Diagram geometry stays in each
// renderer, while SVG naming, presentation attributes and palette fallbacks
// are owned here so families emit the same contract.
public class MermaidSvgTokenTable {
    private let classes: HashMap<String, String>
    private let attributes: HashMap<String, String>
    private let seriesValues: Array<String>

    public MermaidSvgTokenTable() {
        classes = HashMap<String, String>()
        attributes = HashMap<String, String>()
        seriesValues = [
            "var(--mmd-series-1,#4c78a8)", "var(--mmd-series-2,#f58518)",
            "var(--mmd-series-3,#54a24b)", "var(--mmd-series-4,#e45756)",
            "var(--mmd-series-5,#72b7b2)", "var(--mmd-series-6,#eeca3b)",
            "var(--mmd-series-7,#b279a2)", "var(--mmd-series-8,#9d755d)"
        ]
        for ((key, value) in [
            ("edge", "edge"), ("node", "node"), ("label", "label"), ("title", "title"),
            ("subtitle", "subtitle"), ("lane", "cluster"), ("region", "region"),
            ("axis", "axis"), ("marker", "marker")
        ]) { classes[key] = value }
        for ((key, value) in [
            ("fill", "fill"), ("stroke", "stroke"), ("strokeWidth", "stroke-width"),
            ("fontSize", "font-size"), ("fontWeight", "font-weight"),
            ("textAnchor", "text-anchor"), ("fontStyle", "font-style"),
            ("fillOpacity", "fill-opacity"), ("strokeDasharray", "stroke-dasharray"),
            ("xmlSpace", "xml:space")
        ]) { attributes[key] = value }
    }

    public func className(key: String): String {
        return classes.get(key) ?? key
    }

    public func familyClass(family: String, key: String): String {
        return family + "-" + className(key)
    }

    public func attributeName(key: String): String {
        return attributes.get(key) ?? key
    }

    public func attribute(key: String, value: String): String {
        return " " + attributeName(key) + "=\"" + SvgEscaper.attribute(value) + "\""
    }

    public func series(index: Int64): String {
        let slot = if (index < 1) { 1 } else if (index > 8) { 8 } else { index }
        return seriesValues[slot - 1]
    }
}
