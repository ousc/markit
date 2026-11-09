package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import codehl.LanguageAlias
import mathtex.MathRenderer
import mermaid4cj.{MermaidRenderer, MermaidHtmlOptions, MermaidHtmlThemeMode}
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.incremental.EditingDocumentSnapshot
import markit.core.nodes.{NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.heading.*
import markit.plugins.standard.block.fenced_code_block.*
import markit.plugins.standard.pilot.{StandardEditingPilot, StandardPilotResources}
import markit.plugins.gfm.block.math_block.*
import markit.plugins.gfm.inline.inline_math.InlineMathPlugin
import markit.plugins.i18n.{I18nPlugin, setI18nTargetLanguage}
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.block.registerI18nEditingCodecs

private func configurationFence(target!: String = "en", theme!: String = "",
    alias!: String = "cangjie"): FencedCodeBlockConfig {
    return FencedCodeBlockConfig(targetLanguage: target, theme: theme,
        codehlGrammarDirs: ["../codehl/assets/grammars"],
        codehlThemeDirs: ["../codehl/assets/themes"],
        codehlAliases: [LanguageAlias("sample", alias)])
}
private func configurationApp(config: FencedCodeBlockConfig, target!: String = "en"): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(MathBlockPlugin())
        .use(InlineMathPlugin()).use(FencedCodeBlockPlugin(config: config))
        .use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: target)))
}
private func configurationCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    registerFencedCodeBlockEditingCodecs(codec); registerMathBlockEditingCodecs(codec); registerI18nEditingCodecs(codec)
    return codec
}
private func configurationRoot(snapshot: EditingDocumentSnapshot): RawSyntaxNode {
    return (snapshot.tree.root as RawSyntaxNode).getOrThrow()
}
private func configurationPayload(snapshot: EditingDocumentSnapshot, at!: Int64 = 1): FencePayload {
    return (configurationRoot(snapshot).childAt(at).payload as FencePayload).getOrThrow()
}
// Full equality remains the assertion. Only its failure report is bounded, so
// the SDK never attempts a quadratic multiline diff for native SVG/HTML.
private func configurationEqual(actual: String, expected: String, label: String): Unit {
    if (actual != expected) {
        var at: Int64 = 0
        while (at < actual.size && at < expected.size && actual[at] == expected[at]) { at += 1 }
        let start = if (at > 80) { at - 80 } else { 0 }
        let a = if (at + 120 < actual.size) { at + 120 } else { actual.size }
        let b = if (at + 120 < expected.size) { at + 120 } else { expected.size }
        // All fixture text in these bounded slices is ASCII.
        println("${label}: byte ${at}, lengths ${actual.size}/${expected.size}; actual=${actual[start..a]}; expected=${expected[start..b]}")
    }
    @Expect(actual == expected, true)
}
private func configurationFresh(snapshot: EditingDocumentSnapshot, config: FencedCodeBlockConfig,
    text: String, target!: String = "en"): Unit {
    let actual = snapshot.tree.materializeLegacy(); let full = configurationApp(config, target: target).parse(text)
    // Fresh allocation and persistent editing IDs differ after Heading's
    // semantic owner allocation. Give only the fresh Mermaid native writer
    // the actual identity prefix, using its original source and public options.
    // The complete resulting HTML/SVG, including all ID references, is compared.
    let freshRoot = full.root()
    @Expect(actual.children.size, freshRoot.children.size)
    for (at in 0..freshRoot.children.size) {
        if (let diagram: FencedCodeBlockNode <- freshRoot.children[at]) {
            if (config.enableMermaid && diagram.language == "mermaid" && diagram.fileGroups.isEmpty()) {
                let selected = (actual.children[at] as FencedCodeBlockNode).getOrThrow()
                @Expect(selected.language, diagram.language); @Expect(selected.literal, diagram.literal)
                @Expect(selected.sourceSpan.startByte, diagram.sourceSpan.startByte)
                @Expect(selected.sourceSpan.endByte, diagram.sourceSpan.endByte)
                let native = MermaidRenderer().renderMarkitHtml(diagram.literal, options: MermaidHtmlOptions(
                    themeMode: MermaidHtmlThemeMode.Dual, classPrefix: "mk-mermaid", idPrefix: "mk-mermaid-${selected.id}")).html
                @Expect(native.contains("id=\"mk-mermaid-${selected.id}-light\""), true)
                @Expect(native.contains("id=\"mk-mermaid-${selected.id}-dark\""), true)
                diagram.setString("mermaid4cj.html", native)
            }
        }
    }
    configurationEqual(actual.toHtml(), full.html(), "HTML")
    configurationEqual(actual.toMarkdown(), full.markdown(), "Markdown")
    configurationEqual(actual.toTypst(), full.typst(), "Typst")
}
private func configurationInnerText(node: RawSyntaxNode): ?RawSyntaxNode {
    if (node.payload is PersistentTextPayload) { return Some(node) }
    for (at in 0..node.childCount) {
        if (let Some(text) <- configurationInnerText(node.childAt(at))) { return Some(text) }
    }
    return None
}
private func configurationOutside(snapshot: EditingDocumentSnapshot, position: Int64, expectedStart: Int64,
    expectedEnd: Int64, paragraphId: Int64, oldText: RawSyntaxNode, source: String): Unit {
    let paragraph = configurationRoot(snapshot).childAt(position)
    @Expect(paragraph.identity.nodeId, paragraphId)
    let span = snapshot.tree.resolvedSpan(paragraph).getOrThrow()
    @Expect(span.startByte, expectedStart); @Expect(span.endByte, expectedEnd)
    @Expect(source[span.startByte..span.endByte], ":{outside}:")
    let payload = (paragraph.payload as ParagraphPayload).getOrThrow()
    @Expect(payload.view.sliceBytes(0, payload.contentEnd), ":{outside}:")
    @Expect(payload.materializeShallow().rawContent(), ":{outside}:")
    @Expect(payload.source.sliceBytes(payload.span.startByte, payload.span.endByte), ":{outside}:")
    let text = configurationInnerText(paragraph).getOrThrow()
    @Expect(text.identity.nodeId, oldText.identity.nodeId)
    @Expect((text.payload as PersistentTextPayload).getOrThrow().sharesTextRoot(
        (oldText.payload as PersistentTextPayload).getOrThrow()), true)
    let textSpan = snapshot.tree.resolvedSpan(text).getOrThrow()
    @Expect(textSpan.startByte, expectedStart + 2); @Expect(textSpan.endByte, expectedEnd - 2)
    @Expect(source[textSpan.startByte..textSpan.endByte], "outside")
}

