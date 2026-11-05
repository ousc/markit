package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import seajson.*
import markit.Markit
import markit.bundles.GFMBundle
import markit.core.editing.{EditingCoordinate, EditingRange, EditingTextEdit, EditableSourceVersion}
import markit.core.nodes.{NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.core.source.EditableRopeVersion
import markit.core.inline.InlineUtils
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.i18n.I18nPlugin
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.standard.pilot.StandardEditingPilot

private func hotLiteralInt(value: JsonValue): Int64 {
    return match (value) { case JsonIntVal(number) => number; case _ => throw IllegalArgumentException("Expected hot literal integer") }
}
private func hotLiteralArray(value: JsonValue): JsonValue {
    match (value) { case JsonArrVal(_) => return value; case _ => throw IllegalArgumentException("Ordinary literal splice needs an explicit local runs proof") }
}
private func hotLiteralText(root: RawSyntaxNode, content: String): ?RawSyntaxNode {
    if (let text: PersistentTextPayload <- root.payload) { if (text.materialize() == content) { return Some(root) } }
    for (i in 0..root.childCount) { if (let Some(found) <- hotLiteralText(root.childAt(i), content)) { return Some(found) } }
    return None
}
private func hotLiteralFindRuns(value: JsonValue, nodeId: Int64): ?String {
    match (value) {
        case JsonObjVal(fields) =>
            if (jsonFieldInt(value, "nodeId") == Some(nodeId) && jsonFieldString(value, "type") == Some("text")) {
                return Some(jsonValueToString(jsonField(value, "sourceRuns").getOrThrow()))
            }
            for ((_, child) in fields) { if (let Some(found) <- hotLiteralFindRuns(child, nodeId)) { return Some(found) } }
        case JsonArrVal(items) => for (child in items) { if (let Some(found) <- hotLiteralFindRuns(child, nodeId)) { return Some(found) } }
        case _ => ()
    }
    return None
}
private func hotLiteralSourceRuns(wire: String, nodeId: Int64): String {
    return hotLiteralFindRuns(parseJson(wire), nodeId).getOrThrow()
}
private func hotLiteralDisplay(wire: String, id: Int64, before: String): String {
    var displayed = before
    if (let Some(JsonArrVal(operations)) <- jsonField(parseJson(wire), "operations")) {
        for (operation in operations) {
            let op = jsonFieldString(operation, "op")
            if (op == Some("textSplice") && jsonFieldInt(operation, "nodeId") == Some(id)) {
                let first = jsonFieldInt(operation, "startByte").getOrThrow()
                let last = jsonFieldInt(operation, "endByte").getOrThrow()
                displayed = displayed[..first] + jsonFieldString(operation, "text").getOrThrow() + displayed[last..]
            }
            if (op == Some("nodeTemplate")) {
                let node = jsonField(operation, "node").getOrThrow()
                if (jsonFieldInt(node, "nodeId") == Some(id)) { displayed = jsonFieldString(node, "text") ?? displayed }
            }
        }
    }
    return displayed
}
private func expectHotLiteralSpliceProof(wire: String, target: EditableSourceVersion): (Int64, Int64) {
    let operations = match (jsonField(parseJson(wire), "operations")) {
        case Some(JsonArrVal(items)) => items
        case _ => throw IllegalArgumentException("Expected hot literal operations")
    }
    var count: Int64 = 0; var deletions: Int64 = 0
    for (operation in operations) {
        if (jsonFieldString(operation, "op") != Some("textSplice")) { continue }
        let inserted = jsonFieldString(operation, "text").getOrThrow()
        let local = EditableRopeVersion("hot-inserted-literal", inserted)
        let proof = hotLiteralArray(jsonField(operation, "sourceRuns").getOrThrow())
        let runs = match (proof) { case JsonArrVal(items) => items; case _ => throw IllegalArgumentException("Expected local proof array") }
        var covered: Int64 = 0
        for (run in runs) {
            let fields = match (run) { case JsonArrVal(items) => items; case _ => throw IllegalArgumentException("Expected local proof tuple") }
            @Expect(fields.size, 4)
            let a = hotLiteralInt(fields[0]); let b = hotLiteralInt(fields[1])
            let c = hotLiteralInt(fields[2]); let d = hotLiteralInt(fields[3])
            @Expect(a, covered); @Expect(b > a, true)
            let logicalA = local.byteAtCoordinate(a, EditingCoordinate.Utf16).getOrThrow()
            let logicalB = local.byteAtCoordinate(b, EditingCoordinate.Utf16).getOrThrow()
            let physicalA = target.byteAtCoordinate(c, EditingCoordinate.Utf16).getOrThrow()
            let physicalB = target.byteAtCoordinate(d, EditingCoordinate.Utf16).getOrThrow()
            // Use the existing decoder on only this proved fragment. This
            // detects birth offsets accidentally used as target coordinates.
            @Expect(InlineUtils.processEscapes(target.sliceBytes(physicalA, physicalB)), inserted[logicalA..logicalB])
            covered = b
        }
        @Expect(covered, local.utf16Length)
        if (inserted.isEmpty()) { @Expect(runs.size, 0); deletions += 1 }
        count += 1
    }
    return (count, deletions)
}

@Test
@Tag[NativeHotSourceRuns, NativeSourceMap]
class NativeLiteralHotRunsTests {
    @TestCase
    func sameIdStructuralChangeAfterSplicePublishesFinalText() {
        let app = Markit.empty().use(GFMBundle())
            .use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: "en")))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let source = "中😀a\\*b\r\n\r\nCold tail"
        let session = app.createEditingSession("hot-literal-partial-splice", source, codec)
        let before = session.snapshot()
        let old = (before.tree.root as RawSyntaxNode).getOrThrow()
        let id = hotLiteralText(old, "中😀a*b").getOrThrow().identity.nodeId
        let at = source.indexOf("a\\*").getOrThrow()
        session.applyEdits(0, [EditingTextEdit(EditingRange(0, 0), "🌍"),
            EditingTextEdit(EditingRange(at, at + 1), "日😀")])
        @Expect(session.flush().committed, true)
        let after = session.snapshot()
        let result = after.tree.materializeLegacy()
        @Expect(result.toHtml(), app.parse("🌍" + source[..at] + "日😀" + source[at + 1..]).html())
        let wire = StandardEditingPilot.renderChanges(after, previous: Some(before))
        @Expect(hotLiteralDisplay(wire, id, "中😀a*b"), "🌍中😀日😀*b")
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(source).html())
        before.release(); after.release(); session.close()
    }

    @TestCase
    func sameBatchOrdinaryInputAndEscapeInsertionRemovalKeepLocalTargetProofs() {
        let prefix = String.fromUtf8(Array<Byte>(4096, repeat: b'q'))
        let original = prefix + "a*b 😀 end\n\ncold outside"
        let app = Markit.empty().use(ParagraphPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let session = app.createEditingSession("hot-literal-runs", original, codec)
        let old = session.snapshot()
        let cold = hotLiteralText((old.tree.root as RawSyntaxNode).getOrThrow(), "cold outside").getOrThrow()
        let coldPayload = (cold.payload as PersistentTextPayload).getOrThrow()
        let literal = hotLiteralText((old.tree.root as RawSyntaxNode).getOrThrow(), prefix + "a*b 😀 end").getOrThrow()
        let oldProof = hotLiteralSourceRuns(StandardEditingPilot.renderChanges(old), literal.identity.nodeId)
        try {
            var text = original
            var previous = old
            var ownedPrevious = false
            try {
                for (step in 0..4) {
                    if (step == 0) {
                        let first = prefix.size; let end = text.indexOf("end").getOrThrow()
                        session.applyEdits(0, [EditingTextEdit(EditingRange(first, first + 1), "中😀"),
                            EditingTextEdit(EditingRange(end, end + 1), "E"), EditingTextEdit(EditingRange(end + 2, end + 3), "")])
                        text = prefix + "中😀*b 😀 En\n\ncold outside"
                    } else if (step == 1) {
                        let at = text.indexOf("*").getOrThrow()
                        session.applyEdits(1, [EditingTextEdit(EditingRange(at, at), "\\")])
                        text = text[..at] + "\\" + text[at..]
                    } else if (step == 2) {
                        let at = text.indexOf("\\*").getOrThrow()
                        session.applyEdits(2, [EditingTextEdit(EditingRange(at, at + 1), "")])
                        text = text[..at] + text[at + 1..]
                    } else {
                        // Delete inside the paragraph to exercise the literal
                        // splice path, independently of paragraph-end recovery.
                        let at = text.indexOf("*b").getOrThrow() + 1
                        session.applyEdits(3, [EditingTextEdit(EditingRange(at, at + 1), "")])
                        text = text[..at] + text[at + 1..]
                    }
                    let flushed = session.flush(); @Expect(flushed.committed, true); @Expect(flushed.reason, "")
                    let next = session.snapshot()
                    var keep = false
                    try {
                        let wire = StandardEditingPilot.renderChanges(next, previous: Some(previous))
                        @Expect(wire.contains(prefix), false)
                        let (proofs, deletions) = expectHotLiteralSpliceProof(wire, session.source.current)
                        @Expect(proofs > 0, true)
                        if (step == 0) {
                            @Expect(session.source.sourceDamage(0, 1).size, 3)
                            let damage = match (jsonField(parseJson(wire), "sourceDamage")) {
                                case Some(JsonArrVal(items)) => items
                                case _ => throw IllegalArgumentException("Expected all accepted source edits")
                            }
                            @Expect(damage.size, 3)
                            // The final deletion also updates a neighboring
                            // SoftBreak, but the surviving Text still needs it.
                            @Expect(proofs, 3); @Expect(deletions, 1)
                            @Expect(hotLiteralDisplay(wire, literal.identity.nodeId, prefix + "a*b 😀 end"),
                                prefix + "中😀*b 😀 En")
                        }
                        if (step == 3) {
                            @Expect(session.source.sourceDamage(3, 4).size, 1)
                            @Expect(deletions > 0, true)
                        }
                        let currentCold = hotLiteralText((next.tree.root as RawSyntaxNode).getOrThrow(), "cold outside").getOrThrow()
                        @Expect(refEq(cold, currentCold), true)
                        @Expect(coldPayload.sharesTextRoot((currentCold.payload as PersistentTextPayload).getOrThrow()), true)
                        let legacy = next.tree.materializeLegacy(); let fresh = app.parse(text)
                        @Expect(legacy.toHtml() == fresh.html(), true)
                        @Expect(legacy.toMarkdown() == fresh.markdown(), true)
                        @Expect(legacy.toTypst() == fresh.typst(), true)
                        if (ownedPrevious) { previous.release() }
                        previous = next; ownedPrevious = true; keep = true
                    } finally { if (!keep) { next.release() } }
                }
                @Expect(old.tree.materializeLegacy().toHtml() == app.parse(original).html(), true)
                @Expect(hotLiteralSourceRuns(StandardEditingPilot.renderChanges(old), literal.identity.nodeId), oldProof)
                @Expect(old.tree.version, 0); @Expect(session.versions.sourceVersion, 4)
            } finally { if (ownedPrevious) { previous.release() } }
        } finally { old.release(); session.close() }
    }
}
