package markit.plugins.standard.pilot

import seajson.JsonWriter
import std.collection.{ArrayList, HashSet}
import markit.core.document.PersistentDocumentVersion
import markit.core.editing.AnchorAffinity
import markit.core.inline.mappedIdentitySourceRuns
import markit.core.incremental.{EditingDocumentSnapshot, EditingNodePatch}
import markit.core.nodes.{Node, RawSyntaxNode, MaterializableNodePayload, PersistentTextPayload}
import markit.core.render.{HtmlRenderer, HtmlWriter, StringHtmlWriter, RenderRegistry, writeSourceRange, writeSourceDamage}
import markit.plugins.standard.editing.StandardRenderPayload
import markit.plugins.standard.block.heading.HeadingExportProjection
import markit.plugins.standard.block.fenced_code_block.{FencePayload, FencedCodeBlockHtmlRenderer}
import markit.plugins.standard.block.list.ListHtmlRenderer
import markit.plugins.anchor.render.AnchorRenderUtils
import markit.plugins.anchor.AutoAnchorExportProjection
import markit.plugins.gfm.inline.footnote.{FootnoteExportProjection, FootnoteDefinitionNode}
import markit.plugins.gfm.block.task_list.TaskListItemHtmlRenderer
import markit.plugins.gfm.block.alphabetic_list.AlphabeticListItemHtmlRenderer
import markit.plugins.commonmark.inline.html_inline.htmlBlockInlineRenderGroups
import markit.plugins.commonmark.block.html_block.HTMLBlockPayload
import markit.plugins.gfm.block.table.{TableHtmlRenderer, TablePayload}
import markit.core.nodes.TypedSyntaxPayload
import markit.plugins.i18n.I18nExportProjection

private func pilotLanguageView(tree: PersistentDocumentVersion): ?I18nExportProjection {
    return tree.exportProjection("I18nPlugin").flatMap({ value => value as I18nExportProjection })
}
private func pilotDisplayParent(tree: PersistentDocumentVersion, id: Int64): ?RawSyntaxNode {
    if (let Some(language) <- pilotLanguageView(tree)) {
        return language.displayParent(id).flatMap({ parent => tree.raw(parent) })
    }
    return tree.parentOf(id).map({ parent => parent.syntax })
}
private func pilotSelectedChildren(tree: PersistentDocumentVersion, id: Int64): ?Array<RawSyntaxNode> {
    // The HTML owner extracts inline groups without moving canonical syntax.
    // An independently emitted Paragraph must use the same remaining children
    // as the owner's recursive record, even when I18n also has a display view.
    if (let Some(parent) <- tree.parentOf(id)) {
        if (parent.syntax.payload is HTMLBlockPayload) {
            if (let Some(groups) <- htmlBlockInlineRenderGroups(tree, parent.syntax.identity.nodeId)) {
                for (group in groups) {
                    if (group.node.identity.nodeId == id && group.children.isSome()) { return group.children }
                }
            }
        }
    }
    return pilotLanguageView(tree).flatMap({ value => value.displayChildren(id) }).map({ ids =>
        Array<RawSyntaxNode>(ids.size, { at => tree.raw(ids[at]).getOrThrow() })
    })
}
private func pilotSelectedEnd(children: Array<RawSyntaxNode>): Int64 {
    var end = children.size
    while (end > 0) {
        let payload = children[end - 1].payload
        if (let typed: TypedSyntaxPayload <- payload) {
            if (typed.materializeShallow().kind == "SoftBreak") { end -= 1; continue }
        }
        break
    }
    return end
}

