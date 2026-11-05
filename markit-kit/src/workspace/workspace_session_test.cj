package markit_kit.workspace

import std.unittest.*
import std.unittest.testmacro.*
import std.fs.{Path, Directory, remove}
import seajson.jsonStringLiteral
import markit.core.editing.{EditingTextEdit, EditingRange}
import markit.plugins.standard.inline.link.HeadingInfo
import markit_kit.utils.FileHandler
import markit_kit.workspace.discovery.{DiscoveredProject, WorkspaceDiscovery, WorkspaceLanguageState}

private class SessionFixture {
    public let root: String
    public SessionFixture() { root = Directory.createTemp(Path(".")).toString().replace("\\", "/") }
    public func path(relative: String): String { return root + "/" + relative }
    public func put(relative: String, content: String): String {
        let path = this.path(relative); FileHandler.writeFileContent(path, content); return path
    }
    public func close(): Unit { remove(Path(root), recursive: true) }
}
private func sessionFixtureConfig(title: String): String {
    return "{\"title\":${jsonStringLiteral(title)},\"format\":\"website\",\"codeBlock\":{\"enabled\":false},\"i18n\":{\"default\":\"en\",\"target\":\"en\"},\"heading\":{\"number\":{\"enabled\":true,\"resetFor\":\"always\"}},\"summary\":[{\"file\":\"markit.md\",\"showDrafts\":false}]}"
}
private func sessionProject(session: WorkspaceSession, key: String): DiscoveredProject {
    for (project in session.projects) { if (project.key == key) { return project } }
    throw IllegalArgumentException("Missing configured workspace owner")
}
private func expectSessionFresh(document: WorkspaceDocument, project: DiscoveredProject,
    language: String, source: String): Unit {
    let profile = WorkspaceProfile(project, language, "")
    let oracle = profile.createApp(document.linkBinding.index, document.filePath, [0, 0, 0, 0, 0, 0]).parse(source)
    let view = document.snapshot()
    try {
        let actual = view.tree.materializeLegacy()
        @Expect(actual.toHtml(), oracle.html()); @Expect(actual.toMarkdown(), oracle.markdown()); @Expect(actual.toTypst(), oracle.typst())
    } finally { view.release() }
}
private func rejectedWorkspaceCall(action: () -> Unit): Bool {
    try { action(); return false } catch (_: Exception) { return true }
}

