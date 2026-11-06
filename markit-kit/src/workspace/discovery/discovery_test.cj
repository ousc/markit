package markit_kit.workspace.discovery

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import std.fs.{Path, Directory, remove}
import seajson.{parseJson, jsonField, jsonFieldString, jsonFieldInt, jsonStringLiteral}
import markit_kit.utils.FileHandler
import markit_kit.config.ConfigLoader

private class DiscoveryFixture {
    public let root: String
    public DiscoveryFixture() { root = Directory.createTemp(Path(".")).toString() }
    public func file(relative: String): String { return discoveryResolve(root, relative) }
    public func put(relative: String, content: String): String {
        let path = file(relative); FileHandler.writeFileContent(path, content); return path
    }
    public func close(): Unit { remove(Path(root), recursive: true) }
}
private func fixtureConfig(menu!: String = "markit.md", drafts!: Bool = false,
    route!: String = ".", target!: String = "zh", title!: String = ""): String {
    return "{\"title\":${jsonStringLiteral(title)},\"format\":\"website\",\"i18n\":{\"default\":\"zh\",\"target\":${jsonStringLiteral(target)},\"route_prefix\":${jsonStringLiteral(route)}},\"summary\":[{\"file\":${jsonStringLiteral(menu)},\"showDrafts\":${drafts}}]}"
}
private func projectNamed(projects: Array<DiscoveredProject>, id: String): DiscoveredProject {
    for (project in projects) { if (project.id == id) { return project } }
    throw IllegalArgumentException("Missing fixture project ${id}")
}

