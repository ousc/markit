package mermaid4cj.parser

import mermaid4cj.core.{ErParseResult, MermaidParseOptions, MermaidSourceContext}

public class ErDiagramParser {
    public ErDiagramParser() {}
    public func parse(source: String, options!: MermaidParseOptions = MermaidParseOptions()): ErParseResult {
        return parseBody(MermaidSourcePreprocessor().prepare(source, options: options))
    }
    public func parseBody(context: MermaidSourceContext): ErParseResult {
        let builder = ErDbBuilder(context)
        let bodyParsed = !context.hasErrors()
        if (bodyParsed) {
            erParseGrammar(context, builder)
        }
        return builder.finish(bodyParsed: bodyParsed)
    }
}
