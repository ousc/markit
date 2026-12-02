package mermaid4cj.layout

import std.collection.{ArrayList, HashMap, HashSet}
import std.math.{abs, ceil, floor, sqrt}
import std.regex.Regex
import mermaid4cj.core.MermaidThemeValue
import mermaid4cj.core.{DefaultMermaidTextMeasurer, FlowDirection, FlowEdgeStyle, FlowNodeShape,
    DiagramKind, FlowchartDiagram, FlowNode, FlowSubgraph, FlowLabelKind, MermaidFontStyle, MermaidLabelLayout, MermaidLabelParser,
    MermaidLabelSyntax, MermaidLabelRun, MermaidParsedLabel,
    MermaidLabelProfile, MermaidLabelRole, MermaidMeasuredLabel, MermaidMeasuredLine, MermaidRenderOptions, MermaidTextMeasurer,
    MermaidStyleResolver, MermaidStyleElement, MermaidComputedStyle, mermaidDefaultTextMeasurer, mermaidArialMetrics, mermaidMeasuredLineAdvances, mermaidSafeHref,
    mermaidThemeRoot, TextRange}

protected func measureFlowchartLabel(text: String, font: MermaidFontStyle, role: MermaidLabelRole,
    markdown: Bool, width: ?Float64, measurer: MermaidTextMeasurer,
    html!: Bool = true, compactOptions!: ?MermaidRenderOptions = None): MermaidMeasuredLabel {
    let marked = text.size > 1 && text.startsWith("`") && text.endsWith("`")
    let raw = if (marked) { text[1..text.size - 1] } else { text }
    let source = if (compactOptions.isSome()) { raw.trimAscii() } else { raw }
    let selected = MermaidLabelProfile.forKind(DiagramKind.Flowchart, role: role, markdown: markdown || marked)
    let profile = if (html) { selected } else {
        MermaidLabelProfile(selected.syntax, html: false, backslashBreak: selected.backslashBreak)
    }
    let parsed = MermaidLabelParser.parse(source, profile, font: font)
    if (let Some(options) <- compactOptions) {
        let trimmed = flowchartTrimLabelLines(parsed)
        let (normalized, removedIcon) = if (html && source.contains(":fa-")) { flowchartWithoutInlineIcons(trimmed) }
            else { (trimmed, false) }
        if (removedIcon && normalized.plainText().isEmpty()) {
            // An unresolved icon still occupies the line where it was authored.
            let step = floor(font.size * 1.5 + 0.5)
            let blank = MermaidParsedLabel(normalized.source, [MermaidLabelRun(" ", font)], diagnostics: normalized.diagnostics)
            let baseline = step / 2.0 + font.size * 0.35
            return MermaidMeasuredLabel(blank, [MermaidMeasuredLine([], 0.0, baseline, baseline, step - baseline)],
                0.0, step, 0.0, false, false, None<String>)
        }
        let natural = mermaidMeasuredLabelGeometry(MermaidLabelLayout.measure(normalized, measurer: measurer),
            font.size, advanceOnly: true)
        if (let Some(limit) <- width && natural.width > limit) {
            if (removedIcon) {
                return mermaidMeasuredLabelGeometry(MermaidLabelLayout.measure(normalized, measurer: measurer,
                    availableWidth: limit), font.size, advanceOnly: true)
            }
            let resolver = MermaidStyleResolver(options, baseFont: font)
            let wrapped = MermaidLabelLayout.measureStyled(source, profile.withSemanticSpans(), MermaidStyleElement("text"),
                resolver, measurer: measurer, availableWidth: limit)
            return mermaidMeasuredLabelGeometry(wrapped, font.size, advanceOnly: true)
        }
        return natural
    }
    return MermaidLabelLayout.measure(parsed, measurer: measurer, availableWidth: width)
}

private let flowchartInlineIcon = Regex("fa[bklrs]?:fa-[A-Za-z0-9_-]+")
private let laneNeutralTags = Regex("(?i)</?(?:a|abbr|address|article|aside|audio|bdi|bdo|big|blockquote|body|button|caption|center|col|colgroup|data|dd|del|details|dialog|div|dl|dt|embed|fieldset|figcaption|figure|font|footer|form|h[1-6]|head|header|hr|html|iframe|img|input|label|legend|li|link|main|map|mark|meta|meter|nav|noscript|object|ol|optgroup|option|output|p|picture|pre|progress|q|rp|rt|ruby|s|script|section|select|small|source|span|strike|style|summary|table|tbody|td|template|textarea|tfoot|th|thead|time|title|tr|track|ul|video|wbr)(?:\\s[^<>]*)?/?>")

private func laneLabelSource(text: String): String {
    return if (text.contains("<")) { laneNeutralTags.replaceAll(text, "") } else { text }
}

// Inline icon aliases have no ink or width unless a host provides glyphs.
// This renderer has no glyph source, so it retains the surrounding styled text.
private func flowchartWithoutInlineIcons(label: MermaidParsedLabel): (MermaidParsedLabel, Bool) {
    let runs = ArrayList<MermaidLabelRun>()
    var changed = false
    for (run in label.runs) {
        let text = run.text
        if (run.font.monospace || !text.contains(":fa-")) {
            runs.add(run)
            continue
        }
        let visible = StringBuilder()
        var offset = 0
        for (item in flowchartInlineIcon.lazyFindAll(text)) {
            let span = item.matchPosition()
            let before = text[offset..span.start]
            visible.append(if (span.end == text.size) { before.trimAsciiEnd() } else { before })
            offset = span.end
            if (offset < text.size && text[offset] == b' ') { offset++ }
            changed = true
        }
        if (offset == 0) {
            runs.add(run)
        } else {
            visible.append(text[offset..])
            let value = visible.toString()
            if (!value.isEmpty()) { runs.add(flowchartLabelRunWithText(run, value)) }
        }
    }
    return if (changed) { (MermaidParsedLabel(label.source, runs.toArray(), diagnostics: label.diagnostics), true) }
        else { (label, false) }
}

// Trim each explicit line after the label lexer has recognized its breaks.
// This keeps literal HTML and code intact under the caller's label profile.
private func flowchartTrimLabelLines(label: MermaidParsedLabel): MermaidParsedLabel {
    if (!label.runs.iterator().any({run => run.text.contains("\n") || run.text.contains("\r")})) { return label }
    let out = ArrayList<MermaidLabelRun>()
    let line = ArrayList<MermaidLabelRun>()
    for (run in label.runs) {
        if (!run.text.contains("\n") && !run.text.contains("\r")) {
            line.add(run)
            continue
        }
        let parts = run.text.replace("\r\n", "\n").replace("\r", "\n").split("\n", removeEmpty: false)
        for (i in 0..parts.size) {
            if (!parts[i].isEmpty()) { line.add(flowchartLabelRunWithText(run, parts[i])) }
            if (i + 1 < parts.size) {
                appendFlowchartTrimmedLine(out, line)
                out.add(MermaidLabelRun("\n", run.font))
                line.clear()
            }
        }
    }
    appendFlowchartTrimmedLine(out, line)
    return MermaidParsedLabel(label.source, out.toArray(), diagnostics: label.diagnostics)
}

private func appendFlowchartTrimmedLine(out: ArrayList<MermaidLabelRun>, line: ArrayList<MermaidLabelRun>): Unit {
    var first = 0
    var last = line.size
    while (first < last && line[first].text.trimAscii().isEmpty()) { first++ }
    while (last > first && line[last - 1].text.trimAscii().isEmpty()) { last-- }
    for (i in first..last) {
        let run = line[i]
        var start = 0
        var end = run.text.size
        if (i == first) {
            while (start < end && run.text[start] <= b' ') { start++ }
        }
        if (i + 1 == last) {
            while (end > start && run.text[end - 1] <= b' ') { end-- }
        }
        out.add(if (start == 0 && end == run.text.size) { run } else {
            flowchartLabelRunWithText(run, run.text[start..end])
        })
    }
}

private func flowchartLabelRunWithText(run: MermaidLabelRun, text: String): MermaidLabelRun {
    return MermaidLabelRun(text, run.font, underline: run.underline, strike: run.strike, href: run.href, color: run.color)
}

protected func flowchartNodeClasses(diagram: FlowchartDiagram, node: FlowNode): String {
    let initial = node.className ?? ""
    let assigned = diagram.nodeClasses.get(node.id) ?? ""
    return "node default" + (if (initial.isEmpty()) { "" } else { " " + initial }) +
        (if (assigned.isEmpty()) { "" } else { " " + assigned })
}

protected func flowchartCylinderCap(width: Float64): Float64 {
    return min(12.0, max(6.0, width / 14.0))
}

protected func flowchartAssetDimension(value: ?Float64, fallback: Float64): Float64 {
    if (let Some(size) <- value && size > 0.0 && size <= 4000.0) { return size }
    return fallback
}