private class PilotChildSlot <: Node {
    public PilotChildSlot(id: Int64, kind: String) { super(kind, id: id) }
}
private class PilotChildrenSlot <: Node {
    public PilotChildrenSlot() { super("Text") }
}
private class PilotRangeSlot <: Node {
    public let first: Int64
    public let last: Int64
    public PilotRangeSlot(first: Int64, last: Int64, header: Bool) {
        super("Text"); this.first = first; this.last = last; setBool("isHeader", header)
    }
}
private class PilotSlotRenderer <: HtmlRenderer {
    public PilotSlotRenderer(private let delegate: ?HtmlRenderer) {}
    public prop ownerPlugin: String { get() { return "StandardPilotRenderProjection" } }
    public func writeHtml(node: Node, out: HtmlWriter, registry: RenderRegistry): Unit {
        if (let range: PilotRangeSlot <- node) {
            out.raw("<markit-slot data-children-start=\"${range.first}\" data-children-end=\"${range.last}\"></markit-slot>")
        } else if (node is PilotChildrenSlot) {
            out.raw("<markit-slot data-children=\"preserve\"></markit-slot>")
        } else if (node is PilotChildSlot) {
            out.raw("<markit-slot data-node-id=\"${node.id}\"></markit-slot>")
        } else if (node.bool("pilot.tight.inline") ?? false) {
            for (child in node.children) { registry.writeHtml(child, out) }
        } else if (node.kind == "ListItem") {
            out.raw("<li${AnchorRenderUtils.htmlAttributes(node, registry)}>")
            for (child in node.children) { registry.writeHtml(child, out) }
            out.raw("</li>")
        } else if (let Some(renderer) <- delegate) {
            if (let table: TableHtmlRenderer <- renderer) {
                let rows = node.int("pilot.rows") ?? 0
                node.children.clear()
                if (rows > 0) { node.children.add(PilotRangeSlot(0, 1, true)) }
                if (rows > 1) { node.children.add(PilotRangeSlot(1, rows, false)) }
                table.writeHtml(node, out, registry)
            } else if (let list: ListHtmlRenderer <- renderer) {
                list.writeOpen(node, out, registry)
                for (child in node.children) { registry.writeHtml(child, out) }
                list.writeClose(node, out)
            } else if (let task: TaskListItemHtmlRenderer <- renderer) {
                task.writeOpen(node, out, registry)
                for (child in node.children) { registry.writeHtml(child, out) }
                task.writeClose(out)
            } else if (let alpha: AlphabeticListItemHtmlRenderer <- renderer) {
                alpha.writeOpen(node, out, registry)
                for (child in node.children) { registry.writeHtml(child, out) }
                alpha.writeClose(out)
            } else { renderer.writeHtml(node, out, registry) }
        }
        else { out.text(node.literal) }
    }
}
private func pilotTemplateRegistry(node: Node): RenderRegistry {
    let actual = (node.renderingHooks.getOrThrow() as RenderRegistry).getOrThrow()
    let result = actual.mapHtmlRenderers("markit.pilot.slots.v1", { _, renderer => PilotSlotRenderer(Some(renderer)) })
    if (!result.hasHtmlRenderer("Text")) { result.registerHtmlRenderer("Text", PilotSlotRenderer(None)) }
    if (!result.hasHtmlRenderer("ListItem")) { result.registerHtmlRenderer("ListItem", PilotSlotRenderer(None)) }
    return result
}
private func plainFenceTextId(id: Int64): Int64 {
    if (id > 4503599627370495) { throw IllegalArgumentException("Fence resource identity exhausted") }
    // Generated plain Text identities are odd; resource row identities are
    // allocated from the negative even namespace by the render session.
    return -2 * id - 1
}
private func pilotRenderNode(record: RawSyntaxNode, tree: PersistentDocumentVersion): Node {
    let payload = record.payload
    let base = if (let text: PersistentTextPayload <- payload) {
            text.materializeRenderShell(record.identity.nodeId, tree.resolvedSpan(record).getOrThrow())
        } else if (payload is HTMLBlockPayload && record.childCount == 0) {
            (payload as MaterializableNodePayload).getOrThrow().materializeShallow()
        } else if (let provider: StandardRenderPayload <- payload) { provider.materializeRenderShallow() }
        else if (let typed: MaterializableNodePayload <- payload) { typed.materializeShallow() }
        else { throw IllegalArgumentException("Missing typed pilot render payload") }
    if (base.id != record.identity.nodeId || !base.children.isEmpty()) {
        throw IllegalArgumentException("Invalid pilot render projection")
    }
    if (let Some(span) <- tree.resolvedSpan(record)) { base.sourceSpan = span }
    if (record.payload is TablePayload) { base.setInt("pilot.rows", record.childCount) }
    var node = base
    for (projection in tree.exportProjections()) {
        projection.project(node)
        // A selected Text may become a typed Link/Image. Complete that header
        // at its real place in the ordered views, before later postprocessors
        // bind metadata to the selected type.
        if (let language: I18nExportProjection <- projection) { node = language.projectedShallow(node) }
    }
    if (node.id != record.identity.nodeId || !node.children.isEmpty()) {
        throw IllegalArgumentException("Invalid typed pilot semantic header")
    }
    if (node.kind == "Paragraph" && !(node.bool("force_block_paragraph") ?? false)) {
        if (let Some(parent) <- pilotDisplayParent(tree, record.identity.nodeId)) {
            if (let provider: StandardRenderPayload <- parent.payload) {
                let actual = provider.materializeRenderShallow()
                tree.applyExportProjections(actual)
                if (actual.kind == "TaskListItem" || actual.kind == "AlphabeticListItem") { node.setBool("pilot.tight.inline", true) }
            }
            if (let Some(list) <- pilotDisplayParent(tree, parent.identity.nodeId)) {
                let listNode = if (let provider: StandardRenderPayload <- list.payload) { Some(provider.materializeRenderShallow()) }
                    else { Option<Node>.None }
                if (let Some(actual) <- listNode) {
                    tree.applyExportProjections(actual)
                    if (actual.kind == "List" && (actual.bool("i18n_tight_override") ?? (actual.bool("tight") ?? true))) {
                        node.setBool("pilot.tight.inline", true)
                    }
                }
            }
        }
    }
    return node
}
private func writePilotRecord(w: JsonWriter, record: RawSyntaxNode, tree: PersistentDocumentVersion,
    registry: RenderRegistry, retainedText: Array<Int64>, includeChildren: Bool,
    previous!: ?PersistentDocumentVersion = None, selectedChildren!: ?Array<RawSyntaxNode> = None,
    resources!: ?StandardPilotResources = None, openChildrenEnd!: Bool = false): Unit {
    if (let Some(state) <- resources) { if (state.writeRecord(w, record, tree, registry, previous, includeChildren)) { return } }
    let id = record.identity.nodeId
    w.beginObject().name("nodeId").value(id)
    if (retainedText.contains(id)) { w.name("retain").value(true).endObject(); return }
    if (let Some(span) <- tree.resolvedSpan(record)) {
        writeSourceRange(w, tree.version, tree.sourceCoordinateAtByte(span.startByte), tree.sourceCoordinateAtByte(span.endByte))
    }
    if (let fence: FencePayload <- record.payload) {
        if (fence.rendersPlainLiteral) {
            let node = fence.materializeRenderShell()
            if (let Some(span) <- tree.resolvedSpan(record)) { node.sourceSpan = span }
            tree.applyExportProjections(node)
            let out = StringHtmlWriter()
            FencedCodeBlockHtmlRenderer(config: fence.config).writeServiceGroup(node, fence.language,
                fence.highlightLines, fence.i18nLines, "<markit-slot data-children=\"preserve\"></markit-slot>", "", false, out, registry)
            w.name("type").value("element").name("htmlTemplate").value(out.toString())
            let oldFence = previous.flatMap({ tree => tree.raw(id) }).flatMap({ raw => raw.payload as FencePayload })
            let oldPlain = oldFence.map({ before => before.rendersPlainLiteral }) ?? false
            if (!includeChildren && oldPlain) { w.name("preserveChildren").value(true) }
            else {
                w.name("childIds").beginArray().value(plainFenceTextId(id)).endArray().name("children").beginArray()
                w.beginObject().name("nodeId").value(plainFenceTextId(id))
                let displayed = previous.flatMap({ before => pilotLanguageView(before) })
                    .map({ language => language.hasDisplayNode(id) }) ?? true
                if (oldPlain && displayed && fence.text.sharesTextRoot(oldFence.getOrThrow().text)) {
                    // A display-parent refresh can revisit a cold fence. Its
                    // immutable literal root proves the installed Text is
                    // reusable without reading or transmitting its body.
                    w.name("retain").value(true)
                } else {
                    w.name("type").value("text").name("sourceNodeId").value(id).name("sourceField").value("literal")
                        .name("text").value(fence.text.materialize())
                    let start = fence.view.mapByte(0, AnchorAffinity.After).flatMap({ anchor => tree.resolve(anchor) })
                    let end = fence.view.mapByte(fence.view.byteLength, AnchorAffinity.Before).flatMap({ anchor => tree.resolve(anchor) })
                    writeSourceRange(w, tree.version, start.flatMap({ at => tree.sourceCoordinateAtByte(at) }), end.flatMap({ at => tree.sourceCoordinateAtByte(at) }))
                    if (let Some(runs) <- mappedIdentitySourceRuns(fence.view, 0, fence.view.byteLength,
                        { key => tree.resolve(key) }, { at => tree.sourceCoordinateAtByte(at) })) {
                        w.name("sourceRuns").beginArray()
                        for ((a, b, c, d) in runs) { w.beginArray().value(a).value(b).value(c).value(d).endArray() }
                        w.endArray()
                    }
                }
                w.endObject().endArray()
            }
            w.endObject(); return
        }
    }
    let semanticHeader = if (record.payload is PersistentTextPayload && pilotLanguageView(tree).isSome()) {
        Some(pilotRenderNode(record, tree))
    } else { Option<Node>.None }
    if (record.payload is PersistentTextPayload && !(semanticHeader.map({ node => node.kind != "Text" }) ?? false)) {
        let text = (record.payload as PersistentTextPayload).getOrThrow()
        let old = previous.flatMap({ value => value.raw(id) }).flatMap({ value => value.payload as PersistentTextPayload })
        let previouslyDisplayed = previous.flatMap({ before => pilotLanguageView(before) })
            .map({ language => language.hasDisplayNode(id) }) ?? true
        let previouslyText = previous.flatMap({ before => before.raw(id).map({ oldRecord =>
            if (pilotLanguageView(before).isSome()) { pilotRenderNode(oldRecord, before).kind == "Text" }
            else { oldRecord.payload is PersistentTextPayload }
        }) }) ?? false
        let shown = pilotLanguageView(tree).map({ value => value.visible(id) }) ?? true
        let wasShown = previous.flatMap({ before => pilotLanguageView(before) }).map({ value => value.visible(id) }) ?? true
        if (previouslyDisplayed && previouslyText && shown == wasShown && old.isSome() && text.sharesTextRoot(old.getOrThrow())) {
            w.name("retain").value(true).endObject(); return
        }
        w.name("type").value("text").name("text").value(text.materialize())
        writePilotLiteralSourceRuns(w, tree, record, text)
        if (let Some(language) <- pilotLanguageView(tree)) { w.name("hidden").value(!language.visible(id)) }
        w.endObject(); return
    }
    let node = semanticHeader ?? pilotRenderNode(record, tree)
    if (node.kind == "Text") {
        w.name("type").value("text").name("text").value(node.literal)
        if (let Some(language) <- pilotLanguageView(tree)) { w.name("hidden").value(!language.visible(id)) }
        w.endObject(); return
    }
    let hidden = node is FootnoteDefinitionNode && (tree.exportProjection("FootnotePlugin")
        .flatMap({ projection => projection as FootnoteExportProjection })
        .map({ projection => !projection.definitionVisible(id) }) ?? false)
    if (!includeChildren) {
        // A payload update keeps the existing rendered child group. Enumerating
        // all child IDs here would make one quote edit walk every sibling.
        let selected = if (selectedChildren.isSome()) { selectedChildren } else { pilotSelectedChildren(tree, id) }
        if ((selected.map({ values => values.size }) ?? record.childCount) > 0) { node.children.add(PilotChildrenSlot()) }
        let end = if (let provider: StandardRenderPayload <- record.payload) { provider.renderChildrenEnd() }
            else { Option<Int64>.None }
        w.name("type").value("element").name("htmlTemplate").value(if (hidden) { "" } else { registry.renderHtml(node) })
            .name("childStart").value(0)
        let oldPlainFence = previous.flatMap({ tree => tree.raw(id) }).flatMap({ raw => raw.payload as FencePayload })
            .map({ before => before.rendersPlainLiteral }) ?? false
        if (record.payload is FencePayload && oldPlainFence) { w.name("childIds").beginArray().endArray() }
        else { w.name("preserveChildren").value(true) }
        // Extraction can increase the HTMLBlock's displayed child count. An
        // ordinary payload update keeps that existing group without scanning it.
        if (let Some(values) <- selected) {
            w.name("childEnd").value(if (node.kind == "Paragraph") { pilotSelectedEnd(values) } else { values.size })
        } else if (!(record.payload is HTMLBlockPayload)) { if (let Some(limit) <- end) { w.name("childEnd").value(limit) } }
        w.endObject()
        return
    }
    let groups = htmlBlockInlineRenderGroups(tree, id)
    let selected = if (selectedChildren.isSome()) { selectedChildren } else { pilotSelectedChildren(tree, id) }
    let count = groups.map({ values => values.size }) ?? selected.map({ values => values.size }) ?? record.childCount
    let childAt = { at: Int64 => if (let Some(values) <- groups) { values[at].node }
        else if (let Some(values) <- selected) { values[at] } else { record.childAt(at) } }
    // childIds is the mutable display group consumed by spliceChildren.
    // Initial templates must use that same group, rather than freezing the
    // initial IDs into HTML which would keep rendering removed children.
    if (count > 0) { node.children.add(PilotChildrenSlot()) }
    w.name("type").value("element").name("htmlTemplate").value(if (hidden) { "" } else { registry.renderHtml(node) })
    w.name("childIds").beginArray()
    for (i in 0..count) { w.value(childAt(i).identity.nodeId) }
    w.endArray()
    w.name("childStart").value(0)
    if (!openChildrenEnd) {
        if (let Some(values) <- selected) { w.name("childEnd").value(if (node.kind == "Paragraph") { pilotSelectedEnd(values) } else { count }) }
        else if (let provider: StandardRenderPayload <- record.payload) {
            if (let Some(limit) <- provider.renderChildrenEnd()) { w.name("childEnd").value(limit) }
        }
    }
    if (includeChildren) {
        w.name("children").beginArray()
        for (i in 0..count) {
            writePilotRecord(w, childAt(i), tree, registry, retainedText, true, previous: previous,
                selectedChildren: groups.flatMap({ values => values[i].children }), resources: resources)
        }
        w.endArray()
    }
    w.endObject()
}

