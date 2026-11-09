package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.*
import markit.core.nodes.*
import markit.core.source.SourceRetentionMode
import markit.core.session.ParseOptions
import markit.plugins.standard.block.list.*
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.heading.*
import markit.plugins.standard.block.blockquote.*

private func listTestApp(): Markit {
    return Markit.empty().use(ListPlugin()).use(ParagraphPlugin()).use(HeadingPlugin()).use(BlockquotePlugin())
}
private func listTestCodec(): NodeCodec {
    let codec = NodeCodec(); registerListEditingCodecs(codec); registerParagraphEditingCodecs(codec)
    registerHeadingEditingCodecs(codec); registerBlockquoteEditingCodecs(codec); return codec
}
private func listFreshTree(text: String): Node {
    let session = listTestApp().createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
        emitHtmlFragments: false, emitPreview: false))
    session.feed(text); session.finalize(); return session.snapshot().root
}
private func listEqual(actual: String, expected: String): Bool {
    if (actual == expected) { return true }
    var i: Int64 = 0; let size = if (actual.size < expected.size) { actual.size } else { expected.size }
    while (i < size && actual[i] == expected[i]) { i += 1 }
    println("List output differs at UTF-8 byte ${i}; actual=${actual.size}, expected=${expected.size}")
    let first = if (i > 64) { i - 64 } else { 0 }
    let a = if (i + 96 < actual.size) { i + 96 } else { actual.size }
    let b = if (i + 96 < expected.size) { i + 96 } else { expected.size }
    println("actual: " + actual[first..a])
    println("fresh: " + expected[first..b])
    return false
}

