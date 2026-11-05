package markit.core.document

import std.collection.{ArrayList, HashMap}
import std.sync.{AtomicOptionReference, Mutex}
import markit.core.nodes.Node
import markit.core.source.{LineIndex, SourceLine}

public class DocumentSnapshot {
    public let root: Node
    public let lineIndex: LineIndex
    private static let lookupMutex = Mutex()
    private let nodesById = AtomicOptionReference<HashMap<Int64, Node>>()
    private let orderedNodes = ArrayList<Node>()

    public DocumentSnapshot(root: Node, lineIndex!: LineIndex = LineIndex()) {
        this.root = root
        this.lineIndex = lineIndex
        index(root)
    }

    public func nodeCount(): Int64 {
        return orderedNodes.size
    }

    public func nodeById(id: Int64): ?Node {
        if (let Some(index) <- nodesById.load()) { return index.get(id) }
        synchronized(lookupMutex) {
            if (let Some(index) <- nodesById.load()) { return index.get(id) }
            // The ordered list captured membership at construction. The
            // public, mutable root may have changed since that point.
            let index = HashMap<Int64, Node>(orderedNodes.size)
            for (node in orderedNodes) { index[node.id] = node }
            nodesById.store(Some(index))
            return index.get(id)
        }
    }

    public func nodesInByteRange(startByte: Int64, endByte: Int64): ArrayList<Node> {
        let result = ArrayList<Node>()
        for (node in orderedNodes) {
            let span = node.sourceSpan
            if (span.endByte >= startByte && span.startByte <= endByte) {
                result.add(node)
            }
        }
        return result
    }

    public func lineAt(index: Int64): SourceLine {
        return lineIndex.lineAt(index)
    }

    public func stableHash(): Int64 {
        return root.stableHash()
    }

    private func index(node: Node): Unit {
        orderedNodes.add(node)
        for (child in node.children) {
            index(child)
        }
    }
}
