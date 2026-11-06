package markit_kit.workspace

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import std.sync.Barrier
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.plugins.standard.inline.link.{LinkConfig, FileTree}
import markit.plugins.standard.block.paragraph.ParagraphPlugin
import markit.plugins.standard.block.heading.HeadingPlugin
import markit_kit.models.{GlobalContext, RenderConfig, SiteStructure, SummaryConfig, SummaryOptions, SummaryEntry, SummaryMenu, Chapter, Section}

private func legacyTestRenderConfig(label: String): RenderConfig {
    return RenderConfig(
        label, // inputPath
        label, // outputPath
        label, // outputFormat
        false, // codeblockGroupEnabled
        label, // codeBlockTheme
        label, // codeBlockLightTheme
        label, // codeBlockDarkTheme
        false, // codeBlockHighlightEnabled
        [label], // codeBlockGrammarDirs
        [label], // codeBlockThemeDirs
        [], // codeBlockLanguages
        [], // codeBlockAliases
        false, // codeBlockAutoAnchor
        false, // devMode
        false, // enableToc
        label, // themeName
        label, // siteTitle
        None, // i18nConfig
        None, // headingNumberingConfig
        label, // headingResetFor
        false, // chapterNavigation
        label, // chapterPrevText
        label, // chapterNextText
        false, // statisticTotalTexts
        label, // statisticTotalTextsTemplate
        false, // statisticSpentTime
        label, // statisticSpentTimeTemplate
        label, // statisticSecond
        label, // statisticMinute
        label, // gitPrefix
        label, // reposGithub
        label, // reposGitcode
        label, // reposGitee
        label, // reposGitlab
        false, // listMultiLevelOrderedList
        false, // listAutoAnchor
        false, // mathAutoAnchor
        false, // tableThreeLine
        false, // tableAutoAnchor
        false, // blockAutoAnchor
        false, // headingClosable
        false, // pdfTypstUseBundledSyntaxes
        false, // pdfTypstUseBundledTheme
        [label], // pdfTypstSyntaxes
        label, // pdfTypstTheme
        false, // pdfTypstCodeLigatures
        false, // pdfTypstCoverEnabled
        label, // pdfTypstCoverLogo
        label, // pdfTypstCoverTitle
        label, // pdfTypstCoverSubtitle
        [label], // pdfTypstCoverAuthors
        label, // pdfTypstCoverVersion
        label, // pdfTypstCoverOrganization
        label, // pdfTypstCoverSuborganization
        1, // pdfTypstTocMaxLevel
        false, // pdfTypstPageNumberEnabled
        label, // pdfTypstPageNumberPosition
        label, // pdfTypstPageNumberAlign
        [label], // customJsAssets
        [label], // customCssAssets
        false // websiteCodeLigatures
    )
}

