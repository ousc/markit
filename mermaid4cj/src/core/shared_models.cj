package mermaid4cj.core

import std.collection.{ArrayList, HashMap}

public enum DiagramKind {
    Flowchart | Sequence | Mindmap | Class | State | Er | Pie | Gantt | Architecture | GitGraph | XyChart | Timeline | Block | C4 | Kanban | Journey | QuadrantChart | Requirement | Usecase | TreeView | Sankey | Packet | Radar | Treemap | Railroad | Venn | Ishikawa | Agentflow | Eventmodeling | Wardley | Cynefin | Info | Unsupported
}

public class TextRange {
    public TextRange(public let start: Int64, public let end: Int64) {}

    public prop size: Int64 {
        get() {
            return end - start
        }
    }

    public func isEmpty(): Bool {
        return start >= end
    }
}

public class MermaidRenderOptions {
    private let values: MermaidConfig
    private let requestedTitle: ?String
    protected func callerTitle(): ?String {
        return requestedTitle.map({value => mermaidMetadataLiteralText(value)})
    }
    public prop title: ?String {
        get() {
            if (requestedTitle.isSome()) {
                return callerTitle()
            }
            return source.flatMap({context => context.metadata.title.map({value => mermaidMetadataPlainText(value)})})
        }
    }
    public prop config: MermaidConfig {
        get() {
            return values.snapshot()
        }
    }
    private var source: ?MermaidSourceContext = None
    public prop sourceContext: ?MermaidSourceContext {
        get() {
            return source
        }
    }
    public func isConfigExplicit(path: String): Bool {
        if (let Some(context) <- source) {
            return context.isExplicit(path)
        };
        return mermaidHostConfigDeclarations(values).contains(path)
    }
    public func configDeclaration(path: String): ?MermaidConfigDeclaration {
        if (let Some(context) <- source) {
            return context.declaration(path)
        };
        return mermaidHostConfigDeclarations(values).get(path)
    }
    public func configGeometryIdentity(): String {
        if (let Some(context) <- source) {
            return context.geometryIdentity()
        };
        return values.geometryIdentity() + mermaidDeclarationKey(mermaidHostConfigDeclarations(values), values, true)
    }
    public func configPaintIdentity(): String {
        if (let Some(context) <- source) {
            return context.paintIdentity()
        };
        return values.paintIdentity() + mermaidDeclarationKey(mermaidHostConfigDeclarations(values), values, false)
    }
    private func cloneWith(config: MermaidConfig, nowMillis: ?Int64, timeZone: ?String, context: ?MermaidSourceContext): MermaidRenderOptions {
        let result = MermaidRenderOptions(classPrefix: classPrefix, idPrefix: idPrefix, title: requestedTitle,
            errorSvg: errorSvg, textMeasurer: textMeasurer, config: config, availableWidth: availableWidth,
            fontRevision: fontRevision, nowMillis: nowMillis, timeZone: timeZone, baseUri: baseUri, tokens: tokens,
            seriesColors: seriesColors, resolvedVariables: resolvedVariables)
        result.source = context
        result.variableOutput = variableOutput
        return result
    }
    protected func outputMetadataDiagnostics(): Array<MermaidDiagnostic> {
        let result = ArrayList<MermaidDiagnostic>()
        if (let Some(context) <- source) {
            let metadata = context.metadata
            if (let Some(value) <- metadata.title) {
                for (item in mermaidMetadataDiagnostics(value, "title",
                    metadata.titleSpan.getOrDefault({=> MermaidSourceSpan(0, 0)}))) {
                    result.add(item)
                }
            }
            if (let Some(value) <- metadata.accTitle) {
                for (item in mermaidMetadataDiagnostics(value, "accTitle",
                    metadata.accTitleSpan.getOrDefault({=> MermaidSourceSpan(0, 0)}))) {
                    result.add(item)
                }
            }
            if (let Some(value) <- metadata.accDescription) {
                for (item in mermaidMetadataDiagnostics(value, "accDescription",
                    metadata.accDescriptionSpan.getOrDefault({=> MermaidSourceSpan(0, 0)}))) {
                    result.add(item)
                }
            }
        }
        if (let Some(value) <- requestedTitle) {
            for (item in mermaidMetadataDiagnostics(value, "caller title", MermaidSourceSpan(0, 0), wire: false)) {
                result.add(item)
            }
        }
        return result.toArray()
    }
    public func withSourceContext(context: MermaidSourceContext): MermaidRenderOptions {
        return cloneWith(context.config, context.nowMillis, context.timeZone, context)
    }
    private var variableOutput: Bool = false
    protected prop cssVariables: Bool {
        get() {
            return variableOutput
        }
    }
    protected func withCssVariables(value: Bool): MermaidRenderOptions {
        let result = cloneWith(values, nowMillis, timeZone, source)
        result.variableOutput = value
        return result
    }
    protected func withSiteConfig(config: MermaidConfig, nowMillis: ?Int64, timeZone: ?String): MermaidRenderOptions {
        return cloneWith(config, nowMillis, timeZone, None)
    }
    private let seriesValues: Array<String>
    private let variableValues: HashMap<String, String>
    public prop seriesColors: Array<String> {
        get() {
            return seriesValues.clone()
        }
    }
    public prop resolvedVariables: HashMap<String, String> {
        get() {
            return variableValues.clone()
        }
    }
    public MermaidRenderOptions(
        config!: MermaidConfig = MermaidConfig(),
        title!: ?String = None,
        seriesColors!: Array<String> = [],
        resolvedVariables!: HashMap<String, String> = HashMap<String, String>(),
        public let classPrefix!: String = "mmd",
        public let idPrefix!: String = "mmd",
        public let errorSvg!: Bool = true,
        public let textMeasurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer(),
        public let availableWidth!: ?Float64 = None,
        public let fontRevision!: String = "",
        public let nowMillis!: ?Int64 = None,
        public let timeZone!: ?String = None,
        public let baseUri!: ?String = None,
        public let tokens!: ThemeTokens = ThemeTokens()
    ) {
        values = config.snapshot()
        requestedTitle = title
        seriesValues = seriesColors.clone()
        variableValues = resolvedVariables.clone()
    }
}