// The vertices are local to the measured node box. SVG and edge clipping
// both use them, so a change to a sloped side cannot desynchronize ports.
protected func flowSlopedOutline(shape: FlowNodeShape, width: Float64, height: Float64): Array<GraphPoint> {
    let slope = min(height / 4.0, width / 2.0)
    match (shape) {
        case FlowNodeShape.LeanRight =>
            [GraphPoint(slope, 0.0), GraphPoint(width, 0.0),
                GraphPoint(width - slope, height), GraphPoint(0.0, height)]
        case FlowNodeShape.LeanLeft =>
            [GraphPoint(0.0, 0.0), GraphPoint(width - slope, 0.0),
                GraphPoint(width, height), GraphPoint(slope, height)]
        case FlowNodeShape.Trapezoid =>
            [GraphPoint(slope, 0.0), GraphPoint(width - slope, 0.0),
                GraphPoint(width, height), GraphPoint(0.0, height)]
        case _ =>
            [GraphPoint(0.0, 0.0), GraphPoint(width, 0.0),
                GraphPoint(width - slope, height), GraphPoint(slope, height)]
    }
}

public class LayoutNode {
    public LayoutNode(public let id: String, public let x: Float64, public let y: Float64, public let width: Float64,
        public let height: Float64, public let label!: ?MermaidMeasuredLabel = None,
        public let labelFont!: ?MermaidFontStyle = None, public let sourceIndex!: Int64 = -1) {}
}

public class LayoutEdge {
    public LayoutEdge(
        public let source: String,
        public let target: String,
        public let x1: Float64,
        public let y1: Float64,
        public let x2: Float64,
        public let y2: Float64,
        public let points!: Array<AnchorPoint> = [],
        public let labelX!: ?Float64 = None,
        public let labelY!: ?Float64 = None,
        public let label!: ?MermaidMeasuredLabel = None,
        public let labelFont!: ?MermaidFontStyle = None,
        public let sourceIndex!: Int64 = -1,
        public let startSide!: Int64 = -1,
        public let endSide!: Int64 = -1,
        public let loopControls!: Array<AnchorPoint> = [],
        public let sideways!: ?Bool = None
    ) {}
}

private let flowLoopReach = 26.0

public class LayoutCluster {
    public LayoutCluster(public let id: String, public let title: TextRange, public let parentId: ?String,
        public let x: Float64, public let y: Float64, public let width: Float64, public let height: Float64,
        public let titleTop!: Float64 = 8.0, public let label!: ?MermaidMeasuredLabel = None,
        public let labelFont!: ?MermaidFontStyle = None, public let collapsed!: Bool = false) {}
}

public class AnchorPoint {
    public AnchorPoint(public let x: Float64, public let y: Float64) {}
}

public class FlowchartLayoutResult {
    public FlowchartLayoutResult(public let width: Float64, public let height: Float64,
        public let nodes: Array<LayoutNode>, public let edges: Array<LayoutEdge>,
        public let clusters!: Array<LayoutCluster> = [], public let xOffset!: Float64 = 0.0,
        public let yOffset!: Float64 = 0.0, public let titleTop!: Float64 = 0.0,
        public let titleLabel!: ?MermaidMeasuredLabel = None, public let laneHeader!: ?Float64 = None, public let laneHorizontal!: ?Bool = None) {}
}

public class FlowchartLayout {
    public FlowchartLayout(let textMeasurer!: MermaidTextMeasurer = DefaultMermaidTextMeasurer()) {}

    public func layout(diagram: FlowchartDiagram,
        options!: MermaidRenderOptions = MermaidRenderOptions()): FlowchartLayoutResult {
        let swimlane = diagram.header.map({header => header.keyword == "swimlane-beta"}) ?? false
        let layout = layoutCompound(diagram, options, swimlane)
        if (!swimlane) { return layout }
        let available = options.availableWidth ?? 0.0
        var tightInput: ?FlowchartLayoutResult = None
        func fitted(turned:Bool):FlowchartLayoutResult {
            let natural=layoutFlowchartLanes(diagram,layout,options,false,turned)
            if(available<=0.0 || natural.width<=available){return natural}
            if(tightInput.isNone()){tightInput=Some(layoutCompound(diagram,options,true,tight:true))}
            let compact=layoutFlowchartLanes(diagram,tightInput.getOrThrow(),options,true,turned)
            return if(compact.width<natural.width){compact}else{natural}
        }
        let normal=fitted(false)
        let settings=options.config.familySettings
        let turn=if(let Some(MermaidThemeValue.Flag(value))<-settings.get("swimlane.hostAutoDirection")){value}else{true}
        let breakpoint=if(let Some(MermaidThemeValue.Number(value))<-settings.get("swimlane.hostDirectionBreakpoint") && value>0.0){value}else{640.0}
        if(turn && available>0.0 && available<breakpoint && normal.width>available && (normal.laneHorizontal ?? false)){
            let down=fitted(true)
            if(down.width<normal.width){return down}
        }
        return normal
    }

