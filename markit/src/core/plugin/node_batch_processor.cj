package markit.core.plugin

import std.collection.ArrayList
import markit.core.nodes.Node
import markit.core.session.ParseSession
import markit.core.editing.IncrementalParser

public interface NodeBatchProcessor <: IncrementalParser {
    prop ownerPlugin: String
    func process(session: ParseSession, nodes: ArrayList<Node>): ArrayList<Node>
}
