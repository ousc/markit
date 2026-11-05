package markit.tests.unit

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{Node, NodeCodec, RawSyntaxNode}
import markit.core.render.RenderRegistry
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.gfm.inline.footnote.{FootnotePlugin, FootnoteReferenceNode, FootnoteDefinitionNode, FootnoteExportProjection}
import markit.plugins.standard.pilot.StandardEditingPilot

private func footnoteEditingCodec(): NodeCodec { let codec = NodeCodec(); registerParagraphEditingCodecs(codec); return codec }
private func footnoteEditingReferences(root: Node, output: ArrayList<FootnoteReferenceNode>): Unit {
    if (let value: FootnoteReferenceNode <- root) { output.add(value) }
    for (child in root.children) { footnoteEditingReferences(child, output) }
}
private func footnoteEditingDefinition(root: Node, label: String): ?FootnoteDefinitionNode {
    if (let value: FootnoteDefinitionNode <- root) { if (value.footnoteId == label) { return Some(value) } }
    for (child in root.children) { if (let Some(found) <- footnoteEditingDefinition(child, label)) { return Some(found) } }
    return None
}

@Test
@Tag[GfmFootnoteEditing, GfmEditing]
class Task10FootnoteEditingTests {
    @TestCase
    func indexedTypstPreservesEarlierEmptyDefinitionUntilItIsRenamed() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "lead [^a]\n\n[^a]:\n\n[^a]: body\n\noutside"
        let editing = app.createEditingSession("footnote-empty-index", text, footnoteEditingCodec())
        let before = editing.snapshot()
        @Expect(before.tree.materializeLegacy().toTypst(), app.parse(text).typst())
        let at = text.indexOf("body").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 4), "new")])
        let first = editing.flush(); @Expect(first.committed, true); @Expect(first.reason, "")
        let middle = editing.snapshot(); let current = text[..at] + "new" + text[at + 4..]
        @Expect(middle.tree.materializeLegacy().toTypst(), app.parse(current).typst())
        let rename = current.indexOf("[^a]:").getOrThrow() + 2
        editing.applyEdits(1, [EditingTextEdit(EditingRange(rename, rename + 1), "z")])
        let second = editing.flush(); @Expect(second.committed, true); @Expect(second.reason, "")
        let after = editing.snapshot(); let expected = current[..rename] + "z" + current[rename + 1..]
        @Expect(after.tree.materializeLegacy().toTypst(), app.parse(expected).typst())
        @Expect(before.tree.materializeLegacy().toTypst(), app.parse(text).typst())
        before.release(); middle.release(); after.release(); editing.close()
    }
    @TestCase
    func indexedTypstLookupWorksWithoutAParentAndKeepsSnapshotWinner() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "lead [^a]\n\n[^a]: first\n\n[^a]: second\n\noutside"
        let fresh = app.parse(text)
        let freshRefs = ArrayList<FootnoteReferenceNode>(); footnoteEditingReferences(fresh.root(), freshRefs)
        let freshRenderer = (fresh.root().renderingHooks.getOrThrow() as RenderRegistry).getOrThrow()
        freshRefs[0].parent = None
        @Expect(freshRenderer.renderTypst(freshRefs[0]), "#footnote[first]")
        let editing = app.createEditingSession("footnote-indexed-typst", text, footnoteEditingCodec())
        let before = editing.snapshot()
        let previousRoot = before.tree.materializeLegacy()
        let renderer = (previousRoot.renderingHooks.getOrThrow() as RenderRegistry).getOrThrow()
        let refs = ArrayList<FootnoteReferenceNode>(); footnoteEditingReferences(previousRoot, refs)
        refs[0].parent = None
        @Expect(renderer.renderTypst(refs[0]), "#footnote[first]")
        let at = text.indexOf("[^a]: first").getOrThrow(); let end = at + "[^a]: first\n\n".size
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, end), "")])
        let update = editing.flush(); @Expect(update.committed, true); @Expect(update.reason, "")
        let after = editing.snapshot()
        let nextRefs = ArrayList<FootnoteReferenceNode>(); footnoteEditingReferences(after.tree.materializeLegacy(), nextRefs)
        nextRefs[0].parent = None
        @Expect(renderer.renderTypst(nextRefs[0]), "#footnote[second]")
        @Expect(renderer.renderTypst(refs[0]), "#footnote[first]")
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func restoredLegacyStateRetainsDefinitionLookupForExistingReferences() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "lead [^a]\n\n[^a]: first\n\n[^a]: duplicate\n\noutside\n\n"
        let session = app.createSession()
        session.feed(text)
        let registry = session.symbolTables().get(FootnotePlugin.stateKey)
        let checkpoint = registry.snapshot()
        registry.reset()
        @Expect(registry.restoreSnapshot(checkpoint), true)
        session.finalize()
        @Expect(session.toTypst(), app.parse(text).typst())
        @Expect(session.toTypst().contains("#footnote[first]"), true)
    }
    @TestCase
    func hotNumberAndVisibilityDeltasProduceTypedTemplatesWithoutFullExport() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "lead [^a] [^b] [^a]\n\n[^a]: first\n\n[^a]: second\n\n[^b]: beta"
        let editing = app.createEditingSession("footnote-hot-templates", text, footnoteEditingCodec())
        let before = editing.snapshot()
        let initial = StandardEditingPilot.renderChanges(before)
        @Expect(initial.contains("footnote-ref"), true)
        let at = text.indexOf("[^a]").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "b")])
        let first = editing.flush(); @Expect(first.committed, true)
        let middle = editing.snapshot()
        let numbered = StandardEditingPilot.renderChanges(middle, previous: Some(before))
        @Expect(numbered.contains("nodeTemplate"), true)
        @Expect(numbered.contains("preserveChildren"), true)
        @Expect(numbered.contains(">2</a>"), true)
        @Expect(numbered.contains("initialize"), false)
        let current = text[..at] + "b" + text[at + 1..]
        let start = current.indexOf("[^a]: first").getOrThrow(); let end = start + "[^a]: first\n\n".size
        editing.applyEdits(1, [EditingTextEdit(EditingRange(start, end), "")])
        let second = editing.flush(); @Expect(second.committed, true)
        let after = editing.snapshot()
        let exposed = StandardEditingPilot.renderChanges(after, previous: Some(middle))
        @Expect(exposed.contains("nodeTemplate"), true)
        @Expect(exposed.contains("footnote-definition"), true)
        @Expect(exposed.contains("initialize"), false)
        before.release(); middle.release(); after.release(); editing.close()
    }
    @TestCase
    func firstReferenceLabelChangeReordersDistinctNumbersAndPreservesOldSnapshot() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "prefix [^a] [^b] [^a]\n\n[^a]: alpha\n\n[^b]: beta\n\noutside"
        let editing = app.createEditingSession("footnote-numbering", text, footnoteEditingCodec())
        let before = editing.snapshot(); let oldTree = before.tree.materializeLegacy()
        let oldRefs = ArrayList<FootnoteReferenceNode>(); footnoteEditingReferences(oldTree, oldRefs)
        @Expect(oldRefs[0].footnoteNumber, 1); @Expect(oldRefs[1].footnoteNumber, 2)
        let oldRoot = (before.tree.root as RawSyntaxNode).getOrThrow(); let tail = oldRoot.childAt(oldRoot.childCount - 1)
        let at = text.indexOf("[^a]").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "b")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy(); let refs = ArrayList<FootnoteReferenceNode>()
        footnoteEditingReferences(legacy, refs)
        @Expect(refs.size, 3); @Expect(refs[0].footnoteNumber, 1); @Expect(refs[1].footnoteNumber, 1); @Expect(refs[2].footnoteNumber, 2)
        @Expect(refs[1].id, oldRefs[1].id); @Expect(refs[2].id, oldRefs[2].id)
        let projection = (after.tree.exportProjection("FootnotePlugin").getOrThrow() as FootnoteExportProjection).getOrThrow()
        let definitionA = footnoteEditingDefinition(legacy, "a").getOrThrow()
        let definitionB = footnoteEditingDefinition(legacy, "b").getOrThrow()
        @Expect(projection.numberUpdates.size, 4)
        for (update in projection.numberUpdates) {
            @Expect(update.nodeId == refs[1].id || update.nodeId == refs[2].id || update.nodeId == definitionA.id || update.nodeId == definitionB.id, true)
            @Expect(update.number, if (update.nodeId == refs[1].id || update.nodeId == definitionB.id) { 1 } else { 2 })
        }
        @Expect(projection.numberFor("a"), 2)
        @Expect(footnoteEditingDefinition(legacy, "a").getOrThrow().footnoteNumber, 2)
        let expected = text[..at] + "b" + text[at + 1..]; let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html()); @Expect(legacy.toMarkdown(), fresh.markdown()); @Expect(legacy.toTypst(), fresh.typst())
        @Expect(oldRefs[0].footnoteId, "a"); @Expect(oldRefs[1].footnoteNumber, 2)
        let nextRoot = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(tail, nextRoot.childAt(nextRoot.childCount - 1)), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func changingWinningDefinitionExposesPreviouslyHiddenDuplicate() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "lead [^a]\n\n[^a]: first\n\n[^a]: second\n\noutside"
        let editing = app.createEditingSession("footnote-duplicate", text, footnoteEditingCodec())
        let before = editing.snapshot()
        @Expect(footnoteEditingDefinition(before.tree.materializeLegacy(), "a").getOrThrow().content, "first")
        let duplicate = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(2).identity.nodeId
        let oldProjection = (before.tree.exportProjection("FootnotePlugin").getOrThrow() as FootnoteExportProjection).getOrThrow()
        @Expect(oldProjection.definitionVisible(duplicate), false)
        let at = text.indexOf("[^a]:").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "z")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        @Expect(footnoteEditingDefinition(legacy, "a").getOrThrow().content, "second")
        @Expect(footnoteEditingDefinition(legacy, "z").getOrThrow().content, "first")
        let projection = (after.tree.exportProjection("FootnotePlugin").getOrThrow() as FootnoteExportProjection).getOrThrow()
        @Expect(projection.definitionVisible(duplicate), true)
        @Expect(projection.visibilityUpdates.size, 1)
        @Expect(projection.visibilityUpdates[0].nodeId, duplicate); @Expect(projection.visibilityUpdates[0].visible, true)
        @Expect(oldProjection.definitionVisible(duplicate), false)
        let expected = text[..at] + "z" + text[at + 1..]; let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html()); @Expect(legacy.toMarkdown(), fresh.markdown()); @Expect(legacy.toTypst(), fresh.typst())
        @Expect(footnoteEditingDefinition(before.tree.materializeLegacy(), "a").getOrThrow().content, "first")
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func deletingWinnerAtPromotedDuplicateStartPublishesVisibilityChange() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "lead [^a]\n\n[^a]: first\n\n[^a]: second\n\noutside"
        let editing = app.createEditingSession("footnote-winner-deletion", text, footnoteEditingCodec())
        let before = editing.snapshot()
        let duplicate = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(2).identity.nodeId
        let oldProjection = (before.tree.exportProjection("FootnotePlugin").getOrThrow() as FootnoteExportProjection).getOrThrow()
        @Expect(oldProjection.definitionVisible(duplicate), false)
        let at = text.indexOf("[^a]: first").getOrThrow(); let end = at + "[^a]: first\n\n".size
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, end), "")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let projection = (after.tree.exportProjection("FootnotePlugin").getOrThrow() as FootnoteExportProjection).getOrThrow()
        @Expect(projection.definitionVisible(duplicate), true)
        @Expect(projection.visibilityUpdates.size, 1)
        @Expect(projection.visibilityUpdates[0].nodeId, duplicate); @Expect(projection.visibilityUpdates[0].visible, true)
        @Expect(footnoteEditingDefinition(legacy, "a").getOrThrow().content, "second")
        let expected = text[..at] + text[end..]; let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html()); @Expect(legacy.toMarkdown(), fresh.markdown()); @Expect(legacy.toTypst(), fresh.typst())
        @Expect(oldProjection.definitionVisible(duplicate), false)
        @Expect(footnoteEditingDefinition(before.tree.materializeLegacy(), "a").getOrThrow().content, "first")
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func missingClosingBracketCanBecomeUnicodeFootnoteReference() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "prefix [^中文 suffix\n\noutside"
        let editing = app.createEditingSession("footnote-failed", text, footnoteEditingCodec())
        let before = editing.snapshot(); let at = text.indexOf(" suffix").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), "]")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let refs = ArrayList<FootnoteReferenceNode>(); footnoteEditingReferences(legacy, refs)
        @Expect(refs.size, 1); @Expect(refs[0].footnoteId, "中文"); @Expect(refs[0].footnoteNumber, 1); @Expect(refs[0].rawContent(), "[^中文]")
        @Expect(legacy.toHtml(), app.parse(text[..at] + "]" + text[at..]).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func definitionBodyEditUsesActualContinuationGrammarAndKeepsOutsideIdentity() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "lead [^a]\r\n\r\n[^a]: 中\r\n    文\r\n\r\noutside"
        let editing = app.createEditingSession("footnote-continuation", text, footnoteEditingCodec())
        let before = editing.snapshot(); let oldRoot = (before.tree.root as RawSyntaxNode).getOrThrow(); let tail = oldRoot.childAt(oldRoot.childCount - 1)
        let at = text.indexOf("文").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "文".size), "😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        @Expect(footnoteEditingDefinition(legacy, "a").getOrThrow().content, "中\n😀")
        let projection = (after.tree.exportProjection("FootnotePlugin").getOrThrow() as FootnoteExportProjection).getOrThrow()
        @Expect(projection.numberUpdates.size, 0); @Expect(projection.visibilityUpdates.size, 0)
        let expected = text[..at] + "😀" + text[at + "文".size..]; let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html()); @Expect(legacy.toMarkdown(), fresh.markdown()); @Expect(legacy.toTypst(), fresh.typst())
        let nextRoot = (after.tree.root as RawSyntaxNode).getOrThrow(); @Expect(refEq(tail, nextRoot.childAt(nextRoot.childCount - 1)), true)
        @Expect(footnoteEditingDefinition(before.tree.materializeLegacy(), "a").getOrThrow().content, "中\n文")
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func referencesInsideHiddenDuplicateBodiesDoNotAllocateVisibleNumbers() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FootnotePlugin())
        let text = "lead [^a]\n\n[^a]: first\n\n[^a]: hidden [^b]\n\noutside [^c]"
        let editing = app.createEditingSession("footnote-hidden-citations", text, footnoteEditingCodec())
        let before = editing.snapshot(); let oldRefs = ArrayList<FootnoteReferenceNode>()
        footnoteEditingReferences(before.tree.materializeLegacy(), oldRefs)
        @Expect(oldRefs.size, 2); @Expect(oldRefs[1].footnoteId, "c"); @Expect(oldRefs[1].footnoteNumber, 2)
        let at = text.indexOf("[^b]").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "d")])
        let first = editing.flush(); @Expect(first.reason, ""); @Expect(first.committed, true)
        let middle = editing.snapshot(); let current = text[..at] + "d" + text[at + 1..]
        let refs = ArrayList<FootnoteReferenceNode>(); footnoteEditingReferences(middle.tree.materializeLegacy(), refs)
        @Expect(refs.size, 2); @Expect(refs[1].footnoteNumber, 2)
        let winner = current.indexOf("[^a]:").getOrThrow() + 2
        editing.applyEdits(1, [EditingTextEdit(EditingRange(winner, winner + 1), "z")])
        let second = editing.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let exposed = ArrayList<FootnoteReferenceNode>(); footnoteEditingReferences(legacy, exposed)
        @Expect(exposed.size, 3); @Expect(exposed[1].footnoteId, "d"); @Expect(exposed[1].footnoteNumber, 2); @Expect(exposed[2].footnoteNumber, 3)
        let expected = current[..winner] + "z" + current[winner + 1..]
        @Expect(legacy.toHtml(), app.parse(expected).html()); @Expect(legacy.toTypst(), app.parse(expected).typst())
        @Expect(oldRefs[1].footnoteNumber, 2)
        before.release(); middle.release(); after.release(); editing.close()
    }

}