private func legacyTestMenu(label: String): SummaryMenu {
    let chapter = Chapter(label, label + ".md", "", false, [], 0)
    let summary = SummaryConfig([Section(label, [chapter])], [chapter], label, label, true)
    return SummaryMenu(SummaryEntry(file: label + ".md", label: label), summary, [label + ".html"])
}
private func legacyTestValues(label: String): WorkspaceContextValues {
    let structure = SiteStructure(); structure.addPage(label + ".md", label, label + ".html")
    let menu = legacyTestMenu(label); let owners = HashMap<String, Int64>(); owners[label + ".html"] = 7
    return WorkspaceContextValues(currentLanguage: label, availableLanguages: [label],
        linkConfig: Some(LinkConfig(fileTree: Some(FileTree([label + ".html"])), currentFilePath: label + ".html")),
        renderConfig: Some(legacyTestRenderConfig(label)), siteStructure: Some(structure),
        summaryConfig: Some(menu.config), summaryOptions: Some(SummaryOptions(entries: [menu.entry])),
        summaryMenus: [menu], summaryPageOwners: owners, baseUrl: Some("https://" + label), parallelJobs: 3,
        assetRoot: label + "/assets", renderOnlyFile: Some(label + ".md"), previewStream: true)
}
private func legacyTestInstall(value: WorkspaceContextValues): Unit {
    GlobalContext.currentLanguage = value.currentLanguage; GlobalContext.availableLanguages = value.availableLanguages
    GlobalContext.linkConfig = value.linkConfig; GlobalContext.renderConfig = value.renderConfig
    GlobalContext.siteStructure = value.siteStructure; GlobalContext.summaryConfig = value.summaryConfig
    GlobalContext.summaryOptions = value.summaryOptions; GlobalContext.summaryMenus = value.summaryMenus
    GlobalContext.summaryPageOwners = value.summaryPageOwners; GlobalContext.baseUrl = value.baseUrl
    GlobalContext.parallelJobs = value.parallelJobs; GlobalContext.assetRoot = value.assetRoot
    GlobalContext.renderOnlyFile = value.renderOnlyFile; GlobalContext.previewStream = value.previewStream
}
private func withLegacyTestGlobals(action: () -> Unit): Unit {
    let previous = WorkspaceLegacyContext.capture()
    let languages = GlobalContext.availableLanguages; let menus = GlobalContext.summaryMenus; let owners = GlobalContext.summaryPageOwners
    try { action() } finally {
        legacyTestInstall(previous); GlobalContext.availableLanguages = languages
        GlobalContext.summaryMenus = menus; GlobalContext.summaryPageOwners = owners
    }
}
private func expectLegacyValues(actual: WorkspaceContextValues, expected: WorkspaceContextValues): Unit {
    @Expect(actual.currentLanguage, expected.currentLanguage)
    @Expect(actual.availableLanguages[0], expected.availableLanguages[0])
    @Expect(refEq(actual.linkConfig.getOrThrow(), expected.linkConfig.getOrThrow()), true)
    @Expect(actual.renderConfig.getOrThrow().siteTitle, expected.renderConfig.getOrThrow().siteTitle)
    @Expect(refEq(actual.siteStructure.getOrThrow(), expected.siteStructure.getOrThrow()), true)
    @Expect(actual.summaryConfig.getOrThrow().homepageContent, expected.summaryConfig.getOrThrow().homepageContent)
    @Expect(actual.summaryOptions.getOrThrow().entries[0].label, expected.summaryOptions.getOrThrow().entries[0].label)
    @Expect(actual.summaryMenus[0].entry.label, expected.summaryMenus[0].entry.label)
    @Expect(actual.summaryPageOwners.get(expected.currentLanguage + ".html"), Some(7))
    @Expect(actual.baseUrl, expected.baseUrl); @Expect(actual.parallelJobs, expected.parallelJobs)
    @Expect(actual.assetRoot, expected.assetRoot); @Expect(actual.renderOnlyFile, expected.renderOnlyFile)
    @Expect(actual.previewStream, expected.previewStream)
}

