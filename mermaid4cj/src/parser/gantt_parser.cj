package mermaid4cj.parser

import mermaid4cj.core.*

public class GanttParser {
    public GanttParser() {}
    public func parse(source: String, options!: MermaidParseOptions = MermaidParseOptions()): GanttParseResult {
        return parseBody(MermaidSourcePreprocessor().prepare(source, options: options))
    }
    public func parseBody(context: MermaidSourceContext): GanttParseResult {
        let builder = GanttDbBuilder(context)
        let bodyParsed = !context.hasErrors()
        if (bodyParsed) {
            ganttParseGrammar(context, builder)
        }
        return builder.finish(bodyParsed: bodyParsed)
    }
}
