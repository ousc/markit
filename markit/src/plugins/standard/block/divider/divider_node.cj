package markit.plugins.standard.block.divider

import markit.core.nodes.Node
import markit.core.source.SourceSpan
import markit.plugins.standard.editing.{StandardBlockRecovery, StandardBlockRecoveryCarrier}

public class DividerNode <: Node & StandardBlockRecoveryCarrier {
    public let marker: Byte
    public let markerCount: Int64

    public DividerNode(
        id: Int64,
        sourceSpan: SourceSpan,
        marker!: Byte = b'-',
        markerCount!: Int64 = 3,
        public let editingRecovery!: ?StandardBlockRecovery = None
    ) {
        super("Divider", id: id, sourceSpan: sourceSpan)
        this.marker = marker
        this.markerCount = markerCount
        setString("marker", String.fromUtf8([marker]))
        setInt("markerCount", markerCount)
    }

    public override prop name: String {
        get() {
            return "DividerNode"
        }
    }
    public prop blockRecovery: ?StandardBlockRecovery { get() { return editingRecovery } }

    public func isHyphenLine(): Bool {
        return marker == b'-' && markerCount >= 3
    }
}
