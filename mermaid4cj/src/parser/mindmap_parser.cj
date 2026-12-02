package mermaid4cj.parser

import mermaid4cj.core.*

public class MindmapParser {
    public MindmapParser() {}
    public func parse(source: String, options!: MermaidParseOptions = MermaidParseOptions()): MindmapParseResult {
        return parseBody(MermaidSourcePreprocessor().prepare(source, options: options))
    }
    public func parseBody(context: MermaidSourceContext): MindmapParseResult {
        let builder = MindmapDbBuilder(context)
        let bodyParsed = !context.hasErrors()
        if (bodyParsed) {
            mindmapParseGrammar(context, builder)
        }
        return builder.finish(bodyParsed: bodyParsed)
    }
}
