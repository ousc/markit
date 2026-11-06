package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingTextEdit, EditingRange}
import markit.core.nodes.{Node, NodeCodec, RawSyntaxNode, TypedSyntaxPayload}
import markit.core.document.PersistentDocumentVersion
import markit.plugins.anchor.{AutoAnchorConfig, AutoAnchorPlugin, AutoAnchorPostProcessor, AutoAnchorExportProjection}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.heading.{HeadingPlugin, HeadingNumberingConfig, HeadingClosableConfig, registerHeadingEditingCodecs}
import markit.plugins.standard.block.list.{ListPlugin, registerListEditingCodecs}
import markit.plugins.standard.block.blockquote.{BlockquotePlugin, registerBlockquoteEditingCodecs}
import markit.plugins.standard.block.fenced_code_block.{FencedCodeBlockPlugin, FencedCodeBlockConfig, registerFencedCodeBlockEditingCodecs}
import markit.plugins.gfm.block.table.{TablePlugin, registerTableEditingCodecs}
import markit.plugins.gfm.block.math_block.{MathBlockPlugin, MathBlockConfig, registerMathBlockEditingCodecs}
import markit.plugins.i18n.{I18nPlugin, setI18nTargetLanguage}
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.block.registerI18nEditingCodecs

private func anchorConfig(): AutoAnchorConfig { return AutoAnchorConfig(list: true, code: true, math: true, table: true, block: true) }
private func anchorApp(language!: String = "", anchorFirst!: Bool = true, enabled!: Bool = true, closable!: Bool = false): Markit {
    let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin(
        numberingConfig: HeadingNumberingConfig(enabled: true), closableConfig: HeadingClosableConfig(enabled: closable)))
        .use(BlockquotePlugin()).use(ListPlugin())
        .use(FencedCodeBlockPlugin(config: FencedCodeBlockConfig(enableCodehl: false, enableMermaid: false)))
        .use(TablePlugin()).use(MathBlockPlugin(config: MathBlockConfig(enableHtmlMathtex: false, enableTypstMathtex: false)))
    if (enabled && anchorFirst) { app.use(AutoAnchorPlugin(config: anchorConfig())) }
    if (!language.isEmpty()) { app.use(I18nPlugin(config: I18nConfig(defaultLanguage: "zh", targetLanguage: language))) }
    if (enabled && !anchorFirst) { app.use(AutoAnchorPlugin(config: anchorConfig())) }
    return app
}
private func anchorCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    registerBlockquoteEditingCodecs(codec); registerListEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec)
    registerTableEditingCodecs(codec); registerMathBlockEditingCodecs(codec); registerI18nEditingCodecs(codec)
    return codec
}
private func expectAnchors(actual: Node, expected: Node): Unit {
    @Expect(actual.toHtml(), expected.toHtml()); @Expect(actual.toMarkdown(), expected.toMarkdown())
    @Expect(actual.toTypst(), expected.toTypst())
}
private func anchorProjection(root: PersistentDocumentVersion): AutoAnchorExportProjection {
    return (root.exportProjection("AutoAnchorPlugin").getOrThrow() as AutoAnchorExportProjection).getOrThrow()
}

private func anchorTextIdentity(node: Node, text: String): ?Int64 {
    if (node.kind == "Text" && node.literal == text) { return Some(node.id) }
    for (child in node.children) {
        if (let Some(id) <- anchorTextIdentity(child, text)) { return Some(id) }
    }
    return None
}

