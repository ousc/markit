package markit.tests.unit

import codehl.{Highlighter, DualThemeOptions, HighlightOptions, LineOptionsParser}
import std.unittest.*
import std.unittest.testmacro.*
import codehl.core.TokenLineCache
import codehl.languages.{GrammarTokenizer, TokenizerState}
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.fenced_code_block.*

private func serviceConfig(target!: String = "en", theme!: String = ""): FencedCodeBlockConfig {
    return FencedCodeBlockConfig(enableGroup: true, enableMermaid: false, targetLanguage: target, theme: theme,
        codehlGrammarDirs: ["../codehl/assets/grammars"], codehlThemeDirs: ["../codehl/assets/themes"])
}
private func serviceCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec); return codec
}
private func servicePayload(root: RawSyntaxNode): FencePayload { return (root.childAt(0).payload as FencePayload).getOrThrow() }
private func serviceWithConfig(payload: FencePayload, config: FencedCodeBlockConfig, id: Int64): FencePayload {
    let base = FencedCodeBlockNode(id, payload.span, "", payload.language, payload.marker, payload.fenceLength,
        highlightLines: payload.highlightLines, i18nLines: payload.i18nLines)
    return FencePayload(base, payload.source, payload.view, payload.text, payload.recovery, config, payload.span)
}


// An explicit test oracle invokes the original full native API on the original
// legacy group facts. Product editing never materializes this complete input.
private func expectServiceFragmentsEqualOriginalFull(service: FencedCodeLineService, legacy: FencedCodeBlockNode): Unit {
    let payload = service.renderPayload; let config = payload.config
    let full = Highlighter(grammarDirs: config.codehlGrammarDirs, themeDirs: config.codehlThemeDirs,
        languages: config.codehlLanguages, aliases: config.codehlAliases)
    let groups = service.groups
    for (i in 0..groups.size) {
        let group = groups[i]
        let content = if (legacy.fileGroups.isEmpty()) { legacy.literal } else { legacy.fileGroups[i].content }
        let language = if (legacy.fileGroups.isEmpty()) { legacy.language } else { legacy.fileGroups[i].language }
        let highlights = if (legacy.fileGroups.isEmpty()) { legacy.highlightLines } else { legacy.fileGroups[i].highlightLines }
        let translations = if (legacy.fileGroups.isEmpty()) { legacy.i18nLines } else { legacy.fileGroups[i].i18nLines }
        let renderedCount = full.codeToTokens(content, options: HighlightOptions(lang: language)).lines.size
        let expected = full.highlightDualThemeFragments(content, options: DualThemeOptions(
            lightTheme: if (config.theme.isEmpty()) { config.lightTheme } else { config.theme },
            darkTheme: if (config.theme.isEmpty()) { config.darkTheme } else { config.theme },
            base: HighlightOptions(lang: language, highlightLines: LineOptionsParser.parseHighlightLines(highlights, renderedCount),
                i18nLines: FencedCodeBlockLineRuleUtils.collectI18nLineNumbers(translations, config.targetLanguage, renderedCount).toArray(),
                targetLang: config.targetLanguage)))
        let light = StringBuilder(); let dark = StringBuilder()
        for (rowIndex in 0..group.lineCount) {
            let row = group.row(rowIndex)
            light.append(group.rowSeparator(rowIndex)); dark.append(group.rowSeparator(rowIndex))
            light.append(fencedCodeServiceRowShell(row, row.lightBody)); dark.append(fencedCodeServiceRowShell(row, row.darkBody))
        }
        @Expect(fencedCodeServiceTokenShell(group, payload, light.toString()), expected.lightHtml)
        @Expect(fencedCodeServiceTokenShell(group, payload, dark.toString()), expected.darkHtml)
    }
}

