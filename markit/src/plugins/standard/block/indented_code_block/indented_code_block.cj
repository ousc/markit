package markit.plugins.standard.block.indented_code_block

import std.collection.ArrayList
import markit.core.block.*
import markit.core.nodes.*
import markit.core.editing.*
import markit.core.plugin.{Plugin, PluginRegistrar}
import markit.core.render.*
import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.plugins.standard.block.fenced_code_block.FencedCodeBlockParsingUtils
import markit.utils.TypstRenderUtils

public class IndentedCodeBlockPlugin <: Plugin {
    public prop name: String { get() { return "IndentedCodeBlockPlugin" } }
    public prop version: String { get() { return "1.0.0" } }
    public func register(registrar: PluginRegistrar): Unit {
        registrar.registerContinuationBlockParser(IndentedCodeBlockParser())
        let renderer = IndentedCodeRenderer()
        registrar.registerHtmlRenderer("IndentedCodeBlock", renderer)
        registrar.registerMarkdownRenderer("IndentedCodeBlock", renderer)
        registrar.registerTypstRenderer("IndentedCodeBlock", renderer)
    }
}

private class IndentedCodeState <: RestorableBlockState {
    public IndentedCodeState(public var span: SourceSpan) {}
    public let lines = ArrayList<String>()
    public let pendingBlank = ArrayList<String>()
    public func add(line: String, source: SourceSpan): Unit {
        let content = FencedCodeBlockParsingUtils.removeLeadingIndent(line, 4)
        if (line.trimAscii().isEmpty()) {
            pendingBlank.add(content)
            return
        }
        lines.add(all: pendingBlank)
        pendingBlank.clear()
        lines.add(content)
        span = span.merge(source)
    }
    public func copyBlockState(): BlockState {
        let copy = IndentedCodeState(span)
        copy.lines.add(all: lines)
        copy.pendingBlank.add(all: pendingBlank)
        return copy
    }
    public prop blockStateFingerprint: String {
        get() { return String.join(lines.toArray(), delimiter: "\n") + "\n" + String.join(pendingBlank.toArray(), delimiter: "\n") + ":${pendingBlank.size}" }
    }
}

public class IndentedCodeBlockParser <: ContinuationBlockParser {
    private let facet = IndentedCodeFacet()
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return request.parseWith(facet) }
    public func registerEditingCodecs(codec: NodeCodec): Unit {
        if (!codec.supports(Node("IndentedCodeBlock"))) { codec.register(IndentedCodeCodec()) }
    }
    public prop ownerPlugin: String { get() { return "IndentedCodeBlockPlugin" } }
    public prop name: String { get() { return "IndentedCodeBlockParser" } }
    public prop priority: Int64 { get() { return 100 } }
    public prop startBytes: Array<Byte> { get() { return [b' ', b'\t'] } }
    public func tryStart(session: ParseSession, line: String): ?BlockFrame {
        if (!session.pendingParagraphLines.isEmpty() || FencedCodeBlockParsingUtils.indentationWidth(line) < 4 ||
            line.trimAscii().isEmpty()) { return None }
        let state = IndentedCodeState(session.currentLineSpan())
        state.add(line, session.currentLineSpan())
        return Some(BlockFrame(state))
    }
    public func continueBlock(session: ParseSession, frame: BlockFrame, line: String): ContinueResult {
        if (FencedCodeBlockParsingUtils.indentationWidth(line) < 4 && !line.trimAscii().isEmpty()) {
            return ClosedAndReprocess
        }
        (frame.state as IndentedCodeState).getOrThrow().add(line, session.currentLineSpan())
        return Open
    }
    public func finalize(session: ParseSession, frame: BlockFrame): Node {
        let state = (frame.state as IndentedCodeState).getOrThrow()
        return session.attachNode(Node("IndentedCodeBlock", id: session.allocateNodeId(), sourceSpan: state.span,
            literal: FencedCodeBlockParsingUtils.joinLines(state.lines)))
    }
}

private class IndentedCodeRenderer <: HtmlRenderer & MarkdownRenderer & TypstRenderer {
    public prop ownerPlugin: String { get() { return "IndentedCodeBlockPlugin" } }
    public func writeHtml(node: Node, out: HtmlWriter, _: RenderRegistry): Unit {
        out.raw("<pre><code>")
        out.text(node.literal)
        out.raw("\n</code></pre>")
    }
    public func writeMarkdown(node: Node, out: TextWriter, _: RenderRegistry): Unit {
        out.write("    " + node.literal.replace("\n", "\n    ") + "\n\n")
    }
    public func writeTypst(node: Node, out: TextWriter, _: RenderRegistry): Unit {
        out.write(TypstRenderUtils.renderRawBlock(node.literal))
    }
}
