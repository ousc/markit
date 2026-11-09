package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.gfm.block.table.*
import markit.plugins.standard.block.divider.*

private func tableEditingCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerTableEditingCodecs(codec); return codec
}
@Test
@Tag[Task09TableEditing, GfmEditing]
class Task09TableEditingTests {
    @TestCase
    func insertedTailRowCanBeDeletedWithoutKeepingCollapsedOldRows() {
        let text = "| a | b |\n| --- | --- |\n| c | d |"
        let suffix = "\n| e | f |"
        let app = Markit.empty().use(ParagraphPlugin()).use(TablePlugin())
        let session = app.createEditingSession("table-tail-rows", text, tableEditingCodec())
        let before = session.snapshot()
        session.applyEdits(0, [EditingTextEdit(EditingRange(text.size, text.size), suffix)])
        let added = session.flush(); @Expect(added.reason, ""); @Expect(added.committed, true)
        let middle = session.snapshot(); let threeRows = middle.tree.materializeLegacy()
        @Expect(threeRows.children[0].children.size, 3)
        @Expect(threeRows.toHtml(), app.parse(text + suffix).html())
        session.applyEdits(1, [EditingTextEdit(EditingRange(text.size, text.size + suffix.size), "")])
        let removed = session.flush(); @Expect(removed.reason, ""); @Expect(removed.committed, true)
        let after = session.snapshot(); let actual = after.tree.materializeLegacy(); let fresh = app.parse(text)
        @Expect(actual.children[0].children.size, 2)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse(text + suffix).html())
        @Expect(before.tree.materializeLegacy().toHtml(), fresh.html())
        before.release(); middle.release(); after.release(); session.close()
    }
    @TestCase
    func sharedDividerRunsKeepOriginalGreedyOwnershipAcrossDeleteAndRestore() {
        let text = "---\n\n| a | b |\n| --- | --- |\n| x | y |\n\n---\n\n| c | d |\n| --- | --- |\n| z | w |\n\n---\n\ntail"
        let codec = tableEditingCodec(); registerDividerEditingCodecs(codec)
        let app = Markit.empty().use(ParagraphPlugin()).use(DividerPlugin())
            .use(TablePlugin(config: TableConfig(enableThreeLineTable: true)))
        let session = app.createEditingSession("shared-table-divider", text, codec)
        let before = session.snapshot(); let initial = before.tree.materializeLegacy()
        @Expect(initial.toHtml(), app.parse(text).html())
        @Expect(initial.children[1].string("tableStyle"), Some("three-line"))
        @Expect(initial.children[3].string("tableStyle").isNone(), true)
        session.applyEdits(0, [EditingTextEdit(EditingRange(0, 3), "text")])
        let changed = session.flush(); @Expect(changed.reason, ""); @Expect(changed.committed, true)
        let middle = session.snapshot(); let current = "text" + text[3..]
        let actual = middle.tree.materializeLegacy(); let fresh = app.parse(current)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(actual.children[1].string("tableStyle").isNone(), true)
        @Expect(actual.children[3].string("tableStyle"), Some("three-line"))
        session.applyEdits(1, [EditingTextEdit(EditingRange(0, 4), "---")])
        let restored = session.flush(); @Expect(restored.reason, ""); @Expect(restored.committed, true)
        let after = session.snapshot()
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse(current).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); middle.release(); after.release(); session.close()
    }
    @TestCase
    func threeLineExportRetractsAndRestoresTheExistingAdjacencySemantics() {
        let text = "---\n\n| a | b |\n| --- | --- |\n| x | y |\n\n---\n\ntail"
        let codec = tableEditingCodec(); registerDividerEditingCodecs(codec)
        let app = Markit.empty().use(ParagraphPlugin()).use(DividerPlugin())
            .use(TablePlugin(config: TableConfig(enableThreeLineTable: true)))
        let editing = app.createEditingSession("three-line", text, codec)
        let before = editing.snapshot()
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        let at = text.lastIndexOf("---").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 3), "normal")])
        let removed = editing.flush(); @Expect(removed.reason, ""); @Expect(removed.committed, true)
        let middle = editing.snapshot(); let changed = text[..at] + "normal" + text[at + 3..]
        let actual = middle.tree.materializeLegacy(); let fresh = app.parse(changed)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(actual.children[1].string("tableStyle").isNone(), true)
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at + 6), "---")])
        let restored = editing.flush(); @Expect(restored.reason, ""); @Expect(restored.committed, true)
        let after = editing.snapshot()
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); middle.release(); after.release(); editing.close()
    }
    @TestCase
    func thousandRowsEditOneRepeatedCellAndRetainOtherRows() {
        let source = StringBuilder(); source.append("| a | b |\r\n| --- | --- |\r\n")
        for (_ in 0..1000) { source.append("| repeat | repeat |\r\n") }
        source.append("\r\ntail")
        let text = source.toString(); let at = text.indexOf("repeat | repeat").getOrThrow() + "repeat | ".size
        let app = Markit.empty().use(ParagraphPlugin()).use(TablePlugin())
        let editing = app.createEditingSession("large-table", text, tableEditingCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let table = root.childAt(0); let stable = table.childAt(900); let tail = root.childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 6), "中文😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let next = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(next.childAt(0).identity.nodeId, table.identity.nodeId)
        @Expect(refEq(stable, next.childAt(0).childAt(900)), true); @Expect(refEq(tail, next.childAt(1)), true)
        let legacy = after.tree.materializeLegacy(); let row = legacy.children[0].children[1]
        @Expect((row.children[0] as TableCellNode).getOrThrow().content, "repeat")
        @Expect((row.children[1] as TableCellNode).getOrThrow().content, "中文😀")
        @Expect(row.children[1].children[0].sourceSpan.startByte, at)
        let expected = text[..at] + "中文😀" + text[at + 6..]
        @Expect(legacy.toHtml() == app.parse(expected).html(), true)
        @Expect(before.tree.materializeLegacy().toHtml() == app.parse(text).html(), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func alignmentColumnChangeUsesOriginalHeaderGrammarAndThenReturnsToRowEdits() {
        let text = "| a | b |\n| --- | --- |\n| x | x |\n\ntail"
        let app = Markit.empty().use(ParagraphPlugin()).use(TablePlugin())
        let editing = app.createEditingSession("table-alignment", text, tableEditingCodec())
        let start = text.indexOf("--- | ---").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(start, start + 3), ":---:")])
        let first = editing.flush(); @Expect(first.reason, ""); @Expect(first.committed, true)
        let middle = editing.snapshot(); let expected = text[..start] + ":---:" + text[start + 3..]
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        let secondX = expected.indexOf("x | x").getOrThrow() + 4
        editing.applyEdits(1, [EditingTextEdit(EditingRange(secondX, secondX + 1), "z")])
        let second = editing.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let after = editing.snapshot()
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected[..secondX] + "z" + expected[secondX + 1..]).html())
        middle.release(); after.release(); editing.close()
    }
}
