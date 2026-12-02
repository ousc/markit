package mermaid4cj.layout

import std.collection.{ArrayList, HashMap, HashSet}
import std.deriving.*
import std.math.{abs, ceil}
import std.sync.Mutex
import mermaid4cj.core.*

// Per-render measured DTOs. They borrow the sole StateDataView and are not retained
// in StateDiagram. All coordinates use the graph core's CSS-pixel top-left boxes.
@Derive[Equatable]
protected enum StateLayoutKind {
    State | Described | Start | End | Choice | Fork | Join | Note | Composite | Region | NoteGroup
}

protected class StateLayoutLabel {
    protected StateLayoutLabel(protected let prepared: MermaidPreparedLabel, protected let element: MermaidStyleElement,
        protected let style: MermaidComputedStyle, protected let sourceSpan: ?MermaidSourceSpan) {}
    protected prop width: Float64 {
        get() {
            return prepared.logicalCellWidth
        }
    }
    protected prop height: Float64 {
        get() {
            return prepared.logicalCellHeight
        }
    }
}

protected class StateLayoutNode {
    protected StateLayoutNode(protected let source: StateDataNode, protected let kind: StateLayoutKind,
        protected let groupElement: MermaidStyleElement, protected let shapeElement: MermaidStyleElement,
        protected let shapeStyle: MermaidComputedStyle, protected let label: StateLayoutLabel,
        protected let descriptions: Array<StateLayoutLabel>, protected let titleHeight: Float64,
        protected let parent: ?Int64, protected let graph: GraphNode, protected let link: ?StateClick,
        protected let padY: Float64, protected let descriptionGap: Float64, protected let minimumRowHeight: Float64,
        protected let radius: Float64, protected let startRadius: Float64, protected let endInnerRadius: Float64,
        protected let endOuterRadius: Float64, protected let titleShift: Float64, protected let strokeInset: Float64,
        protected let styleInput: StateRenderStyleInput, protected let preparedShape: StateShapePrepared,
        protected let naturalWidth: Float64, protected let naturalHeight: Float64) {}
}

protected class StateLayoutEdge {
    protected StateLayoutEdge(protected let source: StateDataEdge, protected let graph: GraphEdge,
        protected let label: StateLayoutLabel, protected let element: MermaidStyleElement,
        protected let style: MermaidComputedStyle,
        protected let textParent!: ?MermaidComputedStyle = None<MermaidComputedStyle>) {}
}

protected class StateLayoutPlan {
    protected StateLayoutPlan(protected let data: StateDataView, protected let nodes: Array<StateLayoutNode>,
        protected let edges: Array<StateLayoutEdge>, protected let geometry: GraphLayoutResult,
        protected let rootElement: MermaidStyleElement, protected let rootStyle: MermaidComputedStyle,
        protected let resolver: MermaidStyleResolver, protected let identity: ?String,
        protected let title: ?StateLayoutLabel, protected let paintBounds: GraphNodeBox,
        protected let titleOrigin: GraphPoint, protected let warnings: Array<String>, protected let paints: ThemePaints,
        protected let physical: Array<StateShapePrepared>, protected let origins: Array<GraphPoint>,
        protected let loops!: Array<?StateLoopGeometry> = []) {}
}

// One previous render only. No AST, SourceContext, style work/facets or
// request diagnostics are retained. The shared label layer revalidates every
// borrowed geometry against the fresh font/transform/width/source identity.
protected class StateLayoutMemo {
    private let mutex = Mutex()
    private let labels = HashMap<String, MermaidMeasuredLabel>()
    private var graphKey: ?String = None<String>
    private var graph: ?GraphLayoutResult = None<GraphLayoutResult>
    protected func label(key: String): ?MermaidMeasuredLabel {
        synchronized(mutex) {
            return labels.get(key).map({value => mermaidMeasuredGeometrySnapshot(value)})
        }
    }
    protected func commit(next: HashMap<String, MermaidMeasuredLabel>, key: String, value: GraphLayoutResult): Unit {
        synchronized(mutex) {
            labels.clear()
            for ((name, geometry) in next) {
                labels[name] = mermaidMeasuredGeometrySnapshot(geometry)
            }
            graphKey = Some(key)
            graph = Some(stateLayoutGeometrySnapshot(value))
        }
    }
    protected func geometry(key: String): ?GraphLayoutResult {
        synchronized(mutex) {
            return if (graphKey == Some(key)) {
                graph.map({value => stateLayoutGeometrySnapshot(value)})
            } else {
                None<GraphLayoutResult>
            }
        }
    }
}

private func stateLayoutGeometrySnapshot(value: GraphLayoutResult): GraphLayoutResult {
    let routes = Array<GraphRoute>(
        value.routes.size,
        {
            i =>
                let route = value.routes[i]
                GraphRoute(route.points.clone(), labelCenter: route.labelCenter,
                    sourceLabelCenter: route.sourceLabelCenter, targetLabelCenter: route.targetLabelCenter,
                    hops: route.hops.clone(), feedback: route.feedback)
        }
    )
    return GraphLayoutResult(value.nodes.clone(), routes, value.bounds, diagnostics: value.diagnostics.clone(),
        ranks: value.ranks.clone(), effectiveDirection: value.effectiveDirection, effectiveLayout: value.effectiveLayout,
        statistics: value.statistics)
}

private func stateLayoutStyleWarnings(style: MermaidComputedStyle, context: MermaidSourceContext,
    warnings: ArrayList<String>, seen: HashSet<String>): Unit {
    for (message in style.unpositionedWarnings) {
        if (!seen.contains(message)) {
            seen.add(message);
            warnings.add(message)
        }
    }
    if (!style.diagnostics.isEmpty()) {
        for (message in context.withDiagnostics(style.diagnostics).formattedDiagnostics([])) {
            if (!seen.contains(message)) {
                seen.add(message);
                warnings.add(message)
            }
        }
    }
}

protected func stateGraphDirection(value: StateDirection): GraphDirection {
    return match (value) {
        case StateDirection.TB => GraphDirection.TB
        case StateDirection.BT => GraphDirection.BT
        case StateDirection.LR => GraphDirection.LR
        case StateDirection.RL => GraphDirection.RL
    }
}

private func stateLayoutHorizontal(value: StateDirection): Bool {
    return match (value) {
        case StateDirection.LR | StateDirection.RL => true;
        case _ => false
    }
}

private func stateLayoutKind(node: StateDataNode): StateLayoutKind {
    if (node.isGroup) {
        return match (node.shape) {
            case Some(StateDataShape.Divider) => StateLayoutKind.Region
            case Some(StateDataShape.NoteGroup) => StateLayoutKind.NoteGroup
            case _ => StateLayoutKind.Composite
        }
    }
    if (node.shape.isNone()) {
        if (let Some(source) <- node.sourceNode) {
            match (source.identityKind) {
                case StateIdentityKind.Start(_) => return StateLayoutKind.Start
                case StateIdentityKind.End(_) => return StateLayoutKind.End
                case _ => ()
            }
        }
    }
    return match (node.shape) {
        case Some(StateDataShape.Start) => StateLayoutKind.Start
        case Some(StateDataShape.End) => StateLayoutKind.End
        case Some(StateDataShape.Choice) => StateLayoutKind.Choice
        case Some(StateDataShape.Fork) => StateLayoutKind.Fork
        case Some(StateDataShape.Join) => StateLayoutKind.Join
        case Some(StateDataShape.Note) => StateLayoutKind.Note
        case Some(StateDataShape.RectWithTitle) => StateLayoutKind.Described
        case _ => StateLayoutKind.State
    }
}

