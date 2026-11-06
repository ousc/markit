package markit.plugins.commonmark.inline.html_inline

import std.collection.ArrayList
import markit.core.document.PersistentDocumentVersion
import markit.core.nodes.{RawSyntaxNode, PersistentTextPayload, MaterializableNodePayload}
import markit.plugins.standard.editing.StandardRenderPayload

// A render selection references existing immutable syntax records. It never
// reparents syntax, changes parser owners, or retains a second mutable AST.
public class HTMLInlineRenderGroup {
    private let selected: ?Array<RawSyntaxNode>
    public let node: RawSyntaxNode
    public HTMLInlineRenderGroup(node: RawSyntaxNode, children!: ?Array<RawSyntaxNode> = None) {
        this.node = node; selected = children.map({ values => values.clone() })
    }
    public prop children: ?Array<RawSyntaxNode> { get() { return selected.map({ values => values.clone() }) } }
}
private func htmlInlineRenderKind(node: RawSyntaxNode): String {
    let payload = node.payload
    if (payload is PersistentTextPayload) { return "Text" }
    if (let provider: StandardRenderPayload <- payload) { return provider.materializeRenderShallow().kind }
    if (let provider: MaterializableNodePayload <- payload) { return provider.materializeShallow().kind }
    throw IllegalArgumentException("HTML extraction requires a materializable syntax header")
}

// Exact existing extract semantics, restricted to the selected HTMLBlock's
// immediate paragraph headers. Giant Text values are never decoded here.
public func htmlBlockInlineRenderGroups(tree: PersistentDocumentVersion, ownerId: Int64): ?Array<HTMLInlineRenderGroup> {
    // This projection exists only for the actually registered HTMLInline hook.
    if (tree.exportProjection("HTMLInlinePlugin").isNone()) { return None }
    let optional = tree.raw(ownerId)
    if (optional.isNone()) { return None }; let owner = optional.getOrThrow()
    if (htmlInlineRenderKind(owner) != "HTMLBlock") { return None }
    let result = ArrayList<HTMLInlineRenderGroup>()
    for (i in 0..owner.childCount) {
        let child = owner.childAt(i)
        if (htmlInlineRenderKind(child) != "Paragraph") { result.add(HTMLInlineRenderGroup(child)); continue }
        let rest = ArrayList<RawSyntaxNode>(); let kinds = ArrayList<String>()
        for (at in 0..child.childCount) {
            let current = child.childAt(at); let kind = htmlInlineRenderKind(current)
            if (kind == "HTMLInline") { result.add(HTMLInlineRenderGroup(current)) }
            else { rest.add(current); kinds.add(kind) }
        }
        var start: Int64 = 0; var end = rest.size
        while (start < end && kinds[start] == "SoftBreak") { start += 1 }
        while (end > start && kinds[end - 1] == "SoftBreak") { end -= 1 }
        if (start < end) {
            let first = start
            let selected = Array<RawSyntaxNode>(end - first, { at => rest[first + at] })
            result.add(HTMLInlineRenderGroup(child, children: Some(selected)))
        }
    }
    return Some(result.toArray())
}
