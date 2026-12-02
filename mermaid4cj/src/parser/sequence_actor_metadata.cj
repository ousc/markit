package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceSpan, SequenceActorLink,
    SequenceActorProperty, SequencePropertyValue, mermaidIsCssColorSyntax, mermaidSafeHref}
import seajson.{JsonValue, parseJson}

internal func sequenceJsonProperty(value: JsonValue): SequencePropertyValue {
    return match (value) {
        case JsonValue.JsonNull => SequencePropertyValue.Null
        case JsonValue.JsonBoolVal(flag) => SequencePropertyValue.Flag(flag)
        case JsonValue.JsonIntVal(number) => SequencePropertyValue.Number(Float64(number))
        case JsonValue.JsonInt32Val(number) => SequencePropertyValue.Number(Float64(number))
        case JsonValue.JsonFloatVal(number) => SequencePropertyValue.Number(number)
        case JsonValue.JsonStrVal(text) => SequencePropertyValue.Text(text)
        case JsonValue.JsonArrVal(values) => SequencePropertyValue.Items(
            Array<SequencePropertyValue>(values.size, {i => sequenceJsonProperty(values[i])}))
        case JsonValue.JsonObjVal(values) => SequencePropertyValue.Fields(
            Array<SequenceActorProperty>(
                values.size,
                {
                    i =>
                        let (name, entry) = values[i];
                        SequenceActorProperty(name, sequenceJsonProperty(entry))
                }
            )
        )
    }
}

internal func sequenceJsonString(value: JsonValue): ?String {
    return match (value) {
        case JsonValue.JsonStrVal(text) => Some(text);
        case _ => None
    }
}

internal func sequenceInsertLink(actor: SequenceActorRecord, name: String, target: String, span: MermaidSourceSpan,
    diagnostics: ArrayList<MermaidDiagnostic>): Unit {
    // The actual upstream URL consumer contract is verified separately from label
    // decoding. Keep its DB text; never apply the ordinary label decoder here.
    let safe = mermaidSafeHref(target)
    let link = SequenceActorLink(name, target, safeTarget: safe, span: span)
    var previous: ?Int64 = None
    for (i in 0..actor.links.size) {
        if (actor.links[i].label == name) {
            previous = Some(i)
            break
        }
    }
    if (let Some(index) <- previous) {
        actor.links[index] = link
    } else {
        actor.links.add(link)
    }
    if (safe.isNone()) {
        diagnostics.add(
            MermaidDiagnostic("sequence.link.unsafe",
                "Unsafe actor link target is retained as metadata without an output link", span,
                MermaidDiagnosticSeverity.Warning))
    }
}

internal func sequenceInsertProperty(actor: SequenceActorRecord, name: String, value: JsonValue): Unit {
    let property = SequenceActorProperty(name, sequenceJsonProperty(value))
    for (i in 0..actor.properties.size) {
        if (actor.properties[i].name == name) {
            actor.properties[i] = property
            return
        }
    }
    actor.properties.add(property)
}

internal func sequenceParseBox(text: SequenceGrammarText, autoWrap: Bool): SequenceBoxRecord {
    // parseBoxData's first greedy CSS-function / ASCII-word candidate; the native
    // shared CSS-color syntax validator validates the candidate, not a character bag.
    let expression = Regex(
        "^((?:rgba?|hsla?)[\\x09-\\x0d\\x20\\xa0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\([^\\n\\r\u{2028}\u{2029}]*\\)|[a-zA-Z0-9_]*)([^\\n\\r\u{2028}\u{2029}]*)",
        [RegexFlag.Unicode])
    var candidate = "";
    var title = text.text
    if (let Some(found) <- expression.find(text.text, group: true)) {
        candidate = sequenceTrimJs(found.matchString(1))
        title = sequenceTrimJs(found.matchString(2))
    }
    if (candidate.isEmpty()) {
        candidate = "transparent"
    }
    if (!mermaidIsCssColorSyntax(candidate)) {
        candidate = "transparent"
        title = sequenceTrimJs(text.text)
    }
    let parsed = sequenceGrammarMessage(title, text.span)
    return SequenceBoxRecord(if (parsed.text.isEmpty()) {
        None
    } else {
        Some(parsed.text)
    }, candidate, parsed.wrap ?? autoWrap, text.span)
}

internal func sequenceInputLiteral(value: MermaidInputValue, depth!: Int64 = 0): SequencePropertyValue {
    if (depth > 256) {
        throw IllegalArgumentException("Cyclic actor literal metadata cannot be represented as an acyclic literal")
    }
    return match (value.kind) {
        case 0 => SequencePropertyValue.Null
        case 1 => SequencePropertyValue.Text(value.text)
        case 2 => SequencePropertyValue.Number(mermaidInputNumber(value))
        case 3 => SequencePropertyValue.Flag(value.flag)
        case 4 =>
            let fields = ArrayList<SequenceActorProperty>()
            for ((name, item) in value.fields) {
                fields.add(SequenceActorProperty(name, sequenceInputLiteral(item, depth: depth + 1)))
            }
            SequencePropertyValue.Fields(fields.toArray())
        case 5 => SequencePropertyValue.Items(
            Array<SequencePropertyValue>(value.items.size, {i => sequenceInputLiteral(value.items[i], depth: depth + 1)}))
        case 6 =>
            if (let Some(target) <- value.target) {
                sequenceInputLiteral(target, depth: depth + 1)
            } else {
                SequencePropertyValue.Null
            }
        case _ => throw IllegalStateException("Unknown JSON_SCHEMA literal kind")
    }
}
