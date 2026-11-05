package markit_kit.workspace

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingTextEdit, EditingRange}
import markit.core.nodes.RawSyntaxNode
import markit.plugins.standard.block.paragraph.ParagraphPlugin
import markit.plugins.standard.block.list.ListPlugin
import markit.plugins.standard.inline.reference_link.ReferenceLinkPlugin
import markit.plugins.standard.block.heading.{HeadingPlugin, HeadingNumberingConfig}
import markit.plugins.standard.inline.link.{LinkPlugin, LinkConfig, HeadingInfo}
import markit.plugins.i18n.I18nPlugin
import markit.plugins.i18n.config.I18nConfig

private func documentApp(index: WorkspaceProjectIndex, path: String, target!: String = "", initial!: ?Array<Int64> = None): Markit {
    let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin(numberingConfig:
        HeadingNumberingConfig(enabled: true, initialCounters: initial)))
        .use(LinkPlugin(config: LinkConfig(fileTree: Some(WorkspaceFileTree(index)), currentFilePath: path)))
    if (!target.isEmpty()) { app.use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: target))) }
    return app
}
private func selectedDocumentApp(index: WorkspaceProjectIndex, language: String): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(ListPlugin())
        .use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: language)))
        .use(LinkPlugin(config: LinkConfig(fileTree: Some(WorkspaceFileTree(index)), currentFilePath: "page.html")))
        .use(ReferenceLinkPlugin())
}
private func refreshDocumentReaders(document: WorkspaceDocument, index: WorkspaceProjectIndex): Unit {
    for (dirty in index.takeInvalidatedReaders()) {
        if (dirty.documentId == document.documentId) { document.refreshLinks(dirty.nodeIds) }
    }
}

