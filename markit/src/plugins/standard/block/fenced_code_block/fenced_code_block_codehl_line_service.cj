package markit.plugins.standard.block.fenced_code_block

import std.collection.{ArrayList, HashSet}
import codehl.core.{CachedTokenLine, TokenLineCache}
import markit.core.editing.SourceAnchor
import markit.core.inline.{InlineTextView, InlineTextWindow}

// Body fragments exclude line wrappers: numbering/highlight/visibility do not
// invalidate tokenization or copy the cached dual-theme body.
class FenceRowBody {
    let light: String
    let dark: String
    FenceRowBody(light: String, dark: String) { this.light = light; this.dark = dark }
}
class FenceRowBodies {
    let zero: ?FenceRowBodies
    let one: ?FenceRowBodies
    let value: ?FenceRowBody
    FenceRowBodies(zero: ?FenceRowBodies, one: ?FenceRowBodies, value: ?FenceRowBody) {
        this.zero = zero; this.one = one; this.value = value
    }
}
func fenceRowBody(root: ?FenceRowBodies, id: Int64, bit!: Int64 = 62): ?FenceRowBody {
    if (root.isNone()) { return None }; let n = root.getOrThrow()
    if (bit < 0) { return n.value }
    return fenceRowBody(if (((id >> bit) & 1) == 0) { n.zero } else { n.one }, id, bit: bit - 1)
}
func fenceRowBodySet(root: ?FenceRowBodies, id: Int64, value: ?FenceRowBody, bit!: Int64 = 62): ?FenceRowBodies {
    let n = root ?? FenceRowBodies(None, None, None)
    var zero = n.zero; var one = n.one; var current = n.value
    if (bit < 0) { current = value }
    else if (((id >> bit) & 1) == 0) { zero = fenceRowBodySet(zero, id, value, bit: bit - 1) }
    else { one = fenceRowBodySet(one, id, value, bit: bit - 1) }
    if (zero.isNone() && one.isNone() && current.isNone()) { return None }
    return Some(FenceRowBodies(zero, one, current))
}

public class FencedCodeServiceRow {
    public FencedCodeServiceRow(public let groupId: Int64, public let lineId: Int64,
        public let lightBody: String, public let darkBody: String,
        public let lineNumber: Int64, public let highlighted: Bool, public let visible: Bool,
        public let sourceAnchors: ?(SourceAnchor, SourceAnchor)) {}
}
public class FencedCodeRowSplice {
    private let inserted: Array<FencedCodeServiceRow>
    public let groupId: Int64
    public let start: Int64
    public let deleteCount: Int64
    public FencedCodeRowSplice(groupId: Int64, start: Int64, deleteCount: Int64,
        rows: Array<FencedCodeServiceRow>) {
        this.groupId = groupId; this.start = start; this.deleteCount = deleteCount; inserted = rows.clone()
    }
    public prop rows: Array<FencedCodeServiceRow> { get() { return inserted.clone() } }
}
public class FencedCodeRowMetadataUpdate {
    public FencedCodeRowMetadataUpdate(public let groupId: Int64, public let start: Int64, public let count: Int64) {}
}
public class FencedCodeLineServiceUpdate {
    private let splices: Array<FencedCodeRowSplice>
    private let metadata: Array<FencedCodeRowMetadataUpdate>
    public let nextService: FencedCodeLineService
    public let regroup: Bool
    public let tokenizeCalls: Int64
    public let writerCalls: Int64
    public FencedCodeLineServiceUpdate(nextService: FencedCodeLineService,
        rowSplices: Array<FencedCodeRowSplice>, metadataUpdates: Array<FencedCodeRowMetadataUpdate>,
        regroup: Bool, tokenizeCalls: Int64, writerCalls: Int64) {
        this.nextService = nextService; this.regroup = regroup
        this.tokenizeCalls = tokenizeCalls; this.writerCalls = writerCalls
        splices = rowSplices.clone(); metadata = metadataUpdates.clone()
    }
    public prop rowSplices: Array<FencedCodeRowSplice> { get() { return splices.clone() } }
    public prop metadataUpdates: Array<FencedCodeRowMetadataUpdate> { get() { return metadata.clone() } }
}

