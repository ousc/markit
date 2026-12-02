package mermaid4cj.parser

import mermaid4cj.core.*

public class ClassDiagramParser {
    public ClassDiagramParser() {}
    public func parse(source: String, options!: MermaidParseOptions = MermaidParseOptions()): ClassParseResult {
        return parseBody(MermaidSourcePreprocessor().prepare(source, options: options))
    }
    public func parseBody(context: MermaidSourceContext): ClassParseResult {
        let builder = ClassDbBuilder(context)
        let bodyParsed = !context.hasErrors()
        if (bodyParsed) {
            classParseGrammar(context, builder)
        }
        return builder.finish(bodyParsed: bodyParsed)
    }
}