@Test
@Tag[WorkspaceEditing]
class WorkspaceDocumentTests {
    @TestCase
    func persistentBodyEditingKeepsOldSnapshotsAndAcceptedSourceAcrossCancelledRender() {
        let index = WorkspaceProjectIndex(["page.html"]); let text = "# Title\n\nbody"
        let document = WorkspaceDocument("body", "page.html", text, documentApp(index, "page.html"), index)
        let old = document.snapshot(); let original = old.tree.materializeLegacy().toHtml()
        @Expect(document.renderIfCurrent().isSome(), true)
        let at = text.indexOf("body").getOrThrow()
        @Expect(document.change(0, [EditingTextEdit(EditingRange(at, at + 1), "B")]), 1)
        @Expect(document.renderIfCurrent().isNone(), true)
        let update = document.flush(); @Expect(update.committed, true); @Expect(update.syntaxUnitsParsed, 1)
        @Expect(document.renderIfCurrent(isCurrent: { => false }).isNone(), true)
        @Expect(document.sourceVersion, 1); @Expect(document.parseVersion, 1)
        @Expect(document.renderIfCurrent().isSome(), true)
        let next = document.snapshot()
        @Expect(next.tree.materializeLegacy().toHtml(), documentApp(index, "page.html").parse("# Title\n\nBody").html())
        @Expect(old.tree.materializeLegacy().toHtml(), original)
        old.release(); next.release(); document.close()
        var closed = false
        try { document.snapshot() } catch (_: IllegalStateException) { closed = true }
        @Expect(closed, true)
    }
    @TestCase
    func nodeReadTransactionsKeepColdAndCancelledDependenciesAndRevokeReplacedReaders() {
        let index = WorkspaceProjectIndex(["a.html", "b.html"])
        index.beginRead("reader"); index.observeLink(101); index.headings("title")
        index.observeLink(202); index.headings("other"); index.endRead()
        index.beginRead("reader", replaceExisting: false); index.observeLink(101); index.headings("cancelled")
        let journal = index.pendingReadUpdates(); index.endRead(commit: false)
        @Expect(journal.size, 1)
        index.replaceHeadings("a.html", [HeadingInfo("Title", "title", "a.html", 1)])
        let first = index.takeInvalidatedReaders(); @Expect(first.size, 1); @Expect(first[0].nodeIds.contains(101), true)
        index.beginRead("reader", replaceExisting: false); index.observeLink(101); index.headings("new")
        index.endRead()
        index.replaceHeadings("a.html", []); @Expect(index.takeInvalidated().isEmpty(), true)
        index.replaceHeadings("b.html", [HeadingInfo("Other", "other", "b.html", 1)])
        let cold = index.takeInvalidatedReaders(); @Expect(cold.size, 1); @Expect(cold[0].nodeIds.contains(202), true)
        index.pruneReaders("reader", { id => id != 202 })
        index.replaceHeadings("b.html", []); @Expect(index.takeInvalidated().isEmpty(), true)
    }
    @TestCase
    func externalHeadingChangesPublishOnlyFrozenLinkPairsAndPreserveOldOutputAndWarnings() {
        let index = WorkspaceProjectIndex(["page.html", "target.html", "other.html"])
        let text = "[Title](~)\n\noutside"
        let document = WorkspaceDocument("links", "page.html", text, documentApp(index, "page.html"), index)
        let old = document.snapshot(); let original = old.tree.materializeLegacy().toHtml()
        @Expect(document.renderIfCurrent().isSome(), true)
        index.replaceHeadings("target.html", [HeadingInfo("Title", "title", "target.html", 1)])
        refreshDocumentReaders(document, index)
        let one = document.snapshot()
        @Expect(one.tree.materializeLegacy().toHtml(), documentApp(index, "page.html").parse(text).html())
        @Expect(document.renderIfCurrent().getOrThrow().contains("target.html#title"), true)
        @Expect(document.sourceVersion, 0)
        index.replaceHeadings("other.html", [HeadingInfo("Title", "title", "other.html", 1)])
        refreshDocumentReaders(document, index)
        let multiple = document.snapshot()
        @Expect(multiple.tree.materializeLegacy().toHtml(), documentApp(index, "page.html").parse(text).html())
        @Expect(multiple.tree.materializeLegacy().toHtml().contains("Multiple headings match"), true)
        index.removeFile("target.html"); refreshDocumentReaders(document, index)
        let surviving = document.snapshot()
        @Expect(surviving.tree.materializeLegacy().toHtml(), documentApp(index, "page.html").parse(text).html())
        @Expect(surviving.tree.materializeLegacy().toHtml().contains("link-error"), false)
        @Expect(old.tree.materializeLegacy().toHtml(), original)
        @Expect(one.tree.materializeLegacy().toHtml().contains("target.html#title"), true)
        old.release(); one.release(); multiple.release(); surviving.release(); document.close()
    }
    @TestCase
    func targetAndRealHeadingEntryViewsReuseSyntaxAndKeepTheNextSourceEditCorrect() {
        let index = WorkspaceProjectIndex(["page.html"]); let zh = WorkspaceProjectIndex(["page.html"])
        let text = "# :en{Title}: :zh{标题}:\n\n:{body}:"
        let document = WorkspaceDocument("views", "page.html", text, documentApp(index, "page.html", target: "en"), index)
        let old = document.snapshot(); let oldRoot = (old.tree.root as RawSyntaxNode).getOrThrow()
        document.setLanguage("zh", nextIndex: Some(zh))
        let translated = document.snapshot()
        @Expect(refEq((translated.tree.root as RawSyntaxNode).getOrThrow(), oldRoot), true)
        @Expect(translated.tree.materializeLegacy().toHtml(), documentApp(zh, "page.html", target: "zh").parse(text).html())
        document.setCounters([8, 0, 0, 0, 0, 0])
        @Expect(document.sourceVersion, 0); @Expect(document.headings.values[0].number, "9")
        let at = text.indexOf("body").getOrThrow()
        document.change(0, [EditingTextEdit(EditingRange(at, at + 1), "B")]); @Expect(document.flush().committed, true)
        @Expect(document.headings.values[0].number, "9")
        let current = document.snapshot()
        let changed = text[..at] + "Body" + text[at + 4..]
        @Expect(current.tree.materializeLegacy().toHtml(), documentApp(zh, "page.html", target: "zh", initial: Some([8, 0, 0, 0, 0, 0])).parse(changed).html())
        @Expect(old.tree.materializeLegacy().toHtml(), documentApp(index, "page.html", target: "en").parse(text).html())
        old.release(); translated.release(); current.release(); document.close()
    }
    @TestCase
    func aRejectedLanguagePublicationKeepsAcceptedSourceAndTheOldIndexReaders() {
        let en = WorkspaceProjectIndex(["page.html", "target.html"])
        let zh = WorkspaceProjectIndex(["page.html", "target.html"])
        let text = "[Missing](~)\n\n:{body}:"
        let document = WorkspaceDocument("rejected-language", "page.html", text, documentApp(en, "page.html", target: "en"), en)
        let at = text.indexOf("body").getOrThrow()
        document.change(0, [EditingTextEdit(EditingRange(at, at + 1), "B")])
        var rejected = false
        try { document.setLanguage("zh", nextIndex: Some(zh)) } catch (_: IllegalArgumentException) { rejected = true }
        @Expect(rejected, true); @Expect(document.sourceVersion, 1); @Expect(document.parseVersion, 0)
        @Expect(refEq(document.linkBinding.index, en), true)
        en.replaceHeadings("target.html", [HeadingInfo("Missing", "missing", "target.html", 1)])
        @Expect(zh.takeInvalidatedReaders().isEmpty(), true)
        @Expect(document.flush().committed, true)
        let dirty = en.takeInvalidatedReaders(); @Expect(dirty.size, 1)
        document.refreshLinks(dirty[0].nodeIds)
        let current = document.snapshot()
        let changed = text[..at] + "Body" + text[at + 4..]
        @Expect(current.tree.materializeLegacy().toHtml(), documentApp(en, "page.html", target: "en").parse(changed).html())
        current.release(); document.close()
    }

