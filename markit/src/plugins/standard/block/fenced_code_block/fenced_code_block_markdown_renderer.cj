package markit.plugins.standard.block.fenced_code_block

import markit.core.nodes.Node
import markit.core.render.{MarkdownRenderer, RenderRegistry, TextWriter}
import markit.plugins.anchor.render.AnchorRenderUtils
import markit.utils.TextRenderUtils

public class FencedCodeBlockMarkdownRenderer <: MarkdownRenderer {
    public FencedCodeBlockMarkdownRenderer(private let targetLanguage!: String = "") {}

    public prop ownerPlugin: String {
        get() {
            return "FencedCodeBlockPlugin"
        }
    }

    public func writeMarkdown(node: Node, out: TextWriter, registry: RenderRegistry): Unit {
        if (let fenced: FencedCodeBlockNode <- node) {
            if (let Some(current) <- fenced.renderingConfig) {
                if (current.targetLanguage != targetLanguage) {
                    FencedCodeBlockMarkdownRenderer(targetLanguage: current.targetLanguage).writeMarkdown(node, out, registry); return
                }
            }
            let fence = TextRenderUtils.repeat(String.fromUtf8([fenced.fenceMarker]), fenced.fenceLength)
            let opening = fence + renderInfoSuffix(fenced) + AnchorRenderUtils.markdownLabel(fenced)
            let content = FencedCodeBlockLineRuleUtils.filterContentForLanguage(
                fenced.content(),
                fenced.i18nLines,
                targetLanguage
            )
            out.write(opening + "\n" + content + "\n" + fence + "\n\n")
            return
        }

        out.write("```" + AnchorRenderUtils.markdownLabel(node) + "\n" + node.literal + "\n```\n\n")
    }

    private func renderInfoSuffix(node: FencedCodeBlockNode): String {
        return node.language
    }
}
