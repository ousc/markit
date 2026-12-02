package markit_kit.processors

import markit_kit.interfaces.Processor
import markit_kit.models.GlobalContext
import markit_kit.utils.{TypstDocumentBuilder, TypstAssetPreparer}
import markit.plugins.standard.inline.link.LinkConfig
import markit.core.nodes.DocumentNode
import markit_kit.utils.CliMarkitFactory

/**
 * Typst 处理器
 * 用于单文件/批量导出 Typst：parse 后输出 toTypst()。
 */
public class TypstProcessor <: Processor {
    private let config = GlobalContext.renderConfig.getOrThrow()
    private var linkConfig: LinkConfig = GlobalContext.linkConfig ?? LinkConfig()
    private var headingInitialState: Array<Int64> = CliMarkitFactory.defaultHeadingState(config)

    public TypstProcessor(themeName!: String = "") {
    }

    public func setLinkConfig(config: LinkConfig): Unit {
        this.linkConfig = config
    }

    public func setHeadingInitialState(state: Array<Int64>): Unit {
        this.headingInitialState = state
    }

    public func process(content: String, title: String, currentPagePath!: String = "", asDocument!: Bool = false): (String,
        DocumentNode) {
        let parser = CliMarkitFactory.build(
            config,
            linkConfig: Some(linkConfig),
            currentPagePath: currentPagePath,
            headingInitialState: Some(headingInitialState)
        )
        let parseResult = try {
            parser.parse(content)
        } catch (e: Exception) {
            throw IllegalArgumentException("TypstProcessor parse failed for ${currentPagePath}: ${e.toString()}")
        }
        let document = try {
            CliMarkitFactory.documentOf(parseResult)
        } catch (e: Exception) {
            throw IllegalArgumentException(
                "TypstProcessor document extraction failed for ${currentPagePath}: ${e.toString()}")
        }
        try {
            prepareParsedDocument(document, currentPagePath)
        } catch (e: Exception) {
            throw IllegalArgumentException(
                "TypstProcessor asset preprocess failed for ${currentPagePath}: ${e.toString()}")
        }
        let typstContent = try {
            postprocessTypst(document.toTypst())
        } catch (e: Exception) {
            throw IllegalArgumentException("TypstProcessor render failed for ${currentPagePath}: ${e.toString()}")
        }
        return (typstContent, document)
    }

    public func wrapHtmlContent(htmlContent: String, title: String, currentPagePath: String): String {
        return TypstDocumentBuilder.wrapDocument(htmlContent, title, currentPagePath: currentPagePath)
    }

    public func getExtension(): String {
        return "typ"
    }

    public func getType(): String {
        return "typst"
    }

    // Reuse a document already produced by the configured Markdown parser.
    // The owner invokes this once, before exporting that document to Typst.
    public func prepareParsedDocument(document: DocumentNode, currentPagePath: String): Unit {
        TypstAssetPreparer.prepare(document, currentPagePath)
    }

    private func postprocessTypst(content: String): String {
        return content
    }
}
