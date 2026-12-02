package markit.plugins.gfm.inline.emoji

import markit.core.nodes.Node
import markit.core.render.{HtmlRenderer, HtmlWriter, MarkdownRenderer, RenderRegistry, TextWriter, TypstRenderer}
import markit.utils.TypstEscaper

public class EmojiHtmlRenderer <: HtmlRenderer {
    public prop ownerPlugin: String {
        get() {
            return "EmojiPlugin"
        }
    }

    public func writeHtml(node: Node, out: HtmlWriter, _: RenderRegistry): Unit {
        if (let emoji: EmojiNode <- node) {
            out.text(emoji.glyph)
        }
    }
}

public class EmojiMarkdownRenderer <: MarkdownRenderer {
    public prop ownerPlugin: String {
        get() {
            return "EmojiPlugin"
        }
    }

    public func writeMarkdown(node: Node, out: TextWriter, _: RenderRegistry): Unit {
        if (let emoji: EmojiNode <- node) {
            out.write(emoji.literal)
        }
    }
}

public class EmojiTypstRenderer <: TypstRenderer {
    public prop ownerPlugin: String {
        get() {
            return "EmojiPlugin"
        }
    }

    public func writeTypst(node: Node, out: TextWriter, _: RenderRegistry): Unit {
        if (let emoji: EmojiNode <- node) {
            out.write(TypstEscaper.escapeText(emoji.glyph))
        }
    }

}
