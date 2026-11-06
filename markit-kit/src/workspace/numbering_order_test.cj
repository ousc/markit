package markit_kit.workspace

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList
import std.fs.{Path, Directory, remove}
import markit.Markit
import markit.core.block.LeafBlockParser
import markit.core.editing.{EditingRange, EditingTextEdit, IncrementalParseRequest}
import markit.core.nodes.{Node, DocumentNode, RawSyntaxNode}
import markit.core.incremental.EditingDocumentSnapshot
import markit.core.plugin.{Plugin, PluginRegistrar}
import markit.core.session.ParseSession
import markit.plugins.standard.block.heading.{HeadingPlugin, HeadingNumberingConfig, HeadingClosableConfig, HeadingExportProjection, headingIndexFor}
import markit.plugins.standard.block.paragraph.ParagraphPlugin
import markit.plugins.standard.block.blockquote.BlockquotePlugin
import markit.plugins.standard.inline.link.LinkConfig
import markit.plugins.i18n.I18nPlugin
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.toc.Toc
import markit_kit.interfaces.Processor
import markit_kit.models.RenderConfig
import markit_kit.scanners.{HeadingStateScanner, ScanResult}
import markit_kit.utils.FileHandler

private class NumberingParserCalls { public var count: Int64 = 0 }
private class NumberingHeadingSpy <: LeafBlockParser {
    public NumberingHeadingSpy(private let actual: LeafBlockParser, private let calls: NumberingParserCalls) {}
    public prop name: String { get() { return actual.name } }
    public prop ownerPlugin: String { get() { return actual.ownerPlugin } }
    public prop priority: Int64 { get() { return actual.priority } }
    public prop startBytes: Array<Byte> { get() { return actual.startBytes } }
    public prop acceptsAnyNonBlank: Bool { get() { return actual.acceptsAnyNonBlank } }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return actual.parseIncremental(request) }
    public func tryParse(session: ParseSession, line: String): ?Node { calls.count += 1; return actual.tryParse(session, line) }
}
private class NumberingHeadingPlugin <: Plugin {
    public NumberingHeadingPlugin(private let config: HeadingNumberingConfig, private let closable: Bool,
        private let calls: NumberingParserCalls) {}
    public prop name: String { get() { return "HeadingPlugin" } }
    public prop version: String { get() { return "workspace-numbering-spy" } }
    public func register(registrar: PluginRegistrar): Unit {
        HeadingPlugin(numberingConfig: config, closableConfig: HeadingClosableConfig(enabled: closable)).register(registrar)
        registrar.leafBlockParsers[0] = NumberingHeadingSpy(registrar.leafBlockParsers[0], calls)
    }
}
private func numberingApp(numbering: HeadingNumberingConfig, initial: Array<Int64>,
    closable: Bool, calls!: ?NumberingParserCalls = None): Markit {
    let config = HeadingNumberingConfig(enabled: numbering.enabled,
        startFrom: (numbering.startFrom[0], numbering.startFrom[1], numbering.startFrom[2], numbering.startFrom[3], numbering.startFrom[4], numbering.startFrom[5]),
        maxDepth: numbering.maxDepth, includeInHtml: numbering.includeInHtml, separator: numbering.separator,
        resetBeforeParse: numbering.resetBeforeParse, initialCounters: Some(initial))
    let app = Markit.empty().use(ParagraphPlugin())
    if (let Some(counter) <- calls) { app.use(NumberingHeadingPlugin(config, closable, counter)) }
    else { app.use(HeadingPlugin(numberingConfig: config, closableConfig: HeadingClosableConfig(enabled: closable))) }
    return app.use(BlockquotePlugin()).use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: "en")))
}
// The real scanner only calls this sink's LinkConfig setter. Any accidental
// invocation of a fake parser/render path fails rather than becoming an oracle.
private class NumberingScannerSink <: Processor {
    public var links: ?LinkConfig = None
    public func process(_: String, _: String, currentPagePath!: String, asDocument!: Bool): (String, DocumentNode) {
        throw IllegalStateException("The original scanner must parse its own source")
    }
    public func wrapHtmlContent(_: String, _: String, _: String): String { throw IllegalStateException("Unexpected scanner renderer") }
    public func getExtension(): String { return "html" }
    public func getType(): String { return "numbering-scan-sink" }
    public func setLinkConfig(config: LinkConfig): Unit { links = Some(config) }
    public func setHeadingInitialState(_: Array<Int64>): Unit { throw IllegalStateException("Unexpected scanner entry mutation") }
}
private func numberingScanConfig(root: String, numbering: HeadingNumberingConfig,
    resetFor: String, closable: Bool): RenderConfig {
    return RenderConfig(
        root, // inputPath
        root + "/output", // outputPath
        "website", // outputFormat
        false, // codeblockGroupEnabled
        "", // codeBlockTheme
        "", // codeBlockLightTheme
        "", // codeBlockDarkTheme
        false, // codeBlockHighlightEnabled
        [], // codeBlockGrammarDirs
        [], // codeBlockThemeDirs
        [], // codeBlockLanguages
        [], // codeBlockAliases
        false, // codeBlockAutoAnchor
        false, // devMode
        false, // enableToc
        "", // themeName
        "", // siteTitle
        Some(I18nConfig(defaultLanguage: "en", targetLanguage: "en")), // i18nConfig
        Some(numbering), // headingNumberingConfig
        resetFor, // headingResetFor
        false, // chapterNavigation
        "", // chapterPrevText
        "", // chapterNextText
        false, // statisticTotalTexts
        "", // statisticTotalTextsTemplate
        false, // statisticSpentTime
        "", // statisticSpentTimeTemplate
        "", // statisticSecond
        "", // statisticMinute
        "", // gitPrefix
        "", // reposGithub
        "", // reposGitcode
        "", // reposGitee
        "", // reposGitlab
        false, // listMultiLevelOrderedList
        false, // listAutoAnchor
        false, // mathAutoAnchor
        false, // tableThreeLine
        false, // tableAutoAnchor
        false, // blockAutoAnchor
        closable, // headingClosable
        false, // pdfTypstUseBundledSyntaxes
        false, // pdfTypstUseBundledTheme
        [], // pdfTypstSyntaxes
        "", // pdfTypstTheme
        false, // pdfTypstCodeLigatures
        false, // pdfTypstCoverEnabled
        "", // pdfTypstCoverLogo
        "", // pdfTypstCoverTitle
        "", // pdfTypstCoverSubtitle
        [], // pdfTypstCoverAuthors
        "", // pdfTypstCoverVersion
        "", // pdfTypstCoverOrganization
        "", // pdfTypstCoverSuborganization
        1, // pdfTypstTocMaxLevel
        false, // pdfTypstPageNumberEnabled
        "", // pdfTypstPageNumberPosition
        "", // pdfTypstPageNumberAlign
        [], // customJsAssets
        [], // customCssAssets
        false // websiteCodeLigatures
    )
}