    private func layoutCompound(diagram: FlowchartDiagram, options: MermaidRenderOptions, swimlane: Bool,tight!: Bool=false): FlowchartLayoutResult {
        let indexes = HashMap<String, Int64>()
        let parents = ArrayList<?Int64>()
        let visibleGroups = ArrayList<FlowSubgraph>()
        var hasCollapsed = false
        for (group in diagram.subgraphDefs) {
            if (group.facts.view == Some("collapsed")) { hasCollapsed = true }
        }
        for (group in diagram.subgraphDefs) {
            if (!hasCollapsed || diagram.isVisibleNode(group.id)) { visibleGroups.add(group) }
        }
        let groups = visibleGroups.size
        for (i in 0..groups) {
            indexes[visibleGroups[groups - 1 - i].id] = i
        }
        let visibleNodes = ArrayList<Int64>()
        var next = groups
        for (i in 0..diagram.nodes.size) {
            let id = diagram.nodes[i].id
            if (hasCollapsed && !diagram.isVisibleNode(id)) { continue }
            // A class or click on a lane creates a DB vertex for its existing group.
            // laneLayout ranks the group's children, so that alias has no node box.
            if (swimlane && (indexes.get(id) ?? groups) < groups) { continue }
            visibleNodes.add(i)
            if (!indexes.contains(id)) {
                indexes[id] = next
                next++
            }
        }
        for (i in 0..groups) {
            let group = visibleGroups[groups - 1 - i]
            parents.add(group.parentId.flatMap({id => indexes.get(id)}))
        }
        for (i in visibleNodes) {
            let node = diagram.nodes[i]
            if (indexes[node.id] >= groups) {
                parents.add(diagram.nodeParents.get(node.id).flatMap({id => indexes.get(id)}))
            }
        }

        let visibleEdges = ArrayList<(Int64, String, String)>()
        for (i in 0..diagram.edges.size) {
            let edge = diagram.edges[i]
            let endpoints = if (hasCollapsed) { diagram.visibleEdgeEndpoints(edge) } else { Some((edge.source, edge.target)) }
            if (let Some((source, target)) <- endpoints) { visibleEdges.add((i, source, target)) }
        }
        let crossed = HashSet<Int64>()
        for ((_, sourceId, targetId) in visibleEdges) {
            // Only edges through a group boundary inherit the outer direction.
            let source = flowAncestors(parents, indexes[sourceId])
            let target = flowAncestors(parents, indexes[targetId])
            for (group in source) {
                if (!target.contains(group)) { crossed.add(group) }
            }
            for (group in target) {
                if (!source.contains(group)) { crossed.add(group) }
            }
        }
        let config = options.config
        let useMeasuredGeometry = options.cssVariables && (config.flowchart.useMaxWidth ?? true) &&
            config.themeCSS.isNone() && (config.flowchart.look ?? config.look ?? "classic") == "classic"
        let labelMeasurer = if (swimlane && useMeasuredGeometry) {
            mermaidArialMetrics(textMeasurer)
        } else if (useMeasuredGeometry) {
            mermaidDefaultTextMeasurer(textMeasurer, extendedArial: true)
        } else { textMeasurer }
        let font = MermaidFontStyle(family: config.fontFamily ?? "Arial", size: config.fontSize ?? 16.0)
        let wrapLimit = if (useMeasuredGeometry && !options.isConfigExplicit("flowchart.wrappingWidth")) {
            200.0
        } else { config.flowchart.wrappingWidth ?? 200.0 }
        let wrap=if(tight){min(100.0,wrapLimit)}else{wrapLimit}
        let labelOptions = if (useMeasuredGeometry) { Some(options) } else { None<MermaidRenderOptions> }
        let htmlLabels = config.flowchart.htmlLabels ?? config.htmlLabels ?? true
        let minNodeWidth = if (options.isConfigExplicit("flowchart.minNodeWidth")) {
            config.flowchart.minNodeWidth ?? 0.0
        } else { 0.0 }
        let canvasPadding = if (options.isConfigExplicit("flowchart.diagramPadding")) {
            Float64(config.flowchart.diagramPadding ?? 8)
        } else { 8.0 }
        let nodePaddingDelta = if (options.isConfigExplicit("flowchart.padding")) {
            2.0 * ((config.flowchart.padding ?? 15.0) - 15.0)
        } else { 0.0 }
        let compactShapeSizing = useMeasuredGeometry && !options.isConfigExplicit("flowchart.padding") &&
            !options.isConfigExplicit("flowchart.minNodeWidth")
        let diagramTitleTop = if (options.isConfigExplicit("flowchart.titleTopMargin")) {
            Float64(config.flowchart.titleTopMargin ?? 0)
        } else { canvasPadding }
        let configuredWidth = if (options.isConfigExplicit("flowchart.useWidth")) {
            config.flowchart.useWidth.flatMap({width => if (width > 0.0) { Some(width) } else { None<Float64> }})
        } else { None<Float64> }
        let availableWidth: ?Float64 = if (options.availableWidth.isSome()) {
            options.availableWidth
        } else { configuredWidth }
        let titleMargins = config.flowchart.subGraphTitleMargin
        let titleTop = if (options.isConfigExplicit("flowchart.subGraphTitleMargin.top")) {
            max(0.0, Float64(titleMargins.top ?? 0))
        } else { 0.0 }
        let titleBottom = if (options.isConfigExplicit("flowchart.subGraphTitleMargin.bottom")) {
            max(0.0, Float64(titleMargins.bottom ?? 0))
        } else { 0.0 }
        let inheritedDirection: ?FlowDirection = if (options.isConfigExplicit("flowchart.inheritDir") &&
            (config.flowchart.inheritDir ?? false)) { Some(diagram.direction) } else { None }
        let groupDirections = Array<?FlowDirection>(groups, {
            i =>
                if (swimlane || crossed.contains(i)) { return None }
                let declared = visibleGroups[groups - 1 - i].dir
                return if (declared.isSome()) { declared } else { inheritedDirection }
        })
        let configuredFont: ?MermaidFontStyle = if (options.isConfigExplicit("fontFamily") ||
            options.isConfigExplicit("fontSize")) { Some(font) } else { None }
        let hasAuthoredFonts = config.themeCSS.isSome() || !diagram.classStyles.isEmpty() || !diagram.nodeStyles.isEmpty()
        let resolver: ?MermaidStyleResolver = if (hasAuthoredFonts) {
            Some(MermaidStyleResolver(options, baseFont: font))
        } else { None }
        let rootStyle = resolver.map({_ => mermaidThemeRoot(options, DiagramKind.Flowchart)})
        let layers = resolver.map({_ =>
            let svg = MermaidStyleElement("svg", id: options.idPrefix,
                classes: (options.classPrefix + " mermaid4cj-flowchart").split(" ", removeEmpty: true))
            let root = MermaidStyleElement("g", classes: ["root"], parent: svg)
            (MermaidStyleElement("g", classes: ["clusters", options.classPrefix + "-subgraphs"], parent: root),
                MermaidStyleElement("g", classes: ["nodes"], parent: root),
                MermaidStyleElement("g", classes: ["edgeLabels"], parent: root))
        })
        let labels = Array<?MermaidMeasuredLabel>(next, repeat: None<MermaidMeasuredLabel>)
        let fonts = Array<?MermaidFontStyle>(next, repeat: None<MermaidFontStyle>)
        let nodes = ArrayList<GraphNode>()
        let shapes = Array<?FlowNodeShape>(next, repeat: None<FlowNodeShape>)
        let themeFont = mermaidThemeRoot(options, DiagramKind.Flowchart).font
        let alignedGroups = options.cssVariables && (config.flowchart.useMaxWidth ?? true) &&
            config.themeCSS.isNone() && (config.flowchart.look ?? config.look ?? "classic") == "classic" &&
            themeFont.weight == 400 && !themeFont.italic && themeFont.letterSpacing == 0.0
        let authoredGroupMargins = options.isConfigExplicit("flowchart.subGraphTitleMargin.top") ||
            options.isConfigExplicit("flowchart.subGraphTitleMargin.bottom")
        for (i in 0..groups) {
            let group = visibleGroups[groups - 1 - i]
            let title = group.facts.titleText ?? diagram.source[group.title.start..group.title.end]
            let direction = groupDirections[i].map({value => compoundDirection(value)})
            let markdown = if (let FlowLabelKind.Markdown <- group.facts.labelKind) { true } else { false }
            let authoredFont = resolver.map({value =>
                let attrs = HashMap<String, String>()
                attrs["data-id"] = group.id
                let parent = MermaidStyleElement("g", id: options.idPrefix + "-" + group.id,
                    classes: ["cluster"], attributes: attrs, parent: layers.map({value => value[0]}))
                let inherited = value.resolve(parent, inherited: rootStyle)
                value.resolve(MermaidStyleElement("text", classes: ["cluster-label"], parent: parent),
                    inherited: inherited).font
            })
            let label = measureFlowchartLabel(if(swimlane){laneLabelSource(title)}else{title}, authoredFont ?? font, MermaidLabelRole.Title, markdown,
                if(tight){Some(max(80.0,((options.availableWidth ?? 4000.0)-16.0)/2.0))}else{None<Float64>}, labelMeasurer, html: htmlLabels, compactOptions: labelOptions)
            labels[i] = Some(label)
            fonts[i] = if (authoredFont.isSome()) { authoredFont } else { configuredFont }
            if (group.facts.view == Some("collapsed")) {
                nodes.add(GraphNode(label.width + 44.0, label.height + 32.0, parent: parents[i]))
            } else {
                let lineSize = (authoredFont ?? font).size
                let alignedHeight = if (label.lines.isEmpty()) { 0.0 } else {
                    floor(lineSize * (if (label.lines.size > 1) { 1.3 } else { 1.5 }) + 0.5) * Float64(label.lines.size)
                }
                let header = if (title.isEmpty()) { 0.0 }
                    else if (alignedGroups && !authoredGroupMargins) { max(0.0, alignedHeight - 4.0) }
                    else { titleTop + label.height + titleBottom }
                nodes.add(GraphNode(0.0, 0.0, parent: parents[i], container: true, localDirection: direction,
                    headerWidth: if (alignedGroups) { mermaidLabelAdvanceWidth(label) } else { label.width },
                    headerHeight: header, padding: 20.0, algorithm: group.facts.algorithm))
            }
        }
        for (i in visibleNodes) {
            let node = diagram.nodes[i]
            let index = indexes[node.id]
            if (index >= groups) {
                let markdown = if (let FlowLabelKind.Markdown <- node.facts.labelKind) { true } else { false }
                let limit: ?Float64 = if ((useMeasuredGeometry || markdown) && wrap > 0.0) { Some(wrap) } else { None }
                let authoredFont = resolver.map({value =>
                    flowchartLabelFont(diagram, node, i, options.idPrefix, layers.map({value => value[1]}), rootStyle, value)
                })
                let text = node.labelText ?? diagram.source[node.label.start..node.label.end]
                let measured = measureFlowchartLabel(if(swimlane){laneLabelSource(text)}else{text},
                    authoredFont ?? font, MermaidLabelRole.Node, markdown, limit, labelMeasurer, html: htmlLabels,
                    compactOptions: labelOptions)
                let label=if(swimlane && useMeasuredGeometry){mermaidMeasuredLineAdvances(measured,labelMeasurer)}else{measured}
                labels[index] = Some(label)
                fonts[index] = if (authoredFont.isSome()) { authoredFont } else { configuredFont }
                let labelWidth = if (options.cssVariables) { mermaidLabelAdvanceWidth(label) } else { label.width }
                let compactSize: ?(Float64, Float64) = if (useMeasuredGeometry &&
                    (node.facts.image.isSome() || node.facts.icon.isSome())) {
                    let fallback = if (node.facts.image.isSome()) { 80.0 } else { 48.0 }
                    let width = flowchartAssetDimension(node.facts.assetWidth, fallback)
                    let height = flowchartAssetDimension(node.facts.assetHeight, fallback)
                    let labelRoom = if (label.height > 0.0) { label.height + 6.0 } else { 0.0 }
                    Some((max(minNodeWidth, max(width, labelWidth + 8.0)), height + labelRoom))
                } else if (compactShapeSizing) {
                    flowchartCompactShapeSize(node.shape, labelWidth, label.height)
                } else { None }
                let (boxWidth, boxHeight) = if (let Some(size) <- compactSize) { size } else {
                    let extra = if (flowchartUsesNodePadding(node.shape)) { nodePaddingDelta } else { 0.0 }
                    let lines = max(1, label.lines.size)
                    let budget = if (useMeasuredGeometry && lines > 1) { label.height } else { Float64(lines) * 24.0 }
                    let width = if (let FlowNodeShape.Anchor <- node.shape) { 2.0 } else {
                        max(minNodeWidth, nodeWidth(node.shape, labelWidth, labelHeight: budget) + extra)
                    }
                    let fontOverflow = if (flowchartUsesNodePadding(node.shape) && label.height > budget &&
                        label.parsed.runs.iterator().any({run => run.font.size * run.font.lineHeight > 24.0})) {
                        label.height - budget
                    } else { 0.0 }
                    let height = if (let FlowNodeShape.Diamond <- node.shape) {
                        let fitted = (labelWidth + 16.0) / 1.6 + budget + 8.0
                        (if (lines > 1) { max(fitted, budget + 48.0) } else { fitted }) + extra + fontOverflow
                    } else {
                        nodeHeight(node.shape, budget) + extra + fontOverflow
                    }
                    let measuredWidth = if (extra < 0.0) { max(width, label.width) } else { width }
                    let measuredHeight = if (extra < 0.0) { max(height, label.height) } else { height }
                    match (node.shape) {
                        case FlowNodeShape.Circle | FlowNodeShape.DoubleCircle | FlowNodeShape.SmallCircle |
                            FlowNodeShape.FramedCircle | FlowNodeShape.FilledCircle | FlowNodeShape.CrossedCircle |
                            FlowNodeShape.Anchor =>
                            let diameter = max(measuredWidth, measuredHeight)
                            (diameter, diameter)
                        case _ => (measuredWidth, measuredHeight)
                    }
                }
                shapes[index] = Some(node.shape)
                let direction = flowNodeDirection(parents, groupDirections, index, diagram.direction)
                let sideways = if (let FlowDirection.LR | FlowDirection.RL <- direction) { true } else { false }
                let outline = if (useMeasuredGeometry) { GraphOutline.Rectangle } else {
                    flowGraphOutline(node.shape, boxWidth, boxHeight)
                }
                let span: ?Float64 = if (useMeasuredGeometry) {
                    Some(if (node.facts.image.isSome() || node.facts.icon.isSome()) { 0.0 } else {
                        flowShapeSpan(node.shape, boxWidth, boxHeight, sideways)
                    })
                } else { match (node.shape) {
                    case FlowNodeShape.Rectangle | FlowNodeShape.Rounded | FlowNodeShape.Subroutine =>
                        let across = if (sideways) { boxHeight } else { boxWidth }
                        Some(max(0.0, across - 24.0))
                    case _ => None
                } }
                nodes.add(GraphNode(boxWidth, boxHeight, parent: parents[index], outline: outline, sideSpan: span))
            }
        }
        let defaultEdgeFont = MermaidFontStyle(family: font.family, size: floor(font.size * 0.875 + 0.5))
        let edgeFont = if (useMeasuredGeometry) { defaultEdgeFont } else {
            resolver.map({value =>
                value.resolve(MermaidStyleElement("text", classes: ["edgeLabel"], parent: layers.map({value => value[2]})),
                    inherited: rootStyle).font
            }) ?? defaultEdgeFont
        }
        let edgeLabels = Array<?MermaidMeasuredLabel>(visibleEdges.size, {
            i =>
                let edge = diagram.edges[visibleEdges[i][0]]
                edge.label.flatMap({range =>
                    if (range.isEmpty()) { None<MermaidMeasuredLabel> } else {
                        let markdown = if (let FlowLabelKind.Markdown <- edge.facts.labelKind) { true } else { false }
                        let text = if (edge.facts.text.isEmpty()) { diagram.source[range.start..range.end] } else { edge.facts.text }
                        let label = measureFlowchartLabel(if(swimlane){laneLabelSource(text)}else{text}, edgeFont, MermaidLabelRole.Edge, markdown,
                            wrap, labelMeasurer, html: htmlLabels, compactOptions: labelOptions)
                        Some(if(swimlane && useMeasuredGeometry){mermaidMeasuredLineAdvances(label,labelMeasurer)}else{label})
                    }
                })
        })
        let drawNodes = nodes.toArray()
        let loopReserve = Array<Float64>(drawNodes.size, repeat: 0.0)
        let loopIndex = Array<Int64>(visibleEdges.size, repeat: -1)
        let authoredSideways = Array<Bool>(drawNodes.size, {
            i => if (let FlowDirection.LR | FlowDirection.RL <- flowNodeDirection(parents, groupDirections, i, diagram.direction)) {
                true
            } else { false }
        })
        let layoutAlgorithm = config.flowchart.layout ?? config.layout ?? "dagre"
        let canTurnCompound = useMeasuredGeometry && layoutAlgorithm == "dagre" && groups > 0 &&
            (availableWidth ?? 640.0) < 640.0 && graphHorizontal(compoundDirection(diagram.direction))
        let turnedSideways: Array<Bool> = if (canTurnCompound) {
            Array<Bool>(drawNodes.size, {i =>
                graphHorizontal(compoundDirection(flowNodeDirection(parents, groupDirections, i, FlowDirection.TB)))
            })
        } else { [] }
        let turnedReserve = Array<Float64>(turnedSideways.size, repeat: 0.0)
        let loopsSeen = Array<Int64>(drawNodes.size, repeat: 0)
        let parallelPairs = HashSet<Int64>()
        var parallelPorts = false
        if (useMeasuredGeometry) {
            for (i in 0..visibleEdges.size) {
                let (sourceIndex, source, target) = visibleEdges[i]
                let owner = indexes[source]
                if (source != target) {
                    let pair = owner * drawNodes.size + indexes[target]
                    if (parallelPairs.contains(pair)) { parallelPorts = true }
                    parallelPairs.add(pair)
                    continue
                }
                if (drawNodes[owner].container) { continue }
                loopReserve[owner] += flowLoopReserve(edgeLabels[i], authoredSideways[owner])
                if (canTurnCompound) {
                    turnedReserve[owner] += flowLoopReserve(edgeLabels[i], turnedSideways[owner])
                }
                if (let FlowEdgeStyle.Invisible <- diagram.edges[sourceIndex].style) { continue }
                loopIndex[i] = loopsSeen[owner]
                loopsSeen[owner]++
            }
        }
        let rankNodes = Array<GraphNode>(drawNodes.size, {i =>
            flowReserveNode(drawNodes[i], authoredSideways[i], loopReserve[i], drawNodes[i].sideSpan)
        })
        let turnedNodes: ?Array<GraphNode> = if (canTurnCompound) {
            let updated = rankNodes.clone()
            for (sourceIndex in visibleNodes) {
                let model = diagram.nodes[sourceIndex]
                let i = indexes[model.id]
                if (i < groups || authoredSideways[i] == turnedSideways[i]) { continue }
                let node = drawNodes[i]
                let span = if (model.facts.image.isSome() || model.facts.icon.isSome()) { 0.0 } else {
                    flowShapeSpan(model.shape, node.width, node.height, turnedSideways[i])
                }
                updated[i] = flowReserveNode(node, turnedSideways[i], turnedReserve[i], Some(span))
            }
            Some(updated)
        } else { None }
        let wideFanTracks = useMeasuredGeometry && layoutAlgorithm == "dagre" &&
            !options.isConfigExplicit("flowchart.rankSpacing") && !options.isConfigExplicit("flowchart.nodeSpacing") &&
            (diagram.defaultCurve ?? config.flowchart.curve ?? "basis") == "basis" &&
            visibleEdges.iterator().all({edge => (diagram.edges[edge[0]].facts.curve ?? "basis") == "basis"})
        // the renderer reserves the ordinary arrowhead at a label-only rank so the label
        // stays centered in the visible route between the neighboring bands.
        let labelHeadRoom = if (useMeasuredGeometry && (layoutAlgorithm == "dagre" || layoutAlgorithm == "elk")) {
            7.0
        } else { 0.0 }
        let edges = Array<GraphEdge>(visibleEdges.size, {
            i =>
                let (sourceIndex, source, target) = visibleEdges[i]
                let edge = diagram.edges[sourceIndex]
                let label = edgeLabels[i]
                GraphEdge(indexes[source], indexes[target], labelWidth: label.map({value => value.width + 12.0}) ?? 0.0,
                    labelHeight: label.map({value => value.height + 4.0}) ?? 0.0, minRankLength: edge.length,
                    targetClearance: if (label.isSome() && source != target) { labelHeadRoom } else { 0.0 })
        })
        let directCompoundEntries = Array<Bool>(groups, repeat: false)
        if (useMeasuredGeometry && layoutAlgorithm == "dagre") {
            for (edge in edges) {
                if (edge.target < groups && edge.source != edge.target && parents[edge.target].isSome() &&
                    parents[edge.source] == parents[edge.target]) {
                    directCompoundEntries[edge.target] = true
                }
            }
        }
        let layout = graphLayoutReserved(rankNodes, edges, GraphLayoutOptions(
            direction: compoundDirection(diagram.direction), layout: layoutAlgorithm,
            nodeSpacing: if (options.isConfigExplicit("flowchart.nodeSpacing")) {
                Float64(config.flowchart.nodeSpacing ?? 40)
            } else { 40.0 },
            rankSpacing: if (options.isConfigExplicit("flowchart.rankSpacing")) {
                Float64(config.flowchart.rankSpacing ?? 48)
            } else { 48.0 },
            edgeSpacing: 16.0, padding: canvasPadding, availableWidth: availableWidth, compoundPortSpacing: 20.0,
            orderedRelationPorts: parallelPorts, spreadSidePortsFirst: useMeasuredGeometry,
            orderContainersByMembers: useMeasuredGeometry && layoutAlgorithm == "dagre", wideFanTracks: wideFanTracks),
            [], turnedNodes: turnedNodes, selfLoopsAlreadyMeasured: useMeasuredGeometry && layoutAlgorithm == "elk")
        if (layout.nodes.size != nodes.size || layout.routes.size != edges.size) {
            throw IllegalArgumentException("Unable to lay out flowchart")
        }
        let turned = canTurnCompound && !graphHorizontal(layout.effectiveDirection)
        let flowSideways = if (turned) { turnedSideways } else { authoredSideways }
        let reserves = if (turned) { turnedReserve } else { loopReserve }
        let placed = Array<LayoutNode>(visibleNodes.size, {
            i =>
                let sourceIndex = visibleNodes[i]
                let node = diagram.nodes[sourceIndex]
                let index = indexes[node.id]
                let box = flowVisualBox(layout.nodes[index], drawNodes[index], reserves[index])
                LayoutNode(node.id, box.x, box.y, box.width, box.height, label: labels[index], labelFont: fonts[index],
                    sourceIndex: sourceIndex)
        })
        let clusters = Array<LayoutCluster>(groups, {
            i =>
                let group = visibleGroups[i]
                let index = indexes[group.id]
                let box = layout.nodes[index]
                LayoutCluster(group.id, group.title, group.parentId, box.x, box.y, box.width, box.height,
                    titleTop: 8.0 + titleTop, label: labels[index], labelFont: fonts[index],
                    collapsed: group.facts.view == Some("collapsed"))
        })
        let routes = Array<LayoutEdge>(edges.size, {
            i =>
                let (sourceIndex, source, target) = visibleEdges[i]
                let route = layout.routes[i]
                let endpoints = edges[i]
                let from = endpoints.source
                let to = endpoints.target
                let sideways = flowSideways[from]
                if (loopIndex[i] >= 0) {
                    let box = flowVisualBox(layout.nodes[from], drawNodes[from], reserves[from])
                    let (anchors, center) = flowLoopAnchors(box, loopIndex[i], sideways, if(sideways){edges[i].labelHeight}else{edges[i].labelWidth})
                    return LayoutEdge(source, target, anchors[0].x, anchors[0].y, anchors[3].x, anchors[3].y,
                        points: [anchors[0], anchors[3]], labelX: Some(center.x), labelY: Some(center.y),
                        label: edgeLabels[i], labelFont: edgeFont, sourceIndex: sourceIndex,
                        loopControls: [anchors[1], anchors[2]], sideways: Some(sideways))
                }
                let startSide = flowPortSide(route.points[0], layout.nodes[from])
                let endSide = flowPortSide(route.points[route.points.size - 1], layout.nodes[to])
                let points = Array<AnchorPoint>(route.points.size, {
                    j =>
                        let point = route.points[j]
                        let owner: ?Int64 = if (j == 0) { Some(endpoints.source) } else if (j == route.points.size - 1) {
                            Some(endpoints.target)
                        } else { None }
                        if (let Some(index) <- owner) {
                            if (let Some(shape) <- shapes[index]) {
                                let box = flowVisualBox(layout.nodes[index], drawNodes[index], reserves[index])
                                return flowInsetAtSide(point, layout.nodes[index], shape, box, useMeasuredGeometry)
                            }
                        }
                        AnchorPoint(point.x, point.y)
                })
                let first = points[0]
                let last = points[points.size - 1]
                let routeSideways: ?Bool = if (parents[from] == parents[to]) { Some(sideways) } else if (
                    useMeasuredGeometry && layoutAlgorithm == "dagre" && !route.feedback &&
                    flowUsesHorizontalCompoundEntry(parents, groupDirections, directCompoundEntries, from, to)) {
                    Some(true)
                } else if (turned) {
                    Some(graphHorizontal(layout.effectiveDirection))
                } else { None }
                LayoutEdge(source, target, first.x, first.y, last.x, last.y, points: points,
                    labelX: route.labelCenter.map({point => point.x}), labelY: route.labelCenter.map({point => point.y}),
                    label: edgeLabels[i], labelFont: edgeFont,
                    sourceIndex: sourceIndex, startSide: startSide, endSide: endSide,
                    sideways: routeSideways)
        })
        let title = options.title.flatMap({title =>
            if (title.isEmpty()) { None<MermaidMeasuredLabel> } else {
                let titleFont = MermaidFontStyle(family: font.family, size: font.size, weight: 700)
                let limit = availableWidth.map({width => max(1.0, width - 2.0 * canvasPadding)})
                let parsed = MermaidLabelParser.parse(title, MermaidLabelProfile(MermaidLabelSyntax.Literal),
                    font: titleFont)
                let label = if(swimlane){
                    measureFlowchartLabel(laneLabelSource(title),titleFont,MermaidLabelRole.Title,false,
                        if(tight){limit}else{Some(4000.0)},labelMeasurer,compactOptions:labelOptions)
                }else{MermaidLabelLayout.measure(parsed, measurer: labelMeasurer, availableWidth: limit)}
                Some(if (!swimlane && useMeasuredGeometry && !options.isConfigExplicit("flowchart.titleTopMargin")) {
                    mermaidMeasuredLabelGeometry(label, titleFont.size)
                } else { label })
            }
        })
        let titleWidth = title.map({label => label.width + 2.0 * canvasPadding}) ?? 0.0
        let titleHeight = title.map({label => diagramTitleTop + label.height + 4.0}) ?? 0.0
        let naturalWidth = ceil(layout.bounds.width)
        let width = ceil(max(layout.bounds.width, max(configuredWidth ?? 0.0, titleWidth)))
        return FlowchartLayoutResult(width, ceil(layout.bounds.height + titleHeight), placed, routes,
            clusters: clusters, xOffset: (width - naturalWidth) / 2.0, yOffset: titleHeight,
            titleTop: diagramTitleTop, titleLabel: title)
    }

