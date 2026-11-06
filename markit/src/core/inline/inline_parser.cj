package markit.core.inline

import markit.core.session.ParseSession
import markit.core.source.SourceSpan
import markit.core.editing.{IncrementalParser}

public interface InlineParser <: IncrementalParser {
    prop name: String
    prop ownerPlugin: String
    prop priority: Int64
    prop startBytes: Array<Byte>

    func tryParse(
        session: ParseSession,
        input: String,
        startByte: Int64,
        endByte: Int64,
        baseSpan: SourceSpan
    ): ?InlineParseResult
}

// Omission is equivalent to failed, side-effect-free attempts when none of
// these necessary bytes exist in the applicable immutable inline input.
protected interface InlineInputRequirement {
    prop requiredInputBytes: Array<Byte>
}