@Test
@Tag[AutoAnchorEditing, DerivedQueries]
class Task12AutoAnchorTests {
    @TestCase
    func bodyEditKeepsColdSectionsAndStopsAtTheUnchangedContinuation() {
        let prefix = "# 标题😀\r\n\r\n"
        let body = StringBuilder(); body.append(prefix)
        for (i in 0..64) { body.append("paragraph ${i}\r\n\r\n") }
        let text = body.toString(); let app = anchorApp(); let editing = app.createEditingSession("anchor-local", text, anchorCodec())
        let old = editing.snapshot(); let before = old.tree.materializeLegacy(); expectAnchors(before, app.parse(text).root())
        let root = (old.tree.root as RawSyntaxNode).getOrThrow(); let cold = root.childAt(root.childCount - 1)
        let at = text.indexOf("paragraph 1\r").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "P")]); @Expect(editing.flush().committed, true)
        let next = editing.snapshot(); let current = text[..at] + "P" + text[at + 1..]
        expectAnchors(next.tree.materializeLegacy(), app.parse(current).root())
        @Expect(anchorProjection(next.tree).replayedNodes <= 4, true)
        @Expect(refEq(next.tree.raw(cold.identity.nodeId).getOrThrow(), cold), true)
        expectAnchors(old.tree.materializeLegacy(), before)
        old.release(); next.release(); editing.close()
    }
    @TestCase
    func sectionInsertRenumbersOnlyTheActualAnchorRangeAndKeepsTableSourceOwner() {
        let text = "# A\r\n\r\n```text\r\nfirst😀\r\n```\r\n\r\n1. Parent\r\n   - Child\r\n\r\n| A | B |\r\n| --- | --- |\r\n| 一 | 二 |\r\n\r\n# B\r\n\r\ncold"
        let app = anchorApp(); let editing = app.createEditingSession("anchor-order", text, anchorCodec())
        let old = editing.snapshot(); let initial = old.tree.materializeLegacy(); expectAnchors(initial, app.parse(text).root())
        let root = (old.tree.root as RawSyntaxNode).getOrThrow(); let cold = root.childAt(root.childCount - 1)
        let at = text.indexOf("```text").getOrThrow(); let inserted = "```text\r\nnew\r\n```\r\n\r\n"
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), inserted)]); @Expect(editing.flush().committed, true)
        let next = editing.snapshot(); let current = text[..at] + inserted + text[at..]
        expectAnchors(next.tree.materializeLegacy(), app.parse(current).root())
        @Expect(next.tree.materializeLegacy().toHtml().contains("id=\"1-code-2\""), true)
        @Expect(refEq(next.tree.raw(cold.identity.nodeId).getOrThrow(), cold), true)
        editing.applyEdits(1, [EditingTextEdit(EditingRange(at, at + inserted.size), "")]); @Expect(editing.flush().committed, true)
        let restored = editing.snapshot(); expectAnchors(restored.tree.materializeLegacy(), initial)
        expectAnchors(old.tree.materializeLegacy(), initial)
        old.release(); next.release(); restored.release(); editing.close()
    }
    @TestCase
    func languageSelectionAndActualRegistrationOrdersKeepOriginalAnchorMetadata() {
        let text = "# :zh{目录}: :en{Contents}:\n\n:::zh\n## 中文\n\n中文正文\n:::\n\n:::en\n## English\n\nEnglish body\n:::\n\n:::\nShared😀\n:::\n\n尾部:en{Tail}:"
        for (first in [true, false]) {
            let app = anchorApp(language: "zh", anchorFirst: first)
            let editing = app.createEditingSession("anchor-language-${first}", text, anchorCodec())
            let old = editing.snapshot(); let original = old.tree.materializeLegacy()
            for (target in ["en", "zh", "en", "zh"]) {
                let next = setI18nTargetLanguage(editing, target)
                expectAnchors(next.tree.materializeLegacy(), anchorApp(language: target, anchorFirst: first).parse(text).root())
                @Expect(refEq((next.tree.root as RawSyntaxNode).getOrThrow(), (old.tree.root as RawSyntaxNode).getOrThrow()), true)
                next.release()
            }
            expectAnchors(old.tree.materializeLegacy(), original); old.release(); editing.close()
        }
        let disabled = anchorApp(enabled: false).parse(text).html()
        @Expect(disabled.contains("data-anchor-id="), false)
    }
    @TestCase
    func closableSectionsAndNestedParentScopesUseTheSameFullVisibility() {
        let text = "# secret #\n\n## inner\n\nhidden\n\n# shown\n\n> ## nested ##\n>\n> hidden quote\n\noutside"
        let app = anchorApp(closable: true); let editing = app.createEditingSession("anchor-closed", text, anchorCodec())
        let old = editing.snapshot(); expectAnchors(old.tree.materializeLegacy(), app.parse(text).root())
        let at = text.indexOf(" #\n").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 2), "")]); @Expect(editing.flush().committed, true)
        let next = editing.snapshot(); expectAnchors(next.tree.materializeLegacy(), app.parse(text[..at] + text[at + 2..]).root())
        expectAnchors(old.tree.materializeLegacy(), app.parse(text).root())
        old.release(); next.release(); editing.close()
    }
    @TestCase
    func restoredColdLabelsStillRejectTheOriginalDuplicateIdError() {
        let text = "# A\n\n```text\na\n```\n\n# B\n\n```text\nb\n```"
        let app = anchorApp(enabled: false); let codec = anchorCodec()
        let editing = app.createEditingSession("anchor-duplicates", text, codec); let snapshot = editing.snapshot()
        let typed = snapshot.tree.materializeLegacy(); let a = typed.children[0]; let b = typed.children[2]
        a.setString("number", "7"); b.setString("number", "7")
        var legacyThrew = false
        try { AutoAnchorPostProcessor(anchorConfig()).process(typed) } catch (_: IllegalArgumentException) { legacyThrew = true }
        @Expect(legacyThrew, true)
        let rawA = snapshot.tree.materializeLegacy(nodeId: Some(a.id)); rawA.setString("number", "7")
        let rawB = snapshot.tree.materializeLegacy(nodeId: Some(b.id)); rawB.setString("number", "7")
        let one = snapshot.tree.replacingPayload(a.id, TypedSyntaxPayload(codec, rawA), snapshot.tree.version)
        let two = one.replacingPayload(b.id, TypedSyntaxPayload(codec, rawB), snapshot.tree.version)
        // First publish a valid old projection; the second capture has a cold
        // preceding 7-code-1 and must reject the restored B section collision.
        let original = AutoAnchorExportProjection.capture(one, anchorConfig(), None, [(one.root as RawSyntaxNode).getOrThrow().identity.nodeId])
        var incrementalThrew = false
        try { AutoAnchorExportProjection.capture(two, anchorConfig(), Some(original), [b.id]) }
        catch (_: IllegalArgumentException) { incrementalThrew = true }
        @Expect(incrementalThrew, true)
        snapshot.release(); editing.close()
    }
    @TestCase
    func translatedListAttachmentKeepsOriginalAnchorsAcrossTargetChanges() {
        let text = "- xxx\n:::en\n- yyy\n:::\n  - zzz\n"
        let app = anchorApp(language: "zh")
        let editing = app.createEditingSession("anchor-translated-list", text, anchorCodec())
        let old = editing.snapshot(); let original = old.tree.materializeLegacy()
        expectAnchors(original, app.parse(text).root())
        let coldId = anchorTextIdentity(original, "zzz").getOrThrow()
        let cold = old.tree.raw(coldId).getOrThrow()
        for (target in ["en", "zh", "en", "zh"]) {
            let next = setI18nTargetLanguage(editing, target)
            let actual = next.tree.materializeLegacy()
            expectAnchors(actual, anchorApp(language: target).parse(text).root())
            @Expect(actual.toHtml().contains("data-anchor-id="), true)
            @Expect(refEq(next.tree.raw(coldId).getOrThrow(), cold), true)
            @Expect(refEq((next.tree.root as RawSyntaxNode).getOrThrow(), (old.tree.root as RawSyntaxNode).getOrThrow()), true)
            next.release()
        }
        expectAnchors(old.tree.materializeLegacy(), original)
        old.release(); editing.close()
    }

}
