package mermaid4cj

import std.fs.{Directory, File, Path, exists}
import std.io.OutputStream
import std.collection.HashMap
import mermaid4cj.core.{
    DiagramKind,
    MermaidHtmlOptions,
    MermaidHtmlRenderResult,
    MermaidHtmlThemeMode,
    MermaidRenderOptions,
    MermaidRenderResult,
    MermaidTheme,
    ClassParseResult,
    ErParseResult,
    FlowParseResult,
    FlowchartDiagram,
    GanttDiagram,
    GanttParseResult,
    GenericParseResult,
    MindmapParseResult,
    PieParseResult,
    StateParseResult,
    SequenceParseResult
}
import mermaid4cj.parser.{ClassDiagramParser, DiagramDetector, ErDiagramParser, FlowchartParser, GanttParser, GenericDiagramParser, MindmapParser, PieParser, SequenceParser, StateDiagramParser}
import mermaid4cj.layout.{FlowchartLayout, FlowchartLayoutResult, MindmapLayout, MindmapLayoutResult}
import mermaid4cj.svg.{ClassSvgWriter, ErSvgWriter, ErrorSvgWriter, FlowchartSvgWriter, GanttSvgWriter, GenericSvgWriter, MindmapSvgWriter, PieSvgWriter, SequenceSvgWriter, StateSvgWriter, SvgEscaper}

public class MermaidRenderer {
    private static let sharedCache = MermaidRenderCache()
    private let cache: MermaidRenderCache
    public MermaidRenderer(cache!: ?MermaidRenderCache = None) { this.cache = cache ?? sharedCache }
    public static func sharedCacheStats(): MermaidRenderCacheStats { return sharedCache.stats }

    public func detectDiagramKind(source: String): DiagramKind {
        return DiagramDetector.detect(source)
    }

    public func supportsDiagramKind(kind: DiagramKind): Bool {
        match (kind) {
            case DiagramKind.Flowchart => return true
            case DiagramKind.Sequence => return true
            case DiagramKind.Mindmap => return true
            case DiagramKind.Class => return true
            case DiagramKind.State => return true
            case DiagramKind.Er => return true
            case DiagramKind.Pie => return true
            case DiagramKind.Gantt => return true
            case _ => return false
        }
    }

    public func renderSvg(source: String, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        synchronized(cache.mutex) {
            let entry = prepared(source)
            return cachedSvg(source, entry, options)
        }
    }

