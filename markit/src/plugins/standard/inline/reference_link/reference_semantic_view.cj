package markit.plugins.standard.inline.reference_link

import std.collection.HashMap
import markit.core.nodes.{Node, TextNode}
import markit.core.inline.InlineUtils
import markit.plugins.standard.inline.link.LinkNode
import markit.plugins.standard.inline.image.ImageNode

private class ReferenceViewDefinition {
    public ReferenceViewDefinition(public let url: String, public let title: String,
        public let start: Int64, public let owner: Int64) {}
}

// Only selected grammar contributes headers. Visibility is applied later:
// definitions in a parsed but hidden language block retain the legacy scope.
public class ReferenceSemanticDefinitions {
    private let definitions = HashMap<String, ReferenceViewDefinition>()
    public func collect(node: Node): Unit {
        collect(node, { value: Node => value.sourceSpan.startByte })
    }
    public func collect(node: Node, order: (Node) -> Int64): Unit {
        if (let definition: ReferenceDefinitionNode <- node) {
            let key = normalizeReferenceLabel(definition.label)
            let candidate = ReferenceViewDefinition(definition.url, definition.title,
                order(definition), definition.id)
            let previous = definitions.get(key)
            if (previous.isNone() || candidate.start < previous.getOrThrow().start ||
                candidate.start == previous.getOrThrow().start && candidate.owner < previous.getOrThrow().owner) {
                definitions[key] = candidate
            }
        }
        for (child in node.children) { collect(child, order) }
    }
    public func apply(root: Node): Unit {
        var at: Int64 = 0
        while (at < root.children.size) {
            let old = root.children[at]
            let selected = semanticView(old)
            if (!refEq(old, selected)) { root.replaceChild(old, selected) }
            apply(selected); at += 1
        }
    }
    private func semanticView(node: Node): Node {
        if (node.string("refLabel").isNone()) { return node }
        // A missing link shortcut returns None in the source parser and has
        // no refLabel provenance. Only an actually recognized spelling reaches
        // this view; its selected definition may disappear or change.
        let definition = definitions.get(normalizeReferenceLabel(node.string("refLabel").getOrThrow()))
        let kind = if (definition.isNone()) { "Text" }
            else if (node.bool("refImage") ?? false) { "Image" } else { "Link" }
        let url = definition.map({ value => value.url }) ?? ""
        let title = definition.map({ value => InlineUtils.processEscapes(value.title) }) ?? ""
        let selected = referenceSemanticHeader(node, kind, url, title)
        if (kind != "Text") {
            for (child in node.children) { selected.addChild(child) }
        }
        return selected
    }
}

// Construct only the typed header. Children remain the original raw label
// facts, and the caller selects their already-captured IDs.
public func referenceSemanticHeader(node: Node, kind: String, url: String, title: String): Node {
    let text = InlineUtils.processEscapes(node.string("refText") ?? "")
    let content = if (kind == "Text") {
        InlineUtils.processEscapes(node.string("refRaw") ?? node.literal)
    } else { text }
    let result: Node = if (kind == "Link") {
        LinkNode(node.id, node.sourceSpan, content, url, title)
    } else if (kind == "Image") {
        ImageNode(node.id, node.sourceSpan, content, url, title)
    } else { TextNode(node.id, node.sourceSpan, content) }
    node.copyBaseToSemanticView(result)
    result.literal = content
    return result
}

public func pruneUnresolvedReferenceLabels(root: Node): Unit {
    if (root.kind == "Text" && root.string("refLabel").isSome()) {
        for (child in root.children) { child.parent = None }
        root.children.clear(); return
    }
    for (child in root.children) { pruneUnresolvedReferenceLabels(child) }
}