public class MermaidRenderResult {
    public MermaidRenderResult(public let svg: String, public let kind!: DiagramKind,
        public let diagnostics!: Array<String> = [], public let supported!: Bool = true) {}
}

public class MermaidHtmlOptions {
    private let values: MermaidConfig
    public prop config: MermaidConfig {
        get() {
            return values.snapshot()
        }
    }
    private let seriesValues: Array<String>
    private let variableValues: HashMap<String, String>
    public prop seriesColors: Array<String> {
        get() {
            return seriesValues.clone()
        }
    }
    public prop resolvedVariables: HashMap<String, String> {
        get() {
            return variableValues.clone()
        }
    }
    public MermaidHtmlOptions(
        config!: MermaidConfig = MermaidConfig(),
        seriesColors!: Array<String> = [],
        resolvedVariables!: HashMap<String, String> = HashMap<String, String>(),
        public let classPrefix!: String = "mmd",
        public let idPrefix!: String = "mmd",
        public let title!: ?String = None,
        public let includeSource!: Bool = false,
        public let textMeasurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer(),
        public let availableWidth!: ?Float64 = None,
        public let fontRevision!: String = "",
        public let nowMillis!: ?Int64 = None,
        public let timeZone!: ?String = None,
        public let baseUri!: ?String = None,
        public let tokens!: ThemeTokens = ThemeTokens()
    ) {
        values = config.snapshot()
        seriesValues = seriesColors.clone()
        variableValues = resolvedVariables.clone()
    }
}

public class MermaidHtmlRenderResult {
    public MermaidHtmlRenderResult(
        public let html: String,
        public let diagnostics!: Array<String> = [],
        public let supported!: Bool = true
    ) {}
}