public class FencedCodeServiceGroup {
    public let groupId: Int64
    public let filename: String
    public let language: String
    public let startByte: Int64
    public let firstLine: Int64
    public let tokens: TokenLineCache
    public let useCodehl: Bool
    let bodies: ?FenceRowBodies
    let sourceLineCount: Int64
    let grouped: Bool
    private let view: InlineTextView
    private let rules: FencedCodeLineRules
    init(id: Int64, filename: String, language: String, start: Int64, first: Int64,
        cache: TokenLineCache, bodies: ?FenceRowBodies, view: InlineTextView, rules: FencedCodeLineRules,
        useCodehl!: Bool = true, sourceLineCount!: Int64 = -1, grouped!: Bool = true) {
        groupId = id; this.filename = filename; this.language = language; startByte = start; firstLine = first
        tokens = cache; this.bodies = bodies; this.view = view; this.rules = rules
        this.useCodehl = useCodehl
        this.sourceLineCount = if (sourceLineCount < 0) { cache.count } else { sourceLineCount }
        this.grouped = grouped
    }
    public prop lineCount: Int64 { get() { return tokens.count } }
    public func rowSeparator(index: Int64): String {
        let preceding = if (useCodehl) {
            index < fenceCodeDisplayLineCount(tokens) && rules.visible(index + 1) && index + 1 > rules.firstVisibleLine
        } else { index > 0 }
        return if (preceding) { "\n" } else { "" }
    }
    public prop endByte: Int64 { get() { return startByte + tokens.byteLength } }
    public func row(index: Int64): FencedCodeServiceRow {
        let line = tokens.line(index); let body = fenceRowBody(bodies, line.id).getOrThrow()
        let displayed = !useCodehl || index < fenceCodeDisplayLineCount(tokens)
        return FencedCodeServiceRow(groupId, line.id, body.light, body.dark, index + 1,
            displayed && useCodehl && rules.highlighted(index + 1), displayed && (!useCodehl || rules.visible(index + 1)), fencedCodeLineAnchors(view, tokens, index))
    }
    static func rulesFor(payload: FencePayload, first: Int64, count: Int64, cache: TokenLineCache, grouped: Bool): FencedCodeLineRules {
        return FencedCodeLineRules(fenceCodeDisplayLineCount(cache),
            if (grouped) { FencedCodeBlockLineRuleUtils.convertGlobalHighlightLinesToLocal(payload.highlightLines, first + 1, count) } else { payload.highlightLines },
            if (grouped) { FencedCodeBlockLineRuleUtils.convertGlobalI18nLinesToLocal(payload.i18nLines, first + 1, count) } else { payload.i18nLines }, payload.config.targetLanguage)
    }
    static func create(id: Int64, description: FencedCodeLineGroup, payload: FencePayload,
        revision: String, styleRevision: String): FencedCodeServiceGroup {
        let active = fenceGroupUsesCodehl(description.language, payload.config)
        let cache = fencedCodeInitialTokenLines(description.view, fencedCodeLineTokenizer(if (active) { description.language } else { "plain" }, payload.config, revision: revision), revision)
        var bodies: ?FenceRowBodies = None
        for (i in 0..cache.count) {
            let line = cache.line(i); let html = fencedCodeRenderTokenBody(line, description.language, payload.config, revision: styleRevision)
            bodies = fenceRowBodySet(bodies, line.id, Some(FenceRowBody(html.lightHtml, html.darkHtml)))
        }
        let grouped = !(description.filename.isEmpty() && description.startByte == 0 && description.endByte == payload.view.byteLength)
        let sourceCount = if (grouped) { description.lineCount } else { cache.count }
        return FencedCodeServiceGroup(id, description.filename, description.language, description.startByte,
            description.firstLine, cache, bodies, description.view, rulesFor(payload, description.firstLine, sourceCount, cache, grouped),
            useCodehl: active, sourceLineCount: sourceCount, grouped: grouped)
    }
    func moved(payload: FencePayload, start: Int64, first: Int64): FencedCodeServiceGroup {
        return FencedCodeServiceGroup(groupId, filename, language, start, first, tokens, bodies,
            InlineTextWindow(payload.view, start, start + tokens.byteLength), rulesFor(payload, first, sourceLineCount, tokens, grouped), useCodehl: useCodehl, sourceLineCount: sourceLineCount, grouped: grouped)
    }
}

