// Adapted from upstream, src/diagrams/git/{parser,db}.ts (MIT).
package mermaid4cj

import mermaid4cj.core.*
import std.convert.*
import std.collection.{ArrayList, HashMap}

internal class GitCommit {
    GitCommit(let id: String, let message: String, let seq: Int64, let kind: Int64, let tags: Array<String>,
        let parents: Array<String>, let branch: String, let customType!: ?Int64 = None, let named!: Bool = false) {}
}

internal class GitModel {
    let commits = HashMap<String, GitCommit>()
    let history = ArrayList<GitCommit>()
    let branches = HashMap<String, String>()
    let lanes = ArrayList<String>()
    let orders = HashMap<String, Float64>()
    let warnings = ArrayList<String>()
    var direction = "LR"
    var title = ""
    var current: String
    var head = ""
    var seq: Int64 = 0
    GitModel(mainBranch: String, order: Float64) {
        current = mainBranch
        branches[mainBranch] = ""
        lanes.add(mainBranch)
        orders[mainBranch] = order
    }
    func nextId(): String {
        var salt = seq + 1
        while (true) {
            var number = Int64((UInt64(salt & 0xffffffff) * 0x9e3779b1) & 0xffffffff)
            var digits = ""
            for (_ in 0..8) {
                let digit = number & 15
                digits = "0123456789abcdef"[digit..digit+1] + digits
                number = number >> 4
            }
            let id = "${seq}-" + digits[0..7]
            if (!commits.contains(id)) { return id }
            salt += 0x9e3779b1
        }
        throw Exception("Exhausted git commit IDs")
    }
    func add(id: String, message: String, kind: Int64, tags: Array<String>, other!: ?String = None,
        customType!: ?Int64 = None, named!: Bool = false): Unit {
        let parents = ArrayList<String>()
        if (!head.isEmpty()) {
            parents.add(head)
            if (let Some(p) <- other) { parents.add(p) }
        }
        let node = GitCommit(id, message, seq, kind, tags, parents.toArray(), current, customType: customType, named: named)
        if (commits.contains(id)) { warnings.add("Commit ID ${id} already exists") }
        history.add(node)
        commits[id] = node
        head = id
        branches[current] = id
        seq++
    }
    func checkout(name: String): Unit {
        if (!branches.contains(name)) {
            throw Exception("Trying to checkout branch which is not yet created. (Help try using \"branch ${name}\")")
        }
        current = name
        head = branches[name]
    }
    func branch(name: String, order: Float64): Unit {
        if (branches.contains(name)) {
            throw Exception("Trying to create an existing branch. (Help: Either use a new name if you want create a new branch or try using \"checkout ${name}\")")
        }
        var index = lanes.size
        while (index > 0 && orders[lanes[index-1]] > order) { index-- }
        lanes.add(name, at: index)
        orders[name] = order
        branches[name] = head
        checkout(name)
    }
    func merge(name: String, id: String, kind: ?Int64, tags: Array<String>): Unit {
        let other = branches.get(name) ?? ""
        if (!head.isEmpty() && !other.isEmpty() && commits[head].branch == name) {
            throw Exception("Cannot merge branch '${name}' into itself.")
        }
        if (current == name) { throw Exception("Incorrect usage of \"merge\". Cannot merge a branch to itself") }
        if (head.isEmpty()) { throw Exception("Incorrect usage of \"merge\". Current branch (${current})has no commits") }
        if (!branches.contains(name)) { throw Exception("Incorrect usage of \"merge\". Branch to be merged (${name}) does not exist") }
        if (other.isEmpty()) { throw Exception("Incorrect usage of \"merge\". Branch to be merged (${name}) has no commits") }
        if (head == other) { throw Exception("Incorrect usage of \"merge\". Both branches have same head") }
        if (!id.isEmpty() && commits.contains(id)) {
            throw Exception("Incorrect usage of \"merge\". Commit with id:${id} already exists, use different custom id")
        }
        add(if (id.isEmpty()) { nextId() } else { id }, "merged branch ${name} into ${current}", 3,
            tags, other: other, customType: kind, named: !id.isEmpty())
    }
    func pick(id: String, parent: String, tags: Array<String>): Unit {
        let node = commits.get(id).getOrDefault({=> throw Exception("Incorrect usage of \"cherryPick\". Source commit id should exist and provided")})
        if (!parent.isEmpty() && !node.parents.contains(parent)) {
            throw Exception("Invalid operation: The specified parent commit is not an immediate parent of the cherry-picked commit.")
        }
        if (node.kind == 3 && parent.isEmpty()) {
            throw Exception("Incorrect usage of cherry-pick: If the source commit is a merge commit, an immediate parent commit must be specified.")
        }
        if (node.branch == current) { throw Exception("Incorrect usage of \"cherryPick\". Source commit is already on current branch") }
        if (head.isEmpty()) { throw Exception("Incorrect usage of \"cherry-pick\". Current branch (${current})has no commits") }
        let labels = if (tags.isEmpty()) {
            ["cherry-pick:" + id + (if (node.kind == 3) { "|parent:" + parent } else { "" })]
        } else { tags }
        add(nextId(), "cherry-picked ${node.message} into ${current}", 4, labels, other: id)
    }
}

