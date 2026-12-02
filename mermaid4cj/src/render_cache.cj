package mermaid4cj

import std.collection.{ArrayList, HashMap}
import std.sync.Mutex
import mermaid4cj.core.*
import mermaid4cj.svg.mermaidSvgMetadataIdentity

public class MermaidRenderCacheStats {
    public MermaidRenderCacheStats(public let parseCalls: Int64, public let layoutCalls: Int64,
        public let writerCalls: Int64, public let entries: Int64, public let retainedBytes: Int64) {}
}

internal func mermaidCacheField(value: String): String {
    return "${value.size}:" + value
}

internal func mermaidGeometryKey(options: MermaidRenderOptions): ?String {
    let measurement = options.textMeasurer.cacheIdentity()
    if (measurement.isNone()) {
        return None
    }
    let width = if (let Some(value) <- options.availableWidth) {
        "some:${value.toBits()}"
    } else {
        "natural"
    }
    return Some(
        mermaidCacheField(measurement.getOrThrow()) + mermaidCacheField(options.fontRevision) + mermaidCacheField(width) +
            mermaidCacheField(options.configGeometryIdentity()))
}

internal func mermaidSvgKey(options: MermaidRenderOptions, kind!: DiagramKind = DiagramKind.Unsupported): ?String {
    let geometry = mermaidGeometryKey(options)
    if (geometry.isNone()) {
        return None
    }
    let theme = if (options.cssVariables) {
        "css"
    } else {
        "literal"
    }
    let appearance = mermaidThemeInputIdentity(options)
    let base = if (let Some(value) <- options.baseUri) {
        mermaidCacheField(value)
    } else {
        "none"
    }
    // Schedule dependencies govern parse reuse, not marker/axis output.
    // Gantt's fresh visual clock and zone are conservatively included even
    // when the current schedule is entirely fixed.26 may narrow off markers.
    let visual = match (kind) {
        case DiagramKind.Gantt =>
            let now = options
                .sourceContext
                .map({context => context.nowMillis.toString()})
                .getOrDefault({=> options.nowMillis.map({value => value.toString()}).getOrDefault({=> "none"})})
            let zone = options
                .sourceContext
                .map({context => context.timeZone})
                .getOrDefault({=> options.timeZone.getOrDefault({=> "none"})})
            let hostFontSize = (mermaidGanttHostFontSize(options) ?? 16.0).toBits().toString()
            "gantt:" + mermaidCacheField(now) + mermaidCacheField(zone) + mermaidCacheField(hostFontSize)
        case _ => ""
    }
    return Some(
        visual + theme + mermaidCacheField(options.classPrefix) + mermaidCacheField(options.idPrefix) + (if (let Some(title) <- options
            .title) {
            "some" + mermaidCacheField(title)
        } else {
            "none"
        }) + "${options.errorSvg}" + mermaidCacheField(geometry.getOrThrow()) + mermaidCacheField(
            options.configPaintIdentity()) + appearance + base + mermaidSvgMetadataIdentity(options) +
            mermaidCacheField(
            options.sourceContext.map({context => context.diagnosticIdentity()}).getOrDefault({=> ""})))
}

internal func mermaidHtmlKey(options: MermaidHtmlOptions): ?String {
    if (options.textMeasurer.cacheIdentity().isNone()) {
        return None
    }
    return Some(
        mermaidCacheField(options.classPrefix) + mermaidCacheField(options.idPrefix) + (if (let Some(title) <- options
            .title) {
            "some" + mermaidCacheField(title)
        } else {
            "none"
        }) + "${options.includeSource}")
}

internal func copyMermaidSvg(value: MermaidRenderResult): MermaidRenderResult {
    return MermaidRenderResult(value.svg, kind: value.kind, diagnostics: value.diagnostics.clone(),
        supported: value.supported)
}

internal func copyMermaidHtml(value: MermaidHtmlRenderResult): MermaidHtmlRenderResult {
    return MermaidHtmlRenderResult(value.html, diagnostics: value.diagnostics.clone(), supported: value.supported)
}
// Models and layouts are private to this entry. Public parse APIs keep returning
// independently parsed caller-owned mutable models, never these cached objects.
internal class MermaidPreparedRender {
    let kind: DiagramKind
    let writer: (MermaidRenderOptions) -> MermaidRenderResult
    private let contextBinding: (MermaidSourceContext) -> MermaidSourceContext
    let svg = HashMap<String, MermaidRenderResult>()
    let html = HashMap<String, MermaidHtmlRenderResult>()
    var bytes: Int64
    MermaidPreparedRender(kind: DiagramKind, bytes: Int64, writer: (MermaidRenderOptions) -> MermaidRenderResult,
        binding!: (MermaidSourceContext) -> MermaidSourceContext = {context => context}) {
        this.kind = kind
        this.bytes = bytes
        this.writer = writer
        contextBinding = binding
    }
    func bindContext(fresh: MermaidSourceContext): MermaidSourceContext {
        return contextBinding(fresh)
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
        if (maxEntries <= 0 || maxBytes <= 0) {
            throw IllegalArgumentException("Mermaid cache quota")
        }
        entryLimit = maxEntries
        byteLimit = maxBytes
    }
    public prop stats: MermaidRenderCacheStats {
        get() {
            synchronized(mutex) {
                return MermaidRenderCacheStats(parses, layouts, writers, values.size, bytes)
            }
        }
    }
    internal func parsed(): Unit {
        parses += 1
    }
    internal func laidOut(): Unit {
        layouts += 1
    }
    internal func wrote(): Unit {
        writers += 1
    }
    private func touch(key: String): Unit {
        var i: Int64 = 0
        while (i < recent.size) {
            if (recent[i] == key) {
                recent.remove(at: i);
                break
            };
            i += 1
        }
        recent.add(key)
    }
    internal func find(key: String): ?MermaidPreparedRender {
        let found = values.get(key);
        if (found.isSome()) {
            touch(key)
        };
        return found
    }
    internal func remember(key: String, entry: MermaidPreparedRender): Unit {
        values[key] = entry
        bytes += entry.bytes
        touch(key);
        evict()
    }
    internal func outputStored(key: String, entry: MermaidPreparedRender, cost: Int64): Unit {
        entry.bytes += cost
        if (let Some(current) <- values.get(key)) {
            if (refEq(current, entry)) {
                bytes += cost
                evict()
            }
        }
    }
    private func evict(): Unit {
        while ((values.size > entryLimit || bytes > byteLimit) && !recent.isEmpty()) {
            let key = recent.remove(at: 0)
            if (let Some(entry) <- values.get(key)) {
                bytes -= entry.bytes
                values.remove(key)
            }
        }
    }
}
