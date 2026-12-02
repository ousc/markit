package mermaid4cj.core

import std.collection.ArrayList

public class GenericNode {
    public GenericNode(public let id: String, public let label: String, public let level!: Int64 = 0) {}
}

public class GenericEdge {
    public GenericEdge(public let source: String, public let target: String, public let label!: String = "",
        public let relation!: String = "") {}
}

public class GenericRow {
    public GenericRow(public let label: String, public let value: Float64) {}
}

public class GenericTask {
    public GenericTask(public let label: String, public let section!: String = "", public let status!: String = "",
        public let id!: String = "", public let start!: Int64 = 0, public let end!: Int64 = 1) {}
}

public class GenericDiagram {
    public GenericDiagram(
        public let source: String,
        public let kind: DiagramKind,
        public let title!: ?String = None,
        public let nodes!: ArrayList<GenericNode> = ArrayList<GenericNode>(),
        public let edges!: ArrayList<GenericEdge> = ArrayList<GenericEdge>(),
        public let rows!: ArrayList<GenericRow> = ArrayList<GenericRow>(),
        public let tasks!: ArrayList<GenericTask> = ArrayList<GenericTask>()
    ) {}
}

public class GenericParseResult {
    public GenericParseResult(public let diagram: GenericDiagram, public let diagnostics!: Array<String> = []) {}
}
