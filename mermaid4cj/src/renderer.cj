package mermaid4cj

import std.fs.{Directory, File, Path, exists}
import std.io.OutputStream
import std.collection.{HashMap, ArrayList}
import mermaid4cj.core.{mermaidThemeInputDiagnostics, MermaidParseOptions, MermaidConfig, MermaidSourceContext,
    MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceSpan, mergeMermaidConfig, DiagramKind, MermaidHtmlOptions,
    MermaidHtmlRenderResult, MermaidRenderOptions, MermaidRenderResult, ClassParseResult, ErParseResult, FlowParseResult,
    FlowchartDiagram, FlowLabelValue, FlowLabelAtom, GanttDiagram, GanttParseResult, GenericParseResult,
    MindmapParseResult, PieParseResult, StateParseResult, SequenceParseResult}
import mermaid4cj.parser.{MermaidSourcePreprocessor, ClassDiagramParser, DiagramDetector, ErDiagramParser,
    FlowchartParser, GanttParser, GenericDiagramParser, MindmapParser, PieParser, SequenceParser, StateDiagramParser}
import mermaid4cj.layout.{FlowchartLayout, FlowchartLayoutResult, GraphEdge, GraphLayoutOptions, GraphLayoutResult,
    GraphNode, MindmapLayout, MindmapLayoutResult, graphGeometryIdentity, layoutGraph}
import mermaid4cj.svg.{mermaidSvgMarkerWarnings, mermaidSvgMetadata, ClassSvgWriter, ErSvgWriter, ErrorSvgWriter,
    FlowchartSvgWriter, GanttSvgWriter, GenericSvgWriter, MindmapSvgWriter, PieSvgWriter, SequenceSvgWriter,
    StateSvgWriter, SvgEscaper}

