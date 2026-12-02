// Architecture grammar and population order from upstream (MIT).
package mermaid4cj

import std.collection.{ArrayList, HashMap, HashSet}
import std.regex.Regex

internal class ArchItem {
    ArchItem(let kind: String, let id: String, let parent: String, let icon: String,
        let iconText: String, let title: String) {}
}
internal class ArchEdge {
    ArchEdge(let lhs: String, let rhs: String, let a: Int64, let b: Int64,
        let leftGroup: Bool, let rightGroup: Bool, let leftArrow: Bool, let rightArrow: Bool,
        let title: String) {}
}
internal class ArchModel {
    var title = ""
    var accTitle = ""
    var accDescr = ""
    let groups = ArrayList<ArchItem>()
    let nodes = ArrayList<ArchItem>()
    let edges = ArrayList<ArchEdge>()
    let hints = ArrayList<(Bool, Array<String>)>()
    let groupIndex = HashMap<String, Int64>()
    let nodeIndex = HashMap<String, Int64>()
}

private let archIdentifier = Regex("^[A-Za-z0-9_](?:[-A-Za-z0-9_]*[A-Za-z0-9_])?")
private let archIcon = Regex("^\\([A-Za-z0-9_:-]+\\)")
private let archString = Regex("^(\"([^\"\\\\]|\\\\.)*\"|'([^'\\\\]|\\\\.)*')")
private let archLabel = Regex("^\\[(?:\"([^\"\\\\]|\\\\.)*\"|'([^'\\\\]|\\\\.)*'|[^\\[\\]\\r\\n]+)\\]")
private let archMeta = Regex("^(accDescr(?:[ \\t]*:[^\\r\\n]*|[ \\t\\r\\n]*\\{[^}]*\\})|accTitle[ \\t]*:[^\\r\\n]*|title(?:[ \\t][^\\r\\n]*|(?![-A-Za-z0-9_])))")

