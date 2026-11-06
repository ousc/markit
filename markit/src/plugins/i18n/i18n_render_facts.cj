package markit.plugins.i18n

import std.collection.{ArrayList, HashMap}
import markit.core.document.PersistentDocumentVersion
import markit.core.editing.{SourceAnchor, SourceVersionIdentity, AnchorAffinity}
import markit.core.inline.{InlineTextView, RopeInlineTextView}
import markit.core.nodes.{Node, RawSyntaxNode, PersistentTextPayload, MaterializableNodePayload}
import markit.plugins.standard.editing.StandardRenderPayload
import markit.plugins.standard.block.paragraph.ParagraphPayload
import markit.plugins.standard.block.list.ListPayload
import markit.plugins.standard.block.fenced_code_block.FencePayload
import markit.plugins.i18n.block.{I18nBlockPayload, I18nConditionalWindows}
import markit.plugins.gfm.block.BlockLineUtils
import markit.plugins.standard.inline.reference_link.referenceSemanticHeader
import markit.plugins.standard.inline.link.LinkNode
import markit.plugins.standard.inline.image.ImageNode

private let i18nRenderStrings = ["i18n_language", "i18n_target_language", "render", "baseSlug", "typstLabel"]
private let i18nRenderBools = ["force_block_paragraph", "i18n_tight_override", "i18n_translated_attachment", "i18n_nested_translated_attachment"]
private let i18nRenderInts = ["i18n_effective_indent", "slugOccurrence"]

