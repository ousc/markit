package markit_kit.workspace

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList
import std.fs.{Path, Directory, remove, exists}
import std.env.getWorkingDirectory
import seajson.jsonStringLiteral
import markit.core.editing.{EditingTextEdit, EditingRange}
import markit.core.nodes.RawSyntaxNode
import markit_kit.utils.FileHandler
import markit_kit.workspace.discovery.{DiscoveredProject, WorkspaceLanguageState}

private class ConfigurationFixture {
    public let root: String
    public let assets: String
    public ConfigurationFixture() {
        let cwd = getWorkingDirectory()
        root = Directory.createTemp(Path(".")).toString().replace("\\", "/")
        let candidate = cwd.join("codehl/assets")
        assets = (if (exists(candidate.join("grammars"))) { candidate } else { cwd.parent.join("codehl/assets") }).normalize().toString()
    }
    public func path(value: String): String { return root + "/" + value }
    public func put(value: String, text: String): String { let file = path(value); FileHandler.writeFileContent(file, text); return file }
    public func config(title!: String = "Guide", theme!: String = "light-plus", alias!: String = "cangjie",
        route!: String = "", summary!: String = "markit.md", drafts!: Bool = false, closable!: Bool = true): String {
        let grammar = jsonStringLiteral(Path(assets).join("grammars").toString())
        let styles = jsonStringLiteral(Path(assets).join("themes").toString())
        return "{\"title\":${jsonStringLiteral(title)},\"format\":\"website\",\"codeBlock\":{\"enabled\":true,\"grammarDirs\":[${grammar}],\"themeDirs\":[${styles}],\"lightTheme\":${jsonStringLiteral(theme)},\"darkTheme\":\"dark-plus\",\"aliases\":{\"sample\":${jsonStringLiteral(alias)}}},\"i18n\":{\"default\":\"en\",\"target\":\"en\",\"route_prefix\":${jsonStringLiteral(route)}},\"heading\":{\"closable\":${closable},\"number\":{\"enabled\":true,\"resetFor\":\"never\"}},\"summary\":[{\"file\":${jsonStringLiteral(summary)},\"showDrafts\":${drafts}}]}"
    }
    public func close(): Unit { remove(Path(root), recursive: true) }
}
private func configurationProject(session: WorkspaceSession, path: String): DiscoveredProject {
    for (project in session.projects) { if (WorkspacePaths.key(project.configPath) == WorkspacePaths.key(path)) { return project } }
    throw IllegalArgumentException("Missing configured project")
}
private func expectConfigurationFresh(session: WorkspaceSession, key: String, document: WorkspaceDocument,
    source: String, initial: Array<Int64>): Unit {
    var selected: ?DiscoveredProject = None
    for (project in session.projects) { if (project.key == key) { selected = Some(project); break } }
    let profile = WorkspaceProfile(selected.getOrThrow(), session.projectLanguage(key), "")
    let expected = profile.createApp(document.linkBinding.index, document.filePath, initial).parse(source)
    let snapshot = document.snapshot()
    try {
        let actual = snapshot.tree.materializeLegacy()
        @Expect(actual.toHtml(), expected.html()); @Expect(actual.toMarkdown(), expected.markdown()); @Expect(actual.toTypst(), expected.typst())
    } finally { snapshot.release() }
}

