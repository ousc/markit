package markit.plugins.standard.editing

import markit.core.block.BlockEditingContext
import markit.core.editing.{IncrementalStatePayload, SourceVersionIdentity}

// Only a provider's actual mapped-input scope may supply this evidence. It
// proves normalized spelling, not byte identity with the physical source.
// Keeping the immutable source and mapping identity prevents a restored state
// from silently authorizing a different document/version or unmapped input.
public interface StandardRawSpellingProof <: IncrementalStatePayload {
    prop normalized: Bool
    prop rawSource: SourceVersionIdentity
    prop rawMappingIdentity: String
}

public func standardRawSpellingProof(context: BlockEditingContext): ?StandardRawSpellingProof {
    if (let Some(state) <- context.readState("standard.paragraph.mapping")) {
        if (let proof: StandardRawSpellingProof <- state) {
            if (proof.normalized && proof.rawSource.documentId == context.documentId &&
                proof.rawSource.version == context.sourceVersion && !proof.rawMappingIdentity.isEmpty()) {
                return Some(proof)
            }
        }
    }
    return None
}
public func standardNormalizedRaw(context: BlockEditingContext): Bool {
    return standardRawSpellingProof(context).isSome()
}