internal func publishStandardPilotInitial(snapshot: EditingDocumentSnapshot, isCurrent: () -> Bool,
    publish: (PilotRenderTransaction, () -> Bool) -> Bool, resources!: ?StandardPilotResources = None): Bool {
    if (!isCurrent()) { return false }
    let tree = snapshot.tree; let root = (tree.root as RawSyntaxNode).getOrThrow()
    let selected = pilotSelectedChildren(tree, root.identity.nodeId)
    let count = selected.map({ values => values.size }) ?? root.childCount
    let registry = pilotTemplateRegistry(pilotRenderNode(root, tree))
    let rounds = if (count == 0) { 1 } else { count }
    for (index in 0..rounds) {
        if (!isCurrent()) { return false }
        var committed = false
        try {
            if (let Some(state) <- resources) { state.begin(snapshot, None) }
            let w = JsonWriter()
            let initialize = index == 0
            let baseVersion: Int64 = if (initialize) { -1 } else { tree.version }
            w.beginObject().name("documentId").value(tree.documentId)
                .name("baseVersion").value(baseVersion)
                .name("targetVersion").value(tree.version)
                .name("coordinate").value("logical-text-utf8")
            writeSourceDamage(w, [])
            w.name("operations").beginArray()
            let current: ?RawSyntaxNode = if (count == 0) { None }
                else if (let Some(values) <- selected) { Some(values[index]) } else { Some(root.childAt(index)) }
            if (initialize) {
                w.beginObject().name("op").value("initialize").name("root")
                writePilotRecord(w, root, tree, registry, [], true,
                    selectedChildren: Some(current.map({ record => [record] }) ?? []), resources: resources, openChildrenEnd: true)
                w.endObject()
            } else {
                w.beginObject().name("op").value("spliceChildren").name("parentId").value(root.identity.nodeId)
                    .name("coordinate").value("child-index").name("start").value(index).name("deleteCount").value(0)
                    .name("inserted").beginArray()
                writePilotRecord(w, current.getOrThrow(), tree, registry, [], true, resources: resources)
                w.endArray().endObject()
            }
            let transaction = PilotRenderTransaction(w.endArray().endObject().close(), baseVersion, tree.version, initialize)
            if (!isCurrent() || !publish(transaction, isCurrent)) { return false }
            if (let Some(state) <- resources) { state.commit(snapshot) }
            committed = true
        } finally {
            if (!committed) { if (let Some(state) <- resources) { state.rollback() } }
        }
    }
    return true
}

