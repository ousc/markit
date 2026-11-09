package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.ArrayList
import markit.Markit
import markit.core.block.{ParagraphBlockParser, LeafBlockParser, ContinuationBlockParser}
import markit.core.inline.{InlineParser, ParagraphEditingInventoryBinding}
import markit.core.nodes.{Node, NodeCodec, DocumentNode, TextNode, TypedNodeCodec, RawSyntaxNode}
import markit.core.source.{SourceSpan, SourceBuffer}
import markit.core.editing.{OwnedSemanticEffect, SourceAnchor, SourceVersionIdentity, EditingTextEdit, EditingRange, IncrementalParseRequest}
import markit.core.session.OwnedEffectStore
import markit.core.session.{ParseSession, ParagraphTermination}
import markit.core.source.SourceLine
import markit.core.plugin.{Plugin, PluginRegistrar}
import markit.plugins.standard.block.heading.*
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.pilot.StandardEditingPilot

private class HeadingBodyCalls { public var count: Int64 = 0 }
private class HeadingBodySpy <: ParagraphBlockParser & ParagraphEditingInventoryBinding {
    public HeadingBodySpy(private let actual: ParagraphBlockParser, private let calls: HeadingBodyCalls) {}
    public prop name: String { get() { return actual.name } }
    public prop ownerPlugin: String { get() { return actual.ownerPlugin } }
    public func parseIncremental<T>(request: IncrementalParseRequest<T>): T { return actual.parseIncremental(request) }
    public func bindEditingInventory(codec: NodeCodec, inlineParsers: Array<InlineParser>,
        leaves: Array<LeafBlockParser>, continuations: Array<ContinuationBlockParser>): ParagraphBlockParser {
        let bound = (actual as ParagraphEditingInventoryBinding).getOrThrow().bindEditingInventory(codec, inlineParsers, leaves, continuations)
        return HeadingBodySpy(bound, calls)
    }
    public func canStart(session: ParseSession, line: String): Bool { return actual.canStart(session, line) }
    public func normalizeLine(session: ParseSession, line: String): String { return actual.normalizeLine(session, line) }
    public func finalize(session: ParseSession, lines: ArrayList<SourceLine>, span: SourceSpan, termination: ParagraphTermination): Node {
        calls.count += 1
        return actual.finalize(session, lines, span, termination)
    }
}
private class HeadingBodySpyPlugin <: Plugin {
    public HeadingBodySpyPlugin(private let calls: HeadingBodyCalls) {}
    public prop name: String { get() { return "ParagraphPlugin" } }
    public prop version: String { get() { return "heading-body-spy" } }
    public func register(registrar: PluginRegistrar): Unit {
        ParagraphPlugin().register(registrar)
        registrar.paragraphBlockParsers[0] = HeadingBodySpy(registrar.paragraphBlockParsers[0], calls)
    }
}
private func headingWholeTextMatches(actual: String, expected: String): Bool {
    if (actual == expected) { return true }
    var first: Int64 = 0
    while (first < actual.size && first < expected.size && actual[first] == expected[first]) { first += 1 }
    println("heading fresh mismatch at UTF-8 byte ${first}; actual bytes=${actual.size}, expected bytes=${expected.size}")
    return false
}

private class HeadingTestBaseCodec <: TypedNodeCodec {
    public prop codecName: String { get() { return "heading-test.base" } }
    public func accepts(node: Node): Bool { return node is DocumentNode || node is TextNode }
    public func rawContentFollowsSource(_: Node): Bool { return true }
    public func createShallow(node: Node): Node {
        if (node is DocumentNode) { return DocumentNode(SourceBuffer()) }
        let text = (node as TextNode).getOrThrow()
        return TextNode(text.id, text.sourceSpan, text.content)
    }
}
private func headingTestCodec(): NodeCodec {
    let codec = NodeCodec(); codec.register(HeadingTestBaseCodec()); registerHeadingEditingCodecs(codec); return codec
}