private func stateLayoutText(value: ?StateDescriptionValue): String {
    return match (value) {
        case Some(StateDescriptionValue.Text(text)) => text
        case Some(StateDescriptionValue.Lines(lines)) => String.join(lines, delimiter: "\n")
        case _ => ""
    }
}

private func stateLayoutSource(node: StateDataNode): ?MermaidSourceSpan {
    if (node.labelOrigins.size == 1) {
        return node.labelOrigins[0]
    }
    return None<MermaidSourceSpan>
}

private func stateLayoutClasses(raw: String): Array<String> {
    let words = ArrayList<String>()
    var token = StringBuilder()
    for (rune in raw.runes()) {
        if (stateRenderWhitespace(rune.toString())) {
            if (!token.toString().isEmpty()) {
                words.add(token.toString());
                token = StringBuilder()
            }
        } else {
            token.append(rune)
        }
    }
    if (!token.toString().isEmpty()) {
        words.add(token.toString())
    }
    return words.toArray()
}

private func stateLayoutShapeTag(kind: StateLayoutKind): String {
    return match (kind) {
        case StateLayoutKind.Start | StateLayoutKind.End => "circle"
        case StateLayoutKind.Choice => "polygon"
        case StateLayoutKind.Note => "path"
        case _ => "rect"
    }
}

// The fixed DB keeps the author state in its original parent and gives only
// the note a noteGroup parent. Drawing must place both in that local group;
// these graph indices never mutate canonical DataView/source parent facts.
private func stateLayoutParents(data: StateDataView, indices: HashMap<String, Int64>): Array<?Int64> {
    let parents = Array<?Int64>(data.nodes.size, {i => data.nodes[i].parentId.flatMap({id => indices.get(id)})})
    for (edge in data.edges) {
        if (edge.note.isNone()) {
            continue
        }
        if (let Some(first) <- indices.get(edge.source)) {
            if (let Some(second) <- indices.get(edge.target)) {
                let firstNote = stateLayoutKind(data.nodes[first]) == StateLayoutKind.Note
                let secondNote = stateLayoutKind(data.nodes[second]) == StateLayoutKind.Note
                if (firstNote == secondNote) {
                    continue
                }
                let note = if (firstNote) {
                    first
                } else {
                    second
                };
                let owner = if (firstNote) {
                    second
                } else {
                    first
                }
                if (let Some(group) <- parents[note]) {
                    if (stateLayoutKind(data.nodes[group]) != StateLayoutKind.NoteGroup) {
                        continue
                    }
                    if (parents[owner] != Some(group)) {
                        parents[group] = parents[owner]
                        parents[owner] = group
                    }
                }
            }
        }
    }
    return parents
}

// Ports occupy the real bar breadth with the renderer’s6px corner clearance. The07
// router receives them as inputs, so parallel branches do not all start/end
// at its automatic centre port and no second routing pass is introduced.
private func stateLayoutBarPort(kind: StateLayoutKind, direction: StateDirection, outgoing: Bool, slot: Int64,
    count: Int64, width: Float64, height: Float64): GraphPort {
    if (kind != StateLayoutKind.Fork && kind != StateLayoutKind.Join) {
        return GraphPort(GraphSide.Auto)
    }
    let breadth = if (stateLayoutHorizontal(direction)) {
        height
    } else {
        width
    }
    let inset = if (breadth <= 0.0) {
        0.5
    } else {
        min(6.0, breadth / 2.0) / breadth
    }
    let offset = if (count <= 1) {
        0.5
    } else {
        inset + (1.0 - 2.0 * inset) * Float64(slot) / Float64(count - 1)
    }
    let side = match (direction) {
        case StateDirection.TB =>
            if (outgoing) {
                GraphSide.Bottom
            } else {
                GraphSide.Top
            }
        case StateDirection.BT =>
            if (outgoing) {
                GraphSide.Top
            } else {
                GraphSide.Bottom
            }
        case StateDirection.LR =>
            if (outgoing) {
                GraphSide.Right
            } else {
                GraphSide.Left
            }
        case StateDirection.RL =>
            if (outgoing) {
                GraphSide.Left
            } else {
                GraphSide.Right
            }
    }
    return GraphPort(side, offset: offset)
}

private func stateLayoutEffectiveDirection(data: StateDataView, index: Int64, indices: HashMap<String, Int64>): StateDirection {
    var at = index
    var visited: Int64 = 0
    while (visited <= data.nodes.size) {
        let node = data.nodes[at]
        if (let Some(direction) <- node.direction) {
            return direction
        }
        if (let Some(parent) <- node.parentId.flatMap({id => indices.get(id)})) {
            at = parent
        } else {
            return data.direction
        }
        visited++
    }
    // The graph validator reports a real parent cycle; do not loop in the
    // family measurement prepass before that diagnostic can be returned.
    return data.direction
}

private func stateLayoutHideEmpty(diagram: StateDiagram, node: StateDataNode): Bool {
    var scope: Int64 = 0
    if (let Some(source) <- node.sourceNode) {
        if (let Some(facts) <- source.facts) {
            if (!facts.declarations.isEmpty()) {
                scope = facts.declarations[facts.declarations.size - 1].scope.index
            }
        }
    }
    var remaining = diagram.scopes.size + 1
    while (remaining > 0) {
        for (directive in diagram.sourceDirectives) {
            if (directive.scope.index == scope) {
                match (directive.kind) {
                    case StateSourceDirectiveKind.HideEmptyDescription => return true;
                    case _ => ()
                }
            }
        }
        if (scope == 0) {
            break
        }
        var parent: ?Int64 = None<Int64>
        for (entry in diagram.scopes) {
            if (entry.index == scope) {
                parent = entry.parentIndex
                break
            }
        }
        if (let Some(value) <- parent) {
            scope = value
        } else {
            break
        }
        remaining--
    }
    return false
}

private func stateLayoutEmptyDescriptions(values: Array<String>): Bool {
    for (value in values) {
        // Visibility uses the same shared State profile as the measured label.
        // This pass is needed only for the explicit hide-empty directive; it
        // does not measure or rewrite canonical description text.
        let plain = MermaidLabelParser
            .parse(value, MermaidLabelProfile.forKind(DiagramKind.State, role: MermaidLabelRole.Member))
            .plainText()
        for (rune in plain.runes()) {
            if (!stateRenderWhitespace(rune.toString())) {
                return false
            }
        }
    }
    return true
}

// The ordinary State shape is StateCommon rect -> squareRect, not state.ts.
// Explicit state.padding is applied by the sole numbers reader at the callsite.
private func stateLayoutNaturalPadding(kind: StateLayoutKind, look: String): (Float64, Float64) {
    return if (kind == StateLayoutKind.State && look == "neo") {
        (16.0, 12.0)
    } else {
        (16.0, 10.0)
    }
}