@Test
@Tag[WorkspaceSession, WorkspaceEditing]
class WorkspaceSessionTests {
    @TestCase
    func activeBuffersParseOnceAndWarmEditsKeepColdFilesAndAcceptedCancelledSource() {
        let fixture = SessionFixture()
        fixture.put("guide/markit.json", sessionFixtureConfig("Guide"))
        fixture.put("guide/markit.md", "- [:{A}:](a.md)\n- [:{Target}:](b.md)\n")
        let disk = "# Active\n\n[Target](~)\n\n```text\ncold-code-sentinel\n```\n\nbody"
        let active = fixture.put("guide/a.md", disk)
        let cold = fixture.put("guide/b.md", "# Target\n\ncold contributor")
        let session = WorkspaceSession([fixture.root])
        try {
            let bodyAt = disk.indexOf("body").getOrThrow()
            let supplied = disk[..bodyAt] + "dirty body"
            let opened = session.open(active, text: Some(supplied))
            @Expect(opened.requiresChoice, false); @Expect(opened.candidates.size, 1)
            let document = opened.document.getOrThrow(); let owner = sessionProject(session, opened.projectKey.getOrThrow())
            @Expect(document.sourceVersion, 0); @Expect(document.parseVersion, 0)
            @Expect(session.fileParseCount(active), 1); @Expect(session.fileReadCount(active), 0)
            @Expect(session.fileParseCount(cold), 1)
            expectSessionFresh(document, owner, "en", supplied)
            let old = document.snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
            try {
                @Expect(oldHtml.contains("b.html#target"), true)
                @Expect(session.render(document.documentId).getOrThrow().contains("\"op\":\"initialize\""), true)
                session.resetWorkCounts()
                @Expect(session.change(document.documentId, 0, [EditingTextEdit(EditingRange(bodyAt, bodyAt + 1), "D")]), 1)
                @Expect(session.flush(document.documentId).committed, true)
                let warm = supplied[..bodyAt] + "Dirty body"
                let patch = session.render(document.documentId).getOrThrow()
                @Expect(patch.contains("\"op\":\"initialize\""), false)
                @Expect(patch.contains("cold-code-sentinel"), false)
                @Expect(session.fileReadCount(cold), 0); @Expect(session.fileParseCount(cold), 0)
                @Expect(session.fileReadCount(active), 0); @Expect(session.fileParseCount(active), 0)
                @Expect(document.linkBinding.index.headings("target").size, 1)
                expectSessionFresh(document, owner, "en", warm)
                @Expect(session.change(document.documentId, 1, [EditingTextEdit(EditingRange(bodyAt + 1, bodyAt + 2), "I")]), 2)
                document.cancel()
                @Expect(document.sourceVersion, 2); @Expect(document.parseVersion, 1)
                @Expect(session.render(document.documentId).isNone(), true)
                @Expect(session.change(document.documentId, 2, [EditingTextEdit(EditingRange(bodyAt + 2, bodyAt + 3), "R")]), 3)
                @Expect(session.flush(document.documentId).committed, true)
                @Expect(document.sourceVersion, 3); @Expect(document.parseVersion, 3)
                @Expect(session.render(document.documentId, isCurrent: { => false }).isNone(), true)
                let finalSource = supplied[..bodyAt] + "DIRty body"
                expectSessionFresh(document, owner, "en", finalSource)
                @Expect(session.render(document.documentId).isSome(), true)
                @Expect(session.fileReadCount(cold), 0); @Expect(session.fileParseCount(cold), 0)
                @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
            } finally { old.release() }
        } finally { session.close(); fixture.close() }
    }
    @TestCase
    func onlyRealAmbiguityRequiresAnOwnerAndSelectionsRemainScopedToProjects() {
        let fixture = SessionFixture()
        for (project in ["guide", "reference"]) {
            fixture.put(project + "/markit.json", sessionFixtureConfig(project))
            fixture.put(project + "/markit.md", "- [:{Shared}:](../shared.md)\n")
        }
        let shared = fixture.put("shared.md", "# :{Shared}:\n\n:{body}:")
        let session = WorkspaceSession([fixture.root])
        try {
            let ambiguous = session.open(shared)
            @Expect(ambiguous.requiresChoice, true); @Expect(ambiguous.candidates.size, 2)
            @Expect(ambiguous.document.isNone(), true); @Expect(session.fileParseCount(shared), 0)
            let a = session.open(shared, projectKey: Some(ambiguous.candidates[0].key))
            let b = session.open(shared, projectKey: Some(ambiguous.candidates[1].key))
            @Expect(a.requiresChoice, false); @Expect(b.requiresChoice, false)
            @Expect(a.document.getOrThrow().documentId == b.document.getOrThrow().documentId, false)
            expectSessionFresh(a.document.getOrThrow(), ambiguous.candidates[0], "en", FileHandler.readFileContent(shared))
            expectSessionFresh(b.document.getOrThrow(), ambiguous.candidates[1], "en", FileHandler.readFileContent(shared))
            let again = session.open(shared)
            @Expect(again.requiresChoice, false)
            @Expect(refEq(again.document.getOrThrow(), b.document.getOrThrow()), true)
            @Expect(session.fileParseCount(shared), 2)
            let unlisted = fixture.put("unlisted.md", "# Unlisted")
            let missing = session.open(unlisted)
            @Expect(missing.document.isNone(), true); @Expect(missing.candidates.isEmpty(), true)
            @Expect(missing.requiresChoice, false)
            @Expect(rejectedWorkspaceCall({ => session.open(shared, projectKey: Some("not-an-owner")) }), true)
        } finally { session.close(); fixture.close() }
    }
    @TestCase
    func independentRootLanguageStateIsLoadedWithoutSharingDocumentOrTargetViews() {
        let fixture = SessionFixture()
        for (root in ["left", "right"]) {
            fixture.put(root + "/guide/markit.json", sessionFixtureConfig("Docs"))
            fixture.put(root + "/guide/markit.md", "- [:{Page}:](page.md)\n")
            fixture.put(root + "/guide/page.md", "# :en{English}: :zh{中文}:\n\n:{body}:")
        }
        let roots = [fixture.path("left"), fixture.path("right")]
        let discovered = WorkspaceDiscovery.discover(roots)
        WorkspaceLanguageState.save(discovered[0], "en"); WorkspaceLanguageState.save(discovered[1], "zh")
        let session = WorkspaceSession(roots)
        try {
            let left = session.open(fixture.path("left/guide/page.md")); let right = session.open(fixture.path("right/guide/page.md"))
            let en = left.document.getOrThrow(); let zh = right.document.getOrThrow()
            @Expect(en.documentId == zh.documentId, false)
            @Expect(en.headings.values[0].text.contains("English"), true)
            @Expect(en.headings.values[0].text.contains("中文"), false)
            @Expect(zh.headings.values[0].text.contains("中文"), true)
            @Expect(zh.headings.values[0].text.contains("English"), false)
            let enOld = en.snapshot(); let zhOld = zh.snapshot(); let zhHtml = zhOld.tree.materializeLegacy().toHtml()
            try {
                let source = FileHandler.readFileContent(fixture.path("left/guide/page.md"))
                let at = source.indexOf("body").getOrThrow(); session.resetWorkCounts()
                session.change(en.documentId, 0, [EditingTextEdit(EditingRange(at, at + 1), "B")])
                @Expect(session.flush(en.documentId).committed, true)
                expectSessionFresh(en, sessionProject(session, left.projectKey.getOrThrow()), "en", source[..at] + "Body}:")
                expectSessionFresh(zh, sessionProject(session, right.projectKey.getOrThrow()), "zh", source)
                @Expect(session.fileReadCount(fixture.path("right/guide/page.md")), 0)
                @Expect(session.fileParseCount(fixture.path("right/guide/page.md")), 0)
                @Expect(zhOld.tree.materializeLegacy().toHtml(), zhHtml)
                @Expect(WorkspaceLanguageState.load(discovered[0]), Some("en")); @Expect(WorkspaceLanguageState.load(discovered[1]), Some("zh"))
                @Expect(enOld.tree.materializeLegacy().toHtml().contains("body"), true)
            } finally { enOld.release(); zhOld.release() }
        } finally { session.close(); fixture.close() }
    }
    @TestCase
    func explicitCloseReopenRetainsMetadataWithoutRevivingClosedDocuments() {
        let fixture = SessionFixture()
        fixture.put("guide/markit.json", sessionFixtureConfig("Guide"))
        fixture.put("guide/markit.md", "- [:{A}:](a.md)\n- [:{Target}:](b.md)\n")
        let active = fixture.put("guide/a.md", "# A\n\n[Target](~)")
        let cold = fixture.put("guide/b.md", "# Target\n\ncold")
        let session = WorkspaceSession([fixture.root])
        try {
            let first = session.open(active); let a = first.document.getOrThrow()
            @Expect(a.linkBinding.index.headings("target").size, 1)
            session.resetWorkCounts()
            let openedCold = session.open(cold); let b = openedCold.document.getOrThrow()
            @Expect(session.fileParseCount(cold), 1); @Expect(session.fileReadCount(active), 0)
            @Expect(session.fileParseCount(active), 0)
            let old = b.snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
            try {
                session.closeDocument(b.documentId)
                @Expect(rejectedWorkspaceCall({ => b.snapshot() }), true)
                @Expect(a.linkBinding.index.headings("target").size, 1)
                session.resetWorkCounts()
                let supplied = "# Target\n\nunsaved reopened"
                let reopened = session.open(cold, text: Some(supplied)).document.getOrThrow()
                @Expect(refEq(reopened, b), false); @Expect(reopened.sourceVersion, 0)
                @Expect(session.fileParseCount(cold), 1); @Expect(session.fileReadCount(cold), 0)
                expectSessionFresh(reopened, sessionProject(session, first.projectKey.getOrThrow()), "en", supplied)
                @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
                session.closeProject(first.projectKey.getOrThrow())
                @Expect(rejectedWorkspaceCall({ => reopened.snapshot() }), true)
                @Expect(rejectedWorkspaceCall({ => session.render(reopened.documentId) }), true)
                let fresh = session.open(active).document.getOrThrow()
                @Expect(refEq(fresh, a), false)
                expectSessionFresh(fresh, sessionProject(session, first.projectKey.getOrThrow()), "en", FileHandler.readFileContent(active))
                session.close(); session.close()
                @Expect(rejectedWorkspaceCall({ => session.open(active) }), true)
                @Expect(rejectedWorkspaceCall({ => session.flush(fresh.documentId) }), true)
                @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
            } finally { old.release() }
        } finally { session.close(); fixture.close() }
    }

