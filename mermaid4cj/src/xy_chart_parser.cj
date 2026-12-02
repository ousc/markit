package mermaid4cj

import mermaid4cj.core.*
import std.collection.ArrayList
import std.convert.*
import std.regex.Regex

// Grammar and DB ported from upstream, src/diagrams/xychart/{lexer,parser,db}.ts.
internal class XyPlot {
    XyPlot(let bars: Bool, let title: String, let values: Array<Float64>, let labels: Array<String>, let count: Int64) {}
}

internal class XyModel {
    var title = ""
    var orientation = ""
    var xTitle = ""
    var yTitle = ""
    var categories = Array<String>()
    var band = true
    var xSet = false
    var x0 = 0.0
    var x1 = 1.0
    var ySet = false
    var y0 = 0.0
    var y1 = 1.0
    let plots = ArrayList<XyPlot>()
}

private class XyToken {
    XyToken(let kind: String, let value: String, let offset: Int64) {}
}

private let xyNumberLex = Regex("^[+-]?(?:[0-9]+(?:\\.[0-9]+)?|\\.[0-9]+)")

private func xyAsciiWord(c: UInt8): Bool {
    return (c >= b'A' && c <= b'Z') || (c >= b'a' && c <= b'z') || (c >= b'0' && c <= b'9') || c == b'_'
}

private func xyTokens(src: String): Array<XyToken> {
    let out = ArrayList<XyToken>()
    let states = ArrayList<String>()
    var state = "initial"
    var pos: Int64 = 0
    let lower = src.toAsciiLower()
    while (pos < src.size) {
        let c = src[pos]
        let start = pos
        if (c == b'%' && pos + 1 < src.size && src[pos + 1] == b'%') {
            pos = src.indexOf("\n", pos) ?? src.size
            continue
        }
        if (c == b'\r' || c == b'\n') {
            pos++
            if (c == b'\r' && pos < src.size && src[pos] == b'\n') {
                pos++
            }
            if ((state == "axis" || state == "data") && !states.isEmpty()) {
                state = states.remove(at: states.size - 1)
            }
            out.add(XyToken("eol", "", start))
            continue
        }
        if (c <= 32) {
            while (pos < src.size && src[pos] <= 32) {
                pos++
            }
            continue
        }
        var keyword = ""
        for (key in ["title", "xychart-beta", "xychart", "x-axis", "y-axis", "vertical", "horizontal", "line", "bar"]) {
            let end = pos + key.size
            if (end <= lower.size && lower[pos..].startsWith(key) && (key == "vertical" || key == "horizontal" || end == lower
                .size || !xyAsciiWord(lower[end]))) {
                keyword = key
                break
            }
        }
        if (!keyword.isEmpty()) {
            pos += keyword.size
            if (keyword == "x-axis" || keyword == "y-axis" || keyword == "bar" || keyword == "line") {
                states.add(state)
                state = if (keyword.endsWith("axis")) {
                    "axis"
                } else {
                    "data"
                }
            }
            out.add(XyToken(keyword, src[start..pos], start))
            continue
        }
        if (c == b'"') {
            pos++
            let end = src.indexOf("\"", pos) ?? src.size
            if (end > pos || end == src.size) {
                out.add(XyToken("str", src[pos..end], start))
            }
            pos = min(src.size, end + 1)
            continue
        }
        if (c == b'[' && (state == "axis" || state == "data")) {
            states.add(state)
            state = if (state == "axis") {
                "band"
            } else {
                "inner"
            }
        } else if (c == b']' && (state == "band" || state == "inner")) {
            state = states.remove(at: states.size - 1)
        } else if (state == "axis" && pos + 3 <= src.size && src[pos..pos + 3] == "-->") {
            pos += 3
            out.add(XyToken("arrow", "-->", start))
            continue
        } else if ((state == "axis" || state == "inner") && (c == b'.' || c == b'-' || c == b'+' || (c >= b'0' && c <=
            b'9'))) {
            if (let Some(m) <- xyNumberLex.find(src[pos..])) {
                let v = m.matchString()
                pos += v.size
                out.add(XyToken("number", v, start))
                continue
            }
        }
        if (xyAsciiWord(c) || c == b'+' || c == b'=' || c == b'*' || c == b'#' || c == b'.' || c == b'&' || c == b'-') {
            pos++
            while (pos < src.size && ((c >= b'a' && c <= b'z') || (c >= b'A' && c <= b'Z')) && ((src[pos] >= b'a' &&
                    src[pos] <= b'z') || (src[pos] >= b'A' && src[pos] <= b'Z'))) {
                pos++
            }
            out.add(XyToken("word", src[start..pos], start))
        } else if (c == b'[' || c == b']' || c == b',' || c == b';') {
            pos++
            let v = src[start..pos]
            out.add(XyToken(if (v == ";") {
                "eol"
            } else {
                v
            }, v, start))
        } else {
            out.add(XyToken("invalid", "", pos))
            break
        }
    }
    out.add(XyToken("end", "", pos))
    return out.toArray()
}