private func stateLayoutGroup(node: StateDataNode, index: Int64, physicalIndex: Int64, count: Int64,
    root: MermaidStyleElement, previous: ?MermaidStyleElement, options: MermaidRenderOptions, link: ?StateClick,
    groupStyle: String, look!: String = "classic"): MermaidStyleElement {
    let attributes = HashMap<String, String>()
    attributes["style"] = groupStyle
    attributes["data-state-key"] = "state-node-${index}"
    attributes["data-look"] = look
    if (node.sourceNote.isNone()) {
        if (let Some(source) <- node.sourceNode) {
            if (match (source.identityKind) {
                case StateIdentityKind.Author => true;
                case _ => false
            }) {
                attributes["data-id"] = source.id
            }
        }
    }
    var tag = "g"
    if (let Some(click) <- link) {
        if (let Some(url) <- mermaidSafeHref(mermaidDecodeEntities(click.url))) {
            tag = "a"
            attributes["href"] = url
            attributes["target"] = "_blank"
            attributes["rel"] = "noopener noreferrer"
        }
    }
    return MermaidStyleElement(tag, id: options.idPrefix + "-state-node-${index}",
        classes: stateLayoutClasses(node.cssClasses), attributes: attributes, parent: root,
        pendingAttributes: ["transform"], previousSibling: previous, index: physicalIndex, count: count)
}

private class StateLayoutNumbers {
    let options: MermaidRenderOptions
    let context: MermaidSourceContext
    let messages: ArrayList<String>
    let seen: HashSet<String>
    StateLayoutNumbers(options: MermaidRenderOptions, context: MermaidSourceContext, messages: ArrayList<String>,
        seen: HashSet<String>) {
        this.options = options
        this.context = context
        this.messages = messages
        this.seen = seen
    }
    func warn(path: String): Unit {
        let text = "State geometry cannot use the declared " + path + "; retained the natural geometry value"
        if (let Some(span) <- options.configDeclaration(path).flatMap({value => value.span})) {
            let diagnostic = MermaidDiagnostic("state.geometry.value", text, span, MermaidDiagnosticSeverity.Warning)
            for (message in context.withDiagnostics([diagnostic]).formattedDiagnostics([])) {
                if (!seen.contains(message)) {
                    seen.add(message);
                    messages.add(message)
                }
            }
        } else {
            let message = "warning state.geometry.value: " + text
            if (!seen.contains(message)) {
                seen.add(message);
                messages.add(message)
            }
        }
    }
    func number(path: String, value: ?Float64, fallback: Float64): Float64 {
        if (!options.isConfigExplicit(path)) {
            return fallback
        }
        if (let Some(result) <- value) {
            if (mermaidFinite(result) && (result >= 0.0 || path == "state.titleShift")) {
                return result
            }
        }
        warn(path);
        return fallback
    }
    func edgeGap(value: ?String, fallback: Float64, fontSize: Float64): Float64 {
        if (!options.isConfigExplicit("state.edgeLengthFactor")) {
            return fallback
        }
        if (let Some(raw) <- value) {
            if (let Some(length) <- mermaidCssLength(raw, parentFontSize: fontSize, rootFontSize: fontSize)) {
                if (mermaidFinite(length) && length >= 0.0) {
                    return length
                }
            }
        }
        warn("state.edgeLengthFactor");
        return fallback
    }
}

private func stateLayoutLabel(source: String, role: MermaidLabelRole, element: MermaidStyleElement,
    inherited: MermaidComputedStyle, resolver: MermaidStyleResolver, options: MermaidRenderOptions, width: Float64,
    span: ?MermaidSourceSpan, reuse: ?MermaidMeasuredLabel, work!: ?MermaidSvgPaintWork = None<MermaidSvgPaintWork>): StateLayoutLabel {
    let profile = if (role == MermaidLabelRole.Title) {
        MermaidLabelProfile(MermaidLabelSyntax.Literal, html: false)
    } else {
        MermaidLabelProfile.forKind(DiagramKind.State, role: role)
    }
    let prepared = if (let Some(compiled) <- work) {
        compiled.prepareLabel(source, profile, element, resolver, measurer: options.textMeasurer, inherited: inherited,
            availableWidth: max(1.0, width), fontRevision: options.fontRevision, span: span, reuseGeometry: reuse)
    } else {
        MermaidLabelLayout.prepareStyled(source, profile, element, resolver, measurer: options.textMeasurer,
            inherited: inherited, availableWidth: max(1.0, width), fontRevision: options.fontRevision, span: span,
            reuseGeometry: reuse)
    }
    return StateLayoutLabel(prepared, element, inherited, span)
}

// A bare state declaration is source metadata until another statement uses it.
// Keep parsed and public data facts intact, including manually supplied edges.
private func stateLayoutVisibleData(source: StateDataView): StateDataView {
    let hidden = HashSet<String>()
    for (node in source.nodes) {
        if (let Some(author) <- node.sourceNode) {
            if (let Some(facts) <- author.facts) {
                if (!node.isGroup && node.sourceNote.isNone() && !facts.declarations.isEmpty() &&
                    facts.declarations.iterator().all({declaration => match (declaration.role) {
                        case StateDeclarationRole.BareState => true
                        case _ => false
                    }})) {
                    hidden.add(node.id)
                }
            }
        }
    }
    if (hidden.isEmpty()) {
        return source
    }
    for (edge in source.edges) {
        hidden.remove(edge.source)
        hidden.remove(edge.target)
    }
    for (node in source.nodes) {
        if (let Some(parent) <- node.parentId) {
            hidden.remove(parent)
        }
    }
    if (hidden.isEmpty()) {
        return source
    }
    let visible = ArrayList<StateDataNode>()
    for (node in source.nodes) {
        if (!hidden.contains(node.id)) {
            visible.add(node)
        }
    }
    return StateDataView(visible.toArray(), source.edges, source.direction, diagnostics: source.diagnostics,
        unpositionedDiagnostics: source.unpositionedDiagnostics)
}

