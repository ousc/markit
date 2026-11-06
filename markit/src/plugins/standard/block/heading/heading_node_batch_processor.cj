package markit.plugins.standard.block.heading

import std.collection.ArrayList
import markit.core.nodes.Node
import markit.core.plugin.NodeBatchProcessor
import markit.core.session.ParseSession
import markit.core.editing.{IncrementalParser, IncrementalParseRequest}

public class HeadingNodeBatchProcessor <: NodeBatchProcessor {
    public HeadingNodeBatchProcessor(private let execution!: ?IncrementalParser = None) {}
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T {
        if (let Some(parser) <- execution) { return parser.parseIncremental(request) }
        return request.parseFull()
    }
    public prop ownerPlugin: String {
        get() {
            return "HeadingPlugin"
        }
    }

    public func process(session: ParseSession, nodes: ArrayList<Node>): ArrayList<Node> {
        if (session.editingContext.isSome()) { return nodes }
        let state = session.symbolTables.get(HeadingPlugin.stateKey)
        return rewriteHeadingVisibility(nodes, state.closableEnabled())
    }
}

public func rewriteHeadingVisibility(nodes: ArrayList<Node>, closableEnabled: Bool): ArrayList<Node> {
        let rewritten = ArrayList<Node>()
        var hiddenLevel: Int64 = 0

        for (node in nodes) {
            if (!node.children.isEmpty()) {
                let rewrittenChildren = rewriteHeadingVisibility(node.children, closableEnabled)
                node.children.clear()
                for (child in rewrittenChildren) {
                    node.addChild(child)
                }
            }

            if (!closableEnabled) {
                rewritten.add(node)
                continue
            }

            if (node.kind == "Heading") {
                if (hiddenLevel > 0 && node.level <= hiddenLevel) {
                    hiddenLevel = 0
                }

                let closable = node.bool("closable") ?? false
                if (hiddenLevel > 0) {
                    continue
                }
                if (closable) {
                    hiddenLevel = node.level
                    continue
                }
            } else if (hiddenLevel > 0) {
                continue
            }

            if (let heading: EditingHeadingNode <- node) { heading.visible = true }
            rewritten.add(node)
        }

        return rewritten
}