    public func renderSvgIfCurrent(source: String, options: MermaidRenderOptions,
        isCurrent: () -> Bool): ?MermaidRenderResult {
        if (!isCurrent()) { return None }
        let result = renderSvg(source, options: options)
        return if (isCurrent()) { Some(result) } else { None }
    }
    public func renderMarkitHtmlIfCurrent(source: String, options: MermaidHtmlOptions,
        isCurrent: () -> Bool): ?MermaidHtmlRenderResult {
        if (!isCurrent()) { return None }
        let result = renderMarkitHtml(source, options: options)
        return if (isCurrent()) { Some(result) } else { None }
    }
    private func prepared(source: String): MermaidPreparedRender {
        if (let Some(entry) <- cache.find(source)) { return entry }
        let entry = prepare(source); cache.remember(source, entry); return entry
    }
    private func cachedSvg(source: String, entry: MermaidPreparedRender, options: MermaidRenderOptions): MermaidRenderResult {
        let key = mermaidSvgKey(options)
        if (let Some(value) <- key) { if (let Some(result) <- entry.svg.get(value)) { return copyMermaidSvg(result) } }
        let result = entry.writer(options)
        if (let Some(value) <- key) { entry.svg[value] = copyMermaidSvg(result); cache.outputStored(source, entry, result.svg.size) }
        return copyMermaidSvg(result)
    }
    private func prepare(source: String): MermaidPreparedRender {
        let kind = detectDiagramKind(source)
        match (kind) {
            case DiagramKind.Sequence =>
                cache.parsed(); let parsed = parseSequence(source)
                return MermaidPreparedRender(kind, source.size, { options => cache.wrote(); renderSequenceSvg(parsed, options: options) })
            case DiagramKind.Gantt =>
                cache.parsed(); let parsed = parseGantt(source)
                return MermaidPreparedRender(kind, source.size, { options => cache.wrote(); renderGanttSvg(parsed, options: options) })
            case DiagramKind.Class =>
                cache.parsed(); let parsed = parseClassDiagram(source)
                return MermaidPreparedRender(kind, source.size, { options => cache.wrote(); renderClassSvg(parsed, options: options) })
            case DiagramKind.Er =>
                cache.parsed(); let parsed = parseErDiagram(source)
                return MermaidPreparedRender(kind, source.size, { options => cache.wrote(); renderErSvg(parsed, options: options) })
            case DiagramKind.Pie =>
                cache.parsed(); let parsed = parsePie(source)
                return MermaidPreparedRender(kind, source.size, { options => cache.wrote(); renderPieSvg(parsed, options: options) })
            case DiagramKind.State =>
                cache.parsed(); let parsed = parseStateDiagram(source)
                return MermaidPreparedRender(kind, source.size, { options => cache.wrote(); renderStateSvg(parsed, options: options) })
            case DiagramKind.Mindmap =>
                cache.parsed(); let parsed = parseMindmap(source)
                let layouts = HashMap<String, MindmapLayoutResult>()
                return MermaidPreparedRender(kind, source.size, { options =>
                    if (!parsed.diagnostics.isEmpty()) { cache.wrote(); return renderMindmapSvg(parsed, options: options) }
                    let measurement = options.textMeasurer.cacheIdentity()
                    let found = measurement.flatMap({ key => layouts.get(key) })
                    let layout = if (let Some(value) <- found) { value } else {
                        cache.laidOut(); let value = MindmapLayout().layout(parsed.diagram, options)
                        if (let Some(key) <- measurement) { layouts.clear(); layouts[key] = value }; value
                    }
                    cache.wrote(); return MermaidRenderResult(MindmapSvgWriter().write(parsed.diagram, layout, options), kind: kind)
                })
            case DiagramKind.Flowchart =>
                cache.parsed(); let parsed = parseFlowchart(source)
                let layouts = HashMap<String, FlowchartLayoutResult>()
                return MermaidPreparedRender(kind, source.size, { options =>
                    if (!parsed.diagnostics.isEmpty()) { cache.wrote(); return renderFlowchartSvg(parsed, options: options) }
                    let measurement = options.textMeasurer.cacheIdentity()
                    let found = measurement.flatMap({ key => layouts.get(key) })
                    let layout = if (let Some(value) <- found) { value } else {
                        cache.laidOut(); let value = FlowchartLayout(textMeasurer: options.textMeasurer).layout(parsed.diagram)
                        if (let Some(key) <- measurement) { layouts.clear(); layouts[key] = value }; value
                    }
                    cache.wrote(); return renderFlowchartSvgWithLayout(parsed.diagram, layout, options)
                })
            case _ =>
                return MermaidPreparedRender(kind, source.size, { options =>
                    cache.wrote(); MermaidRenderResult(ErrorSvgWriter().write("Unsupported Mermaid diagram",
                        "This Mermaid diagram kind is not currently supported by mermaid4cj.", options),
                        kind: kind, diagnostics: ["Unsupported Mermaid diagram kind"], supported: false)
                })
        }
    }

    public func parseFlowchart(source: String): FlowParseResult {
        return FlowchartParser().parse(source)
    }

    public func parseSequence(source: String): SequenceParseResult {
        return SequenceParser().parse(source)
    }

    public func parseGantt(source: String): GanttParseResult {
        return GanttParser().parse(source)
    }

    public func parseClassDiagram(source: String): ClassParseResult {
        return ClassDiagramParser().parse(source)
    }

    public func parseErDiagram(source: String): ErParseResult {
        return ErDiagramParser().parse(source)
    }

    public func parseMindmap(source: String): MindmapParseResult {
        return MindmapParser().parse(source)
    }

    public func parsePie(source: String): PieParseResult {
        return PieParser().parse(source)
    }

    public func parseStateDiagram(source: String): StateParseResult {
        return StateDiagramParser().parse(source)
    }

    public func parseGeneric(source: String, kind: DiagramKind): GenericParseResult {
        return GenericDiagramParser().parse(source, kind)
    }