// Explicit initial/fresh export. This is deliberately the full legacy boundary.
public func renderStandardPilotSnapshot(snapshot: EditingDocumentSnapshot): String {
    return snapshot.tree.materializeLegacy().toHtml()
}
private func htmlRenderOwner(tree: PersistentDocumentVersion, id: Int64): ?Int64 {
    var current = tree.view(id)
    while (let Some(node) <- current) {
        if (node.syntax.payload is HTMLBlockPayload) { return Some(node.syntax.identity.nodeId) }
        current = node.parent()
    }
    return None
}

// An atomic ordered transaction. textSplices address the previous logical Text
// payload in UTF-8 bytes, never physical source bytes, UTF-16 or HTML offsets.
// htmlTemplate contains typed-renderer output and child slots, not a subtree
// replacement; consumers keep the child objects identified by childIds.
public func renderStandardPilotChanges(snapshot: EditingDocumentSnapshot,
    previous!: ?EditingDocumentSnapshot = None, resources!: ?StandardPilotResources = None): String {
    return renderStandardPilotTransaction(snapshot, previous: previous, resources: resources).json
}

private func pilotPatchedText(root: RawSyntaxNode, path: Array<Int64>): ?PersistentTextPayload {
    var at: Int64 = 0
    while (at < path.size && path[at] != root.identity.nodeId) { at += 1 }
    if (at == path.size) { return None }
    var record = root
    for (index in (at + 1)..path.size) {
        let id = path[index]
        if (!record.containsChild(id)) { return None }
        record = record.childAt(record.childPosition(id))
    }
    return record.payload as PersistentTextPayload
}