@Test
@Tag[Task15FenceConfiguration, WorkspaceEditing]
class Task15FenceConfigurationTests {
    @TestCase
    func actualTargetRoundTripUsesTypedConfigurationWithoutSourceOrTokenWork() {
        let initial = configurationFence()
        let source = "# :{Title}:\n\n```sample [1:zh,2:en]\nlet first = 1\nlet second = 2\n```\n\n:{outside}:"
        let session = configurationApp(initial).createEditingSession("fence-configuration-target", source, configurationCodec())
        let resources = StandardPilotResources(); let old = session.snapshot(); var previous = session.snapshot()
        let sourceRoot = session.source.current; let oldRoot = configurationRoot(old); let oldFence = oldRoot.childAt(1)
        let body = configurationPayload(old).text; let outside = oldRoot.childAt(2)
        try {
            StandardEditingPilot.renderChanges(previous, resources: Some(resources))
            let oldHtml = old.tree.materializeLegacy().toHtml()
            for (target in ["zh", "en"]) {
                let language = setI18nTargetLanguage(session, target); language.release()
                let config = configurationFence(target: target)
                let current = setFencedCodeConfiguration(session, config)
                StandardEditingPilot.renderChanges(current, previous: Some(previous), resources: Some(resources))
                @Expect(resources.lastTokenizeCalls, 0); @Expect(resources.lastLineWriterCalls, 0)
                @Expect(session.versions.sourceVersion, 0); @Expect(session.versions.parseVersion, 0)
                @Expect(refEq((sourceRoot as Object).getOrThrow(), (session.source.current as Object).getOrThrow()), true)
                @Expect(configurationRoot(current).childAt(1).identity.nodeId, oldFence.identity.nodeId)
                @Expect(configurationPayload(current).text.sharesTextRoot(body), true)
                @Expect(refEq(outside, configurationRoot(current).childAt(2)), true)
                @Expect(configurationPayload(current).config.targetLanguage, target)
                configurationFresh(current, config, source, target: target)
                configurationEqual(old.tree.materializeLegacy().toHtml(), oldHtml, "old target")
                previous.release(); previous = current
            }
        } finally { previous.release(); old.release(); resources.close(); session.close() }
    }