@Test
@Tag[HeadingEditing, StandardEditing]
class Task07HeadingEditingTests {
    @TestCase
    func closableBodyAndNestedParentScopesMatchFreshWithoutMutatingOldSnapshots() {
        let text = "# secret #\n\nbody\n\n# shown\n\ntail"
        let editing = StandardEditingPilot.createSession("heading-visibility", text, closable: true)
        let before = editing.snapshot(); let body = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        @Expect(before.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(text, closable: true))
        editing.applyEdits(0, [EditingTextEdit(EditingRange(8, 10), "")])
        let changed = editing.flush(); @Expect(changed.committed, true); @Expect(changed.syntaxUnitsParsed, 1)
        let after = editing.snapshot(); let current = "# secret\n\nbody\n\n# shown\n\ntail"
        @Expect(after.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(current, closable: true))
        @Expect(refEq(after.tree.raw(body.identity.nodeId).getOrThrow(), body), true)
        @Expect(before.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(text, closable: true))
        let projection = (after.tree.exportProjection("HeadingPlugin").getOrThrow() as HeadingExportProjection).getOrThrow()
        @Expect(projection.visibilityRanges.isEmpty(), false)
        for (range in projection.visibilityRanges) { @Expect(range.end <= 2, true) }
        before.release(); after.release(); editing.close()

        let nestedText = "> # secret #\n>\n> hidden\n\noutside"
        let nested = StandardEditingPilot.createSession("heading-nested-visibility", nestedText, closable: true)
        let old = nested.snapshot(); let outside = (old.tree.root as RawSyntaxNode).getOrThrow().childAt(1)
        @Expect(old.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(nestedText, closable: true))
        @Expect(old.tree.materializeLegacy().toHtml().contains("outside"), true)
        let suffix = nestedText.indexOf(" #\n").getOrThrow()
        nested.applyEdits(0, [EditingTextEdit(EditingRange(suffix, suffix + 2), "")])
        @Expect(nested.flush().committed, true)
        let opened = nested.snapshot()
        @Expect(opened.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(nestedText[..suffix] + nestedText[suffix + 2..], closable: true))
        @Expect(refEq(opened.tree.raw(outside.identity.nodeId).getOrThrow(), outside), true)
        @Expect(old.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(nestedText, closable: true))
        old.release(); opened.release(); nested.close()
    }
    @TestCase
    func uniqueRenameCallsNoFollowingBodyParserAndSharesLongBody() {
        let calls = HeadingBodyCalls()
        let app = Markit.empty().use(HeadingBodySpyPlugin(calls)).use(HeadingPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
        let body = String.fromUtf8(Array<Byte>(65536, repeat: b'a'))
        let text = "# unique\n\n" + body + "\n\ntail"
        let editing = app.createEditingSession("heading-body-reuse", text, codec)
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let paragraph = root.childAt(1); let tail = root.childAt(2)
        calls.count = 0
        editing.applyEdits(0, [EditingTextEdit(EditingRange(2, 8), "renamed")])
        let changed = editing.flush(); @Expect(changed.committed, true); @Expect(changed.syntaxUnitsParsed, 1)
        @Expect(calls.count, 0)
        let after = editing.snapshot()
        @Expect(refEq(after.tree.raw(paragraph.identity.nodeId).getOrThrow(), paragraph), true)
        @Expect(refEq(after.tree.raw(tail.identity.nodeId).getOrThrow(), tail), true)
        @Expect((after.tree.exportProjection("HeadingPlugin").getOrThrow() as HeadingExportProjection).getOrThrow().visibilityRanges.isEmpty(), true)
        @Expect(headingWholeTextMatches(after.tree.materializeLegacy().toHtml(), app.parse("# renamed\n\n" + body + "\n\ntail").html()), true)
        @Expect(headingWholeTextMatches(before.tree.materializeLegacy().toHtml(), app.parse(text).html()), true)
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func scopeTransitionSummariesShareOldRootsAndKeepNestedVisibilityIndependent() {
        let source = SourceVersionIdentity("heading-scopes", 0)
        let hidden = HeadingVisibilityFact(1, 0, 2, true, SourceAnchor(source, 0))
        let inside = HeadingVisibilityFact(2, 0, 3, false, SourceAnchor(source, 20))
        let boundary = HeadingVisibilityFact(3, 0, 1, false, SourceAnchor(source, 30))
        let nested = HeadingVisibilityFact(4, 99, 1, true, SourceAnchor(source, 10))
        let resolve = { anchor: SourceAnchor => Some(anchor.byteOffset) }
        let old = HeadingScopeVisibilityIndex().updated([], [hidden, inside, boundary, nested], resolve, resolve)
        @Expect(old.stateAt(0, 25, resolve), 2)
        @Expect(old.stateAt(99, 25, resolve), 1)
        @Expect(old.stateAt(0, 30, resolve), 0)
        let opened = HeadingVisibilityFact(1, 0, 2, false, SourceAnchor(source, 0))
        let current = old.updated([hidden], [opened], resolve, resolve)
        @Expect(current.stateAt(0, 25, resolve), 0)
        @Expect(old.stateAt(0, 25, resolve), 2)
        @Expect(current.stateAt(99, 25, resolve), 1)
    }
    @TestCase
    func realAtxSessionRenamesAndInsertsDuplicateWithoutParsingUnchangedHeadings() {
        let markit = Markit(HeadingPlugin(numberingConfig: HeadingNumberingConfig(enabled: true)))
        let editing = markit.createEditingSession("real-headings", "# same\n# other\n# same\n", headingTestCodec())
        let before = editing.snapshot()
        let originalIndex = headingIndexFor(before.effects).getOrThrow()
        @Expect(originalIndex.size, 3)
        let indexOwner = before.effects.winner("standard.heading.index").getOrThrow().ownerId
        let beforeRoot = (before.tree.root as RawSyntaxNode).getOrThrow()
        let first = beforeRoot.childAt(0); let tail = beforeRoot.childAt(2)
        let tailText = tail.childAt(0)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(9, 14), "same")])
        let renamed = editing.flush()
        @Expect(renamed.committed, true)
        @Expect(renamed.syntaxUnitsParsed, 1)
        let after = editing.snapshot()
        @Expect(after.effects.winner("standard.heading.index").getOrThrow().ownerId, indexOwner)
        @Expect(headingIndexFor(after.effects).getOrThrow().at(2).getOrThrow().slugAllocation.uniqueSlug, "same-3")
        @Expect(originalIndex.at(2).getOrThrow().slugAllocation.uniqueSlug, "same-2")
        let afterRoot = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(first, afterRoot.childAt(0)), true)
        @Expect(tail.identity.nodeId, afterRoot.childAt(2).identity.nodeId)
        @Expect(refEq(tailText, afterRoot.childAt(2).childAt(0)), true)
        let legacy = after.tree.materializeLegacy()
        @Expect(legacy.children[1].slug, "same-2")
        @Expect(legacy.children[2].slug, "same-3")
        @Expect(legacy.children[2].string("number"), Some("3"))
        @Expect(legacy.toHtml(), markit.parse("# same\n# same\n# same\n").html())
        @Expect(before.tree.materializeLegacy().children[2].slug, "same-2")
        // Split one proven physical-line unit to insert another heading.
        editing.applyEdits(1, [EditingTextEdit(EditingRange(7, 7), "# same\n")])
        let inserted = editing.flush()
        @Expect(inserted.committed, true)
        @Expect(inserted.syntaxUnitsParsed, 1)
        let latest = editing.snapshot()
        @Expect(headingIndexFor(latest.effects).getOrThrow().size, 4)
        @Expect(headingIndexFor(before.effects).getOrThrow().size, 3)
        let latestRoot = latest.tree.materializeLegacy()
        @Expect(latestRoot.children.size, 4)
        @Expect(latestRoot.children[3].slug, "same-4")
        @Expect(latestRoot.children[3].string("number"), Some("4"))
        @Expect(latestRoot.toHtml(), markit.parse("# same\n# same\n# same\n# same\n").html())
        before.release(); after.release(); latest.release(); editing.close()
    }

    @TestCase
    func atxMatcherPreservesLegacyGrammarAndUnicodeOffsets() {
        let found = matchAtxHeading("  ### 中文😀 ###  ", closableEnabled: true).getOrThrow()
        @Expect(found.startByte, 2)
        @Expect(found.textStartByte, 6)
        @Expect(found.text, "中文😀")
        @Expect(found.level, 3)
        @Expect(found.closable, true)
        @Expect(matchAtxHeading("####### nope").isNone(), true)
        @Expect(matchAtxHeading("#no space").isNone(), true)
        @Expect(matchAtxHeading("    # indented").isNone(), true)
        @Expect(matchAtxHeading("# ").isNone(), true)
        @Expect(matchAtxHeading("# title #").getOrThrow().text, "title #")
    }

    @TestCase
    func completeStateCodecRestoresSlugCountersAndHiddenSection() {
        let numbers = HeadingNumberingConfig(enabled: true)
        let closable = HeadingClosableConfig(enabled: true)
        let state = HeadingSessionState(numberingConfig: numbers, closableConfig: closable)
        @Expect(state.uniqueSlug("same"), "same")
        @Expect(state.assignNumber(1), "1")
        let hidden = HeadingNode(1, SourceSpan.empty(), "secret", 2)
        hidden.setBool("closable", true)
        @Expect(state.acceptTopLevelNode(hidden), false)
        let saved = state.snapshot()
        state.uniqueSlug("same"); state.assignNumber(2)
        state.reset()
        @Expect(state.restoreSnapshot(saved), true)
        @Expect(state.uniqueSlug("same"), "same-2")
        @Expect(state.assignNumber(2), "1.1")
        @Expect(state.acceptTopLevelNode(Node("Paragraph")), false)
        @Expect(state.acceptTopLevelNode(HeadingNode(2, SourceSpan.empty(), "visible", 1)), true)
        let foreignState = HeadingSessionState()
        @Expect(foreignState.restoreSnapshot(saved), false)
        // The captured arrays remain detached after the live state changes.
        @Expect(state.restoreSnapshot(saved), true)
        @Expect(state.uniqueSlug("same"), "same-2")
    }

    @TestCase
    func typedCodecRetainsConstructorFieldsRawSpellingAndMetadata() {
        let node = HeadingNode(42, SourceSpan(2, 11, 2, 7), "中文", 3, slug: "custom")
        node.setRawContent("### 中文")
        node.setString("number", "2.3.1"); node.setBool("closable", true)
        let codec = NodeCodec(); registerHeadingEditingCodecs(codec)
        let cloned = (codec.clone(node) as HeadingNode).getOrThrow()
        @Expect(cloned.id, 42)
        @Expect(cloned.content, "中文")
        @Expect(cloned.rawContent(), "### 中文")
        @Expect(cloned.slug, "custom")
        @Expect(cloned.string("number"), Some("2.3.1"))
        @Expect(cloned.bool("closable"), Some(true))
        @Expect(refEq(node, cloned), false)
        @Expect(codec.supports(Node("Heading")), false)
    }

    @TestCase
    func orderedSlugBucketRenameAndRevocationPreserveOlderIndex() {
        let first = HeadingContribution(1, 10, "same", 1, false)
        let middle = HeadingContribution(2, 20, "other", 1, false)
        let last = HeadingContribution(3, 30, "same", 1, false)
        let a = HeadingOrderedIndex().change(Option<HeadingContribution>.None, Some(first)).index
        let b = a.change(Option<HeadingContribution>.None, Some(middle)).index
        let original = b.change(Option<HeadingContribution>.None, Some(last)).index
        @Expect(original.at(2).getOrThrow().slugAllocation.uniqueSlug, "same-2")
        let renamed = HeadingContribution(2, 20, "same", 1, false)
        let change = original.change(Some(middle), Some(renamed))
        @Expect(change.index.at(1).getOrThrow().slugAllocation.uniqueSlug, "same-2")
        @Expect(change.index.at(2).getOrThrow().slugAllocation.uniqueSlug, "same-3")
        @Expect(original.at(1).getOrThrow().slugAllocation.uniqueSlug, "other")
        @Expect(original.at(2).getOrThrow().slugAllocation.uniqueSlug, "same-2")
        let removed = change.index.change(Some(first), Option<HeadingContribution>.None).index
        @Expect(removed.at(0).getOrThrow().slugAllocation.uniqueSlug, "same")
        @Expect(removed.at(1).getOrThrow().slugAllocation.uniqueSlug, "same-2")
        @Expect(removed.size, 2)
    }

    @TestCase
    func numberingAndVisibilityPropagateOnlyThroughHeadingSuccessors() {
        let first = HeadingContribution(1, 10, "one", 1, false)
        let hidden = HeadingContribution(2, 20, "secret", 2, true)
        let nested = HeadingContribution(3, 30, "inside", 3, false)
        let next = HeadingContribution(4, 40, "next", 1, false)
        var index = HeadingOrderedIndex(numbering: HeadingNumberingConfig(enabled: true), closable: HeadingClosableConfig(enabled: true))
        for (entry in [first, hidden, nested, next]) { index = index.change(Option<HeadingContribution>.None, Some(entry)).index }
        @Expect(index.at(0).getOrThrow().number, "1")
        @Expect(index.at(1).getOrThrow().number, "1.1")
        @Expect(index.at(1).getOrThrow().visible, false)
        @Expect(index.at(2).getOrThrow().visible, false)
        @Expect(index.at(3).getOrThrow().visible, true)
        @Expect(index.at(3).getOrThrow().number, "2")
        let open = HeadingContribution(2, 20, "secret", 2, false)
        let edited = index.change(Some(hidden), Some(open)).index
        @Expect(edited.at(1).getOrThrow().visible, true)
        @Expect(edited.at(2).getOrThrow().visible, true)
        @Expect(index.at(2).getOrThrow().visible, false)
        let rename = edited.change(Some(open), Some(HeadingContribution(2, 20, "renamed", 2, false)))
        @Expect(rename.changed.size, 1)
    }

    @TestCase
    func contributionOwnershipCanBeRevokedWithoutMutatingPublishedSnapshot() {
        let store = OwnedEffectStore(); let transaction = store.beginTransaction()
        let value = HeadingContribution(7, 10, "same", 1, true,
            anchor: Some(SourceAnchor(SourceVersionIdentity("heading", 0), 10)))
        transaction.add(OwnedSemanticEffect(7, headingContributionKey(7), value, 10))
        transaction.commit()
        let before = store.snapshot()
        let removal = store.beginTransaction(); removal.revokeOwner(7); removal.commit()
        @Expect(store.winner(headingContributionKey(7)).isNone(), true)
        let preserved = (before.winner(headingContributionKey(7)).getOrThrow().payload as HeadingContribution).getOrThrow()
        @Expect(preserved.text, "same")
        @Expect(preserved.closable, true)
        @Expect(preserved.anchor.getOrThrow().byteOffset, 10)
    }
    @TestCase
    func deletingAcrossReorderedHeadingIdsDoesNotLeaveCollapsedSlugOwners() {
        let text = "# dup\n\n# dup\n\n# dup\n\n# dup\n\nend"
        let editing = StandardEditingPilot.createSession("heading-collapsed-order", text)
        let before = editing.snapshot()
        let prefix = "# dup\n\n"
        editing.applyEdits(0, [EditingTextEdit(EditingRange(0, 0), prefix)])
        @Expect(editing.flush().committed, true)
        let middle = editing.snapshot(); let current = prefix + text
        let survivor = (middle.tree.root as RawSyntaxNode).getOrThrow().childAt(4).identity.nodeId
        @Expect(middle.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(current))
        // The newly allocated heading ID is ahead of older, smaller IDs.
        // Deleting the prefix collapses all these old source anchors together.
        let removed = prefix.size * 4
        editing.applyEdits(1, [EditingTextEdit(EditingRange(0, removed), "")])
        let changed = editing.flush(); if (!changed.committed) { println(changed.reason) }
        @Expect(changed.committed, true)
        let after = editing.snapshot()
        @Expect((after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).identity.nodeId, survivor)
        @Expect(after.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(current[removed..]))
        @Expect(middle.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(current))
        @Expect(before.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(text))
        before.release(); middle.release(); after.release(); editing.close()
    }
    @TestCase
    func oneBatchInsertThenDeleteUsesActualMixedHeadingEpochs() {
        let text = "# start\n\n# dup\n\n# dup\n\n# dup\n\n# tail\n\nend"
        // Eight new owners force current-epoch values into the AVL search path.
        let prefix = "# extra\n\n# extra\n\n# extra\n\n# extra\n\n# extra\n\n# extra\n\n# extra\n\n# extra\n\n"
        let at = text.indexOf("# dup").getOrThrow() + "# dup\n\n".size
        let removed = "# dup\n\n# dup\n\n".size
        let editing = StandardEditingPilot.createSession("heading-batch-epochs", text)
        let before = editing.snapshot(); let tail = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(4)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(0, 0), prefix),
            EditingTextEdit(EditingRange(at, at + removed), "")])
        let result = editing.flush(); if (!result.committed) { println(result.reason) }
        @Expect(result.committed, true)
        let after = editing.snapshot(); let expected = prefix + text[..at] + text[at + removed..]
        @Expect(after.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(expected))
        @Expect((after.tree.root as RawSyntaxNode).getOrThrow().childAt(10).identity.nodeId, tail.identity.nodeId)
        @Expect(before.tree.materializeLegacy().toHtml(), StandardEditingPilot.fresh(text))
        before.release(); after.release(); editing.close()
    }
}
