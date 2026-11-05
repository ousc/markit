package mermaid4cj

import std.collection.{ArrayList, HashMap}
import std.sync.Mutex
import mermaid4cj.core.*

public class MermaidRenderCacheStats {
    public MermaidRenderCacheStats(public let parseCalls: Int64, public let layoutCalls: Int64,
        public let writerCalls: Int64, public let entries: Int64, public let retainedBytes: Int64) {}
}
internal func mermaidCacheField(value: String): String { return "${value.size}:" + value }
internal func mermaidSvgKey(options: MermaidRenderOptions): ?String {
    let measurement = options.textMeasurer.cacheIdentity()
    if (measurement.isNone()) { return None }
    let theme = match (options.theme) { case MermaidTheme.Default => "light"; case MermaidTheme.Dark => "dark" }
    return Some(theme + mermaidCacheField(options.classPrefix) + mermaidCacheField(options.idPrefix) +
        (if (let Some(title) <- options.title) { "some" + mermaidCacheField(title) } else { "none" }) +
        "${options.errorSvg}" + mermaidCacheField(measurement.getOrThrow()))
}
internal func mermaidHtmlKey(options: MermaidHtmlOptions): ?String {
    let measurement = options.textMeasurer.cacheIdentity()
    if (measurement.isNone()) { return None }
    let mode = match (options.themeMode) { case MermaidHtmlThemeMode.Light => "light"; case MermaidHtmlThemeMode.Dark => "dark"; case MermaidHtmlThemeMode.Dual => "dual" }
    return Some(mode + mermaidCacheField(options.classPrefix) + mermaidCacheField(options.idPrefix) +
        (if (let Some(title) <- options.title) { "some" + mermaidCacheField(title) } else { "none" }) +
        "${options.includeSource}" + mermaidCacheField(measurement.getOrThrow()))
}
internal func copyMermaidSvg(value: MermaidRenderResult): MermaidRenderResult {
    return MermaidRenderResult(value.svg, kind: value.kind, diagnostics: value.diagnostics.clone(), supported: value.supported)
}
internal func copyMermaidHtml(value: MermaidHtmlRenderResult): MermaidHtmlRenderResult {
    return MermaidHtmlRenderResult(value.html, light: value.light.map({ v => copyMermaidSvg(v) }),
        dark: value.dark.map({ v => copyMermaidSvg(v) }), diagnostics: value.diagnostics.clone(), supported: value.supported)
}
// Models and layouts are private to this entry. Public parse APIs keep returning
// independently parsed caller-owned mutable models, never these cached objects.
internal class MermaidPreparedRender {
    let kind: DiagramKind
    let writer: (MermaidRenderOptions) -> MermaidRenderResult
    let svg = HashMap<String, MermaidRenderResult>()
    let html = HashMap<String, MermaidHtmlRenderResult>()
    var bytes: Int64
    MermaidPreparedRender(kind: DiagramKind, bytes: Int64, writer: (MermaidRenderOptions) -> MermaidRenderResult) {
        this.kind = kind; this.bytes = bytes; this.writer = writer
    }
}
public class MermaidRenderCache {
    internal let mutex = Mutex()
    private let values = HashMap<String, MermaidPreparedRender>()
    private let recent = ArrayList<String>()
    private let entryLimit: Int64
    private let byteLimit: Int64
    private var bytes: Int64 = 0
    private var parses: Int64 = 0
    private var layouts: Int64 = 0
    private var writers: Int64 = 0
    public MermaidRenderCache(maxEntries!: Int64 = 32, maxBytes!: Int64 = 16777216) {
        if (maxEntries <= 0 || maxBytes <= 0) { throw IllegalArgumentException("Mermaid cache quota") }
        entryLimit = maxEntries; byteLimit = maxBytes
    }
    public prop stats: MermaidRenderCacheStats {
        get() { synchronized(mutex) { return MermaidRenderCacheStats(parses, layouts, writers, values.size, bytes) } }
    }
    internal func parsed(): Unit { parses += 1 }
    internal func laidOut(): Unit { layouts += 1 }
    internal func wrote(): Unit { writers += 1 }
    private func touch(key: String): Unit {
        var i: Int64 = 0
        while (i < recent.size) { if (recent[i] == key) { recent.remove(at: i); break }; i += 1 }
        recent.add(key)
    }
    internal func find(key: String): ?MermaidPreparedRender {
        let found = values.get(key); if (found.isSome()) { touch(key) }; return found
    }
    internal func remember(key: String, entry: MermaidPreparedRender): Unit {
        values[key] = entry; bytes += entry.bytes; touch(key); evict()
    }
    internal func outputStored(key: String, entry: MermaidPreparedRender, cost: Int64): Unit {
        entry.bytes += cost
        if (let Some(current) <- values.get(key)) {
            if (refEq(current, entry)) { bytes += cost; evict() }
        }
    }
    private func evict(): Unit {
        while ((values.size > entryLimit || bytes > byteLimit) && !recent.isEmpty()) {
            let key = recent.remove(at: 0)
            if (let Some(entry) <- values.get(key)) { bytes -= entry.bytes; values.remove(key) }
        }
    }
}