@Test
@Tag[ListEditing, StandardEditing]
class Task07ListEditingTests {
    @TestCase
    func quotedListItemEditDoesNotRebuildItsListOrOtherItems() {
        let text = "> - alpha\n> - bravo\n>\n> # kept\n\noutside"
        let editing = listTestApp().createEditingSession("list-quoted", text, listTestCodec())
        let before = editing.snapshot(); let outer = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let list = outer.childAt(0); let stable = list.childAt(1); let heading = outer.childAt(1)
        let at = text.indexOf("alpha").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "X")]); let flushed = editing.flush(); if (!flushed.committed) { println("List flush: " + flushed.reason) }; @Expect(flushed.committed, true)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        @Expect(current.childAt(0).identity.nodeId, list.identity.nodeId)
        @Expect(refEq(current.childAt(0).childAt(1), stable), true)
        @Expect(refEq(current.childAt(1), heading), true)
        let next = text[..at] + "X" + text[at + 1..]
        @Expect(after.tree.materializeLegacy().toHtml(), listTestApp().parse(next).html())
        @Expect(listEqual(after.tree.materializeLegacy().toString(), listFreshTree(next).toString()), true)
        @Expect(listEqual(before.tree.materializeLegacy().toString(), listFreshTree(text).toString()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func ordinaryItemEditKeepsOtherItemsAndOriginalSingleTextShape() {
        let text = "- alpha\n- bravo\n- charlie\n\noutside"
        let editing = listTestApp().createEditingSession("list-items", text, listTestCodec())
        let before = editing.snapshot(); let list = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let stable = list.childAt(2); let item = list.childAt(1)
        @Expect(listEqual(before.tree.materializeLegacy().toString(), listFreshTree(text).toString()), true)
        let at = text.indexOf("bravo").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "X")])
        let changed = editing.flush(); if (!changed.committed) { println("List flush: " + changed.reason) }; @Expect(changed.committed, true); @Expect(changed.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        @Expect(current.identity.nodeId, list.identity.nodeId)
        @Expect(current.childAt(1).identity.nodeId, item.identity.nodeId)
        @Expect(refEq(current.childAt(2), stable), true)
        let next = text[..at] + "X" + text[at + 1..]
        @Expect(after.tree.materializeLegacy().toHtml(), listTestApp().parse(next).html())
        @Expect(listEqual(after.tree.materializeLegacy().toString(), listFreshTree(next).toString()), true)
        @Expect(listEqual(before.tree.materializeLegacy().toString(), listFreshTree(text).toString()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func giantItemTwoAcknowledgedEditsKeepItsInlineOwnerAndSuffix() {
        let body = String.fromUtf8(Array<Byte>(65536, repeat: b'x'))
        let text = "1. " + body + "\n2. kept\n\noutside"
        let editing = listTestApp().createEditingSession("list-long", text, listTestCodec())
        let before = editing.snapshot(); let list = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let paragraph = list.childAt(0).childAt(0); let stable = list.childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(100, 101), "A")])
        editing.applyEdits(1, [EditingTextEdit(EditingRange(50000, 50001), "B")])
        let flushed = editing.flush(); if (!flushed.committed) { println("List flush: " + flushed.reason) }; @Expect(flushed.committed, true)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        @Expect(current.childAt(0).childAt(0).identity.nodeId, paragraph.identity.nodeId)
        @Expect(refEq(current.childAt(1), stable), true)
        let next = text[..100] + "A" + text[101..50000] + "B" + text[50001..]
        @Expect(listEqual(after.tree.materializeLegacy().toHtml(), listTestApp().parse(next).html()), true)
        @Expect(listEqual(after.tree.materializeLegacy().toString(), listFreshTree(next).toString()), true)
        @Expect(listEqual(before.tree.materializeLegacy().toString(), listFreshTree(text).toString()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func nestedItemEditKeepsFollowingNestedSiblingAndOuterItem() {
        let text = "- parent\n  - alpha\n  - bravo\n- kept\n\noutside"
        let editing = listTestApp().createEditingSession("list-nested", text, listTestCodec())
        let before = editing.snapshot(); let list = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let kept = list.childAt(1); let nested = list.childAt(0).childAt(1); let nestedKept = nested.childAt(1)
        let at = text.indexOf("alpha").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "X")]); let flushed = editing.flush(); if (!flushed.committed) { println("List flush: " + flushed.reason) }; @Expect(flushed.committed, true)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        @Expect(refEq(current.childAt(1), kept), true)
        @Expect(refEq(current.childAt(0).childAt(1).childAt(1), nestedKept), true)
        let next = text[..at] + "X" + text[at + 1..]
        @Expect(after.tree.materializeLegacy().toHtml(), listTestApp().parse(next).html())
        @Expect(listEqual(after.tree.materializeLegacy().toString(), listFreshTree(next).toString()), true)
        @Expect(listEqual(before.tree.materializeLegacy().toString(), listFreshTree(text).toString()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func itemNewlineUsesOriginalGrammarWithoutRebuildingSiblingItems() {
        let text = "- alpha\n- bravo\n- charlie\n\noutside"
        let editing = listTestApp().createEditingSession("list-item-window", text, listTestCodec())
        let before = editing.snapshot(); let list = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let stable = list.childAt(2); let at = text.indexOf("bravo").getOrThrow() + 3
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), "\n  continued ")]); let flushed = editing.flush(); if (!flushed.committed) { println("List flush: " + flushed.reason) }; @Expect(flushed.committed, true)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        @Expect(refEq(current.childAt(2), stable), true)
        let next = text[..at] + "\n  continued " + text[at..]
        @Expect(after.tree.materializeLegacy().toHtml(), listTestApp().parse(next).html())
        @Expect(listEqual(after.tree.materializeLegacy().toString(), listFreshTree(next).toString()), true)
        @Expect(listEqual(before.tree.materializeLegacy().toString(), listFreshTree(text).toString()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func markerRemovalReentersRealContinuationAndPreservesOldSnapshot() {
        let text = "1. alpha\n2. bravo\n\noutside"
        let editing = listTestApp().createEditingSession("list-marker", text, listTestCodec())
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(0, 3), "")]); let flushed = editing.flush(); if (!flushed.committed) { println("List flush: " + flushed.reason) }; @Expect(flushed.committed, true)
        let after = editing.snapshot(); let next = text[3..]
        @Expect(after.tree.materializeLegacy().toHtml(), listTestApp().parse(next).html())
        @Expect(listEqual(after.tree.materializeLegacy().toString(), listFreshTree(next).toString()), true)
        @Expect(listEqual(before.tree.materializeLegacy().toString(), listFreshTree(text).toString()), true)
        before.release(); after.release(); editing.close()
    }
}
