package markit.tests.unit.plugins.i18n

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingTextEdit, EditingRange}
import markit.core.nodes.{Node, NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.core.session.ParseOptions
import markit.core.source.SourceRetentionMode
import markit.plugins.i18n.{I18nPlugin, setI18nTargetLanguage}
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.block.registerI18nEditingCodecs
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, ParagraphPayload, registerParagraphEditingCodecs}
import markit.plugins.standard.block.heading.{HeadingPlugin, registerHeadingEditingCodecs}
import markit.plugins.standard.block.list.{ListPlugin, registerListEditingCodecs}
import markit.plugins.standard.inline.italic.ItalicPlugin
import markit.plugins.standard.inline.reference_link.{ReferenceLinkPlugin, registerReferenceEditingCodecs}
import markit.plugins.standard.inline.link.LinkPlugin
import markit.plugins.standard.inline.image.ImagePlugin
import markit.plugins.standard.block.fenced_code_block.{FencedCodeBlockPlugin, registerFencedCodeBlockEditingCodecs}

private func i18nEditingApp(target!: String = "zh"): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(ListPlugin()).use(ItalicPlugin())
        .use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: target)))
}
private func i18nEditingCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    registerListEditingCodecs(codec); registerI18nEditingCodecs(codec); return codec
}
private func i18nEditingFresh(text: String, target!: String = "zh"): Node {
    let full = i18nEditingApp(target: target).createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
        emitHtmlFragments: false, emitPreview: false))
    full.feed(text); full.finalize(); return full.snapshot().root
}
private func i18nEditingEqual(actual: String, expected: String): Bool {
    if (actual == expected) { return true }
    var at: Int64 = 0; let limit = if (actual.size < expected.size) { actual.size } else { expected.size }
    while (at < limit && actual[at] == expected[at]) { at += 1 }
    println("I18n full output differs at UTF-8 byte ${at}; actual=${actual.size}, expected=${expected.size}")
    return false
}

private func i18nBoundaryText(node: RawSyntaxNode): ?RawSyntaxNode {
    if (node.payload is PersistentTextPayload) { return Some(node) }
    for (at in 0..node.childCount) {
        if (let Some(text) <- i18nBoundaryText(node.childAt(at))) { return Some(text) }
    }
    return None
}

private func i18nReferenceView(root: Node): ?Node {
    if (root.string("refLabel") == Some("r") && !(root.bool("refImage") ?? false)) { return Some(root) }
    for (child in root.children) {
        if (let Some(found) <- i18nReferenceView(child)) { return Some(found) }
    }
    return None
}

