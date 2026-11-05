package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.gfm.block.math_block.*

private func mathEditingCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerMathBlockEditingCodecs(codec); return codec
}
private func mathEditingApp(): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(MathBlockPlugin(config: MathBlockConfig(enableHtmlMathtex: false, enableTypstMathtex: false)))
}
@Test
@Tag[Task09MathBlockEditing, GfmEditing]
class Task09MathBlockEditingTests {
    @TestCase
    func localExpressionChangePreservesOldFormulaAndFollowingParagraph() {
        let source = "$$\r\nx^2 + y\r\n$$\r\n\ntail"
        let app = mathEditingApp(); let editing = app.createEditingSession("math-expression", source, mathEditingCodec())
        let before = editing.snapshot(); let root = (before.tree.root as RawSyntaxNode).getOrThrow()
        let formula = root.childAt(0); let tail = root.childAt(1)
        editing.applyEdits(0, [EditingTextEdit(EditingRange(6, 7), "3")])
        let result = editing.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
        let after = editing.snapshot(); let next = (after.tree.root as RawSyntaxNode).getOrThrow()
        @Expect(next.childAt(0).identity.nodeId, formula.identity.nodeId); @Expect(refEq(tail, next.childAt(1)), true)
        let node = (after.tree.materializeLegacy().children[0] as MathBlockNode).getOrThrow()
        @Expect(node.content, "x^3 + y"); @Expect(node.rawContent().contains("\r\n"), true)
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse("$$\r\nx^3 + y\r\n$$\r\n\ntail").html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(source).html())
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func missingClosingDelimiterUsesRealParagraphAndCanRecoverFormula() {
        let app = mathEditingApp(); let source = "$$\nx^2\n$$\n\ntail"
        let editing = app.createEditingSession("math-close", source, mathEditingCodec())
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(7, 9), "")])
        let first = editing.flush(); @Expect(first.reason, ""); @Expect(first.committed, true)
        let middle = editing.snapshot()
        @Expect(middle.tree.materializeLegacy().toHtml(), app.parse("$$\nx^2\n\n\ntail").html())
        editing.applyEdits(1, [EditingTextEdit(EditingRange(7, 7), "$$")])
        let second = editing.flush(); @Expect(second.reason, ""); @Expect(second.committed, true)
        let restored = editing.snapshot(); @Expect(restored.tree.materializeLegacy().toHtml(), app.parse(source).html())
        editing.applyEdits(2, [EditingTextEdit(EditingRange(5, 6), "3")])
        let third = editing.flush(); @Expect(third.reason, ""); @Expect(third.committed, true)
        let after = editing.snapshot()
        @Expect(after.tree.materializeLegacy().toHtml(), app.parse("$$\nx^3\n$$\n\ntail").html())
        @Expect(before.tree.materializeLegacy().toHtml(), app.parse(source).html())
        before.release(); middle.release(); restored.release(); after.release(); editing.close()
    }
}
