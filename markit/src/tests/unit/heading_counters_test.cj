package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{Node, NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.heading.*
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.pilot.renderStandardPilotChanges
import markit.plugins.anchor.{AutoAnchorPlugin, AutoAnchorConfig}
import markit.plugins.toc.HeadingQuerySnapshot

private func counterApp(initial!: Array<Int64> = [0, 0, 0, 0, 0, 0]): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin(
        numberingConfig: HeadingNumberingConfig(enabled: true, initialCounters: Some(initial))))
        .use(AutoAnchorPlugin(config: AutoAnchorConfig(block: true)))
}
private func counterCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    return codec
}
private func expectCounterOutput(actual: Node, expected: Node): Unit {
    @Expect(actual.toHtml(), expected.toHtml()); @Expect(actual.toMarkdown(), expected.toMarkdown())
    @Expect(actual.toTypst(), expected.toTypst())
}

@Test
@Tag[WorkspaceHeadingCounters]
class Task14HeadingCounterTests {
    @TestCase
    func entryRebindingPublishesRealIndexAndHeadersWithoutSourceEdits() {
        let text = "# one\n\nbody😀\n\n## two"
        let editing = counterApp().createEditingSession("counter-view", text, counterCodec())
        let before = editing.snapshot(); let oldHtml = before.tree.materializeLegacy().toHtml()
        let raw = (before.tree.root as RawSyntaxNode).getOrThrow(); let cold = raw.childAt(1)
        let oldQuery = HeadingQuerySnapshot(before.tree)
        let initial = [8, 0, 0, 0, 0, 0]
        let next = setHeadingInitialCounters(editing, initial)
        @Expect(next.tree.version, 0); @Expect(editing.versions.sourceVersion, 0); @Expect(editing.versions.parseVersion, 0)
        @Expect(editing.source.current.sliceBytes(0, text.size), text)
        @Expect(refEq(next.tree.raw(cold.identity.nodeId).getOrThrow(), cold), true)
        @Expect((next.tree.root as RawSyntaxNode).getOrThrow().childAt(0).identity.nodeId, raw.childAt(0).identity.nodeId)
        let query = oldQuery.advance(next.tree)
        @Expect(query.values[0].number, "9"); @Expect(query.values[1].number, "9.1")
        @Expect(oldQuery.values[0].number, "1")
        let index = headingIndexFor(next.effects).getOrThrow()
        @Expect(index.outputCounters[0], 9); @Expect(index.outputCounters[1], 1)
        expectCounterOutput(next.tree.materializeLegacy(), counterApp(initial: initial).parse(text).root())
        @Expect(before.tree.materializeLegacy().toHtml(), oldHtml)
        // Same source version still carries actual header patches.
        let changes = renderStandardPilotChanges(next, previous: Some(before))
        @Expect(changes.contains("nodeTemplate"), true); @Expect(changes.contains("9.1"), true)
        before.release(); next.release(); editing.close()
    }

    @TestCase
    func subsequentBodyAndHeadingRecoveryUseThePublishedEntryIndex() {
        let text = "# one\n\nbody\n\n## two"
        let editing = counterApp().createEditingSession("counter-recovery", text, counterCodec())
        let original = editing.snapshot(); let originalHtml = original.tree.materializeLegacy().toHtml()
        let initial = [4, 0, 0, 0, 0, 0]
        let bound = setHeadingInitialCounters(editing, initial)
        let at = text.indexOf("body").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "B")])
        @Expect(editing.flush().committed, true)
        let body = editing.snapshot(); let bodyText = text[..at] + "B" + text[at + 1..]
        expectCounterOutput(body.tree.materializeLegacy(), counterApp(initial: initial).parse(bodyText).root())
        // The original checkpoint predates the semantic-only publication.
        editing.applyEdits(1, [EditingTextEdit(EditingRange(2, 5), "changed")])
        @Expect(editing.flush().committed, true)
        let after = editing.snapshot(); let current = bodyText[..2] + "changed" + bodyText[5..]
        expectCounterOutput(after.tree.materializeLegacy(), counterApp(initial: initial).parse(current).root())
        let query = HeadingQuerySnapshot(after.tree)
        @Expect(query.values[0].number, "5"); @Expect(query.values[1].number, "5.1")
        @Expect(headingIndexFor(after.effects).getOrThrow().outputCounters[0], 5)
        @Expect(original.tree.materializeLegacy().toHtml(), originalHtml)
        @Expect(HeadingQuerySnapshot(bound.tree).values[0].number, "5")
        original.release(); bound.release(); body.release(); after.release(); editing.close()
    }

    @TestCase
    func rejectedSemanticPublicationKeepsEffectsStateAndOldSnapshotsAtomic() {
        let text = "# one\n\nbody"
        let editing = counterApp().createEditingSession("counter-atomic", text, counterCodec())
        let before = editing.snapshot(); let html = before.tree.materializeLegacy().toHtml()
        var threw = false
        try {
            let ignored = editing.publishSemanticChanges(0, { context =>
                context.session.symbolTables.get(HeadingPlugin.stateKey).setInitialCounters(context, [99, 0, 0, 0, 0, 0])
                throw IllegalArgumentException("reject this prepared input")
            })
        } catch (_: Exception) { threw = true }
        @Expect(threw, true)
        let unchanged = editing.snapshot()
        @Expect(refEq(unchanged.tree, before.tree), true)
        @Expect(headingIndexFor(unchanged.effects).getOrThrow().outputCounters[0], 1)
        @Expect(unchanged.tree.materializeLegacy().toHtml(), html)
        let rebound = setHeadingInitialCounters(editing, [2, 0, 0, 0, 0, 0])
        @Expect(HeadingQuerySnapshot(rebound.tree).values[0].number, "3")
        @Expect(before.tree.materializeLegacy().toHtml(), html)
        before.release(); unchanged.release(); rebound.release(); editing.close()
    }

    @TestCase
    func pendingSourceAndMalformedCounterInputsCannotPublish() {
        let editing = counterApp().createEditingSession("counter-pending", "# one", counterCodec())
        var invalid = false
        try { let ignored = setHeadingInitialCounters(editing, [1]) } catch (_: Exception) { invalid = true }
        @Expect(invalid, true)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(2, 5), "two")])
        var pending = false
        try { let ignored = setHeadingInitialCounters(editing, [1, 0, 0, 0, 0, 0]) } catch (_: Exception) { pending = true }
        @Expect(pending, true); @Expect(editing.versions.sourceVersion, 1); @Expect(editing.versions.parseVersion, 0)
        @Expect(editing.flush().committed, true)
        let after = editing.snapshot(); expectCounterOutput(after.tree.materializeLegacy(), counterApp().parse("# two").root())
        after.release(); editing.close()
    }
}