    private func flowchartLabelFont(diagram: FlowchartDiagram, node: FlowNode, index: Int64, idPrefix: String,
        layer: ?MermaidStyleElement, rootStyle: ?MermaidComputedStyle, resolver: MermaidStyleResolver): MermaidFontStyle {
        let classes = flowchartNodeClasses(diagram, node).split(" ", removeEmpty: true)
        let attributes = HashMap<String, String>()
        attributes["data-id"] = node.id
        let parent = MermaidStyleElement("g", id: idPrefix + "-flowchart-" + node.id + "-" + index.toString(),
            classes: classes, attributes: attributes, parent: layer)
        let declarations = ArrayList<String>()
        for (name in classes) {
            if (let Some(style) <- diagram.classStyles.get(name)) {
                for (value in style.effectiveDeclarations()) { declarations.add(value) }
                for (value in style.textDeclarations) { declarations.add(value) }
            }
        }
        if (let Some(style) <- diagram.nodeStyles.get(node.id)) {
            for (value in style.effectiveDeclarations()) { declarations.add(value) }
            for (value in style.textDeclarations) { declarations.add(value) }
        }
        let inherited = resolver.resolve(parent, inherited: rootStyle,
            inlineStyle: String.join(declarations.toArray(), delimiter: ";"))
        let textParent = if (let Some(href) <- node.facts.link.flatMap({value => mermaidSafeHref(value)})) {
            let link = HashMap<String, String>()
            link["href"] = href
            MermaidStyleElement("a", attributes: link, parent: parent)
        } else { parent }
        return resolver.resolve(MermaidStyleElement("text", classes: ["nodeLabel"], parent: textParent),
            inherited: inherited).font
    }

