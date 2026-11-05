package mathtex.core

import std.collection.{ArrayList, HashMap}
import std.sync.Mutex
import mathtex.ast.MathExpression
import mathtex.parser.MathTex

public class MathRenderCacheStats {
    public MathRenderCacheStats(public let parseCalls: Int64, public let writerCalls: Int64,
        public let entries: Int64, public let retainedBytes: Int64) {}
}
private class MathRenderCacheEntry {
    let expression: MathExpression
    let supported: Bool
    let outputs = HashMap<String, MathRenderResult>()
    var bytes: Int64
    MathRenderCacheEntry(expression: MathExpression, bytes: Int64) {
        this.expression = expression; this.bytes = bytes; supported = MathRenderer.expressionSupported(expression)
    }
}
private func mathOutputKey(mode: MathOutputMode, options: MathRenderOptions): String {
    match (mode) {
        case MathOutputMode.MathMl => return "mathml"
        case MathOutputMode.Typst => return "typst"
        case MathOutputMode.Html => return "html:${options.classPrefix.size}:" + options.classPrefix + options.errorColor
        case MathOutputMode.HtmlAndMathMl => return "dual:${options.classPrefix.size}:" + options.classPrefix + options.errorColor
    }
}
private func copyMathRenderResult(value: MathRenderResult): MathRenderResult {
    return MathRenderResult(value.output, diagnostics: value.diagnostics.clone(), supported: value.supported)
}

// Contains no document, node identity or source anchors. Cached ASTs are never
// exposed or modified; output options and fallback/throw semantics remain exact.
public class MathRenderCache {
    private let mutex = Mutex()
    private let entries = HashMap<String, MathRenderCacheEntry>()
    private let recent = ArrayList<String>()
    private let entryLimit: Int64
    private let byteLimit: Int64
    private var bytes: Int64 = 0
    private var parses: Int64 = 0
    private var writes: Int64 = 0
    public MathRenderCache(maxEntries!: Int64 = 64, maxBytes!: Int64 = 4194304) {
        if (maxEntries <= 0 || maxBytes <= 0) { throw IllegalArgumentException("Math cache quota") }
        entryLimit = maxEntries; byteLimit = maxBytes
    }
    public prop stats: MathRenderCacheStats {
        get() { synchronized(mutex) { return MathRenderCacheStats(parses, writes, entries.size, bytes) } }
    }
    private func touch(key: String): Unit {
        var at: Int64 = 0
        while (at < recent.size) { if (recent[at] == key) { recent.remove(at: at); break }; at += 1 }
        recent.add(key)
    }
    private func evict(): Unit {
        while ((entries.size > entryLimit || bytes > byteLimit) && !recent.isEmpty()) {
            let key = recent.remove(at: 0)
            if (let Some(entry) <- entries.get(key)) { bytes -= entry.bytes; entries.remove(key) }
        }
    }
    public func render(tex: String, mode: MathOutputMode, options: MathRenderOptions): MathRenderResult {
        let key = (if (options.displayMode) { "display:" } else { "inline:" }) + tex
        synchronized(mutex) {
            let cached = entries.get(key)
            let entry = if (let Some(found) <- cached) { found } else {
                parses += 1
                MathRenderCacheEntry(MathTex().parse(tex, displayMode: options.displayMode).expression, tex.size)
            }
            if (!entry.supported && options.throwOnError) {
                if (cached.isNone() && entry.bytes <= byteLimit) { entries[key] = entry; bytes += entry.bytes; touch(key); evict() }
                throw IllegalArgumentException("Unsupported TeX expression: ${tex}")
            }
            let outputKey = mathOutputKey(mode, options)
            if (let Some(output) <- entry.outputs.get(outputKey)) { touch(key); return copyMathRenderResult(output) }
            writes += 1
            let output = MathRenderer.renderParsed(entry.expression, tex, mode, options)
            entry.outputs[outputKey] = copyMathRenderResult(output); entry.bytes += output.output.size
            if (cached.isNone()) { entries[key] = entry; bytes += entry.bytes }
            else { bytes += output.output.size }
            touch(key); evict()
            return copyMathRenderResult(output)
        }
    }
}
