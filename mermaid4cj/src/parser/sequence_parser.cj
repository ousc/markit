package mermaid4cj.parser

import mermaid4cj.core.{MermaidParseOptions, MermaidSourceContext, SequenceParseResult, SequenceDiagram}

public class SequenceParser {
    public SequenceParser() {}
    public func parse(source: String, options!: MermaidParseOptions = MermaidParseOptions()): SequenceParseResult {
        return parseBody(MermaidSourcePreprocessor().prepare(source, options: options))
    }
    public func parseBody(context: MermaidSourceContext): SequenceParseResult {
        if (context.hasErrors()) {
            return SequenceParseResult(SequenceDiagram(context.body, title: context.metadata.title),
                context: Some(context), bodyParsed: false)
        }
        let syntax = sequenceParseGrammar(context)
        let builder = SequenceDBBuilder(context)
        for (message in syntax.diagnostics) {
            builder.diagnostics.add(message)
        }
        // A syntax error may retain complete prefix statements for a local error
        // result, but it never turns that result into a successful diagram.
        for (command in syntax.commands) {
            builder.apply(command)
        }
        return builder.finish()
    }
}
