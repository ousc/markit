package mermaid4cj.svg

import mermaid4cj.svg.xml.XmlWriter
import std.collection.HashMap

// Shared SVG emission facade. Family renderers can keep their geometry logic
// while routing element names, classes and presentation attributes through one
// XML writer with the same escaping and duplicate-attribute checks.
public class MermaidSvgWriter {
    private let output: StringBuilder
    private let writer: XmlWriter
    private let tokens: MermaidSvgTokenTable

    public MermaidSvgWriter(output: StringBuilder, tokens!: MermaidSvgTokenTable = MermaidSvgTokenTable()) {
        this.output = output
        this.tokens = tokens
        writer = XmlWriter(output)
    }

    public func start(name: String, classes!: Array<String> = [], attributes!: HashMap<String, String> = HashMap<String, String>()): Unit {
        writer.start(name)
        if (!classes.isEmpty()) {
            var value = ""
            for (item in classes) {
                if (!value.isEmpty()) { value += " " }
                value += item
            }
            writer.attribute("class", value)
        }
        for ((key, value) in attributes) {
            writer.attribute(tokens.attributeName(key), value)
        }
    }

    public func attribute(key: String, value: String): Unit {
        writer.attribute(tokens.attributeName(key), value)
    }

    public func identifier(key: String, value: String): Unit {
        writer.identifier(tokens.attributeName(key), value)
    }

    public func text(value: String): Unit {
        writer.text(value)
    }

    public func raw(value: String): Unit {
        writer.finishStart()
        output.append(value)
    }

    public func end(): Unit {
        writer.end()
    }
}
