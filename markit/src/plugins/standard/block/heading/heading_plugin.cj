package markit.plugins.standard.block.heading

import markit.core.plugin.{Plugin, PluginRegistrar}
import markit.core.session.SessionStateKey

public class HeadingPlugin <: Plugin {
    public static let stateKey = SessionStateKey<HeadingSessionState>("HeadingPlugin", "heading")

    public HeadingPlugin(
        private let numberingConfig!: HeadingNumberingConfig = HeadingNumberingConfig(),
        private let closableConfig!: HeadingClosableConfig = HeadingClosableConfig(),
        private let slugConfig!: HeadingSlugConfig = HeadingSlugConfig()
    ) {}

    public prop name: String {
        get() {
            return "HeadingPlugin"
        }
    }

    public prop version: String {
        get() {
            return "2.0.0-scaffold"
        }
    }

    public func register(registrar: PluginRegistrar): Unit {
        registrar.registerState(HeadingPlugin.stateKey, {
            => HeadingSessionState(
                numberingConfig: numberingConfig,
                closableConfig: closableConfig,
                slugConfig: slugConfig
            )
        })
        let parser = HeadingBlockParser(closableConfig: closableConfig)
        registrar.registerLeafBlockParser(parser)
        registrar.registerNodeBatchProcessor(HeadingNodeBatchProcessor(execution: Some(parser)))
        registrar.registerNodeEmissionFilter(HeadingNodeEmissionFilter(execution: Some(parser)))
        registrar.registerHtmlRenderer("Heading", HeadingHtmlRenderer())
        registrar.registerMarkdownRenderer("Heading", HeadingMarkdownRenderer())
        registrar.registerTypstRenderer("Heading", HeadingTypstRenderer())
    }
}