@Test
@Tag[WorkspaceLegacyContext, WorkspaceEditing]
class WorkspaceLegacyContextTests {
    @TestCase
    func allFourteenFieldsAndOriginalContainersRestoreAfterSuccessAndException() {
        withLegacyTestGlobals({ =>
            let outside = legacyTestValues("outside"); legacyTestInstall(outside)
            let languages = GlobalContext.availableLanguages; let menus = GlobalContext.summaryMenus
            let owners = GlobalContext.summaryPageOwners
            let values = legacyTestValues("alpha"); let adapter = WorkspaceLegacyContext(values)
            @Expect(adapter.requiresSerializedLegacyCalls, true)
            let returned = adapter.run({ =>
                expectLegacyValues(WorkspaceLegacyContext.capture(), values)
                GlobalContext.reset(); GlobalContext.renderOnlyFile = Some("changed-by-legacy.md")
                return "legacy-result"
            })
            @Expect(returned, "legacy-result"); expectLegacyValues(WorkspaceLegacyContext.capture(), outside)
            @Expect(refEq(GlobalContext.summaryPageOwners, owners), true)
            languages[0] = "original-array"; @Expect(GlobalContext.availableLanguages[0], "original-array")
            languages[0] = "outside"; menus[0] = legacyTestMenu("original-menu")
            @Expect(GlobalContext.summaryMenus[0].entry.label, "original-menu"); menus[0] = legacyTestMenu("outside")
            var failed = false
            try {
                adapter.run<Unit>({ =>
                    expectLegacyValues(WorkspaceLegacyContext.capture(), values)
                    let installed = GlobalContext.availableLanguages; installed[0] = "action-mutation"
                    GlobalContext.summaryPageOwners["leaked"] = 9
                    GlobalContext.reset(); GlobalContext.renderOnlyFile = Some("exception.md")
                    throw IllegalStateException("legacy-action-failed")
                })
            } catch (e: IllegalStateException) { failed = e.message == "legacy-action-failed" }
            @Expect(failed, true); expectLegacyValues(WorkspaceLegacyContext.capture(), outside)
            @Expect(refEq(GlobalContext.summaryPageOwners, owners), true)
            @Expect(GlobalContext.summaryPageOwners.contains("leaked"), false)
            languages[0] = "exception-array"; @Expect(GlobalContext.availableLanguages[0], "exception-array")
            languages[0] = "outside"; menus[0] = legacyTestMenu("exception-menu")
            @Expect(GlobalContext.summaryMenus[0].entry.label, "exception-menu")
        })
    }
    @TestCase
    func constructorCaptureAndPublicContainerReadsDoNotAliasProjectValues() {
        withLegacyTestGlobals({ =>
            let languages = ["seed"]; let menus = [legacyTestMenu("seed")]
            let owners = HashMap<String, Int64>(); owners["seed.html"] = 7
            let a = WorkspaceContextValues(currentLanguage: "seed", availableLanguages: languages,
                summaryMenus: menus, summaryPageOwners: owners)
            let b = WorkspaceContextValues(currentLanguage: "seed", availableLanguages: languages,
                summaryMenus: menus, summaryPageOwners: owners)
            languages[0] = "caller"; menus[0] = legacyTestMenu("caller"); owners["seed.html"] = 99
            @Expect(a.availableLanguages[0], "seed"); @Expect(b.summaryMenus[0].entry.label, "seed")
            @Expect(a.summaryPageOwners.get("seed.html"), Some(7))
            let escapedLanguages = a.availableLanguages; escapedLanguages[0] = "read-mutation"
            let escapedMenus = a.summaryMenus; escapedMenus[0] = legacyTestMenu("read-mutation")
            let escapedOwners = a.summaryPageOwners; escapedOwners["seed.html"] = 100
            @Expect(a.availableLanguages[0], "seed"); @Expect(a.summaryMenus[0].entry.label, "seed")
            @Expect(a.summaryPageOwners.get("seed.html"), Some(7))
            let captured = WorkspaceLegacyContext(a).run({ =>
                let saved = WorkspaceLegacyContext.capture()
                let installed = GlobalContext.availableLanguages; installed[0] = "action"
                let installedMenus = GlobalContext.summaryMenus; installedMenus[0] = legacyTestMenu("action")
                GlobalContext.summaryPageOwners["seed.html"] = 200
                return saved
            })
            @Expect(captured.availableLanguages[0], "seed"); @Expect(captured.summaryMenus[0].entry.label, "seed")
            @Expect(captured.summaryPageOwners.get("seed.html"), Some(7))
            @Expect(a.availableLanguages[0], "seed"); @Expect(b.summaryPageOwners.get("seed.html"), Some(7))
        })
    }
    @TestCase
    func twoLegacyProjectsSerializeWhileNormalDocumentEditingRemainsIndependent() {
        withLegacyTestGlobals({ =>
            let outside = legacyTestValues("outside"); legacyTestInstall(outside)
            let a = legacyTestValues("alpha"); let b = legacyTestValues("beta")
            let alpha = WorkspaceLegacyContext(a); let beta = WorkspaceLegacyContext(b)
            let index = WorkspaceProjectIndex(["page.html"])
            let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin())
            let document = WorkspaceDocument("normal", "page.html", "body", app, index)
            let entered = Barrier(2); let release = Barrier(2); let attempted = Barrier(2)
            let first = spawn { alpha.run({ =>
                entered.wait(timeout: 5 * Duration.second); release.wait(timeout: 5 * Duration.second)
                return WorkspaceLegacyContext.capture()
            }) }
            entered.wait(timeout: 5 * Duration.second)
            let second = spawn {
                attempted.wait(timeout: 5 * Duration.second)
                beta.run({ => WorkspaceLegacyContext.capture() })
            }
            attempted.wait(timeout: 5 * Duration.second)
            try {
                var blocked = false
                try { second.get(50 * Duration.millisecond) } catch (_: TimeoutException) { blocked = true }
                @Expect(blocked, true)
                let normal = spawn {
                    document.change(0, [EditingTextEdit(EditingRange(0, 1), "B")])
                    let flushed = document.flush()
                    if (!flushed.committed) { throw IllegalStateException("Normal edit failed while legacy gate was held") }
                    let view = document.snapshot()
                    try { return view.tree.materializeLegacy().toHtml() } finally { view.release() }
                }
                @Expect(normal.get(5 * Duration.second), Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).parse("Body").html())
                @Expect(GlobalContext.currentLanguage, "alpha")
            } finally {
                release.wait(timeout: 5 * Duration.second)
                let seenA = first.get(5 * Duration.second); let seenB = second.get(5 * Duration.second)
                expectLegacyValues(seenA, a); expectLegacyValues(seenB, b); document.close()
            }
            expectLegacyValues(WorkspaceLegacyContext.capture(), outside)
        })
    }
}