@Test
@Tag[I18nEditing]
class I18nEditingTests {
    @TestCase
    func recognizedShortcutBecomesLiteralWhenItsSelectedDefinitionGrammarDisappears() {
        let text = ":::zh\n- 中文\n:::\n\n      :::zh\n      [r]: /conditional\n      :::\n\n:{[r]}:"
        let app = i18nEditingApp().use(LinkPlugin()).use(ReferenceLinkPlugin())
        let codec = i18nEditingCodec(); registerReferenceEditingCodecs(codec)
        let editing = app.createEditingSession("i18n-selected-shortcut", text, codec)
        let original = editing.snapshot()
        for (language in ["en", "zh", "en", "zh"]) {
            let current = setI18nTargetLanguage(editing, language)
            let oracle = i18nEditingApp(target: language).use(LinkPlugin()).use(ReferenceLinkPlugin())
            let fresh = oracle.parse(text); let actual = current.tree.materializeLegacy()
            @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
            @Expect(fresh.html().contains("href=\"/conditional\""), language == "zh")
            let full = oracle.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
                emitHtmlFragments: false, emitPreview: false))
            full.feed(text); full.finalize()
            @Expect(i18nEditingEqual(actual.toString(), full.snapshot().root.toString()), true)
            @Expect(refEq((current.tree.root as RawSyntaxNode).getOrThrow(), (original.tree.root as RawSyntaxNode).getOrThrow()), true)
            current.release()
        }
        @Expect(original.tree.materializeLegacy().toHtml(), app.parse(text).html())
        original.release(); editing.close()
    }
    @TestCase
    func definitionFilteringKeepsTheConfiguredEmissionOrderBeforeDeepSelection() {
        let text = ":{[go][r]}:\n\n:::en\n- English\n:::\n\n[r]: /root\n      :::zh\n      [r]: /nested\n      :::\n\n:{outside}:"
        let makeApp = { language: String =>
            Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(ListPlugin()).use(ItalicPlugin())
                .use(LinkPlugin()).use(ReferenceLinkPlugin())
                .use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: language)))
        }
        let codec = i18nEditingCodec(); registerReferenceEditingCodecs(codec)
        let editing = makeApp("en").createEditingSession("i18n-filter-order", text, codec)
        let original = editing.snapshot()
        for (language in ["en", "zh", "en"]) {
            let current = setI18nTargetLanguage(editing, language); let oracle = makeApp(language)
            let fresh = oracle.parse(text); let actual = current.tree.materializeLegacy()
            @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
            let expectedUrl = if (language == "en") { "/nested" } else { "/root" }
            @Expect(fresh.html().contains("href=\"" + expectedUrl + "\""), true)
            let full = oracle.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
                emitHtmlFragments: false, emitPreview: false))
            full.feed(text); full.finalize()
            @Expect(i18nEditingEqual(actual.toString(), full.snapshot().root.toString()), true)
            @Expect(refEq((current.tree.root as RawSyntaxNode).getOrThrow(), (original.tree.root as RawSyntaxNode).getOrThrow()), true)
            current.release()
        }
        @Expect(original.tree.materializeLegacy().toHtml(), makeApp("en").parse(text).html())
        original.release(); editing.close()
    }
    @TestCase
    func targetDependentFallbackDefinitionsKeepTheirOriginalReferenceVisibility() {
        let text = ":{[*go*][r] ![r] ![photo][r]}:\n\n:::zh\n- 中文\n:::\n\n      :::zh\n      body\n[r]: /conditional"
        let app = i18nEditingApp().use(LinkPlugin()).use(ImagePlugin()).use(ReferenceLinkPlugin())
        let codec = i18nEditingCodec(); registerReferenceEditingCodecs(codec)
        let editing = app.createEditingSession("i18n-conditional-definition", text, codec)
        let original = editing.snapshot()
        for (language in ["en", "zh", "en"]) {
            let current = setI18nTargetLanguage(editing, language)
            let oracle = i18nEditingApp(target: language).use(LinkPlugin()).use(ImagePlugin()).use(ReferenceLinkPlugin())
            let fresh = oracle.parse(text); let actual = current.tree.materializeLegacy()
            @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
            @Expect(fresh.html().contains("href=\"/conditional\""), language == "en")
            @Expect(fresh.html().contains("src=\"/conditional\""), language == "en")
            let reference = i18nReferenceView(actual).getOrThrow()
            let partial = current.tree.materializeLegacy(nodeId: Some(reference.id))
            @Expect(partial.kind, reference.kind); @Expect(partial.name, reference.name)
            @Expect(partial.toHtml(), reference.toHtml())
            var paragraph = reference.parent
            while (paragraph.isSome() && paragraph.getOrThrow().kind != "Paragraph") { paragraph = paragraph.getOrThrow().parent }
            let parent = paragraph.getOrThrow()
            let partialParagraph = current.tree.materializeLegacy(nodeId: Some(parent.id))
            @Expect(partialParagraph.toHtml(), parent.toHtml())
            let full = oracle.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
                emitHtmlFragments: false, emitPreview: false))
            full.feed(text); full.finalize()
            @Expect(i18nEditingEqual(actual.toString(), full.snapshot().root.toString()), true)
            @Expect(refEq((current.tree.root as RawSyntaxNode).getOrThrow(), (original.tree.root as RawSyntaxNode).getOrThrow()), true)
            current.release()
        }
        let oldEnglish = setI18nTargetLanguage(editing, "en")
        let at = text.indexOf("/conditional").getOrThrow()
        let changed = text[..at] + "/changed"
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, text.size), "/changed")])
        let result = editing.flush(); if (!result.committed) { println(result.reason) }; @Expect(result.committed, true)
        for (language in ["zh", "en"]) {
            let current = setI18nTargetLanguage(editing, language)
            let oracle = i18nEditingApp(target: language).use(LinkPlugin()).use(ImagePlugin()).use(ReferenceLinkPlugin())
            let fresh = oracle.parse(changed); let actual = current.tree.materializeLegacy()
            @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
            @Expect(fresh.html().contains("href=\"/changed\""), language == "en")
            @Expect(fresh.html().contains("src=\"/changed\""), language == "en")
            let full = oracle.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
                emitHtmlFragments: false, emitPreview: false))
            full.feed(changed); full.finalize()
            @Expect(i18nEditingEqual(actual.toString(), full.snapshot().root.toString()), true)
            current.release()
        }
        @Expect(oldEnglish.tree.materializeLegacy().toHtml(),
            i18nEditingApp(target: "en").use(LinkPlugin()).use(ImagePlugin()).use(ReferenceLinkPlugin()).parse(text).html())
        oldEnglish.release()
        @Expect(original.tree.materializeLegacy().toHtml(), app.parse(text).html())
        original.release(); editing.close()
    }
    @TestCase
    func deepStartUsesTheOriginalPendingParagraphFlushOrder() {
        let inputs = [
            "hello\n      :::zh\n      body\n      :::",
            "hello\n      :::zh\n      body",
            ":::zh\n- 中文\n:::\n\n:{barrier}:\n      :::zh\n      body\n      :::"
        ]
        for (text in inputs) {
            let editing = i18nEditingApp().createEditingSession("i18n-deep-pending", text, i18nEditingCodec())
            let original = editing.snapshot()
            for (language in ["en", "zh", "en", "zh"]) {
                let current = setI18nTargetLanguage(editing, language); let fresh = i18nEditingApp(target: language).parse(text)
                let actual = current.tree.materializeLegacy()
                @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
                @Expect(i18nEditingEqual(actual.toString(), i18nEditingFresh(text, target: language).toString()), true)
                @Expect(refEq((current.tree.root as RawSyntaxNode).getOrThrow(), (original.tree.root as RawSyntaxNode).getOrThrow()), true)
                current.release()
            }
            let prefixAt = if (text.startsWith("hello")) { 0 } else { text.indexOf("barrier").getOrThrow() }
            let replacement = if (prefixAt == 0) { "H" } else { "B" }
            let next = text[..prefixAt] + replacement + text[prefixAt + 1..]
            editing.applyEdits(0, [EditingTextEdit(EditingRange(prefixAt, prefixAt + 1), replacement)])
            let result = editing.flush(); if (!result.committed) { println(result.reason) }; @Expect(result.committed, true)
            for (language in ["en", "zh"]) {
                let current = setI18nTargetLanguage(editing, language); let fresh = i18nEditingApp(target: language).parse(next)
                let actual = current.tree.materializeLegacy()
                @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
                @Expect(i18nEditingEqual(actual.toString(), i18nEditingFresh(next, target: language).toString()), true)
                current.release()
            }
            @Expect(original.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
            original.release(); editing.close()
        }
    }
    @TestCase
    func deepClosingRemovalRetainsBothOriginalFallbackGrammarsUntilRestore() {
        let closing = "      :::\n\n"
        let text = ":::zh\n- 中文\n:::\n\n      :::zh\n      深正文\n" + closing + "# :{outside}:"
        let app = i18nEditingApp(); let editing = app.createEditingSession("i18n-deep-unclosed", text, i18nEditingCodec())
        let original = editing.snapshot(); let at = text.indexOf(closing).getOrThrow()
        let unclosedText = text[..at] + text[at + closing.size..]
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + closing.size), "")])
        let removal = editing.flush(); if (!removal.committed) { println(removal.reason) }; @Expect(removal.committed, true)
        let deleted = editing.snapshot()
        for (language in ["en", "zh", "en", "zh"]) {
            let current = setI18nTargetLanguage(editing, language)
            let fresh = i18nEditingApp(target: language).parse(unclosedText)
            let actual = current.tree.materializeLegacy()
            @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
            @Expect(i18nEditingEqual(actual.toString(), i18nEditingFresh(unclosedText, target: language).toString()), true)
            current.release()
        }
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at), closing)])
        let insertion = editing.flush(); if (!insertion.committed) { println(insertion.reason) }; @Expect(insertion.committed, true)
        let restored = editing.snapshot()
        for (language in ["en", "zh"]) {
            let current = setI18nTargetLanguage(editing, language); let fresh = i18nEditingApp(target: language).parse(text)
            let actual = current.tree.materializeLegacy()
            @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
            @Expect(i18nEditingEqual(actual.toString(), i18nEditingFresh(text, target: language).toString()), true)
            current.release()
        }
        @Expect(original.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(deleted.tree.materializeLegacy().toHtml(), app.parse(unclosedText).html())
        original.release(); deleted.release(); restored.release(); editing.close()
    }
    @TestCase
    func cachedDeepFallbackReplaysItsRealReferenceReadsAfterDefinitionChanges() {
        let text = "[r]: /one\r\n\r\n:::zh\r\n- 中文\r\n:::\r\n\r\n      :::zh\r\n      *[go][r]*\r\n      :::"
        let app = i18nEditingApp().use(LinkPlugin()).use(ReferenceLinkPlugin())
        let codec = i18nEditingCodec(); registerReferenceEditingCodecs(codec)
        let editing = app.createEditingSession("i18n-deep-read", text, codec)
        let original = editing.snapshot(); let english = setI18nTargetLanguage(editing, "en")
        let oldEnglish = i18nEditingApp(target: "en").use(LinkPlugin()).use(ReferenceLinkPlugin()).parse(text)
        @Expect(english.tree.materializeLegacy().toHtml(), oldEnglish.html())
        let at = text.indexOf("/one").getOrThrow(); let next = text[..at] + "/two" + text[at + 4..]
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 4), "/two")])
        let result = editing.flush(); if (!result.committed) { println(result.reason) }; @Expect(result.committed, true)
        let after = editing.snapshot()
        let enFresh = i18nEditingApp(target: "en").use(LinkPlugin()).use(ReferenceLinkPlugin()).parse(next)
        @Expect(after.tree.materializeLegacy().toHtml(), enFresh.html())
        @Expect(after.tree.materializeLegacy().toMarkdown(), enFresh.markdown())
        @Expect(after.tree.materializeLegacy().toTypst(), enFresh.typst())
        let chinese = setI18nTargetLanguage(editing, "zh")
        let zhFresh = i18nEditingApp().use(LinkPlugin()).use(ReferenceLinkPlugin()).parse(next)
        @Expect(chinese.tree.materializeLegacy().toHtml(), zhFresh.html())
        @Expect(chinese.tree.materializeLegacy().toMarkdown(), zhFresh.markdown())
        @Expect(chinese.tree.materializeLegacy().toTypst(), zhFresh.typst())
        let prefixEnd = next.indexOf(":::zh").getOrThrow(); let absent = next[prefixEnd..]
        editing.applyEdits(1, [EditingTextEdit(EditingRange(0, prefixEnd), "")])
        let removed = editing.flush(); if (!removed.committed) { println(removed.reason) }; @Expect(removed.committed, true)
        let withoutDefinition = setI18nTargetLanguage(editing, "en")
        let missingFresh = i18nEditingApp(target: "en").use(LinkPlugin()).use(ReferenceLinkPlugin()).parse(absent)
        @Expect(withoutDefinition.tree.materializeLegacy().toHtml(), missingFresh.html())
        @Expect(withoutDefinition.tree.materializeLegacy().toMarkdown(), missingFresh.markdown())
        @Expect(withoutDefinition.tree.materializeLegacy().toTypst(), missingFresh.typst())
        let replacement = "[r]: /three\r\n\r\n"; let restoredText = replacement + absent
        editing.applyEdits(2, [EditingTextEdit(EditingRange(0, 0), replacement)])
        let restored = editing.flush(); if (!restored.committed) { println(restored.reason) }; @Expect(restored.committed, true)
        let restoredSnapshot = editing.snapshot()
        let restoredFresh = i18nEditingApp(target: "en").use(LinkPlugin()).use(ReferenceLinkPlugin()).parse(restoredText)
        @Expect(restoredSnapshot.tree.materializeLegacy().toHtml(), restoredFresh.html())
        @Expect(restoredSnapshot.tree.materializeLegacy().toMarkdown(), restoredFresh.markdown())
        @Expect(restoredSnapshot.tree.materializeLegacy().toTypst(), restoredFresh.typst())
        let restoredFull = i18nEditingApp(target: "en").use(LinkPlugin()).use(ReferenceLinkPlugin()).createSession(options: ParseOptions(
            sourceRetentionMode: SourceRetentionMode.Full, emitHtmlFragments: false, emitPreview: false))
        restoredFull.feed(restoredText); restoredFull.finalize()
        @Expect(i18nEditingEqual(restoredSnapshot.tree.materializeLegacy().toString(), restoredFull.snapshot().root.toString()), true)
        @Expect(original.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(english.tree.materializeLegacy().toHtml(), oldEnglish.html())
        @Expect(withoutDefinition.tree.materializeLegacy().toHtml(), missingFresh.html())
        @Expect(chinese.tree.materializeLegacy().toHtml(), zhFresh.html())
        original.release(); english.release(); after.release(); chinese.release(); withoutDefinition.release(); restoredSnapshot.release(); editing.close()
    }
    @TestCase
    func translatedAttachmentRemovalAndRestorationKeepTheOriginalListAndSnapshot() {
        let attachment = "  :::zh\n  bbb paragraph\n  :::\n\n"
        let text = "- aaa\n\n:::zh\n- bbb\n:::\n\n  aaa paragraph\n\n" + attachment + ":{outside}:"
        let editing = i18nEditingApp().createEditingSession("i18n-attachment-remove", text, i18nEditingCodec())
        let original = editing.snapshot(); let initialRoot = (original.tree.root as RawSyntaxNode).getOrThrow()
        let outside = initialRoot.childAt(initialRoot.childCount - 1)
        let outsideText = i18nBoundaryText(outside).getOrThrow()
        let at = text.indexOf(attachment).getOrThrow(); let removed = text[..at] + text[at + attachment.size..]
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + attachment.size), "")])
        let deletion = editing.flush(); if (!deletion.committed) { println(deletion.reason) }; @Expect(deletion.committed, true)
        let afterDeletion = editing.snapshot(); let actual = afterDeletion.tree.materializeLegacy()
        let fresh = i18nEditingApp().parse(removed)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(i18nEditingEqual(actual.toString(), i18nEditingFresh(removed).toString()), true)
        let deletionRoot = (afterDeletion.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(deletionRoot.childAt(deletionRoot.childCount - 1), outside), true)
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at), attachment)])
        let insertion = editing.flush(); if (!insertion.committed) { println(insertion.reason) }; @Expect(insertion.committed, true)
        let restored = editing.snapshot(); let restoredNode = restored.tree.materializeLegacy(); let restoredFresh = i18nEditingApp().parse(text)
        @Expect(restoredNode.toHtml(), restoredFresh.html()); @Expect(restoredNode.toMarkdown(), restoredFresh.markdown()); @Expect(restoredNode.toTypst(), restoredFresh.typst())
        @Expect(i18nEditingEqual(restoredNode.toString(), i18nEditingFresh(text).toString()), true)
        let restoredRoot = (restored.tree.root as RawSyntaxNode).getOrThrow()
        // The restored prefix lies exactly at this owner's Before start
        // boundary, so its immutable coordinate wrapper must be reanchored.
        // Preserve semantic identity and the unchanged inner persistent text.
        let currentOutside = restoredRoot.childAt(restoredRoot.childCount - 1)
        @Expect(currentOutside.identity.nodeId, outside.identity.nodeId)
        let currentSpan = restored.tree.resolvedSpan(currentOutside).getOrThrow()
        @Expect(currentSpan.startByte, 72); @Expect(currentSpan.endByte, 83)
        @Expect(editing.source.current.sliceBytes(currentSpan.startByte, currentSpan.endByte), ":{outside}:")
        let currentPayload = (currentOutside.payload as ParagraphPayload).getOrThrow()
        @Expect(currentPayload.materializeShallow().rawContent(), ":{outside}:")
        @Expect(currentPayload.view.sliceBytes(0, currentPayload.contentEnd), ":{outside}:")
        let currentText = i18nBoundaryText(currentOutside).getOrThrow()
        @Expect(currentText.identity.nodeId, outsideText.identity.nodeId)
        @Expect((currentText.payload as PersistentTextPayload).getOrThrow().sharesTextRoot(
            (outsideText.payload as PersistentTextPayload).getOrThrow()), true)
        let innerSpan = restored.tree.resolvedSpan(currentText).getOrThrow()
        @Expect(innerSpan.startByte, 74); @Expect(innerSpan.endByte, 81)
        @Expect(editing.source.current.sliceBytes(innerSpan.startByte, innerSpan.endByte), "outside")
        let originalSpan = original.tree.resolvedSpan(outside).getOrThrow()
        @Expect(originalSpan.startByte, 72); @Expect(originalSpan.endByte, 83)
        @Expect((outside.payload as ParagraphPayload).getOrThrow().materializeShallow().rawContent(), ":{outside}:")
        let deletionSpan = afterDeletion.tree.resolvedSpan(outside).getOrThrow()
        @Expect(deletionSpan.startByte, 41); @Expect(deletionSpan.endByte, 52)
        @Expect((deletionRoot.childAt(deletionRoot.childCount - 1).payload as ParagraphPayload).getOrThrow().materializeShallow().rawContent(), ":{outside}:")
        @Expect(original.tree.materializeLegacy().toHtml(), restoredFresh.html())
        @Expect(afterDeletion.tree.materializeLegacy().toHtml(), fresh.html())
        original.release(); afterDeletion.release(); restored.release(); editing.close()
    }
    @TestCase
    func deepGrammarKeepsFollowingParagraphAndFenceBoundariesAcrossTargets() {
        let inputs = [
            ":::zh\n- 中文\n:::\n\n      :::zh\n      深正文\n      :::\ncontinued\n\n:{outside}:",
            ":::zh\n- 中文\n:::\n\n      :::zh\n```\nbody\n      :::\n\nlater\n```\n:{outside}:"
        ]
        for (text in inputs) {
            let app = i18nEditingApp().use(FencedCodeBlockPlugin())
            let codec = i18nEditingCodec(); registerFencedCodeBlockEditingCodecs(codec)
            let editing = app.createEditingSession("i18n-deep-boundary", text, codec)
            let original = editing.snapshot()
            @Expect(original.tree.materializeLegacy().toHtml(), app.parse(text).html())
            for (language in ["en", "zh", "en", "zh"]) {
                let current = setI18nTargetLanguage(editing, language)
                let targetApp = i18nEditingApp(target: language).use(FencedCodeBlockPlugin())
                let fresh = targetApp.parse(text)
                let full = targetApp.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
                    emitHtmlFragments: false, emitPreview: false))
                full.feed(text); full.finalize()
                let actual = current.tree.materializeLegacy()
                @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
                @Expect(i18nEditingEqual(actual.toString(), full.snapshot().root.toString()), true)
                @Expect(refEq((current.tree.root as RawSyntaxNode).getOrThrow(), (original.tree.root as RawSyntaxNode).getOrThrow()), true)
                current.release()
            }
            let word = if (text.contains("continued")) { "continued" } else { "later" }
            let at = text.indexOf(word).getOrThrow() + 1
            let bodyText = if (word == "continued") { "深" } else { "body" }
            let bodyAt = text.indexOf(bodyText).getOrThrow()
            let oldWidth: Int64 = if (word == "continued") { "深".size } else { 1 }
            let replacement = if (word == "continued") { "新" } else { "B" }
            let next = text[..bodyAt] + replacement + text[bodyAt + oldWidth..at] + "X" + text[at + 1..]
            editing.applyEdits(0, [EditingTextEdit(EditingRange(bodyAt, bodyAt + oldWidth), replacement),
                EditingTextEdit(EditingRange(at, at + 1), "X")])
            let edited = editing.flush(); if (!edited.committed) { println(edited.reason) }; @Expect(edited.committed, true)
            let changed = editing.snapshot()
            if (word == "continued") {
                let previousRoot = (original.tree.root as RawSyntaxNode).getOrThrow()
                let currentRoot = (changed.tree.root as RawSyntaxNode).getOrThrow()
                @Expect(refEq(previousRoot.childAt(previousRoot.childCount - 1), currentRoot.childAt(currentRoot.childCount - 1)), true)
            }
            for (language in ["en", "zh"]) {
                let current = setI18nTargetLanguage(editing, language)
                let targetApp = i18nEditingApp(target: language).use(FencedCodeBlockPlugin())
                let fresh = targetApp.parse(next)
                let full = targetApp.createSession(options: ParseOptions(sourceRetentionMode: SourceRetentionMode.Full,
                    emitHtmlFragments: false, emitPreview: false))
                full.feed(next); full.finalize()
                let actual = current.tree.materializeLegacy()
                @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
                @Expect(i18nEditingEqual(actual.toString(), full.snapshot().root.toString()), true)
                current.release()
            }
            @Expect(original.tree.materializeLegacy().toHtml(), app.parse(text).html())
            changed.release(); original.release(); editing.close()
        }
    }
    @TestCase
    func targetScopesKeepUniversalHeadingAndReferenceOrderAcrossHiddenBodyEdits() {
        let text = ":::en\n# Same\n[ref]: /english\n\nEnglish body\n:::\n\n:::\n# Always\n:::\n\n:::zh\n# Same\n[ref]: /chinese\n\n中文正文\n:::\n\n[go][ref]\n\n:{outside}:"
        let app = i18nEditingApp().use(LinkPlugin()).use(ReferenceLinkPlugin())
        let codec = i18nEditingCodec(); registerReferenceEditingCodecs(codec)
        let editing = app.createEditingSession("i18n-visible-effects", text, codec)
        let original = editing.snapshot()
        let english = setI18nTargetLanguage(editing, "en")
        let enFresh = i18nEditingApp(target: "en").use(LinkPlugin()).use(ReferenceLinkPlugin()).parse(text)
        @Expect(english.tree.materializeLegacy().toHtml(), enFresh.html())
        @Expect(english.tree.materializeLegacy().toMarkdown(), enFresh.markdown())
        @Expect(english.tree.materializeLegacy().toTypst(), enFresh.typst())
        let at = text.indexOf("正文").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "正文".size), "改文")])
        let result = editing.flush(); if (!result.committed) { println(result.reason) }; @Expect(result.committed, true)
        let after = editing.snapshot(); let next = text[..at] + "改文" + text[at + "正文".size..]
        let enAfter = i18nEditingApp(target: "en").use(LinkPlugin()).use(ReferenceLinkPlugin()).parse(next)
        @Expect(after.tree.materializeLegacy().toHtml(), enAfter.html())
        @Expect(after.tree.materializeLegacy().toMarkdown(), enAfter.markdown())
        @Expect(after.tree.materializeLegacy().toTypst(), enAfter.typst())
        let chinese = setI18nTargetLanguage(editing, "zh")
        let zhAfter = i18nEditingApp().use(LinkPlugin()).use(ReferenceLinkPlugin()).parse(next)
        @Expect(chinese.tree.materializeLegacy().toHtml(), zhAfter.html())
        @Expect(chinese.tree.materializeLegacy().toMarkdown(), zhAfter.markdown())
        @Expect(chinese.tree.materializeLegacy().toTypst(), zhAfter.typst())
        @Expect(refEq((chinese.tree.root as RawSyntaxNode).getOrThrow(), (after.tree.root as RawSyntaxNode).getOrThrow()), true)
        @Expect(original.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(english.tree.materializeLegacy().toHtml(), enFresh.html())
        original.release(); english.release(); after.release(); chinese.release(); editing.close()
    }
    @TestCase
    func deepLanguageBlockRetainsTheOriginalTargetDependentGrammar() {
        let text = ":::zh\n- 中文\n:::\n\n      :::zh\n      深正文\n      :::"
        let editing = i18nEditingApp().createEditingSession("i18n-deep-target", text, i18nEditingCodec())
        let before = editing.snapshot()
        @Expect(before.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
        @Expect(i18nEditingEqual(before.tree.materializeLegacy().toString(), i18nEditingFresh(text).toString()), true)
        let english = setI18nTargetLanguage(editing, "en")
        @Expect(refEq((english.tree.root as RawSyntaxNode).getOrThrow(), (before.tree.root as RawSyntaxNode).getOrThrow()), true)
        @Expect(english.tree.materializeLegacy().toHtml(), i18nEditingApp(target: "en").parse(text).html())
        @Expect(i18nEditingEqual(english.tree.materializeLegacy().toString(), i18nEditingFresh(text, target: "en").toString()), true)
        let chinese = setI18nTargetLanguage(editing, "zh")
        @Expect(refEq((chinese.tree.root as RawSyntaxNode).getOrThrow(), (before.tree.root as RawSyntaxNode).getOrThrow()), true)
        @Expect(chinese.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
        @Expect(before.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
        before.release(); english.release(); chinese.release(); editing.close()
    }
    @TestCase
    func languageRequestsReuseSyntaxAndFreezeTwoRoundTripsWithListAttachments() {
        let text = "- aaa\n\n:::zh\n- bbb\n:::\n\n  aaa paragraph\n\n  :::zh\n  bbb paragraph\n  :::\n\n# :en{Home}: :zh{家}:"
        let editing = i18nEditingApp().createEditingSession("i18n-target", text, i18nEditingCodec())
        let original = editing.snapshot()
        let english = setI18nTargetLanguage(editing, "en")
        @Expect(english.tree.version, original.tree.version)
        @Expect(refEq((english.tree.root as RawSyntaxNode).getOrThrow(), (original.tree.root as RawSyntaxNode).getOrThrow()), true)
        let enFresh = i18nEditingApp(target: "en").parse(text)
        @Expect(english.tree.materializeLegacy().toHtml(), enFresh.html())
        @Expect(english.tree.materializeLegacy().toMarkdown(), enFresh.markdown())
        @Expect(english.tree.materializeLegacy().toTypst(), enFresh.typst())
        @Expect(original.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
        let at = text.indexOf("aaa paragraph").getOrThrow() + 2
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "X")])
        let changed = editing.flush(); if (!changed.committed) { println(changed.reason) }; @Expect(changed.committed, true)
        let editedEnglish = editing.snapshot(); let next = text[..at] + "X" + text[at + 1..]
        @Expect(editedEnglish.tree.materializeLegacy().toHtml(), i18nEditingApp(target: "en").parse(next).html())
        let chinese = setI18nTargetLanguage(editing, "zh")
        @Expect(refEq((chinese.tree.root as RawSyntaxNode).getOrThrow(), (editedEnglish.tree.root as RawSyntaxNode).getOrThrow()), true)
        @Expect(chinese.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(next).html())
        @Expect(i18nEditingEqual(chinese.tree.materializeLegacy().toString(), i18nEditingFresh(next).toString()), true)
        let englishAgain = setI18nTargetLanguage(editing, "en")
        let chineseAgain = setI18nTargetLanguage(editing, "zh")
        @Expect(englishAgain.tree.version, 1); @Expect(chineseAgain.tree.version, 1)
        @Expect(refEq((englishAgain.tree.root as RawSyntaxNode).getOrThrow(), (chineseAgain.tree.root as RawSyntaxNode).getOrThrow()), true)
        @Expect(englishAgain.tree.materializeLegacy().toHtml(), i18nEditingApp(target: "en").parse(next).html())
        @Expect(chineseAgain.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(next).html())
        @Expect(english.tree.materializeLegacy().toHtml(), enFresh.html())
        @Expect(original.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
        original.release(); english.release(); editedEnglish.release(); chinese.release(); englishAgain.release(); chineseAgain.release(); editing.close()
    }
    @TestCase
    func giantTranslationBodyUsesMappedParagraphAndKeepsTailAndOldRaw() {
        let text = ":::zh\r\n" + String.fromUtf8(Array<Byte>(65536, repeat: b'x')) + "\r\n:::\r\n\r\n# tail"
        let editing = i18nEditingApp().createEditingSession("i18n-long", text, i18nEditingCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let block = root.childAt(0); let paragraph = block.childAt(0); let tail = root.childAt(1)
        @Expect(i18nEditingEqual(before.tree.materializeLegacy().toString(), i18nEditingFresh(text).toString()), true)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(100, 101), "X")])
        let result = editing.flush(); if (!result.committed) { println(result.reason) }
        @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let current = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(current.childAt(0).identity.nodeId, block.identity.nodeId)
        @Expect(current.childAt(0).childAt(0).identity.nodeId, paragraph.identity.nodeId)
        @Expect(refEq(current.childAt(1), tail), true)
        let next = text[..100] + "X" + text[101..]
        @Expect(i18nEditingEqual(after.tree.materializeLegacy().toString(), i18nEditingFresh(next).toString()), true)
        @Expect(i18nEditingEqual(after.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(next).html()), true)
        @Expect(i18nEditingEqual(before.tree.materializeLegacy().toString(), i18nEditingFresh(text).toString()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func inlineLanguagesUseOriginalNestedGrammarAndPhysicalUnicodeMapping() {
        let text = ":::zh\n:en{old}: :zh{中 *i*}: :{uni}:\n:::\n\n# tail"
        let editing = i18nEditingApp().createEditingSession("i18n-inline", text, i18nEditingCodec())
        let before = editing.snapshot(); let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let at = text.indexOf("中").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + "中".size), "😀")])
        let result = editing.flush(); if (!result.committed) { println(result.reason) }; @Expect(result.committed, true)
        let after = editing.snapshot(); let next = text[..at] + "😀" + text[at + "中".size..]
        let actual = after.tree.materializeLegacy(); let fresh = i18nEditingApp().parse(next)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(i18nEditingEqual(actual.toString(), i18nEditingFresh(next).toString()), true)
        @Expect(refEq((after.tree.root as RawSyntaxNode).getOrThrow().childAt(1), tail), true)
        @Expect(before.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func closingRemovalAndRestorationUseActualFallbackParagraphGrammar() {
        let text = ":::zh\nalpha\n:::\n\n# tail"
        let editing = i18nEditingApp().createEditingSession("i18n-closing", text, i18nEditingCodec())
        let before = editing.snapshot(); let at = text.indexOf("\n:::").getOrThrow() + 1
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 3), "")])
        let removed = editing.flush(); if (!removed.committed) { println(removed.reason) }; @Expect(removed.committed, true)
        let middle = editing.snapshot(); let unclosed = text[..at] + text[at + 3..]
        @Expect(middle.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(unclosed).html())
        @Expect(i18nEditingEqual(middle.tree.materializeLegacy().toString(), i18nEditingFresh(unclosed).toString()), true)
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at), ":::")])
        let restored = editing.flush(); if (!restored.committed) { println(restored.reason) }; @Expect(restored.committed, true)
        let after = editing.snapshot()
        @Expect(after.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
        @Expect(i18nEditingEqual(after.tree.materializeLegacy().toString(), i18nEditingFresh(text).toString()), true)
        @Expect(before.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(text).html())
        @Expect(middle.tree.materializeLegacy().toHtml(), i18nEditingApp().parse(unclosed).html())
        before.release(); middle.release(); after.release(); editing.close()
    }
}
