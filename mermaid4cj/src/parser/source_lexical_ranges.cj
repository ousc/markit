package mermaid4cj.parser

import mermaid4cj.core.{DiagramKind, TextRange}
import std.collection.ArrayList

// Ephemeral lexical protection, not a semantic AST: quoted/shape label bytes,
// state-note bodies and class-member bodies remain available to family grammars.
internal class MermaidSourceLexicalFacts {
    MermaidSourceLexicalFacts(let protectedBytes: Array<Bool>, let commentLines: Array<TextRange>,
        let pinnedCommentLines: Array<TextRange>) {}
}

internal func mermaidSourceLexicalFacts(source: String, start: Int64): MermaidSourceLexicalFacts {
    let commentLines = ArrayList<TextRange>();
    let pinnedCommentLines = ArrayList<TextRange>()
    var whitespacePrefix: ?Int64 = None
    let protectedBytes = Array<Bool>(source.size, repeat: false)
    var flow = false;
    var classes = false;
    var state = false
    for (line in source[start..].lines()) {
        let detected = DiagramDetector.detectBody(line)
        let found = match (detected) {
            case DiagramKind.Flowchart =>
                flow = true
                true
            case DiagramKind.Class =>
                classes = true
                true
            case DiagramKind.State =>
                state = true
                true
            case DiagramKind.Unsupported => false
            case _ => true
        }
        if (found) {
            break
        }
    }
    var point = start;
    var quoted: UInt8 = 0;
    var escaped = false
    var brackets: Int64 = 0;
    var parentheses: Int64 = 0;
    var braces: Int64 = 0
    var note = false;
    var directive = false;
    var directiveQuote: UInt8 = 0;
    var directiveEscaped = false
    while (point < source.size) {
        var end = point;
        while (end < source.size && source[end] != b'\n') {
            end++
        }
        let line = source[point..end].trimAscii().toAsciiLower()
        var first = point
        for (rune in source[point..end].runes()) {
            if (!mermaidSourceJsWhitespace(UInt32(rune))) {
                break
            };
            first += rune.toString().size
        }
        let comment = first + 2 < end && source[first..end].startsWith("%%") && !source[first..end].startsWith("%%{")
        let commentStart = whitespacePrefix ?? point
        if (comment) {
            pinnedCommentLines.add(TextRange(commentStart, min(source.size, end + 1)))
        }
        if (first == end) {
            if (whitespacePrefix.isNone()) {
                whitespacePrefix = Some(point)
            }
        } else {
            whitespacePrefix = None
        }

        let noteStart = state && !note && !directive && line.startsWith("note ") && !line.contains(":")
        if (note || noteStart) {
            var i = point;
            while (i < end) {
                protectedBytes[i] = true
                i++
            }
            note = line != "end note"
            point = min(source.size, end + 1)
            continue
        }
        if (comment && quoted == 0 && brackets == 0 && parentheses == 0 && braces == 0 && !directive) {
            commentLines.add(TextRange(commentStart, min(source.size, end + 1)))
        }
        let classBody = classes && line.startsWith("class ") && line.contains("{")
        var i = point
        while (i < end) {
            let ch = source[i]
            protectedBytes[i] = quoted != 0 || brackets > 0 || parentheses > 0 || braces > 0
            if (directive) {
                if (directiveQuote != 0) {
                    if (directiveEscaped) {
                        directiveEscaped = false
                    } else if (ch == b'\\') {
                        directiveEscaped = true
                    } else if (ch == directiveQuote) {
                        directiveQuote = 0
                    }
                } else if (ch == b'"' || ch == b'\'') {
                    directiveQuote = ch
                } else if (ch == b'}' && i + 2 < end && source[i + 1] == b'%' && source[i + 2] == b'%') {
                    directive = false
                    i += 3
                    continue
                }
                i++;
                continue
            }
            if (quoted != 0) {
                if (escaped) {
                    escaped = false
                } else if (ch == b'\\') {
                    escaped = true
                } else if (ch == quoted) {
                    quoted = 0
                }
            } else if (ch == b'%' && i + 1 < end && source[i + 1] == b'%') {
                if (i + 2 < end && source[i + 2] == b'{' && !protectedBytes[i]) {
                    directive = true
                    i += 3
                    continue
                }
                while (i < end) {
                    protectedBytes[i] = true
                    i++
                }
                break
            } else if (ch == b'"' || ch == b'`') {
                quoted = ch
                protectedBytes[i] = true
            } else if (ch == b'[') {
                brackets++;
                protectedBytes[i] = true
            } else if (ch == b']' && brackets > 0) {
                brackets--
            } else if (ch == b'(') {
                parentheses++;
                protectedBytes[i] = true
            } else if (ch == b')' && parentheses > 0) {
                parentheses--
            } else if (ch == b'{' && (flow || classBody || braces > 0)) {
                braces++;
                protectedBytes[i] = true
            } else if (ch == b'}' && braces > 0) {
                braces--
            }
            i++
        }
        point = min(source.size, end + 1)
    }
    return MermaidSourceLexicalFacts(protectedBytes, commentLines.toArray(), pinnedCommentLines.toArray())
}

internal func mermaidProtectedSource(source: String, start: Int64): Array<Bool> {
    return mermaidSourceLexicalFacts(source, start).protectedBytes
}

internal func mermaidSourceJsWhitespace(code: UInt32): Bool {
    return match (code) {
        case 0x09 | 0x0A | 0x0B | 0x0C | 0x0D | 0x20 | 0xA0 | 0x1680 | 0x2000 | 0x2001 | 0x2002 | 0x2003 | 0x2004
            | 0x2005 | 0x2006 | 0x2007 | 0x2008 | 0x2009 | 0x200A | 0x2028 | 0x2029 | 0x202F | 0x205F | 0x3000 | 0xFEFF => true
        case _ => false
    }
}

internal func mermaidBodyAccDescription(value: String): String {
    let result = StringBuilder();
    var afterNewline = false
    for (rune in value.runes()) {
        let code = UInt32(rune)
        if (afterNewline && mermaidSourceJsWhitespace(code)) {
            continue
        }
        result.append(rune.toString());
        afterNewline = code == 0x0A
    };
    return result.toString()
}
