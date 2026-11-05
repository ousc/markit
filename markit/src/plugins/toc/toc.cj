package markit.plugins.toc

import std.collection.ArrayList
import markit.core.nodes.{Node, TextNode}
import markit.core.document.PersistentDocumentVersion
import markit.plugins.standard.block.heading.HeadingNode
import markit.utils.slug

public class Toc {
    public static func parse(document: PersistentDocumentVersion, title!: String = "Table of Contents",
        minLevel!: Int64 = 1, maxLevel!: Int64 = 6): TocNode {
        return parse(HeadingQuerySnapshot(document), title: title, minLevel: minLevel, maxLevel: maxLevel)
    }
    public static func parse(query: HeadingQuerySnapshot, title!: String = "Table of Contents",
        minLevel!: Int64 = 1, maxLevel!: Int64 = 6): TocNode {
        let result = TocNode(title: title)
        buildValueHierarchy(result, filteredValues(query, minLevel, maxLevel), true)
        return result
    }
    public static func extractHeadingList(document: PersistentDocumentVersion): ArrayList<(String, Int64)> {
        let result = ArrayList<(String, Int64)>()
        for (value in HeadingQuerySnapshot(document).values) { result.add((value.text, value.level)) }
        return result
    }
    public static func extractDetailedHeadingList(document: PersistentDocumentVersion,
        minLevel!: Int64 = 1, maxLevel!: Int64 = 6): ArrayList<(String, Int64, String, String)> {
        let result = ArrayList<(String, Int64, String, String)>()
        for (value in filteredValues(HeadingQuerySnapshot(document), minLevel, maxLevel)) {
            result.add((value.text, value.level, value.number, value.anchorId))
        }
        return result
    }
    public static func generateTextToc(document: PersistentDocumentVersion, indent!: String = "  "): String {
        return valueTextToc(HeadingQuerySnapshot(document).values, indent)
    }
    private static func filteredValues(query: HeadingQuerySnapshot, minLevel: Int64,
        maxLevel: Int64): Array<HeadingQueryValue> {
        let result = ArrayList<HeadingQueryValue>()
        for (value in query.values) { if (value.level >= minLevel && value.level <= maxLevel) { result.add(value) } }
        return result.toArray()
    }
    public static func parse(
        document: Node,
        title!: String = "Table of Contents",
        minLevel!: Int64 = 1,
        maxLevel!: Int64 = 6
    ): TocNode {
        let tocNode = TocNode(title: title)
        let headings = extractHeadings(document, minLevel, maxLevel)
        buildHierarchy(tocNode, headings)
        return tocNode
    }

    public static func extractHeadingList(document: Node): ArrayList<(String, Int64)> {
        let result = ArrayList<(String, Int64)>()
        for (heading in extractHeadings(document, 1, 6)) {
            let text = extractHeadingText(heading)
            result.add((text, heading.level))
        }
        return result
    }

    public static func extractDetailedHeadingList(
        document: Node,
        minLevel!: Int64 = 1,
        maxLevel!: Int64 = 6
    ): ArrayList<(String, Int64, String, String)> {
        return detailedHeadings(extractHeadings(document, minLevel, maxLevel))
    }
    private static func detailedHeadings(headings: ArrayList<HeadingNode>): ArrayList<(String, Int64, String, String)> {
        let result = ArrayList<(String, Int64, String, String)>()
        for (heading in headings) {
            let text = extractHeadingText(heading)
            let number = heading.string("number") ?? ""
            let id = headingId(heading, text)
            result.add((text, heading.level, number, id))
        }
        return result
    }

    public static func generateTextToc(document: Node, indent!: String = "  "): String {
        return textToc(extractHeadings(document, 1, 6), indent)
    }
    private static func headingValues(headings: ArrayList<HeadingNode>): Array<HeadingQueryValue> {
        return Array<HeadingQueryValue>(headings.size, { at =>
            let heading = headings[at]; let text = extractHeadingText(heading)
            HeadingQueryValue(heading.id, heading.level, text, headingId(heading, text), heading.string("number") ?? "")
        })
    }
    private static func textToc(headings: ArrayList<HeadingNode>, indent: String): String {
        return valueTextToc(headingValues(headings), indent)
    }
    private static func valueTextToc(headings: Array<HeadingQueryValue>, indent: String): String {
        if (headings.isEmpty()) { return "" }
        var minLevel = headings[0].level
        for (heading in headings) { if (heading.level < minLevel) { minLevel = heading.level } }
        let out = StringBuilder()
        for (heading in headings) {
            appendRepeat(out, indent, heading.level - minLevel); out.append("- ")
            if (!heading.number.isEmpty()) { out.append(heading.number); out.append(" ") }
            out.append(heading.text); out.append("\n")
        }
        return out.toString()
    }

    private static func extractHeadings(
        node: Node,
        minLevel: Int64,
        maxLevel: Int64
    ): ArrayList<HeadingNode> {
        let headings = ArrayList<HeadingNode>()
        if (node.string("render") == Some("false")) {
            return headings
        }

        if (let heading: HeadingNode <- node) {
            if (heading.level >= minLevel && heading.level <= maxLevel) {
                headings.add(heading)
            }
        }

        for (child in node.children) {
            for (heading in extractHeadings(child, minLevel, maxLevel)) {
                headings.add(heading)
            }
        }
        return headings
    }

    private static func buildHierarchy(tocNode: TocNode, headings: ArrayList<HeadingNode>, editing!: Bool = false): Unit {
        buildValueHierarchy(tocNode, headingValues(headings), editing)
    }
    private static func buildValueHierarchy(tocNode: TocNode, headings: Array<HeadingQueryValue>, editing: Bool): Unit {
        let stack = ArrayList<TocItem>()
        for (heading in headings) {
            let item = TocItem(heading.text, heading.level, heading.anchorId, number: heading.number,
                id: if (editing) { heading.nodeId } else { 0 })
            while (!stack.isEmpty() && stack[stack.size - 1].level >= item.level) { stack.remove(at: stack.size - 1) }
            if (stack.isEmpty()) { tocNode.addItem(item) } else { stack[stack.size - 1].addChild(item) }
            stack.add(item)
        }
    }

    private static func extractHeadingText(heading: HeadingNode): String {
        let sb = StringBuilder()
        for (child in heading.children) {
            appendText(child, sb)
        }
        return sb.toString()
    }

    private static func appendText(node: Node, sb: StringBuilder): Unit {
        if (node.string("render") == Some("false")) {
            return
        }
        if (let text: TextNode <- node) {
            sb.append(text.content)
            return
        }
        if (!node.literal.isEmpty() && node.children.isEmpty()) {
            sb.append(node.literal)
            return
        }
        for (child in node.children) {
            appendText(child, sb)
        }
    }

    private static func headingId(heading: HeadingNode, text: String): String {
        if (!heading.slug.isEmpty()) {
            return heading.slug
        }
        return slug(text)
    }

    private static func appendRepeat(sb: StringBuilder, value: String, count: Int64): Unit {
        for (_ in 0..count) {
            sb.append(value)
        }
    }
}
