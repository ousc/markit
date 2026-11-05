package markit_kit.workspace

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingTextEdit, EditingRange}
import markit.core.nodes.NodeCodec
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.heading.{HeadingPlugin, registerHeadingEditingCodecs}
import markit.plugins.standard.inline.link.{HeadingInfo, LinkConfig, SmartHeadingLinkResolver, RenderMode}
import markit.plugins.toc.HeadingQuerySnapshot

private func indexedHeading(text: String, path: String): Array<HeadingInfo> {
    return [HeadingInfo(text, "title", path, 1)]
}
private func hasReader(ids: Array<String>, value: String): Bool {
    for (id in ids) { if (id == value) { return true } }; return false
}

@Test
@Tag[WorkspaceEditing]
class WorkspaceProjectIndexTests {
    @TestCase
    func originalResolverKeepsPositiveNegativeWinnerAndFuzzyWarnings() {
        let index = WorkspaceProjectIndex(["guide.html", "other.html"])
        let view = WorkspaceFileTree(index)
        let resolver = SmartHeadingLinkResolver(LinkConfig(fileTree: Some(view), currentFilePath: "readme.html"))
        index.beginRead("reader")
        let missing = resolver.resolve("~", "Title")
        @Expect(missing[0], "#title"); @Expect(missing[1].isNone(), true)
        index.endRead()
        index.replaceHeadings("guide.html", indexedHeading("Title", "guide.html"))
        @Expect(hasReader(index.takeInvalidated(), "reader"), true)
        index.beginRead("reader")
        let one = resolver.resolve("~", "Title"); @Expect(one[0], "guide.html#title"); @Expect(one[1].isNone(), true)
        let local = resolver.resolve("#~", "Title"); @Expect(local[0], "#title")
        let fuzzy = resolver.resolve("guide*.md#~", "Title"); @Expect(fuzzy[0], "guide.html#title")
        index.endRead()
        index.replaceHeadings("other.html", indexedHeading("Title", "other.html"))
        let multiple = resolver.resolve("~", "Title")
        @Expect(multiple[0], "guide.html#title")
        @Expect(multiple[1], Some("Multiple headings match 'Title': guide.html, other.html"))
        index.removeFile("guide.html")
        let next = resolver.resolve("~", "Title"); @Expect(next[0], "other.html#title"); @Expect(next[1].isNone(), true)
        let absentFile = resolver.resolve("guide*.md#~", "Title")
        @Expect(absentFile[0], "guide*.md#~")
        @Expect(absentFile[1], Some("No files match pattern 'guide*.md'"))
    }
    @TestCase
    func scopedReadsDoNotInvalidateOtherProjectsOrUnrelatedHeadingReaders() {
        let a = WorkspaceProjectIndex(["same.html"]); let b = WorkspaceProjectIndex(["same.html"])
        let av = WorkspaceFileTree(a); let bv = WorkspaceFileTree(b)
        a.beginRead("a-title"); av.findHeadingsBySlug("title"); a.endRead()
        a.beginRead("a-other"); av.findHeadingsBySlug("other"); a.endRead()
        b.beginRead("b-title"); bv.findHeadingsBySlug("title"); b.endRead()
        a.replaceHeadings("same.html", indexedHeading("Title", "same.html"))
        let dirty = a.takeInvalidated()
        @Expect(hasReader(dirty, "a-title"), true); @Expect(hasReader(dirty, "a-other"), false)
        @Expect(b.takeInvalidated().isEmpty(), true)
        a.closeReader("a-title"); a.replaceHeadings("same.html", [])
        @Expect(a.takeInvalidated().isEmpty(), true)
    }
    @TestCase
    func documentQueriesFeedTheIndexWithoutASecondMarkdownParse() {
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
        let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin())
        let editing = app.createEditingSession("workspace-query", "# Title\n\nbody", codec)
        let before = editing.snapshot(); let query = HeadingQuerySnapshot(before.tree)
        let index = WorkspaceProjectIndex(["page.html"])
        index.replace("page.html", query)
        let view = WorkspaceFileTree(index); index.beginRead("reader"); view.findHeadingsBySlug("title"); index.endRead()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(9, 10), "B")]); @Expect(editing.flush().committed, true)
        let after = editing.snapshot(); let next = query.advance(after.tree)
        @Expect(index.replace("page.html", next).isEmpty(), true)
        @Expect(index.takeInvalidated().isEmpty(), true)
        @Expect(view.findHeadingsBySlug("title")[0].text, "Title")
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func flatAndRelativeLinksReuseTheOriginalResolverRules() {
        let index = WorkspaceProjectIndex(["docs/guide.html"])
        index.replaceHeadings("docs/guide.html", indexedHeading("Title", "docs/guide.html"))
        let view = WorkspaceFileTree(index)
        let relative = SmartHeadingLinkResolver(LinkConfig(fileTree: Some(view), currentFilePath: "docs/readme.html"))
        @Expect(relative.resolve("~", "Title")[0], "guide.html#title")
        let flat = SmartHeadingLinkResolver(LinkConfig(fileTree: Some(view), renderMode: RenderMode.Flat))
        @Expect(flat.resolve("~", "Title")[0], "#title")
        @Expect(relative.resolve("other.md#title", "Direct")[0], "other.html#title")
        @Expect(relative.resolve("https://example.com", "External")[0], "https://example.com")
    }
}