// Parent links and all endpoints are joined once by the DataView's collision-free
// drawing identity. Author metadata remains on the sourceNode, never this index.
protected func layoutStateDiagram(diagram: StateDiagram, options: MermaidRenderOptions,
    dataOverride!: ?StateDataView = None<StateDataView>, memo!: ?StateLayoutMemo = None<StateLayoutMemo>,
    shapeInk!: (Int64, StateShapeSpec) -> GraphNodeBox = {_, spec => stateShapeNominalInk(spec)},
    roughBoxes!: (Int64, StateShapeSpec) -> Array<(GraphNodeBox, GraphNodeBox)> = {_, _ => []},
    shapePort!: (Int64, StateShapeSpec, GraphPoint, GraphPoint, GraphPort) -> GraphPoint = {
        _, spec, origin, aim, port => stateShapePort(spec, origin, aim, port: port)
    }): StateLayoutPlan {
    let reusable = memo.getOrDefault({=> StateLayoutMemo()})
    let nextLabels = HashMap<String, MermaidMeasuredLabel>()
    let context = options.sourceContext.getOrDefault(
        {
            =>
                let body = mermaidBodyContext(diagram.source)
                MermaidSourceContext(diagram.source, diagram.source,
                    [MermaidSourceSegment(0, diagram.source.size, 0, diagram.source.size)], options.config,
                    MermaidMetadata(), [], body.nowMillis, body.timeZone,
                    configDeclarations: mermaidHostConfigDeclarations(options.config))
        }
    )
    let data = stateLayoutVisibleData(dataOverride.getOrDefault({=> diagram.data(context)}))
    let warnings = ArrayList<String>()
    let seenWarnings = HashSet<String>()
    let numbers = StateLayoutNumbers(options, context, warnings, seenWarnings)
    let config = options.config
    let state = config.state
    let size = numbers.number("state.fontSize", state.fontSize, numbers.number("fontSize", config.fontSize, 16.0))
    let font = MermaidFontStyle(size: size, lineHeight: 1.2)
    let resolver = MermaidStyleResolver(options, baseFont: font)
    let root = MermaidStyleElement("svg", id: options.idPrefix,
        classes: [options.classPrefix + "-state", "mermaid4cj-state"])
    let presentation = stateRenderRootPresentation(options)
    let rootStyle = resolver.resolveThemePresentation(root, properties: presentation.rootProperties,
        declarations: presentation.rootDeclarationFacts)
    let theme = options
        .tokens
        .resolve(options.cssVariables, variables: rootStyle.properties,
            declarations: rootStyle.specifiedCustomProperties,
            facts: MermaidStaticColorFacts(currentColor: rootStyle.properties.get("color")))
    stateLayoutStyleWarnings(rootStyle, context, warnings, seenWarnings)
    var compositeCount: Int64 = 0
    var leafCount: Int64 = 0
    for (node in data.nodes) {
        let kind = stateLayoutKind(node)
        if (kind == StateLayoutKind.Composite) {
            compositeCount++
        } else if (kind != StateLayoutKind.Region && kind != StateLayoutKind.NoteGroup) {
            leafCount++
        }
    }
    let titleSource = options.title.getOrDefault({=> ""})
    let hasTitle = !titleSource.isEmpty()
    let metadata = mermaidOutputMetadataPlan(options)
    let metadataCount: Int64 = if (metadata[0].isSome()) {
        1
    } else {
        0
    } + if (metadata[1].isSome()) {
        1
    } else {
        0
    }
    let physicalCount = compositeCount + leafCount + data.edges.size + 2 + metadataCount + if (hasTitle) {
        1
    } else {
        0
    }
    var compositeIndex: Int64 = 0
    var leafIndex: Int64 = 0
    let indices = HashMap<String, Int64>()
    for (i in 0..data.nodes.size) {
        indices[data.nodes[i].id] = i
    }
    let graphParents = stateLayoutParents(data, indices)
    let identities = StateIdentityView(diagram)
    let links = HashMap<String, StateClick>()
    for (click in diagram.clicks) {
        let target = match (click.target) {
            case StateClickTarget.Declaration(value) => identities.find(value.id, value.identityKind)
            case StateClickTarget.ManualId(value) => identities.resolve(value, None<StateDeclaration>)
        }
        if (let Some(found) <- target) {
            links[identities.display(found)] = click
        }
    }
    let styleInputs = Array<StateRenderStyleInput>(data.nodes.size, {i => stateRenderStyleInputs(diagram, data.nodes[i])})
    let groups = Array<?MermaidStyleElement>(data.nodes.size, {_ => None<MermaidStyleElement>})
    let edgeGroups = Array<?MermaidStyleElement>(data.edges.size, {_ => None<MermaidStyleElement>})
    var previous: ?MermaidStyleElement = None<MermaidStyleElement>
    if (metadata[0].isSome()) {
        previous = MermaidStyleElement("title", id: mermaidOutputMetadataId(options.idPrefix) + "-title", parent: root,
            index: 1, count: physicalCount)
    }
    if (metadata[1].isSome()) {
        previous = MermaidStyleElement("desc", id: mermaidOutputMetadataId(options.idPrefix) + "-description",
            parent: root, previousSibling: previous, index: metadataCount, count: physicalCount)
    }
    previous = MermaidStyleElement("defs", parent: root, previousSibling: previous, index: metadataCount + 1,
        count: physicalCount)
    for (i in 0..data.nodes.size) {
        if (stateLayoutKind(data.nodes[i]) == StateLayoutKind.Composite) {
            compositeIndex++
            let group = stateLayoutGroup(data.nodes[i], i, compositeIndex + metadataCount + 1, physicalCount, root,
                previous, options, links.get(data.nodes[i].id), styleInputs[i].groupRaw,
                look: config.state.look ?? config.look ?? data.nodes[i].look)
            groups[i] = Some(group)
            previous = Some(group)
        }
    }
    previous = Some(
        MermaidStyleElement("g", classes: ["state-region-dividers"], parent: root, previousSibling: previous,
            index: compositeCount + metadataCount + 2, count: physicalCount))
    for (i in 0..data.edges.size) {
        let edge = MermaidStyleElement("g", id: options.idPrefix + "-state-edge-${i}",
            classes: ["state-transition-group"], parent: root, previousSibling: previous,
            index: compositeCount + metadataCount + i + 3, count: physicalCount)
        edgeGroups[i] = Some(edge)
        previous = Some(edge)
    }
    for (i in 0..data.nodes.size) {
        let kind = stateLayoutKind(data.nodes[i])
        if (kind != StateLayoutKind.Composite && kind != StateLayoutKind.Region && kind != StateLayoutKind.NoteGroup) {
            leafIndex++
            let group = stateLayoutGroup(data.nodes[i], i, compositeCount + data.edges.size + leafIndex + metadataCount +
                2, physicalCount, root, previous, options, links.get(data.nodes[i].id), styleInputs[i].groupRaw,
                look: config.state.look ?? config.look ?? data.nodes[i].look)
            groups[i] = Some(group)
            previous = Some(group)
        }
    }
    let degree = Array<Int64>(data.nodes.size, {_ => 0})
    let incoming = Array<Int64>(data.nodes.size, {_ => 0})
    let outgoing = Array<Int64>(data.nodes.size, {_ => 0})
    for (edge in data.edges) {
        if (edge.note.isSome()) {
            continue
        }
        if (let Some(i) <- indices.get(edge.source)) {
            outgoing[i]++;
            degree[i] = max(degree[i], outgoing[i])
        }
        if (let Some(i) <- indices.get(edge.target)) {
            incoming[i]++;
            degree[i] = max(degree[i], incoming[i])
        }
    }
    let wrap = numbers.number("state.wrappingWidth", state.wrappingWidth, 200.0)
    let nodes = ArrayList<StateLayoutNode>()
    let graphNodes = ArrayList<GraphNode>()
    for (i in 0..data.nodes.size) {
        let node = data.nodes[i]
        var kind = stateLayoutKind(node)
        let parent = graphParents[i]
        let group = groups[i].getOrDefault({
            => MermaidStyleElement("g", parent: root, attributes: HashMap<String, String>())
        })
        // All MMD label properties are projected onto the physical text,
        // exactly once (150% is not also applied to its parent group).
        let groupStyle = if (kind == StateLayoutKind.Region || kind == StateLayoutKind.NoteGroup) {
            rootStyle
        } else {
            styleInputs[i].group.resolveGeometry(resolver, group, inherited: rootStyle)
        }
        stateLayoutStyleWarnings(groupStyle, context, warnings, seenWarnings)
        let description = node.description ?? []
        if (kind == StateLayoutKind.Described && stateLayoutHideEmpty(diagram, node) && stateLayoutEmptyDescriptions(
            description)) {
            kind = StateLayoutKind.State
        }
        let link = if (kind == StateLayoutKind.Note) {
            None<StateClick>
        } else {
            links.get(node.id)
        }
        let tooltipOffset: Int64 = if (let Some(click) <- link) {
            if (mermaidDecodeEntities(click.tooltip).isEmpty()) {
                0
            } else {
                1
            }
        } else {
            0
        }
        let count: Int64 = tooltipOffset + match (kind) {
            case StateLayoutKind.Note | StateLayoutKind.Composite => 3
            case StateLayoutKind.Described => description.size + 3
            case StateLayoutKind.End => 2
            case StateLayoutKind.Start | StateLayoutKind.Choice | StateLayoutKind.Fork | StateLayoutKind.Join => 1
            case _ => 2
        }
        let effectiveLook = group.attributes.get("data-look").getOrDefault({
            => config.state.look ?? config.look ?? node.look
        })
        let sketched = effectiveLook == "handDrawn"
        let shape = MermaidStyleElement(if (sketched) {
            "g"
        } else {
            stateLayoutShapeTag(kind)
        }, classes: ["state-node"], parent: group, previousSibling: if (tooltipOffset == 1) {
            Some(MermaidStyleElement("title", parent: group, index: 1, count: count))
        } else {
            None<MermaidStyleElement>
        }, index: 1 + tooltipOffset, count: count, pendingAttributes: if (sketched) {
            ["transform"]
        } else {
            ["x", "y", "width", "height", "cx", "cy", "r", "rx", "ry", "points", "d", "transform"]
        })
        let shapePaint = stateShapePresentation(kind, theme, numbers.number("state.radius", state.radius, 10.0),
            sketched: sketched, neo: effectiveLook == "neo")
        let shapeStyle = if (kind == StateLayoutKind.Region || kind == StateLayoutKind.NoteGroup) {
            groupStyle
        } else {
            styleInputs[i].shape.resolveGeometry(resolver, shape, inherited: groupStyle, presentation: shapePaint)
        }
        stateLayoutStyleWarnings(shapeStyle, context, warnings, seenWarnings)
        let textPaint = HashMap<String, String>()
        textPaint["fill"] = "currentColor"
        textPaint["text-anchor"] = "middle"
        textPaint["style"] = styleInputs[i].labelRaw
        if (kind == StateLayoutKind.Note) {
            textPaint["font-size"] = mermaidJsNumberString(size * 0.875) + "px"
            textPaint["fill"] = theme.muted
        }
        let textIndex: Int64 = tooltipOffset + if (kind == StateLayoutKind.Note || kind == StateLayoutKind.Composite) {
            3
        } else {
            2
        }
        let beforeText = if (kind == StateLayoutKind.Note || kind == StateLayoutKind.Composite) {
            MermaidStyleElement("path", classes: if (kind == StateLayoutKind.Composite) {
                ["state-compartment-divider"]
            } else {
                []
            }, parent: group, previousSibling: shape, index: 2 + tooltipOffset, count: count)
        } else {
            shape
        }
        let text = MermaidStyleElement("text", classes: ["state-label"], attributes: textPaint, parent: group,
            previousSibling: beforeText, index: textIndex, count: count)
        let label = stateLayoutLabel(if (kind == StateLayoutKind.Region || kind == StateLayoutKind.NoteGroup) {
            ""
        } else {
            stateLayoutText(node.label)
        }, MermaidLabelRole.Node, text, groupStyle, resolver, options, if (kind == StateLayoutKind.Note) {
            max(wrap, 320.0)
        } else {
            wrap
        }, stateLayoutSource(node), reusable.label("node:${i}"), work: styleInputs[i].text)
        nextLabels["node:${i}"] = label.prepared.geometry
        let lines = ArrayList<StateLayoutLabel>()
        var previousMember = MermaidStyleElement("path", classes: ["state-compartment-divider"], parent: group,
            previousSibling: text, index: 3 + tooltipOffset, count: count)
        for (j in 0..(if (kind == StateLayoutKind.Described) {
            description.size
        } else {
            0
        })) {
            let memberPaint = HashMap<String, String>()
            memberPaint["font-size"] = mermaidJsNumberString(size * 0.875) + "px"
            memberPaint["fill"] = "currentColor"
            memberPaint["text-anchor"] = "middle"
            memberPaint["style"] = styleInputs[i].labelRaw
            let member = MermaidStyleElement("text", classes: ["state-description"], attributes: memberPaint,
                parent: group, previousSibling: previousMember, index: j + 4 + tooltipOffset, count: count)
            previousMember = member
            let origin = if (j < node.descriptionOrigins.size) {
                node.descriptionOrigins[j]
            } else {
                None<MermaidSourceSpan>
            }
            lines.add(
                stateLayoutLabel(description[j], MermaidLabelRole.Member, member, groupStyle, resolver, options, wrap,
                    origin, reusable.label("node:${i}:description:${j}"), work: styleInputs[i].text))
            nextLabels["node:${i}:description:${j}"] = lines[lines.size - 1].prepared.geometry
        }
        let naturalPadding = stateLayoutNaturalPadding(kind, effectiveLook)
        let padX = numbers.number("state.padding", state.padding, naturalPadding[0])
        let padY = numbers.number("state.padding", state.padding, naturalPadding[1])
        let descriptionGap = numbers.number("state.dividerMargin", state.dividerMargin, 14.0)
        let rowHeight = numbers.number("state.textHeight", state.textHeight, 0.0)
        let radius = numbers.number("state.radius", state.radius, 10.0)
        let startRadius = numbers.number("state.sizeUnit", state.sizeUnit, 7.0)
        let endInner = numbers.number("state.sizeUnit", state.sizeUnit, 5.0)
        let endGap = numbers.number("state.miniPadding", state.miniPadding, 3.5)
        let endOuter = endInner + endGap
        let titleShift = numbers.number("state.titleShift", state.titleShift, 0.0)
        var measuredWidth = label.width
        if (options.isConfigExplicit("state.fontSizeFactor")) {
            var units: Int64 = 0
            for (rune in label.prepared.geometry.parsed.plainText().runes()) {
                units += if (UInt32(rune) > 0xFFFF) {
                    2
                } else {
                    1
                }
            }
            measuredWidth = max(measuredWidth,
                Float64(units) * numbers.number("state.fontSizeFactor", state.fontSizeFactor, 0.0))
        }
        var w = measuredWidth + 2.0 * padX
        var h = max(label.height, rowHeight) + 2.0 * padY
        var header = 0.0
        var pad = 16.0
        var container = false
        var outline = GraphOutline.Rectangle
        let direction = stateLayoutEffectiveDirection(data, i, indices)
        var local: ?GraphDirection = node.direction.map({value => stateGraphDirection(value)})
        match (kind) {
            case StateLayoutKind.Composite =>
                container = true
                header = if (label.height > 0.0) {
                    max(label.height, rowHeight) + 12.0 + 2.0 * abs(titleShift)
                } else {
                    0.0
                }
                header = max(header, numbers.number("state.compositTitleSize", state.compositTitleSize, 0.0))
                w = measuredWidth + 2.0 * padX
                h = 0.0
            case StateLayoutKind.Region =>
                container = true
                w = 0.0
                h = 0.0
                pad = 10.0
            case StateLayoutKind.NoteGroup =>
                container = true
                w = 0.0
                h = 0.0
                pad = 0.0
                // reference render.ts across(owner): notes occupy the cross-flow
                // axis (vertical flow→LR, horizontal flow→TB).
                local = if (stateLayoutHorizontal(direction)) {
                    GraphDirection.TB
                } else {
                    GraphDirection.LR
                }

            case StateLayoutKind.Start =>
                w = 2.0 * startRadius
                h = w
                outline = GraphOutline.Ellipse
            case StateLayoutKind.End =>
                w = 2.0 * max(endOuter, endInner)
                h = w
                outline = GraphOutline.Ellipse
            case StateLayoutKind.Choice =>
                w = 30.0
                h = 30.0
                outline = GraphOutline.Polygon(
                    [GraphPoint(0.5, 0.0), GraphPoint(1.0, 0.5), GraphPoint(0.5, 1.0), GraphPoint(0.0, 0.5)])
            case StateLayoutKind.Fork | StateLayoutKind.Join =>
                let length = min(320.0, max(72.0, Float64(degree[i]) * 40.0 + 16.0))
                let thick = numbers.number("state.forkHeight", state.forkHeight, 8.0)
                let long = numbers.number("state.forkWidth", state.forkWidth, length)
                w = if (stateLayoutHorizontal(direction)) {
                    thick
                } else {
                    long
                }
                h = if (stateLayoutHorizontal(direction)) {
                    long
                } else {
                    thick
                }
            case StateLayoutKind.Note =>
                let marginX = numbers.number("state.noteMargin", state.noteMargin, 12.0)
                let marginY = numbers.number("state.noteMargin", state.noteMargin, 8.0)
                w = label.width + 2.0 * marginX
                h = label.height + 2.0 * marginY
            case StateLayoutKind.Described =>
                h += descriptionGap
                for (line in lines) {
                    w = max(w, line.width + 2.0 * padX)
                    h += max(line.height, rowHeight)
                }
            case _ => ()
        }
        if (!container) {
            w = max(w, if (kind == StateLayoutKind.State) {
                // Fixed StateCommon rect->squareRect->labelHelper applies the
                // explicit floor to the label area, before both side paddings.
                if (options.isConfigExplicit("state.minNodeWidth")) {
                    numbers.number("state.minNodeWidth", state.minNodeWidth, 0.0) + 2.0 * padX
                } else {
                    56.0
                }
            } else if (kind == StateLayoutKind.Described) {
                // rectWithTitle does not use labelHelper.withMinWidth.
                56.0
            } else {
                1.0
            })
            h = max(h, 1.0)
        }
        pad = numbers.number("state.padding", state.padding, pad)
        let strokeWidth = if (kind == StateLayoutKind.Region || kind == StateLayoutKind.NoteGroup ||
            shapeStyle.properties.get("stroke") == Some("none")) {
            0.0
        } else {
            max(0.0, shapeStyle.length("stroke-width").getOrDefault({=> 1.0}))
        }
        let strokeInset = if (sketched) {
            strokeWidth / 2.0
        } else {
            max(0.0, strokeWidth - 1.0) / 2.0
        }
        let labelBoxes = ArrayList<GraphNodeBox>()
        if (kind == StateLayoutKind.Described) {
            labelBoxes.add(stateLayoutLabelInk(label, w / 2.0, padY))
            var at = padY + max(label.height, rowHeight) + descriptionGap
            for (line in lines) {
                labelBoxes.add(stateLayoutLabelInk(line, w / 2.0, at));
                at += max(line.height, rowHeight)
            }
        } else if (kind == StateLayoutKind.Composite) {
            labelBoxes.add(stateLayoutLabelInk(label, w / 2.0, (header - label.height) / 2.0 + titleShift))
        } else if (kind != StateLayoutKind.Start && kind != StateLayoutKind.End && kind != StateLayoutKind.Choice &&
            kind != StateLayoutKind.Fork && kind != StateLayoutKind.Join) {
            labelBoxes.add(stateLayoutLabelInk(label, w / 2.0, h / 2.0 - label.height / 2.0))
        }
        let physical = stateShapePrepare(kind, w, h, groupStyle, shapeStyle, shapePaint, labelBoxes.toArray(),
            rootStyle.font.size, context, endInner, endOuter, radius, styleInputs[i].shape, resolver, shape, theme,
            roughBoxes: {spec => roughBoxes(i, spec)}, sketched: sketched)
        for (message in physical.warnings) {
            if (!seenWarnings.contains(message)) {
                seenWarnings.add(message);
                warnings.add(message)
            }
        }
        let allocation = stateShapeAllocation(physical.spec, shapeInk(i, stateShapeLayoutSpec(physical.spec)))
        let graph = GraphNode(if (kind == StateLayoutKind.Region || kind == StateLayoutKind.NoteGroup) {
            0.0
        } else {
            allocation.width
        }, if (kind == StateLayoutKind.Region || kind == StateLayoutKind.NoteGroup) {
            0.0
        } else {
            allocation.height
        }, parent: parent, container: container, outline: GraphOutline.Rectangle, localDirection: local,
            sideSpan: if (kind == StateLayoutKind.State || kind == StateLayoutKind.Described) {
                max(0.0, (if (stateLayoutHorizontal(stateLayoutEffectiveDirection(data, i, indices))) {
                    h
                } else {
                    w
                }) - 24.0)
            } else {
                0.0
            }, headerWidth: if (kind == StateLayoutKind.Composite) {
                label.width
            } else {
                0.0
            }, headerHeight: header, padding: pad + if (container) {
                strokeInset
            } else {
                0.0
            })
        graphNodes.add(graph)
        nodes.add(
            StateLayoutNode(node, kind, group, shape, shapeStyle, label, lines.toArray(), header, parent, graph, link,
                padY, descriptionGap, rowHeight, radius, startRadius, endInner, endOuter, titleShift, strokeInset,
                styleInputs[i], physical, w, h))
    }
    let edges = ArrayList<StateLayoutEdge>()
    let graphEdges = ArrayList<GraphEdge>()
    let sourceSlots = Array<Int64>(data.nodes.size, {_ => 0});
    let targetSlots = Array<Int64>(data.nodes.size, {_ => 0})
    for (i in 0..data.edges.size) {
        let edge = data.edges[i]
        if (let Some(source) <- indices.get(edge.source)) {
            if (let Some(target) <- indices.get(edge.target)) {
                let element = edgeGroups[i].getOrThrow()
                let style = resolver.resolve(element, inherited: rootStyle)
                stateLayoutStyleWarnings(style, context, warnings, seenWarnings)
                let edgePaint = HashMap<String, String>()
                edgePaint["font-size"] = mermaidJsNumberString(size * 0.875) + "px"
                edgePaint["fill"] = "currentColor"
                edgePaint["text-anchor"] = "middle"
                let text = MermaidStyleElement("text", classes: ["state-edge-label"], attributes: edgePaint,
                    parent: element, index: 3, count: 3)
                let origin = edge.sourceTransition.flatMap({value => value.labelSpan})
                let label = stateLayoutLabel(edge.label ?? "", MermaidLabelRole.Edge, text, style, resolver, options,
                    wrap, origin, reusable.label("edge:${i}"))
                nextLabels["edge:${i}"] = label.prepared.geometry
                let pathInput = HashMap<String, String>()
                pathInput["fill"] = "none"
                pathInput["stroke"] = if (edge.note.isSome()) {
                    theme.border
                } else {
                    theme.line
                }
                pathInput["stroke-width"] = "1"
                let path = MermaidStyleElement("path", classes: ["state-transition"], attributes: pathInput,
                    parent: element, index: 1, count: 3, pendingAttributes: ["d", "transform"])
                let pathStyle = MermaidSvgPaintWork("").resolveGeometry(resolver, path, inherited: style,
                    presentation: pathInput)
                stateLayoutStyleWarnings(pathStyle, context, warnings, seenWarnings)
                let sourcePort = if (edge.note.isSome()) {
                    GraphPort(GraphSide.Auto)
                } else {
                    stateLayoutBarPort(nodes[source].kind, stateLayoutEffectiveDirection(data, source, indices), true,
                        sourceSlots[source], outgoing[source], nodes[source].naturalWidth, nodes[source].naturalHeight)
                }
                let targetPort = if (edge.note.isSome()) {
                    GraphPort(GraphSide.Auto)
                } else {
                    stateLayoutBarPort(nodes[target].kind, stateLayoutEffectiveDirection(data, target, indices), false,
                        targetSlots[target], incoming[target], nodes[target].naturalWidth, nodes[target].naturalHeight)
                }
                if (edge.note.isNone()) {
                    sourceSlots[source]++;
                    targetSlots[target]++
                }
                let graph = GraphEdge(source, target, sourcePort: sourcePort, targetPort: targetPort,
                    targetClearance: if (edge.note.isSome()) {
                        0.0
                    } else {
                        7.0
                    }, labelWidth: if (label.width > 0.0) {
                        label.width + 12.0
                    } else {
                        0.0
                    }, labelHeight: if (label.height > 0.0) {
                        max(label.height, numbers.number("state.labelHeight", state.labelHeight, 0.0)) + 4.0
                    } else {
                        0.0
                    }, curvedBank: edge.note.isNone() && edge.look == "classic" &&
                        !options.isConfigExplicit("flowchart.curve"))
                graphEdges.add(graph);
                edges.add(StateLayoutEdge(edge, graph, label, element, pathStyle, textParent: style))
            }
        }
    }
    let width: ?Float64 = if (let Some(value) <- options.availableWidth) {
        Some(value)
    } else if ((state.useWidth ?? 0.0) > 0.0) {
        state.useWidth
    } else {
        None<Float64>
    }
    var title: ?StateLayoutLabel = None<StateLayoutLabel>
    if (hasTitle) {
        let attributes = HashMap<String, String>()
        attributes["font-weight"] = "700"
        attributes["fill"] = "currentColor"
        attributes["text-anchor"] = "middle"
        let element = MermaidStyleElement("text", classes: ["state-diagram-title"], attributes: attributes, parent: root,
            previousSibling: previous, index: physicalCount, count: physicalCount)
        // Options.title may be a plain caller override; this API does not expose
        // that authorship bit, so never borrow an unrelated metadata title span.
        let span: ?MermaidSourceSpan = None<MermaidSourceSpan>
        let measured = stateLayoutLabel(titleSource, MermaidLabelRole.Title, element, rootStyle, resolver, options,
            4000.0, span, reusable.label("title"))
        nextLabels["title"] = measured.prepared.geometry
        title = Some(measured)
    }
    let graphOptions = GraphLayoutOptions(direction: stateGraphDirection(data.direction),
        layout: state.layout ?? config.layout ?? "dagre",
        nodeSpacing: numbers.number("state.nodeSpacing", state.nodeSpacing.map({value => Float64(value)}), 40.0),
        rankSpacing: numbers.number("state.rankSpacing", state.rankSpacing.map({value => Float64(value)}),
            numbers.edgeGap(state.edgeLengthFactor, 44.0, size)), edgeSpacing: 16.0, padding: 8.0, availableWidth: width,
        preset: config.elk.preset ?? "default",
        nodePlacementStrategy: config.elk.nodePlacementStrategy ?? "BRANDES_KOEPF",
        nodePlacementAlignment: config.elk.nodePlacementAlignment, layeringStrategy: config.elk.layeringStrategy,
        layeringLayerBound: graphSourceLayerBound(config.elk.layeringLayerBound ?? 4.0, Int64(data.nodes.size)),
        cycleBreakingStrategy: config.elk.cycleBreakingStrategy,
        forceNodeModelOrder: config.elk.forceNodeModelOrder ?? false,
        considerModelOrder: config.elk.considerModelOrder ?? "NODES_AND_EDGES",
        mergeEdges: config.elk.mergeEdges ?? false, straightenEdges: config.elk.straightenEdges ?? true,
        lineHops: match (config.elk.lineHops) {
            case Some(MermaidLineHops.Disabled) => "disabled"
            case Some(MermaidLineHops.Gap) => "gap"
            case _ => "arc"
        }, keepEntryNodeOnTop: config.elk.keepEntryNodeOnTop ?? false,
        orientFeedbackEdges: config.elk.orientFeedbackEdges ?? true)
    let originalNodes = graphNodes.toArray()
    let graphEdgeArray = graphEdges.toArray()
    let originalValidation = validateGraphLayout(originalNodes, graphEdgeArray, options: graphOptions)
    if (graphHasErrors(originalValidation)) {
        let invalid = GraphLayoutResult([], [], GraphNodeBox(0.0, 0.0, 0.0, 0.0), diagnostics: originalValidation,
            effectiveDirection: graphOptions.direction)
        return StateLayoutPlan(data, nodes.toArray(), edges.toArray(), invalid, root, rootStyle, resolver, None<String>,
            title, invalid.bounds, GraphPoint(0.0, 0.0), warnings.toArray(), theme, [], [])
    }
    let loopLayout = StateLoopLayout(nodes.toArray(), edges.toArray(), data, indices, originalNodes)
    let graphNodeArray = loopLayout.graphNodes
    let graphKey = graphGeometryIdentity(graphNodeArray, graphEdgeArray, options: graphOptions) + loopLayout.identity()
    let laidOut = reusable.geometry(graphKey).getOrDefault({
        => loopLayout.layout(graphEdgeArray, graphOptions)
    })
    reusable.commit(nextLabels, graphKey, laidOut)
    if (laidOut.nodes.size != nodes.size || laidOut.routes.size != graphEdgeArray.size) {
        return StateLayoutPlan(data, nodes.toArray(), edges.toArray(), laidOut, root, rootStyle, resolver, None<String>,
            title, laidOut.bounds, GraphPoint(0.0, 0.0), warnings.toArray(), theme,
            Array<StateShapePrepared>(nodes.size, {i => nodes[i].preparedShape}),
            Array<GraphPoint>(nodes.size, {_ => GraphPoint(0.0, 0.0)}))
    }
    let physical = ArrayList<StateShapePrepared>();
    let origins = ArrayList<GraphPoint>()
    let preparedNodes = nodes.toArray()
    for (i in 0..preparedNodes.size) {
        let node = preparedNodes[i];
        let box = laidOut.nodes[i]
        let container = node.graph.container
        let naturalW = if (container) {
            max(0.0, box.width - 2.0 * node.strokeInset)
        } else {
            node.naturalWidth
        }
        let naturalH = if (container) {
            max(0.0, box.height - 2.0 * node.strokeInset)
        } else {
            node.naturalHeight
        }
        let before = if (container) {
            stateShapePrepare(node.kind, naturalW, naturalH, node.preparedShape.group, node.preparedShape.shape,
                node.preparedShape.presentation,
                [stateLayoutLabelInk(node.label, naturalW / 2.0,
                    (node.titleHeight - node.label.height) / 2.0 + node.titleShift)], rootStyle.font.size, context,
                node.endInnerRadius, node.endOuterRadius, node.radius, node.styleInput.shape, resolver,
                node.shapeElement, theme, roughBoxes: {spec => roughBoxes(i, spec)},
                sketched: node.preparedShape.spec.sketched)
        } else {
            node.preparedShape
        }
        let allocation = stateShapeAllocation(before.spec, shapeInk(i, stateShapeLayoutSpec(before.spec)))
        let origin = if (container) {
            GraphPoint(box.x + node.strokeInset, box.y + node.strokeInset)
        } else {
            GraphPoint(box.x + (box.width - allocation.width) / 2.0 + allocation.origin.x,
                box.y + (box.height - allocation.height) / 2.0 + allocation.origin.y)
        }
        origins.add(origin)
        for (message in before.warnings) {
            if (!seenWarnings.contains(message)) {
                seenWarnings.add(message);
                warnings.add(message)
            }
        }
        physical.add(before)
    }
    let clipped = stateShapeClipRoutes(Array<StateShapeSpec>(physical.size, {i => physical[i].spec}), origins.toArray(),
        graphEdgeArray, laidOut, clip: shapePort, heldEndpoints: loopLayout.heldEnds)
    let loopGeometry = Array<?StateLoopGeometry>(edges.size, {_ => None<StateLoopGeometry>})
    let loopRoutes = clipped.routes.clone()
    let seenLoops = Array<Int64>(nodes.size, repeat: 0)
    let above = Array<Float64>(nodes.size, repeat: 0.0)
    for (i in 0..edges.size) {
        let edge = edges[i]
        if (edge.graph.source != edge.graph.target) {
            continue
        }
        let node = edge.graph.source
        let spec = physical[node].spec
        let origin = origins[node]
        let box = clipped.nodes[node]
        let center = GraphPoint(box.x + box.width / 2.0, box.y + box.height / 2.0)
        let horizontal = stateLoopHorizontal(data, node, indices)
        let natural = stateCubicLoopGeometry(center, if (nodes[node].graph.container) {
            box.width
        } else {
            nodes[node].naturalWidth
        }, if (nodes[node].graph.container) {
            box.height
        } else {
            nodes[node].naturalHeight
        }, horizontal, seenLoops[node], loopLayout.count[node], loopLayout.totalHeight[node], above[node],
            edge.label.height, edge.label.width)
        let start = shapePort(node, spec, origin, natural.source, GraphPort(GraphSide.Auto))
        let finish = shapePort(node, spec, origin, natural.target, GraphPort(GraphSide.Auto))
        let c1 = GraphPoint(natural.firstControl.x + start.x - natural.source.x,
            natural.firstControl.y + start.y - natural.source.y)
        let c2 = GraphPoint(natural.secondControl.x + finish.x - natural.target.x,
            natural.secondControl.y + finish.y - natural.target.y)
        let loop = StateLoopGeometry(start, c1, c2, finish, natural.labelCenter)
        loopGeometry[i] = loop
        loopRoutes[i] = GraphRoute([start, finish], labelCenter: if (edge.label.width > 0.0) {
            Some(loop.labelCenter)
        } else {
            None<GraphPoint>
        })
        seenLoops[node]++;
        above[node] += edge.label.height
    }
    let geometry = GraphLayoutResult(clipped.nodes, loopRoutes, clipped.bounds, diagnostics: clipped.diagnostics,
        ranks: clipped.ranks, effectiveDirection: clipped.effectiveDirection, effectiveLayout: clipped.effectiveLayout,
        statistics: clipped.statistics)

    let identity = StringBuilder(graphKey)
    identity.append(options.configGeometryIdentity())
    var canReuse = true
    for (node in nodes) {
        let key = node.label.prepared.geometry.geometryIdentity
        canReuse = canReuse && key.isSome()
        identity.append(MermaidTextIdentity.field(key ?? ""))
        for (line in node.descriptions) {
            canReuse = canReuse && line.prepared.geometry.geometryIdentity.isSome()
            identity.append(MermaidTextIdentity.field(line.prepared.geometry.geometryIdentity ?? ""))
        }
    }
    for (edge in edges) {
        canReuse = canReuse && edge.label.prepared.geometry.geometryIdentity.isSome()
        identity.append(MermaidTextIdentity.field(edge.label.prepared.geometry.geometryIdentity ?? ""))
    }
    let gap = numbers.number("state.titleTopMargin", state.titleTopMargin.map({value => Float64(value)}), 12.0)
    let titleWidth = title.map({value => value.width + 16.0}).getOrDefault({=> 0.0})
    let titleHeight = title.map({value => value.height + gap}).getOrDefault({=> 0.0})
    let fullWidth = if (titleWidth > geometry.bounds.width) {
        ceil(titleWidth)
    } else {
        geometry.bounds.width
    }
    let left = geometry.bounds.x - (if (titleWidth > geometry.bounds.width) {
        fullWidth - ceil(geometry.bounds.width)
    } else {
        0.0
    }) / 2.0
    let paintBounds = GraphNodeBox(left, geometry.bounds.y - titleHeight, fullWidth, geometry.bounds.height + titleHeight)
    let titleOrigin = GraphPoint(geometry.bounds.x + geometry.bounds.width / 2.0, geometry.bounds.y - titleHeight + 8.0)
    if (let Some(value) <- title) {
        canReuse = canReuse && value.prepared.geometry.geometryIdentity.isSome()
        identity.append(MermaidTextIdentity.field(value.prepared.geometry.geometryIdentity ?? ""))
    }
    return StateLayoutPlan(data, nodes.toArray(), edges.toArray(), geometry, root, rootStyle, resolver,
        if (canReuse) {
            Some(identity.toString())
        } else {
            None<String>
        }, title, paintBounds, titleOrigin, warnings.toArray(), theme, physical.toArray(), origins.toArray(),
        loops: loopGeometry)
}

