package markit_kit.utils

import markit.core.nodes.{DocumentNode, Node}
import markit.plugins.standard.block.fenced_code_block.FencedCodeBlockNode
import markit.plugins.standard.inline.image.ImageNode
import markit.utils.TypstEscaper
import markit_kit.models.GlobalContext
import mermaid4cj.{MermaidRenderOptions, MermaidRenderer}
import std.fs.Path

// The one asset preparation implementation shared by chapter and Summary owners.
// It consumes the already-parsed owned document exactly once; no Markdown parser here.
public class TypstAssetPreparer {
    public static func prepare(document: DocumentNode, currentPagePath: String): Unit {
        let state = TypstAssetState(currentPagePath)
        rewriteLocalImagePaths(document, state)
        rewriteMermaidBlocks(document, state)
    }

    private static func rewriteMermaidBlocks(node: Node, state: TypstAssetState): Unit {
        for (i in 0..node.children.size) {
            let child = node.children[i]
            match (child) {
                case fenced: FencedCodeBlockNode =>
                    if (shouldRenderMermaidBlock(fenced)) {
                        if (let Some(rawTypst) <- renderMermaidBlock(fenced, state)) {
                            node.replaceChild(child, rawTypst)
                            continue
                        }
                    }
                case _ => ()
            }
            rewriteMermaidBlocks(child, state)
        }
    }

    private static func shouldRenderMermaidBlock(node: FencedCodeBlockNode): Bool {
        return node.fileGroups.isEmpty() && node.language.toAsciiLower() == "mermaid"
    }

    private static func renderMermaidBlock(node: FencedCodeBlockNode, state: TypstAssetState): ?Node {
        let assetInfo = state.nextMermaidAsset()
        let svgOutputPath = Path(state.outputBasePath).join(assetInfo.outputRelativePath).normalize()
        let result = try {
            MermaidRenderer().renderSvgFile(
                node.content(),
                svgOutputPath,
                options: MermaidRenderOptions(
                    classPrefix: "mk-mermaid",
                    idPrefix: "mk-mermaid-${state.mermaidAssetIndex()}",
                    availableWidth: Some(TypstDocumentBuilder.diagramContentWidthPx())
                )
            )
        } catch (e: Exception) {
            throw IllegalArgumentException(
                "TypstProcessor mermaid SVG render failed for ${state.currentPagePath}, fenced code node=${node.id}: ${e.toString()}")
        }
        for (message in result.diagnostics) {
            KitHooks.warn(
                "Mermaid ${state.currentPagePath} fenced source bytes ${node.sourceSpan.startByte}..${node.sourceSpan.endByte}; diagram-local diagnostic: ${message}")
        }
        if (result.svg.isEmpty()) {
            return None
        }

        let relativeTypstPath = state.toTypstGeneratedAssetPath(assetInfo.outputRelativePath)
        let escapedPath = TypstEscaper.escapeString(relativeTypstPath)
        let altText = TypstEscaper.escapeText("Mermaid diagram")
        let maxHeight = TypstDocumentBuilder.diagramMaxHeightMm()
        let typst = "#figure(markit-mermaid-image(\"${escapedPath}\", ${maxHeight}mm), " +
            "caption: [${altText}])\n\n"
        return Some(Node("RawTypst", literal: typst))
    }

    private static func rewriteLocalImagePaths(node: Node, state: TypstAssetState): Unit {
        match (node) {
            case image: ImageNode =>
                let src = image.src
                if (shouldRewriteLocalAssetPath(src)) {
                    image.src = state.toTypstAssetPath(src)
                }
            case _ => ()
        }

        for (child in node.children) {
            rewriteLocalImagePaths(child, state)
        }
    }

    private static func shouldRewriteLocalAssetPath(path: String): Bool {
        return PathUtils.isRelativeLocalPath(path)
    }
}

class TypstAssetState {
    public let currentPagePath: String
    public let outputBasePath: String
    public let useSharedPdfAssets: Bool
    private var mermaidCounter: Int64 = 0
    private var lastMermaidIndex: Int64 = 0

    public TypstAssetState(currentPagePath: String) {
        this.currentPagePath = if (currentPagePath.isEmpty()) {
            "merged.typ"
        } else {
            currentPagePath.replace("\\", "/")
        }
        let config = GlobalContext.renderConfig.getOrThrow()
        let pdfMode = config.outputFormat.toAsciiLower() == "pdf"
        this.useSharedPdfAssets = pdfMode
        this.outputBasePath = if (pdfMode) {
            Path(config.outputPath).parent.toString()
        } else {
            config.outputPath
        }
    }

    public func nextMermaidAsset(): TypstAssetInfo {
        let pagePath = normalizedAssetPage(currentPagePath)
        let index = mermaidCounter
        lastMermaidIndex = index
        mermaidCounter += 1
        return TypstAssetInfo("assets/typst/diagrams/${pagePath}/mermaid-${index}.svg")
    }

    public func mermaidAssetIndex(): Int64 {
        return lastMermaidIndex
    }

    public func toTypstAssetPath(assetPath: String): String {
        let normalizedAssetPath = normalizeRelativeAssetPath(assetPath)
        if (!useSharedPdfAssets) {
            return PathUtils.calculateRelativePath(currentPagePath, normalizedAssetPath).replace("\\", "/")
        }
        let sharedAssetPath = PathUtils.shiftPathToParent(normalizedAssetPath)
        return PathUtils.calculateRelativePath(currentPagePath, sharedAssetPath).replace("\\", "/")
    }

    public func toTypstGeneratedAssetPath(assetPath: String): String {
        let normalizedAssetPath = assetPath.replace("\\", "/")
        if (!useSharedPdfAssets) {
            return PathUtils.calculateRelativePath(currentPagePath, normalizedAssetPath).replace("\\", "/")
        }
        let sharedAssetPath = PathUtils.shiftPathToParent(normalizedAssetPath)
        return PathUtils.calculateRelativePath(currentPagePath, sharedAssetPath).replace("\\", "/")
    }

    private func normalizeRelativeAssetPath(assetPath: String): String {
        return PathUtils.resolveRelativeDocumentPath(currentPagePath, assetPath)
    }

    private func normalizedAssetPage(path: String): String {
        // Preserve a defensive unnamed-key fallback. The public asset-state constructor
        // already maps its empty currentPagePath to merged.typ before reaching here.
        if (path.isEmpty()) {
            return "document"
        }
        let normalized = Path(path.replace("\\", "/")).normalize().toString().replace("\\", "/")
        if (!PathUtils.isRelativeLocalPath(normalized) || normalized == "." || normalized == ".." ||
            normalized.startsWith("../")) {
            throw IllegalArgumentException("Typst generated assets require an output-relative page path: ${path}")
        }
        return normalized
    }
}

class TypstAssetInfo {
    public TypstAssetInfo(public let outputRelativePath: String) {}
}