private class ArchReader {
    let source: String
    var pos: Int64 = 0
    var token = ""
    var value = ""
    ArchReader(source: String) { this.source = source; next() }
    func fail(expected: String): Nothing {
        throw IllegalArgumentException("architecture: expected " + expected + " near byte " + pos.toString())
    }
    func next(): Unit {
        while (pos < source.size) {
            let c = source[pos]
            if (c == b' ' || c == b'\t') { pos++; continue }
            if (c == b'%' && pos+1 < source.size && source[pos+1] == b'%') {
                pos = source.indexOf("\n", pos) ?? source.size
                continue
            }
            break
        }
        if (pos >= source.size) { token = ""; value = ""; return }
        let rest = source[pos..]
        let c = rest[0]
        if (rest.startsWith("\r\n") || c == b'\n') {
            token = "\n"; value = token; pos += if (c == b'\r') { 2 } else { 1 }; return
        }
        for (literal in ["{group}", "--", "-", ":", "<", ">"]) {
            if (rest.startsWith(literal)) {
                token = if (literal == "<" || literal == ">") { "arrow" } else { literal }
                value = literal; pos += literal.size; return
            }
        }
        if (c == b'L' || c == b'R' || c == b'T' || c == b'B') {
            token = "side"; value = rest[0..1]; pos++; return
        }
        let pattern = if (c == b'(') { archIcon } else if (c == b'[') { archLabel }
            else if (c == b'\'' || c == b'"') { archString } else { archMeta }
        if (let Some(hit) <- pattern.find(rest)) {
            value = hit.matchString()
            pos += value.size
            token = if (c == b'(') { "icon" } else if (c == b'[') { "label" }
                else if (c == b'\'' || c == b'"') { "string" } else { "meta" }
            return
        }
        if (let Some(hit) <- archIdentifier.find(rest)) {
            value = hit.matchString(); pos += value.size
            token = match (value) {
                case "architecture-beta" | "group" | "service" | "junction" | "align" | "column" | "row" | "in" => value
                case _ => "id"
            }
            return
        }
        fail("an architecture token")
    }
    func take(kind: String): String {
        if (token != kind) { fail(kind) }
        let result = value; next(); return result
    }
    func accept(kind: String): Bool {
        if (token != kind) { return false }
        next(); return true
    }
}
private func archTitle(raw: String): String {
    var s = raw[1..raw.size-1].trimAscii()
    if (s.size >= 2 && ((s.startsWith("\"") && s.endsWith("\"")) ||
        (s.startsWith("'") && s.endsWith("'")))) {
        s = s[1..s.size-1].replace("\\\"", "\"").replace("\\'", "'")
    }
    return s.trimAscii()
}
private func archSide(side: String): Int64 {
    return match (side) { case "L" => 0; case "R" => 1; case "T" => 2; case _ => 3 }
}
internal func parseArch(src: String, title: String): ArchModel {
    let model = ArchModel()
    model.title = title
    let r = ArchReader(src)
    let junctions = ArrayList<ArchItem>()
    while (r.accept("\n")) {}
    r.take("architecture-beta")
    while (r.token != "") {
        if (r.accept("\n")) { continue }
        let op = r.token
        if (op == "meta") {
            let text = r.take("meta").split("%%")[0]
            if (text.startsWith("title")) { model.title = text[5..].trimAscii() }
            else if (text.startsWith("accTitle")) { model.accTitle = text[(text.indexOf(":") ?? 0)+1..].trimAscii() }
            else if (let Some(at) <- text.indexOf("{")) { model.accDescr = text[at+1..text.size-1].trimAscii() }
            else { model.accDescr = text[(text.indexOf(":") ?? 0)+1..].trimAscii() }
        } else if (op == "group" || op == "service" || op == "junction") {
            r.next()
            let id = r.take("id")
            var icon = ""; var iconText = ""; var label = ""
            if (op != "junction") {
                if (r.token == "icon") { let s = r.take("icon"); icon = s[1..s.size-1] }
                else if (op == "service" && r.token == "string") {
                    let s = r.take("string")
                    iconText = s[1..s.size-1].replace("\\n", "\n").replace("\\t", "\t").replace("\\\"", "\"").replace("\\'", "'").replace("\\\\", "\\")
                }
                if (r.token == "label") { label = archTitle(r.take("label")) }
            }
            let parent = if (r.accept("in")) { r.take("id") } else { "" }
            let entry = ArchItem(op, id, parent, icon, iconText, label)
            if (op == "group") { model.groups.add(entry) }
            else if (op == "service") { model.nodes.add(entry) } else { junctions.add(entry) }
        } else if (op == "align") {
            r.next()
            let row = r.token == "row"
            if (!row && r.token != "column") { r.fail("row or column") }
            r.next()
            let members = ArrayList<String>(); members.add(r.take("id")); members.add(r.take("id"))
            while (r.token == "id") { members.add(r.take("id")) }
            model.hints.add((row, members.toArray()))
        } else {
            let a = r.take("id"); let ga = r.accept("{group}"); r.take(":")
            let sa = archSide(r.take("side")); let aa = r.accept("arrow")
            var label = ""
            if (!r.accept("--")) { r.take("-"); label = archTitle(r.take("label")); r.take("-") }
            let ab = r.accept("arrow"); let sb = archSide(r.take("side")); r.take(":")
            let b = r.take("id"); let gb = r.accept("{group}")
            model.edges.add(ArchEdge(a,b,sa,sb,ga,gb,aa,ab,label))
        }
        if (r.token != "" && r.token != "\n") { r.fail("line break") }
    }
    for (v in junctions) { model.nodes.add(v) }
    for (items in [model.groups, model.nodes]) {
        for ((i, v) in items.toArray().enumerate()) {
            if (model.groupIndex.contains(v.id) || model.nodeIndex.contains(v.id)) { r.fail("a unique id: " + v.id) }
            if (v.parent != "" && !model.groupIndex.contains(v.parent)) { r.fail("a previously declared parent group: " + v.parent) }
            if (v.kind == "group") { model.groupIndex[v.id] = i } else { model.nodeIndex[v.id] = i }
        }
    }
    for (edge in model.edges) {
        if (!model.nodeIndex.contains(edge.lhs) || !model.nodeIndex.contains(edge.rhs)) { r.fail("an existing edge endpoint") }
        let parent = model.nodes[model.nodeIndex[edge.lhs]].parent
        if ((edge.leftGroup || edge.rightGroup) && parent != "" && parent == model.nodes[model.nodeIndex[edge.rhs]].parent) {
            r.fail("an edge crossing the group boundary")
        }
    }
    for ((_, ids) in model.hints) {
        let seen = HashSet<String>()
        for (id in ids) {
            if (!model.nodeIndex.contains(id) || !seen.add(id)) { r.fail("distinct service or junction alignment members") }
        }
    }
    return model
}