private class NumberingFixture {
    public let root: String
    public NumberingFixture() { root = Directory.createTemp(Path(".")).toString().replace("\\", "/") }
    public func file(path: String): String { return root + "/" + path.replace(".html", ".md") }
    public func scan(paths: Array<String>, sources: Array<String>, numbering: HeadingNumberingConfig,
        resetFor: String, closable: Bool): ScanResult {
        for (at in 0..paths.size) { FileHandler.writeFileContent(file(paths[at]), sources[at]) }
        let config = numberingScanConfig(root, numbering, resetFor, closable)
        let sink = NumberingScannerSink()
        return WorkspaceLegacyContext(WorkspaceContextValues()).run({ =>
            let result = HeadingStateScanner.scanAndComputeStates(Array<String>(paths.size, { at => file(paths[at]) }), config, sink)
            if (sink.links.isNone()) { throw IllegalStateException("The original scanner did not publish its FileTree") }
            return result
        })
    }
    public func close(): Unit { remove(Path(root), recursive: true) }
}
private func expectNumberingState(actual: Array<Int64>, expected: Array<Int64>): Unit {
    @Expect(actual.size, 6); @Expect(expected.size, 6)
    for (at in 0..6) { @Expect(actual[at], expected[at]) }
}
private func expectNumberingProject(fixture: NumberingFixture, order: WorkspaceNumberingOrder,
    documents: Array<WorkspaceDocument>, paths: Array<String>, sources: Array<String>,
    numbering: HeadingNumberingConfig, resetFor: String, closable!: Bool = false): Unit {
    let scan = fixture.scan(paths, sources, numbering, resetFor, closable)
    for (at in 0..documents.size) {
        let initial = scan.initialStates[fixture.file(paths[at])]
        expectNumberingState(order.input(documents[at].documentId), initial)
        let fresh = numberingApp(numbering, initial, closable).parse(sources[at])
        let view = documents[at].snapshot()
        try {
            let actual = view.tree.materializeLegacy()
            @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
            @Expect(Toc.parse(documents[at].headings).toString(), Toc.parse(fresh.root()).toString())
        } finally { view.release() }
    }
}
private func appendNumberingDocument(order: WorkspaceNumberingOrder, index: WorkspaceProjectIndex,
    id: String, path: String, source: String, numbering: HeadingNumberingConfig, calls: NumberingParserCalls,
    closable!: Bool = false): WorkspaceDocument {
    let initial = order.initialForNext(path)
    let document = WorkspaceDocument(id, path, source, numberingApp(numbering, initial, closable, calls: Some(calls)), index)
    order.append(document, initial); return document
}