// Only the output metadata and IDs survive capture. The temporary typed graph
// belongs to the existing emission/postprocess algorithm, never to this record.
private class I18nRenderedNode {
    public let children: Array<Int64>
    public let overridesChildren: Bool
    public let parent: ?Int64
    public let shown: Bool
    private let strings: Array<?String>
    private let bools: Array<?Bool>
    private let ints: Array<?Int64>
    private let slug: String
    private let kind: String
    private let reference: Bool
    private let url: String
    private let title: String
    private let start: SourceAnchor
    private let end: SourceAnchor
    public I18nRenderedNode(node: Node, tree: PersistentDocumentVersion) {
        children = Array<Int64>(node.children.size, { at => node.children[at].id })
        let raw = tree.raw(node.id)
        var same = raw.isSome() && raw.getOrThrow().childCount == children.size
        if (same) {
            for (at in 0..children.size) {
                if (raw.getOrThrow().childAt(at).identity.nodeId != children[at]) { same = false; break }
            }
        }
        overridesChildren = !same
        parent = node.parent.map({ value => value.id })
        shown = node.string("render") != Some("false")
        strings = Array<?String>(i18nRenderStrings.size, { at => node.string(i18nRenderStrings[at]) })
        bools = Array<?Bool>(i18nRenderBools.size, { at => node.bool(i18nRenderBools[at]) })
        ints = Array<?Int64>(i18nRenderInts.size, { at => node.int(i18nRenderInts[at]) })
        slug = node.slug
        kind = node.kind; reference = node.string("refLabel").isSome()
        url = if (let link: LinkNode <- node) { link.url } else if (let image: ImageNode <- node) { image.src } else { "" }
        title = if (let link: LinkNode <- node) { link.title } else if (let image: ImageNode <- node) { image.title } else { "" }
        let identity = SourceVersionIdentity(tree.documentId, tree.version)
        start = SourceAnchor(identity, node.sourceSpan.startByte, affinity: AnchorAffinity.Before)
        end = SourceAnchor(identity, node.sourceSpan.endByte, affinity: AnchorAffinity.After)
    }
    public func projectedShallow(node: Node, tree: PersistentDocumentVersion): Node {
        let result = if (reference && (node.kind != kind || kind == "Link" || kind == "Image")) {
            referenceSemanticHeader(node, kind, url, title)
        } else { node }
        apply(result, tree)
        return result
    }
    public func apply(node: Node, tree: PersistentDocumentVersion): Unit {
        for (at in 0..strings.size) { if (let Some(value) <- strings[at]) { node.setString(i18nRenderStrings[at], value) } }
        for (at in 0..bools.size) { if (let Some(value) <- bools[at]) { node.setBool(i18nRenderBools[at], value) } }
        for (at in 0..ints.size) { if (let Some(value) <- ints[at]) { node.setInt(i18nRenderInts[at], value) } }
        if (!shown) { node.setString("render", "false") }
        node.slug = slug
        if (let Some(raw) <- tree.raw(node.id)) {
            // Existing source resolution also supplies the current rune
            // endpoints for list spans extended by an attached block.
            let header = RawSyntaxNode(raw.identity, tree.version, start, end, raw.payload)
            if (let Some(span) <- tree.resolvedSpan(header)) { node.sourceSpan = span }
        }
    }
    public func sameMetadata(other: I18nRenderedNode): Bool {
        if (shown != other.shown || slug != other.slug || parent != other.parent ||
            kind != other.kind || url != other.url || title != other.title) { return false }
        for (at in 0..strings.size) { if (strings[at] != other.strings[at]) { return false } }
        for (at in 0..bools.size) { if (bools[at] != other.bools[at]) { return false } }
        for (at in 0..ints.size) { if (ints[at] != other.ints[at]) { return false } }
        return true
    }
}
private func captureI18nRenderFacts(node: Node, tree: PersistentDocumentVersion,
    records: HashMap<Int64, I18nRenderedNode>, ids: ArrayList<Int64>): Unit {
    records[node.id] = I18nRenderedNode(node, tree)
    if (node.kind == "Heading") { ids.add(node.id) }
    for (child in node.children) { captureI18nRenderFacts(child, tree, records, ids) }
}
public class I18nRenderFacts {
    private let tree: PersistentDocumentVersion
    private let records: HashMap<Int64, I18nRenderedNode>
    private let headings: Array<Int64>
    public prop selectedHeadingIds: Array<Int64> { get() { return headings.clone() } }
    public let conditionalWindows: I18nConditionalWindows
    public I18nRenderFacts(tree: PersistentDocumentVersion, output: Node) {
        this.tree = tree
        let captured = HashMap<Int64, I18nRenderedNode>(); let ids = ArrayList<Int64>()
        captureI18nRenderFacts(output, tree, captured, ids)
        records = captured; headings = ids.toArray()
        conditionalWindows = I18nConditionalWindows((tree.root as RawSyntaxNode).getOrThrow(), { anchor: SourceAnchor => tree.resolve(anchor) })
    }
    private init(tree: PersistentDocumentVersion, records: HashMap<Int64, I18nRenderedNode>,
        windows: I18nConditionalWindows, headings: Array<Int64>) {
        this.tree = tree; this.records = records; this.conditionalWindows = windows; this.headings = headings
    }
    public func rebind(next: PersistentDocumentVersion): I18nRenderFacts { return I18nRenderFacts(next, records, conditionalWindows, headings) }
    public func sharesSelection(other: I18nRenderFacts): Bool { return refEq(records, other.records) }
    public func contains(id: Int64): Bool { return records.get(id).isSome() }
    public func visible(id: Int64): Bool { return records.get(id).map({ value => value.shown }) ?? false }
    public func parent(id: Int64): ?Int64 { return records.get(id).flatMap({ value => value.parent }) }
    public func children(id: Int64): ?Array<Int64> {
        return records.get(id).flatMap({ value =>
            if (value.overridesChildren) { Some(value.children.clone()) } else { Option<Array<Int64>>.None }
        })
    }
    public func apply(node: Node): Unit {
        if (let Some(record) <- records.get(node.id)) { record.apply(node, tree) }
        else { node.setString("render", "false") }
    }
    public func projectedShallow(node: Node): Node {
        if (let Some(record) <- records.get(node.id)) { return record.projectedShallow(node, tree) }
        node.setString("render", "false")
        return node
    }
    // Explicit selected-subtree export only. The temporary index contains the
    // requested raw subtree; moved children are restored by ID from this clean
    // immutable tree, never by replaying or materializing the whole document.
    public func projectSubtree(root: Node): Node {
        let available = HashMap<Int64, Node>()
        indexSubtree(root, available)
        return projectSelected(root.id, available)
    }
    private func indexSubtree(root: Node, available: HashMap<Int64, Node>): Unit {
        available[root.id] = root
        for (child in root.children) { indexSubtree(child, available) }
    }
    private func projectSelected(id: Int64, available: HashMap<Int64, Node>): Node {
        let raw = if (let Some(found) <- available.get(id)) { found } else {
            let restored = tree.materializeLegacy(nodeId: Some(id))
            indexSubtree(restored, available); restored
        }
        let result = projectedShallow(raw)
        result.children.clear()
        available[id] = result
        if (let Some(record) <- records.get(id)) {
            for (childId in record.children) { result.addChild(projectSelected(childId, available)) }
        }
        return result
    }
    public func changedParents(previous: I18nRenderFacts): Array<Int64> {
        let result = ArrayList<Int64>()
        for ((id, value) in records) {
            let old = previous.records.get(id)
            if (old.isNone() || !i18nSameIds(value.children, old.getOrThrow().children)) { result.add(id) }
        }
        return result.toArray()
    }
    public func changedMetadata(previous: I18nRenderFacts): Array<Int64> {
        let result = ArrayList<Int64>()
        for ((id, value) in records) {
            let old = previous.records.get(id)
            if (old.isNone() || !value.sameMetadata(old.getOrThrow())) { result.add(id) }
        }
        return result.toArray()
    }
    // A body Text edit does not alter language ownership, list topology or
    // visibility. Compare only the actual changed headers and paths; no body
    // String or full output graph is restored on this path.
    public func canReuse(next: PersistentDocumentVersion, changedIds: Array<Int64>): Bool {
        for (id in changedIds) {
            let before = tree.raw(id); let after = next.raw(id)
            if (before.isNone() || after.isNone()) { return false }
            let old = before.getOrThrow(); let current = after.getOrThrow()
            if (old.childCount != current.childCount) { return false }
            for (at in 0..old.childCount) {
                if (old.childAt(at).identity.nodeId != current.childAt(at).identity.nodeId) { return false }
            }
            if (let before: FencePayload <- old.payload) {
                if (let after: FencePayload <- current.payload) {
                    if (i18nSameFenceSyntax(before, after)) { continue }
                }
            }
            let a = i18nRenderShape(old); let b = i18nRenderShape(current)
            if (a.isNone() || b.isNone() || a != b) { return false }
            var ancestor = next.parentOf(id)
            while (let Some(value) <- ancestor) {
                let header = i18nRenderHeader(value.syntax)
                if (header.kind == "Heading") { return false }
                ancestor = value.parent()
            }
        }
        return true
    }
}
private func i18nSameFenceSyntax(before: FencePayload, after: FencePayload): Bool {
    if (!refEq(before.view, after.view) || !refEq(before.recovery, after.recovery) ||
        !before.text.sharesTextRoot(after.text) || before.span.startByte != after.span.startByte ||
        before.span.endByte != after.span.endByte || before.span.startRune != after.span.startRune ||
        before.span.endRune != after.span.endRune) { return false }
    let old = before.materializeRenderShell(); let current = after.materializeRenderShell()
    if (old.kind != current.kind || old.string("languageId") != current.string("languageId")) { return false }
    for (key in i18nRenderStrings) { if (old.string(key) != current.string(key)) { return false } }
    for (key in i18nRenderBools) { if (old.bool(key) != current.bool(key)) { return false } }
    for (key in i18nRenderInts) { if (old.int(key) != current.int(key)) { return false } }
    for (key in ["ordered", "tight"]) { if (old.bool(key) != current.bool(key)) { return false } }
    for (key in ["baseIndent", "indentLevel"]) { if (old.int(key) != current.int(key)) { return false } }
    return true
}
private func i18nSameIds(a: Array<Int64>, b: Array<Int64>): Bool {
    if (a.size != b.size) { return false }
    for (at in 0..a.size) { if (a[at] != b[at]) { return false } }
    return true
}
private func i18nRenderHeader(raw: RawSyntaxNode): Node {
    let payload = raw.payload
    if (payload is PersistentTextPayload) { return Node("Text", id: raw.identity.nodeId) }
    if (let provider: StandardRenderPayload <- payload) { return provider.materializeRenderShallow() }
    return (payload as MaterializableNodePayload).getOrThrow().materializeShallow()
}
private func i18nRenderShape(raw: RawSyntaxNode): ?String {
    if (raw.payload is PersistentTextPayload) { return Some("Text") }
    let node = i18nRenderHeader(raw)
    var view: ?InlineTextView = None
    if (let payload: I18nBlockPayload <- raw.payload) { view = Some(payload.data.raw) }
    else if (let payload: ListPayload <- raw.payload) { view = Some(payload.data.raw) }
    else if (let payload: ParagraphPayload <- raw.payload) {
        if (let Some(rawView) <- payload.rawMappedView) { view = Some(rawView) }
        if (view.isNone()) { view = Some(RopeInlineTextView(payload.source, payload.span.startByte, payload.span.endByte)) }
    } else if (node.kind != "Document") { return None }
    let prefix = StringBuilder()
    if (let Some(value) <- view) {
        var at: Int64 = 0
        while (at < value.byteLength) {
            let byte = value.readByte(at)
            if (byte != b' ' && byte != b'\t') { break }
            prefix.append(if (byte == b' ') { " " } else { "\t" }); at += 1
        }
    }
    return Some("${node.kind}:${node.string("languageId")}:${node.bool("ordered")}:${node.bool("tight")}:${node.int("baseIndent")}:${node.int("indentLevel")}:${BlockLineUtils.indentationWidth(prefix.toString())}")
}