@Test
@Tag[WorkspaceConfiguration, WorkspaceEditing]
class WorkspaceConfigurationTests {
    @TestCase
    func projectLanguageThemeAndAliasKeepAcceptedSyntaxColdProjectsAndStoredProjectLanguages() {
        let fixture = ConfigurationFixture()
        let guideConfig = fixture.put("guide/markit.json", fixture.config())
        let otherConfig = fixture.put("reference/markit.json", fixture.config(title: "Reference"))
        fixture.put("guide/markit.md", "- [:{Page}:](page.md)\n- [:{Tail}:](tail.md)\n")
        fixture.put("reference/markit.md", "- [:{Other}:](other.md)\n")
        let source = ":::en\n# English\n:::\n\n:::zh\n# 中文\n# 第二\n:::\n\n```sample [1:zh,2:en]\nlet first = 1\nlet second = 2\n```\n\n:{outside}:"
        let tailSource = "# :{Tail}:\n\n```sample [1:zh,2:en]\nlet tail_first = 1\nlet tail_second = 2\n```\n\n:{cold tail}:"
        let path = fixture.put("guide/page.md", source); let tailPath = fixture.put("guide/tail.md", tailSource)
        let otherPath = fixture.put("reference/other.md", "# :{Other}:\n\n:{other body}:")
        let session = WorkspaceSession([fixture.root])
        try {
            let guide = configurationProject(session, guideConfig); let other = configurationProject(session, otherConfig)
            session.setLanguage(other.key, "en")
            @Expect(session.projectLanguage(other.key), "en"); @Expect(session.fileParseCount(otherPath), 0)
            let page = session.open(path).document.getOrThrow(); let tail = session.open(tailPath).document.getOrThrow()
            let cold = session.open(otherPath).document.getOrThrow()
            let old = page.snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
            let coldBefore = cold.snapshot(); let coldRoot = (coldBefore.tree.root as RawSyntaxNode).getOrThrow(); let coldEpoch = cold.contextVersion
            try {
                session.render(page.documentId); session.render(tail.documentId); session.render(cold.documentId)
                let defaultSource = page.session.source; let defaultEpoch = page.contextVersion
                session.resetWorkCounts(); session.setLanguage(guide.key, "en")
                @Expect(WorkspaceLanguageState.load(guide), Some("en")); @Expect(WorkspaceLanguageState.load(other), Some("en"))
                @Expect(refEq(page.session.source, defaultSource), true)
                @Expect(page.sourceVersion, 0); @Expect(page.parseVersion, 0); @Expect(page.contextVersion, defaultEpoch)
                @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
                for (file in [path, tailPath, otherPath, fixture.path("guide/markit.md"), fixture.path("reference/markit.md")]) {
                    @Expect(session.fileReadCount(file), 0); @Expect(session.fileParseCount(file), 0)
                }
                session.resetWorkCounts(); session.setLanguage(guide.key, "zh")
                @Expect(session.projectLanguage(guide.key), "zh"); @Expect(session.projectLanguage(other.key), "en")
                @Expect(WorkspaceLanguageState.load(guide), Some("zh")); @Expect(WorkspaceLanguageState.load(other), Some("en"))
                @Expect(page.sourceVersion, 0); @Expect(tail.sourceVersion, 0)
                session.render(page.documentId); session.render(tail.documentId)
                @Expect(page.lastCodeTokenizeCalls, 0); @Expect(page.lastCodeLineWriterCalls, 0)
                @Expect(tail.lastCodeTokenizeCalls, 0); @Expect(tail.lastCodeLineWriterCalls, 0)
                expectConfigurationFresh(session, guide.key, page, source, [0, 0, 0, 0, 0, 0])
                expectConfigurationFresh(session, guide.key, tail, tailSource, [2, 0, 0, 0, 0, 0])
                @Expect(cold.contextVersion, coldEpoch)
                let coldAfter = cold.snapshot(); @Expect(refEq((coldAfter.tree.root as RawSyntaxNode).getOrThrow(), coldRoot), true); coldAfter.release()
                @Expect(session.fileReadCount(otherPath), 0); @Expect(session.fileParseCount(otherPath), 0)
                let styled = fixture.config(theme: "dark-plus")
                session.config(guide.key, guideConfig, styled); session.render(page.documentId); session.render(tail.documentId)
                @Expect(page.lastCodeTokenizeCalls, 0); @Expect(page.lastCodeLineWriterCalls, 2)
                expectConfigurationFresh(session, guide.key, page, source, [0, 0, 0, 0, 0, 0])
                let aliased = fixture.config(theme: "dark-plus", alias: "json")
                session.config(guide.key, guideConfig, aliased); session.render(page.documentId); session.render(tail.documentId)
                @Expect(page.lastCodeTokenizeCalls, 2); @Expect(page.lastCodeLineWriterCalls, 2)
                expectConfigurationFresh(session, guide.key, page, source, [0, 0, 0, 0, 0, 0])
                let beforeUnrelated = page.snapshot(); let beforeRoot = (beforeUnrelated.tree.root as RawSyntaxNode).getOrThrow()
                session.config(guide.key, guideConfig, fixture.config(title: "Renamed title", theme: "dark-plus", alias: "json"))
                let afterUnrelated = page.snapshot(); @Expect(refEq((afterUnrelated.tree.root as RawSyntaxNode).getOrThrow(), beforeRoot), true)
                beforeUnrelated.release(); afterUnrelated.release()
                let at = source.indexOf("outside").getOrThrow()
                session.change(page.documentId, 0, [EditingTextEdit(EditingRange(at, at + 1), "O")])
                var refused = false
                try { session.setLanguage(guide.key, "en") } catch (_: IllegalArgumentException) { refused = true }
                @Expect(refused, true); @Expect(page.sourceVersion, 1); @Expect(page.parseVersion, 0)
                @Expect(session.projectLanguage(guide.key), "zh"); @Expect(WorkspaceLanguageState.load(guide), Some("zh"))
                @Expect(session.flush(page.documentId).committed, true)
                @Expect(session.render(page.documentId).getOrThrow().contains("\"op\":\"initialize\""), false)
                @Expect(page.lastCodeTokenizeCalls, 0); @Expect(page.lastCodeLineWriterCalls, 0)
                expectConfigurationFresh(session, guide.key, page, source[..at] + "Outside}:", [0, 0, 0, 0, 0, 0])
                @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
                session.closeProject(guide.key)
                let reopened = session.open(path).document.getOrThrow()
                @Expect(session.projectLanguage(guide.key), "zh"); @Expect(reopened.sourceVersion, 0)
                expectConfigurationFresh(session, guide.key, reopened, source, [0, 0, 0, 0, 0, 0])
                @Expect(session.projectLanguage(other.key), "en"); @Expect(WorkspaceLanguageState.load(other), Some("en"))
            } finally { old.release(); coldBefore.release() }
        } finally { session.close(); fixture.close() }
    }
    @TestCase
    func parentRouteInventoriesOnlyItsWorkspaceAndKnownVariantConfigUsesDirtyContentWithoutWalking() {
        let fixture = ConfigurationFixture()
        // input=fixture root, but ownership is confined to fixture/workspace.
        let config = fixture.put("workspace/guide/markit.json", fixture.config(route: "../..", summary: "workspace/markit.md", drafts: true))
        fixture.put("workspace/markit.md", "- [:{Inside}:](workspace/inside.md)\n- [:{Outside}:](outside/leak.md)\n")
        let inside = fixture.put("workspace/inside.md", "# :{Inside}:\n\n:{body}:")
        let outside = fixture.put("outside/leak.md", "# Leak")
        let session = WorkspaceSession([fixture.path("workspace")])
        try {
            let opened = session.open(inside); @Expect(opened.candidates.size, 1)
            let document = opened.document.getOrThrow(); let project = configurationProject(session, config)
            @Expect(session.fileReadCount(outside), 0); @Expect(session.fileParseCount(outside), 0)
            @Expect(document.linkBinding.index.headings("leak").isEmpty(), true)
            @Expect(document.filePath, "workspace/inside.html")
            let old = document.snapshot(); let original = old.tree.materializeLegacy().toHtml()
            try {
                session.resetWorkCounts()
                session.config(project.key, config, fixture.config(title: "Dirty configured title", route: "../..", summary: "workspace/markit.md", drafts: true))
                @Expect(configurationProject(session, config).title, "Dirty configured title")
                @Expect(session.fileReadCount(inside), 0); @Expect(session.fileParseCount(inside), 0)
                @Expect(session.fileReadCount(outside), 0); @Expect(session.fileParseCount(outside), 0)
                var invalid = false
                try { session.config(project.key, fixture.path("workspace/guide/markit.fr.json"), fixture.config()) } catch (_: IllegalArgumentException) { invalid = true }
                @Expect(invalid, true); @Expect(configurationProject(session, config).title, "Dirty configured title")
                @Expect(old.tree.materializeLegacy().toHtml(), original)
            } finally { old.release() }
        } finally { session.close(); fixture.close() }
    }
    @TestCase
    func closableGrammarRebuildKeepsAcceptedStoreVersionAndOldSnapshotThenResumesWarmEditing() {
        let fixture = ConfigurationFixture()
        let config = fixture.put("guide/markit.json", fixture.config())
        fixture.put("guide/markit.md", "- [:{Page}:](page.md)\n")
        let source = "# :{A}: #\n\n:{body}:\n\n# :{B}:"
        let path = fixture.put("guide/page.md", source)
        let session = WorkspaceSession([fixture.root])
        try {
            let document = session.open(path).document.getOrThrow()
            let project = configurationProject(session, config)
            session.render(document.documentId)
            let at = source.indexOf("body").getOrThrow()
            session.change(document.documentId, 0, [EditingTextEdit(EditingRange(at, at + 1), "B")])
            @Expect(session.flush(document.documentId).committed, true)
            session.render(document.documentId)
            let accepted = source[..at] + "B" + source[at + 1..]
            let store = document.session.source
            let old = document.snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
            try {
                session.resetWorkCounts()
                session.config(project.key, config, fixture.config(closable: false))
                @Expect(refEq(document.session.source, store), true)
                @Expect(document.sourceVersion, 1); @Expect(document.parseVersion, 1)
                @Expect(session.fileParseCount(path), 1)
                expectConfigurationFresh(session, project.key, document, accepted, [0, 0, 0, 0, 0, 0])
                let configured = document.snapshot()
                try { @Expect(configured.tree.materializeLegacy().toHtml().contains("A #"), true) } finally { configured.release() }
                let initialized = session.render(document.documentId).getOrThrow()
                @Expect(initialized.contains("\"op\":\"initialize\""), true)
                @Expect(document.lastRenderWasResync, true)
                @Expect(document.lastResynchronizationReason.contains("heading.closable"), true)
                let nextAt = accepted.indexOf("Body").getOrThrow()
                session.change(document.documentId, 1, [EditingTextEdit(EditingRange(nextAt, nextAt + 1), "b")])
                @Expect(session.flush(document.documentId).committed, true)
                @Expect(session.render(document.documentId).getOrThrow().contains("\"op\":\"initialize\""), false)
                let nextSource = accepted[..nextAt] + "b" + accepted[nextAt + 1..]
                expectConfigurationFresh(session, project.key, document, nextSource, [0, 0, 0, 0, 0, 0])
                session.config(project.key, config, fixture.config(closable: true))
                @Expect(refEq(document.session.source, store), true)
                @Expect(document.sourceVersion, 2); @Expect(document.parseVersion, 2)
                @Expect(session.render(document.documentId).getOrThrow().contains("\"op\":\"initialize\""), true)
                expectConfigurationFresh(session, project.key, document, nextSource, [0, 0, 0, 0, 0, 0])
                @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
            } finally { old.release() }
        } finally { session.close(); fixture.close() }
    }

}
