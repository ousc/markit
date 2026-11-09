package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.divider.*
import markit.plugins.standard.block.fenced_code_block.*
import markit.plugins.standard.pilot.StandardEditingPilot

private func fenceDividerCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
    registerDividerEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec); return codec
}
private func fenceDividerApp(): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(DividerPlugin()).use(FencedCodeBlockPlugin())
}

@Test
@Tag[Task07FenceEditing, StandardEditing]
class Task07FenceEditingTests {
    @TestCase
    func giantCodeLiteralSplicesWithoutRebuildingSiblingOrOldSegments() {
        let content = String.fromUtf8(Array<Byte>(131072, repeat: b'a'))
        let source = "```\n" + content + "\n```\n\ntail"
        let app = fenceDividerApp(); let editing = app.createEditingSession("giant-fence", source, fenceDividerCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let code = root.childAt(0); let tail = root.childAt(1)
        let old = (code.payload as FencePayload).getOrThrow(); let segment = old.text.segments(0, 1024)[0]
        editing.applyEdits(0, [EditingTextEdit(EditingRange(65540, 65541), "中")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let next = (after.tree.root as RawSyntaxNode).getOrThrow()
        let payload = (next.childAt(0).payload as FencePayload).getOrThrow()
        @Expect(next.childAt(0).identity.nodeId, code.identity.nodeId); @Expect(refEq(tail, next.childAt(1)), true)
        @Expect(refEq(segment, payload.text.segments(0, 1024)[0]), true)
        @Expect(after.patches[0].textSplices.size, 1); @Expect(after.patches[0].textSplices[0].inserted, "中")
        let expected = source[..65540] + "中" + source[65541..]
        @Expect(after.tree.materializeLegacy().toHtml() == app.parse(expected).html(), true)
        @Expect(before.tree.materializeLegacy().toHtml() == app.parse(source).html(), true)
        let patch = StandardEditingPilot.renderChanges(after, previous: Some(before))
        @Expect(patch.size < 2048, true); @Expect(patch.contains("literal"), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func codeCrLfIndentAndUnicodeKeepTypedLiteralAndPhysicalRaw() {
        let source = "  ~~~ text\r\n  first 中文\r\n  second\r\n  ~~~\r\n\ntail"
        let app = fenceDividerApp(); let editing = app.createEditingSession("crlf-fence", source, fenceDividerCodec())
        let at = source.indexOf("中文").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "中文".size), "😀")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let node = after.tree.materializeLegacy().children[0]
        let expected = source[..at] + "😀" + source[at + "中文".size..]
        @Expect(node is FencedCodeBlockNode, true)
        @Expect(node.literal, "first 😀\nsecond")
        @Expect(node.rawContent().contains("\r\n"), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        after.release(); editing.close()
    }
    @TestCase
    func closingFenceDeleteRestoreThenOrdinaryEditKeepsIncrementalTree() {
        let source = "```\nalpha\n```\n\ntail"
        let app = fenceDividerApp(); let editing = app.createEditingSession("closing-fence", source, fenceDividerCodec())
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(10, 13), "")])
        let first = editing.flush(); @Expect(first.reason, ""); @Expect(first.committed, true)
        let middle = editing.snapshot()
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse("```\nalpha\n\n\ntail").html())
        editing.applyEdits(1, [EditingTextEdit(EditingRange(10, 10), "```")])
        let second = editing.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let restored = editing.snapshot(); @Expect(restored.tree.materializeLegacy().toHtml(), app.parse(source).html())
        editing.applyEdits(2, [EditingTextEdit(EditingRange(5, 6), "Z")])
        let third = editing.flush(); @Expect(third.reason, ""); @Expect(third.committed, true)
        let after = editing.snapshot()
        @Expect(after.patches[0].textSplices.size, 1)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse("```\naZpha\n```\n\ntail").html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(source).html())
        before.release(); middle.release(); restored.release(); after.release(); editing.close()
    }

    @TestCase
    func openingFenceDeletionWithFinalLineEndingReparsesToEof() {
        let app = fenceDividerApp()
        for (ending in ["\n", "\r\n"]) {
            let prefix = "before" + ending + ending
            let suffix = "``text" + ending + "alpha" + ending + "```" + ending + ending + "tail" + ending
            let source = prefix + "`" + suffix
            let editing = app.createEditingSession("opening-fence-eof", source, fenceDividerCodec())
            let before = editing.snapshot()
            editing.applyEdits(0, [EditingTextEdit(EditingRange(prefix.size, prefix.size + 1), "")])
            let result = editing.flush()
            @Expect(result.reason, "")
            @Assert(result.committed)

            let after = editing.snapshot()
            let root = after.tree.materializeLegacy()
            @Assert(root.children.size == 3)
            @Expect(root.children[1].kind, "Paragraph")
            @Expect(root.children[2].kind, "FencedCodeBlock")
            @Expect(root.children[2].literal, "\ntail")
            @Expect(root.toHtml(), app.parse(prefix + suffix).html())
            @Expect(after.patches[0].deleteCount, 2)
            let oldTree = (before.tree.root as RawSyntaxNode).getOrThrow()
            let newTree = (after.tree.root as RawSyntaxNode).getOrThrow()
            @Expect(refEq(oldTree.childAt(0), newTree.childAt(0)), true)
            before.release()
            after.release()
            editing.close()
        }
    }
}

@Test
@Tag[Task07DividerEditing, StandardEditing]
class Task07DividerEditingTests {
    @TestCase
    func separatorMarkerEditKeepsUnchangedFollowingParagraph() {
        let app = fenceDividerApp(); let source = "before\n\n---\n\ntail"
        let editing = app.createEditingSession("divider", source, fenceDividerCodec())
        let before = editing.snapshot(); let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(2)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(8, 11), "* * * *")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let root = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(tail, root.childAt(2)), true)
        let divider = (after.tree.materializeLegacy().children[1] as DividerNode).getOrThrow()
        @Expect(divider.marker, b'*'); @Expect(divider.markerCount, 4)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse("before\n\n* * * *\n\ntail").html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(source).html())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func removedDividerGrammarJoinsActualPendingParagraphAndCanReturn() {
        let app = fenceDividerApp(); let source = "before\n---\ntail"
        let editing = app.createEditingSession("divider-join", source, fenceDividerCodec())
        editing.applyEdits(0, [EditingTextEdit(EditingRange(7, 10), "word")])
        let first = editing.flush(); @Expect(first.reason, ""); @Expect(first.committed, true)
        let joined = editing.snapshot()
        @Expect(joined.tree.materializeLegacy().toHtml(), app.parse("before\nword\ntail").html())
        editing.applyEdits(1, [EditingTextEdit(EditingRange(7, 11), "___")])
        let second = editing.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let restored = editing.snapshot()
        @Expect(restored.tree.materializeLegacy().toHtml(), app.parse("before\n___\ntail").html())
        joined.release(); restored.release(); editing.close()
    }
}
