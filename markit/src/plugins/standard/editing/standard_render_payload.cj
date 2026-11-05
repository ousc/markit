package markit.plugins.standard.editing

import markit.core.nodes.Node

// Explicit render-only projection: payload providers may omit a large logical
// literal/raw export when their renderer consumes the independently held child
// units instead. This is not a legacy materialization or syntax decoder.
public interface StandardRenderPayload {
    func materializeRenderShallow(): Node
    // Optional exclusive child endpoint supplied by the actual typed renderer
    // provider (for example, omitted terminal breaks). None renders all children.
    func renderChildrenEnd(): ?Int64 { return None }
}