@Test
@Tag[WorkspaceDiscovery, WorkspaceEditing]
class WorkspaceDiscoveryTests {
    @TestCase
    func variantsSummaryInputRootsAndHomepageBoundaryKeepOriginalMembership() {
        let fixture = DiscoveryFixture()
        try {
            fixture.put("guide/markit.json", fixtureConfig(menu: "nav/menu.md", route: "content"))
            fixture.put("guide/markit.en.json", fixtureConfig(menu: "nav/menu.md", route: "content", target: "en"))
            fixture.put("guide/content/nav/menu.md", "- [Chapter](../../chapters/chapter%20one.md#part)\n<!-- homepage -->\n- [Hidden](hidden.md)\n")
            let chapter = fixture.put("chapters/chapter one.md", "# Chapter")
            fixture.put("guide/content/hidden.md", "# Hidden")
            fixture.put("guide/content/unlisted.md", "# Unlisted")
            fixture.put("pdf/markit.json", "{\"format\":\"pdf\",\"summary\":[]}")
            fixture.put("target/markit.json", fixtureConfig())
            let projects = WorkspaceDiscovery.discover([fixture.root])
            @Expect(projects.size, 1); let project = projects[0]
            @Expect(project.id, "guide/markit.json"); @Expect(project.variants.size, 2)
            @Expect(project.title, "guide"); @Expect(project.languages.contains("en"), true)
            @Expect(project.languages.contains("zh"), true)
            let owners = WorkspaceDiscovery.owners(projects, chapter)
            @Expect(owners.size, 1); @Expect(owners[0].key, project.key)
            @Expect(WorkspaceDiscovery.owners(projects, fixture.file("guide/content/nav/menu.md")).size, 1)
            @Expect(WorkspaceDiscovery.owners(projects, fixture.file("guide/content/hidden.md")).isEmpty(), true)
            @Expect(WorkspaceDiscovery.owners(projects, fixture.file("guide/content/unlisted.md")).isEmpty(), true)
        } finally { fixture.close() }
    }
    @TestCase
    func distinctRootsKeepLanguagesSeparateAndOverlappingRootsDoNotDuplicateProjects() {
        let fixture = DiscoveryFixture()
        try {
            for (root in ["left", "right"]) {
                fixture.put(root + "/guide/markit.json", fixtureConfig())
                fixture.put(root + "/guide/markit.md", "- [Page](page.md)")
                fixture.put(root + "/guide/page.md", "# Page")
            }
            let leftRoot = fixture.file("left"); let rightRoot = fixture.file("right")
            let projects = WorkspaceDiscovery.discover([leftRoot, rightRoot])
            @Expect(projects.size, 2); @Expect(projects[0].id, projects[1].id)
            @Expect(projects[0].key == projects[1].key, false)
            WorkspaceLanguageState.save(projects[0], "en"); WorkspaceLanguageState.save(projects[1], "zh")
            let rediscovered = WorkspaceDiscovery.discover([leftRoot, rightRoot])
            @Expect(WorkspaceLanguageState.load(rediscovered[0]), Some("en"))
            @Expect(WorkspaceLanguageState.load(rediscovered[1]), Some("zh"))
            let overlapped = WorkspaceDiscovery.discover([fixture.root, leftRoot])
            @Expect(overlapped.size, 2)
            @Expect(WorkspaceDiscovery.owners(overlapped, fixture.file("left/guide/page.md")).size, 1)
        } finally { fixture.close() }
    }
    @TestCase
    func draftCoverageChoosesTheDeepestInputUnlessAnotherSummaryExplicitlyOwnsThePage() {
        let fixture = DiscoveryFixture()
        try {
            fixture.put("markit.json", fixtureConfig(drafts: true))
            fixture.put("markit.md", "# Root")
            fixture.put("nested/markit.json", fixtureConfig(drafts: true))
            fixture.put("nested/markit.md", "# Nested")
            let page = fixture.put("nested/page.md", "# Page")
            let projects = WorkspaceDiscovery.discover([fixture.root])
            let owners = WorkspaceDiscovery.owners(projects, page)
            @Expect(owners.size, 1); @Expect(owners[0].id, "nested/markit.json")
            let rootMenu = fixture.file("markit.md")
            let read = { file: String => if (file == rootMenu) { "- [Explicit](nested/page.md)" } else { FileHandler.readFileContent(file) } }
            let explicit = WorkspaceDiscovery.owners(projects, page, readText: read)
            @Expect(explicit.size, 1); @Expect(explicit[0].id, "markit.json")
        } finally { fixture.close() }
    }
    @TestCase
    func onlyRealSharedSummaryMembershipIsAmbiguousAndDirtyInputsChangeIt() {
        let fixture = DiscoveryFixture()
        try {
            for (name in ["guide", "reference"]) {
                fixture.put(name + "/markit.json", fixtureConfig())
                fixture.put(name + "/markit.md", "- [Shared](../shared.md)")
            }
            let shared = fixture.put("shared.md", "# Shared")
            let projects = WorkspaceDiscovery.discover([fixture.root])
            @Expect(WorkspaceDiscovery.owners(projects, shared).size, 2)
            let referenceMenu = fixture.file("reference/markit.md")
            let readMenu = { file: String => if (file == referenceMenu) { "# no link" } else { FileHandler.readFileContent(file) } }
            let current = WorkspaceDiscovery.owners(projects, shared, readText: readMenu)
            @Expect(current.size, 1); @Expect(current[0].id, "guide/markit.json")
            let guideConfig = fixture.file("guide/markit.json")
            let dirty = fixtureConfig(menu: "new.md")
            fixture.put("guide/new.md", "# No shared link")
            let readConfig = { file: String => if (file == guideConfig) { dirty } else { FileHandler.readFileContent(file) } }
            let rediscovered = WorkspaceDiscovery.discover([fixture.root], readText: readConfig)
            let changed = WorkspaceDiscovery.owners(rediscovered, shared)
            @Expect(changed.size, 1); @Expect(changed[0].id, "reference/markit.json")
            @Expect(WorkspaceDiscovery.owners(projects, fixture.file("not-owned.md")).isEmpty(), true)
        } finally { fixture.close() }
    }
    @TestCase
    func stateMergesOtherProjectsAndMalformedJsonIsNeverOverwritten() {
        let fixture = DiscoveryFixture()
        try {
            fixture.put("guide/markit.json", fixtureConfig()); fixture.put("guide/markit.md", "# Guide")
            fixture.put("reference/markit.json", fixtureConfig()); fixture.put("reference/markit.md", "# Reference")
            let projects = WorkspaceDiscovery.discover([fixture.root]); let guide = projectNamed(projects, "guide/markit.json")
            let reference = projectNamed(projects, "reference/markit.json")
            @Expect(WorkspaceLanguageState.load(guide).isNone(), true)
            WorkspaceLanguageState.save(guide, "en"); WorkspaceLanguageState.save(reference, "zh")
            WorkspaceLanguageState.save(guide, "ja")
            @Expect(WorkspaceLanguageState.load(guide), Some("ja")); @Expect(WorkspaceLanguageState.load(reference), Some("zh"))
            let stateFile = fixture.file(".config/.markit-current-lang.json")
            let state = parseJson(FileHandler.readFileContent(stateFile)); @Expect(jsonFieldInt(state, "version"), Some(1))
            let saved = jsonField(state, "projects").getOrThrow()
            @Expect(jsonFieldString(jsonField(saved, "guide/markit.json").getOrThrow(), "language"), Some("ja"))
            fixture.put(".config/.markit-current-lang.json", "{broken")
            var failed = false
            try { WorkspaceLanguageState.save(guide, "en") } catch (_: Exception) { failed = true }
            @Expect(failed, true); @Expect(FileHandler.readFileContent(stateFile), "{broken")
            @Expect(ConfigLoader.fromContent(fixtureConfig()).summaryExplicit, true)
        } finally { fixture.close() }
    }
    @TestCase
    func knownVariantRefreshUsesOnlyKnownPathsAndMatchesOriginalMetadataWithoutRediscovery() {
        let fixture = DiscoveryFixture()
        try {
            let base = fixture.put("guide/markit.json", fixtureConfig(title: "Original"))
            let en = fixture.put("guide/markit.en.json", fixtureConfig(target: "en"))
            fixture.put("other/markit.json", fixtureConfig(title: "Other"))
            let original = projectNamed(WorkspaceDiscovery.discover([fixture.root]), "guide/markit.json")
            let dirty = fixtureConfig(menu: "nav/menu.md", route: "content", target: "ja", title: "Updated")
            let reads = ArrayList<String>()
            let read = { file: String =>
                reads.add(file)
                if (discoveryPathKey(file) == discoveryPathKey(base)) { dirty }
                else if (discoveryPathKey(file) == discoveryPathKey(en)) { FileHandler.readFileContent(file) }
                else { throw IllegalArgumentException("Refresh read an unrelated configuration") }
            }
            let refreshed = WorkspaceDiscovery.refresh(original, readText: read)
            @Expect(reads.size, 2)
            @Expect(refreshed.key, original.key); @Expect(refreshed.id, original.id)
            @Expect(refreshed.workspaceRoot, original.workspaceRoot); @Expect(refreshed.directory, original.directory)
            @Expect(refreshed.title, "Updated"); @Expect(refreshed.variants.size, 2)
            @Expect(refreshed.configPath, base)
            @Expect(refreshed.variants[0].configPath, base); @Expect(refreshed.variants[1].configPath, en)
            @Expect(refreshed.languages.contains("ja"), true); @Expect(refreshed.languages.contains("en"), true)
            @Expect(refreshed.languages.contains("zh"), true)
            @Expect(refreshed.variants[0].config.i18n.routePrefix, "content")
            @Expect(refreshed.variants[0].config.summary[0].file, "nav/menu.md")
            @Expect(original.title, "Original"); @Expect(original.variants[0].config.i18n.routePrefix, ".")
            // The same existing parser/aggregation is still the original full
            // discovery oracle once the dirty contents become the disk input.
            FileHandler.writeFileContent(base, dirty)
            let fresh = projectNamed(WorkspaceDiscovery.discover([fixture.root]), original.id)
            @Expect(refreshed.title, fresh.title); @Expect(refreshed.configPath, fresh.configPath)
            @Expect(refreshed.languages.size, fresh.languages.size)
            for (at in 0..fresh.languages.size) { @Expect(refreshed.languages[at], fresh.languages[at]) }
            for (at in 0..fresh.variants.size) {
                @Expect(refreshed.variants[at].configPath, fresh.variants[at].configPath)
                @Expect(refreshed.variants[at].config.i18n.target, fresh.variants[at].config.i18n.target)
                @Expect(refreshed.variants[at].config.i18n.routePrefix, fresh.variants[at].config.i18n.routePrefix)
            }
            fixture.put("guide/markit.fr.json", fixtureConfig(target: "fr"))
            reads.clear()
            let stillKnown = WorkspaceDiscovery.refresh(refreshed, readText: read)
            @Expect(reads.size, 2); @Expect(stillKnown.variants.size, 2)
            let discovered = projectNamed(WorkspaceDiscovery.discover([fixture.root]), original.id)
            @Expect(discovered.variants.size, 3); @Expect(discovered.languages.contains("fr"), true)
            var rejected = false
            try {
                WorkspaceDiscovery.refresh(refreshed, readText: { _: String => "{\"format\":\"pdf\",\"summary\":[]}" })
            } catch (_: IllegalArgumentException) { rejected = true }
            @Expect(rejected, true); @Expect(refreshed.title, "Updated")
            @Expect(refreshed.variants[0].config.i18n.target, "ja")
        } finally { fixture.close() }
    }

}
