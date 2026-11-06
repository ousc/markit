package markit.plugins.i18n

import markit.core.nodes.Node
import markit.core.plugin.NodeEmissionFilter
import markit.core.session.ParseSession
import markit.core.editing.{IncrementalParser, IncrementalParseRequest}

public class I18nEmissionFilter <: NodeEmissionFilter {
    public I18nEmissionFilter(private let execution!: ?IncrementalParser = None) {}
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T {
        if (let Some(parser) <- execution) { return parser.parseIncremental(request) }
        return request.parseFull()
    }
    public prop ownerPlugin: String {
        get() {
            return "I18nPlugin"
        }
    }

    public func accept(session: ParseSession, node: Node): Bool {
        let state = session.symbolTables.get(I18nPlugin.stateKey)
        return state.beforeTopLevelEmit(session, node)
    }
}
