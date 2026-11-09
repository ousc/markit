package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.core.session.ParseOptions
import markit.core.source.SourceRetentionMode
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.heading.{HeadingPlugin, registerHeadingEditingCodecs}

private func paragraphEditingCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); return codec
}

@Test
@Tag[StandardParagraphEditing, StandardEditing]
class Task07ParagraphEditingTests {
    @TestCase
    func giantSingleLogicalTextEditsTwiceWithBoundedSplicesAndStableSibling() {
        let text = String.fromUtf8(Array<Byte>(262144, repeat: b'a'))
        let app = Markit(ParagraphPlugin())
        let editing = app.createEditingSession("real-paragraph", text + "\n\ntail", paragraphEditingCodec())
        let before = editing.snapshot()
        let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let paragraph = root.childAt(0); let literal = paragraph.childAt(0); let tail = root.childAt(1)
        @Expect(paragraph.childCount, 2) // literal plus the legacy terminal SoftBreak
        editing.applyEdits(0, [EditingTextEdit(EditingRange(131072, 131073), "Z")])
        let first = editing.flush(); @Expect(first.committed, true); @Expect(first.syntaxUnitsParsed, 1)
        let middle = editing.snapshot()
        @Expect(middle.patches[0].textSplices.size, 1)
        @Expect(middle.patches[0].textSplices[0].inserted.size <= 4, true)
        let middleRoot = (middle.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(middleRoot.childAt(0).identity.nodeId, paragraph.identity.nodeId)
        @Expect(refEq(tail, middleRoot.childAt(1)), true)
        let firstHtmlMatches = middle.tree.materializeLegacy().toHtml() == app.parse(text[..131072] + "Z" + text[131073..] + "\n\ntail").html()
        @Expect(firstHtmlMatches, true)
        editing.applyEdits(1, [EditingTextEdit(EditingRange(131073, 131074), "Y")])
        let second = editing.flush(); @Expect(second.committed, true)
        let after = editing.snapshot()
        let current = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        let payload = (current.payload as ParagraphPayload).getOrThrow()
        @Expect(payload.materializeRenderShallow().literal.size, 0)
        @Expect((payload.materializeRenderShallow() as ParagraphNode).getOrThrow().content.size, 0)
        @Expect(payload.view.readByte(131072), b'Z'); @Expect(payload.view.readByte(131073), b'Y')
        @Expect((literal.payload as PersistentTextPayload).getOrThrow().segments(131072, 131074)[0].text, "aa")
        @Expect(refEq(tail, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
        let oldTextMatches = before.tree.materializeLegacy().children[0].literal == text
        @Expect(oldTextMatches, true)
        let finalHtmlMatches = after.tree.materializeLegacy().toHtml() == app.parse(text[..131072] + "ZY" + text[131074..] + "\n\ntail").html()
        @Expect(finalHtmlMatches, true)
        before.release(); middle.release(); after.release(); editing.close()
    }

    @TestCase
    func leadingUnicodeCrLfEditKeepsAcknowledgedSourceAndOldSnapshot() {
        let app = Markit(ParagraphPlugin())
        let original = "甲😀\r\n乙"
        let editing = app.createEditingSession("paragraph-unicode-leading", original, paragraphEditingCodec())
        let before = editing.snapshot()
        let accepted = editing.applyEdits(0, [EditingTextEdit(EditingRange("甲".size, "甲😀".size), "中🦀")])
        @Expect(accepted.identity.version, 1); @Expect(editing.versions.sourceVersion, 1)
        @Expect(editing.source.current.sliceBytes(0, editing.source.current.byteLength), "甲中🦀\r\n乙")
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        @Expect(result.sourceVersion, 1); @Expect(result.parseVersion, 1)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        @Expect(legacy.toHtml(), app.parse("甲中🦀\r\n乙").html())
        @Expect(legacy.children[0].rawContent(), "甲中🦀\r\n乙")
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(original).html())
        @Expect(before.tree.materializeLegacy().children[0].rawContent(), original)
        @Expect(after.tree.version, 1); @Expect(before.tree.version, 0)
        before.release(); after.release(); editing.close()
    }

    @TestCase
    func plainSingleLineKeepsOneTextAndEmitsSmallLogicalPatch() {
        let text = String.fromUtf8(Array<Byte>(131072, repeat: b'b'))
        let app = Markit(ParagraphPlugin())
        let editing = app.createEditingSession("plain-paragraph", text, paragraphEditingCodec())
        let before = editing.snapshot(); let old = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(65536, 65537), "C")])
        @Expect(editing.flush().committed, true)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0)
        @Expect(current.childCount, 1); @Expect(current.childAt(0).identity.nodeId, old.childAt(0).identity.nodeId)
        @Expect(after.patches.size, 2) // child text delta plus its immutable parent payload update
        @Expect(after.patches[0].textSplices.size, 1)
        @Expect(after.patches[0].textSplices[0].inserted, "C")
        let oldTextMatches = before.tree.materializeLegacy().children[0].literal == text
        @Expect(oldTextMatches, true)
        let finalHtmlMatches = after.tree.materializeLegacy().toHtml() == app.parse(text[..65536] + "C" + text[65537..]).html()
        @Expect(finalHtmlMatches, true)
        before.release(); after.release(); editing.close()
    }

    @TestCase
    func escapedCrLfRetainsPhysicalRawAndCancelKeepsPublishedView() {
        let app = Markit(ParagraphPlugin())
        let editing = app.createEditingSession("escaped-paragraph", "a\\\r\nb", paragraphEditingCodec())
        let before = editing.snapshot(); let original = before.tree.materializeLegacy()
        @Expect(original.toHtml(), app.parse("a\\\r\nb").html())
        @Expect(original.children[0].rawContent(), "a\\\r\nb")
        editing.applyEdits(0, [EditingTextEdit(EditingRange(0, 1), "z")])
        editing.cancelComputation()
        @Expect(before.tree.materializeLegacy().children[0].rawContent(), "a\\\r\nb")
        @Expect(editing.flush().committed, true)
        let after = editing.snapshot(); let current = after.tree.materializeLegacy()
        @Expect(current.children[0].rawContent(), "z\\\r\nb")
        @Expect(current.toHtml(), app.parse("z\\\r\nb").html())
        @Expect(current.children[0].sourceSpan.startByte, 0); @Expect(current.children[0].sourceSpan.endByte, 5)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func disjointBatchAndPendingBatchKeepCrLfCoordinatesAndOldSnapshot() {
        let raw = "a\\*bc\r\nlong second\r\nthird\n\ntail"
        let app = Markit(ParagraphPlugin())
        let editing = app.createEditingSession("paragraph-batches", raw, paragraphEditingCodec())
        let before = editing.snapshot()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(3, 4), "ZZ"), EditingTextEdit(EditingRange(14, 15), "Q")])
        editing.applyEdits(1, [EditingTextEdit(EditingRange(22, 23), "H")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot()
        let expected = "a\\*ZZc\r\nlong seQond\r\ntHird\n\ntail"
        let legacy = after.tree.materializeLegacy()
        @Expect(legacy.toHtml(), app.parse(expected).html())
        @Expect(legacy.children[0].rawContent(), "a\\*ZZc\r\nlong seQond\r\ntHird")
        @Expect(before.tree.materializeLegacy().children[0].rawContent(), "a\\*bc\r\nlong second\r\nthird")
        @Expect(refEq(tail, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
        let view = ((after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).payload as ParagraphPayload).getOrThrow().view
        @Expect(view.readByte(14), b'Q')
        before.release(); after.release(); editing.close()
    }

    @TestCase
    func insertedNewlineAndRemovedEscapeUseRealSoftBreakGrammar() {
        let app = Markit(ParagraphPlugin())
        let editing = app.createEditingSession("paragraph-boundaries", "ab\\\r\ncd\n\ntail", paragraphEditingCodec())
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(2, 3), "")])
        let firstResult = editing.flush(); @Expect(firstResult.reason, ""); @Expect(firstResult.committed, true)
        let middle = editing.snapshot()
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse("ab\r\ncd\n\ntail").html())
        editing.applyEdits(1, [EditingTextEdit(EditingRange(1, 1), "\n")])
        let secondResult = editing.flush(); @Expect(secondResult.reason, ""); @Expect(secondResult.committed, true)
        let after = editing.snapshot()
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse("a\nb\r\ncd\n\ntail").html())
        @Expect(before.tree.materializeLegacy().children[0].rawContent(), "ab\\\r\ncd")
        before.release(); middle.release(); after.release(); editing.close()
    }

    @TestCase
    func actualRuntimeBlockInventoryRejectsParagraphShortcutWhenHeadingBecomesValid() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin())
        let codec = paragraphEditingCodec(); registerHeadingEditingCodecs(codec)
        let editing = app.createEditingSession("paragraph-real-inventory", "#no\n\ntail", codec)
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(1, 1), " ")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot()
        let legacy = after.tree.materializeLegacy()
        @Expect(legacy.children[0].kind, "Heading")
        @Expect(legacy.toHtml(), app.parse("# no\n\ntail").html())
        @Expect(before.tree.materializeLegacy().children[0].kind, "Paragraph")
        before.release(); after.release(); editing.close()
    }

    @TestCase
    func fullInlineChildrenRetainTrimmedLineOriginsAndActualCrLfSpelling() {
        let app = Markit(ParagraphPlugin())
        let paragraph = app.parse("before\n alpha\n\ntail").snapshot.root.children[0]
        @Expect(paragraph.children[0].rawContent(), "before")
        @Expect(paragraph.children[1].rawContent(), "\n")
        @Expect(paragraph.children[2].rawContent(), "alpha")
        @Expect(paragraph.children[2].sourceSpan.startByte, 8)
        @Expect(paragraph.children[2].sourceSpan.endByte, 13)
        @Expect(paragraph.children[3].rawContent(), "\n")
        @Expect(paragraph.children[3].sourceSpan.startByte, 13)
        // Original raw spelling is guaranteed by the existing Full retention
        // option; Essential intentionally falls back to each plugin's literal.
        let retained = app.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full))
        retained.feed("中\r\n 文\r\n\ntail"); retained.finalize()
        let crlf = retained.snapshot().root.children[0]
        @Expect(crlf.children[1].rawContent(), "\r\n")
        @Expect(crlf.children[1].sourceSpan.startByte, 3)
        @Expect(crlf.children[1].sourceSpan.endByte, 5)
        @Expect(crlf.children[2].rawContent(), "文")
        @Expect(crlf.children[2].sourceSpan.startByte, 6)
        @Expect(crlf.children[3].rawContent(), "\r\n")
    }

}