public class MermaidRenderer {
    private static let sharedCache = MermaidRenderCache()
    private let cache: MermaidRenderCache
    private let stateWriter = StateSvgWriter()
    private let pieWriter = PieSvgWriter()
    private let mindmapLayout = MindmapLayout()
    private let mindmapWriter = MindmapSvgWriter()
    public MermaidRenderer(cache!: ?MermaidRenderCache = None) {
        this.cache = cache ?? sharedCache
    }
    public static func sharedCacheStats(): MermaidRenderCacheStats {
        return sharedCache.stats
    }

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
            case DiagramKind.Sankey | DiagramKind.Treemap | DiagramKind.Radar | DiagramKind.Packet | DiagramKind.Usecase | DiagramKind.Agentflow | DiagramKind.Railroad | DiagramKind.Requirement | DiagramKind.TreeView | DiagramKind.Venn | DiagramKind.Ishikawa |
                DiagramKind.Architecture | DiagramKind.Block | DiagramKind.C4 | DiagramKind.GitGraph | DiagramKind.Timeline |
                DiagramKind.Journey | DiagramKind.XyChart | DiagramKind.Kanban | DiagramKind.QuadrantChart |
                DiagramKind.Eventmodeling | DiagramKind.Wardley | DiagramKind.Cynefin | DiagramKind.Info => return true
            case DiagramKind.Gantt => return true
            case _ => return false
        }
    }

    public func renderSvg(source: String, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let context = sourceContext(source, options)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            synchronized(cache.mutex) {
                let key = preparedKey(context)
                let entry = prepared(key, context)
                let bound = entry.bindContext(context)
                let resolved = resolvedOptions(bound, options)
                let outputContext = resolved.sourceContext.getOrDefault({=> bound})
                return decorate(cachedSvg(key, entry, resolved), outputContext, options: Some(resolved),
                    metadataReady: true)
            }
        } catch (failure: Exception) {
            return exceptionSvg(source, options, failure)
        }
    }

    public func renderSvgIfCurrent(source: String, options: MermaidRenderOptions, isCurrent: () -> Bool): ?MermaidRenderResult {
        if (!isCurrent()) {
            return None
        }
        let result = renderSvg(source, options: options)
        return if (isCurrent()) {
            Some(result)
        } else {
            None
        }
    }
    public func renderMarkitHtmlIfCurrent(source: String, options: MermaidHtmlOptions, isCurrent: () -> Bool): ?MermaidHtmlRenderResult {
        if (!isCurrent()) {
            return None
        }
        let result = renderMarkitHtml(source, options: options)
        return if (isCurrent()) {
            Some(result)
        } else {
            None
        }
    }
    private func sourceContext(source: String, options: MermaidRenderOptions): MermaidSourceContext {
        let site = options.config
        let context = MermaidSourcePreprocessor().prepare(source,
            options: MermaidParseOptions(config: site, nowMillis: options.nowMillis, timeZone: options.timeZone))
        let messages = ArrayList<MermaidDiagnostic>();
        for (message in context.diagnostics) {
            messages.add(message)
        }
        if (let Some(width) <- options.availableWidth) {
            if (width.isNaN() || width.isInf() || width <= 0.0) {
                messages.add(
                    MermaidDiagnostic("render.available-width", "availableWidth must be finite and positive",
                        MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Error))
            }
        }
        return context.withDiagnostics(messages.toArray())
    }
    private func preparedKey(context: MermaidSourceContext): String {
        return mermaidCacheField(context.original) + context.semanticIdentity(DiagramDetector.detectBody(context.body))
    }
    private func prepared(key: String, context: MermaidSourceContext): MermaidPreparedRender {
        if (let Some(entry) <- cache.find(key)) {
            return entry
        }
        let entry = prepare(context);
        cache.remember(key, entry);
        return entry
    }
    private func cachedSvg(source: String, entry: MermaidPreparedRender, options: MermaidRenderOptions): MermaidRenderResult {
        let key = mermaidSvgKey(options, kind: entry.kind)
        if (let Some(value) <- key) {
            if (let Some(result) <- entry.svg.get(value)) {
                return copyMermaidSvg(result)
            }
        }
        let raw = entry.writer(options)
        let written = if (raw.supported && !writesSvgMetadata(raw.kind)) {
            MermaidRenderResult(mermaidSvgMetadata(raw.svg, options), kind: raw.kind, diagnostics: raw.diagnostics,
                supported: true)
        } else {
            raw
        }
        let result = if (!written.supported && !options.errorSvg) {
            MermaidRenderResult("", kind: written.kind, diagnostics: written.diagnostics, supported: false)
        } else {
            written
        }
        if (let Some(value) <- key) {
            entry.svg[value] = copyMermaidSvg(result)
            cache.outputStored(source, entry, result.svg.size)
        }
        return copyMermaidSvg(result)
    }
    private func prepare(context: MermaidSourceContext): MermaidPreparedRender {
        let source = context.body
        let kind = DiagramDetector.detectBody(source)
        match (kind) {
            case DiagramKind.Sankey =>
                cache.parsed()
                return prepareSankey(context)
            case DiagramKind.Radar =>
                cache.parsed()
                return prepareRadar(context)
            case DiagramKind.Treemap =>
                cache.parsed()
                return prepareTreemap(context)
            case DiagramKind.Packet =>
                cache.parsed()
                return preparePacket(context)
            case DiagramKind.Usecase =>
                cache.parsed()
                return prepareUsecase(context)
            case DiagramKind.Agentflow =>
                cache.parsed()
                return prepareAgentflow(context)
            case DiagramKind.Railroad =>
                cache.parsed()
                return prepareRailroad(context)
            case DiagramKind.Requirement =>
                cache.parsed()
                return prepareRequirement(context)
            case DiagramKind.TreeView =>
                cache.parsed()
                return prepareTreeView(context)
            case DiagramKind.Venn =>
                cache.parsed()
                return prepareVenn(context)
            case DiagramKind.Ishikawa =>
                cache.parsed()
                return prepareIshikawa(context)
            case DiagramKind.Architecture =>
                cache.parsed()
                return prepareArchitecture(context)
            case DiagramKind.Block =>
                cache.parsed()
                return prepareBlock(context)
            case DiagramKind.C4 =>
                cache.parsed()
                return prepareC4(context)
            case DiagramKind.GitGraph =>
                cache.parsed()
                return prepareGitGraph(context)
            case DiagramKind.Timeline =>
                cache.parsed()
                return prepareTimeline(context)
            case DiagramKind.Journey =>
                cache.parsed()
                return prepareJourney(context)
            case DiagramKind.XyChart =>
                cache.parsed()
                return prepareXyChart(context)
            case DiagramKind.Kanban =>
                cache.parsed()
                return prepareKanban(context)
            case DiagramKind.QuadrantChart =>
                cache.parsed()
                return prepareQuadrantChart(context)
            case DiagramKind.Eventmodeling =>
                cache.parsed()
                return prepareEventModeling(context)
            case DiagramKind.Wardley =>
                cache.parsed()
                return prepareWardley(context)
            case DiagramKind.Cynefin =>
                cache.parsed()
                return prepareCynefin(context)
            case DiagramKind.Info =>
                cache.parsed()
                return prepareInfo(context)
            case DiagramKind.Sequence =>
                cache.parsed();
                let parsed = SequenceParser().parseBody(context)
                return MermaidPreparedRender(
                    kind,
                    source.size,
                    {
                        options =>
                            let request = (options.sourceContext ?? context).withMetadata(parsed.context.metadata)
                            let bound = parsed.rebind(request)
                            cache.wrote();
                            renderSequenceBodySvg(bound, options: options.withSourceContext(bound.context))
                    },
                    binding: {fresh => parsed.rebind(fresh).context}
                )
            case DiagramKind.Gantt =>
                cache.parsed();
                let parsed = GanttParser().parseBody(context)
                return MermaidPreparedRender(
                    kind,
                    source.size,
                    {
                        options =>
                            let request = (options.sourceContext ?? context).withMetadata(parsed.context.metadata)
                            let bound = parsed.rebind(request)
                            cache.wrote();
                            renderGanttBodySvg(bound, options: options.withSourceContext(bound.context))
                    },
                    binding: {fresh => parsed.rebind(fresh).context}
                )
            case DiagramKind.Class =>
                cache.parsed();
                let parsed = ClassDiagramParser().parseBody(context)
                let layouts = HashMap<String, GraphLayoutResult>()
                return MermaidPreparedRender(
                    kind,
                    source.size,
                    {
                        options =>
                            let request = (options.sourceContext ?? context).withMetadata(parsed.context.metadata)
                            let bound = parsed.rebind(request)
                            let boundOptions = options.withSourceContext(bound.context)
                            let measureKey = mermaidGeometryKey(boundOptions)
                            cache.wrote();
                            renderClassBodySvg(bound, options: boundOptions, arrange: {
                                nodes, edges, settings =>
                                    let key = measureKey.map({measurement =>
                                        measurement + graphGeometryIdentity(nodes, edges, options: settings)
                                    })
                                    if (let Some(result) <- key.flatMap({value => layouts.get(value)})) {
                                        return result
                                    }
                                    cache.laidOut()
                                    let result = layoutGraph(nodes, edges, options: settings)
                                    layouts.clear()
                                    if (let Some(value) <- key) {
                                        layouts[value] = result
                                    }
                                    return result
                            })
                    },
                    binding: {fresh => parsed.rebind(fresh).context}
                )
            case DiagramKind.Er =>
                cache.parsed();
                let parsed = ErDiagramParser().parseBody(context)
                return MermaidPreparedRender(
                    kind,
                    source.size,
                    {
                        options =>
                            let request = (options.sourceContext ?? context).withMetadata(parsed.context.metadata)
                            let bound = parsed.rebind(request)
                            cache.wrote();
                            renderErBodySvg(bound, options: options.withSourceContext(bound.context))
                    },
                    binding: {fresh => parsed.rebind(fresh).context}
                )
            case DiagramKind.Pie =>
                cache.parsed();
                let parsed = PieParser().parseBody(context)
                return MermaidPreparedRender(
                    kind,
                    source.size,
                    {
                        options =>
                            let request = (options.sourceContext ?? context).withMetadata(parsed.context.metadata)
                            let bound = parsed.rebind(request)
                            cache.wrote();
                            renderPieBodySvg(bound, options: options.withSourceContext(bound.context))
                    },
                    binding: {fresh => fresh.withMetadata(parsed.context.metadata)}
                )
            case DiagramKind.State =>
                cache.parsed();
                let parsed = StateDiagramParser().parseBody(context)
                return MermaidPreparedRender(
                    kind,
                    source.size,
                    {
                        options =>
                            let request = (options.sourceContext ?? context).withMetadata(parsed.context.metadata)
                            let bound = if (parsed.bodyParsed) {
                                parsed.rebind(request)
                            } else {
                                cache.parsed();
                                StateDiagramParser().parseBody(request)
                            }
                            cache.wrote();
                            renderStateBodySvg(bound, options: options.withSourceContext(bound.context))
                    },
                    binding: {fresh => parsed.rebind(fresh).context}
                )
            case DiagramKind.Mindmap =>
                cache.parsed();
                let parsed = MindmapParser().parseBody(context)
                let layouts = HashMap<String, MindmapLayoutResult>()
                return MermaidPreparedRender(
                    kind,
                    source.size,
                    {
                        options =>
                            let request = (options.sourceContext ?? context).withMetadata(parsed.context.metadata)
                            let bound = if (parsed.bodyParsed && parsed.context.semanticIdentity(DiagramKind.Mindmap) ==
                                request.semanticIdentity(DiagramKind.Mindmap)) {
                                parsed.rebind(request)
                            } else {
                                layouts.clear()
                                cache.parsed()
                                MindmapParser().parseBody(request)
                            }
                            let boundOptions = options.withSourceContext(bound.context)

                            if (bound.hasErrors()) {
                                cache.wrote();
                                return renderMindmapBodySvg(bound, options: options.withSourceContext(bound.context))
                            }
                            let measurement = mermaidGeometryKey(boundOptions)
                            let found = measurement.flatMap({key => layouts.get(key)})
                            let layout = if (let Some(value) <- found) {
                                value
                            } else {
                                cache.laidOut();
                                let value = MindmapLayout().layout(bound.diagram, boundOptions)
                                if (let Some(key) <- measurement) {
                                    layouts.clear();
                                    layouts[key] = value
                                };
                                value
                            }
                            cache.wrote();
                            return MermaidRenderResult(
                                MindmapSvgWriter().write(bound.diagram, layout, options.withSourceContext(bound.context)),
                                kind: kind,
                                diagnostics: bound
                                    .context
                                    .withDiagnostics(bound.structuredDiagnostics)
                                    .formattedDiagnostics([]))
                    },
                    binding: {fresh => parsed.rebind(fresh).context}
                )
            case DiagramKind.Flowchart =>
                cache.parsed();
                let parsed = FlowchartParser().parseBody(context)
                let layouts = HashMap<String, FlowchartLayoutResult>()
                return MermaidPreparedRender(
                    kind,
                    source.size,
                    {
                        options =>
                            let request = (options.sourceContext ?? context).withMetadata(parsed.context.metadata)
                            let bound = parsed.rebind(request)

                            if (bound.hasErrors() || flowLabelIssue(bound).isSome()) {
                                cache.wrote();
                                return renderFlowchartBodySvg(bound, options: options.withSourceContext(bound.context))
                            }
                            let measuredOptions = options.withSourceContext(bound.context)
                            let measurement = mermaidGeometryKey(measuredOptions).map({key =>
                                let selectorIdentity = if (measuredOptions.config.themeCSS.isSome()) {
                                    mermaidCacheField(measuredOptions.idPrefix) + mermaidCacheField(measuredOptions.classPrefix)
                                } else { "" }
                                key + mermaidCacheField(measuredOptions.title ?? "") + selectorIdentity
                            })
                            let found = measurement.flatMap({key => layouts.get(key)})
                            let layout = if (let Some(value) <- found) {
                                value
                            } else {
                                cache.laidOut();
                                let value = FlowchartLayout(textMeasurer: options.textMeasurer).layout(bound.diagram,
                                    options: measuredOptions)
                                if (let Some(key) <- measurement) {
                                    layouts.clear();
                                    layouts[key] = value
                                };
                                value
                            }
                            cache.wrote();
                            return renderFlowchartSvgWithLayout(bound.diagram, layout, measuredOptions)
                    },
                    binding: {fresh => parsed.rebind(fresh).context}
                )
            case _ => return MermaidPreparedRender(
                kind,
                source.size,
                {
                    options =>
                        cache.wrote();
                        MermaidRenderResult(
                            ErrorSvgWriter().write("Unsupported Mermaid diagram",
                                "This Mermaid diagram kind is not currently supported by mermaid4cj.", options),
                            kind: kind, diagnostics: ["Unsupported Mermaid diagram kind"], supported: false)
                }
            )
        }
    }

    public func parseFlowchart(source: String, options!: MermaidParseOptions = MermaidParseOptions()): FlowParseResult {
        return FlowchartParser().parse(source, options: options)
    }

    public func parseSequence(source: String, options!: MermaidParseOptions = MermaidParseOptions()): SequenceParseResult {
        return SequenceParser().parse(source, options: options)
    }

    public func parseGantt(source: String, options!: MermaidParseOptions = MermaidParseOptions()): GanttParseResult {
        return GanttParser().parse(source, options: options)
    }

    public func parseClassDiagram(source: String, options!: MermaidParseOptions = MermaidParseOptions()): ClassParseResult {
        return ClassDiagramParser().parse(source, options: options)
    }

    public func parseErDiagram(source: String, options!: MermaidParseOptions = MermaidParseOptions()): ErParseResult {
        return ErDiagramParser().parse(source, options: options)
    }

    public func parseMindmap(source: String, options!: MermaidParseOptions = MermaidParseOptions()): MindmapParseResult {
        return MindmapParser().parse(source, options: options)
    }

    public func parsePie(source: String, options!: MermaidParseOptions = MermaidParseOptions()): PieParseResult {
        return PieParser().parse(source, options: options)
    }

    public func parseStateDiagram(source: String, options!: MermaidParseOptions = MermaidParseOptions()): StateParseResult {
        return StateDiagramParser().parse(source, options: options)
    }

    public func parseGeneric(source: String, kind: DiagramKind): GenericParseResult {
        return GenericDiagramParser().parse(source, kind)
    }

    private func renderFlowchartBodySvg(parsed: FlowParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let context = parsed.context.withDiagnostics(parsed.structuredDiagnostics)
        let boundOptions = options.withSourceContext(context)
        if (context.hasErrors()) {
            return parseFailure(context, boundOptions)
        }

        if (let Some(issue) <- flowLabelIssue(parsed)) {
            return unsupportedLabel(context, boundOptions, DiagramKind.Flowchart, issue.code, issue.message, issue.span)
        }
        let layout = FlowchartLayout(textMeasurer: boundOptions.textMeasurer).layout(parsed.diagram, options: boundOptions)
        let result = renderFlowchartSvgWithLayout(parsed.diagram, layout, boundOptions)
        return MermaidRenderResult(result.svg, kind: result.kind, diagnostics: context.formattedDiagnostics([]),
            supported: result.supported)
    }

    private func flowLabelIssue(parsed: FlowParseResult): ?MermaidDiagnostic {
        for (node in parsed.diagram.nodes) {
            if (let Some(value) <- node.facts.labelValue) {
                let isText = match (value) {
                    case FlowLabelValue.Text(_) => true
                    case FlowLabelValue.Lines(items) =>
                        if (items.isEmpty()) {
                            false
                        } else {
                            match (items[0]) {
                                case FlowLabelAtom.Text(_) => true
                                case _ => false
                            }
                        }
                    case _ => false
                }
                if (!isText) {
                    let span = node.facts.labelSpan ?? node.facts.sourceSpan ?? parsed
                        .context
                        .originalSpan(node.label.start, node.label.end)
                    return Some(
                        MermaidDiagnostic("flow.label.type",
                            "The node label is not a String or an array whose first item is a String and cannot be rendered",
                            span, MermaidDiagnosticSeverity.Warning))
                }
            }
        }
        return None
    }

    private func renderFlowchartSvgWithLayout(diagram: FlowchartDiagram, layout: FlowchartLayoutResult,
        options: MermaidRenderOptions): MermaidRenderResult {
        return MermaidRenderResult(
            FlowchartSvgWriter(textMeasurer: options.textMeasurer).write(diagram, layout, options),
            kind: DiagramKind.Flowchart,
            diagnostics: [],
            supported: true
        )
    }

    private func renderSequenceBodySvg(parsed: SequenceParseResult,
        options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        // Structured input is authoritative. The legacy display mirror must not be reclassified as syntax.
        let context = parsed.context.withDiagnostics(parsed.structuredDiagnostics)
        let boundOptions = options.withSourceContext(context)
        if (context.hasErrors()) {
            return parseFailure(context, boundOptions)
        }
        // DB-accepted actor values may be outside the fixed renderer's String label domain.
        // Do not read the legacy throwing projection, measure, or invent String text for these values.
        for (participant in parsed.diagram.participants) {
            if (participant.descriptionText.isNone()) {
                return unsupportedLabel(context, boundOptions, DiagramKind.Sequence, "sequence.label.type",
                    "The actor description is not a String and cannot be rendered", participant.descriptionSpan)
            }
        }
        return MermaidRenderResult(
            SequenceSvgWriter().write(parsed.diagram, boundOptions),
            kind: DiagramKind.Sequence,
            diagnostics: context.formattedDiagnostics([]),
            supported: true
        )
    }

    private func renderGanttBodySvg(parsed: GanttParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let context = parsed.context.withDiagnostics(parsed.structuredDiagnostics)
        let boundOptions = options.withSourceContext(context)
        if (parsed.hasErrors() || context.hasErrors()) {
            return parseFailure(context, boundOptions, parserMessages: [])
        }
        for (task in parsed.diagram.tasks) {
            if (task.legacyStart.isNone() || task.legacyEnd.isNone()) {
                return unsupportedLabel(context, boundOptions, DiagramKind.Gantt, "gantt.date.unrepresentable",
                    "Gantt task materialized an InvalidDate without a finite scheduled date",
                    task.sourceSpan.getOrDefault({=> context.originalSpan(0, context.body.size)}),
                    heading: "Unsupported Mermaid value")
            }
        }
        let written = GanttSvgWriter().writeMeasured(parsed.diagram, boundOptions)
        return MermaidRenderResult(written[0], kind: DiagramKind.Gantt,
            diagnostics: context.formattedDiagnostics(written[1]), supported: true)
    }
    private func renderClassBodySvg(parsed: ClassParseResult, options!: MermaidRenderOptions = MermaidRenderOptions(),
        arrange!: ?((Array<GraphNode>, Array<GraphEdge>, GraphLayoutOptions) -> GraphLayoutResult) = None): MermaidRenderResult {
        let context = parsed.context.withDiagnostics(parsed.structuredDiagnostics)
        let boundOptions = options.withSourceContext(context)
        if (context.hasErrors()) {
            return parseFailure(context, boundOptions)
        }
        let writer = ClassSvgWriter()
        let svg = if (let Some(layout) <- arrange) {
            writer.writeWithLayout(parsed.diagram, boundOptions, layout)
        } else {
            writer.write(parsed.diagram, boundOptions)
        }
        return MermaidRenderResult(svg, kind: DiagramKind.Class,
            diagnostics: context.formattedDiagnostics([]), supported: true)
    }

    private func renderErBodySvg(parsed: ErParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let context = parsed.context.withDiagnostics(parsed.structuredDiagnostics)
        let boundOptions = options.withSourceContext(context)
        if (context.hasErrors()) {
            return parseFailure(context, boundOptions, parserMessages: [])
        }
        return MermaidRenderResult(ErSvgWriter().write(parsed.diagram, boundOptions), kind: DiagramKind.Er,
            diagnostics: context.formattedDiagnostics([]), supported: true)
    }

    private func renderMindmapBodySvg(parsed: MindmapParseResult,
        options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let context = parsed.context.withDiagnostics(parsed.structuredDiagnostics)
        let boundOptions = options.withSourceContext(context)
        if (context.hasErrors()) {
            return parseFailure(context, boundOptions, parserMessages: [])
        }
        let layout = mindmapLayout.layout(parsed.diagram, boundOptions)
        let result = mindmapWriter.writeResult(parsed.diagram, layout, boundOptions)
        return MermaidRenderResult(result.svg, kind: DiagramKind.Mindmap,
            diagnostics: context.formattedDiagnostics(result.diagnostics), supported: result.supported)
    }

    private func renderPieBodySvg(parsed: PieParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let context = parsed.context.withDiagnostics(parsed.structuredDiagnostics)
        let boundOptions = options.withSourceContext(context)
        if (parsed.hasErrors()) {
            return parseFailure(context, boundOptions, parserMessages: [])
        }
        let result = pieWriter.writeMeasured(parsed.diagram, boundOptions)
        return MermaidRenderResult(result[0], kind: DiagramKind.Pie,
            diagnostics: context.formattedDiagnostics(result[1]), supported: true)
    }

    private func renderStateBodySvg(parsed: StateParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        // Materialize the current canonical containers, including late manual edits.
        let data = parsed.diagram.data(parsed.context)
        let positioned = ArrayList<MermaidDiagnostic>()
        for (message in parsed.structuredDiagnostics) {
            positioned.add(message)
        }
        for (message in data.diagnostics) {
            var found = false
            for (previous in positioned) {
                if (previous.code == message.code && previous.message == message.message && previous.span.startByte == message
                    .span
                    .startByte && previous.span.endByte == message.span.endByte &&
                    stateOutputSeverity(previous.severity) == stateOutputSeverity(message.severity)) {
                    found = true
                    break
                }
            }
            if (!found) {
                positioned.add(message)
            }
        }
        let context = parsed.context.withDiagnostics(positioned.toArray())
        let boundOptions = options.withSourceContext(context)
        let messages = ArrayList<String>()
        for (message in context.formattedDiagnostics([])) {
            messages.add(message)
        }
        var unpositionedError: ?String = None
        for (message in data.unpositionedDiagnostics) {
            let formatted = stateOutputSeverity(message[0]) + " " + message[1] + ": " + message[2]
            var found = false
            for (previous in messages) {
                if (previous == formatted) {
                    found = true
                    break
                }
            }
            if (!found) {
                messages.add(formatted)
            }
            if (stateOutputSeverity(message[0]) == "error" && unpositionedError.isNone()) {
                unpositionedError = Some(formatted)
            }
        }
        if (context.hasErrors()) {
            let failed = parseFailure(context, boundOptions, parserMessages: [])
            return MermaidRenderResult(failed.svg, kind: DiagramKind.State, diagnostics: messages.toArray(),
                supported: false)
        }
        if (let Some(message) <- unpositionedError) {
            let svg = if (boundOptions.errorSvg && !(context.config.suppressErrorRendering ?? false)) {
                ErrorSvgWriter().write("Mermaid rendering error", message, boundOptions)
            } else {
                ""
            }
            return MermaidRenderResult(svg, kind: DiagramKind.State, diagnostics: messages.toArray(), supported: false)
        }
        // The family consumes the already materialized current DataView once.
        // Its bounded geometry memo never owns request style work or diagnostics.
        let written = stateWriter.writeResult(parsed.diagram, boundOptions, data: Some(data))
        for (message in written.diagnostics) {
            var found = false
            for (previous in messages) {
                if (previous == message) {
                    found = true
                    break
                }
            }
            if (!found) {
                messages.add(message)
            }
        }
        return MermaidRenderResult(written.svg, kind: DiagramKind.State, diagnostics: messages.toArray(),
            supported: written.supported)
    }
    private func stateOutputSeverity(value: MermaidDiagnosticSeverity): String {
        return match (value) {
            case MermaidDiagnosticSeverity.Warning => "warning";
            case MermaidDiagnosticSeverity.Error => "error"
        }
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

    public func renderFlowchartSvg(parsed: FlowParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let inherited = mergeMermaidConfig(parsed.context.siteConfig, options.config)
            // Omitted request clock/zone are sampled once by sourceContext;
            // these families have no clock/zone grammar dependency.
            let site = options.withSiteConfig(inherited, options.nowMillis, options.timeZone)
            let context = sourceContext(parsed.context.original, site).withMetadata(parsed.context.metadata)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            let actual = if (parsed.bodyParsed && parsed.context.semanticIdentity(DiagramKind.Flowchart) ==
                context.semanticIdentity(DiagramKind.Flowchart)) {
                parsed.rebind(context)
            } else {
                synchronized(cache.mutex) {
                    cache.parsed()
                };
                FlowchartParser().parseBody(context)
            }
            return decorate(renderFlowchartBodySvg(actual, options: resolvedOptions(actual.context, options)),
                actual.context, options: Some(resolvedOptions(actual.context, options)))
        } catch (failure: Exception) {
            return exceptionSvg(parsed.context.original, options, failure)
        }
    }
    public func renderSequenceSvg(parsed: SequenceParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let inherited = mergeMermaidConfig(parsed.context.siteConfig, options.config)
            // Omitted request clock/zone are sampled once by sourceContext;
            // these families have no clock/zone grammar dependency.
            let site = options.withSiteConfig(inherited, options.nowMillis, options.timeZone)
            let context = sourceContext(parsed.context.original, site).withMetadata(parsed.context.metadata)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            let actual = if (parsed.bodyParsed && parsed.context.semanticIdentity(DiagramKind.Sequence) ==
                context.semanticIdentity(DiagramKind.Sequence)) {
                parsed.rebind(context)
            } else {
                synchronized(cache.mutex) {
                    cache.parsed()
                };
                SequenceParser().parseBody(context)
            }
            return decorate(renderSequenceBodySvg(actual, options: resolvedOptions(actual.context, options)),
                actual.context, options: Some(resolvedOptions(actual.context, options)))
        } catch (failure: Exception) {
            return exceptionSvg(parsed.context.original, options, failure)
        }
    }
    public func renderGanttSvg(parsed: GanttParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let inherited = mergeMermaidConfig(parsed.context.siteConfig, options.config)
            // None samples this request once. Model facts decide whether the schedule depends on it.
            let site = options.withSiteConfig(inherited, options.nowMillis, options.timeZone)
            let context = sourceContext(parsed.context.original, site).withMetadata(parsed.context.metadata)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            let reusable = parsed.bodyParsed && parsed.context.semanticBaseIdentity() == context.semanticBaseIdentity() &&
                (!parsed.diagram.usesRequestClock || parsed.context.nowMillis == context.nowMillis) && (!parsed
                .diagram
                .usesRequestTimeZone || parsed.context.timeZone == context.timeZone)
            let actual = if (reusable) {
                parsed.rebind(context)
            } else {
                synchronized(cache.mutex) {
                    cache.parsed()
                };
                GanttParser().parseBody(context)
            }
            return decorate(renderGanttBodySvg(actual, options: resolvedOptions(actual.context, options)),
                actual.context, options: Some(resolvedOptions(actual.context, options)))
        } catch (failure: Exception) {
            return exceptionSvg(parsed.context.original, options, failure)
        }
    }
    public func renderClassSvg(parsed: ClassParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let inherited = mergeMermaidConfig(parsed.context.siteConfig, options.config)
            // Omitted request clock/zone are sampled once by sourceContext;
            // these families have no clock/zone grammar dependency.
            let site = options.withSiteConfig(inherited, options.nowMillis, options.timeZone)
            let context = sourceContext(parsed.context.original, site).withMetadata(parsed.context.metadata)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            let actual = if (parsed.bodyParsed && parsed.context.semanticIdentity(DiagramKind.Class) ==
                context.semanticIdentity(DiagramKind.Class)) {
                parsed.rebind(context)
            } else {
                synchronized(cache.mutex) {
                    cache.parsed()
                };
                ClassDiagramParser().parseBody(context)
            }
            return decorate(renderClassBodySvg(actual, options: resolvedOptions(actual.context, options)),
                actual.context, options: Some(resolvedOptions(actual.context, options)))
        } catch (failure: Exception) {
            return exceptionSvg(parsed.context.original, options, failure)
        }
    }
    public func renderErSvg(parsed: ErParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let inherited = mergeMermaidConfig(parsed.context.siteConfig, options.config)
            // Omitted request clock/zone are sampled once by sourceContext;
            // these families have no clock/zone grammar dependency.
            let site = options.withSiteConfig(inherited, options.nowMillis, options.timeZone)
            let context = sourceContext(parsed.context.original, site).withMetadata(parsed.context.metadata)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            let actual = if (parsed.bodyParsed && parsed.context.semanticIdentity(DiagramKind.Er) ==
                context.semanticIdentity(DiagramKind.Er)) {
                parsed.rebind(context)
            } else {
                synchronized(cache.mutex) {
                    cache.parsed()
                };
                ErDiagramParser().parseBody(context)
            }
            return decorate(renderErBodySvg(actual, options: resolvedOptions(actual.context, options)), actual.context,
                options: Some(resolvedOptions(actual.context, options)))
        } catch (failure: Exception) {
            return exceptionSvg(parsed.context.original, options, failure)
        }
    }
    public func renderMindmapSvg(parsed: MindmapParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let inherited = mergeMermaidConfig(parsed.context.siteConfig, options.config)
            // Every new request samples omitted clock/zone once. Neither is a Mindmap DB input.
            let site = options.withSiteConfig(inherited, options.nowMillis, options.timeZone)
            let context = sourceContext(parsed.context.original, site).withMetadata(parsed.context.metadata)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            let actual = if (parsed.bodyParsed && parsed.context.semanticIdentity(DiagramKind.Mindmap) ==
                context.semanticIdentity(DiagramKind.Mindmap)) {
                parsed.rebind(context)
            } else {
                synchronized(cache.mutex) {
                    cache.parsed()
                };
                MindmapParser().parseBody(context)
            }
            return decorate(renderMindmapBodySvg(actual, options: resolvedOptions(actual.context, options)),
                actual.context, options: Some(resolvedOptions(actual.context, options)))
        } catch (failure: Exception) {
            return exceptionSvg(parsed.context.original, options, failure)
        }
    }
    public func renderPieSvg(parsed: PieParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let inherited = mergeMermaidConfig(parsed.context.siteConfig, options.config)
            // Omitted request clock/zone are sampled once by sourceContext;
            // these families have no clock/zone grammar dependency.
            let site = options.withSiteConfig(inherited, options.nowMillis, options.timeZone)
            let context = sourceContext(parsed.context.original, site).withMetadata(parsed.context.metadata)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            let actual = if (parsed.bodyParsed && parsed.context.semanticIdentity(DiagramKind.Pie) ==
                context.semanticIdentity(DiagramKind.Pie)) {
                parsed.rebind(context)
            } else {
                synchronized(cache.mutex) {
                    cache.parsed()
                };
                PieParser().parseBody(context)
            }
            return decorate(renderPieBodySvg(actual, options: resolvedOptions(actual.context, options)), actual.context,
                options: Some(resolvedOptions(actual.context, options)))
        } catch (failure: Exception) {
            return exceptionSvg(parsed.context.original, options, failure)
        }
    }
    public func renderStateSvg(parsed: StateParseResult, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        try {
            let inherited = mergeMermaidConfig(parsed.context.siteConfig, options.config)
            // State has no clock/zone DB dependency. Sample omitted request facts once.
            let site = options.withSiteConfig(inherited, options.nowMillis, options.timeZone)
            let context = sourceContext(parsed.context.original, site).withMetadata(parsed.context.metadata)
            if (context.hasErrors()) {
                return parseFailure(context, resolvedOptions(context, options))
            }
            let rebound = parsed.rebind(context)
            let actual = if (parsed.bodyParsed && parsed.context.semanticIdentity(DiagramKind.State) ==
                rebound.context.semanticIdentity(DiagramKind.State)) {
                rebound
            } else {
                synchronized(cache.mutex) {
                    cache.parsed()
                };
                StateDiagramParser().parseBody(context)
            }
            return decorate(renderStateBodySvg(actual, options: resolvedOptions(actual.context, options)),
                actual.context, options: Some(resolvedOptions(actual.context, options)))
        } catch (failure: Exception) {
            return exceptionSvg(parsed.context.original, options, failure)
        }
    }

    public func renderSvgToStream(source: String, out: OutputStream,
        options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let result = renderSvg(source, options: staticSvgOptions(options))
        out.write(result.svg.toArray())
        out.flush()
        return result
    }

    public func renderSvgFile(source: String, outputPath: Path, options!: MermaidRenderOptions = MermaidRenderOptions()): MermaidRenderResult {
        let result = renderSvg(source, options: staticSvgOptions(options))
        let parent = outputPath.parent
        if (!parent.isEmpty() && !exists(parent)) {
            Directory.create(parent, recursive: true)
        }
        File.writeTo(outputPath, result.svg.toArray())
        return result
    }

    public func renderMarkitHtml(source: String, options!: MermaidHtmlOptions = MermaidHtmlOptions()): MermaidHtmlRenderResult {
        let svgOptions = MermaidRenderOptions(classPrefix: options.classPrefix, idPrefix: "${options.idPrefix}-css",
            title: options.title, textMeasurer: options.textMeasurer, config: options.config,
            availableWidth: options.availableWidth, fontRevision: options.fontRevision, nowMillis: options.nowMillis,
            timeZone: options.timeZone, baseUri: options.baseUri, tokens: options.tokens,
            seriesColors: options.seriesColors, resolvedVariables: options.resolvedVariables).withCssVariables(true)
        try {
            let context = sourceContext(source, svgOptions)
            synchronized(cache.mutex) {
                let sourceKey = preparedKey(context);
                let entry = prepared(sourceKey, context)
                let bound = entry.bindContext(context)
                let resolved = resolvedOptions(bound, svgOptions)
                let outputContext = resolved.sourceContext.getOrDefault({=> bound})
                let key = mermaidHtmlKey(options).flatMap({
                    value => mermaidSvgKey(resolved, kind: entry.kind).map(
                        {svg => value + svg + outputContext.diagnosticIdentity()})
                })
                if (let Some(value) <- key) {
                    if (let Some(result) <- entry.html.get(value)) {
                        return copyMermaidHtml(result)
                    }
                }
                let result = renderPreparedHtml(source, entry, options, sourceKey, outputContext, resolved)
                if (let Some(value) <- key) {
                    entry.html[value] = copyMermaidHtml(result)
                    cache.outputStored(sourceKey, entry, result.html.size)
                }
                return copyMermaidHtml(result)
            }
        } catch (failure: Exception) {
            let result = exceptionSvg(source, svgOptions, failure)
            return MermaidHtmlRenderResult(result.svg, diagnostics: result.diagnostics, supported: false)
        }
    }
    private func renderPreparedHtml(source: String, entry: MermaidPreparedRender, options: MermaidHtmlOptions,
        sourceKey: String, context: MermaidSourceContext, resolved: MermaidRenderOptions): MermaidHtmlRenderResult {
        let result = if (context.hasErrors()) {
            parseFailure(context, resolved)
        } else {
            decorate(cachedSvg(sourceKey, entry, resolved), context, options: Some(resolved), metadataReady: true)
        }
        let out = StringBuilder(result.svg.size + source.size + 256)
        out.append("<div class=\"");
        SvgEscaper.appendAttribute(out, options.classPrefix)
        out.append(
            "-container mermaid4cj-container\" data-mermaid4cj=\"native\" data-mermaid4cj-theme=\"css\"><div class=\"")
        SvgEscaper.appendAttribute(out, options.classPrefix);
        out.append("-diagram ")
        SvgEscaper.appendAttribute(out, options.classPrefix);
        out.append("-theme-css\">")
        out.append(result.svg);
        out.append("</div>");
        appendSourceIfRequested(out, source, options);
        out.append("</div>")
        return MermaidHtmlRenderResult(out.toString(), diagnostics: result.diagnostics, supported: result.supported)
    }

    private func staticSvgOptions(options: MermaidRenderOptions): MermaidRenderOptions {
        return options.withCssVariables(false)
    }

    private func renderKindSvg(source: String, kind: DiagramKind, options: MermaidRenderOptions): MermaidRenderResult {
        match (kind) {
            case DiagramKind.Sequence => return renderSequenceBodySvg(parseSequence(source), options: options)
            case DiagramKind.Gantt => return renderGanttBodySvg(parseGantt(source), options: options)
            case DiagramKind.Class => return renderClassBodySvg(parseClassDiagram(source), options: options)
            case DiagramKind.Er => return renderErBodySvg(parseErDiagram(source), options: options)
            case DiagramKind.Mindmap => return renderMindmapBodySvg(parseMindmap(source), options: options)
            case DiagramKind.Pie => return renderPieBodySvg(parsePie(source), options: options)
            case DiagramKind.State => return renderStateBodySvg(parseStateDiagram(source), options: options)
            case _ => return renderFlowchartBodySvg(parseFlowchart(source), options: options)
        }
    }

    public func renderMarkitHtmlToStream(source: String, out: OutputStream,
        options!: MermaidHtmlOptions = MermaidHtmlOptions()): MermaidHtmlRenderResult {
        let result = renderMarkitHtml(source, options: options)
        out.write(result.html.toArray())
        out.flush()
        return result
    }

    private func resolvedOptions(context: MermaidSourceContext, options: MermaidRenderOptions): MermaidRenderOptions {
        let bound = options.withSourceContext(context)
        let messages = ArrayList<MermaidDiagnostic>()
        for (batch in [context.diagnostics, bound.outputMetadataDiagnostics(),
            mermaidThemeInputDiagnostics(bound, DiagramDetector.detectBody(context.body))[0]]) {
            for (message in batch) {
                var found = false
                for (previous in messages) {
                    let previousWarning = match (previous.severity) {
                        case MermaidDiagnosticSeverity.Warning => true;
                        case _ => false
                    }
                    let messageWarning = match (message.severity) {
                        case MermaidDiagnosticSeverity.Warning => true;
                        case _ => false
                    }
                    if (previous.code == message.code && previous.message == message.message &&
                        previous.span.startByte == message.span.startByte && previous.span.endByte == message
                        .span
                        .endByte && previousWarning == messageWarning) {
                        found = true
                        break
                    }
                }
                if (!found) {
                    messages.add(message)
                }
            }
        }
        return bound.withSourceContext(context.withDiagnostics(messages.toArray()))
    }
    private func decorate(result: MermaidRenderResult, context: MermaidSourceContext,
        options!: ?MermaidRenderOptions = None, metadataReady!: Bool = false): MermaidRenderResult {
        let outputContext = options.flatMap({value => value.sourceContext}).getOrDefault({=> context})
        let extra = options.map({value => mermaidThemeInputDiagnostics(value, result.kind)[1]}).getOrDefault({=> []})
        let input = ArrayList<String>()
        for (message in result.diagnostics) {
            input.add(message)
        }
        for (message in extra) {
            input.add(message)
        }
        if (let Some(value) <- options) {
            for (message in mermaidSvgMarkerWarnings(value, result.kind)) {
                input.add(message)
            }
        }
        let messages = outputContext.formattedDiagnostics(input.toArray())
        let supported = result.supported && !outputContext.hasErrors()
        let svg = if (!supported && (outputContext.config.suppressErrorRendering ?? false)) {
            ""
        } else if (supported && options.isSome() && !metadataReady && !writesSvgMetadata(result.kind)) {
            mermaidSvgMetadata(result.svg, options.getOrThrow())
        } else {
            result.svg
        }
        return MermaidRenderResult(svg, kind: result.kind, diagnostics: messages, supported: supported)
    }

    private func writesSvgMetadata(kind: DiagramKind): Bool {
        match (kind) {
            case DiagramKind.Gantt | DiagramKind.Pie | DiagramKind.Mindmap | DiagramKind.State | DiagramKind.Er |
                DiagramKind.Flowchart | DiagramKind.Sequence | DiagramKind.Class => true
            case DiagramKind.Sankey | DiagramKind.Treemap | DiagramKind.Radar | DiagramKind.Packet | DiagramKind.Usecase | DiagramKind.Agentflow | DiagramKind.Railroad | DiagramKind.Requirement | DiagramKind.TreeView | DiagramKind.Venn | DiagramKind.Ishikawa |
                DiagramKind.Architecture | DiagramKind.Block | DiagramKind.C4 | DiagramKind.GitGraph | DiagramKind.Timeline |
                DiagramKind.Journey | DiagramKind.XyChart | DiagramKind.Kanban | DiagramKind.QuadrantChart |
                DiagramKind.Eventmodeling | DiagramKind.Wardley | DiagramKind.Cynefin | DiagramKind.Info => true
            case _ => false
        }
    }
    private func unsupportedLabel(context: MermaidSourceContext, options: MermaidRenderOptions, kind: DiagramKind,
        code: String, message: String, span: MermaidSourceSpan, heading!: String = "Unsupported Mermaid label"): MermaidRenderResult {
        let diagnostics = ArrayList<MermaidDiagnostic>()
        var existing = false
        for (diagnostic in context.diagnostics) {
            diagnostics.add(diagnostic)
            if (diagnostic.code == code && diagnostic.span.startByte == span.startByte && diagnostic.span.endByte == span
                .endByte) {
                existing = true
            }
        }
        if (!existing) {
            diagnostics.add(MermaidDiagnostic(code, message, span, MermaidDiagnosticSeverity.Warning))
        }
        let svg = if (options.errorSvg && !(context.config.suppressErrorRendering ?? false)) {
            ErrorSvgWriter().write(heading, message, options)
        } else {
            ""
        }
        return MermaidRenderResult(svg, kind: kind,
            diagnostics: context.withDiagnostics(diagnostics.toArray()).formattedDiagnostics([]), supported: false)
    }
    private func parseFailure(context: MermaidSourceContext, options: MermaidRenderOptions,
        parserMessages!: Array<String> = [], includeWarnings!: Bool = true): MermaidRenderResult {
        let message = context.firstError(parserMessages)
        let svg = if (options.errorSvg && !(context.config.suppressErrorRendering ?? false)) {
            ErrorSvgWriter().write("Mermaid parse error", message, options)
        } else {
            ""
        }
        let messages = ArrayList<String>()
        for (diagnostic in context.formattedDiagnostics(parserMessages)) {
            if (includeWarnings || !diagnostic.startsWith("warning ")) {
                messages.add(diagnostic)
            }
        }
        return MermaidRenderResult(svg, kind: DiagramDetector.detectBody(context.body), diagnostics: messages.toArray(),
            supported: false)
    }
    private func exceptionSvg(source: String, options: MermaidRenderOptions, failure: Exception): MermaidRenderResult {
        let message = "error render.exception: " + failure.message
        let svg = if (options.errorSvg && !(options.config.suppressErrorRendering ?? false)) {
            ErrorSvgWriter().write("Mermaid render error", message, options)
        } else {
            ""
        }
        return MermaidRenderResult(svg, kind: DiagramKind.Unsupported, diagnostics: [message], supported: false)
    }

    public static func markitThemeCss(): String {
        return "html[data-theme=\"dark\"]{--mmd-bg:#1f2937;--mmd-fg:#f9fafb;--mmd-muted:#a1a1aa;--mmd-line:#d1d5db;--mmd-surface:#374151;--mmd-surface-alt:#263445;--mmd-border:#64748b;--mmd-accent:#93c5fd;--mmd-critical:#f87171;--mmd-fg-on-light:#1f1f1f;--mmd-fg-on-dark:#fff}"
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
}