    private func flowLoopReserve(label: ?MermaidMeasuredLabel, sideways: Bool): Float64 {
        let content = label.map({value => if (sideways) { value.height + 8.0 } else { value.width + 12.0 }}) ?? 0.0
        return 2.0 * (flowLoopReach + content)
    }

    private func flowReserveNode(node: GraphNode, sideways: Bool, extra: Float64, span: ?Float64): GraphNode {
        if (extra == 0.0 && span == node.sideSpan) { return node }
        let width = node.width + (if (sideways) { 0.0 } else { extra })
        let height = node.height + (if (sideways) { extra } else { 0.0 })
        return GraphNode(width, height, parent: node.parent, outline: GraphOutline.Rectangle, sideSpan: span)
    }

    private func flowVisualBox(box: GraphNodeBox, node: GraphNode, reserved: Float64): GraphNodeBox {
        if (reserved == 0.0) { return box }
        return GraphNodeBox(box.x + (box.width - node.width) / 2.0, box.y + (box.height - node.height) / 2.0,
            node.width, node.height)
    }

    internal static func flowLoopAnchors(box: GraphNodeBox, ordinal: Int64, sideways: Bool,
        labelExtent: Float64): (Array<AnchorPoint>, AnchorPoint) {
        let x = box.x + box.width / 2.0
        let y = box.y + box.height / 2.0
        let half = (if (sideways) { box.width } else { box.height }) / 2.0
        let spread = min(half - 4.0, 8.0 + Float64(ordinal) * 6.0)
        let reach = flowLoopReach + Float64(ordinal) * 8.0
        let at = {out: Float64, along: Float64 =>
            if (sideways) { AnchorPoint(x + along, y + box.height / 2.0 + out) }
            else { AnchorPoint(x + box.width / 2.0 + out, y + along) }
        }
        return ([at(0.0, -spread), at(reach, -2.0 * spread), at(reach, 2.0 * spread), at(0.0, spread)],
            at(reach + 4.0 + labelExtent / 2.0, 0.0))
    }

