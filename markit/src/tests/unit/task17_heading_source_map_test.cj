package markit.tests.unit

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import seajson.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.plugins.standard.block.heading.{HeadingPlugin, registerHeadingEditingCodecs}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.pilot.StandardEditingPilot
import markit.plugins.i18n.{I18nPlugin, setI18nTargetLanguage}
import markit.plugins.i18n.config.I18nConfig

private func task17HeadingText(node: RawSyntaxNode, value: String): ?RawSyntaxNode {
    if (let text: PersistentTextPayload <- node.payload) { if (text.materialize() == value) { return Some(node) } }
    for (i in 0..node.childCount) { if (let Some(found) <- task17HeadingText(node.childAt(i), value)) { return Some(found) } }
    return None
}
private func task17HeadingWireText(value: JsonValue, id: Int64): ?JsonValue {
    match (value) {
        case JsonObjVal(fields) =>
            if (jsonFieldInt(value, "nodeId") == Some(id) && jsonFieldString(value, "type") == Some("text")) { return Some(value) }
            for ((_, child) in fields) { if (let Some(found) <- task17HeadingWireText(child, id)) { return Some(found) } }
        case JsonArrVal(items) =>
            for (child in items) { if (let Some(found) <- task17HeadingWireText(child, id)) { return Some(found) } }
        case _ => ()
    }
    return None
}
private func task17ExpectHeadingRun(wire: JsonValue, id: Int64, start: Int64, end: Int64): Unit {
    let record = task17HeadingWireText(wire, id).getOrThrow()
    let runs = match (jsonField(record, "sourceRuns").getOrThrow()) {
        case JsonArrVal(items) => items
        case _ => throw IllegalArgumentException("Heading source runs missing")
    }
    @Expect(runs.size, 1)
    let run = match (runs[0]) { case JsonArrVal(items) => items; case _ => throw IllegalArgumentException("Heading run") }
    @Expect(run.size, 4)
    let expected = [0, end - start, start, end]
    for (i in 0..4) {
        @Expect(match (run[i]) { case JsonIntVal(n) => n; case _ => -1 }, expected[i])
    }
}
private func task17ExpectNestedEscapeRun(wire: JsonValue, id: Int64, start: Int64): Unit {
    let record = task17HeadingWireText(wire, id).getOrThrow()
    let runs = match (jsonField(record, "sourceRuns").getOrThrow()) {
        case JsonArrVal(items) => items
        case _ => throw IllegalArgumentException("Nested literal proof missing")
    }
    let expected = [[0, 7, start, start + 7], [7, 8, start + 7, start + 9], [8, 10, start + 9, start + 11]]
    @Expect(runs.size, expected.size)
    for (i in 0..min(runs.size, expected.size)) {
        let run = match (runs[i]) { case JsonArrVal(items) => items; case _ => throw IllegalArgumentException("Nested run") }
        @Expect(run.size, 4)
        for (j in 0..4) { @Expect(match (run[j]) { case JsonIntVal(n) => n; case _ => -1 }, expected[i][j]) }
    }
}

@Test
@Tag[Task17HeadingSourceMap, NativeSourceMap]
class Task17HeadingSourceMapTests {
    @TestCase
    func selectedHeadingLiteralUsesCapturedOwnedSourceIdentityWithoutGuessingEscapes() {
        let make = { language: String => Markit.empty().use(HeadingPlugin()).use(ParagraphPlugin())
            .use(I18nPlugin(config: I18nConfig(defaultLanguage: "zh", targetLanguage: language))) }
        let app = make("en"); let codec = NodeCodec()
        registerHeadingEditingCodecs(codec); registerParagraphEditingCodecs(codec)
        let source = "# 标题:en{English heading}:\r\n\r\n:{outside\\*😀}:\r\n\r\n# plain\\*escape"
        let session = app.createEditingSession("task17-heading-source-map", source, codec)
        let old = session.snapshot(); let root = (old.tree.root as RawSyntaxNode).getOrThrow()
        let text = task17HeadingText(root, "English heading").getOrThrow()
        let payload = (text.payload as PersistentTextPayload).getOrThrow()
        let span = old.tree.resolvedSpan(text).getOrThrow()
        @Expect(old.tree.sourceTextEquals(span.startByte, span.endByte, payload), true)
        @Expect(old.tree.sourceTextEquals(span.startByte, span.endByte, PersistentTextPayload("Xnglish heading")), false)
        @Expect(old.tree.sourceTextEquals(-1, span.endByte, payload), false)
        let a = old.tree.sourceCoordinateAtByte(span.startByte).getOrThrow().utf16Offset
        let b = old.tree.sourceCoordinateAtByte(span.endByte).getOrThrow().utf16Offset
        @Expect(a, 8); @Expect(b, 23)
        task17ExpectHeadingRun(parseJson(StandardEditingPilot.renderChanges(old)), text.identity.nodeId, a, b)
        let universal = task17HeadingText(root, "outside*😀").getOrThrow()
        let universalStart = old.tree.sourceCoordinateAtByte(source.indexOf("outside").getOrThrow()).getOrThrow().utf16Offset
        task17ExpectNestedEscapeRun(parseJson(StandardEditingPilot.renderChanges(old)), universal.identity.nodeId, universalStart)
        let escaped = task17HeadingText(root, "plain*escape").getOrThrow()
        let escapedSpan = old.tree.resolvedSpan(escaped).getOrThrow()
        @Expect(old.tree.sourceTextEquals(escapedSpan.startByte, escapedSpan.endByte,
            (escaped.payload as PersistentTextPayload).getOrThrow()), false)
        let zh = setI18nTargetLanguage(session, "zh"); zh.release()
        let en = setI18nTargetLanguage(session, "en"); en.release()
        let at = source.indexOf("English heading").getOrThrow()
        session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "Z")])
        let result = session.flush(); @Expect(result.committed, true)
        let current = session.snapshot(); let nextSource = source[..at] + "Z" + source[at + 1..]
        let next = task17HeadingText((current.tree.root as RawSyntaxNode).getOrThrow(), "Znglish heading").getOrThrow()
        let nextSpan = current.tree.resolvedSpan(next).getOrThrow()
        task17ExpectHeadingRun(parseJson(StandardEditingPilot.renderChanges(current)), next.identity.nodeId,
            current.tree.sourceCoordinateAtByte(nextSpan.startByte).getOrThrow().utf16Offset,
            current.tree.sourceCoordinateAtByte(nextSpan.endByte).getOrThrow().utf16Offset)
        let currentUniversal = task17HeadingText((current.tree.root as RawSyntaxNode).getOrThrow(), "outside*😀").getOrThrow()
        task17ExpectNestedEscapeRun(parseJson(StandardEditingPilot.renderChanges(current)), currentUniversal.identity.nodeId, universalStart)
        let actual = current.tree.materializeLegacy(); let fresh = make("en").parse(nextSource)
        @Expect(actual.toHtml(), fresh.html()); @Expect(actual.toMarkdown(), fresh.markdown()); @Expect(actual.toTypst(), fresh.typst())
        @Expect(old.tree.sourceTextEquals(span.startByte, span.endByte, payload), true)
        task17ExpectHeadingRun(parseJson(StandardEditingPilot.renderChanges(old)), text.identity.nodeId, a, b)
        task17ExpectNestedEscapeRun(parseJson(StandardEditingPilot.renderChanges(old)), universal.identity.nodeId, universalStart)
        @Expect(old.tree.materializeLegacy().toHtml(), app.parse(source).html())
        old.release(); current.release(); session.close()
    }
}
