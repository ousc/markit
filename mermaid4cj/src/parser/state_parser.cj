package mermaid4cj.parser

import mermaid4cj.core.{MermaidParseOptions, MermaidSourceContext, StateParseResult}

public class StateDiagramParser {
    public StateDiagramParser() {}
    public func parse(source: String, options!: MermaidParseOptions = MermaidParseOptions()): StateParseResult {
        return parseBody(MermaidSourcePreprocessor().prepare(source, options: options))
    }
    public func parseBody(context: MermaidSourceContext): StateParseResult {
        let builder = StateDbBuilder(context);
        let bodyParsed = !context.hasErrors()
        if (bodyParsed) {
            stateParseGrammar(context, builder)
        }
        return builder.finish(bodyParsed: bodyParsed)
    }
}