    private func flowPortSide(point: GraphPoint, box: GraphNodeBox): Int64 {
        let dx = point.x - (box.x + box.width / 2.0)
        let dy = point.y - (box.y + box.height / 2.0)
        if (abs(abs(dy) - box.height / 2.0) < 0.5) { return if (dy < 0.0) { 0 } else { 2 } }
        if (abs(abs(dx) - box.width / 2.0) < 0.5) { return if (dx < 0.0) { 3 } else { 1 } }
        return -1
    }

    private func flowShapeSpan(shape: FlowNodeShape, width: Float64, height: Float64, sideways: Bool): Float64 {
        let across = if (sideways) { height } else { width }
        let span = match (shape) {
            case FlowNodeShape.Rectangle | FlowNodeShape.Rounded | FlowNodeShape.Subroutine | FlowNodeShape.Text |
                FlowNodeShape.Card | FlowNodeShape.ShadedProcess | FlowNodeShape.DividedProcess | FlowNodeShape.WindowPane |
                FlowNodeShape.NotchedPentagon | FlowNodeShape.Datastore | FlowNodeShape.Console |
                FlowNodeShape.Browser | FlowNodeShape.TaggedProcess => across - 24.0
            case FlowNodeShape.Stadium => if (sideways) { height * 0.6 } else { width - height }
            case FlowNodeShape.Circle | FlowNodeShape.DoubleCircle | FlowNodeShape.Ellipse | FlowNodeShape.Diamond |
                FlowNodeShape.Choice | FlowNodeShape.SmallCircle | FlowNodeShape.FilledCircle |
                FlowNodeShape.FramedCircle | FlowNodeShape.CrossedCircle => across * 0.6
            case FlowNodeShape.Cylinder => if (sideways) { height - 36.0 } else { width * 0.6 }
            case FlowNodeShape.LinedCylinder => if (sideways) { height - 44.0 } else { width * 0.6 }
            case FlowNodeShape.Hexagon => if (sideways) { height / 2.0 } else { width - height / 2.0 - 12.0 }
            case FlowNodeShape.Odd => if (sideways) { 0.0 } else { width - 24.0 }
            case FlowNodeShape.LeanLeft | FlowNodeShape.LeanRight | FlowNodeShape.Trapezoid |
                FlowNodeShape.InvTrapezoid => if (sideways) { 0.0 } else { width - height / 2.0 - 24.0 }
            case FlowNodeShape.Fork => across - 8.0
            case FlowNodeShape.MultiProcess => across - 32.0
            case _ => 0.0
        }
        return max(0.0, span)
    }

    // Retain the route's tangent coordinate while moving a port towards the painted outline.
    private func flowInsetAtSide(point: GraphPoint, reserved: GraphNodeBox, shape: FlowNodeShape,
        box: GraphNodeBox, useMeasuredGeometry: Bool): AnchorPoint {
        let side = flowPortSide(point, reserved)
        if (side < 0) { return AnchorPoint(point.x, point.y) }
        let vertical = side == 0 || side == 2
        let horizontal = !vertical
        let dx = point.x - (box.x + box.width / 2.0)
        let dy = point.y - (box.y + box.height / 2.0)
        let inset = match (shape) {
            case FlowNodeShape.Stadium =>
                if (horizontal) { flowShapeBulge(dy, box.height / 2.0, box.height / 2.0) } else { 0.0 }
            case FlowNodeShape.Cylinder | FlowNodeShape.LinedCylinder =>
                if (vertical) { flowShapeBulge(dx, box.width / 2.0, flowchartCylinderCap(box.width)) } else { 0.0 }
            case FlowNodeShape.Datastore =>
                if (vertical && !useMeasuredGeometry) {
                    flowShapeBulge(dx, box.width / 2.0, min(12.0, max(6.0, box.width / 14.0)))
                } else { 0.0 }
            case FlowNodeShape.Circle | FlowNodeShape.DoubleCircle | FlowNodeShape.Ellipse | FlowNodeShape.SmallCircle |
                FlowNodeShape.FramedCircle | FlowNodeShape.FilledCircle | FlowNodeShape.CrossedCircle =>
                if (!useMeasuredGeometry) { 0.0 } else if (vertical) {
                    flowShapeBulge(dx, box.width / 2.0, box.height / 2.0)
                } else { flowShapeBulge(dy, box.height / 2.0, box.width / 2.0) }
            case FlowNodeShape.Diamond | FlowNodeShape.Choice =>
                if (!useMeasuredGeometry) { 0.0 } else if (vertical) {
                    abs(dx) * box.height / box.width
                } else { abs(dy) * box.width / box.height }
            case FlowNodeShape.Hexagon => if (useMeasuredGeometry && horizontal) { abs(dy) / 2.0 } else { 0.0 }
            case FlowNodeShape.Odd => if (useMeasuredGeometry && side == 3) { box.height / 4.0 } else { 0.0 }
            case FlowNodeShape.LeanLeft | FlowNodeShape.LeanRight | FlowNodeShape.Trapezoid |
                FlowNodeShape.InvTrapezoid => if (useMeasuredGeometry && horizontal) { box.height / 8.0 } else { 0.0 }
            case FlowNodeShape.Triangle | FlowNodeShape.FlippedTriangle =>
                if (useMeasuredGeometry && horizontal) { box.width / 4.0 } else { 0.0 }
            case FlowNodeShape.Document | FlowNodeShape.MultiDocument | FlowNodeShape.LinedDocument |
                FlowNodeShape.TaggedDocument =>
                if (vertical && dy > 0.0) { 10.0 } else { 0.0 }
            case FlowNodeShape.Flag => if (vertical) { 8.0 } else { 0.0 }
            case FlowNodeShape.Bucket => if (horizontal) { box.height / 12.0 } else { 0.0 }
            case FlowNodeShape.SlopedRectangle => if (vertical && dy < 0.0) { 5.0 } else { 0.0 }
            case FlowNodeShape.Hourglass => if (horizontal) { box.width / 2.0 } else { 0.0 }
            case FlowNodeShape.LightningBolt => if (horizontal) { box.width / 4.0 } else { 0.0 }
            case FlowNodeShape.BowTieRectangle => if (horizontal && dx > 0.0) { box.height * 0.2 } else { 0.0 }
            case FlowNodeShape.Bang => 3.0
            case FlowNodeShape.Cloud => if (horizontal) { 2.0 } else { 1.0 }
            case _ => 0.0
        }
        if (vertical) {
            let amount = inset + (reserved.height - box.height) / 2.0
            return AnchorPoint(point.x, point.y + (if (side == 0) { amount } else { -amount }))
        }
        let amount = inset + (reserved.width - box.width) / 2.0
        return AnchorPoint(point.x + (if (side == 3) { amount } else { -amount }), point.y)
    }

    private func flowShapeBulge(offset: Float64, half: Float64, depth: Float64): Float64 {
        if (half <= 0.0) { return 0.0 }
        let ratio = min(1.0, abs(offset) / half)
        return depth * (1.0 - sqrt(1.0 - ratio * ratio))
    }