    @TestCase
    func skippedPublishedBasesExplicitlyResynchronizeWithoutLosingAcceptedSource() {
        let index = WorkspaceProjectIndex(["page.html"]); let text = "# Title\n\nbody"
        let document = WorkspaceDocument("resync", "page.html", text, documentApp(index, "page.html"), index)
        let old = document.snapshot(); let original = old.tree.materializeLegacy().toHtml()
        @Expect(document.renderIfCurrent().isSome(), true); @Expect(document.lastRenderWasResync, false)
        let at = text.indexOf("body").getOrThrow()
        document.change(0, [EditingTextEdit(EditingRange(at, at + 1), "B")]); @Expect(document.flush().committed, true)
        @Expect(document.renderIfCurrent(isCurrent: { => false }).isNone(), true)
        document.change(1, [EditingTextEdit(EditingRange(at + 3, at + 4), "Y")]); @Expect(document.flush().committed, true)
        document.setResourceRevisions("theme-current", "grammar-current")
        let resync = document.renderIfCurrent().getOrThrow()
        @Expect(resync.contains("\"op\":\"initialize\""), true)
        @Expect(document.lastRenderWasResync, true); @Expect(document.resynchronizations, 1)
        @Expect(document.sourceVersion, 2); @Expect(document.parseVersion, 2)
        let latest = document.snapshot()
        @Expect(latest.tree.materializeLegacy().toHtml(), documentApp(index, "page.html").parse("# Title\n\nBodY").html())
        @Expect(old.tree.materializeLegacy().toHtml(), original)
        document.change(2, [EditingTextEdit(EditingRange(at + 1, at + 2), "O")]); @Expect(document.flush().committed, true)
        @Expect(document.renderIfCurrent().isSome(), true)
        @Expect(document.lastRenderWasResync, false); @Expect(document.resynchronizations, 1)
        old.release(); latest.release(); document.close()
    }

    @TestCase
    func selectedPersistentTextReferencesFreezePairsAndRevokeKeysWhenTheyBecomeTextAgain() {
        let zh = WorkspaceProjectIndex(["page.html"])
        let en = WorkspaceProjectIndex(["page.html", "guide.html"])
        en.replaceHeadings("guide.html", [HeadingInfo("go", "go", "guide.html", 1)])
        let text = ":{[go][r]}:\n\n:::zh\n- 中文\n:::\n\n      :::zh\n      body\n[r]: ~"
        let document = WorkspaceDocument("selected-link", "page.html", text, selectedDocumentApp(zh, "zh"), zh)
        let original = document.snapshot(); let originalHtml = original.tree.materializeLegacy().toHtml()
        document.setLanguage("en", nextIndex: Some(en))
        let linked = document.snapshot()
        @Expect(linked.tree.materializeLegacy().toHtml(), selectedDocumentApp(en, "en").parse(text).html())
        @Expect(linked.tree.materializeLegacy().toHtml().contains("guide.html#go"), true)
        document.setLanguage("zh")
        let literal = document.snapshot()
        @Expect(literal.tree.materializeLegacy().toHtml(), selectedDocumentApp(en, "zh").parse(text).html())
        en.replaceHeadings("guide.html", [])
        @Expect(en.takeInvalidatedReaders().isEmpty(), true)
        document.setLanguage("en")
        let missing = document.snapshot()
        @Expect(missing.tree.materializeLegacy().toHtml(), selectedDocumentApp(en, "en").parse(text).html())
        en.replaceHeadings("guide.html", [HeadingInfo("go", "go", "guide.html", 1)])
        let dirty = en.takeInvalidatedReaders(); @Expect(dirty.size, 1)
        document.refreshLinks(dirty[0].nodeIds)
        let restored = document.snapshot()
        @Expect(restored.tree.materializeLegacy().toHtml(), selectedDocumentApp(en, "en").parse(text).html())
        @Expect(original.tree.materializeLegacy().toHtml(), originalHtml)
        @Expect(linked.tree.materializeLegacy().toHtml().contains("guide.html#go"), true)
        original.release(); linked.release(); literal.release(); missing.release(); restored.release(); document.close()
    }

}