// One immutable unit; callers keep its unitId outside the service. Identity is
// the tuple (unitId, groupId, lineId), never a physical line number or offset.
public class FencedCodeLineService {
    private let payload: FencePayload
    private let captured: Array<FencedCodeServiceGroup>
    public let configRevision: String
    public let grammarRevision: String
    private let nextGroupId: Int64
    private init(payload: FencePayload, groups: Array<FencedCodeServiceGroup>, configRevision: String, grammarRevision: String, nextGroupId!: Int64 = 1) {
        this.payload = payload; captured = groups.clone(); this.configRevision = configRevision; this.grammarRevision = grammarRevision; this.nextGroupId = nextGroupId
    }
    public prop groups: Array<FencedCodeServiceGroup> { get() { return captured.clone() } }
    public prop renderPayload: FencePayload { get() { return payload } }
    public static func create(payload: FencePayload, configRevision: String, grammarRevision: String): FencedCodeLineService {
        let descriptions = fencedCodeInitialLineGroups(payload) ??
            [FencedCodeLineGroup(payload, "", payload.language, 0, 0, 0, payload.view.byteLength)]
        let groups = Array<FencedCodeServiceGroup>(descriptions.size, { i =>
            FencedCodeServiceGroup.create(i + 1, descriptions[i], payload, grammarRevision, configRevision) })
        return FencedCodeLineService(payload, groups, configRevision, grammarRevision, nextGroupId: descriptions.size + 1)
    }
    public func applyText(nextPayload: FencePayload, logicalStart: Int64, logicalEnd: Int64,
        inserted: String): FencedCodeLineServiceUpdate {
        var selected: Int64 = -1
        for (i in 0..captured.size) {
            // A zero-body group's empty window is the following header's
            // source position, not an editable body line owned by this group.
            if (!(captured[i].grouped && captured[i].sourceLineCount == 0) &&
                logicalStart >= captured[i].startByte && logicalEnd <= captured[i].endByte) { selected = i; break }
        }
        if (selected < 0) { return regrouped(nextPayload, configRevision, grammarRevision, change: Some((logicalStart, logicalEnd, inserted.size - (logicalEnd - logicalStart)))) }
        let old = captured[selected]
        let localStart = logicalStart - old.startByte; let localEnd = logicalEnd - old.startByte
        if (nextPayload.config.enableGroup && fenceEditCreatesGroup(old.tokens, localStart, localEnd, inserted, nextPayload.language)) {
            return regrouped(nextPayload, configRevision, grammarRevision, change: Some((logicalStart, logicalEnd, inserted.size - (logicalEnd - logicalStart))))
        }
        let changed = old.tokens.spliceText(localStart, localEnd, inserted)
        let delta = inserted.size - (logicalEnd - logicalStart)
        let lineDelta = changed.cache.count - old.tokens.count
        var bodies = old.bodies
        for (i in changed.start..changed.start + changed.deleteCount) {
            bodies = fenceRowBodySet(bodies, old.tokens.line(i).id, None)
        }
        for (line in changed.lines) {
            let html = fencedCodeRenderTokenBody(line, old.language, nextPayload.config, revision: configRevision)
            bodies = fenceRowBodySet(bodies, line.id, Some(FenceRowBody(html.lightHtml, html.darkHtml)))
        }
        let sourceCount = if (old.sourceLineCount == 0 && changed.cache.byteLength == 0) { 0 } else { changed.cache.count }
        let updated = FencedCodeServiceGroup(old.groupId, old.filename, old.language, old.startByte, old.firstLine,
            changed.cache, bodies, InlineTextWindow(nextPayload.view, old.startByte, old.startByte + changed.cache.byteLength),
            FencedCodeServiceGroup.rulesFor(nextPayload, old.firstLine, sourceCount, changed.cache, old.grouped),
            useCodehl: old.useCodehl, sourceLineCount: sourceCount, grouped: old.grouped)
        let nextGroups = captured.clone(); nextGroups[selected] = updated
        let metadata = ArrayList<FencedCodeRowMetadataUpdate>()
        if (lineDelta != 0 || fenceCodeDisplayLineCount(old.tokens) != fenceCodeDisplayLineCount(changed.cache)) {
            metadata.add(FencedCodeRowMetadataUpdate(old.groupId, 0, updated.lineCount))
        }
        for (i in selected + 1..nextGroups.size) {
            let group = captured[i]
            nextGroups[i] = group.moved(nextPayload, group.startByte + delta, group.firstLine + lineDelta)
            if (lineDelta != 0) { metadata.add(FencedCodeRowMetadataUpdate(group.groupId, 0, group.lineCount)) }
        }
        let rows = Array<FencedCodeServiceRow>(changed.lines.size, { i => updated.row(changed.start + i) })
        return FencedCodeLineServiceUpdate(FencedCodeLineService(nextPayload, nextGroups, configRevision, grammarRevision, nextGroupId: nextGroupId),
            [FencedCodeRowSplice(updated.groupId, changed.start, changed.deleteCount, rows)], metadata.toArray(), false,
            changed.tokenizeCalls, changed.lines.size)
    }
    public func reconfigure(nextPayload: FencePayload, nextConfigRevision: String,
        nextGrammarRevision: String): FencedCodeLineServiceUpdate {
        if (refEq(payload, nextPayload) && nextConfigRevision == configRevision && nextGrammarRevision == grammarRevision) {
            return FencedCodeLineServiceUpdate(this, [], [], false, 0, 0)
        }
        if (nextPayload.language != payload.language || nextPayload.config.enableGroup != payload.config.enableGroup) {
            return regrouped(nextPayload, nextConfigRevision, nextGrammarRevision)
        }
        let grammar = nextGrammarRevision != grammarRevision || nextPayload.config.enableCodehl != payload.config.enableCodehl ||
            FencedCodeBlockCodehlRenderer.grammarConfigurationKey(nextPayload.config) != FencedCodeBlockCodehlRenderer.grammarConfigurationKey(payload.config)
        let style = nextConfigRevision != configRevision || nextPayload.config.theme != payload.config.theme || nextPayload.config.lightTheme != payload.config.lightTheme ||
            nextPayload.config.darkTheme != payload.config.darkTheme ||
            FencedCodeBlockCodehlRenderer.styleConfigurationKey(nextPayload.config) != FencedCodeBlockCodehlRenderer.styleConfigurationKey(payload.config)
        let metadata = ArrayList<FencedCodeRowMetadataUpdate>(); let splices = ArrayList<FencedCodeRowSplice>()
        var writers: Int64 = 0; var calls: Int64 = 0
        let nextGroupList = ArrayList<FencedCodeServiceGroup>()
        for (old in captured) {
            var bodies = old.bodies
            let cache = if (grammar) {
                calls += old.lineCount
                old.tokens.retokenize(fencedCodeLineTokenizer(if (fenceGroupUsesCodehl(old.language, nextPayload.config)) { old.language } else { "plain" }, nextPayload.config, revision: nextGrammarRevision), nextGrammarRevision)
            } else { old.tokens }
            if (style || grammar) {
                for (row in 0..old.lineCount) {
                    let line = cache.line(row); let html = fencedCodeRenderTokenBody(line, old.language, nextPayload.config, revision: nextConfigRevision)
                    bodies = fenceRowBodySet(bodies, line.id, Some(FenceRowBody(html.lightHtml, html.darkHtml))); writers += 1
                }
            }
            let next = FencedCodeServiceGroup(old.groupId, old.filename, old.language, old.startByte, old.firstLine, cache, bodies,
                InlineTextWindow(nextPayload.view, old.startByte, old.endByte), FencedCodeServiceGroup.rulesFor(nextPayload, old.firstLine, old.sourceLineCount, cache, old.grouped),
                useCodehl: fenceGroupUsesCodehl(old.language, nextPayload.config), sourceLineCount: old.sourceLineCount, grouped: old.grouped)
            metadata.add(FencedCodeRowMetadataUpdate(old.groupId, 0, old.lineCount))
            if (style || grammar) { splices.add(FencedCodeRowSplice(old.groupId, 0, old.lineCount,
                Array<FencedCodeServiceRow>(old.lineCount, { row => next.row(row) }))) }
            nextGroupList.add(next)
        }
        let nextGroups = nextGroupList.toArray()
        return FencedCodeLineServiceUpdate(FencedCodeLineService(nextPayload, nextGroups, nextConfigRevision, nextGrammarRevision, nextGroupId: nextGroupId),
            splices.toArray(), metadata.toArray(), false, calls, writers)
    }
    private func regrouped(nextPayload: FencePayload, nextConfigRevision: String,
        nextGrammarRevision: String, change!: ?(Int64, Int64, Int64) = None): FencedCodeLineServiceUpdate {
        let descriptions = fencedCodeInitialLineGroups(nextPayload) ??
            [FencedCodeLineGroup(nextPayload, "", nextPayload.language, 0, 0, 0, nextPayload.view.byteLength)]
        let splices = ArrayList<FencedCodeRowSplice>(); let metadata = ArrayList<FencedCodeRowMetadataUpdate>()
        let used = HashSet<Int64>(); var calls: Int64 = 0; var writers: Int64 = 0; var nextId = nextGroupId
        let groupList = ArrayList<FencedCodeServiceGroup>()
        for (description in descriptions) {
            var reused: ?FencedCodeServiceGroup = None
            for (old in captured) {
                if (used.contains(old.groupId)) { continue }
                var matches = false
                if (let Some((begin, end, delta)) <- change) {
                    // Only actual edit provenance may preserve a renamed group:
                    // its whole body lies outside the edit and maps to precisely
                    // this new source window. Equal text/duplicate names alone
                    // never identify which source-owned group survived.
                    var expected = old.startByte; var untouched = false
                    if (end <= old.startByte && begin < old.startByte) { expected += delta; untouched = true }
                    else if (begin > old.endByte) { untouched = true }
                    matches = untouched && description.startByte == expected && description.view.byteLength == old.tokens.byteLength &&
                        nextPayload.view.byteLength == payload.view.byteLength + delta
                } else {
                    matches = old.startByte == description.startByte && old.filename == description.filename &&
                        fenceGroupSameText(old.tokens, description.view)
                }
                if (matches) { reused = Some(old); break }
            }
            if (let Some(old) <- reused) {
                used.add(old.groupId); metadata.add(FencedCodeRowMetadataUpdate(old.groupId, 0, old.lineCount))
                let grammar = nextGrammarRevision != grammarRevision || old.language != description.language ||
                    old.useCodehl != fenceGroupUsesCodehl(description.language, nextPayload.config)
                let style = nextConfigRevision != configRevision || nextPayload.config.theme != payload.config.theme || nextPayload.config.lightTheme != payload.config.lightTheme ||
                    nextPayload.config.darkTheme != payload.config.darkTheme
                let cache = if (grammar) {
                    calls += old.lineCount
                    old.tokens.retokenize(fencedCodeLineTokenizer(if (fenceGroupUsesCodehl(description.language, nextPayload.config)) { description.language } else { "plain" }, nextPayload.config, revision: nextGrammarRevision), nextGrammarRevision)
                } else { old.tokens }
                var bodies = old.bodies
                if (grammar || style) {
                    for (index in 0..cache.count) {
                        let line = cache.line(index); let html = fencedCodeRenderTokenBody(line, description.language, nextPayload.config, revision: nextConfigRevision)
                        bodies = fenceRowBodySet(bodies, line.id, Some(FenceRowBody(html.lightHtml, html.darkHtml))); writers += 1
                    }
                }
                let grouped = !(description.filename.isEmpty() && description.startByte == 0 && description.endByte == nextPayload.view.byteLength)
                let sourceCount = if (grouped) { description.lineCount } else { cache.count }
                let group = FencedCodeServiceGroup(old.groupId, description.filename, description.language, description.startByte,
                    description.firstLine, cache, bodies, description.view,
                    FencedCodeServiceGroup.rulesFor(nextPayload, description.firstLine, sourceCount, cache, grouped),
                    useCodehl: fenceGroupUsesCodehl(description.language, nextPayload.config), sourceLineCount: sourceCount, grouped: grouped)
                if (grammar || style) { splices.add(FencedCodeRowSplice(group.groupId, 0, group.lineCount,
                    Array<FencedCodeServiceRow>(group.lineCount, { row => group.row(row) }))) }
                groupList.add(group)
            } else {
                let group = FencedCodeServiceGroup.create(nextId, description, nextPayload, nextGrammarRevision, nextConfigRevision); nextId += 1
                calls += group.lineCount; writers += group.lineCount
                splices.add(FencedCodeRowSplice(group.groupId, 0, 0,
                    Array<FencedCodeServiceRow>(group.lineCount, { row => group.row(row) })))
                groupList.add(group)
            }
        }
        let groups = groupList.toArray()
        let next = FencedCodeLineService(nextPayload, groups, nextConfigRevision, nextGrammarRevision, nextGroupId: nextId)
        return FencedCodeLineServiceUpdate(next, splices.toArray(), metadata.toArray(), true, calls, writers)
    }
}

