package markit.plugins.standard.pilot

import std.unittest.*
import std.unittest.testmacro.*
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{RawSyntaxNode, NodeCodec}
import markit.Markit
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.inline.bold.BoldPlugin
import markit.plugins.standard.inline.italic.ItalicPlugin
import markit.plugins.standard.inline.inline_code.InlineCodePlugin
import markit.plugins.commonmark.inline.commonmark_autolink.CommonMarkAutolinkPlugin
import markit.plugins.gfm.inline.strikethrough.StrikethroughPlugin

@Test
@Tag[Task07PilotEditing, StandardEditing]
class StandardPilotEditingTests {
    @TestCase
    func templateProjectionUsesActualStandardCommonMarkAndGfmRenderers() {
        let app = Markit.empty().use(ParagraphPlugin()).use(BoldPlugin()).use(ItalicPlugin())
            .use(InlineCodePlugin()).use(CommonMarkAutolinkPlugin()).use(StrikethroughPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "**bold** *italic* `code` <https://example.com> ~~strike~~"
        let session = app.createEditingSession("actual-renderers", text, codec)
        let before = session.snapshot()
        @Expect(StandardEditingPilot.render(before), app.parse(text).html())
        let templates = StandardEditingPilot.renderChanges(before)
        @Expect(templates.contains("<strong"), true); @Expect(templates.contains("<em"), true)
        @Expect(templates.contains("<code"), true); @Expect(templates.contains("<a "), true)
        @Expect(templates.contains("<del"), true)
        before.release(); session.close()
    }

    @TestCase
    func completeStandardProfileRetainsListsAndAllInlineSyntax() {
        let text = "break x  \ny\n\n# title\n\n- **bold** and *italic* `code` [link](https://host) ![img](image)\n  next\n\n[r]: /target\n\n[r]"
        let session = StandardEditingPilot.createSession("standard13", text)
        let before = session.snapshot()
        let html = StandardEditingPilot.render(before)
        @Expect(html.contains("<ul"), true); @Expect(html.contains("<strong"), true)
        @Expect(html.contains("<em"), true); @Expect(html.contains("<code"), true)
        @Expect(html.contains("<img"), true); @Expect(html.contains("<br"), true)
        let at = text.indexOf("bold").getOrThrow()
        session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 4), "中文")])
        let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = session.snapshot()
        @Expect(StandardEditingPilot.render(after), StandardEditingPilot.fresh(text[..at] + "中文" + text[at + 4..]))
        @Expect(StandardEditingPilot.render(before), StandardEditingPilot.fresh(text))
        before.release(); after.release(); session.close()
    }
    @TestCase
    func structuralFirstRangeDoesNotApplyLaterTitleEditTwice() {
        let session = StandardEditingPilot.createSession("pilot-structural-batch", "title\n\nbody")
        let before = session.snapshot()
        session.applyEdits(0, [EditingTextEdit(EditingRange(0, 0), "# "),
            EditingTextEdit(EditingRange(4, 5), "X")])
        let result = session.flush()
        @Expect(result.committed, true); @Expect(result.reason, "")
        let after = session.snapshot()
        @Expect(StandardEditingPilot.render(after) == StandardEditingPilot.fresh("# titlX\n\nbody"), true)
        @Expect(StandardEditingPilot.render(before) == StandardEditingPilot.fresh("title\n\nbody"), true)
        @Expect(StandardEditingPilot.renderChanges(after, previous: Some(before)).size < 4096, true)
        before.release(); after.release(); session.close()
    }
    @TestCase
    func sameOwnerBatchKeepsBothDistantChangesAndOldSnapshot() {
        let gap = String.fromUtf8(Array<Byte>(65536, repeat: b'a'))
        let text = "head " + gap + " tail"
        let session = StandardEditingPilot.createSession("pilot-batch", text)
        let before = session.snapshot()
        let textId = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(0).identity.nodeId
        session.applyEdits(0, [EditingTextEdit(EditingRange(1, 2), "中文"),
            EditingTextEdit(EditingRange(text.size - 3, text.size - 2), "😀")])
        @Expect(session.versions.parseVersion, 0)
        let result = session.flush(); @Expect(result.committed, true)
        let after = session.snapshot()
        let fresh = "h中文ad " + gap + " t😀il"
        @Expect(StandardEditingPilot.render(after) == StandardEditingPilot.fresh(fresh), true)
        @Expect(StandardEditingPilot.render(before) == StandardEditingPilot.fresh(text), true)
        @Expect((after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(0).identity.nodeId, textId)
        var applied = text; var textChanges: Int64 = 0
        for (change in after.patches) {
            for (splice in change.textSplices) {
                if (splice.nodeId == textId) {
                    applied = applied[..splice.startByte] + splice.inserted + applied[splice.endByte..]
                    textChanges += 1
                }
            }
        }
        @Expect(textChanges, 2); @Expect(applied == fresh, true)
        let patch = StandardEditingPilot.renderChanges(after, previous: Some(before))
        @Expect(patch.size < 4096, true)
        @Expect(patch.contains("logical-text-utf8"), true)
        @Expect(patch.contains("中文"), true); @Expect(patch.contains("😀"), true)
        before.release(); after.release(); session.close()
    }

    @TestCase
    func successiveAcknowledgementsPublishOneCombinedResult() {
        let session = StandardEditingPilot.createSession("pilot-staged", "abcdef 中文 xyz")
        let before = session.snapshot()
        session.applyEdits(0, [EditingTextEdit(EditingRange(1, 2), "LONG")])
        session.applyEdits(1, [EditingTextEdit(EditingRange(10, 13), "😀")])
        @Expect(session.versions.sourceVersion, 2); @Expect(session.versions.parseVersion, 0)
        let pending = session.snapshot()
        @Expect(StandardEditingPilot.render(pending) == StandardEditingPilot.fresh("abcdef 中文 xyz"), true)
        pending.release()
        @Expect(session.flush().committed, true)
        let after = session.snapshot()
        @Expect(StandardEditingPilot.render(after) == StandardEditingPilot.fresh("aLONGcdef 😀文 xyz"), true)
        @Expect(StandardEditingPilot.render(before) == StandardEditingPilot.fresh("abcdef 中文 xyz"), true)
        @Expect(StandardEditingPilot.renderChanges(after, previous: Some(before)).size < 4096, true)
        before.release(); after.release(); session.close()
    }

    @TestCase
    func quoteAncestorTemplateDoesNotEnumerateUnchangedSiblings() {
        let body = StringBuilder()
        for (_ in 0..512) { body.append("> stable paragraph\n>\n") }
        let text = body.toString() + "> target word"
        let session = StandardEditingPilot.createSession("pilot-quote-render", text)
        let before = session.snapshot()
        let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let sibling = root.childAt(0).childAt(0)
        session.applyEdits(0, [EditingTextEdit(EditingRange(text.size - 1, text.size), "X")])
        @Expect(session.flush().committed, true)
        let after = session.snapshot()
        @Expect(refEq(sibling, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(0)), true)
        @Expect(StandardEditingPilot.render(after) == StandardEditingPilot.fresh(text[..text.size - 1] + "X"), true)
        let patch = StandardEditingPilot.renderChanges(after, previous: Some(before))
        @Expect(patch.size < 4096, true)
        @Expect(patch.contains("preserveChildren"), true)
        before.release(); after.release(); session.close()
    }
}
