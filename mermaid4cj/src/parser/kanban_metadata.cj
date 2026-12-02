package mermaid4cj.parser

import std.collection.HashMap

// Kanban metadata uses the same JSON-schema YAML reader as frontmatter.
protected func kanbanMetadata(id: String, source: String): HashMap<String, String> {
    let reader = MermaidYamlReader(if (source.contains("\n")) {
        source + "\n"
    } else {
        "{" + source + "}"
    })
    let doc = reader.parse()
    if (let Some(e) <- reader.error) {
        throw IllegalArgumentException("Metadata of \"" + id + "\" is not valid YAML. " + e.message)
    }
    let result = HashMap<String, String>()
    for (key in ["shape", "label", "icon", "assigned", "ticket", "priority"]) {
        if (let Some(value) <- doc.fields.get(key)) {
            if (value.kind == 0 || (value.kind == 3 && !value.flag) || (value.kind == 2 && (value.numeric ?? 0.0) == 0.0)) {
                continue
            }
            let text = reader.stringValue(value)
            if (!text.isEmpty()) {
                result[key] = text
            }
        }
    }
    return result
}
