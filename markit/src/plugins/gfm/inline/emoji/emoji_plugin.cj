package markit.plugins.gfm.inline.emoji

import markit.core.plugin.{Plugin, PluginRegistrar}

public class EmojiPlugin <: Plugin {
    public prop name: String {
        get() {
            return "EmojiPlugin"
        }
    }

    public prop version: String {
        get() {
            return "2.0.0"
        }
    }

    public func register(registrar: PluginRegistrar): Unit {
        registrar.registerInlineParser(EmojiParser())
        registrar.registerHtmlRenderer("Emoji", EmojiHtmlRenderer())
        registrar.registerMarkdownRenderer("Emoji", EmojiMarkdownRenderer())
        registrar.registerTypstRenderer("Emoji", EmojiTypstRenderer())
    }
}