    private func flowGraphOutline(shape: FlowNodeShape, width: Float64, height: Float64): GraphOutline {
        let points = match (shape) {
            case FlowNodeShape.Diamond | FlowNodeShape.Choice =>
                [GraphPoint(width / 2.0, 0.0), GraphPoint(width, height / 2.0),
                    GraphPoint(width / 2.0, height), GraphPoint(0.0, height / 2.0)]
            case FlowNodeShape.LeanRight | FlowNodeShape.LeanLeft | FlowNodeShape.Trapezoid |
                FlowNodeShape.InvTrapezoid => flowSlopedOutline(shape, width, height)
            case FlowNodeShape.Hexagon => hexagonPoints(width, height)
            case FlowNodeShape.Card => cardPoints(width, height)
            case FlowNodeShape.Triangle => trianglePoints(width, height)
            case FlowNodeShape.FlippedTriangle => flippedTrianglePoints(width, height)
            case FlowNodeShape.NotchedPentagon => notchedPentagonPoints(width, height)
            case FlowNodeShape.Odd => oddPoints(width, height)
            case FlowNodeShape.Circle | FlowNodeShape.DoubleCircle | FlowNodeShape.Ellipse |
                FlowNodeShape.SmallCircle | FlowNodeShape.FramedCircle | FlowNodeShape.FilledCircle |
                FlowNodeShape.CrossedCircle | FlowNodeShape.Anchor => return GraphOutline.Ellipse
            case _ => return GraphOutline.Rectangle
        }
        return GraphOutline.Polygon(Array<GraphPoint>(points.size, {
            i => GraphPoint(points[i].x / width, points[i].y / height)
        }))
    }

    private func flowAncestors(parents: ArrayList<?Int64>, node: Int64): HashSet<Int64> {
        let ancestors = HashSet<Int64>()
        var next = parents[node]
        while (let Some(parent) <- next) {
            if (ancestors.contains(parent)) { break }
            ancestors.add(parent)
            next = parents[parent]
        }
        return ancestors
    }

    private func flowNodeDirection(parents: ArrayList<?Int64>, directions: Array<?FlowDirection>, node: Int64,
        defaultDirection: FlowDirection): FlowDirection {
        var current = parents[node]
        var remaining = directions.size
        while (let Some(parent) <- current) {
            if (remaining == 0) { break }
            if (let Some(direction) <- directions[parent]) { return direction }
            current = parents[parent]
            remaining--
        }
        return defaultDirection
    }

    private func flowUsesHorizontalCompoundEntry(parents: ArrayList<?Int64>, directions: Array<?FlowDirection>,
        directEntries: Array<Bool>, source: Int64, target: Int64): Bool {
        if (let Some(scope) <- parents[source]) {
            if (let Some(FlowDirection.LR) | Some(FlowDirection.RL) <- directions[scope]) {
                var owner = target
                var remaining = directions.size
                while (let Some(parent) <- parents[owner]) {
                    if (remaining == 0) { return false }
                    if (parent == scope) {
                        return owner != target && directEntries[owner]
                    }
                    owner = parent
                    remaining--
                }
            }
        }
        return false
    }

    private func compoundDirection(direction: FlowDirection): GraphDirection {
        match (direction) {
            case FlowDirection.BT => GraphDirection.BT
            case FlowDirection.LR => GraphDirection.LR
            case FlowDirection.RL => GraphDirection.RL
            case _ => GraphDirection.TB
        }
    }

    private func flowchartUsesNodePadding(shape: FlowNodeShape): Bool {
        match (shape) {
            case FlowNodeShape.Text | FlowNodeShape.SmallCircle | FlowNodeShape.FramedCircle |
                FlowNodeShape.FilledCircle | FlowNodeShape.Fork | FlowNodeShape.CrossedCircle |
                FlowNodeShape.Hourglass | FlowNodeShape.LightningBolt | FlowNodeShape.Anchor => false
            case _ => true
        }
    }

    private func flowchartCompactShapeSize(shape: FlowNodeShape, textWidth: Float64,
        textHeight: Float64): ?(Float64, Float64) {
        let height = textHeight + 24.0
        let width = textWidth + 36.0
        match (shape) {
            case FlowNodeShape.Card | FlowNodeShape.Datastore | FlowNodeShape.TaggedProcess =>
                Some((max(width, 48.0), height))
            case FlowNodeShape.Text => Some((textWidth + 8.0, textHeight + 8.0))
            case FlowNodeShape.ShadedProcess => Some((width + 8.0, height))
            case FlowNodeShape.DividedProcess => Some((width, height + 8.0))
            case FlowNodeShape.WindowPane | FlowNodeShape.MultiProcess => Some((width + 8.0, height + 8.0))
            case FlowNodeShape.CurlyBraceLeft | FlowNodeShape.CurlyBraceRight => Some((width + 12.0, height))
            case FlowNodeShape.CurlyBraces => Some((width + 24.0, height))
            case FlowNodeShape.FramedCircle => Some((18.0, 18.0))
            case FlowNodeShape.Fork => Some((72.0, 8.0))
            case FlowNodeShape.Hourglass => Some((32.0, 40.0))
            case FlowNodeShape.LightningBolt => Some((36.0, 56.0))
            case FlowNodeShape.CrossedCircle => Some((44.0, 44.0))
            case FlowNodeShape.Document | FlowNodeShape.TaggedDocument | FlowNodeShape.SlopedRectangle =>
                Some((width, height + 10.0))
            case FlowNodeShape.LinedDocument => Some((width + 8.0, height + 10.0))
            case FlowNodeShape.MultiDocument => Some((width + 8.0, height + 18.0))
            case FlowNodeShape.Flag => Some((width, height + 16.0))
            case FlowNodeShape.Folder => Some((max(width, 64.0), height + 8.0))
            case FlowNodeShape.Bucket => Some((width + 20.0, height + 10.0))
            case FlowNodeShape.Console | FlowNodeShape.Browser => Some((max(width, 72.0), height + 12.0))
            case FlowNodeShape.Person => Some((max(width, 56.0), height + 26.0))
            case FlowNodeShape.Delay => Some((width + height / 4.0, height))
            case FlowNodeShape.HorizontalCylinder => Some((width + 2.0 * min(12.0, height / 4.0), height))
            case FlowNodeShape.CurvedTrapezoid => Some((width + height * 0.6, height))
            case FlowNodeShape.BowTieRectangle => Some((width + height * 0.4, height))
            case FlowNodeShape.Cloud => Some((width + 32.0, height + 24.0))
            case FlowNodeShape.Bang => Some((width + 28.0, height + 24.0))
            case FlowNodeShape.NotchedPentagon => Some((width, height))
            case FlowNodeShape.Triangle | FlowNodeShape.FlippedTriangle =>
                let base = max(1.6 * textWidth + 40.0, 80.0)
                Some((base, (textHeight + 10.0) / (1.0 - (textWidth + 8.0) / base)))
            case FlowNodeShape.Odd => Some((width + height / 4.0, height))
            case FlowNodeShape.Subroutine => Some((width + 16.0, height))
            case FlowNodeShape.Ellipse => Some((textWidth * 1.3 + 36.0, textHeight * 1.2 + 24.0))
            case FlowNodeShape.Diamond | FlowNodeShape.Choice =>
                let across = textWidth + 16.0
                let along = textHeight + 8.0
                Some((across + 1.6 * along, across / 1.6 + along))
            case FlowNodeShape.LeanRight | FlowNodeShape.LeanLeft | FlowNodeShape.Trapezoid |
                FlowNodeShape.InvTrapezoid | FlowNodeShape.Hexagon => Some((width + height / 2.0, height))
            case FlowNodeShape.Stadium => Some((width + height / 2.0 - 8.0, height))
            case FlowNodeShape.Cylinder | FlowNodeShape.LinedCylinder =>
                let bodyWidth = max(width, 56.0)
                let capHeight = 2.0 * flowchartCylinderCap(bodyWidth)
                let rimHeight = if (let FlowNodeShape.LinedCylinder <- shape) { 8.0 } else { 0.0 }
                Some((bodyWidth, height + capHeight + rimHeight))
            case FlowNodeShape.Circle | FlowNodeShape.DoubleCircle =>
                let labelDiagonal = sqrt(textWidth * textWidth + textHeight * textHeight)
                let diameter = if (let FlowNodeShape.DoubleCircle <- shape) { max(labelDiagonal + 26.0, 54.0) } else {
                    max(labelDiagonal + 16.0, 44.0)
                }
                Some((diameter, diameter))
            case _ => None
        }
    }