@Test
@Tag[Task13FenceCodeLines]
class Task13CodehlLineServiceTests {
    @TestCase
    func groupedBodyEditPublishesOnlyChangedRowsAndRetainsColdGroupAndMappedUnicode() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: serviceConfig()))
        let text = "```cj {2,5} [2:en,5:zh]\r\n///// a.cj [cangjie]\r\nlet alpha = 1\r\nlet sharedA = 0\r\n///// b.cj [cangjie]\r\nlet beta = 2\r\nlet sharedB = 0\r\n```"
        let editing = app.createEditingSession("codehl-service-groups", text, serviceCodec())
        let before = editing.snapshot(); let payload = servicePayload((before.tree.root as RawSyntaxNode).getOrThrow())
        let service = FencedCodeLineService.create(payload, "config1", "grammar1")
        @Expect(service.groups.size, 2); @Expect(service.groups[0].row(0).highlighted, true)
        @Expect(service.groups[0].row(0).visible, true); @Expect(service.groups[1].row(0).visible, false)
        @Expect(service.groups[0].tokens.line(0).tokens.size > 0, true)
        expectServiceFragmentsEqualOriginalFull(service, (before.tree.materializeLegacy().children[0] as FencedCodeBlockNode).getOrThrow())
        let cold = service.groups[1].tokens; let oldRow = service.groups[0].tokens.line(0)
        let at = text.indexOf("alpha").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 5), "中文😀")])
        let edit = editing.flush(); @Expect(edit.committed, true); @Expect(edit.reason, "")
        let after = editing.snapshot(); let nextPayload = servicePayload((after.tree.root as RawSyntaxNode).getOrThrow())
        let splice = after.patches[0].textSplices[0]
        let update = service.applyText(nextPayload, splice.startByte, splice.endByte, splice.inserted)
        @Expect(update.regroup, false); @Expect(update.tokenizeCalls, 1); @Expect(update.writerCalls, 1)
        @Expect(update.rowSplices.size, 1); @Expect(update.rowSplices[0].rows.size, 1)
        @Expect(update.rowSplices[0].rows[0].lineId, oldRow.id)
        @Expect(refEq(cold, update.nextService.groups[1].tokens), true)
        @Expect(oldRow.text, "let alpha = 1")
        let (startAnchor, _) = update.rowSplices[0].rows[0].sourceAnchors.getOrThrow()
        @Expect(editing.source.resolve(startAnchor, 1).getOrThrow(), text.indexOf("let alpha").getOrThrow())
        @Expect(update.nextService.groups[0].tokens.line(0).text, "let 中文😀 = 1")
        expectServiceFragmentsEqualOriginalFull(update.nextService, (after.tree.materializeLegacy().children[0] as FencedCodeBlockNode).getOrThrow())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func metadataLanguageAndThemeUseCachedTokensAndGrammarRevisionPreservesLineIds() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: serviceConfig()))
        let text = "```cj {2,5} [2:en,5:zh]\n///// a.cj [cangjie]\nlet alpha = 1\nlet sharedA = 0\n///// b.cj [cangjie]\nlet beta = 2\nlet sharedB = 0\n```"
        let editing = app.createEditingSession("codehl-service-metadata", text, serviceCodec())
        let snapshot = editing.snapshot(); let root = (snapshot.tree.root as RawSyntaxNode).getOrThrow()
        let payload = servicePayload(root); let id = root.childAt(0).identity.nodeId
        let service = FencedCodeLineService.create(payload, "style1", "grammar1")
        let nextPayload = serviceWithConfig(payload, serviceConfig(target: "zh"), id)
        GrammarTokenizer.enableDiagnostics()
        let language = service.reconfigure(nextPayload, "style1", "grammar1")
        let diagnostics = GrammarTokenizer.disableDiagnostics()
        @Expect(diagnostics.regexFindCalls, 0); @Expect(diagnostics.ruleCandidateScans, 0)
        @Expect(language.tokenizeCalls, 0); @Expect(language.writerCalls, 0); @Expect(language.rowSplices.size, 0)
        @Expect(language.nextService.groups[0].row(0).visible, false)
        @Expect(language.nextService.groups[1].row(0).visible, true)
        @Expect(service.groups[0].row(0).visible, true)
        let legacy = (snapshot.tree.materializeLegacy().children[0] as FencedCodeBlockNode).getOrThrow()
        expectServiceFragmentsEqualOriginalFull(service, legacy)
        expectServiceFragmentsEqualOriginalFull(language.nextService, legacy)
        let themedPayload = serviceWithConfig(payload, serviceConfig(target: "zh", theme: "dark-plus"), id)
        let theme = language.nextService.reconfigure(themedPayload, "theme2", "grammar1")
        @Expect(theme.tokenizeCalls, 0); @Expect(theme.writerCalls, 4)
        @Expect(refEq(theme.nextService.groups[0].tokens, service.groups[0].tokens), true)
        expectServiceFragmentsEqualOriginalFull(theme.nextService, legacy)
        let grammar = theme.nextService.reconfigure(themedPayload, "theme2", "grammar2")
        @Expect(grammar.tokenizeCalls, 4); @Expect(grammar.writerCalls, 4)
        @Expect(grammar.nextService.groups[0].tokens.line(0).id, service.groups[0].tokens.line(0).id)
        let unchanged = grammar.nextService.reconfigure(themedPayload, "theme2", "grammar2")
        @Expect(unchanged.tokenizeCalls, 0); @Expect(unchanged.writerCalls, 0); @Expect(unchanged.metadataUpdates.size, 0)
        snapshot.release(); editing.close()
    }
    @TestCase
    func actualNewGroupHeaderRegroupsAndReusesUnchangedOtherGroupTokens() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: serviceConfig()))
        let text = "```cj\n///// a.cj [cangjie]\nlet a = 1\nlet b = 2\n///// cold.cj [cangjie]\nlet cold = 3\n```"
        let editing = app.createEditingSession("codehl-service-regroup", text, serviceCodec())
        let before = editing.snapshot(); let payload = servicePayload((before.tree.root as RawSyntaxNode).getOrThrow())
        let service = FencedCodeLineService.create(payload, "config1", "grammar1")
        let cold = service.groups[1]; let at = text.indexOf("let b").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), "///// inserted.cj [cangjie]\n")])
        let edited = editing.flush(); @Expect(edited.committed, true)
        let after = editing.snapshot(); let nextPayload = servicePayload((after.tree.root as RawSyntaxNode).getOrThrow())
        // Newline insertion uses the real structural syntax path; its logical
        // location is the old mapped group line boundary, not a fabricated raw
        // patch. The service still receives only this edit and next payload.
        let logical = service.groups[0].startByte + service.groups[0].tokens.lineStartByte(1)
        let update = service.applyText(nextPayload, logical, logical, "///// inserted.cj [cangjie]\n")
        @Expect(update.regroup, true); @Expect(update.nextService.groups.size, 3)
        @Expect(update.nextService.groups[1].filename, "inserted.cj")
        @Expect(update.nextService.groups[2].groupId, cold.groupId)
        @Expect(refEq(update.nextService.groups[2].tokens, cold.tokens), true)
        @Expect(update.tokenizeCalls, 2); @Expect(update.writerCalls, 2)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func filenameOnlyRenameUsesActualSourceProvenanceForDuplicateNamesAndBodies() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: serviceConfig()))
        let text = "```cj\n///// a.cj [cangjie]\nlet same = 1\n///// a.cj [cangjie]\nlet same = 1\n```"
        let editing = app.createEditingSession("codehl-service-rename", text, serviceCodec())
        let before = editing.snapshot(); let payload = servicePayload((before.tree.root as RawSyntaxNode).getOrThrow())
        let service = FencedCodeLineService.create(payload, "config1", "grammar1")
        let first = service.groups[0]; let second = service.groups[1]
        let at = text.lastIndexOf("a.cj").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 4), "renamed.cj")])
        let edited = editing.flush(); @Expect(edited.committed, true)
        let after = editing.snapshot(); let nextPayload = servicePayload((after.tree.root as RawSyntaxNode).getOrThrow())
        let splice = after.patches[0].textSplices[0]
        let update = service.applyText(nextPayload, splice.startByte, splice.endByte, splice.inserted)
        @Expect(update.regroup, true); @Expect(update.nextService.groups.size, 2)
        @Expect(update.tokenizeCalls, 0); @Expect(update.writerCalls, 0); @Expect(update.rowSplices.size, 0)
        @Expect(update.nextService.groups[0].filename, "a.cj")
        @Expect(update.nextService.groups[1].filename, "renamed.cj")
        @Expect(update.nextService.groups[0].groupId, first.groupId)
        @Expect(update.nextService.groups[1].groupId, second.groupId)
        @Expect(refEq(update.nextService.groups[0].tokens, first.tokens), true)
        @Expect(refEq(update.nextService.groups[1].tokens, second.tokens), true)
        @Expect(update.nextService.groups[1].tokens.line(0).id, second.tokens.line(0).id)
        @Expect(service.groups[1].filename, "a.cj")
        before.release(); after.release(); editing.close()
    }

    @TestCase
    func emptySelectionAndTrailingSourceRowsKeepOriginalFullDisplaySemantics() {
        let texts = [
            "```cj [1:zh]\nlet value = 1\n```",
            "```cj\nlet value = 1\n\n```",
            "```cj\nlet value = 1\n\n\n```",
            "```cj {2}\n///// a.cj [cangjie]\n///// b.cj [cangjie]\nlet b = 2\n```",
            "```cj {1}\n```"
        ]
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: serviceConfig()))
        for (text in texts) {
            let editing = app.createEditingSession("codehl-service-full-display", text, serviceCodec())
            let snapshot = editing.snapshot(); let payload = servicePayload((snapshot.tree.root as RawSyntaxNode).getOrThrow())
            let service = FencedCodeLineService.create(payload, "config1", "grammar1")
            expectServiceFragmentsEqualOriginalFull(service, (snapshot.tree.materializeLegacy().children[0] as FencedCodeBlockNode).getOrThrow())
            if (text == texts[0]) { @Expect(service.groups[0].row(0).visible, true) }
            if (text == texts[1]) {
                @Expect(service.groups[0].lineCount, 2); @Expect(service.groups[0].row(1).visible, false)
                @Expect(service.groups[0].tokens.byteLength, payload.view.byteLength)
            }
            snapshot.release(); editing.close()
        }
        let plainConfig = FencedCodeBlockConfig(enableGroup: true, enableCodehl: false, enableMermaid: false)
        let plainApp = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: plainConfig))
        let editing = plainApp.createEditingSession("codehl-service-plain-tail", "```text\n<value>\n\n```", serviceCodec())
        let snapshot = editing.snapshot(); let payload = servicePayload((snapshot.tree.root as RawSyntaxNode).getOrThrow())
        let service = FencedCodeLineService.create(payload, "config1", "grammar1")
        @Expect(service.groups[0].useCodehl, false); @Expect(service.groups[0].row(1).visible, true)
        let plain = StringBuilder()
        for (i in 0..service.groups[0].lineCount) { plain.append(service.groups[0].rowSeparator(i)); plain.append(service.groups[0].row(i).lightBody) }
        @Expect(plain.toString(), "&lt;value&gt;\n")
        snapshot.release(); editing.close()
    }

    @TestCase
    func fillingAndClearingTrailingSourceLinePropagatesActualVisibilityWithoutRetokenizingPrefix() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: serviceConfig()))
        let text = "```cj [1:zh]\nlet value = 1\n\n```"
        let editing = app.createEditingSession("codehl-service-tail-display", text, serviceCodec())
        let before = editing.snapshot(); let payload = servicePayload((before.tree.root as RawSyntaxNode).getOrThrow())
        let service = FencedCodeLineService.create(payload, "config1", "grammar1")
        @Expect(service.groups[0].row(0).visible, true); @Expect(service.groups[0].row(1).visible, false)
        let prefix = service.groups[0].tokens.line(0); let tail = service.groups[0].tokens.line(1)
        let at = text.lastIndexOf("\n```").getOrThrow(); let inserted = "let universal = 0"
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), inserted)])
        let first = editing.flush(); @Expect(first.committed, true)
        let after = editing.snapshot(); let nextPayload = servicePayload((after.tree.root as RawSyntaxNode).getOrThrow())
        let splice = after.patches[0].textSplices[0]
        let update = service.applyText(nextPayload, splice.startByte, splice.endByte, splice.inserted)
        @Expect(update.tokenizeCalls, 1); @Expect(update.writerCalls, 1)
        @Expect(refEq(prefix, update.nextService.groups[0].tokens.line(0)), true)
        @Expect(update.nextService.groups[0].tokens.line(1).id, tail.id)
        @Expect(update.nextService.groups[0].row(0).visible, false); @Expect(update.nextService.groups[0].row(1).visible, true)
        @Expect(update.metadataUpdates[0].start, 0); @Expect(update.metadataUpdates[0].count, 2)
        expectServiceFragmentsEqualOriginalFull(update.nextService, (after.tree.materializeLegacy().children[0] as FencedCodeBlockNode).getOrThrow())
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at + inserted.size), "")])
        let second = editing.flush(); @Expect(second.committed, true)
        let restored = editing.snapshot(); let restoredPayload = servicePayload((restored.tree.root as RawSyntaxNode).getOrThrow())
        let restoreSplice = restored.patches[0].textSplices[0]
        let restore = update.nextService.applyText(restoredPayload, restoreSplice.startByte, restoreSplice.endByte, restoreSplice.inserted)
        @Expect(restore.tokenizeCalls, 1); @Expect(restore.writerCalls, 1)
        @Expect(restore.nextService.groups[0].row(0).visible, true); @Expect(restore.nextService.groups[0].row(1).visible, false)
        @Expect(refEq(prefix, restore.nextService.groups[0].tokens.line(0)), true)
        @Expect(service.groups[0].row(0).visible, true); @Expect(service.groups[0].tokens.line(1).text, "")
        expectServiceFragmentsEqualOriginalFull(restore.nextService, (restored.tree.materializeLegacy().children[0] as FencedCodeBlockNode).getOrThrow())
        before.release(); after.release(); restored.release(); editing.close()
    }

    @TestCase
    func emptyGroupWindowDoesNotStealAnEditToTheFollowingActualHeader() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: serviceConfig()))
        let text = "```cj\n///// a.cj [cangjie]\n///// b.cj [cangjie]\nlet b = 2\n///// cold.cj [cangjie]\nlet cold = 3\n```"
        let editing = app.createEditingSession("codehl-service-empty-group-header", text, serviceCodec())
        let before = editing.snapshot(); let payload = servicePayload((before.tree.root as RawSyntaxNode).getOrThrow())
        let service = FencedCodeLineService.create(payload, "config1", "grammar1")
        @Expect(service.groups.size, 3); @Expect(service.groups[0].tokens.byteLength, 0)
        let cold = service.groups[2]; let at = text.indexOf("///// b.cj").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), "x")])
        let edited = editing.flush(); @Expect(edited.committed, true)
        let after = editing.snapshot(); let nextPayload = servicePayload((after.tree.root as RawSyntaxNode).getOrThrow())
        let splice = after.patches[0].textSplices[0]
        let update = service.applyText(nextPayload, splice.startByte, splice.endByte, splice.inserted)
        @Expect(update.regroup, true); @Expect(update.nextService.groups.size, 2)
        @Expect(update.nextService.groups[0].filename, "a.cj")
        @Expect(update.nextService.groups[0].tokens.line(0).text, "x///// b.cj [cangjie]")
        @Expect(update.nextService.groups[1].groupId, cold.groupId)
        @Expect(refEq(update.nextService.groups[1].tokens, cold.tokens), true)
        @Expect(update.tokenizeCalls, 2); @Expect(update.writerCalls, 2)
        @Expect(service.groups.size, 3); @Expect(service.groups[0].tokens.byteLength, 0)
        expectServiceFragmentsEqualOriginalFull(update.nextService, (after.tree.materializeLegacy().children[0] as FencedCodeBlockNode).getOrThrow())
        before.release(); after.release(); editing.close()
    }

    @TestCase
    func privateFactoryReleasesOldRevisionPinsWithoutChangingLiveTokenizersOrOtherRoles() {
        let config = serviceConfig()
        let first = fencedCodeLineTokenizer("cj", config, revision: "lifecycle-grammar-a")
        let old = TokenLineCache.create(first, ["let value = 1"], "lifecycle-grammar-a")
        let second = fencedCodeLineTokenizer("cj", config, revision: "lifecycle-grammar-b")
        @Expect(refEq((first as Object).getOrThrow(), (second as Object).getOrThrow()), false)
        @Expect(refEq((second as Object).getOrThrow(), (fencedCodeLineTokenizer("cj", config, revision: "lifecycle-grammar-b") as Object).getOrThrow()), true)
        let body = fencedCodeRenderTokenBody(old.line(0), "cj", config, revision: "lifecycle-style-b")
        @Expect(body.lightHtml.contains("value"), true); @Expect(body.darkHtml.contains("value"), true)
        @Expect(refEq((second as Object).getOrThrow(), (fencedCodeLineTokenizer("cj", config, revision: "lifecycle-grammar-b") as Object).getOrThrow()), true)
        // Asking for a previous revision creates a fresh factory entry instead
        // of resurrecting an obsolete pinned Highlighter/grammar graph.
        let recreated = fencedCodeLineTokenizer("cj", config, revision: "lifecycle-grammar-a")
        @Expect(refEq((first as Object).getOrThrow(), (recreated as Object).getOrThrow()), false)
        let rendered = fencedCodeRenderTokenBody(old.line(0), "cj", config, revision: "lifecycle-style-c")
        @Expect(rendered.lightHtml.contains("value"), true)
        @Expect(refEq((recreated as Object).getOrThrow(), (fencedCodeLineTokenizer("cj", config, revision: "lifecycle-grammar-a") as Object).getOrThrow()), true)
        let result = first.tokenizeLine("let alive = 2", TokenizerState())
        @Expect(result.tokens.size > 0, true)
        let updated = old.spliceText(4, 9, "next")
        @Expect(updated.tokenizeCalls, 1); @Expect(updated.cache.line(0).text, "let next = 1")
        @Expect(updated.cache.line(0).id, old.line(0).id)
        @Expect(old.line(0).text, "let value = 1"); @Expect(old.line(0).tokens.size > 0, true)
    }

}
