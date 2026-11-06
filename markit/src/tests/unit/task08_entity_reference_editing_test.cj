package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.commonmark.inline.entity_reference.{EntityReferencePlugin, EntityReferenceNode}

@Test
@Tag[CommonMarkEntityReferenceEditing, CommonMarkEditing]
class Task08EntityReferenceEditingTests {
    @TestCase
    func actualTypedGrammarRetainsOldSnapshotAndUntouchedSibling() {
        let app = Markit.empty().use(ParagraphPlugin()).use(EntityReferencePlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix &#x4E2D; 中文 suffix\n\ntail"
        let editing = app.createEditingSession("commonmark-entity_reference", text, codec)
        let before = editing.snapshot()
        let old = task07StandardInlineFind(before.tree.materializeLegacy(), "EntityReference").getOrThrow()
        let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        let needle = "4E2D"; let at = text.indexOf(needle).getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + needle.size), "1F600")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true); @Expect(result.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let current = task07StandardInlineFind(legacy, "EntityReference").getOrThrow()
        let value = (current as EntityReferenceNode).getOrThrow()
        @Expect(value.entityValue, "#x1F600")
        @Expect(value.entityReference, "&#x1F600;")
        @Expect(value.entityTypeName(), "Hexadecimal")
        let expected = text[..at] + "1F600" + text[at + needle.size..]
        let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html())
        @Expect(legacy.toMarkdown(), fresh.markdown())
        @Expect(legacy.toTypst(), fresh.typst())
        @Expect(old.rawContent(), "&#x4E2D;")
        @Expect(current.rawContent(), "&#x1F600;")
        @Expect(refEq(tail, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(1)), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func failedCandidateBecomesActualSyntaxAfterDelimiterInsertion() {
        let app = Markit.empty().use(ParagraphPlugin()).use(EntityReferencePlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "prefix &copy suffix\n\ntail"
        let editing = app.createEditingSession("commonmark-entity_reference-failed", text, codec)
        let before = editing.snapshot()
        @Expect(task07StandardInlineFind(before.tree.materializeLegacy(), "EntityReference").isNone(), true)
        let at = text.indexOf(" suffix").getOrThrow()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at), ";")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let expected = text[..at] + ";" + text[at..]
        @Expect(task07StandardInlineFind(after.tree.materializeLegacy(), "EntityReference").isSome(), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(expected).html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func actualSemicolonDistanceThirtyTwoBoundaryIsRecovered() {
        let app = Markit.empty().use(ParagraphPlugin()).use(EntityReferencePlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let digits = String.fromUtf8(Array<Byte>(31, repeat: b'1'))
        let text = "prefix &#" + digits + "; suffix\n\ntail"
        let editing = app.createEditingSession("entity-semicolon-boundary", text, codec)
        let before = editing.snapshot()
        @Expect(task07StandardInlineFind(before.tree.materializeLegacy(), "EntityReference").isNone(), true)
        let at = text.indexOf(";").getOrThrow() - 1
        editing.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let legacy = after.tree.materializeLegacy()
        let value = (task07StandardInlineFind(legacy, "EntityReference").getOrThrow() as EntityReferenceNode).getOrThrow()
        @Expect(value.entityValue.size, 31)
        @Expect(value.entityTypeName(), "Decimal")
        @Expect(value.rawContent().size, 33)
        let expected = text[..at] + text[at + 1..]
        let fresh = app.parse(expected)
        @Expect(legacy.toHtml(), fresh.html())
        @Expect(legacy.toMarkdown(), fresh.markdown())
        @Expect(legacy.toTypst(), fresh.typst())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        before.release(); after.release(); editing.close()
    }

}
