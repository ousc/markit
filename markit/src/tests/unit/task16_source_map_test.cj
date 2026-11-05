package markit.tests.unit

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import seajson.*
import markit.Markit
import markit.core.document.PersistentDocumentVersion
import markit.core.editing.{AnchorAffinity, SourceAnchor, SourceVersionIdentity, EditingCoordinate, EditingRange, EditingTextEdit}
import markit.core.nodes.{Node, NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.blockquote.{BlockquotePlugin, registerBlockquoteEditingCodecs}
import markit.plugins.standard.block.fenced_code_block.{FencedCodeBlockPlugin, FencedCodeBlockConfig, registerFencedCodeBlockEditingCodecs}
import markit.plugins.standard.inline.inline_code.InlineCodePlugin
import markit.plugins.commonmark.inline.entity_reference.EntityReferencePlugin
import markit.plugins.standard.pilot.{StandardEditingPilot, StandardPilotResources}

private func nativeMapInt(value: JsonValue): Int64 {
    return match (value) { case JsonIntVal(number) => number; case _ => throw IllegalArgumentException("Expected source-map integer") }
}
private func nativeMapArray(value: JsonValue): ArrayList<JsonValue> {
    return match (value) { case JsonArrVal(items) => items; case _ => throw IllegalArgumentException("Expected source-map array") }
}
private func nativeMapRecords(value: JsonValue, records: ArrayList<JsonValue>): Unit {
    match (value) {
        case JsonObjVal(fields) =>
            if (jsonFieldInt(value, "nodeId").isSome() && jsonFieldString(value, "type").isSome()) { records.add(value) }
            for ((_, child) in fields) { nativeMapRecords(child, records) }
        case JsonArrVal(items) => for (child in items) { nativeMapRecords(child, records) }
        case _ => ()
    }
}
private func nativeMapRecord(wire: JsonValue, nodeId: Int64): JsonValue {
    let records = ArrayList<JsonValue>(); nativeMapRecords(wire, records)
    for (record in records) { if (jsonFieldInt(record, "nodeId") == Some(nodeId)) { return record } }
    throw IllegalArgumentException("Expected emitted source-map record ${nodeId}")
}
private func nativeMapText(root: RawSyntaxNode, content: String): ?RawSyntaxNode {
    if (let text: PersistentTextPayload <- root.payload) { if (text.materialize() == content) { return Some(root) } }
    for (i in 0..root.childCount) { if (let Some(found) <- nativeMapText(root.childAt(i), content)) { return Some(found) } }
    return None
}
private func nativeMapKind(node: Node, kind: String): ?Node {
    if (node.kind == kind) { return Some(node) }
    for (child in node.children) { if (let Some(found) <- nativeMapKind(child, kind)) { return Some(found) } }
    return None
}
private func expectNativeMapPoint(tree: PersistentDocumentVersion, point: JsonValue, byte: Int64): Unit {
    let expected = tree.sourceCoordinateAtByte(byte).getOrThrow()
    @Expect(jsonFieldInt(point, "byteOffset"), Some(byte))
    @Expect(jsonFieldInt(point, "utf16Offset"), Some(expected.utf16Offset))
    @Expect(jsonFieldInt(point, "line"), Some(expected.line))
    @Expect(jsonFieldInt(point, "utf16Column"), Some(expected.utf16Column))
}
private func nativeMapAnchor(value: JsonValue): SourceAnchor {
    let identity = SourceVersionIdentity(jsonFieldString(value, "documentId").getOrThrow(), jsonFieldInt(value, "version").getOrThrow())
    let side = jsonFieldString(value, "affinity").getOrThrow()
    @Expect(side == "before" || side == "after", true)
    return SourceAnchor(identity, jsonFieldInt(value, "byteOffset").getOrThrow(),
        affinity: if (side == "before") { AnchorAffinity.Before } else { AnchorAffinity.After })
}
private func expectNativeMapRange(tree: PersistentDocumentVersion, record: JsonValue, start: Int64, end: Int64): Unit {
    let range = jsonField(record, "sourceRange").getOrThrow()
    @Expect(jsonFieldInt(range, "version"), Some(tree.version))
    expectNativeMapPoint(tree, jsonField(range, "start").getOrThrow(), start)
    expectNativeMapPoint(tree, jsonField(range, "end").getOrThrow(), end)
    for (key in ["sourceStart", "sourceEnd"]) {
        if (let Some(value) <- jsonField(record, key)) {
            @Expect(tree.resolve(nativeMapAnchor(value)), Some(if (key == "sourceStart") { start } else { end }))
        }
    }
}
private func nativeMapProject(record: JsonValue, logical: Int64, affinity!: AnchorAffinity = AnchorAffinity.After): ?Int64 {
    let runs = nativeMapArray(jsonField(record, "sourceRuns").getOrThrow())
    var result: ?Int64 = None
    for (run in runs) {
        let values = nativeMapArray(run); @Expect(values.size, 4)
        let a = nativeMapInt(values[0]); let b = nativeMapInt(values[1])
        let c = nativeMapInt(values[2]); let d = nativeMapInt(values[3])
        let projected: ?Int64 = if (logical == a) { Some(c) } else if (logical == b) { Some(d) }
            else if (logical > a && logical < b && b - a == d - c) { Some(c + logical - a) } else { None }
        if (let Some(value) <- projected) {
            if (result.isNone() || affinity == AnchorAffinity.After && value > result.getOrThrow() ||
                affinity == AnchorAffinity.Before && value < result.getOrThrow()) { result = Some(value) }
        }
    }
    return result
}
private func expectNativeMapCoverage(record: JsonValue, length: Int64): Unit {
    let runs = nativeMapArray(jsonField(record, "sourceRuns").getOrThrow())
    var end: Int64 = 0
    for (run in runs) {
        let values = nativeMapArray(run); @Expect(values.size, 4)
        @Expect(nativeMapInt(values[0]), end)
        @Expect(nativeMapInt(values[1]) > end, true)
        @Expect(nativeMapInt(values[3]) >= nativeMapInt(values[2]), true)
        end = nativeMapInt(values[1])
    }
    @Expect(end, length)
}

@Test
@Tag[NativeSourceMap]
class NativeSourceMapTests {
    @TestCase
    func literalUnicodeEscapesAndQuoteCrLfUseNativeRunsWhileOpaqueInlineNodesKeepWholeSpans() {
        let app = Markit.empty().use(ParagraphPlugin()).use(BlockquotePlugin()).use(InlineCodePlugin()).use(EntityReferencePlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerBlockquoteEditingCodecs(codec)
        let source = "😀a\\*b\r\n\r\n> A😀\r\n> a\\*b中\r\n\r\n`a\\*b\r\nc` &amp;"
        let session = app.createEditingSession("source-map-literals", source, codec)
        let snapshot = session.snapshot()
        try {
            let root = (snapshot.tree.root as RawSyntaxNode).getOrThrow()
            let wire = parseJson(StandardEditingPilot.renderChanges(snapshot))
            let first = nativeMapText(root, "😀a*b").getOrThrow()
            let record = nativeMapRecord(wire, first.identity.nodeId)
            expectNativeMapRange(snapshot.tree, record, 0, "😀a\\*b".size)
            expectNativeMapCoverage(record, 5)
            @Expect(nativeMapProject(record, 0), Some(0)); @Expect(nativeMapProject(record, 2), Some(2))
            @Expect(nativeMapProject(record, 3), Some(3)); @Expect(nativeMapProject(record, 4), Some(5))
            @Expect(nativeMapProject(record, 5), Some(6))
            let quotedFirst = nativeMapText(root, "A😀").getOrThrow()
            let quoteA = nativeMapRecord(wire, quotedFirst.identity.nodeId)
            let startA = source.indexOf("A😀").getOrThrow()
            expectNativeMapRange(snapshot.tree, quoteA, startA, startA + "A😀".size)
            expectNativeMapCoverage(quoteA, 3)
            let atA = snapshot.tree.sourceCoordinateAtByte(startA).getOrThrow().utf16Offset
            @Expect(nativeMapProject(quoteA, 0), Some(atA)); @Expect(nativeMapProject(quoteA, 3), Some(atA + 3))
            let quotedSecond = nativeMapText(root, "a*b中").getOrThrow()
            let quoteB = nativeMapRecord(wire, quotedSecond.identity.nodeId)
            let startB = source.indexOf("a\\*b中").getOrThrow()
            // sourceRange describes the original raw owner span. Its Before
            // boundary selects the preceding newline end, including this
            // quote prefix; exact decoded runs start at the content instead.
            let rawSpan = snapshot.tree.resolvedSpan(quotedSecond).getOrThrow()
            @Expect(quotedSecond.startAnchor.affinity, AnchorAffinity.Before)
            @Expect(rawSpan.startByte, startB - 2)
            @Expect(rawSpan.endByte, startB + "a\\*b中".size)
            @Expect(source[rawSpan.startByte..startB], "> ")
            expectNativeMapRange(snapshot.tree, quoteB, rawSpan.startByte, rawSpan.endByte)
            expectNativeMapCoverage(quoteB, 4)
            let atB = snapshot.tree.sourceCoordinateAtByte(startB).getOrThrow().utf16Offset
            @Expect(nativeMapProject(quoteB, 0), Some(atB))
            @Expect(nativeMapProject(quoteB, 1), Some(atB + 1)); @Expect(nativeMapProject(quoteB, 2), Some(atB + 3))
            @Expect(nativeMapProject(quoteB, 4), Some(atB + 5))
            let legacy = snapshot.tree.materializeLegacy()
            for (kind in ["EntityReference", "InlineCode"]) {
                let node = nativeMapKind(legacy, kind).getOrThrow()
                let raw = snapshot.tree.raw(node.id).getOrThrow(); let span = snapshot.tree.resolvedSpan(raw).getOrThrow()
                let opaque = nativeMapRecord(wire, node.id)
                expectNativeMapRange(snapshot.tree, opaque, span.startByte, span.endByte)
                @Expect(jsonField(opaque, "sourceRuns").isNone(), true)
            }
            @Expect(legacy.toHtml(), app.parse(source).html())
            @Expect(legacy.toMarkdown(), app.parse(source).markdown())
            @Expect(legacy.toTypst(), app.parse(source).typst())
        } finally { snapshot.release(); session.close() }
    }

    @TestCase
    func codehlRowsResolveCurrentCoordinatesAndOldSnapshotWithoutResendingColdBodies() {
        let config = FencedCodeBlockConfig(enableGroup: false, enableMermaid: false,
            codehlGrammarDirs: ["../codehl/assets/grammars"], codehlThemeDirs: ["../codehl/assets/themes"])
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: config))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec)
        let firstText = "let a = \"😀\""; let coldText = "let cold_code_sentinel = 2"
        let source = "```cangjie\r\n" + firstText + "\r\n" + coldText + "\r\n```\r\n\r\noutside"
        let session = app.createEditingSession("source-map-codehl", source, codec)
        let old = session.snapshot(); let resources = StandardPilotResources()
        try {
            let firstStart = source.indexOf(firstText).getOrThrow(); let coldStart = source.indexOf(coldText).getOrThrow()
            let oldWire = parseJson(StandardEditingPilot.renderChanges(old, resources: Some(resources)))
            let records = ArrayList<JsonValue>(); nativeMapRecords(oldWire, records)
            let closing = source.indexOf("```\r\n\r\noutside").getOrThrow()
            var firstCount: Int64 = 0; var coldCount: Int64 = 0; var originalRows: Int64 = 0
            for (record in records) {
                if (jsonFieldInt(record, "lineId").isNone() || jsonFieldString(record, "sourceField") != Some("literal")) { continue }
                @Expect(jsonField(record, "sourceStart").isSome(), true); @Expect(jsonField(record, "sourceEnd").isSome(), true)
                let range = jsonField(record, "sourceRange").getOrThrow()
                let start = jsonFieldInt(jsonField(range, "start").getOrThrow(), "byteOffset").getOrThrow()
                let end = jsonFieldInt(jsonField(range, "end").getOrThrow(), "byteOffset").getOrThrow()
                originalRows += 1
                if (start == firstStart) { expectNativeMapRange(old.tree, record, firstStart, firstStart + firstText.size); firstCount += 1 }
                else if (start == coldStart) { expectNativeMapRange(old.tree, record, coldStart, coldStart + coldText.size); coldCount += 1 }
                else {
                    // The real token cache can retain a trailing logical
                    // empty row. It has no extra source text or fabricated
                    // width, and both original anchors must resolve exactly.
                    @Expect(start, end); @Expect(start >= coldStart + coldText.size && start <= closing, true)
                    expectNativeMapRange(old.tree, record, start, end)
                }
            }
            @Expect(firstCount > 0, true); @Expect(coldCount > 0, true)
            let at = source.indexOf("😀").getOrThrow()
            session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 4), "中😀")])
            @Expect(session.flush().committed, true)
            let next = session.snapshot()
            try {
                let wire = StandardEditingPilot.renderChanges(next, previous: Some(old), resources: Some(resources))
                @Expect(wire.contains("cold_code_sentinel"), false)
                @Expect(resources.lastTokenizeCalls, 1); @Expect(resources.lastLineWriterCalls, 1)
                let changed = ArrayList<JsonValue>(); nativeMapRecords(parseJson(wire), changed)
                var rows: Int64 = 0
                for (record in changed) {
                    if (jsonFieldInt(record, "lineId").isSome() && jsonFieldString(record, "sourceField") == Some("literal")) {
                        let start = jsonFieldInt(jsonField(jsonField(record, "sourceRange").getOrThrow(), "start").getOrThrow(), "byteOffset").getOrThrow()
                        if (start == firstStart) { expectNativeMapRange(next.tree, record, firstStart, firstStart + firstText.size + 3); rows += 1 }
                        else if (start == coldStart + 3) { expectNativeMapRange(next.tree, record, coldStart + 3, coldStart + coldText.size + 3) }
                        else {
                            let end = jsonFieldInt(jsonField(jsonField(record, "sourceRange").getOrThrow(), "end").getOrThrow(), "byteOffset").getOrThrow()
                            @Expect(start, end); @Expect(start >= coldStart + coldText.size + 3 && start <= closing + 3, true)
                            expectNativeMapRange(next.tree, record, start, end)
                        }
                    }
                }
                @Expect(rows > 0, true)
                let fresh = source[..at] + "中😀" + source[at + 4..]
                @Expect(next.tree.materializeLegacy().toHtml(), app.parse(fresh).html())
                @Expect(old.tree.materializeLegacy().toHtml(), app.parse(source).html())
                let oldResources = StandardPilotResources()
                try {
                    let again = ArrayList<JsonValue>()
                    nativeMapRecords(parseJson(StandardEditingPilot.renderChanges(old, resources: Some(oldResources))), again)
                    var count: Int64 = 0
                    for (record in again) {
                        if (jsonFieldInt(record, "lineId").isSome() && jsonFieldString(record, "sourceField") == Some("literal")) {
                            let start = jsonFieldInt(jsonField(jsonField(record, "sourceRange").getOrThrow(), "start").getOrThrow(), "byteOffset").getOrThrow()
                            let end = jsonFieldInt(jsonField(jsonField(record, "sourceRange").getOrThrow(), "end").getOrThrow(), "byteOffset").getOrThrow()
                            if (start == firstStart) { expectNativeMapRange(old.tree, record, start, firstStart + firstText.size) }
                            else if (start == coldStart) { expectNativeMapRange(old.tree, record, start, coldStart + coldText.size) }
                            else {
                                @Expect(start, end); @Expect(start >= coldStart + coldText.size && start <= closing, true)
                                expectNativeMapRange(old.tree, record, start, end)
                            }
                            count += 1
                        }
                    }
                    @Expect(count, originalRows)
                } finally { oldResources.close() }
            } finally { next.release() }
        } finally { resources.close(); old.release(); session.close() }
    }

    @TestCase
    func sourceDamageKeepsOldBatchCoordinatesSameByteAckAndCapturedTargetVersion() {
        let app = Markit.empty().use(ParagraphPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let original = "甲😀abc🌍tail"
        let session = app.createEditingSession("source-map-damage", original, codec)
        let old = session.snapshot()
        try {
            session.applyEdits(0, [EditingTextEdit(EditingRange(3, 4, coordinate: EditingCoordinate.Utf16), "中😀"),
                EditingTextEdit(EditingRange(8, 9, coordinate: EditingCoordinate.Utf16), "日")])
            @Expect(session.flush().committed, true)
            let one = session.snapshot()
            try {
                let damage = session.source.sourceDamage(0, 1)
                @Expect(damage.size, 2)
                let (v0, a0, b0, c0, d0, e0, f0) = damage[0]
                @Expect(v0, 0); @Expect(a0, 7); @Expect(b0, 8); @Expect(c0, 3); @Expect(d0, 4); @Expect(e0, 7); @Expect(f0, 3)
                let (v1, a1, b1, c1, d1, e1, f1) = damage[1]
                @Expect(v1, 0); @Expect(a1, 14); @Expect(b1, 15); @Expect(c1, 8); @Expect(d1, 9); @Expect(e1, 3); @Expect(f1, 1)
                let wire = parseJson(StandardEditingPilot.renderChanges(one, previous: Some(old)))
                let encoded = nativeMapArray(jsonField(wire, "sourceDamage").getOrThrow())
                @Expect(encoded.size, 2)
                @Expect(jsonValueToString(encoded[0]), "[0,7,8,3,4,7,3]")
                @Expect(jsonValueToString(encoded[1]), "[0,14,15,8,9,3,1]")
                let operations = nativeMapArray(jsonField(wire, "operations").getOrThrow())
                var splices: Int64 = 0
                for (operation in operations) {
                    if (jsonFieldString(operation, "op") != Some("textSplice")) { continue }
                    @Expect(jsonFieldInt(operation, "startUtf16"), Some(if (splices == 0) { 3 } else { 10 }))
                    @Expect(jsonFieldInt(operation, "endUtf16"), Some(if (splices == 0) { 4 } else { 11 }))
                    @Expect(jsonFieldInt(operation, "insertedUtf16Length"), Some(if (splices == 0) { 3 } else { 1 }))
                    splices += 1
                }
                @Expect(splices, 2)
                session.applyEdits(1, [EditingTextEdit(EditingRange(0, 1, coordinate: EditingCoordinate.Utf16), "甲")])
                @Expect(session.versions.sourceVersion, 2); @Expect(session.source.sourceDamage(1, 2).size, 0)
                @Expect(session.flush().committed, true)
                let captured = session.snapshot()
                try {
                    let noDamage = parseJson(StandardEditingPilot.renderChanges(captured, previous: Some(one)))
                    @Expect(nativeMapArray(jsonField(noDamage, "sourceDamage").getOrThrow()).size, 0)
                    session.applyEdits(2, [EditingTextEdit(EditingRange(0, 1, coordinate: EditingCoordinate.Utf16), "x")])
                    @Expect(session.versions.sourceVersion, 3)
                    let oldTarget = session.source.sourceDamage(0, 2); @Expect(oldTarget.size, 2)
                    // Retain a valid display base. The old-target read below
                    // spans v0..v2 directly; this wire only spans v1..v2 and
                    // must not accidentally include the later accepted v3.
                    let frozenWire = parseJson(StandardEditingPilot.renderChanges(captured, previous: Some(one)))
                    let frozenDamage = nativeMapArray(jsonField(frozenWire, "sourceDamage").getOrThrow())
                    @Expect(frozenDamage.size, 0)
                    let (oldV, oldA, oldB, oldC, oldD, oldE, oldF) = oldTarget[1]
                    @Expect(oldV, 0); @Expect(oldA, 14); @Expect(oldB, 15); @Expect(oldC, 8); @Expect(oldD, 9); @Expect(oldE, 3); @Expect(oldF, 1)
                    @Expect(old.tree.materializeLegacy().toHtml(), app.parse(original).html())
                    @Expect(captured.tree.materializeLegacy().toHtml(), app.parse("甲😀中😀bc🌍日ail").html())
                } finally { captured.release() }
            } finally { one.release() }
        } finally { old.release(); session.close() }
    }
}