    private func nodeWidth(shape: FlowNodeShape, textWidth: Float64, labelHeight!: Float64 = 24.0): Float64 {
        match (shape) {
            case FlowNodeShape.Folder => return max(64.0, textWidth + 32.0)
            case FlowNodeShape.Console | FlowNodeShape.Browser => return max(72.0, textWidth + 32.0)
            case FlowNodeShape.Bucket => return textWidth + 52.0
            case FlowNodeShape.Person => return max(56.0, textWidth + 32.0)
            case FlowNodeShape.Stadium => return max(62.0, textWidth + 28.0)
            case FlowNodeShape.Cylinder => return max(58.0, textWidth + 30.0)
            case FlowNodeShape.Datastore => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.Subroutine => return max(74.0, textWidth + 37.0)
            case FlowNodeShape.Rectangle | FlowNodeShape.Rounded => return max(48.0, textWidth + 36.0)
            case FlowNodeShape.Diamond => return textWidth + 16.0 + 1.6 * (labelHeight + 8.0)
            case FlowNodeShape.Hexagon => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.LeanRight => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.LeanLeft => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.Trapezoid => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.InvTrapezoid => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.DoubleCircle => return max(58.0, textWidth + 34.0)
            case FlowNodeShape.Text => return max(24.0, textWidth + 8.0)
            case FlowNodeShape.Card => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.ShadedProcess => return max(88.0, textWidth + 50.0)
            case FlowNodeShape.SmallCircle => return 14.0
            case FlowNodeShape.FramedCircle => return 14.0
            case FlowNodeShape.FilledCircle => return 14.0
            case FlowNodeShape.Fork => return 70.0
            case FlowNodeShape.Document => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.MultiProcess => return max(84.0, textWidth + 44.0)
            case FlowNodeShape.DividedProcess => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.Triangle => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.SlopedRectangle => return max(84.0, textWidth + 34.0)
            case FlowNodeShape.CrossedCircle => return 60.0
            case FlowNodeShape.TaggedProcess => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.TaggedDocument => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.Flag => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.Hourglass => return 30.0
            case FlowNodeShape.NotchedPentagon => return max(84.0, textWidth + 34.0)
            case FlowNodeShape.FlippedTriangle => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.Delay => return max(84.0, textWidth + 34.0)
            case FlowNodeShape.CurvedTrapezoid => return max(90.0, (textWidth + 34.0) * 1.25)
            case FlowNodeShape.WindowPane => return max(84.0, textWidth + 44.0)
            case FlowNodeShape.LinedCylinder => return max(58.0, textWidth + 30.0)
            case FlowNodeShape.HorizontalCylinder => return max(78.0, textWidth + 42.0)
            case FlowNodeShape.MultiDocument => return max(84.0, textWidth + 44.0)
            case FlowNodeShape.LinedDocument => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.Bang => return max(72.0, textWidth + 44.0)
            case FlowNodeShape.Cloud => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.LightningBolt => return 35.0
            case FlowNodeShape.BowTieRectangle => return max(84.0, textWidth + 44.0)
            case FlowNodeShape.CurlyBraceLeft => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.CurlyBraceRight => return max(72.0, textWidth + 34.0)
            case FlowNodeShape.CurlyBraces => return max(84.0, textWidth + 46.0)
            case FlowNodeShape.Circle | FlowNodeShape.Ellipse => return max(48.0, textWidth + 24.0)
            case FlowNodeShape.Odd => return max(72.0, textWidth + 34.0)
            case _ => return max(72.0, textWidth + 34.0)
        }
    }

    private func nodeHeight(shape: FlowNodeShape, labelHeight: Float64): Float64 {
        match (shape) {
            case FlowNodeShape.Folder => return labelHeight + 28.0
            case FlowNodeShape.Bucket => return labelHeight + 30.0
            case FlowNodeShape.Browser | FlowNodeShape.Console => return labelHeight + 32.0
            case FlowNodeShape.Person => return labelHeight + 46.0
            case FlowNodeShape.Rectangle | FlowNodeShape.Rounded => return labelHeight + 24.0
            case FlowNodeShape.Hexagon => return max(58.0, labelHeight + 30.0)
            case FlowNodeShape.LeanRight => return max(58.0, labelHeight + 30.0)
            case FlowNodeShape.LeanLeft => return max(58.0, labelHeight + 30.0)
            case FlowNodeShape.Trapezoid => return max(58.0, labelHeight + 30.0)
            case FlowNodeShape.InvTrapezoid => return max(58.0, labelHeight + 30.0)
            case FlowNodeShape.Circle | FlowNodeShape.Ellipse => return max(48.0, labelHeight + 15.0)
            case FlowNodeShape.Odd => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.Cylinder => return max(62.0, labelHeight + 38.0)
            case FlowNodeShape.DoubleCircle => return max(58.0, labelHeight + 34.0)
            case FlowNodeShape.Text => return max(24.0, labelHeight)
            case FlowNodeShape.Card => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.ShadedProcess => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.Anchor => return 2.0
            case FlowNodeShape.SmallCircle => return 14.0
            case FlowNodeShape.FramedCircle => return 14.0
            case FlowNodeShape.FilledCircle => return 14.0
            case FlowNodeShape.Fork => return 10.0
            case FlowNodeShape.Document => return max(62.0, labelHeight + 38.0)
            case FlowNodeShape.MultiProcess => return max(64.0, labelHeight + 40.0)
            case FlowNodeShape.DividedProcess => return max(64.0, labelHeight + 38.0)
            case FlowNodeShape.Triangle => return max(72.0, labelHeight + 48.0)
            case FlowNodeShape.SlopedRectangle => return max(81.0, (labelHeight + 30.0) * 1.5)
            case FlowNodeShape.CrossedCircle => return 60.0
            case FlowNodeShape.TaggedProcess => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.TaggedDocument => return max(62.0, labelHeight + 38.0)
            case FlowNodeShape.Flag => return max(64.0, labelHeight + 40.0)
            case FlowNodeShape.Hourglass => return 30.0
            case FlowNodeShape.NotchedPentagon => return max(58.0, labelHeight + 30.0)
            case FlowNodeShape.FlippedTriangle => return max(72.0, labelHeight + 48.0)
            case FlowNodeShape.Delay => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.CurvedTrapezoid => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.WindowPane => return max(64.0, labelHeight + 40.0)
            case FlowNodeShape.LinedCylinder => return max(72.0, labelHeight + 50.0)
            case FlowNodeShape.HorizontalCylinder => return max(58.0, labelHeight + 30.0)
            case FlowNodeShape.MultiDocument => return max(72.0, labelHeight + 48.0)
            case FlowNodeShape.LinedDocument => return max(62.0, labelHeight + 38.0)
            case FlowNodeShape.Bang => return max(62.0, labelHeight + 44.0)
            case FlowNodeShape.Cloud => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.LightningBolt => return 70.0
            case FlowNodeShape.BowTieRectangle => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.CurlyBraceLeft => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.CurlyBraceRight => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.CurlyBraces => return max(54.0, labelHeight + 30.0)
            case FlowNodeShape.Subroutine => return max(39.0, labelHeight + 15.0)
            case _ => return max(54.0, labelHeight + 30.0)
        }
    }

    private func hexagonPoints(width: Float64, height: Float64): Array<GraphPoint> {
        let m = height / 4.0
        return [
            GraphPoint(m, 0.0),
            GraphPoint(width - m, 0.0),
            GraphPoint(width, height / 2.0),
            GraphPoint(width - m, height),
            GraphPoint(m, height),
            GraphPoint(0.0, height / 2.0)
        ]
    }

    private func cardPoints(width: Float64, height: Float64): Array<GraphPoint> {
        let notch = 12.0
        return [
            GraphPoint(notch, 0.0),
            GraphPoint(width, 0.0),
            GraphPoint(width, height),
            GraphPoint(0.0, height),
            GraphPoint(0.0, notch)
        ]
    }

    private func trianglePoints(width: Float64, height: Float64): Array<GraphPoint> {
        return [
            GraphPoint(0.0, height),
            GraphPoint(width, height),
            GraphPoint(width / 2.0, 0.0)
        ]
    }

    private func notchedPentagonPoints(width: Float64, height: Float64): Array<GraphPoint> {
        return [
            GraphPoint(width * 0.1, 0.0),
            GraphPoint(width * 0.9, 0.0),
            GraphPoint(width, height * 0.2),
            GraphPoint(width, height),
            GraphPoint(0.0, height),
            GraphPoint(0.0, height * 0.2)
        ]
    }

    private func flippedTrianglePoints(width: Float64, height: Float64): Array<GraphPoint> {
        return [
            GraphPoint(0.0, 0.0),
            GraphPoint(width, 0.0),
            GraphPoint(width / 2.0, height)
        ]
    }

    private func oddPoints(width: Float64, height: Float64): Array<GraphPoint> {
        return [
            GraphPoint(0.0, 0.0),
            GraphPoint(width, 0.0),
            GraphPoint(width, height),
            GraphPoint(0.0, height),
            GraphPoint(width * 0.18, height / 2.0)
        ]
    }
}