    @TestCase
    func coldHeadingIndexMatchesOpenPagesAndOnlyOpenPagesRetainSessions() {
        let fixture = SessionFixture()
        fixture.put("markit.json", sessionFixtureConfig("Guide"))
        fixture.put("markit.md", "- [Reader](reader.md)\n- [Target](target.md)\n")
        let readerPath = fixture.put("reader.md", "# Reader\n\n[Duplicate](~)")
        let targetPath = fixture.put("target.md", "# Duplicate\n\nDuplicate\n=========\n\n> ## Quoted\n\n" +
            ":::zh\n# 中文\n:::\n\n```markdown\n# Hidden in a fence\n```\n\n" +
            "# Reserve\n\n# Reserve-2\n\n# Reserve\n\n# !!!")
        let descriptor = WorkspaceDiscovery.discover([fixture.root])[0]
        let project = WorkspaceProject(descriptor, "en", "", { file => FileHandler.readFileContent(file) }, { _ => })
        try {
            let checks: Array<Int64> = [0]
            @Expect(rejectedWorkspaceCall({ =>
                project.openDocument(readerPath, isCurrent: { => checks[0] += 1; checks[0] < 2 })
            }), true)
            @Expect(project.retainedDocuments, 0)
            @Expect(project.index.filePaths().isEmpty(), true)
            let reader = project.openDocument(readerPath)
            @Expect(project.retainedDocuments, 1)
            @Expect(project.index.headings("duplicate").size, 1)
            @Expect(project.index.headings("duplicate-2").size, 1)
            @Expect(project.index.headings("hidden-in-a-fence").isEmpty(), true)
            @Expect(project.index.headings("中文").isEmpty(), true)
            let before = reader.snapshot()
            try { @Expect(before.tree.materializeLegacy().toHtml().contains("target.html#duplicate"), true) }
            finally { before.release() }
            let expected = ["duplicate", "duplicate-2", "quoted", "reserve", "reserve-2", "reserve-3", ""]
            let cold = Array<Array<HeadingInfo>>(expected.size, { at => project.index.headings(expected[at]) })
            @Expect(project.index.headings("").size, 1)
            let target = project.openDocument(targetPath)
            @Expect(project.retainedDocuments, 2)
            let values = target.headings.values
            var matched: Int64 = 0
            for (at in 0..expected.size) {
                let live = values.filter({ value => value.anchorId == expected[at] })
                let indexed = cold[at]
                @Expect(indexed.size, live.size)
                for (i in 0..indexed.size) {
                    @Expect(indexed[i].text, live[i].text)
                    @Expect(indexed[i].level, live[i].level)
                }
                matched += indexed.size
            }
            @Expect(values.size, matched)
            project.closeDocument(target.documentId)
            @Expect(project.retainedDocuments, 1)
            @Expect(project.index.headings("duplicate").size, 1)
            project.closeDocument(reader.documentId)
            @Expect(project.retainedDocuments, 0)
            @Expect(project.index.headings("duplicate").size, 1)
        } finally { project.close(); fixture.close() }
    }