// An installed Text may be retained only if its splices cover every staged
// payload transition. Structural patches can reuse its ID and change its text.
private func pilotTextSplicesCover(id: Int64, patches: Array<EditingNodePatch>, before: PersistentDocumentVersion,
    after: PersistentDocumentVersion): Bool {
    let path = after.pathTo(id)
    if (path.isEmpty()) { return false }
    var known = before.raw(id).flatMap({ value => value.payload as PersistentTextPayload }).getOrThrow()
    for (patch in patches) {
        var claimed = false
        for (splice in patch.textSplices) { if (splice.nodeId == id) { claimed = true; break } }
        var staged = patch.replacement.flatMap({ value => pilotPatchedText(value, path) })
        if (staged.isNone()) {
            for (root in patch.inserted) {
                staged = pilotPatchedText(root, path)
                if (staged.isSome()) { break }
            }
        }
        if (let Some(text) <- staged) {
            if (!claimed && !text.sharesTextPayload(known)) { return false }
            known = text
        } else if (claimed) { return false }
    }
    if (let Some(finalText) <- after.raw(id).flatMap({ value => value.payload as PersistentTextPayload })) {
        return finalText.sharesTextPayload(known)
    }
    return false
}

internal func renderStandardPilotTransaction(snapshot: EditingDocumentSnapshot,
    previous!: ?EditingDocumentSnapshot = None, resources!: ?StandardPilotResources = None): PilotRenderTransaction {
    let tree = snapshot.tree
    let language = pilotLanguageView(tree)
    let oldLanguage = previous.flatMap({ base => pilotLanguageView(base.tree) })
    let changedTarget = language.isSome() && oldLanguage.isSome() &&
        (language.getOrThrow().configuration.targetLanguage != oldLanguage.getOrThrow().configuration.targetLanguage ||
            language.getOrThrow().configuration.defaultLanguage != oldLanguage.getOrThrow().configuration.defaultLanguage ||
            language.getOrThrow().configuration.homeText != oldLanguage.getOrThrow().configuration.homeText ||
            language.getOrThrow().configuration.documentationText != oldLanguage.getOrThrow().configuration.documentationText)
    if (let Some(base) <- previous) {
        if (base.tree.documentId != tree.documentId ||
            (base.tree.version != snapshot.patchBaseVersion && base.tree.version != tree.version)) {
            throw IllegalArgumentException("Pilot changes require an earlier snapshot of this document")
        }
    }
    let w = JsonWriter(); let projectedHeaders = HashSet<Int64>()
    let registry = pilotTemplateRegistry(pilotRenderNode((tree.root as RawSyntaxNode).getOrThrow(), tree))
    let baseVersion = previous.map({ base => base.tree.version }) ?? -1
    let initialize = previous.isNone() || changedTarget
    w.beginObject().name("documentId").value(tree.documentId)
        .name("baseVersion").value(baseVersion).name("targetVersion").value(tree.version)
        .name("coordinate").value("logical-text-utf8")
    writeSourceDamage(w, previous.map({ before => tree.sourceDamageSince(before.tree.version) }) ?? [])
    w.name("operations").beginArray()
    if (initialize) {
        w.beginObject().name("op").value("initialize").name("root")
        writePilotRecord(w, (tree.root as RawSyntaxNode).getOrThrow(), tree, registry, [], true,
            previous: previous.map({ value => value.tree }), resources: resources)
        w.endObject()
    }
    else if (!refEq(previous.getOrThrow().tree, tree)) {
    // Source patches carried through a view publication are needed only by a
    // consumer still at their source base. Same-version semantic payload
    // updates have a current patch base and remain ordinary header patches.
    let patches: Array<EditingNodePatch> = if (previous.getOrThrow().tree.version == tree.version && snapshot.patchBaseVersion < tree.version) {
        let headers = ArrayList<EditingNodePatch>(); let seen = HashSet<Int64>()
        for (patch in snapshot.patches) {
            if (patch.replacement.isSome() && seen.add(patch.replacedId)) {
                if (let Some(raw) <- tree.raw(patch.replacedId)) { headers.add(EditingNodePatch(patch.replacedId, Some(raw))) }
            }
        }
        headers.toArray()
    } else { snapshot.patches }
    let allText = ArrayList<Int64>()
    let refreshText = HashSet<Int64>(0)
    let oldTree = previous.getOrThrow().tree
    for (patch in patches) {
        for (splice in patch.textSplices) {
            let id = splice.nodeId
            if (!allText.contains(id) && (oldTree.raw(id).map({ node => node.payload is PersistentTextPayload }) ?? false)) {
                allText.add(id)
                if (!pilotTextSplicesCover(id, patches, oldTree, tree)) { refreshText.add(id) }
            }
        }
    }
    let retained = allText.toArray()
    let displayParents = language.map({ value => value.changedDisplayParents }) ?? []
    let htmlOwners = ArrayList<Int64>()
    for (patch in patches) {
        if (patch.replacement.isSome()) { continue }
        let currentParent = tree.raw(patch.parentId)
        let optionalParent = if (currentParent.isSome()) { currentParent } else { previous.getOrThrow().tree.raw(patch.parentId) }
        if (optionalParent.isNone()) { continue }; let parent = optionalParent.getOrThrow()
        // Extraction changes only the block's direct Paragraph membership.
        let owner = htmlRenderOwner(tree, patch.parentId) ?? htmlRenderOwner(previous.getOrThrow().tree, patch.parentId) ?? -1
        if (owner < 0 || tree.raw(owner).isNone()) { continue }
        let direct = parent.payload is HTMLBlockPayload ||
            (tree.parentOf(patch.parentId).map({ value => value.syntax.identity.nodeId == owner }) ?? false)
        if (!direct) { continue }
        let old = previous.getOrThrow().tree.raw(patch.parentId)
        let inserted = patch.inserted
        var same = old.isSome() && patch.deleteCount == inserted.size && patch.start + patch.deleteCount <= old.getOrThrow().childCount
        if (same) {
            for (at in 0..inserted.size) {
                if (old.getOrThrow().childAt(patch.start + at).identity.nodeId != inserted[at].identity.nodeId) { same = false; break }
            }
        }
        if (!same && !htmlOwners.contains(owner)) { htmlOwners.add(owner) }
    }
    for (patch in patches) {
        let patchId = if (patch.replacement.isSome()) { patch.replacedId } else { patch.parentId }
        let owner = htmlRenderOwner(tree, patchId) ?? htmlRenderOwner(previous.getOrThrow().tree, patchId) ?? -1
        let regroup = htmlOwners.contains(owner)
        let splices = patch.textSplices
        for (splice in splices) {
            if (refreshText.contains(splice.nodeId)) { continue }
            if (language.isSome() && (!language.getOrThrow().hasDisplayNode(splice.nodeId) ||
                !(oldLanguage.map({ value => value.hasDisplayNode(splice.nodeId) }) ?? false))) { continue }
            if (regroup && previous.getOrThrow().tree.raw(splice.nodeId).isNone()) { continue }
            // Fence literal damage drives its derived resource. It is not a
            // DOM Text node and must not suppress the following typed template.
            let fence = tree.raw(splice.nodeId).flatMap({ record => record.payload as FencePayload })
            if (fence.isSome() && !fence.getOrThrow().rendersPlainLiteral) { continue }
            let targetId = if (fence.isSome()) { plainFenceTextId(splice.nodeId) } else { splice.nodeId }
            w.beginObject().name("op").value("textSplice").name("nodeId").value(targetId)
                .name("field").value("text")
                .name("startByte").value(splice.startByte).name("endByte").value(splice.endByte)
                .name("text").value(splice.inserted)
            if (let Some((a, b)) <- splice.utf16Range) {
                w.name("startUtf16").value(a).name("endUtf16").value(b).name("insertedUtf16Length").value(splice.insertedUtf16Length)
            }
            w.name("sourceRuns")
            if (splice.inserted.isEmpty()) { w.beginArray().endArray() }
            else if (let Some(runs) <- splice.sourceRuns) {
                w.beginArray()
                for ((a, b, c, d) in runs) { w.beginArray().value(a).value(b).value(c).value(d).endArray() }
                w.endArray()
            } else { w.rawValue("null") }
            if (fence.isSome()) { w.name("sourceNodeId").value(splice.nodeId).name("sourceField").value("literal") }
            w.endObject()
        }
        if (regroup) { continue }
        if (language.isSome()) {
            if (patch.replacement.isSome() && !language.getOrThrow().hasDisplayNode(patch.replacedId)) { continue }
            if (patch.replacement.isNone() && (!language.getOrThrow().hasDisplayNode(patch.parentId) ||
                language.getOrThrow().displayChildren(patch.parentId).isSome() || displayParents.contains(patch.parentId))) { continue }
        }
        if ((owner >= 0 || language.isSome()) && patch.replacement.isNone() && !splices.isEmpty()) {
            let old = previous.getOrThrow().tree.raw(patch.parentId)
            let inserted = patch.inserted
            var textOnly = old.isSome() && inserted.size == patch.deleteCount && patch.start + patch.deleteCount <= old.getOrThrow().childCount
            if (textOnly) {
                for (at in 0..inserted.size) {
                    let current = inserted[at]
                    if (!(current.payload is PersistentTextPayload) || !retained.contains(current.identity.nodeId) ||
                        old.getOrThrow().childAt(patch.start + at).identity.nodeId != current.identity.nodeId) { textOnly = false; break }
                }
            }
            // Logical splices already updated these same Text objects; raw
            // Paragraph indexes include extracted HTML members and do not
            // describe the selected display group.
            if (textOnly) { continue }
        }
        if (let Some(record) <- patch.replacement) {
            if (resources.map({ state => state.updated(record.identity.nodeId) }) ?? false) { continue }
            w.beginObject().name("op").value("nodeTemplate").name("node")
            writePilotRecord(w, tree.raw(record.identity.nodeId) ?? record, tree, registry, retained, false,
                previous: Some(previous.getOrThrow().tree), resources: resources)
            w.endObject()
        } else {
            w.beginObject().name("op").value("spliceChildren").name("parentId").value(patch.parentId)
                .name("start").value(patch.start).name("deleteCount").value(patch.deleteCount)
                .name("inserted").beginArray()
            for (record in patch.inserted) {
                writePilotRecord(w, tree.raw(record.identity.nodeId) ?? record, tree, registry, retained, true,
                    previous: Some(previous.getOrThrow().tree), resources: resources)
            }
            w.endArray().endObject()
        }
    }
    for (owner in htmlOwners) {
        if (let Some(record) <- tree.raw(owner)) {
            w.beginObject().name("op").value("nodeTemplate").name("node")
            writePilotRecord(w, record, tree, registry, retained, true, previous: Some(previous.getOrThrow().tree), resources: resources)
            w.endObject()
        }
    }
    if (let Some(value) <- language) {
        // Structural display changes use the actual selected IDs. A source
        // splice's raw indexes never address a translated/attached group.
        for (id in displayParents) {
            if (!value.hasDisplayNode(id)) { continue }
            if (let Some(record) <- tree.raw(id)) {
                w.beginObject().name("op").value("nodeTemplate").name("node")
                writePilotRecord(w, record, tree, registry, retained, true,
                    previous: Some(previous.getOrThrow().tree), resources: resources)
                w.endObject()
            }
        }
        for (id in value.metadataUpdates) {
            if (!value.hasDisplayNode(id)) { continue }
            if (!displayParents.contains(id)) {
                if (let Some(record) <- tree.raw(id)) {
                    w.beginObject().name("op").value("nodeTemplate").name("node")
                    writePilotRecord(w, record, tree, registry, retained, false,
                        previous: Some(previous.getOrThrow().tree), resources: resources)
                    w.endObject()
                }
            }
            if (let Some(parentId) <- value.displayParent(id)) {
                if (let Some(parent) <- tree.raw(parentId)) {
                    let chosen = value.displayChildren(parentId)
                    let count = chosen.map({ ids => ids.size }) ?? parent.childCount
                    for (at in 0..count) {
                        let childId = chosen.map({ ids => ids[at] }) ?? parent.childAt(at).identity.nodeId
                        if (childId == id) {
                            w.beginObject().name("op").value("visibilityRange").name("parentId").value(parentId)
                                .name("coordinate").value("child-index").name("start").value(at)
                                .name("end").value(at + 1).name("visible").value(value.visible(id)).endObject()
                            break
                        }
                    }
                }
            }
        }
    }
    if (let Some(projection) <- tree.exportProjection("AutoAnchorPlugin")) {
        if (let anchors: AutoAnchorExportProjection <- projection) {
            for (id in anchors.metadataUpdates) {
                if (pilotLanguageView(tree).map({ value => !value.hasDisplayNode(id) }) ?? false) { continue }
                if (let Some(record) <- tree.raw(id)) {
                    projectedHeaders.add(id)
                    w.beginObject().name("op").value("nodeTemplate").name("node")
                    writePilotRecord(w, record, tree, registry, retained, false,
                        previous: Some(previous.getOrThrow().tree), resources: resources)
                    w.endObject()
                }
            }
        }
    }
    if (let Some(projection) <- tree.exportProjection("HeadingPlugin")) {
        if (let heading: HeadingExportProjection <- projection) {
            for (range in heading.visibilityRanges) {
                w.beginObject().name("op").value("visibilityRange").name("parentId").value(range.parentId)
                    .name("coordinate").value("child-index").name("start").value(range.start)
                    .name("end").value(range.end).name("visible").value(range.visible).endObject()
            }
        }
    }
    if (let Some(projection) <- tree.exportProjection("FootnotePlugin")) {
        if (let footnote: FootnoteExportProjection <- projection) {
            let updated = ArrayList<Int64>()
            for (number in footnote.numberUpdates) { updated.add(number.nodeId) }
            for (visibility in footnote.visibilityUpdates) {
                if (!updated.contains(visibility.nodeId)) { updated.add(visibility.nodeId) }
            }
            for (id in updated) {
                if (let Some(record) <- tree.raw(id)) {
                    w.beginObject().name("op").value("nodeTemplate").name("node")
                    writePilotRecord(w, record, tree, registry, retained, false, previous: Some(previous.getOrThrow().tree), resources: resources)
                    w.endObject()
                }
            }
        }
    }
    for (id in allText) {
        if (!refreshText.contains(id) || (language.map({ value => !value.hasDisplayNode(id) }) ?? false)) { continue }
        if (let Some(record) <- tree.raw(id)) {
            w.beginObject().name("op").value("nodeTemplate").name("node")
            writePilotRecord(w, record, tree, registry, [], false, resources: resources)
            w.endObject()
        }
    }
    }
    if (previous.isSome() && !changedTarget && !refEq(previous.getOrThrow().tree, tree)) {
        let rendered = projectedHeaders
        for (projection in tree.exportProjections()) {
            for (id in projection.renderingChanges()) {
                if (!rendered.add(id)) { continue }
                if (language.map({ value => !value.hasDisplayNode(id) }) ?? false) { continue }
                if (let Some(record) <- tree.raw(id)) {
                    w.beginObject().name("op").value("nodeTemplate").name("node")
                    writePilotRecord(w, record, tree, registry, [], false,
                        previous: Some(previous.getOrThrow().tree), resources: resources)
                    w.endObject()
                }
            }
        }
    }
    if (previous.isSome()) { if (let Some(state) <- resources) { state.writeChanges(w, tree, registry) } }
    w.endArray().endObject()
    return PilotRenderTransaction(w.close(), baseVersion, tree.version, initialize)
}