@Test
@Tag[WorkspaceNumbering, WorkspaceEditing]
class WorkspaceNumberingOrderTests {
    @TestCase
    func bodyEditsDoNotReparseHeadingsAndInsertionStopsAtARealCrossFileConvergence() {
        let fixture = NumberingFixture(); let numbering = HeadingNumberingConfig(enabled: true)
        let paths = ["a/first.html", "a/second.html", "a/reset.html", "a/cold.html"]
        let sources = ["# A\n\n## A2\n\nbody", "## B\n\nbody", "# Reset\n\nbody", "## Cold\n\nbody"]
        let index = WorkspaceProjectIndex(paths); let order = WorkspaceNumberingOrder(numbering, "never")
        let calls = Array<NumberingParserCalls>(paths.size, { _ => NumberingParserCalls() })
        let documents = Array<WorkspaceDocument>(paths.size, { at => appendNumberingDocument(order, index, paths[at], paths[at], sources[at], numbering, calls[at]) })
        let before = Array<EditingDocumentSnapshot>(documents.size, { at => documents[at].snapshot() })
        let oldHtml = Array<String>(before.size, { at => before[at].tree.materializeLegacy().toHtml() })
        try {
            expectNumberingProject(fixture, order, documents, paths, sources, numbering, "never")
            let counts = Array<Int64>(calls.size, { at => calls[at].count })
            let bodyAt = sources[0].indexOf("body").getOrThrow()
            documents[0].change(0, [EditingTextEdit(EditingRange(bodyAt, bodyAt + 1), "B")])
            @Expect(documents[0].flush().committed, true)
            sources[0] = sources[0][..bodyAt] + "Body"
            @Expect(order.update(paths[0]).isEmpty(), true); @Expect(order.lastReducedFiles, 1)
            for (at in 0..calls.size) { @Expect(calls[at].count, counts[at]) }
            let coldBefore = documents[3].snapshot()
            let coldRoot = (coldBefore.tree.root as RawSyntaxNode).getOrThrow()
            let coldContext = documents[3].contextVersion
            let prefixAt = sources[0].indexOf("## A2").getOrThrow(); let prefix = "## Inserted\n\n"
            documents[0].change(1, [EditingTextEdit(EditingRange(prefixAt, prefixAt), prefix)])
            @Expect(documents[0].flush().committed, true)
            sources[0] = sources[0][..prefixAt] + prefix + sources[0][prefixAt..]
            let changed = order.update(paths[0])
            @Expect(changed.size, 2); @Expect(changed[0], paths[1]); @Expect(changed[1], paths[2])
            @Expect(order.lastReducedFiles, 3); @Expect(calls[0].count > counts[0], true)
            for (at in 1..calls.size) { @Expect(calls[at].count, counts[at]); @Expect(documents[at].sourceVersion, 0) }
            let coldAfter = documents[3].snapshot()
            @Expect(refEq((coldAfter.tree.root as RawSyntaxNode).getOrThrow(), coldRoot), true)
            @Expect(documents[3].contextVersion, coldContext)
            coldBefore.release(); coldAfter.release()
            expectNumberingProject(fixture, order, documents, paths, sources, numbering, "never")
            let followAt = sources[1].indexOf("body").getOrThrow()
            documents[1].change(0, [EditingTextEdit(EditingRange(followAt, followAt + 1), "B")])
            @Expect(documents[1].flush().committed, true); sources[1] = sources[1][..followAt] + "Body"
            @Expect(order.update(paths[1]).isEmpty(), true); @Expect(order.lastReducedFiles, 1)
            @Expect(calls[1].count, counts[1])
            expectNumberingProject(fixture, order, documents, paths, sources, numbering, "never")
            for (at in 0..before.size) { @Expect(before[at].tree.materializeLegacy().toHtml(), oldHtml[at]) }
        } finally {
            for (view in before) { view.release() }; for (document in documents) { document.close() }; fixture.close()
        }
    }
    @TestCase
    func closableAndLanguageHiddenRawHeadingsDoNotBecomeScannerExitCounters() {
        let fixture = NumberingFixture(); let numbering = HeadingNumberingConfig(enabled: true)
        let paths = ["a/closed.html", "a/languages.html", "a/tail.html"]
        let sources = ["# Hidden #\n\nbody\n\n# Visible", ":::zh\n# 中文\n:::\n\n:::en\n# English\n:::", "# Tail"]
        let index = WorkspaceProjectIndex(paths); let order = WorkspaceNumberingOrder(numbering, "never")
        let calls = Array<NumberingParserCalls>(paths.size, { _ => NumberingParserCalls() })
        let documents = Array<WorkspaceDocument>(paths.size, { at => appendNumberingDocument(order, index, paths[at], paths[at], sources[at], numbering, calls[at], closable: true) })
        let old = documents[0].snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
        try {
            expectNumberingProject(fixture, order, documents, paths, sources, numbering, "never", closable: true)
            let projection = (old.tree.exportProjection("HeadingPlugin").getOrThrow() as HeadingExportProjection).getOrThrow()
            @Expect(headingIndexFor(projection.effects).getOrThrow().outputCounters[0], 2)
            @Expect(order.output(paths[0])[0], 1); @Expect(order.input(paths[1])[0], 1)
            @Expect(documents[1].headings.values.size, 1); @Expect(order.output(paths[1])[0], 2)
            @Expect(order.input(paths[2])[0], 2)
            let counts = Array<Int64>(calls.size, { at => calls[at].count })
            let closeAt = sources[0].indexOf(" #\n").getOrThrow()
            documents[0].change(0, [EditingTextEdit(EditingRange(closeAt, closeAt + 2), "")])
            @Expect(documents[0].flush().committed, true)
            sources[0] = sources[0][..closeAt] + sources[0][closeAt + 2..]
            let changed = order.update(paths[0]); @Expect(changed.size, 2); @Expect(order.lastReducedFiles, 3)
            @Expect(order.output(paths[0])[0], 2); @Expect(order.input(paths[1])[0], 2)
            for (at in 1..calls.size) { @Expect(calls[at].count, counts[at]); @Expect(documents[at].sourceVersion, 0) }
            expectNumberingProject(fixture, order, documents, paths, sources, numbering, "never", closable: true)
            @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
        } finally { old.release(); for (document in documents) { document.close() }; fixture.close() }
    }
    @TestCase
    func originalResetRangesAndSummaryOrderReuseDocumentsAfterHeadingReordering() {
        for (resetFor in ["always", "directory", "never"]) {
            let fixture = NumberingFixture()
            let numbering = HeadingNumberingConfig(enabled: true, startFrom: (3, 4, 5, 1, 1, 1), maxDepth: 2)
            let paths = ["a/first.html", "a/second.html", "b/third.html", "b/fourth.html"]
            let sources = ["# A\n\n## First\n\n### Beyond\n\nbody", "## B\n\nbody", "## C\n\nbody", "# D\n\nbody"]
            let index = WorkspaceProjectIndex(paths); let order = WorkspaceNumberingOrder(numbering, resetFor)
            let calls = Array<NumberingParserCalls>(paths.size, { _ => NumberingParserCalls() })
            let documents = Array<WorkspaceDocument>(paths.size, { at => appendNumberingDocument(order, index, paths[at], paths[at], sources[at], numbering, calls[at]) })
            let old = Array<EditingDocumentSnapshot>(documents.size, { at => documents[at].snapshot() })
            let oldHtml = Array<String>(old.size, { at => old[at].tree.materializeLegacy().toHtml() })
            try {
                expectNumberingProject(fixture, order, documents, paths, sources, numbering, resetFor)
                let counts = Array<Int64>(calls.size, { at => calls[at].count })
                let oldPrefix = "# A\n\n## First\n\n"; let nextPrefix = "## First\n\n# A\n\n"
                let reordered = nextPrefix + sources[0][oldPrefix.size..]
                documents[0].change(0, [EditingTextEdit(EditingRange(0, oldPrefix.size), nextPrefix)])
                @Expect(documents[0].flush().committed, true); sources[0] = reordered
                let changed = order.update(paths[0])
                @Expect(changed.size, if (resetFor == "always") { 0 } else if (resetFor == "directory") { 1 } else { 3 })
                @Expect(order.lastReducedFiles, if (resetFor == "always") { 1 } else if (resetFor == "directory") { 3 } else { 4 })
                for (at in 1..calls.size) { @Expect(calls[at].count, counts[at]) }
                expectNumberingProject(fixture, order, documents, paths, sources, numbering, resetFor)
                let afterEditCalls = Array<Int64>(calls.size, { at => calls[at].count })
                let nextOrder = WorkspaceNumberingOrder(numbering, resetFor)
                let nextDocuments = [documents[1], documents[0], documents[2], documents[3]]
                let nextPaths = [paths[1], paths[0], paths[2], paths[3]]
                let nextSources = [sources[1], sources[0], sources[2], sources[3]]
                for (at in 0..nextDocuments.size) {
                    let initial = nextOrder.initialForNext(nextPaths[at]); nextDocuments[at].setCounters(initial)
                    nextOrder.append(nextDocuments[at], initial)
                }
                for (at in 0..calls.size) { @Expect(calls[at].count, afterEditCalls[at]) }
                expectNumberingProject(fixture, nextOrder, nextDocuments, nextPaths, nextSources, numbering, resetFor)
                for (at in 0..old.size) { @Expect(old[at].tree.materializeLegacy().toHtml(), oldHtml[at]) }
            } finally {
                for (view in old) { view.release() }; for (document in documents) { document.close() }; fixture.close()
            }
        }
    }
}