    @TestCase
    func explicitColdFileTextSurvivesLanguageChangeUntilDiskSupersedesIt() {
        let fixture = SessionFixture()
        fixture.put("markit.json", sessionFixtureConfig("Guide"))
        fixture.put("markit.md", "- [:{Reader}:](reader.md)\n- [:{Target}:](target.md)\n")
        let readerPath = fixture.put("reader.md", "# :{Reader}:")
        let targetPath = fixture.put("target.md", "# :{Disk target}:")
        let session = WorkspaceSession([fixture.root])
        try {
            let opened = session.open(readerPath)
            let reader = opened.document.getOrThrow()
            let text = "# :{Editor target}:\n\n:{Only in the supplied input}:"
            session.files([WorkspaceFileEvent(targetPath, 1, text: Some(text))])
            @Expect(reader.linkBinding.index.headings("editor-target").size, 1)
            session.setLanguage(opened.projectKey.getOrThrow(), "zh")
            @Expect(reader.linkBinding.index.headings("editor-target").size, 1)
            @Expect(reader.linkBinding.index.headings("disk-target").isEmpty(), true)
            let target = session.open(targetPath).document.getOrThrow()
            let snapshot = target.snapshot()
            try { @Expect(snapshot.tree.materializeLegacy().toHtml().contains("Only in the supplied input"), true) }
            finally { snapshot.release() }
            session.closeDocument(target.documentId)
            session.files([WorkspaceFileEvent(targetPath, 2)])
            @Expect(reader.linkBinding.index.headings("editor-target").isEmpty(), true)
            @Expect(reader.linkBinding.index.headings("disk-target").size, 1)
        } finally { session.close(); fixture.close() }
    }