internal class XyParser {
    private let tokens: Array<XyToken>
    private let source: String
    private var i: Int64 = 0
    XyParser(source: String) {
        this.source = source
        tokens = xyTokens(source)
    }
    private func at(kind: String): Bool {
        return tokens[i].kind == kind
    }
    private func take(kind: String): String {
        if (!at(kind)) {
            fail("'" + xyTokenName(kind, "") + "'")
        }
        i++
        return tokens[i - 1].value
    }
    private func label(): String {
        if (at("str")) {
            return take("str").trimAscii()
        }
        if (!at("word")) { fail("'STR', 'ALPHA', 'NUM'") }
        let out = StringBuilder(take("word"))
        while (at("word")) {
            out.append(take("word"))
        }
        return out.toString()
    }
    func parse(title: String): XyModel {
        let model = XyModel()
        model.title = title
        while (at("eol") || at("xychart") || at("xychart-beta")) {
            i++
            if (at("horizontal") || at("vertical")) {
                model.orientation = tokens[i].value
                i++
            }
        }
        while (!at("end")) {
            if (at("title")) {
                i++;
                model.title = label()
            } else if (at("x-axis") || at("y-axis")) {
                let x = at("x-axis");
                i++
                let name = if (at("word") || at("str")) {
                    label()
                } else {
                    ""
                }
                if (x && at("[")) {
                    i++
                    let cats = ArrayList<String>()
                    cats.add(label())
                    while (at(",")) {
                        i++;
                        cats.add(label())
                    }
                    take("]")
                    model.band = true
                    model.categories = cats.toArray()
                    model.xSet = true
                } else if (at("number") || name.isEmpty()) {
                    let lo = Float64.parse(take("number"))
                    take("arrow")
                    let hi = Float64.parse(take("number"))
                    if (x) {
                        model.x0 = lo
                        model.x1 = hi
                        model.xSet = true
                        model.band = false
                    } else {
                        model.y0 = lo
                        model.y1 = hi
                        model.ySet = true
                    }
                }
                if (x) {
                    model.xTitle = name
                } else {
                    model.yTitle = name
                }
            } else if (at("line") || at("bar")) {
                let bars = at("bar");
                i++
                let name = if (at("[")) {
                    ""
                } else {
                    label()
                }
                take("[")
                let vals = ArrayList<Float64>()
                let labels = ArrayList<String>()
                while (true) {
                    vals.add(Float64.parse(take("number")))
                    labels.add(if (at("str")) {
                        take("str").trimAscii()
                    } else {
                        ""
                    })
                    if (!at(",")) {
                        break
                    }
                    i++
                }
                take("]")
                if (!model.xSet) {
                    model.xSet = true
                    model.band = false
                    model.x0 = 1.0
                    model.x1 = Float64(vals.size)
                }
                let count = if (model.band) {
                    model.categories.size
                } else {
                    vals.size
                }
                model.plots.add(XyPlot(bars, name, vals.toArray()[0..min(vals.size, count)], labels.toArray(), count))
            } else {
                fail("'title', 'X_AXIS', 'Y_AXIS', 'LINE', 'BAR', 'acc_title', 'acc_descr', 'acc_descr_multiline_value'")
            }
            while (at("eol")) {
                i++
            }
        }
        if (model.plots.isEmpty()) {
            throw IllegalArgumentException("No Plot to render, please provide a plot with some data")
        }
        return model
    }
    private func fail(expected: String): Nothing {
        let t = tokens[i]
        throw IllegalArgumentException(chartParseMessage(source,t.offset,expected,xyTokenName(t.kind,t.value),t.kind=="invalid"))
    }
}

private func xyTokenName(kind: String,value: String): String {
    match (kind) {
        case "number" => "NUMBER_WITH_DECIMAL"
        case "[" => "SQUARE_BRACES_START"
        case "]" => "SQUARE_BRACES_END"
        case "arrow" => "ARROW_DELIMITER"
        case "end" => "EOF"
        case "eol" => "NEWLINE"
        case "," => "COMMA"
        case "word" => match (value) {
            case "-" => "MINUS"; case "+" => "PLUS"; case "#" => "BRKT"; case "." => "DOT"
            case "&" => "AMP"; case "*" => "MULT"; case "_" => "UNDERSCORE"; case "=" => "EQUALS"
            case _ => if (value.size>0 && value[0]>=b'0' && value[0]<=b'9') { "NUM" } else { "ALPHA" }
        }
        case "x-axis" => "X_AXIS"
        case "y-axis" => "Y_AXIS"
        case "horizontal" | "vertical" => "CHART_ORIENTATION"
        case _ => kind.toAsciiUpper()
    }
}
