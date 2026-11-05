package markit.plugins.standard.block.fenced_code_block

import std.collection.ArrayList
import codehl.core.TokenLineCache
import codehl.languages.CodeTokenizer
import markit.core.editing.{AnchorAffinity, SourceAnchor}
import markit.core.inline.{InlineTextView, InlineTextWindow}

// Initial tokenization may visit the complete requested unit. Each line stays
// separate: no code literal join or HTML/native rendering is performed.
public func fencedCodeInitialTokenLines(view: InlineTextView, tokenizer: CodeTokenizer, revision: String): TokenLineCache {
    let lines = ArrayList<String>(); var begin: Int64 = 0
    for (at in 0..view.byteLength) {
        if (view.readByte(at) == b'\n') { lines.add(view.sliceBytes(begin, at)); begin = at + 1 }
    }
    lines.add(view.sliceBytes(begin, view.byteLength))
    return TokenLineCache.create(tokenizer, lines.toArray(), revision)
}

// The view is the existing fence/group mapped view. Callers resolve these
// retained anchors against their immutable document version, preserving CRLF
// and nested-container prefixes without inventing physical offset arithmetic.
public func fencedCodeLineAnchors(view: InlineTextView, cache: TokenLineCache, index: Int64): ?(SourceAnchor, SourceAnchor) {
    if (cache.byteLength != view.byteLength) { throw IllegalArgumentException("Fence token/source length mismatch") }
    let start = cache.lineStartByte(index); let end = start + cache.line(index).text.size
    let a = view.mapByte(start, AnchorAffinity.After); let b = view.mapByte(end, AnchorAffinity.Before)
    if (a.isNone() || b.isNone()) { return None }
    return Some((a.getOrThrow(), b.getOrThrow()))
}

// Existing file-group facts with a source window instead of joined content.
public class FencedCodeLineGroup {
    public let startByte: Int64
    public let endByte: Int64
    public let filename: String
    public let language: String
    public let highlightLines: String
    public let i18nLines: String
    public let firstLine: Int64
    public let lineCount: Int64
    public let view: InlineTextView
    public FencedCodeLineGroup(payload: FencePayload, filename: String, language: String,
        firstLine: Int64, lineCount: Int64, start: Int64, end: Int64) {
        startByte = start; endByte = end
        this.filename = filename; this.language = language; this.firstLine = firstLine; this.lineCount = lineCount
        highlightLines = FencedCodeBlockLineRuleUtils.convertGlobalHighlightLinesToLocal(payload.highlightLines, firstLine + 1, lineCount)
        i18nLines = FencedCodeBlockLineRuleUtils.convertGlobalI18nLinesToLocal(payload.i18nLines, firstLine + 1, lineCount)
        view = InlineTextWindow(payload.view, start, end)
    }
}

// Called for initial/group-boundary construction, never for an ordinary body
// update. Classification delegates to the original file-group grammar.
public func fencedCodeInitialLineGroups(payload: FencePayload): ?Array<FencedCodeLineGroup> {
    if (!payload.config.enableGroup || payload.view.byteLength == 0) { return None }
    let texts = ArrayList<String>(); let starts = ArrayList<Int64>(); let ends = ArrayList<Int64>()
    var cursor: Int64 = 0
    for (at in 0..payload.view.byteLength) {
        if (payload.view.readByte(at) == b'\n') {
            starts.add(cursor); ends.add(at); texts.add(payload.view.sliceBytes(cursor, at)); cursor = at + 1
        }
    }
    starts.add(cursor); ends.add(payload.view.byteLength); texts.add(payload.view.sliceBytes(cursor, payload.view.byteLength))
    let groups = ArrayList<FencedCodeLineGroup>()
    var filename = ""; var language = payload.language
    var first: Int64 = 0; var seenHeader = false
    for (i in 0..texts.size) {
        if (let Some((nextName, nextLanguage)) <- FencedCodeBlockParsingUtils.fileGroupHeader(texts[i], payload.language)) {
            if (!filename.isEmpty() || i > first) {
                let begin = if (first < texts.size) { starts[first] } else { payload.view.byteLength }
                let end = if (i > first) { ends[i - 1] } else { begin }
                groups.add(FencedCodeLineGroup(payload, filename, language, first, i - first, begin, end))
            }
            seenHeader = true; filename = nextName; language = nextLanguage; first = i + 1
        }
    }
    if (!seenHeader) { return None }
    if (!filename.isEmpty() || first < texts.size) {
        let begin = if (first < texts.size) { starts[first] } else { payload.view.byteLength }
        groups.add(FencedCodeLineGroup(payload, filename, language, first, texts.size - first, begin, payload.view.byteLength))
    }
    return Some(groups.toArray())
}