    @TestCase
    func realStyleAndAliasChangesUseTheActualWriterAndKeepUnrelatedNativeResourcesCold() {
        let source = "# Title\n\n```sample\nlet first = 1\nlet second = 2\n```\n\n$$\nx+159841\n$$\n\n```mermaid\nflowchart LR\nA[cfg-159842]-->B\n```\n\noutside"
        let initial = configurationFence()
        let session = configurationApp(initial).createEditingSession("fence-configuration-style-alias", source, configurationCodec())
        let resources = StandardPilotResources(); let old = session.snapshot()
        let sourceRoot = session.source.current; let root = configurationRoot(old)
        let math = root.childAt(2); let mermaid = root.childAt(3); let outside = root.childAt(4)
        try {
            StandardEditingPilot.renderChanges(old, resources: Some(resources))
            let oldHtml = old.tree.materializeLegacy().toHtml()
            let warmMath = MathRenderer.sharedCacheStats(); let warmMermaid = MermaidRenderer.sharedCacheStats()
            let styleConfig = configurationFence(theme: "dark-plus")
            let styled = setFencedCodeConfiguration(session, styleConfig)
            try {
                StandardEditingPilot.renderChanges(styled, previous: Some(old), resources: Some(resources))
                @Expect(resources.lastTokenizeCalls, 0); @Expect(resources.lastLineWriterCalls, 2)
                @Expect(MathRenderer.sharedCacheStats().parseCalls, warmMath.parseCalls)
                @Expect(MathRenderer.sharedCacheStats().writerCalls, warmMath.writerCalls)
                @Expect(MermaidRenderer.sharedCacheStats().parseCalls, warmMermaid.parseCalls)
                @Expect(MermaidRenderer.sharedCacheStats().layoutCalls, warmMermaid.layoutCalls)
                @Expect(MermaidRenderer.sharedCacheStats().writerCalls, warmMermaid.writerCalls)
                @Expect(refEq(math, configurationRoot(styled).childAt(2)), true)
                @Expect(configurationRoot(styled).childAt(3).identity.nodeId, mermaid.identity.nodeId)
                @Expect((configurationRoot(styled).childAt(3).payload as FencePayload).getOrThrow().text.sharesTextRoot(
                    (mermaid.payload as FencePayload).getOrThrow().text), true)
                configurationFresh(styled, styleConfig, source)
                let styledHtml = styled.tree.materializeLegacy().toHtml()
                let aliases = [LanguageAlias("sample", "toml")]
                let callerConfig = FencedCodeBlockConfig(theme: "dark-plus", targetLanguage: "en",
                    codehlGrammarDirs: initial.codehlGrammarDirs, codehlThemeDirs: initial.codehlThemeDirs, codehlAliases: aliases)
                let nextConfig = configurationFence(theme: "dark-plus", alias: "toml")
                let beforeMath = MathRenderer.sharedCacheStats(); let beforeMermaid = MermaidRenderer.sharedCacheStats()
                let changed = setFencedCodeConfiguration(session, callerConfig)
                // The accepted immutable fact must not alias caller containers.
                aliases[0] = LanguageAlias("sample", "cangjie")
                try {
                    StandardEditingPilot.renderChanges(changed, previous: Some(styled), resources: Some(resources))
                    @Expect(resources.lastTokenizeCalls, 2); @Expect(resources.lastLineWriterCalls, 2)
                    @Expect(configurationPayload(changed).config.codehlAliases[0].language, "toml")
                    @Expect(configurationPayload(styled).config.codehlAliases[0].language, "cangjie")
                    @Expect(configurationPayload(old).config.theme, "")
                    @Expect(session.versions.sourceVersion, 0); @Expect(session.versions.parseVersion, 0)
                    @Expect(refEq((sourceRoot as Object).getOrThrow(), (session.source.current as Object).getOrThrow()), true)
                    @Expect(refEq(outside, configurationRoot(changed).childAt(4)), true)
                    @Expect(MathRenderer.sharedCacheStats().parseCalls, beforeMath.parseCalls)
                    @Expect(MathRenderer.sharedCacheStats().writerCalls, beforeMath.writerCalls)
                    @Expect(MermaidRenderer.sharedCacheStats().parseCalls, beforeMermaid.parseCalls)
                    @Expect(MermaidRenderer.sharedCacheStats().layoutCalls, beforeMermaid.layoutCalls)
                    @Expect(MermaidRenderer.sharedCacheStats().writerCalls, beforeMermaid.writerCalls)
                    configurationFresh(changed, nextConfig, source)
                    configurationEqual(styled.tree.materializeLegacy().toHtml(), styledHtml, "old style")
                    configurationEqual(old.tree.materializeLegacy().toHtml(), oldHtml, "old grammar")
                } finally { changed.release() }
            } finally { styled.release() }
        } finally { old.release(); resources.close(); session.close() }
    }

