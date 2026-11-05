package markit.plugins.gfm.inline.footnote

import markit.core.nodes.Node
import markit.core.editing.{IncrementalParser, IncrementalParseRequest}
import markit.core.plugin.NodeEmissionFilter
import markit.core.session.ParseSession

public class FootnoteDefinitionEmissionFilter <: NodeEmissionFilter {
    private let execution: ?IncrementalParser
    public FootnoteDefinitionEmissionFilter(execution!: ?IncrementalParser = None) { this.execution = execution }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T {
        if (let Some(parser) <- execution) { return parser.parseIncremental(request) }
        return request.parseFull()
    }
    public prop ownerPlugin: String {
        get() {
            return "FootnotePlugin"
        }
    }

    public func accept(session: ParseSession, node: Node): Bool {
        // Editing keeps duplicate syntax facts so removing a winner can expose
        // the next real definition without reconstructing unrelated nodes.
        if (session.editingContext.isSome()) { return true }
        if (node.kind != "FootnoteDefinition") {
            return true
        }
        if (let Some(duplicate) <- node.bool("duplicateDefinition")) {
            return !duplicate
        }
        return true
    }
}
