// Adapted from upstream, src/diagrams/{timeline,journey}/{lexer,parser,db}.ts.
package mermaid4cj

import mermaid4cj.core.*
import std.collection.{ArrayList,HashSet}
import std.convert.*
import std.sort.sort

internal class HistoryPeriod {
    let events = ArrayList<String>()
    HistoryPeriod(let text: String, let section: Int64) {}
}
internal class JourneyStep {
    JourneyStep(let task: String, let section: String, let score: Float64, let people: Array<String>) {}
}
internal class HistoryChart {
    var title = ""
    var down = false
    let sections = ArrayList<String>()
    let periods = ArrayList<HistoryPeriod>()
    let tasks = ArrayList<JourneyStep>()
    func actors(): Array<String> {
        let set = HashSet<String>()
        for (step in tasks) { for (name in step.people) { if (!name.isEmpty()) { set.add(name) } } }
        let list = ArrayList<String>(set)
        sort(list)
        return list.toArray()
    }
}
private func historySpace(b: UInt8): Bool { return b == 32 || (b >= 9 && b <= 13) }
private class HistoryLexer {
    var at: Int64 = 0
    var start: Int64 = 0
    var token = ""
    var value = ""
    var source: String
    let lower: String
    HistoryLexer(text: String, let journey: Bool) {
        source = text.trimAscii()
        lower = source.toAsciiLower()
        next()
    }
    func byte(i: Int64): UInt8 { return if (i < source.size) { source[i] } else { 0 } }
    func has(i: Int64, word: String): Bool {
        if (i+word.size > source.size) { return false }
        for (k in 0..word.size) { if (lower[i+k] != word[k]) { return false } }
        return true
    }
    func lineEnd(p: Int64): Int64 {
        var q = p
        while (q < source.size && byte(q) != 10) { q++ }
        return q
    }
    func textEnd(p: Int64, colon: Bool): Int64 {
        var q = p
        while (q < source.size) {
            let b = source[q]
            if (b == 35 || b == 10 || (journey && b == 59) || (colon && b == 58)) { break }
            q++
        }
        return q
    }
    func emit(kind: String, e: Int64): Unit { value = source[at..e]; token = kind; at = e }
    func next(): Unit {
        while (at < source.size) {
            let b = byte(at)
            if (b == 35 || (b == 37 && byte(at+1) != 123)) { at = lineEnd(at); continue }
            if (b == 10) { break }
            if (historySpace(b)) {
                at++
                while (at < source.size && historySpace(byte(at))) { at++ }
                continue
            }
            break
        }
        start = at
        if (at == source.size) { token = "EOF"; value = ""; return }
        let b = byte(at)
        if (b == 10) { var q = at+1; while (byte(q) == 10) { q++ }; emit("NEWLINE",q); return }
        if (!journey && has(at,"timeline")) {
            var q = at+8
            while (byte(q) == 32 || byte(q) == 9) { q++ }
            if (q > at+8 && (has(q,"lr") || has(q,"td")) && !gitWord(byte(q+2))) {
                emit(if (has(q,"td")) { "timeline_td" } else { "timeline_lr" },q+2); return
            }
            if (!gitWord(byte(at+8))) { emit("timeline",at+8); return }
        }
        if (journey && has(at,"journey") && !gitWord(byte(at+7))) { emit("journey",at+7); return }
        if (has(at,"title")) {
            var q = at+5
            while (byte(q) != 10 && historySpace(byte(q))) { q++ }
            if (q == source.size || byte(q) == 10) { at = q; next(); return }
            if (byte(at+5) != 13 && historySpace(byte(at+5))) {
                let end = if (journey) { textEnd(at+6,false) } else { lineEnd(at+6) }
                if (!journey || end > at+6) { emit("title",end); return }
            }
        }
        if (has(at,"acctitle") || has(at,"accdescr")) {
            var q = at+8
            while (historySpace(byte(q))) { q++ }
            if (byte(q) == 58) { emit("metadata",lineEnd(q+1)); return }
            if (has(at,"accdescr") && byte(q) == 123) {
                while (q < source.size && byte(q) != 125) { q++ }
                emit("metadata",min(q+1,source.size)); return
            }
        }
        if (has(at,"section") && historySpace(byte(at+7))) {
            var q = at+8
            if (journey) { q = textEnd(q,true) }
            else { while (q < source.size && byte(q) != 58 && byte(q) != 10) { q++ } }
            if (q > at+8) { emit("section",q); return }
        }
        if (b == 58) {
            if (journey) {
                let q = textEnd(at+1,false)
                emit(if (q > at+1) { "taskData" } else { ":" },q); return
            }
            if (historySpace(byte(at+1))) {
                var q = at+2
                while (q < source.size && byte(q) != 10 && !(byte(q) == 58 && historySpace(byte(q+1)))) { q++ }
                if (q > at+2) { emit("event",q); return }
            }
            emit("INVALID",at+1); return
        }
        if (journey && b == 59) { emit("INVALID",at+1); return }
        emit(if (journey) { "taskName" } else { "period" },textEnd(at+1,true))
    }
    func fail(expected: String): Nothing {
        let lines = source[0..start].split("\n",removeEmpty: false)
        let line = source.split("\n",removeEmpty: false)[lines.size-1]
        let dash = String.fromUtf8(Array<UInt8>(lines[lines.size-1].size,repeat: 45))
        throw Exception("Parse error on line ${lines.size}:\n${line}\n${dash}^\nExpecting ${expected}, got '${token}'")
    }
}
internal func parseHistory(context: MermaidSourceContext, journey: Bool): HistoryChart {
    let model = HistoryChart()
    model.title = context.metadata.title ?? ""
    let r = HistoryLexer(context.body,journey)
    if (journey) {
        if (r.token != "journey") { r.fail("'journey'") }
    } else {
        if (!["timeline","timeline_td","timeline_lr"].contains(r.token)) { r.fail("'timeline', 'timeline_lr', 'timeline_td'") }
        model.down = r.token == "timeline_td"
    }
    r.next()
    var section = ""
    while (r.token != "EOF") {
        let val = r.value
        match (r.token) {
            case "NEWLINE" | "metadata" => ()
            case "title" => model.title = val[6..]
            case "section" => section = val[8..]; model.sections.add(section)
            case "period" => model.periods.add(HistoryPeriod(val,model.sections.size-1))
            case "event" =>
                if (model.periods.isEmpty()) { throw Exception("An event needs a time period before it.") }
                model.periods[model.periods.size-1].events.add(val[2..])
            case "taskName" =>
                r.next()
                if (r.token != "taskData") { r.fail("'taskData'") }
                let pieces = r.value[1..].split(":",removeEmpty: false)
                let scoreText = pieces[0].trimAscii()
                let score = if (scoreText.isEmpty()) { 0.0 } else { Float64.tryParse(scoreText) ?? Float64.NaN }
                let people = ArrayList<String>()
                if (pieces.size > 1) {
                    for (name in pieces[1].split(",",removeEmpty: false)) { people.add(name.trimAscii()) }
                }
                model.tasks.add(JourneyStep(val,section,score,people.toArray()))
            case _ =>
                let end = if (journey) { "'taskName'" } else { "'period', 'event'" }
                r.fail("'EOF', 'SPACE', 'NEWLINE', 'title', 'acc_title', 'acc_descr', 'acc_descr_multiline_value', 'section', "+end)
        }
        r.next()
    }
    return model
}