    public func renderFlowchartSvg(parsed: FlowParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(
                ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options),
                kind: DiagramKind.Flowchart,
                diagnostics: parsed.diagnostics,
                supported: false
            )
        }

        let layout = FlowchartLayout(textMeasurer: options.textMeasurer).layout(parsed.diagram)
        return renderFlowchartSvgWithLayout(parsed.diagram, layout, options)
    }

    private func renderFlowchartSvgWithLayout(diagram: FlowchartDiagram, layout: FlowchartLayoutResult, options: MermaidRenderOptions): MermaidRenderResult {
        return MermaidRenderResult(
            FlowchartSvgWriter(textMeasurer: options.textMeasurer).write(diagram, layout, options),
            kind: DiagramKind.Flowchart,
            diagnostics: [],
            supported: true
        )
    }

    public func renderSequenceSvg(parsed: SequenceParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(
                ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options),
                kind: DiagramKind.Sequence,
                diagnostics: parsed.diagnostics,
                supported: false
            )
        }
        return MermaidRenderResult(
            SequenceSvgWriter().write(parsed.diagram, options),
            kind: DiagramKind.Sequence,
            diagnostics: [],
            supported: true
        )
    }

    public func renderGanttSvg(parsed: GanttParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(
                ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options),
                kind: DiagramKind.Gantt,
                diagnostics: parsed.diagnostics,
                supported: false
            )
        }
        return MermaidRenderResult(
            GanttSvgWriter().write(parsed.diagram, options),
            kind: DiagramKind.Gantt,
            diagnostics: [],
            supported: true
        )
    }

    public func renderClassSvg(parsed: ClassParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(
                ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options),
                kind: DiagramKind.Class,
                diagnostics: parsed.diagnostics,
                supported: false
            )
        }
        return MermaidRenderResult(
            ClassSvgWriter().write(parsed.diagram, options),
            kind: DiagramKind.Class,
            diagnostics: [],
            supported: true
        )
    }

    public func renderErSvg(parsed: ErParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(
                ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options),
                kind: DiagramKind.Er,
                diagnostics: parsed.diagnostics,
                supported: false
            )
        }
        return MermaidRenderResult(
            ErSvgWriter().write(parsed.diagram, options),
            kind: DiagramKind.Er,
            diagnostics: [],
            supported: true
        )
    }

    public func renderMindmapSvg(parsed: MindmapParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options), kind: DiagramKind.Mindmap, diagnostics: parsed.diagnostics, supported: false)
        }
        let layout = MindmapLayout().layout(parsed.diagram, options)
        return MermaidRenderResult(MindmapSvgWriter().write(parsed.diagram, layout, options), kind: DiagramKind.Mindmap, diagnostics: [], supported: true)
    }

    public func renderPieSvg(parsed: PieParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options), kind: DiagramKind.Pie, diagnostics: parsed.diagnostics, supported: false)
        }
        return MermaidRenderResult(PieSvgWriter().write(parsed.diagram, options), kind: DiagramKind.Pie, diagnostics: [], supported: true)
    }

    public func renderStateSvg(parsed: StateParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options), kind: DiagramKind.State, diagnostics: parsed.diagnostics, supported: false)
        }
        return MermaidRenderResult(StateSvgWriter().write(parsed.diagram, options), kind: DiagramKind.State, diagnostics: [], supported: true)
    }

    public func renderGenericSvg(parsed: GenericParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        if (!parsed.diagnostics.isEmpty()) {
            return MermaidRenderResult(
                ErrorSvgWriter().write("Mermaid parse error", parsed.diagnostics[0], options),
                kind: parsed.diagram.kind,
                diagnostics: parsed.diagnostics,
                supported: false
            )
        }
        return MermaidRenderResult(
            GenericSvgWriter().write(parsed.diagram, options),
            kind: parsed.diagram.kind,
            diagnostics: [],
            supported: true
        )
    }

    public func renderSvgWithTheme(source: String, theme: String, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        return renderSvg(
            source,
            options: MermaidRenderOptions(
                theme: normalizeThemeName(theme),
                classPrefix: options.classPrefix,
                idPrefix: options.idPrefix,
                title: options.title,
                errorSvg: options.errorSvg,
                textMeasurer: options.textMeasurer
            )
        )
    }

    public func renderSvgToStream(source: String, out: OutputStream, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let result = renderSvg(source, options: options)
        out.write(result.svg.toArray())
        out.flush()
        return result
    }

    public func renderSvgFile(source: String, outputPath: Path, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let result = renderSvg(source, options: options)
        let parent = outputPath.parent
        if (!parent.isEmpty() && !exists(parent)) {
            Directory.create(parent, recursive: true)
        }
        File.writeTo(outputPath, result.svg.toArray())
        return result
    }

    public func renderSvgFileWithTheme(source: String, outputPath: Path, theme: String, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        return renderSvgFile(
            source,
            outputPath,
            options: MermaidRenderOptions(
                theme: normalizeThemeName(theme),
                classPrefix: options.classPrefix,
                idPrefix: options.idPrefix,
                title: options.title,
                errorSvg: options.errorSvg,
                textMeasurer: options.textMeasurer
            )
        )
    }

    public func renderMarkitHtml(source: String, options!: MermaidHtmlOptions = MermaidHtmlOptions()): MermaidHtmlRenderResult {
        synchronized(cache.mutex) {
            let entry = prepared(source); let key = mermaidHtmlKey(options)
            if (let Some(value) <- key) { if (let Some(result) <- entry.html.get(value)) { return copyMermaidHtml(result) } }
            let result = renderPreparedHtml(source, entry, options)
            if (let Some(value) <- key) { entry.html[value] = copyMermaidHtml(result); cache.outputStored(source, entry, result.html.size) }
            return copyMermaidHtml(result)
        }
    }
    private func renderPreparedHtml(source: String, entry: MermaidPreparedRender, options: MermaidHtmlOptions): MermaidHtmlRenderResult {
        if (!supportsDiagramKind(entry.kind)) {
            let light = cachedSvg(source, entry, svgOptions(options, MermaidTheme.Default, "light"))
            let dark = cachedSvg(source, entry, svgOptions(options, MermaidTheme.Dark, "dark"))
            return MermaidHtmlRenderResult(dualThemeHtml(source, light, dark, options), light: Some(light), dark: Some(dark),
                diagnostics: ["Unsupported Mermaid diagram kind"], supported: false)
        }
        match (options.themeMode) {
            case MermaidHtmlThemeMode.Light =>
                let light = cachedSvg(source, entry, svgOptions(options, MermaidTheme.Default, "light"))
                return MermaidHtmlRenderResult(singleThemeHtml(source, light, options, "light"),
                    light: Some(light), diagnostics: light.diagnostics, supported: light.supported)
            case MermaidHtmlThemeMode.Dark =>
                let dark = cachedSvg(source, entry, svgOptions(options, MermaidTheme.Dark, "dark"))
                return MermaidHtmlRenderResult(singleThemeHtml(source, dark, options, "dark"),
                    dark: Some(dark), diagnostics: dark.diagnostics, supported: dark.supported)
            case MermaidHtmlThemeMode.Dual =>
                let light = cachedSvg(source, entry, svgOptions(options, MermaidTheme.Default, "light"))
                let dark = cachedSvg(source, entry, svgOptions(options, MermaidTheme.Dark, "dark"))
                return MermaidHtmlRenderResult(dualThemeHtml(source, light, dark, options),
                    light: Some(light), dark: Some(dark), diagnostics: mergeDiagnostics(light, dark), supported: light.supported && dark.supported)
        }
    }

    private func renderKindSvg(source: String, kind: DiagramKind, options: MermaidRenderOptions): MermaidRenderResult {
        match (kind) {
            case DiagramKind.Sequence => return renderSequenceSvg(parseSequence(source), options: options)
            case DiagramKind.Gantt => return renderGanttSvg(parseGantt(source), options: options)
            case DiagramKind.Class => return renderClassSvg(parseClassDiagram(source), options: options)
            case DiagramKind.Er => return renderErSvg(parseErDiagram(source), options: options)
            case DiagramKind.Mindmap => return renderMindmapSvg(parseMindmap(source), options: options)
            case DiagramKind.Pie => return renderPieSvg(parsePie(source), options: options)
            case DiagramKind.State => return renderStateSvg(parseStateDiagram(source), options: options)
            case _ => return renderFlowchartSvg(parseFlowchart(source), options: options)
        }
    }

    public func renderMarkitHtmlToStream(source: String, out: OutputStream, options!: MermaidHtmlOptions = MermaidHtmlOptions()): MermaidHtmlRenderResult {
        let result = renderMarkitHtml(source, options: options)
        out.write(result.html.toArray())
        out.flush()
        return result
    }

    public static func themeFromName(theme: String): MermaidTheme {
        return normalizeThemeName(theme)
    }

    public static func markitThemeCss(classPrefix!: String = "mmd"): String {
        let prefix = SvgEscaper.attribute(classPrefix)
        let out = StringBuilder(512)
        out.append(".")
        out.append(prefix)
        out.append("-diagram.")
        out.append(prefix)
        out.append("-theme-dark{display:none}")
        out.append("html[data-theme=\"dark\"] .")
        out.append(prefix)
        out.append("-diagram.")
        out.append(prefix)
        out.append("-theme-light{display:none}")
        out.append("html[data-theme=\"dark\"] .")
        out.append(prefix)
        out.append("-diagram.")
        out.append(prefix)
        out.append("-theme-dark{display:block}")
        out.append("html[data-theme=\"light\"] .")
        out.append(prefix)
        out.append("-diagram.")
        out.append(prefix)
        out.append("-theme-light{display:block}")
        out.append("html[data-theme=\"light\"] .")
        out.append(prefix)
        out.append("-diagram.")
        out.append(prefix)
        out.append("-theme-dark{display:none}")
        return out.toString()
    }

    private func svgOptions(options: MermaidHtmlOptions, theme: MermaidTheme, suffix: String): MermaidRenderOptions {
        return MermaidRenderOptions(
            theme: theme,
            classPrefix: options.classPrefix,
            idPrefix: "${options.idPrefix}-${suffix}",
            title: options.title,
            textMeasurer: options.textMeasurer
        )
    }

    private func singleThemeHtml(source: String, result: MermaidRenderResult, options: MermaidHtmlOptions, themeName: String): String {
        let out = StringBuilder(result.svg.size + source.size + 256)
        out.append("<div class=\"")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-container mermaid4cj-container\" data-mermaid4cj=\"native\" data-mermaid4cj-theme=\"")
        out.append(themeName)
        out.append("\"><div class=\"")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-diagram ")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-theme-")
        out.append(themeName)
        out.append("\">")
        out.append(result.svg)
        out.append("</div>")
        appendSourceIfRequested(out, source, options)
        out.append("</div>")
        return out.toString()
    }

    private func dualThemeHtml(source: String, light: MermaidRenderResult, dark: MermaidRenderResult, options: MermaidHtmlOptions): String {
        let out = StringBuilder(light.svg.size + dark.svg.size + source.size + 384)
        out.append("<div class=\"")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-container mermaid4cj-container\" data-mermaid4cj=\"native\" data-mermaid4cj-theme=\"dual\"><div class=\"")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-diagram ")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-theme-light\">")
        out.append(light.svg)
        out.append("</div><div class=\"")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-diagram ")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-theme-dark\">")
        out.append(dark.svg)
        out.append("</div>")
        appendSourceIfRequested(out, source, options)
        out.append("</div>")
        return out.toString()
    }

    private func appendSourceIfRequested(out: StringBuilder, source: String, options: MermaidHtmlOptions): Unit {
        if (!options.includeSource) {
            return
        }
        out.append("<pre class=\"")
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append("-source\"><code class=\"language-mermaid\">")
        SvgEscaper.appendText(out, source)
        out.append("</code></pre>")
    }

    private func mergeDiagnostics(light: MermaidRenderResult, dark: MermaidRenderResult): Array<String> {
        let out = Array<String>(light.diagnostics.size + dark.diagnostics.size, { i =>
            if (i < light.diagnostics.size) {
                light.diagnostics[i]
            } else {
                dark.diagnostics[i - light.diagnostics.size]
            }
        })
        return out
    }
}

private func normalizeThemeName(theme: String): MermaidTheme {
    match (theme.toAsciiLower()) {
        case "dark" | "dark-plus" | "night" => return MermaidTheme.Dark
        case _ => return MermaidTheme.Default
    }
}
