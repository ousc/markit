package markit.plugins.anchor

import markit.core.nodes.Node
import markit.core.render.RenderRegistry
import markit.plugins.anchor.render.AnchorRenderUtils as AnchorRenderImplementation

// Preserve the public import/API. Internal renderers depend directly on the
// leaf utility package, so postprocessing may consume their typed payloads.
public class AnchorRenderUtils {
    public static func htmlAttributes(node: Node, registry: RenderRegistry): String {
        return AnchorRenderImplementation.htmlAttributes(node, registry)
    }
    public static func htmlClassAttribute(baseClass: String, node: Node, registry: RenderRegistry): String {
        return AnchorRenderImplementation.htmlClassAttribute(baseClass, node, registry)
    }
    public static func htmlSourceAttributes(node: Node): String {
        return AnchorRenderImplementation.htmlSourceAttributes(node)
    }
    public static func markdownLabel(node: Node): String {
        return AnchorRenderImplementation.markdownLabel(node)
    }
    public static func typstLabel(node: Node): String {
        return AnchorRenderImplementation.typstLabel(node)
    }
}
