package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.fenced_code_block.*
import markit.plugins.standard.pilot.{StandardEditingPilot, StandardPilotResources}
import markit.plugins.gfm.block.math_block.*
import markit.plugins.gfm.inline.inline_math.*
import mathtex.MathRenderer
import mermaid4cj.MermaidRenderer

private class ResourceRevision { var checks: Int64 = 0 }
@Test
@Tag[Task13MathMermaidResources]
class Task13MathMermaidResourcesTests {
    @TestCase
    func canceledCodeRowCandidateCanRetryAndResourceRevisionsKeepTheSyntaxSnapshot() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: FencedCodeBlockConfig(
            codehlGrammarDirs: ["C:/Users/Shawn/markit/codehl/assets/grammars"],
            codehlThemeDirs: ["C:/Users/Shawn/markit/codehl/assets/themes"])))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec)
        let text = "```json\n{\n  \"a\": 1\n}\n```\n\ntail"
        let session = app.createEditingSession("code-row-cancel", text, codec)
        let resources = StandardPilotResources(); let before = session.snapshot()
        StandardEditingPilot.renderChanges(before, resources: Some(resources))
        let at = text.indexOf(": 1").getOrThrow() + 2
        session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "2")])
        let flushed = session.flush(); @Expect(flushed.reason, ""); @Expect(flushed.committed, true)
        let after = session.snapshot(); let revision = ResourceRevision()
        let obsolete = StandardEditingPilot.renderChangesIfCurrent(after, { =>
            revision.checks += 1; revision.checks < 2
        }, previous: Some(before), resources: Some(resources))
        @Expect(obsolete.isNone(), true)
        let accepted = StandardEditingPilot.renderChangesIfCurrent(after, { => true }, previous: Some(before), resources: Some(resources))
        @Expect(accepted.isSome(), true); @Expect(resources.lastTokenizeCalls, 1); @Expect(resources.lastLineWriterCalls, 1)
        let root = (after.tree.root as RawSyntaxNode).getOrThrow()
        resources.setRevisions("theme2", "initial")
        StandardEditingPilot.renderChanges(after, previous: Some(after), resources: Some(resources))
        @Expect(resources.lastTokenizeCalls, 0); @Expect(resources.lastLineWriterCalls > 0, true)
        resources.setRevisions("theme2", "grammar2")
        StandardEditingPilot.renderChanges(after, previous: Some(after), resources: Some(resources))
        @Expect(resources.lastTokenizeCalls > 0, true); @Expect(refEq(root, (after.tree.root as RawSyntaxNode).getOrThrow()), true)
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(text[..at] + "2" + text[at + 1..]).html())
        resources.close(); before.release(); after.release(); session.close()
    }
    @TestCase
    func actualMathRenderersShareOneChangedExpressionAcrossHtmlAndTypst() {
        let app = Markit.empty().use(ParagraphPlugin()).use(InlineMathPlugin()).use(MathBlockPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerMathBlockEditingCodecs(codec)
        let text = "lead $x+97001$ and $y+97002$\n\n$$\nz+97003\n$$\n\ntail"
        let initial = MathRenderer.sharedCacheStats()
        let session = app.createEditingSession("math-resources", text, codec)
        let before = session.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let block = root.childAt(1); let tail = root.childAt(2)
        @Expect(MathRenderer.sharedCacheStats().parseCalls, initial.parseCalls)
        let first = StandardEditingPilot.renderChanges(before)
        let originalTypst = before.tree.materializeLegacy().toTypst()
        let warm = MathRenderer.sharedCacheStats()
        @Expect(warm.parseCalls - initial.parseCalls, 3); @Expect(warm.writerCalls - initial.writerCalls, 6)
        let at = text.indexOf("97001").getOrThrow() + 4
        session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "4")])
        let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = session.snapshot(); let currentRoot = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(block, currentRoot.childAt(1)), true); @Expect(refEq(tail, currentRoot.childAt(2)), true)
        let patch = StandardEditingPilot.renderChanges(after, previous: Some(before))
        let typst = after.tree.materializeLegacy().toTypst()
        let changed = MathRenderer.sharedCacheStats()
        @Expect(changed.parseCalls - warm.parseCalls, 1); @Expect(changed.writerCalls - warm.writerCalls, 2)
        @Expect(patch.size < first.size, true)
        let current = text[..at] + "4" + text[at + 1..]
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(current).html())
        @Expect(typst, app.parse(current).typst())
        @Expect(before.tree.materializeLegacy().toTypst(), originalTypst)
        before.release(); after.release(); session.close()
    }
    @TestCase
    func movingUnchangedMathOnlyUpdatesSourceWithoutNativeWriterCalls() {
        let app = Markit.empty().use(ParagraphPlugin()).use(InlineMathPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let text = "lead $x+97117$ end"
        let session = app.createEditingSession("math-position", text, codec)
        let before = session.snapshot(); StandardEditingPilot.renderChanges(before)
        let typst = before.tree.materializeLegacy().toTypst(); let warm = MathRenderer.sharedCacheStats()
        let oldMath = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(1)
        session.applyEdits(0, [EditingTextEdit(EditingRange(0, 0), "new ")])
        let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = session.snapshot(); StandardEditingPilot.renderChanges(after, previous: Some(before))
        let nextMath = (after.tree.root as RawSyntaxNode).getOrThrow().childAt(0).childAt(1)
        @Expect(nextMath.identity.nodeId, oldMath.identity.nodeId)
        @Expect(after.tree.materializeLegacy().toTypst(), "new " + typst)
        @Expect(MathRenderer.sharedCacheStats().parseCalls, warm.parseCalls)
        @Expect(MathRenderer.sharedCacheStats().writerCalls, warm.writerCalls)
        @Expect(before.tree.materializeLegacy().toTypst(), typst)
        before.release(); after.release(); session.close()
    }
    @TestCase
    func actualMermaidFencesAreLazyAndOnlyTheChangedDiagramRecomputes() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: FencedCodeBlockConfig()))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec)
        let text = "```mermaid\nflowchart LR\nA[resource-98101]-->B\n```\n\n```mermaid\nflowchart LR\nC[resource-98102]-->D\n```\n\ntail"
        let initial = MermaidRenderer.sharedCacheStats(); let codehlCalls = fencedCodeHighlightCalls()
        let full = app.parse(text); full.markdown(); full.typst()
        @Expect(MermaidRenderer.sharedCacheStats().parseCalls, initial.parseCalls)
        let session = app.createEditingSession("mermaid-resources", text, codec)
        let before = session.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let cold = root.childAt(1); let tail = root.childAt(2)
        before.tree.materializeLegacy().toMarkdown(); before.tree.materializeLegacy().toTypst()
        @Expect(MermaidRenderer.sharedCacheStats().parseCalls, initial.parseCalls)
        StandardEditingPilot.renderChanges(before)
        let warm = MermaidRenderer.sharedCacheStats()
        @Expect(warm.parseCalls - initial.parseCalls, 2); @Expect(warm.layoutCalls - initial.layoutCalls, 2)
        // Each diagram emits one CSS-themed SVG; both parsed layouts stay cached.
        @Expect(warm.writerCalls - initial.writerCalls, 2)
        @Expect(fencedCodeHighlightCalls(), codehlCalls)
        let at = text.indexOf("98101").getOrThrow() + 4
        session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 1), "3")])
        let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = session.snapshot(); let nextRoot = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(cold, nextRoot.childAt(1)), true); @Expect(refEq(tail, nextRoot.childAt(2)), true)
        let patch = StandardEditingPilot.renderChanges(after, previous: Some(before))
        let changed = MermaidRenderer.sharedCacheStats()
        @Expect(changed.parseCalls - warm.parseCalls, 1); @Expect(changed.layoutCalls - warm.layoutCalls, 1)
        @Expect(changed.writerCalls - warm.writerCalls, 1)
        @Expect(fencedCodeHighlightCalls(), codehlCalls)
        @Expect(patch.contains("mk-mermaid-${cold.identity.nodeId}-css"), false)
        let current = text[..at] + "3" + text[at + 1..]
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse(current).html())
        @Expect(before.tree.materializeLegacy().toHtml(), full.html())
        before.release(); after.release(); session.close()
    }
    @TestCase
    func manuallyProvidedNativeMetadataWinsWithoutCallingEitherNativeService() {
        let app = Markit.empty().use(FencedCodeBlockPlugin())
        let text = "```mermaid\nflowchart LR\nA-->B\n```"
        let initial = MermaidRenderer.sharedCacheStats(); let codehl = fencedCodeHighlightCalls()
        let result = app.parse(text)
        let node = (result.root().children[0] as FencedCodeBlockNode).getOrThrow()
        node.setString("mermaid4cj.html", "<svg data-manual=\"yes\"></svg>")
        node.setString("codehl.html.dual", "<pre>unused manual code</pre>")
        @Expect(result.html(), "<svg data-manual=\"yes\"></svg>")
        @Expect(result.markdown().contains("flowchart LR"), true)
        @Expect(result.typst().contains("flowchart LR"), true)
        @Expect(MermaidRenderer.sharedCacheStats().parseCalls, initial.parseCalls)
        @Expect(fencedCodeHighlightCalls(), codehl)
    }
    @TestCase
    func languageSwitchAndPositionChangesKeepTheOtherDiagramContainerAndPrefix() {
        let app = Markit.empty().use(ParagraphPlugin()).use(FencedCodeBlockPlugin(config: FencedCodeBlockConfig(enableCodehl: false)))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec)
        let text = "lead\n\n```mermaid\nflowchart LR\nA[resource-98301]-->B\n```\n\n```mermaid\nflowchart LR\nC[resource-98302]-->D\n```"
        let session = app.createEditingSession("mermaid-language", text, codec)
        let before = session.snapshot(); StandardEditingPilot.renderChanges(before)
        let cold = (before.tree.root as RawSyntaxNode).getOrThrow().childAt(2)
        let at = text.indexOf("mermaid").getOrThrow()
        session.applyEdits(0, [EditingTextEdit(EditingRange(at, at + 7), "text")])
        let first = session.flush(); @Expect(first.reason, ""); @Expect(first.committed, true)
        let middle = session.snapshot(); let switched = (middle.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(refEq(cold, switched.childAt(2)), true)
        let changed = StandardEditingPilot.renderChanges(middle, previous: Some(before))
        @Expect(changed.contains("mermaid4cj-container"), false)
        @Expect(middle.tree.materializeLegacy().toMarkdown(), app.parse(text[..at] + "text" + text[at + 7..]).markdown())
        session.applyEdits(1, [EditingTextEdit(EditingRange(at, at + 4), "mermaid")])
        let second = session.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let restored = session.snapshot(); let warm = MermaidRenderer.sharedCacheStats()
        @Expect(refEq(cold, (restored.tree.root as RawSyntaxNode).getOrThrow().childAt(2)), true)
        let repaired = StandardEditingPilot.renderChanges(restored, previous: Some(middle))
        @Expect(repaired.contains("mermaid4cj-container"), true)
        @Expect(repaired.contains("mk-mermaid-${cold.identity.nodeId}-css"), false)
        @Expect(MermaidRenderer.sharedCacheStats().parseCalls, warm.parseCalls)
        @Expect(MermaidRenderer.sharedCacheStats().layoutCalls, warm.layoutCalls)
        let moved = MermaidRenderer.sharedCacheStats()
        session.applyEdits(2, [EditingTextEdit(EditingRange(0, 0), "new ")])
        let third = session.flush(); @Expect(third.reason, ""); @Expect(third.committed, true)
        let after = session.snapshot(); StandardEditingPilot.renderChanges(after, previous: Some(restored))
        @Expect(refEq(cold, (after.tree.root as RawSyntaxNode).getOrThrow().childAt(2)), true)
        @Expect(MermaidRenderer.sharedCacheStats().parseCalls, moved.parseCalls)
        @Expect(MermaidRenderer.sharedCacheStats().layoutCalls, moved.layoutCalls)
        @Expect(MermaidRenderer.sharedCacheStats().writerCalls, moved.writerCalls)
        @Expect(before.tree.materializeLegacy().toMarkdown(), app.parse(text).markdown())
        before.release(); middle.release(); restored.release(); after.release(); session.close()
    }
    @TestCase
    func sourceAdvanceDuringRenderDeclinesTheEntireObsoleteResourceTransaction() {
        let app = Markit.empty().use(ParagraphPlugin()).use(MathBlockPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerMathBlockEditingCodecs(codec)
        let text = "$$\nx+98201\n$$"
        let session = app.createEditingSession("resource-cancel", text, codec)
        let before = session.snapshot(); let revision = ResourceRevision()
        let obsolete = StandardEditingPilot.renderChangesIfCurrent(before, { =>
            revision.checks += 1
            if (revision.checks == 2) { session.applyEdits(0, [EditingTextEdit(EditingRange(3, 4), "y")]) }
            session.source.current.identity.version == before.tree.version
        })
        @Expect(obsolete.isNone(), true); @Expect(session.versions.sourceVersion, 1); @Expect(session.versions.parseVersion, 0)
        let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = session.snapshot()
        @Expect(StandardEditingPilot.renderChangesIfCurrent(after, { => session.source.current.identity.version == after.tree.version }).isSome(), true)
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(text).html())
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse("$$\ny+98201\n$$").html())
        before.release(); after.release(); session.close()
    }
}
