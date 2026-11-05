package markit.plugins.standard.block.fenced_code_block

import mermaid4cj.{MermaidHtmlOptions, MermaidHtmlThemeMode, MermaidRenderer}

class FencedCodeBlockMermaidRenderer {
    static func renderInto(node: FencedCodeBlockNode, config: FencedCodeBlockConfig): Unit {
        if (!accepts(node, config)) {
            return
        }

        node.setString("mermaid4cj.html", renderContent(node.literal, node.id))
    }
    static func accepts(node: FencedCodeBlockNode, config: FencedCodeBlockConfig): Bool {
        return config.enableMermaid && node.fileGroups.isEmpty() && normalizeLanguage(node.language) == "mermaid"
    }
    static func renderContent(content: String, nodeId: Int64): String {
        let result = try {
            MermaidRenderer().renderMarkitHtml(
                content,
                options: MermaidHtmlOptions(
                    themeMode: MermaidHtmlThemeMode.Dual,
                    classPrefix: "mk-mermaid",
                    idPrefix: "mk-mermaid-${nodeId}"
                )
            )
        } catch (e: Exception) {
            throw IllegalArgumentException("mermaid render failed for fenced code node=${nodeId}: ${e.toString()}")
        }
        return result.html
    }

    private static func normalizeLanguage(language: String): String {
        return language.trimAscii().toAsciiLower()
    }
}
