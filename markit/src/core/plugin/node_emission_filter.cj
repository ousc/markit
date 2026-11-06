package markit.core.plugin

import markit.core.nodes.Node
import markit.core.session.ParseSession
import markit.core.editing.IncrementalParser

public interface NodeEmissionFilter <: IncrementalParser {
    prop ownerPlugin: String
    func accept(session: ParseSession, node: Node): Bool
}
