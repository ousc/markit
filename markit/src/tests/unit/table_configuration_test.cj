package markit.tests.unit

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.incremental.EditingDocumentSnapshot
import markit.core.nodes.{NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.divider.{DividerPlugin, registerDividerEditingCodecs}
import markit.plugins.gfm.block.table.*
import markit.plugins.standard.pilot.StandardEditingPilot

private func configurationTableApp(enabled: Bool): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(DividerPlugin()).use(TablePlugin(config: TableConfig(enableThreeLineTable: enabled)))
}
private func configurationTableRoot(snapshot: EditingDocumentSnapshot): RawSyntaxNode {
    return (snapshot.tree.root as RawSyntaxNode).getOrThrow()
}
private func configurationTableFresh(snapshot: EditingDocumentSnapshot, enabled: Bool, source: String): Unit {
    let expected = configurationTableApp(enabled).parse(source); let actual = snapshot.tree.materializeLegacy()
    @Expect(actual.toHtml(), expected.html()); @Expect(actual.toMarkdown(), expected.markdown()); @Expect(actual.toTypst(), expected.typst())
    @Expect((snapshot.tree.exportProjection("TablePlugin").getOrThrow() as TableThreeLineExport).getOrThrow().enabled, enabled)
}

@Test
@Tag[Task15TableConfiguration, WorkspaceEditing]
class Task15TableConfigurationTests {
    @TestCase
    func tableProjectionDoesNotResendEditedParagraphText() {
        let text = StringBuilder()
        for (_ in 0..8192) { text.append("中") }
        let paragraph = text.toString()
        let source = paragraph + "\n\ncold outside"
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerDividerEditingCodecs(codec); registerTableEditingCodecs(codec)
        let session = configurationTableApp(true).createEditingSession("table-projection-text-splice", source, codec)
        let old = session.snapshot()
        try {
            let at = paragraph.size / 2
            session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "中".size), "界")])
            @Expect(session.flush().committed, true)
            let current = session.snapshot()
            try {
                let wire = StandardEditingPilot.renderChanges(current, previous: Some(old))
                @Expect(wire.contains("textSplice"), true)
                @Expect(wire.contains("中中中中"), false)
                @Expect(wire.contains("cold outside"), false)
                configurationTableFresh(current, true, source[..at] + "界" + source[at + "中".size..])
            } finally { current.release() }
        } finally { old.release(); session.close() }
    }

    @TestCase
    func threeLineOptionRoundTripUpdatesActualAdjacentHeadersAndSurvivesLaterRowEdits() {
        let source = "before\n\n---\n\n| A | B |\n| --- | --- |\n| one | two |\n\n---\n\noutside"
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerDividerEditingCodecs(codec); registerTableEditingCodecs(codec)
        let session = configurationTableApp(false).createEditingSession("table-three-line-configuration", source, codec)
        let old = session.snapshot(); let root = configurationTableRoot(old)
        let outside = root.childAt(root.childCount - 1); let text = outside.childAt(0)
        let oldText = (text.payload as PersistentTextPayload).getOrThrow()
        let sourceRoot = session.source.current; let oldHtml = old.tree.materializeLegacy().toHtml()
        let retained = ArrayList<EditingDocumentSnapshot>()
        try {
            configurationTableFresh(old, false, source)
            @Expect(oldHtml.contains("table-three-line"), false)
            StandardEditingPilot.renderChanges(old)
            let enabled = setTableThreeLineConfiguration(session, true); retained.add(enabled)
            let onPatch = StandardEditingPilot.renderChanges(enabled, previous: Some(old))
            configurationTableFresh(enabled, true, source)
            @Expect(enabled.tree.materializeLegacy().toHtml().contains("table-three-line"), true)
            let updates = (enabled.tree.exportProjection("TablePlugin").getOrThrow() as TableThreeLineExport).getOrThrow().metadataUpdates
            @Expect(updates.contains(root.childAt(1).identity.nodeId), true)
            @Expect(updates.contains(root.childAt(2).identity.nodeId), true)
            @Expect(updates.contains(root.childAt(3).identity.nodeId), true)
            @Expect(onPatch.contains("table-three-line"), true)
            let enabledHtml = enabled.tree.materializeLegacy().toHtml()
            let disabled = setTableThreeLineConfiguration(session, false); retained.add(disabled)
            StandardEditingPilot.renderChanges(disabled, previous: Some(enabled))
            configurationTableFresh(disabled, false, source)
            @Expect(disabled.tree.materializeLegacy().toHtml(), oldHtml)
            @Expect((disabled.tree.exportProjection("TablePlugin").getOrThrow() as TableThreeLineExport).getOrThrow().metadataUpdates.isEmpty(), false)
            @Expect(session.versions.sourceVersion, 0); @Expect(session.versions.parseVersion, 0)
            @Expect(refEq((sourceRoot as Object).getOrThrow(), (session.source.current as Object).getOrThrow()), true)
            @Expect(refEq(root, configurationTableRoot(disabled)), true)
            let configured = setTableThreeLineConfiguration(session, true); retained.add(configured)
            StandardEditingPilot.renderChanges(configured, previous: Some(disabled))
            let at = source.indexOf("one").getOrThrow()
            session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "O")])
            let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
            let current = session.snapshot(); retained.add(current)
            StandardEditingPilot.renderChanges(current, previous: Some(configured))
            configurationTableFresh(current, true, source[..at] + "One" + source[at + 3..])
            @Expect(session.versions.sourceVersion, 1); @Expect(session.versions.parseVersion, 1)
            @Expect(refEq(outside, configurationTableRoot(current).childAt(root.childCount - 1)), true)
            let currentText = configurationTableRoot(current).childAt(root.childCount - 1).childAt(0)
            @Expect(currentText.identity.nodeId, text.identity.nodeId)
            @Expect((currentText.payload as PersistentTextPayload).getOrThrow().sharesTextRoot(oldText), true)
            @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
            @Expect(enabled.tree.materializeLegacy().toHtml(), enabledHtml)
            configurationTableFresh(disabled, false, source)
        } finally { for (snapshot in retained) { snapshot.release() }; old.release(); session.close() }
    }
}
