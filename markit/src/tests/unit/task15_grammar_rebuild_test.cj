package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.incremental.EditingDocumentSnapshot
import markit.core.nodes.{NodeCodec, RawSyntaxNode, MaterializableNodePayload}
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.plugins.standard.block.heading.{HeadingPlugin, HeadingClosableConfig, HeadingNode, registerHeadingEditingCodecs}

private func grammarConfigurationApp(closable: Bool): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin(closableConfig: HeadingClosableConfig(enabled: closable)))
}
private func grammarConfigurationCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec); return codec
}
private func grammarConfigurationFresh(snapshot: EditingDocumentSnapshot, closable: Bool, source: String): Unit {
    let expected = grammarConfigurationApp(closable).parse(source); let actual = snapshot.tree.materializeLegacy()
    @Expect(actual.toHtml(), expected.html()); @Expect(actual.toMarkdown(), expected.markdown()); @Expect(actual.toTypst(), expected.typst())
}

@Test
@Tag[Task15GrammarRebuild, WorkspaceEditing]
class Task15GrammarRebuildTests {
    @TestCase
    func newClosableGrammarUsesTheSameAcceptedStoreAndDiscardingCandidatesLeavesTheOldSessionUsable() {
        let source = "# A #\n\nbody\n\n# B"
        let original = grammarConfigurationApp(true).createEditingSession("grammar-rebuild", source, grammarConfigurationCodec())
        let oldest = original.snapshot(); let oldestHtml = oldest.tree.materializeLegacy().toHtml()
        try {
            let at = source.indexOf("body").getOrThrow()
            original.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "B")])
            let update = original.flush(); @Expect(update.reason, ""); @Expect(update.committed, true)
            let accepted = original.snapshot(); let acceptedSource = "# A #\n\nBody\n\n# B"
            let acceptedRoot = (accepted.tree.root as RawSyntaxNode).getOrThrow()
            let sourceRoot = original.source.current
            try {
                grammarConfigurationFresh(accepted, true, acceptedSource)
                @Expect(original.versions.sourceVersion, 1); @Expect(original.versions.parseVersion, 1)
                var rejected = false
                try {
                    grammarConfigurationApp(false).createEditingSession("wrong-document", original.source, grammarConfigurationCodec())
                } catch (_: IllegalArgumentException) { rejected = true }
                @Expect(rejected, true)
                @Expect(refEq((sourceRoot as Object).getOrThrow(), (original.source.current as Object).getOrThrow()), true)
                let candidate = grammarConfigurationApp(false).createEditingSession("grammar-rebuild", original.source, grammarConfigurationCodec())
                let rebuilt = candidate.snapshot()
                try {
                    @Expect(refEq(original.source, candidate.source), true)
                    @Expect(refEq((sourceRoot as Object).getOrThrow(), (candidate.source.current as Object).getOrThrow()), true)
                    @Expect(candidate.versions.sourceVersion, 1); @Expect(candidate.versions.parseVersion, 1)
                    grammarConfigurationFresh(rebuilt, false, acceptedSource)
                    let visible = rebuilt.tree.materializeLegacy()
                    @Expect((visible.children[0] as HeadingNode).getOrThrow().content, "A #")
                    @Expect(visible.toHtml().contains("Body"), true)
                    let newRaw = ((rebuilt.tree.root as RawSyntaxNode).getOrThrow()).childAt(0)
                    let oldRaw = acceptedRoot.childAt(0)
                    @Expect(((oldRaw.payload as MaterializableNodePayload).getOrThrow().materializeShallow() as HeadingNode).getOrThrow().content, "A")
                    @Expect(((newRaw.payload as MaterializableNodePayload).getOrThrow().materializeShallow() as HeadingNode).getOrThrow().content, "A #")
                    @Expect(oldRaw.childCount, 1); @Expect(newRaw.childCount, 1)
                    let oldSpan = accepted.tree.resolvedSpan(oldRaw.childAt(0)).getOrThrow()
                    let newSpan = rebuilt.tree.resolvedSpan(newRaw.childAt(0)).getOrThrow()
                    @Expect(oldSpan.startByte, 2); @Expect(oldSpan.endByte, 3)
                    @Expect(newSpan.startByte, 2); @Expect(newSpan.endByte, 5)
                    let closedAgain = grammarConfigurationApp(true).createEditingSession("grammar-rebuild", original.source, grammarConfigurationCodec())
                    let closedView = closedAgain.snapshot()
                    try {
                        grammarConfigurationFresh(closedView, true, acceptedSource)
                        @Expect(closedAgain.versions.sourceVersion, 1)
                        @Expect(closedView.tree.materializeLegacy().toHtml().contains("Body"), false)
                    } finally { closedView.release(); closedAgain.close() }
                    // An uncommitted grammar candidate is simply discarded.
                    // Closing it never closes the shared accepted source store.
                    candidate.close()
                    @Expect(original.source.current.identity.version, 1)
                    let b = acceptedSource.lastIndexOf("# B").getOrThrow() + 2
                    original.applyEdits(1, [EditingTextEdit(EditingRange(b, b + 1), "C")])
                    let next = original.flush(); @Expect(next.reason, ""); @Expect(next.committed, true)
                    let current = original.snapshot()
                    try {
                        grammarConfigurationFresh(current, true, "# A #\n\nBody\n\n# C")
                        @Expect(original.versions.sourceVersion, 2); @Expect(original.versions.parseVersion, 2)
                        grammarConfigurationFresh(rebuilt, false, acceptedSource)
                        grammarConfigurationFresh(accepted, true, acceptedSource)
                        @Expect(oldest.tree.materializeLegacy().toHtml(), oldestHtml)
                    } finally { current.release() }
                } finally { rebuilt.release(); candidate.close() }
            } finally { accepted.release() }
        } finally { oldest.release(); original.close() }
    }
}
