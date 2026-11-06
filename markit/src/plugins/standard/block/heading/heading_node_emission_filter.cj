package markit.plugins.standard.block.heading

import markit.core.nodes.Node
import markit.core.plugin.NodeEmissionFilter
import markit.core.session.ParseSession
import markit.core.editing.{IncrementalParser, IncrementalParseRequest}

public class HeadingNodeEmissionFilter <: NodeEmissionFilter {
    public HeadingNodeEmissionFilter(private let execution!: ?IncrementalParser = None) {}
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T {
        if (let Some(parser) <- execution) { return parser.parseIncremental(request) }
        return request.parseFull()
    }
    public prop ownerPlugin: String {
        get() {
            return "HeadingPlugin"
        }
    }

    public func accept(session: ParseSession, node: Node): Bool {
        if (session.editingContext.isSome()) { return true }
        let state = session.symbolTables.get(HeadingPlugin.stateKey)
        return state.acceptTopLevelNode(node)
    }
}