// Actual07 routing scope is the endpoints' least common container, not the
// outer diagram direction. Hidden note groups also carry a real local axis.
protected func stateLayoutEdgeDirection(plan: StateLayoutPlan, edge: StateLayoutEdge): GraphDirection {
    let left = ArrayList<Int64>();
    var at = plan.nodes[edge.graph.source].parent
    while (let Some(i) <- at) {
        left.add(i);
        at = plan.nodes[i].parent
    }
    var common: ?Int64 = None<Int64>;
    at = plan.nodes[edge.graph.target].parent
    while (let Some(i) <- at) {
        if (left.contains(i)) {
            common = i
            break
        };
        at = plan.nodes[i].parent
    }
    while (let Some(i) <- common) {
        if (let Some(direction) <- plan.nodes[i].graph.localDirection) {
            return direction
        }
        common = plan.nodes[i].parent
    }
    return plan.geometry.effectiveDirection
}

// Same-pass Core logical ink, with actual text stroke/transform only. The
// standard1px AA canvas padding is not a diagram layout dimension.
protected func stateLayoutLabelInk(label: StateLayoutLabel, x: Float64, y: Float64): GraphNodeBox {
    let prepared = label.prepared;
    let ink = prepared.logicalInkBounds
    let plan = prepared.geometry.styledPlan.getOrThrow()
    var stroke = 0.0
    for (atom in plan.atoms) {
        if (atom.style.readProperty("stroke-ink-enabled") == Some("1")) {
            let width = atom.style.length("stroke-width").getOrDefault({=> 1.0})
            let miter = atom.style.length("stroke-miterlimit").getOrDefault({=> 4.0})
            stroke = max(stroke, max(0.0, width) * max(1.0, miter) / 2.0)
        }
    }
    let left = ink[0] - stroke;
    let top = ink[1] - stroke
    let width = max(0.0, ink[2] - ink[0] + 2.0 * stroke);
    let height = max(0.0, ink[3] - ink[1] + 2.0 * stroke)
    let matrix = if (let Some(transform) <- plan.transform) {
        MermaidAffineTransform(e: -prepared.geometry.contentOffsetX, f: -prepared.geometry.inkPadding)
            .then(transform)
            .then(MermaidAffineTransform(e: prepared.geometry.contentOffsetX, f: prepared.geometry.inkPadding))
    } else {
        MermaidAffineTransform()
    }
    let box = matrix.bounds(left, top, width, height)
    return GraphNodeBox(x + box[0], y + box[1], box[2], box[3])
}
