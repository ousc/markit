package mermaid4cj

import std.collection.ArrayList
import std.regex.Regex

// Stateful scanner shared by upstream Mindmap and Kanban (the renderer common/outline.ts).
// Quoted descriptions and quoted metadata may contain shape delimiters and line breaks.
internal class KanbanLexeme {
    KanbanLexeme(let kind: String, let text: String, let offset: Int64) {}
}

private let kanbanBreak = Regex("\\n\\s*")

internal func kanbanOutline(source: String): Array<KanbanLexeme> {
    let src = source.trimAsciiStart() + "\n"
    let lower = src.toAsciiLower()
    let out = ArrayList<KanbanLexeme>()
    var p: Int64 = 0
    var state = "initial"
    func emit(kind: String, stop: Int64, next: String): Unit {
        out.add(KanbanLexeme(kind, src[p..stop], p))
        p = stop
        state = next
    }
    func ahead(s: String): Bool {
        return src[p..].startsWith(s)
    }
    func line(from: Int64): Int64 {
        return src.indexOf("\n", from) ?? src.size
    }
    while (p < src.size) {
        let c = src[p]
        let d = if (p + 1 < src.size) {
            src[p + 1]
        } else {
            0u8
        }
        if (state == "initial") {
            var w = p
            while (w < src.size && src[w] <= 32) {
                w++
            }
            if (ahead("@{")) {
                out.add(KanbanLexeme("data", "", p));
                p += 2
                state = "data"
            } else if (w + 2 <= src.size && src[w..].startsWith("%%")) {
                emit("empty", line(w), "initial")
            } else if (w > p) {
                let nextBreak = line(p)
                if (nextBreak >= w) {
                    emit("indent", w, "initial")
                } else {
                    var last = w - 1
                    while (last > p && src[last] != b'\n') {
                        last--
                    }
                    if (last > p) {
                        emit("empty", last + 1, "initial")
                    } else {
                        emit("nl", p + 1, "initial")
                    }
                }
            } else if (lower[p..].startsWith("kanban") && (p + 6 == src.size || !kanbanWord(src[p + 6]))) {
                emit("kanban", p + 6, "initial")
            } else if (ahead(":::")) {
                p += 3
                state = "class"
            } else if (lower[p..].startsWith("::icon(")) {
                p += 7
                state = "icon"
            } else if (ahead("-)") || ahead("(-") || ahead("((") || ahead("))") || ahead("{{")) {
                emit("open", p + 2, "node")
            } else if (c == b')' || c == b'(' || c == b'[') {
                emit("open", p + 1, "node")
            } else {
                var e = p
                while (e < src.size && src[e] != b'(' && src[e] != b'[' && src[e] != b'\n' && src[e] != b')' &&
                        src[e] != b'{' && src[e] != b'}' && src[e] != b'@') {
                    e++
                }
                if (e == p) {
                    break
                }
                emit("id", e, "initial")
            }
        } else if (state == "node") {
            if (c == b'"') {
                if (d == 0x60) {
                    p += 2
                    state = "markdown"
                } else {
                    p++;
                    state = "quote"
                }
            } else if (c == b'(' || c == b')') {
                emit("close", if (d == c || (c == b'(' && d == b'-')) {
                    p + 2
                } else {
                    p + 1
                }, "initial")
            } else if (c == b']') {
                emit("close", p + 1, "initial")
            } else if (ahead("}}") || ahead("-)")) {
                emit("close", p + 2, "initial")
            } else {
                var e = p
                if (c == b'}') {
                    e = line(p)
                } else {
                    while (e < src.size && src[e] != b')' && src[e] != b']' && src[e] != b'(' && src[e] != b'}') {
                        e++
                    }
                }
                if (e == p) {
                    break
                };
                emit("label", e, "node")
            }
        } else if (state == "quote") {
            if (c == b'"') {
                p++;
                state = "node"
            } else {
                emit("label", src.indexOf("\"", p) ?? src.size, "quote")
            }
        } else if (state == "markdown") {
            if (c == 0x60 && d == b'"') {
                p += 2
                state = "node"
            } else {
                var e = p
                while (e < src.size && src[e] != 0x60 && src[e] != b'"') {
                    e++
                }
                if (e == p) {
                    break
                };
                emit("label", e, "markdown")
            }
        } else if (state == "class") {
            if (c == b'\n') {
                p++;
                state = "initial"
            } else {
                emit("class", line(p), "initial")
            }
        } else if (state == "icon") {
            if (c == b')') {
                p++;
                state = "initial"
            } else {
                emit("icon", src.indexOf(")", p) ?? src.size, "icon")
            }
        } else if (state == "data") {
            if (c == b'"') {
                emit("data", p + 1, "dataQuote")
            } else if (c == b'}') {
                p++;
                state = "initial"
            } else {
                var e = p
                while (e < src.size && src[e] != b'}' && src[e] != b'^' && src[e] != b'"') {
                    e++
                }
                if (e == p) {
                    break
                };
                emit("data", e, "data")
            }
        } else {
            if (c == b'"') {
                emit("data", p + 1, "data")
            } else {
                let end = src.indexOf("\"", p) ?? src.size
                out.add(KanbanLexeme("data", kanbanBreak.replaceAll(src[p..end], "<br/>"), p));
                p = end
            }
        }
    }
    if (p < src.size) {
        out.add(KanbanLexeme("invalid", "", p))
    } else if (state == "initial") {
        out.add(KanbanLexeme("eof", "", p))
    }
    out.add(KanbanLexeme("end", "", p))
    return out.toArray()
}

private func kanbanWord(c: UInt8): Bool {
    return (c >= b'a' && c <= b'z') || (c >= b'A' && c <= b'Z') || (c >= b'0' && c <= b'9') || c == b'_'
}
