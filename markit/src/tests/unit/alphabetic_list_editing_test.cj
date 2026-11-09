package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.core.editing.{EditingRange, EditingTextEdit, AnchorAffinity}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.gfm.block.alphabetic_list.*

private func alphabeticListCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerAlphabeticListEditingCodecs(codec); return codec
}
private func alphabeticListApp(): Markit { return Markit.empty().use(ParagraphPlugin()).use(AlphabeticListPlugin()) }
@Test
@Tag[Task09AlphabeticListEditing, GfmEditing]
class Task09AlphabeticListEditingTests {
    @TestCase
    func changingSecondByteToAlphabeticDelimiterStillReparsesBlock() {
        let text = "a? item\n\ncold"
        let app = alphabeticListApp()
        for (delimiter in [".", ")"]) {
            let editing = app.createEditingSession("alpha-start:${delimiter}", text, alphabeticListCodec())
            let before = editing.snapshot()
            editing.applyEdits(0, [EditingTextEdit(EditingRange(1, 2), delimiter)])
            @Expect(editing.flush().committed, true)
            let after = editing.snapshot()
            let actual = after.tree.materializeLegacy()
            let expected = app.parse("a" + delimiter + text[2..])
            @Expect(actual.children[0] is AlphabeticListNode, true)
            @Expect(actual.toHtml(), expected.html())
            @Expect(actual.toMarkdown(), expected.markdown())
            @Expect(actual.toTypst(), expected.typst())
            @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
            before.release(); after.release(); editing.close()
        }
    }

    @TestCase
    func tabAndMultipleSpaceMarkersKeepRealEndpointsWithoutInventedInteriorAnchors() {
        let text = "A)\t甲😀\r\nB)    bravo\r\n\r\ntail"
        let app = alphabeticListApp(); let session = app.createEditingSession("alpha-spacing", text, alphabeticListCodec())
        let before = session.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let payload = (root.childAt(0).childAt(0).payload as AlphabeticListPayload).getOrThrow()
        @Expect(payload.data.raw.partAt(0).mapByte(1, AnchorAffinity.After).isNone(), true)
        let at = text.indexOf("bravo").getOrThrow() + 1
        session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "中")])
        let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = session.snapshot(); let fresh = app.parse(text[..at] + "中" + text[at + 1..])
        let actual = after.tree.materializeLegacy()
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown())
        @Expect(actual.toTypst(), fresh.typst())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); session.close()
    }
    @TestCase
    func bodyEditRetainsOtherItemsAndOldSnapshotWithRealRaw() {
        let text = "a. alpha\r\nb. bravo\r\n\r\ntail"
        let app = alphabeticListApp(); let editing = app.createEditingSession("alphabetic-list", text, alphabeticListCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let sibling = root.childAt(0).childAt(1); let tail = root.childAt(1)
        let at = text.indexOf("alpha").getOrThrow() + 1
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "中😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let next = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(sibling, next.childAt(0).childAt(1)), true); @Expect(refEq(tail, next.childAt(1)), true)
        let expected = text[..at] + "中😀" + text[at + 1..]
        let oracleSession = app.createEditingSession("task-fresh", expected, alphabeticListCodec()); let oracle = oracleSession.snapshot()
        let actualTree = after.tree.materializeLegacy().toString(); let freshTree = oracle.tree.materializeLegacy().toString()
        if (actualTree != freshTree) {
            var different: Int64 = 0
            while (different < actualTree.size && different < freshTree.size && actualTree[different] == freshTree[different]) { different += 1 }
            println("Alpha typed/raw first difference ${different}, actualBytes=${actualTree.size}, freshBytes=${freshTree.size}")
        }
        @Expect(actualTree == freshTree, true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); oracle.release(); editing.close(); oracleSession.close()
    }
    @TestCase
    func sequenceLetterBreakAndSubsequentBodyEditFollowActualGrammar() {
        let text = "a. alpha\nb. bravo\n\ntail"
        let app = alphabeticListApp(); let editing = app.createEditingSession("alpha-sequence", text, alphabeticListCodec())
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(9, 10), "d")])
        let changed = editing.flush(); @Expect(changed.reason, ""); @Expect(changed.committed, true)
        let middle = editing.snapshot(); let expected = "a. alpha\nd. bravo\n\ntail"
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        let at = expected.indexOf("bravo").getOrThrow() + 1
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at + 1), "中")])
        let body = editing.flush(); @Expect(body.reason, ""); @Expect(body.committed, true)
        let after = editing.snapshot()
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected[..at] + "中" + expected[at + 1..]).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); middle.release(); after.release(); editing.close()
    }
    @TestCase
    func longItemTwoAcknowledgementsKeepOneLogicalOwnerAndColdSibling() {
        let gap = String.fromUtf8(Array<Byte>(65536, repeat: b'a'))
        let text = "a. first " + gap + " last\nb. cold\n\ntail"
        let app = alphabeticListApp(); let editing = app.createEditingSession("task-long", text, alphabeticListCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let owner = root.childAt(0).childAt(0).childAt(0).identity.nodeId; let cold = root.childAt(0).childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(5, 6), "中文")])
        let current = text[..5] + "中文" + text[6..]; let at = current.indexOf("last").getOrThrow() + 1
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
