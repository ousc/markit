package markit.tests.unit

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.incremental.EditingDocumentSnapshot
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.i18n.{I18nPlugin, I18nExportProjection, setI18nConfiguration}
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.block.registerI18nEditingCodecs

private func i18nConfigurationApp(config: I18nConfig): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(I18nPlugin(config: config))
}
private func i18nConfigurationRoot(snapshot: EditingDocumentSnapshot): RawSyntaxNode {
    return (snapshot.tree.root as RawSyntaxNode).getOrThrow()
}
private func i18nConfigurationFresh(snapshot: EditingDocumentSnapshot, config: I18nConfig, source: String): Unit {
    let expected = i18nConfigurationApp(config).parse(source); let actual = snapshot.tree.materializeLegacy()
    @Expect(actual.toHtml(), expected.html()); @Expect(actual.toMarkdown(), expected.markdown()); @Expect(actual.toTypst(), expected.typst())
    let view = (snapshot.tree.exportProjection("I18nPlugin").getOrThrow() as I18nExportProjection).getOrThrow()
    @Expect(view.configuration.defaultLanguage, config.defaultLanguage)
    @Expect(view.configuration.targetLanguage, "en")
    @Expect(actual.toHtml().contains("shared"), true); @Expect(actual.toHtml().contains("English"), true)
    @Expect(actual.toHtml().contains("中文"), false)
}

@Test
@Tag[Task15I18nConfiguration, WorkspaceEditing]
class Task15I18nConfigurationTests {
    @TestCase
    func inheritedDefaultRoundTripKeepsUniversalSyntaxAndPersistsThroughHiddenBodyEdits() {
        let en = I18nConfig(defaultLanguage: "en", targetLanguage: "en")
        let zh = I18nConfig(defaultLanguage: "zh", targetLanguage: "en")
        let source = "plain\n\n:::\nshared\n:::\n\n:::en\nEnglish\n:::\n\n:::zh\n中文\n:::"
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerI18nEditingCodecs(codec)
        let session = i18nConfigurationApp(en).createEditingSession("i18n-configuration-default", source, codec)
        let old = session.snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
        let root = i18nConfigurationRoot(old); let universal = root.childAt(1); let sourceRoot = session.source.current
        let retained = ArrayList<EditingDocumentSnapshot>()
        try {
            i18nConfigurationFresh(old, en, source)
            @Expect(oldHtml.contains("plain"), true)
            let translated = setI18nConfiguration(session, zh); retained.add(translated)
            i18nConfigurationFresh(translated, zh, source)
            @Expect(translated.tree.materializeLegacy().toHtml().contains("plain"), false)
            @Expect(refEq(root, i18nConfigurationRoot(translated)), true)
            @Expect(session.versions.sourceVersion, 0); @Expect(session.versions.parseVersion, 0)
            @Expect(refEq((sourceRoot as Object).getOrThrow(), (session.source.current as Object).getOrThrow()), true)
            let english = setI18nConfiguration(session, en); retained.add(english)
            i18nConfigurationFresh(english, en, source)
            @Expect(english.tree.materializeLegacy().toHtml(), oldHtml)
            @Expect(refEq(root, i18nConfigurationRoot(english)), true)
            @Expect(session.versions.sourceVersion, 0); @Expect(session.versions.parseVersion, 0)
            let hidden = setI18nConfiguration(session, zh); retained.add(hidden)
            let hiddenHtml = hidden.tree.materializeLegacy().toHtml()
            session.applyEdits(0, [EditingTextEdit(EditingRange(0, 1), "P")])
            let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
            let edited = session.snapshot(); retained.add(edited)
            let changedSource = "Plain" + source[5..]
            @Expect(session.versions.sourceVersion, 1); @Expect(session.versions.parseVersion, 1)
            @Expect(session.source.current.sliceBytes(0, session.source.current.byteLength), changedSource)
            i18nConfigurationFresh(edited, zh, changedSource)
            @Expect(edited.tree.materializeLegacy().toHtml().contains("Plain"), false)
            @Expect(refEq(universal, i18nConfigurationRoot(edited).childAt(1)), true)
            let restored = setI18nConfiguration(session, en); retained.add(restored)
            i18nConfigurationFresh(restored, en, changedSource)
            @Expect(restored.tree.materializeLegacy().toHtml().contains("Plain"), true)
            @Expect(session.versions.sourceVersion, 1); @Expect(session.versions.parseVersion, 1)
            @Expect(refEq(i18nConfigurationRoot(edited), i18nConfigurationRoot(restored)), true)
            @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
            @Expect(translated.tree.materializeLegacy().toHtml(), hiddenHtml)
            @Expect(hidden.tree.materializeLegacy().toHtml(), hiddenHtml)
            i18nConfigurationFresh(old, en, source)
        } finally { for (snapshot in retained) { snapshot.release() }; old.release(); session.close() }
    }
}
