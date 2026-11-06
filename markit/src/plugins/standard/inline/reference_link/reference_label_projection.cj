package markit.plugins.standard.inline.reference_link

import markit.core.block.BlockEditingContext
import markit.core.editing.AnchorAffinity
import markit.core.inline.*
import markit.plugins.standard.editing.{StandardLiteralFacet, StandardParagraphInlineView,
    StandardRawSpellingProof, StandardParagraphRawProof, standardRawSpellingProof}

public func referenceLabelView(parent: InlineTextView, begin: Int64, end: Int64, identity: String,
    rawProof!: ?StandardRawSpellingProof = None): StandardParagraphInlineView {
    let window = InlineTextWindow(parent, begin, end)
    var escapes: Int64 = 0
    for (at in 0..window.byteLength) { if (window.readByte(at) == b'\\') { escapes += 1 } }
    let mapped = MappedInlineTextView([window], parent.source, identity)
    // A child window inherits normalization only from an exact parent mapping
    // proof, then binds that fact to its own immutable source and identity.
    // The literal provider separately validates every scalar's physical map.
    var childProof: ?StandardRawSpellingProof = None
    if (let Some(proof) <- rawProof) {
        if (proof.normalized && proof.rawSource.documentId == parent.source.documentId &&
            proof.rawSource.version == parent.source.version &&
            proof.rawMappingIdentity == parent.mappingIdentity) {
            childProof = Some(StandardParagraphRawProof(true, mapped.source, mapped.mappingIdentity))
        }
    }
    return StandardParagraphInlineView(mapped, escapes, normalizedRaw: childProof.isSome(), rawProof: childProof)
}

public class ReferenceLabelProjection <: InlineNestedProjection {
    public ReferenceLabelProjection(private let identity: String) {}
    public func project(_: InlineTextView, _: InlineTextView, _: InlineEditChange): ?InlineNestedProjectionResult {
        // LinkNode.content is a public immutable String derived from its label.
        // A label edit must retry that actual reference candidate as well.
        return None
    }
    public func rebase(child: InlineTextView, current: InlineTextView,
        block: BlockEditingContext): ?InlineNestedProjectionResult {
        let literal = StandardLiteralFacet()
        let a = child.mapByte(0, AnchorAffinity.After)
        let b = child.mapByte(child.byteLength, AnchorAffinity.Before)
        if (a.isNone() || b.isNone()) { return None }
        let begin = literal.projectRaw(current, a.getOrThrow(), block)
        let end = literal.projectRaw(current, b.getOrThrow(), block)
        if (begin.isNone() || end.isNone()) { return None }
        let start = begin.getOrThrow(); let finish = end.getOrThrow()
        if (start < 1 || finish >= current.byteLength || finish - start != child.byteLength ||
            current.readByte(start - 1) != b'[' || current.readByte(finish) != b']') { return None }
        let previous = child as StandardParagraphInlineView
        if (previous.isNone()) { return None }
        return Some(InlineNestedProjectionResult(referenceLabelView(current, start, finish, identity,
            rawProof: standardRawSpellingProof(block)),
            InlineEditChange(0, 0, 0), ReferenceLabelProjection(identity)))
    }
}
