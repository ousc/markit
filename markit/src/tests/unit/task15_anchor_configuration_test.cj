package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.incremental.EditingDocumentSnapshot
import markit.core.nodes.{NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.plugins.anchor.{AutoAnchorConfig, AutoAnchorPlugin, AutoAnchorExportProjection, setAutoAnchorConfiguration}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.heading.*
import markit.plugins.standard.block.list.*
import markit.plugins.standard.block.fenced_code_block.*
import markit.plugins.gfm.block.math_block.*
import markit.plugins.gfm.block.table.*
import markit.plugins.i18n.I18nPlugin
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.block.registerI18nEditingCodecs
import markit.plugins.standard.pilot.StandardEditingPilot

private func configurationAnchors(): AutoAnchorConfig {
    return AutoAnchorConfig(list: true, code: true, math: true, table: true, block: true)
}
private func configurationAnchorApp(config: AutoAnchorConfig, anchorFirst!: Bool = true): Markit {
    let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin(numberingConfig: HeadingNumberingConfig(enabled: true)))
        .use(ListPlugin()).use(FencedCodeBlockPlugin(config: FencedCodeBlockConfig(enableCodehl: false, enableMermaid: false)))
        .use(MathBlockPlugin(config: MathBlockConfig(enableHtmlMathtex: false, enableTypstMathtex: false))).use(TablePlugin())
    if (anchorFirst) { app.use(AutoAnchorPlugin(config: config)) }
    app.use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: "en")))
    if (!anchorFirst) { app.use(AutoAnchorPlugin(config: config)) }
    return app
}
private func configurationAnchorCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    registerListEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec); registerMathBlockEditingCodecs(codec)
    registerTableEditingCodecs(codec); registerI18nEditingCodecs(codec); return codec
}
private func configurationAnchorRoot(snapshot: EditingDocumentSnapshot): RawSyntaxNode {
    return (snapshot.tree.root as RawSyntaxNode).getOrThrow()
}
private func configurationAnchorProjection(snapshot: EditingDocumentSnapshot): AutoAnchorExportProjection {
    return (snapshot.tree.exportProjection("AutoAnchorPlugin").getOrThrow() as AutoAnchorExportProjection).getOrThrow()
}
private func configurationAnchorFresh(snapshot: EditingDocumentSnapshot, config: AutoAnchorConfig,
    source: String, anchorFirst!: Bool = true): Unit {
    let actual = snapshot.tree.materializeLegacy()
    let full = configurationAnchorApp(config, anchorFirst: anchorFirst).parse(source)
    @Expect(actual.toHtml(), full.html()); @Expect(actual.toMarkdown(), full.markdown()); @Expect(actual.toTypst(), full.typst())
}

@Test
@Tag[Task15AnchorConfiguration, WorkspaceEditing]
class Task15AnchorConfigurationTests {
    @TestCase
    func initiallyDisabledActualPostHookCanEnableAndDisableAllFiveOptionsWithoutSourceChanges() {
        let disabled = AutoAnchorConfig()
        let source = "# Title\n\nbody\n\n- item\n\n```text\ncold\n```\n\n$$\nx+1\n$$\n\n| A | B |\n| --- | --- |\n| a | b |\n\noutside"
        let app = configurationAnchorApp(disabled)
        // The default full postprocessor really remains a no-op. In particular
        // registering the future typed hook must not add Heading source attrs.
        let full = app.parse(source)
        @Expect(full.html().contains("data-source-start-byte="), false)
        @Expect(full.root().children[0].int("anchor.sourceStartByte").isNone(), true)
        let session = app.createEditingSession("anchor-configuration-roundtrip", source, configurationAnchorCodec())
        let old = session.snapshot(); let oldRoot = configurationAnchorRoot(old)
        let outside = oldRoot.childAt(oldRoot.childCount - 1); let text = outside.childAt(0)
        let oldText = (text.payload as PersistentTextPayload).getOrThrow()
        let sourceRoot = session.source.current; let oldHtml = old.tree.materializeLegacy().toHtml()
        try {
            StandardEditingPilot.renderChanges(old)
            let enabled = setAutoAnchorConfiguration(session, configurationAnchors())
            try {
                StandardEditingPilot.renderChanges(enabled, previous: Some(old))
                @Expect(configurationAnchorProjection(enabled).metadataUpdates.isEmpty(), false)
                configurationAnchorFresh(enabled, configurationAnchors(), source)
                let enabledHtml = enabled.tree.materializeLegacy().toHtml()
                @Expect(enabledHtml.contains("data-anchor-id="), true)
                @Expect(refEq(oldRoot, configurationAnchorRoot(enabled)), true)
                @Expect(refEq(outside, configurationAnchorRoot(enabled).childAt(oldRoot.childCount - 1)), true)
                let off = setAutoAnchorConfiguration(session, disabled)
                try {
                    StandardEditingPilot.renderChanges(off, previous: Some(enabled))
                    @Expect(configurationAnchorProjection(off).metadataUpdates.isEmpty(), false)
                    configurationAnchorFresh(off, disabled, source)
                    @Expect(off.tree.materializeLegacy().toHtml().contains("data-anchor-id="), false)
                    @Expect(off.tree.materializeLegacy().toHtml().contains("data-source-start-byte="), false)
                    @Expect(session.versions.sourceVersion, 0); @Expect(session.versions.parseVersion, 0)
                    @Expect(refEq((sourceRoot as Object).getOrThrow(), (session.source.current as Object).getOrThrow()), true)
                    @Expect(refEq(oldRoot, configurationAnchorRoot(off)), true)
                    let currentText = configurationAnchorRoot(off).childAt(oldRoot.childCount - 1).childAt(0)
                    @Expect(currentText.identity.nodeId, text.identity.nodeId)
                    @Expect((currentText.payload as PersistentTextPayload).getOrThrow().sharesTextRoot(oldText), true)
                    @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
                    @Expect(enabled.tree.materializeLegacy().toHtml(), enabledHtml)
                } finally { off.release() }
            } finally { enabled.release() }
        } finally { old.release(); session.close() }
    }

