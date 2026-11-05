package markit.core.inline

import markit.core.block.{ParagraphBlockParser, LeafBlockParser, ContinuationBlockParser}
import markit.core.nodes.NodeCodec

// Session-local configuration of the existing grammar inventory. Returning a
// clone prevents one editing session's codec from changing another session.
public interface ParagraphEditingInventoryBinding {
    func bindEditingInventory(codec: NodeCodec, inlineParsers: Array<InlineParser>,
        leafParsers: Array<LeafBlockParser>, continuationParsers: Array<ContinuationBlockParser>): ParagraphBlockParser
}
