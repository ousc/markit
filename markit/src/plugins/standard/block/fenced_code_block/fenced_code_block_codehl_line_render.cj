package markit.plugins.standard.block.fenced_code_block

import codehl.core.TokenHtmlRenderer

import std.collection.HashSet
import codehl.{CodeTokenizer, DualThemeHtml, LineOptionsParser}
import codehl.core.{CachedTokenLine, CodeLine}

public func fencedCodeLineTokenizer(language: String, config: FencedCodeBlockConfig, revision!: String = ""): CodeTokenizer {
    return FencedCodeBlockCodehlRenderer.lineTokenizer(language, config, revision: revision)
}

// Resolve existing rules once for a group/metadata revision. Ordinary text
// edits with unchanged line count reuse this object instead of rescanning all
// i18n line selections for each changed row.
public class FencedCodeLineRules {
    private let highlights = HashSet<Int64>()
    private let visibleLines = HashSet<Int64>()
    private let allVisible: Bool
    public let totalLines: Int64
    public let firstVisibleLine: Int64
    public FencedCodeLineRules(totalLines: Int64, highlightLines: String, i18nLines: String, targetLanguage: String) {
        this.totalLines = totalLines
        let selected = FencedCodeBlockLineRuleUtils.collectI18nLineNumbers(i18nLines, targetLanguage, totalLines)
        // Match Highlighter.shouldRenderLine: an empty selected array is the
        // established ALL-visible fallback, including unmatched targets.
        allVisible = selected.isEmpty() || targetLanguage.trimAscii().isEmpty()
        for (line in LineOptionsParser.parseHighlightLines(highlightLines, totalLines)) { highlights.add(line) }
        var first = if (allVisible) { 1 } else { totalLines + 1 }
        for (line in selected) { visibleLines.add(line); if (line < first) { first = line } }
        firstVisibleLine = first
    }
    public func highlighted(line: Int64): Bool { return highlights.contains(line) }
    public func visible(line: Int64): Bool { return allVisible || visibleLines.contains(line) }
}

// Theme/metadata-only changes consume cached tokens, with no source reads or
// tokenizer calls. The original dual-theme writer supplies identical styles.
public func fencedCodeRenderTokenLine(row: CachedTokenLine, lineNumber: Int64, language: String,
    rules: FencedCodeLineRules, config: FencedCodeBlockConfig): DualThemeHtml {
    let line = CodeLine(lineNumber, row.text, row.tokens, rules.highlighted(lineNumber), rules.visible(lineNumber))
    return FencedCodeBlockCodehlRenderer.renderTokenLine(line, language, config)
}

public func fencedCodeRenderTokenBody(row: CachedTokenLine, language: String, config: FencedCodeBlockConfig, revision!: String = ""): DualThemeHtml {
    return FencedCodeBlockCodehlRenderer.renderTokenLineBody(CodeLine(0, row.text, row.tokens, false, true), language, config, revision: revision)
}

// Only the original CodeHL pre/code wrapper and canonical language. The
// caller's actual renderer owns dual-theme/plain/anchor/group containers.
public func fencedCodeServiceTokenShell(group: FencedCodeServiceGroup, payload: FencePayload, slot: String): String {
    return FencedCodeBlockCodehlRenderer.renderTokenShell(slot, group.language, payload.config)
}

// Metadata-only shell; it shares the full writer's actual line wrapper and
// leaves the existing token body child untouched.
public func fencedCodeServiceRowShell(row: FencedCodeServiceRow, slot: String): String {
    return TokenHtmlRenderer().renderLineShell(slot, row.lineNumber, row.highlighted, visible: row.visible)
}