    @TestCase
    func laterStructuralFenceInsertionAndRestorationUseThePublishedConfiguration() {
        let source = "# Title\n\n```sample [1:zh,2:en]\nlet first = 1\nlet second = 2\n```\n\n:{outside}:"
        let session = configurationApp(configurationFence()).createEditingSession("fence-configuration-structural", source, configurationCodec())
        let old = session.snapshot(); let resources = StandardPilotResources()
        let language = setI18nTargetLanguage(session, "zh"); language.release()
        let config = configurationFence(target: "zh", theme: "dark-plus", alias: "toml")
        let configured = setFencedCodeConfiguration(session, config)
        let root = configurationRoot(configured); let cold = root.childAt(1); let outside = root.childAt(2)
        let outsideText = configurationInnerText(outside).getOrThrow()
        try {
            @Expect(session.versions.sourceVersion, 0)
            StandardEditingPilot.renderChanges(configured, resources: Some(resources))
            let configuredHtml = configured.tree.materializeLegacy().toHtml()
            let at = source.indexOf(":{outside}:").getOrThrow()
            let inserted = "```sample [1:zh,2:en]\nlet extra = 3\nlet common = 4\n```\n\n"
            @Expect(at, 65); @Expect(inserted.size, 56)
            configurationOutside(configured, 2, 65, 76, outside.identity.nodeId, outsideText, source)
            session.applyEdits(0, [EditingTextEdit(EditingRange(at, at), inserted)])
            let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
            let added = session.snapshot()
            try {
                StandardEditingPilot.renderChanges(added, previous: Some(configured), resources: Some(resources))
                @Expect(configurationPayload(added, at: 2).config.targetLanguage, "zh")
                @Expect(configurationPayload(added, at: 2).config.theme, "dark-plus")
                @Expect(configurationPayload(added, at: 2).config.codehlAliases[0].language, "toml")
                @Expect(configurationRoot(added).childAt(1).identity.nodeId, cold.identity.nodeId)
                @Expect(configurationPayload(added).text.sharesTextRoot(configurationPayload(configured).text), true)
                let addedSource = source[..at] + inserted + source[at..]
                // This boundary wrapper must move its Before start anchor;
                // semantic identity and its unchanged inner text remain shared.
                configurationOutside(added, 3, 121, 132, outside.identity.nodeId, outsideText, addedSource)
                configurationFresh(added, config, addedSource, target: "zh")
                session.applyEdits(1, [EditingTextEdit(EditingRange(at, at + inserted.size), "")])
                let restored = session.flush(); @Expect(restored.reason, ""); @Expect(restored.committed, true)
                let current = session.snapshot()
                try {
                    StandardEditingPilot.renderChanges(current, previous: Some(added), resources: Some(resources))
                    @Expect(configurationPayload(current).config.targetLanguage, "zh")
                    @Expect(configurationPayload(current).config.theme, "dark-plus")
                    @Expect(configurationPayload(current).config.codehlAliases[0].language, "toml")
                    configurationOutside(current, 2, 65, 76, outside.identity.nodeId, outsideText, source)
                    @Expect(session.versions.sourceVersion, 2); @Expect(session.versions.parseVersion, 2)
                    configurationFresh(current, config, source, target: "zh")
                    configurationEqual(configured.tree.materializeLegacy().toHtml(), configuredHtml, "old configured")
                    configurationOutside(configured, 2, 65, 76, outside.identity.nodeId, outsideText, source)
                    configurationOutside(old, 2, 65, 76, outside.identity.nodeId, outsideText, source)
                    configurationFresh(old, configurationFence(), source)
                } finally { current.release() }
            } finally { added.release() }
        } finally { configured.release(); old.release(); resources.close(); session.close() }
    }
}
