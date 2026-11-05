package markit.plugins.i18n

import markit.core.nodes.{Node, NodeExportProjection}
import markit.core.document.PersistentDocumentVersion
import markit.core.plugin.{Plugin, PluginRegistrar, PostFinalizeProcessor, SessionFinalizeProcessor}
import markit.core.editing.{IncrementalParser, IncrementalParseRequest}
import markit.core.session.{ParseSession, SessionStateKey, SessionSymbolTableStore}
import markit.plugins.i18n.block.{I18nBlockHtmlRenderer, I18nBlockMarkdownRenderer, I18nBlockParser, I18nBlockTypstRenderer}
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.inline.{I18nInlineHtmlRenderer, I18nInlineMarkdownRenderer, I18nInlineParser, I18nInlineTypstRenderer}
import markit.plugins.i18n.processors.I18nPostProcessor

public class I18nPlugin <: Plugin {
    public static let stateKey = SessionStateKey<I18nSessionState>("I18nPlugin", "i18n")
    public let config: I18nConfig
    private let postProcessor: I18nPostProcessor

    public I18nPlugin(config!: I18nConfig = I18nConfig()) {
        this.config = config
        this.postProcessor = I18nPostProcessor(config)
    }

    public prop name: String {
        get() {
            return "I18nPlugin"
        }
    }

    public prop version: String {
        get() {
            return "2.0.0"
        }
    }

    public func register(registrar: PluginRegistrar): Unit {
        registrar.registerState(I18nPlugin.stateKey, { => I18nSessionState(config) })
        registrar.registerInlineParser(I18nInlineParser())
        let capturedConfig = config
        let referenceFilterFirst = precedingReferenceFilter(registrar.precedingNodeEmissionFilterOwners)
        let parser = I18nBlockParser(config: capturedConfig,
            projectionFactory: Some({ tree: PersistentDocumentVersion, previous: ?NodeExportProjection, changedNodeIds: Array<Int64> =>
                if (let Some(old) <- previous) {
                    if (let language: I18nExportProjection <- old) { return language.advance(tree, changedNodeIds) }
                }
                return I18nExportProjection(capturedConfig, referenceFilterFirst: referenceFilterFirst).advance(tree, changedNodeIds)
            }))
        registrar.registerContinuationBlockParser(parser)
        registrar.registerNodeEmissionFilter(I18nEmissionFilter(execution: Some(parser)))
        registrar.registerSessionFinalizeProcessor(I18nFinalizeProcessor(parser))
        registrar.registerPostFinalizeProcessor(I18nPostFinalizeProcessor(parser, postProcessor))

        registrar.registerHtmlRenderer("I18nInline", I18nInlineHtmlRenderer())
        registrar.registerHtmlRenderer("UniversalInline", I18nInlineHtmlRenderer())
        registrar.registerHtmlRenderer("I18nBlock", I18nBlockHtmlRenderer())
        registrar.registerHtmlRenderer("UniversalBlock", I18nBlockHtmlRenderer())

        registrar.registerMarkdownRenderer("I18nInline", I18nInlineMarkdownRenderer())
        registrar.registerMarkdownRenderer("UniversalInline", I18nInlineMarkdownRenderer())
        registrar.registerMarkdownRenderer("I18nBlock", I18nBlockMarkdownRenderer())
        registrar.registerMarkdownRenderer("UniversalBlock", I18nBlockMarkdownRenderer())

        registrar.registerTypstRenderer("I18nInline", I18nInlineTypstRenderer())
        registrar.registerTypstRenderer("UniversalInline", I18nInlineTypstRenderer())
        registrar.registerTypstRenderer("I18nBlock", I18nBlockTypstRenderer())
        registrar.registerTypstRenderer("UniversalBlock", I18nBlockTypstRenderer())
    }
}

private func precedingReferenceFilter(owners: Array<String>): Bool {
    for (owner in owners) { if (owner == "ReferenceLinkPlugin") { return true } }
    return false
}

private class I18nFinalizeProcessor <: SessionFinalizeProcessor {
    public I18nFinalizeProcessor(private let execution: IncrementalParser) {}
    public func process(session: ParseSession): Unit {
        session.symbolTables.get(I18nPlugin.stateKey).beforeSessionFinalize(session)
    }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return execution.parseIncremental(request) }
}
private class I18nPostFinalizeProcessor <: PostFinalizeProcessor {
    public I18nPostFinalizeProcessor(private let execution: IncrementalParser,
        private let processor: I18nPostProcessor) {}
    public func process(root: Node, _: SessionSymbolTableStore): Unit { processor.process(root) }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return execution.parseIncremental(request) }
}