    @TestCase
    func hiddenLanguagePageCanBePreviewedWithoutJoiningTheCurrentMenuIndex() {
        let fixture = SessionFixture()
        fixture.put("markit.json", sessionFixtureConfig("Guide"))
        fixture.put("markit.md", "- [:{Reader}:](reader.md)\n- [Target](target.md)\n")
        let readerPath = fixture.put("reader.md", "# :{Reader}:")
        let targetPath = fixture.put("target.md", "# :{Hidden target}:")
        let session = WorkspaceSession([fixture.root])
        try {
            let opened = session.open(readerPath)
            let reader = opened.document.getOrThrow()
            let project = opened.projectKey.getOrThrow()
            @Expect(reader.linkBinding.index.headings("hidden-target").size, 1)
            session.setLanguage(project, "zh")
            @Expect(reader.linkBinding.index.headings("hidden-target").isEmpty(), true)
            let target = session.open(targetPath).document.getOrThrow()
            @Expect(target.headings.values.size, 1)
            @Expect(reader.linkBinding.index.headings("hidden-target").isEmpty(), true)
            session.closeDocument(target.documentId)
            FileHandler.writeFileContent(targetPath, "# :{Updated target}:")
            session.files([WorkspaceFileEvent(targetPath, 1)])
            @Expect(reader.linkBinding.index.headings("updated-target").isEmpty(), true)
            session.setLanguage(project, "en")
            @Expect(reader.linkBinding.index.headings("updated-target").size, 1)
        } finally { session.close(); fixture.close() }
    }
}
