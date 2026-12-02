package mermaid4cj.svg.xml

import std.collection.{ArrayList, HashSet}

// Streams XML into the caller's buffer. Closing a pending start tag writes
// an empty element, while text or a child first opens its content.
protected class XmlWriter {
    private let output: StringBuilder
    private let inspectAttribute: ?((String) -> Unit)
    private let dropInvalid: Bool
    private let elements = ArrayList<String>()
    private let attributes = HashSet<String>()
    private var pendingStart = false

    protected XmlWriter(output: StringBuilder, inspectAttribute!: ?((String) -> Unit) = None, dropInvalid!: Bool=false) {
        this.output = output
        this.inspectAttribute = inspectAttribute
        this.dropInvalid=dropInvalid
    }

    protected func start(name: String): Unit {
        validateName(name)
        finishStart()
        attributes.clear()
        elements.add(name)
        output.append("<")
        output.append(name)
        pendingStart = true
    }

    protected func attribute(name: String, value: String): Unit {
        writeAttribute(name, value, true)
    }

    protected func identifier(name: String, value: String): Unit {
        writeAttribute(name, value, false)
    }

    private func writeAttribute(name: String, value: String, escapeApostrophe: Bool): Unit {
        if (!pendingStart) {
            throw IllegalStateException("XML attributes require a pending start tag")
        }
        validateName(name)
        if (attributes.contains(name)) {
            throw IllegalArgumentException("Duplicate XML attribute: " + name)
        }
        attributes.add(name)
        if (let Some(inspect) <- inspectAttribute) {
            inspect(value)
        }
        output.append(" ")
        output.append(name)
        output.append("=\"")
        appendEscapedXml(output, value, true, preserveWhitespace: true, escapeApostrophe: escapeApostrophe,dropInvalid:dropInvalid)
        output.append("\"")
    }

    protected func finishStart(): Unit {
        if (pendingStart) {
            output.append(">")
            pendingStart = false
        }
    }

    protected func text(value: String, escapeQuotes!: Bool = false): Unit {
        if (elements.isEmpty()) {
            throw IllegalStateException("XML text requires an open element")
        }
        finishStart()
        appendEscapedXml(output, value, false, preserveWhitespace: true, escapeQuotes: escapeQuotes,dropInvalid:dropInvalid)
    }

    // Insert only a completed fragment emitted by the same XML writer.
    protected func appendFragment(fragment: XmlWriter): Unit {
        if (elements.isEmpty() || !fragment.elements.isEmpty()) {
            throw IllegalStateException("XML fragment requires a parent and completed child elements")
        }
        finishStart()
        output.append(fragment.output)
    }

    protected func end(): Unit {
        if (elements.isEmpty()) {
            throw IllegalStateException("No XML element to close")
        }
        let name = elements[elements.size - 1]
        elements.remove(at: elements.size - 1)
        if (pendingStart) {
            output.append("/>")
            pendingStart = false
        } else {
            output.append("</")
            output.append(name)
            output.append(">")
        }
    }

    // SVG names use ASCII. Accept an optional namespace prefix followed by a
    // colon and reject characters that could escape the tag or attribute.
    private static func validateName(name: String): Unit {
        var start = true
        var prefixed = false
        for (index in 0..name.size) {
            let ch = name[index]
            if ((ch >= b'a' && ch <= b'z') || (ch >= b'A' && ch <= b'Z') || ch == b'_') {
                start = false
            } else if (!start && !prefixed && ch == b':') {
                start = true
                prefixed = true
            } else if (start || !((ch >= b'0' && ch <= b'9') || ch == b'-' || ch == b'.')) {
                throw IllegalArgumentException("Invalid SVG XML name: " + name)
            }
        }
        if (start) {
            throw IllegalArgumentException("Invalid SVG XML name: " + name)
        }
    }
}
