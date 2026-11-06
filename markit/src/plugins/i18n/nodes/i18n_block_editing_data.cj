package markit.plugins.i18n.nodes

import markit.core.block.BlockEditingFacet
import markit.core.inline.MappedInlineTextView
import markit.core.editing.SourceAnchor
import markit.plugins.standard.editing.StandardBlockRecovery

public class I18nBlockEditingData {
    private let fallbackIds: Array<Int64>
    private let primaryIds: Array<Int64>
    public let raw: MappedInlineTextView
    public let body: MappedInlineTextView
    public let recovery: StandardBlockRecovery
    public let provider: BlockEditingFacet
    public let deepFallbackEnd: ?SourceAnchor
    public let deepPrefixStart: ?SourceAnchor
    public let deepPrefixEnd: ?SourceAnchor
    public prop deepFallbackIds: Array<Int64> { get() { return fallbackIds.clone() } }
    public prop hasDeepFallback: Bool { get() { return !fallbackIds.isEmpty() } }
    public prop deepPrimaryIds: Array<Int64> { get() { return primaryIds.clone() } }
    public prop hasDeepPrimary: Bool { get() { return !primaryIds.isEmpty() } }
    public I18nBlockEditingData(raw: MappedInlineTextView, body: MappedInlineTextView,
        recovery: StandardBlockRecovery, provider: BlockEditingFacet,
        deepFallbackIds!: Array<Int64> = [], deepFallbackEnd!: ?SourceAnchor = None,
        deepPrimaryIds!: Array<Int64> = [], deepPrefixStart!: ?SourceAnchor = None, deepPrefixEnd!: ?SourceAnchor = None) {
        this.raw = raw; this.body = body; this.recovery = recovery; this.provider = provider
        fallbackIds = deepFallbackIds.clone()
        primaryIds = deepPrimaryIds.clone()
        this.deepFallbackEnd = deepFallbackEnd
        if (deepPrefixStart.isSome() != deepPrefixEnd.isSome()) { throw IllegalArgumentException("Incomplete I18n pending prefix") }
        this.deepPrefixStart = deepPrefixStart; this.deepPrefixEnd = deepPrefixEnd
    }
}
