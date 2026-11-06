package markit.plugins.gfm.block.task_list

import std.collection.ArrayList
import markit.core.block.*
import markit.core.editing.*
import markit.core.inline.*
import markit.core.nodes.*
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.*
import markit.utils.TextRenderUtils

public class TaskListEditingData {
    public TaskListEditingData(public let raw: MappedInlineTextView,
        public let recovery: StandardBlockRecovery, public let provider: TaskListEditingFacet,
        public let content!: ?MappedInlineTextView = None, public let contentStart!: ?SourceAnchor = None,
        public let inlineOnly!: Bool = false, public let looseItems!: Int64 = 0) {}
}
private func taskListShell(node: Node, content: String, data: ?TaskListEditingData): Node {
    if (let list: TaskListNode <- node) {
        return TaskListNode(list.id, list.sourceSpan, list.tight, list.baseIndent, editingData: data)
    }
    let item = (node as TaskListItemNode).getOrThrow()
    return TaskListItemNode(item.id, item.sourceSpan, content, item.indentLevel, item.checked, item.marker,
        editingData: data)
}
public class TaskListPayload <: MaterializableNodePayload & StandardBlockRecoveryCarrier & StandardMappedRecoveryCarrier & StandardRenderPayload {
    private let base: Node
    public TaskListPayload(node: Node, public let data: TaskListEditingData) {
        base = taskListShell(node, "", None); node.copyBaseTo(base); base.literal = ""
    }
    public prop codecId: String { get() { return "gfm.task-list.v1" } }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return Some(data.recovery) } }
    public prop mappedRecoveryProvider: BlockEditingFacet { get() { return data.provider } }
    public func clonePayload(): SyntaxNodePayload { return this }
    public func originalSpan(): ?SourceSpan { return Some(base.sourceSpan) }
    public func references(): Array<Int64> { return [] }
    public func materializeRenderShallow(): Node {
        let node = taskListShell(base, "", Some(data)); base.copyBaseTo(node); node.literal = ""; return node
    }
    public func materializeShallow(): Node {
        let text = data.content.map({ view => view.sliceBytes(0, view.byteLength) }) ?? ""
        let node = taskListShell(base, text, None); base.copyBaseTo(node); node.literal = text
        node.setRawContent(data.raw.sliceBytes(0, data.raw.byteLength)); return node
    }
    public func restore(node: Node, refs: Array<Node>): Unit {
        if (!refs.isEmpty()) { throw IllegalArgumentException("Unexpected TaskList references") }
        // The actual legacy one-line builder attaches all inline nodes directly.
        // The persistent Paragraph remains intact; only the detached export unwraps.
        if (data.inlineOnly && node.children.size == 1 && node.children[0].kind == "Paragraph") {
            let paragraph = node.children[0]; let children = paragraph.children.toArray()
            node.children.clear()
            for (child in children) { child.parent = Some(node); node.children.add(child) }
        }
    }
    public func updated(data: TaskListEditingData, span: SourceSpan, tight!: ?Bool = None): TaskListPayload {
        var node = taskListShell(base, "", None)
        if (let Some(value) <- tight) {
            let list = (base as TaskListNode).getOrThrow()
            node = TaskListNode(list.id, span, value, list.baseIndent)
        }
        base.copyBaseTo(node); node.sourceSpan = span
        if (let Some(value) <- tight) { node.setBool("tight", value) }
        return TaskListPayload(node, data)
    }
}
public class TaskListEditingCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "gfm.task-list.v1" } }
    public func accepts(node: Node): Bool { return node is TaskListNode || node is TaskListItemNode }
    public func capturePayload(node: Node, _: SourceVersionIdentity): ?SyntaxNodePayload {
        let data = if (let list: TaskListNode <- node) { list.editingData }
            else { (node as TaskListItemNode).getOrThrow().editingData }
        return data.map({ value => (TaskListPayload(node, value) as SyntaxNodePayload).getOrThrow() })
    }
    public func createShallow(node: Node): Node { return taskListShell(node, node.literal, None) }
}
public func registerTaskListEditingCodecs(codec: NodeCodec): Unit { codec.register(TaskListEditingCodec()) }

// Canonical marker/newline spelling has a monotone physical relation, but does
// not claim that synthetic interior bytes spell physical source characters.
private class TaskListRawToken <: InlineTextView {
    public TaskListRawToken(private let identity: SourceVersionIdentity, private let text: String,
        private let first: Int64, private let last: Int64) {}
    public prop source: SourceVersionIdentity { get() { return identity } }
    public prop mappingIdentity: String { get() { return "task-list.token:${first}:${last}" } }
    public prop byteLength: Int64 { get() { return text.size } }
    public func readByte(at: Int64): Byte { return text[at] }
    public func sliceBytes(a: Int64, b: Int64): String { return text[a..b] }
    public func runeOffsetAtByte(at: Int64): Int64 {
        var count: Int64 = 0; for (_ in text[..at].runes()) { count += 1 }; return count
    }
    public func mapByte(at: Int64, affinity: AnchorAffinity): ?SourceAnchor {
        if (at < 0 || at > byteLength) { return None }
        return Some(SourceAnchor(identity, if (at < byteLength) { first } else { last }, affinity: affinity))
    }
}
public func taskListRawView(context: BlockEditingContext, item: TaskListItemData, last: Bool, id: Int64): MappedInlineTextView {
    let parts = ArrayList<InlineTextView>()
    let prefix = TextRenderUtils.indentSpaces(item.indent) + String.fromUtf8([item.marker]) +
        if (item.checked) { " [x] " } else { " [ ] " }
    let rawStart = item.firstLineSpan.endByte - item.leadingContent.size
    parts.add(TaskListRawToken(context.source.identity, prefix, item.firstLineSpan.startByte, rawStart))
    parts.add(RopeInlineTextView(context.source, rawStart, item.firstLineSpan.endByte))
    var end = item.firstLineSpan.endByte
    for (line in item.continuationLines) {
        parts.add(TaskListRawToken(context.source.identity, "\n", end, line.span.startByte))
        parts.add(RopeInlineTextView(context.source, line.span.endByte - line.text.size, line.span.endByte))
        end = line.span.endByte
    }
    if (!last || item.endsWithTerminator()) {
        let line = context.source.coordinateAtByte(end).getOrThrow().line
        parts.add(TaskListRawToken(context.source.identity, "\n", end, context.source.byteAtLineColumn(line + 1, 0) ?? end))
    }
    return MappedInlineTextView(parts.toArray(), context.source.identity, "task-list.item:${id}")
}