func fenceGroupSameText(cache: TokenLineCache, view: InlineTextView): Bool {
    if (cache.byteLength != view.byteLength) { return false }
    var begin: Int64 = 0; var line: Int64 = 0
    for (at in 0..view.byteLength) {
        if (view.readByte(at) == b'\n') {
            if (line >= cache.count || view.sliceBytes(begin, at) != cache.line(line).text) { return false }
            line += 1; begin = at + 1
        }
    }
    return line + 1 == cache.count && view.sliceBytes(begin, view.byteLength) == cache.line(line).text
}
func fenceGroupUsesCodehl(language: String, config: FencedCodeBlockConfig): Bool {
    let name = language.toAsciiLower()
    return config.enableCodehl && !name.isEmpty() && name != "plain" && name != "text"
}

// Classify only edit-owned boundary lines before tokenization. Structural edits
// may regroup, but do not hide a speculative tokenizer pass in work counters.
func fenceEditCreatesGroup(cache: TokenLineCache, start: Int64, end: Int64, inserted: String, language: String): Bool {
    let (first, left) = cache.lineAtByte(start); let (last, right) = cache.lineAtByte(end)
    let boundary = cache.line(first).text[..left] + inserted + cache.line(last).text[right..]
    var begin: Int64 = 0
    for (at in 0..boundary.size) {
        if (boundary[at] == b'\n') {
            if (FencedCodeBlockParsingUtils.fileGroupHeader(boundary[begin..at], language).isSome()) { return true }
            begin = at + 1
        }
    }
    return FencedCodeBlockParsingUtils.fileGroupHeader(boundary[begin..], language).isSome()
}

// The source cache retains the trailing logical empty line for exact mapped
// edits. Only CodeHL display follows the original splitCodeLines omission.
func fenceCodeDisplayLineCount(cache: TokenLineCache): Int64 {
    // String.split on the original empty input yields no display lines. Keep
    // the cache's zero-width source position, but never invent an empty span.
    if (cache.byteLength == 0) { return 0 }
    return if (cache.count > 1 && cache.line(cache.count - 1).text.isEmpty()) { cache.count - 1 } else { cache.count }
}