    @TestCase
    func laterBodyAndStructuralEditsUseCurrentDocumentOptionsInTheOriginalPostOrder() {
        let initial = AutoAnchorConfig()
        let currentConfig = AutoAnchorConfig(code: true, list: true)
        let source = "# :{Title}:\n\n:{body}:\n\n```text\nfirst\n```\n\n- item\n\noutside"
        let app = configurationAnchorApp(initial, anchorFirst: false)
        let session = app.createEditingSession("anchor-configuration-following-edits", source, configurationAnchorCodec())
        let old = session.snapshot(); let configured = setAutoAnchorConfiguration(session, currentConfig)
        let root = configurationAnchorRoot(configured); let fence = root.childAt(2)
        let outside = root.childAt(root.childCount - 1)
        let oldHtml = old.tree.materializeLegacy().toHtml(); let configuredHtml = configured.tree.materializeLegacy().toHtml()
        try {
            configurationAnchorFresh(configured, currentConfig, source, anchorFirst: false)
            StandardEditingPilot.renderChanges(configured)
            let at = source.indexOf("body").getOrThrow()
            session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "B")])
            let bodyResult = session.flush(); @Expect(bodyResult.reason, ""); @Expect(bodyResult.committed, true)
            let body = session.snapshot(); let bodySource = source[..at] + "B" + source[at + 1..]
            try {
                StandardEditingPilot.renderChanges(body, previous: Some(configured))
                configurationAnchorFresh(body, currentConfig, bodySource, anchorFirst: false)
                @Expect(refEq(fence, configurationAnchorRoot(body).childAt(2)), true)
                @Expect(refEq(outside, configurationAnchorRoot(body).childAt(root.childCount - 1)), true)
                let insertAt = source.indexOf("```text").getOrThrow()
                let inserted = "```text\nnew\n```\n\n"
                session.applyEdits(1, [EditingTextEdit(EditingRange(insertAt, insertAt), inserted)])
                let structural = session.flush(); @Expect(structural.reason, ""); @Expect(structural.committed, true)
                let next = session.snapshot()
                try {
                    StandardEditingPilot.renderChanges(next, previous: Some(body))
                    let nextSource = bodySource[..insertAt] + inserted + bodySource[insertAt..]
                    configurationAnchorFresh(next, currentConfig, nextSource, anchorFirst: false)
                    @Expect(next.tree.materializeLegacy().toHtml().contains("data-anchor-id=\"1-code-2\""), true)
                    @Expect(refEq(outside, configurationAnchorRoot(next).childAt(root.childCount)), true)
                    @Expect(session.versions.sourceVersion, 2); @Expect(session.versions.parseVersion, 2)
                    @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
                    @Expect(configured.tree.materializeLegacy().toHtml(), configuredHtml)
                    @Expect(old.tree.materializeLegacy().toHtml().contains("data-anchor-id="), false)
                } finally { next.release() }
            } finally { body.release() }
        } finally { configured.release(); old.release(); session.close() }
    }
}
