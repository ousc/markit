package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.nodes.{Node, NodeCodec, RawSyntaxNode}
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.session.ParseOptions
import markit.core.source.SourceRetentionMode
import markit.plugins.standard.block.paragraph.*
import markit.plugins.gfm.block.task_list.*

private func taskListCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerTaskListEditingCodecs(codec); return codec
}
private func taskListApp(): Markit { return Markit.empty().use(ParagraphPlugin()).use(TaskListPlugin()) }
private func taskListFresh(app: Markit, source: String): Node {
    let session = app.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
        emitHtmlFragments: false, emitPreview: false))
    session.feed(source); session.finalize(); return session.snapshot().root
}
@Test
@Tag[Task09TaskListEditing, GfmEditing]
class Task09TaskListEditingTests {
    @TestCase
    func bodyEditRetainsOtherItemsAndOldSnapshotWithRealRaw() {
        let text = "- [ ] alpha\r\n- [x] bravo\r\n\r\ntail"
        let app = taskListApp(); let editing = app.createEditingSession("task-list", text, taskListCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let sibling = root.childAt(0).childAt(1); let tail = root.childAt(1)
        let at = text.indexOf("alpha").getOrThrow() + 1
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "中😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let next = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(sibling, next.childAt(0).childAt(1)), true); @Expect(refEq(tail, next.childAt(1)), true)
        let expected = text[..at] + "中😀" + text[at + 1..]
        let oracleSession = app.createEditingSession("task-fresh", expected, taskListCodec()); let oracle = oracleSession.snapshot()
        @Expect(after.tree.materializeLegacy().toString() == oracle.tree.materializeLegacy().toString(), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); oracle.release(); editing.close(); oracleSession.close()
    }
    @TestCase
    func checkboxItemReparseThenBodyEditKeepsFollowingItem() {
        let text = "- [ ] alpha\n- [x] bravo\n\ntail"
        let app = taskListApp(); let editing = app.createEditingSession("task-checkbox", text, taskListCodec())
        let before = editing.snapshot(); let sibling = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(3, 4), "x")])
        let checked = editing.flush(); @Expect(checked.reason, ""); @Expect(checked.committed, true)
        let middle = editing.snapshot(); let expected = "- [x] alpha\n- [x] bravo\n\ntail"
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(middle.tree.materializeLegacy().toJson(), taskListFresh(app, expected).toJson())
        @Expect((middle.tree.materializeLegacy().children[0].children[0] as TaskListItemNode).getOrThrow().checked, true)
        @Expect(refEq(sibling, (middle.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(1)), true)
        editing.applyEdits(1, [EditingTextEdit(EditingRange(7, 8), "Z")])
        let body = editing.flush(); @Expect(body.reason, ""); @Expect(body.committed, true)
        let after = editing.snapshot()
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected[..7] + "Z" + expected[8..]).html())
        @Expect(refEq(sibling, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(1)), true)
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); middle.release(); after.release(); editing.close()
    }
    @TestCase
    func checkboxRoundTripPreservesLastItemBlankLineAndLooseStructure() {
        let text = "- [ ] task\r\n\r\ntail"
        let app = taskListApp()
        let editing = app.createEditingSession("task-checkbox-blank-line", text, taskListCodec())
        let before = editing.snapshot()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        for (step in 0..2) {
            let marker = if (step == 0) { "x" } else { " " }
            let expected = text[..3] + marker + text[4..]
            editing.applyEdits(step, [EditingTextEdit(EditingRange(3, 4), marker)])
            let result = editing.flush()
            @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
            let snapshot = editing.snapshot()
            @Expect(refEq(tail, (snapshot.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
            @Expect(snapshot.tree.materializeLegacy().toJson(), taskListFresh(app, expected).toJson())
            snapshot.release()
        }
        @Expect(before.tree.materializeLegacy().toJson(), taskListFresh(app, text).toJson())
        before.release(); editing.close()
    }
    @TestCase
    func longItemTwoAcknowledgementsKeepOneLogicalOwnerAndColdSibling() {
        let gap = String.fromUtf8(Array<Byte>(65536, repeat: b'a'))
        let text = "- [ ] first " + gap + " last\n- [x] cold\n\ntail"
        let app = taskListApp(); let editing = app.createEditingSession("task-long", text, taskListCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let owner = root.childAt(0).childAt(0).childAt(0).identity.nodeId; let cold = root.childAt(0).childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(8, 9), "中文")])
        let current = text[..8] + "中文" + text[9..]; let at = current.indexOf("last").getOrThrow() + 1
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at + 1), "😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let next = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(next.childAt(0).childAt(0).childAt(0).identity.nodeId, owner)
        @Expect(refEq(cold, next.childAt(0).childAt(1)), true)
        @Expect(after.tree.materializeLegacy().toHtml() == app.parse(current[..at] + "😀" + current[at + 1..]).html(), true)
        @Expect(before.tree.materializeLegacy().toHtml() == app.parse(text).html(), true)
        before.release(); after.release(); editing.close()
    }
}
