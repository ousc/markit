package markit.plugins.gfm.inline.emoji

import markit.core.nodes.Node
import markit.core.source.SourceSpan
import seajson.JsonWriter

public class EmojiNode <: Node {
    public let glyph: String
    public EmojiNode(id: Int64, span: SourceSpan, glyph: String, shortcode: String) {
        super("Emoji", id: id, sourceSpan: span, literal: shortcode)
        this.glyph = glyph
    }
    public override prop name: String { get() { return "EmojiNode" } }
    protected override func writeJsonFields(w: JsonWriter): JsonWriter { return w.name("glyph").value(glyph) }
}
