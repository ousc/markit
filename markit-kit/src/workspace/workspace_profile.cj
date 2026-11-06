package markit_kit.workspace

import std.collection.ArrayList
import std.fs.Path
import markit.Markit
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.anchor.AutoAnchorConfig
import markit.plugins.standard.block.fenced_code_block.FencedCodeBlockConfig
import markit.plugins.standard.inline.link.{LinkConfig, RenderMode}
import markit_kit.config.MarkitConfig
import markit_kit.models.{RenderConfig, SummaryOptions}
import markit_kit.utils.CliMarkitFactory
import markit_kit.workspace.discovery.{DiscoveredProject, DiscoveredVariant}

public class WorkspaceProfile {
    public let config: MarkitConfig
    public let render: RenderConfig
    public let language: String
    public let summary: SummaryOptions
    public let inputRoot: String
    public prop anchorConfig: AutoAnchorConfig {
        get() { return AutoAnchorConfig(list: config.list.autoAnchor, code: config.codeBlock.autoAnchor,
            math: config.math.autoAnchor, table: config.table.autoAnchor, block: config.block.autoAnchor) }
    }
    public prop fencedConfig: FencedCodeBlockConfig { get() { return CliMarkitFactory.fencedCodeConfig(render) } }
    public WorkspaceProfile(project: DiscoveredProject, language: String, assetRoot: String) {
        let chosen = selectVariant(project, language); let settings = chosen.config
        let input = Path(project.directory).join(settings.i18n.routePrefix).normalize().toString()
        config = settings; this.language = language; inputRoot = WorkspacePaths.filePath(input)
        render = makeRender(settings, project.directory, WorkspacePaths.filePath(input), Path(project.directory).join(".markit-preview").toString(), language, assetRoot)
        summary = settings.getSummaryOptionsFor(language)
    }
    public func createApp(index: WorkspaceProjectIndex, path: String, initial: Array<Int64>): Markit {
        return CliMarkitFactory.build(render, linkConfig: Some(LinkConfig(fileTree: Some(WorkspaceFileTree(index)),
            renderMode: RenderMode.Normal, currentFilePath: path)), currentPagePath: path, headingInitialState: Some(initial))
    }
    private static func selectVariant(project: DiscoveredProject, language: String): DiscoveredVariant {
        for (variant in project.variants) { if (variant.config.i18n.target == language) { return variant } }
        for (variant in project.variants) { if (variant.configPath == project.configPath) { return variant } }
        return project.variants[0]
    }
    private static func resourceDirs(directory: String, assetRoot: String, configured: Array<String>, grammar: Bool): Array<String> {
        let result = ArrayList<String>()
        for (value in configured) {
            let path = Path(value.trimAscii())
            if (!value.trimAscii().isEmpty()) { add(result, (if (path.isAbsolute()) { path } else { Path(directory).join(path) }).normalize().toString()) }
        }
        if (!assetRoot.isEmpty()) {
            for (relative in if (grammar) { ["codehl/grammars", "grammars"] } else { ["codehl/themes", "themes/codehl"] }) {
                add(result, Path(assetRoot).join(relative).normalize().toString())
            }
        }
        if (grammar) { add(result, "codehl/assets/grammars"); add(result, "../codehl/assets/grammars") }
        else { add(result, "codehl/assets/themes"); add(result, "../codehl/assets/themes"); add(result, "assets/themes") }
        return result.toArray()
    }
    private static func add(values: ArrayList<String>, value: String): Unit { if (!values.contains(value)) { values.add(value) } }
    private static func makeRender(config: MarkitConfig, directory: String, inputPath: String, outputPath: String,
        language: String, assetRoot: String): RenderConfig {
        return RenderConfig(
            inputPath,
            outputPath,
            config.outputType,
            config.codeBlock.group,
            config.codeBlock.theme,
            config.codeBlock.lightTheme,
            config.codeBlock.darkTheme,
            config.codeBlock.enabled,
            resourceDirs(directory, assetRoot, config.codeBlock.grammarDirs, true),
            resourceDirs(directory, assetRoot, config.codeBlock.themeDirs, false),
            config.codeBlock.languages,
            config.codeBlock.aliases,
            config.codeBlock.autoAnchor,
            false,
            config.toc,
            config.theme,
            config.title,
            Some(I18nConfig(defaultLanguage: config.i18n.default, targetLanguage: language)),
            Some(config.createHeadingNumberingConfig()),
            config.heading.number.resetFor,
            config.website.chapter.navigation,
            config.website.chapter.prevText,
            config.website.chapter.nextText,
            config.website.statistic.totalTexts,
            config.website.statistic.totalTextsTemplate,
            config.website.statistic.spentTime,
            config.website.statistic.spentTimeTemplate,
            config.website.statistic.second,
            config.website.statistic.minute,
            config.website.git.prefix,
            config.website.repos.github,
            config.website.repos.gitcode,
            config.website.repos.gitee,
            config.website.repos.gitlab,
            config.list.orderedList.multiLevel,
            config.list.autoAnchor,
            config.math.autoAnchor,
            config.table.threeLine,
            config.table.autoAnchor,
            config.block.autoAnchor,
            config.heading.closable,
            config.pdf.typst.code.useBundledSyntaxes,
            config.pdf.typst.code.useBundledTheme,
            config.pdf.typst.code.syntaxes,
            config.pdf.typst.code.theme,
            config.pdf.typst.code.ligatures,
            config.pdf.typst.cover.enabled,
            config.pdf.typst.cover.logo,
            config.pdf.typst.cover.title,
            config.pdf.typst.cover.subtitle,
            config.pdf.typst.cover.authors,
            config.pdf.typst.cover.version,
            config.pdf.typst.cover.organization,
            config.pdf.typst.cover.suborganization,
            config.pdf.typst.toc.maxLevel,
            config.pdf.typst.pageNumber.enabled,
            config.pdf.typst.pageNumber.position,
            config.pdf.typst.pageNumber.align,
            config.website.assets.scripts,
            config.website.assets.styles,
            config.website.code.ligatures
        )
    }
}