internal func gitWord(b: UInt8): Bool {
    return (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || (b >= 48 && b <= 57) || b == 95
}

private class GitReader {
    let source: String
    var at: Int64 = 0
    var start: Int64 = 0
    var token = ""
    var value = ""
    GitReader(source: String) { this.source = source; next() }
    func fail(expected: String, lexical!: Bool = false): Nothing {
        let prefix = source[0..start]
        let lines = prefix.split("\n", removeEmpty: false)
        let line = source.split("\n", removeEmpty: false)[lines.size-1]
        var col: Int64 = 0
        for (r in lines[lines.size-1].runes()) { col += if (UInt32(r) >= 65536) { 2 } else { 1 } }
        let snippet = line+"\n"+String.fromUtf8(Array<UInt8>(col,repeat: 45))+"^"
        if (lexical) { throw Exception("Lexical error on line ${lines.size}. Unrecognized text.\n${snippet}") }
        let actual = if (token.isEmpty()) { "end of input" } else { "`"+source[start..at]+"`" }
        throw Exception("Parse error on line ${lines.size}:\n${snippet}\nExpecting ${expected} but found ${actual}.")
    }
    func next(): Unit {
        while (at < source.size) {
            let c = source[at]
            if (c == 32 || c == 9 || c == 13) { at++; continue }
            if (c == 37 && at+1 < source.size && source[at+1] == 37) {
                while (at < source.size && source[at] != 10) { at++ }
                continue
            }
            break
        }
        start = at
        value = ""
        token = ""
        if (at == source.size) { return }
        let c = source[at]
        if (c == 10 || c == 58) {
            at++; token = source[start..at]; value = token; return
        }
        if (c == 34 || c == 39) {
            at++
            var from = at
            while (at < source.size && source[at] != c) {
                if (source[at] != 92) { at++; continue }
                value += source[from..at]
                at++
                if (at == source.size) { fail("STRING",lexical: true) }
                let esc = source[at]
                value += match (esc) {
                    case 110 => "\n"
                    case 114 => "\r"
                    case 116 => "\t"
                    case 98 => "\u{8}"
                    case 102 => "\u{c}"
                    case 118 => "\u{b}"
                    case 48 => "\u{0}"
                    case _ => ""
                }
                if ("nrtbfv0".toArray().contains(esc)) { at++; from = at } else { from = at; at++ }
            }
            if (at == source.size) { fail("STRING",lexical: true) }
            value += source[from..at]
            at++; token = "STRING"; return
        }
        if (!gitWord(c)) { fail("a gitGraph token",lexical: true) }
        at++
        while (at < source.size && (gitWord(source[at]) || source[at] == 45 || source[at] == 46 || source[at] == 47)) { at++ }
        while (source[at-1] == 46 || source[at-1] == 47) { at-- }
        value = source[start..at]
        if (at < source.size && source[at] == 58 && ["gitGraph","order","parent","type","msg","tag","id"].contains(value)) {
            at++; value += ":"; token = value; return
        }
        if (value == "title" && (at == source.size || source[at] == 32 || source[at] == 9 || source[at] == 10)) {
            let begin = at
            while (at < source.size && source[at] != 10 && !(source[at] == 37 && at+1 < source.size && source[at+1] == 37)) { at++ }
            token = "title"; value = source[begin..at].trimAscii(); return
        }
        if (c >= 48 && c <= 57) {
            var q = start+1
            if (c != 48) {
                while (q < source.size && source[q] >= 48 && source[q] <= 57) { q++ }
                if (q < source.size && source[q] == 46) {
                    if (q == start+1) { token = "REFERENCE"; return }
                    q--
                }
            }
            at = q; value = source[start..at]; token = "INT"; return
        }
        token = if (["gitGraph","commit","branch","merge","checkout","switch","cherry-pick","HIGHLIGHT","NORMAL","REVERSE","LR","TB","BT"].contains(value)) { value } else { "REFERENCE" }
    }
    func take(): String { let old = value; next(); return old }
    func expect(kind: String): String { if (token != kind) { fail("token of type '${kind}'") }; return take() }
    func name(): String { if (token != "REFERENCE" && token != "STRING") { fail("a branch name") }; return take() }
}

internal func parseGitGraph(context: MermaidSourceContext, mainBranch: String, mainOrder: Float64): GitModel {
    let model = GitModel(mainBranch, mainOrder)
    model.title = context.metadata.title ?? ""
    let r = GitReader(context.body)
    while (r.token == "\n") { r.next() }
    if (r.token == "gitGraph:") { r.next() } else {
        r.expect("gitGraph")
        if (["LR","TB","BT"].contains(r.token)) { model.direction = r.take(); r.expect(":") }
        else if (r.token == ":") { r.next() }
    }
    while (!r.token.isEmpty()) {
        if (r.token == "\n") { r.next(); continue }
        let op = r.token
        if (op == "title") { model.title = r.take() }
        else if (op == "branch") {
            r.next(); let name = r.name()
            var order = 0.0
            if (r.token == "order:") { r.next(); order = Float64.parse(r.expect("INT")) }
            model.branch(name, order)
        } else if (op == "checkout" || op == "switch") {
            r.next(); model.checkout(r.name())
        } else if (op == "commit" || op == "merge" || op == "cherry-pick") {
            r.next()
            let name = if (op == "merge") { r.name() } else { "" }
            var id = ""; var message = ""; var parent = ""
            var kind: ?Int64 = None
            let tags = ArrayList<String>()
            while (!r.token.isEmpty() && r.token != "\n") {
                let field = r.token
                if (field == "STRING" && op == "commit") { message = r.take(); continue }
                if (field == "type:" && op != "cherry-pick") {
                    r.next()
                    if (!["NORMAL","REVERSE","HIGHLIGHT"].contains(r.token)) { r.fail("NORMAL, REVERSE, or HIGHLIGHT") }
                    let value = r.take()
                    kind = if (value == "NORMAL") { 0 } else if (value == "REVERSE") { 1 } else { 2 }
                    continue
                }
                if (field == "id:") { r.next(); id = r.expect("STRING") }
                else if (field == "tag:") { r.next(); tags.add(r.expect("STRING")) }
                else if (field == "msg:" && op == "commit") { r.next(); message = r.expect("STRING") }
                else if (field == "parent:" && op == "cherry-pick") { r.next(); parent = r.expect("STRING") }
                else { r.fail("a line break or the end of input") }
            }
            if (op == "commit") { model.add(if (id.isEmpty()) { model.nextId() } else { id }, message, kind ?? 0, tags.toArray()) }
            else if (op == "merge") { model.merge(name, id, kind, tags.toArray()) }
            else { model.pick(id, parent, tags.toArray()) }
        } else { r.fail("a statement, a title, or a line break") }
        if (!r.token.isEmpty() && r.token != "\n") { r.fail("a line break or the end of input") }
    }
    return model
}
