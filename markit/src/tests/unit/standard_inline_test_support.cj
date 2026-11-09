package markit.tests.unit

import markit.core.nodes.Node

func task07StandardInlineFind(node: Node, kind: String): ?Node {
    if (node.kind == kind) { return Some(node) }
    for (child in node.children) { if (let Some(found) <- task07StandardInlineFind(child, kind)) { return Some(found) } }
    return None
}
