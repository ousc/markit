// Mindmap geometry and styling adapted from the renderer.
// Copyright (c) 2026 kepano. MIT License.
package mermaid4cj.layout

import std.collection.{ArrayList, HashMap}
import std.math.{ceil, sqrt, cos, sin, abs}
import mermaid4cj.core.*
import std.sync.Mutex

protected func mindmapSizingStyle(options: MermaidRenderOptions): String {
    return if (options.config.mindmap.useMaxWidth ?? true) {
        "max-width:100%;height:auto"
    } else {
        "max-width:none;height:auto"
    }
}

public let MindmapMaxSections: Int64 = 12

public class MindmapLayoutNode {
    public MindmapLayoutNode(
        public let id: String,
        public let label: String,
        public let level: Int64,
        public let parentIndex: Int64,
        public let section: ?Int64,
        public let shape: MindmapNodeShape,
        public let icon: String,
        public let className: String,
        public let cssClasses: String,
        public let padding: Float64,
        public let width: Float64,
        public let height: Float64,
        public let x: Float64,
        public let y: Float64,
        public let labelLines!: Array<String> = [],
        public let prepared!: ?MermaidPreparedLabel = None,
        public let labelElement!: ?MermaidStyleElement = None,
        public let labelInherited!: ?MermaidComputedStyle = None,
        public let authorId!: ?String = None,
        public let shapeStyle!: ?MermaidComputedStyle = None
    ) {}
}

protected class MindmapOutlineRoute {
    protected MindmapOutlineRoute(protected let start: AnchorPoint, protected let end: AnchorPoint,
        protected let bend: Float64) {}
}

public class MindmapLayoutEdge {
    public MindmapLayoutEdge(public let id: String, public let source: String, public let target: String,
        public let depth: Int64, public let section: ?Int64, public let cssClasses: String,
        public let points!: Array<AnchorPoint> = [], public let path!: ?String = None) {}
    protected var outlineRoute: ?MindmapOutlineRoute = None
}

public class MindmapLayoutResult {
    public MindmapLayoutResult(public let width: Float64, public let height: Float64,
        public let nodes: Array<MindmapLayoutNode>, public let edges: Array<MindmapLayoutEdge>,
        protected let down!: Bool = false, protected let warnings!: Array<String> = [],
        protected let rootStyle!: ?MermaidComputedStyle = None,
        protected let outlineOrigin!: ?AnchorPoint = None) {}
}

public class MindmapLayout {
    private let mutex = Mutex()
    private let previousAcross = HashMap<Int64, MermaidMeasuredLabel>()
    private let previousDown = HashMap<Int64, MermaidMeasuredLabel>()
    public MindmapLayout() {}
    private func oldGeometry(index: Int64, down: Bool): ?MermaidMeasuredLabel {
        synchronized(mutex) {
            let previous = if (down) {
                previousDown
            } else {
                previousAcross
            };
            return previous.get(index).map({value => mermaidMeasuredGeometrySnapshot(value)})
        }
    }

    public func layout(diagram: MindmapDiagram, options: MermaidRenderOptions): MindmapLayoutResult {
        var roots: Int64 = 0;
        for (node in diagram.nodes) {
            if (node.parentIndex < 0) {
                roots++
            }
        }
        if (roots > 1) {
            return draw(diagram, options, true)
        }
        let strategy = layoutStrategy(options)
        if (strategy == "tidy-tree") {
            return draw(diagram, options, true)
        }
        let across = draw(diagram, options, false)
        let available = if (options.availableWidth.isSome()) {
            options.availableWidth
        } else {
            options.config.mindmap.useWidth
        }
        if (let Some(width) <- available) {
            if (width > 0.0 && width < 640.0 && across.width > width) {
                let down = draw(diagram, options, true)
                if (down.width < across.width) {
                    return down
                }
            }
        }
        return across
    }
    private func layoutStrategy(options: MermaidRenderOptions): String {
        if (let Some(value) <- options.config.mindmap.layout) {
            return value
        }
        if (options.isConfigExplicit("mindmap.layoutAlgorithm")) {
            return options.config.mindmap.layoutAlgorithm ?? "cose-bilkent"
        }
        return options.config.layout ?? options.config.mindmap.layoutAlgorithm ?? "cose-bilkent"
    }
    private func draw(diagram: MindmapDiagram, options: MermaidRenderOptions, down: Bool): MindmapLayoutResult {
        let n = diagram.nodes.size
        if (n == 0) {
            return MindmapLayoutResult(16.0, 16.0, [], [])
        }
        let children = Array<ArrayList<Int64>>(n, {_ => ArrayList<Int64>()})
        let sections = Array<?Int64>(n, {_ => None})
        let depths = Array<Int64>(n, {_ => 0})
        var section: Int64 = 0
        for (i in 1..n) {
            let parent = diagram.nodes[i].parentIndex
            if (parent == -1) {
                continue
            }
            if (parent < 0 || parent >= i) {
                throw IllegalArgumentException("mindmap.parent: expected an earlier parent for node ${i}")
            }
            children[parent].add(i)
            depths[i] = depths[parent] + 1
            if (diagram.nodes[parent].parentIndex < 0) {
                // Section identities repeat after eleven branches. The
                // shared palette maps each section onto its eight colors.
                sections[i] = Some(section % 11)
                section++
            } else {
                sections[i] = sections[parent]
            }
        }
        let warnings = ArrayList<String>()
        let look = options.config.mindmap.look ?? options.config.look ?? "classic"

        let strategy = layoutStrategy(options)
        if (strategy != "cose-bilkent" && strategy != "tidy-tree") {
            warnings.add(
                "warning mindmap.layout-algorithm: Unsupported external layout algorithm " + strategy +
                    "; native natural tree retained")
        }
        let padding = if (options.isConfigExplicit("mindmap.padding")) {
            options.config.mindmap.padding ?? 8.0
        } else {
            8.0
        }
        if (padding.isNaN() || padding.isInf() || padding < 0.0) {
            throw IllegalArgumentException("mindmap.padding: expected finite nonnegative padding")
        }
        let rootAttrs = HashMap<String, String>();
        rootAttrs["style"] = mindmapSizingStyle(options)
        for (name in ["width", "height", "viewBox"]) {
            rootAttrs[name] = ""
        }
        let root = MermaidStyleElement("svg", id: options.idPrefix,
            classes: [options.classPrefix + "-mindmap", "mermaid4cj-mindmap", "mindmapDiagram"], attributes: rootAttrs,
            pendingAttributeValues: ["width", "height", "viewBox"])
        let resolver = MermaidStyleResolver(options)
        let rootInput = mermaidTextPresentation(options, DiagramKind.Mindmap, MermaidTextRole.RootNode, options.tokens)
        let rootStyle = resolver.resolveThemePresentation(root, properties: rootInput.rootProperties,
            declarations: rootInput.rootDeclarationFacts)
        let theme = options.tokens.resolve(options.cssVariables, variables: rootStyle.properties,
            declarations: rootStyle.specifiedCustomProperties)
        let series = SeriesPalette(options, DiagramKind.Mindmap, currentColor: theme.foreground)
        let available = if (options.availableWidth.isSome()) {
            options.availableWidth
        } else {
            options.config.mindmap.useWidth
        }
        let labels = Array<Array<String>>(n, {_ => []})
        let metadata = mermaidOutputMetadataPlan(options)
        let metadataCount = (if (metadata[0].isSome()) {
            1
        } else {
            0
        }) + (if (metadata[1].isSome()) {
            1
        } else {
            0
        })
        let styleFacet = MermaidStyleElement("style", parent: root, index: metadataCount + 1, count: metadataCount + 2)
        let outer = MermaidStyleElement("g", parent: root, previousSibling: styleFacet, index: metadataCount + 2,
            count: metadataCount + 2)
        let subgraphs = MermaidStyleElement("g", classes: ["subgraphs"], parent: outer, index: 1, count: 4)
        let edgePaths = MermaidStyleElement("g", classes: ["edgePaths"], parent: outer, previousSibling: subgraphs,
            index: 2, count: 4)
        let edgeLabels = MermaidStyleElement("g", classes: ["edgeLabels"], parent: outer, previousSibling: edgePaths,
            index: 3, count: 4)
        let nodeLayer = MermaidStyleElement("g", classes: ["nodes"], parent: outer, previousSibling: edgeLabels,
            index: 4, count: 4)
        let outerStyle = resolver.resolve(outer, inherited: rootStyle)
        let nodeLayerStyle = resolver.resolve(nodeLayer, inherited: outerStyle)
        var previousNode: ?MermaidStyleElement = None
        let prepared = ArrayList<MermaidPreparedLabel>()
        let facets = ArrayList<MermaidStyleElement>()
        let inherited = ArrayList<MermaidComputedStyle>()
        let shapeStyles = ArrayList<MermaidComputedStyle>()
        for (i in 0..n) {
            let node = diagram.nodes[i]
            let names = ArrayList<String>();
            for (value in ["node", "mindmap-node", if (node.parentIndex < 0) {
                "section-root"
            } else {
                "section-${sections[i] ?? 0}"
            }]) {
                names.add(value)
            }
            for (value in node.className.split(" ")) {
                if (!value.isEmpty()) {
                    names.add(value)
                }
            }
            let groupAttributes = HashMap<String, String>()
            if (look != "classic") {
                groupAttributes["data-look"] = look
            }
            let group = MermaidStyleElement("g", id: options.idPrefix + "-mindmap-${i}", classes: names.toArray(),
                attributes: groupAttributes, parent: nodeLayer, previousSibling: previousNode, index: i + 1, count: n)
            let parent = resolver.resolve(group, inherited: nodeLayerStyle)
            previousNode = group
            let role = if (node.parentIndex < 0) { MermaidTextRole.RootNode } else { MermaidTextRole.Node }
            let input = mermaidTextPresentation(options, DiagramKind.Mindmap, role, options.tokens)
            let shapeTag = match (node.shape) {
                case MindmapNodeShape.Circle => "circle";
                case MindmapNodeShape.Hexagon | MindmapNodeShape.Bang => "polygon";
                case MindmapNodeShape.Cloud => "path";
                case _ => "rect"
            }
            let explicitShape = match (node.shape) {
                case MindmapNodeShape.Default => false
                case _ => true
            }
            let centerLabel = !down || explicitShape || node.parentIndex < 0
            let textAttributes = input.properties
            textAttributes["text-anchor"] = if (centerLabel) { "middle" } else { "start" }
            let hasShape = explicitShape || node.parentIndex < 0 || !children[i].isEmpty()
            let shape = MermaidStyleElement(shapeTag, classes: match (node.shape) {
                case MindmapNodeShape.Circle | MindmapNodeShape.Square | MindmapNodeShape.Rounded =>
                    ["basic", "label-container"]
                case _ => ["node-bkg"]
            }, parent: group, index: 1, count: 2)
            let shapePaint = HashMap<String, String>()
            shapePaint["fill"] = if (node.parentIndex < 0) { theme.surface } else { series.color(sections[i] ?? 0) }
            shapePaint["stroke"] = if (node.parentIndex < 0) { theme.border } else { series.color(sections[i] ?? 0) }
            shapePaint["fill-opacity"] = if (node.parentIndex < 0 || look == "neo") { "1" } else { "0.22" }
            shapeStyles.add(resolver.resolve(shape, inherited: parent, presentation: shapePaint))
            let element = MermaidStyleElement("text", classes: ["mindmap-node-label", "nodeLabel"],
                attributes: textAttributes, parent: group, previousSibling: if (hasShape) {
                    Some(shape)
                } else {
                    None
                }, index: if (hasShape) {
                    2
                } else {
                    1
                }, count: if (hasShape) {
                    2
                } else {
                    1
                })
            let wrap = if (node.width > 0.0 && !node.width.isNaN() && !node.width.isInf()) {
                min(node.width, 2000.0)
            } else {
                200.0
            }
            let room = if (down) {
                available
                    .map({width => max(72.0, width - 2.0 * padding - Float64(depths[i]) * 28.0 - 12.0)})
                    .getOrDefault({=> wrap})
            } else {
                wrap
            }
            let label = MermaidLabelLayout.prepareStyled(node.label, MermaidLabelProfile.forKind(DiagramKind.Mindmap),
                element, resolver, measurer: options.textMeasurer, inherited: parent, availableWidth: min(wrap, room),
                fontRevision: options.fontRevision, span: node.labelSpan, reuseGeometry: oldGeometry(i, down),
                presentationDeclarations: input.declarationFacts)
            prepared.add(label);
            facets.add(element);
            inherited.add(parent)
            labels[i] = Array<String>(
                label.geometry.lines.size,
                {
                    row =>
                        let line = StringBuilder();
                        for (run in label.geometry.lines[row].runs) {
                            line.append(run.run.text)
                        };
                        line.toString()
                }
            )
            if (!node.icon.isEmpty()) {
                warnings.add(
                    "warning mindmap.icon-provider: Icon metadata retained; no external icon provider is installed")
            }
        }
        let widths = Array<Float64>(n, {_ => 0.0})
        let heights = Array<Float64>(n, {_ => 0.0})
        for (i in 0..n) {
            let tw = prepared[i].logicalCellWidth
            let th = max(prepared[i].logicalCellHeight, inherited[i].font.size * 1.5)
            let (w, h) = nodeSize(diagram.nodes[i].shape, tw, th, diagram.nodes[i].parentIndex < 0,
                !children[i].isEmpty())
            widths[i] = w
            heights[i] = h
        }
        let extent = Array<Float64>(n, {_ => 0.0})
        let rel = Array<Float64>(n, {_ => 0.0})
        let own = Array<Float64>(n, {_ => 0.0})
        let kids = Array<Float64>(n, {_ => 0.0})
        var reverse = n
        while (reverse > 1) {
            reverse--
            let i = reverse
            if (children[i].isEmpty()) {
                extent[i] = heights[i]
                continue
            }
            let (middle, stacked) = stack(children[i], 0, children[i].size, 8.0, children, heights, extent, rel, own)
            let top = middle - heights[i] / 2.0
            let low = min(0.0, top)
            extent[i] = max(stacked, top + heights[i]) - low
            own[i] = top - low
            kids[i] = -low
        }
        let x = Array<Float64>(n, {_ => 0.0})
        let y = Array<Float64>(n, {_ => 0.0})
        let band = Array<Float64>(n, {_ => 0.0})
        let side = Array<Float64>(n, {_ => 0.0})
        let branches = children[0]
        var total = 0.0
        for (c in branches) {
            total += extent[c]
        }
        var split = branches.size
        var best = 1.0e100
        var right = 0.0
        for (k in 1..branches.size) {
            right += extent[branches[k - 1]]
            let diff = abs64(2.0 * right - total + Float64(2 * k - branches.size) * 28.0)
            if (diff < best) {
                best = diff
                split = k
            }
        }
        for (part in 0..2) {
            let from = if (part == 0) {
                0
            } else {
                split
            }
            let to = if (part == 0) {
                split
            } else {
                branches.size
            }
            if (from >= to) {
                continue
            }
            let (middle, _) = stack(branches, from, to, 28.0, children, heights, extent, rel, own)
            for (k in from..to) {
                let c = branches[k]
                band[c] = rel[c] - middle
                side[c] = if (part == 0) {
                    1.0
                } else {
                    -1.0
                }
            }
        }
        if (down) {
            var row = 0.0
            for (i in 0..n) {
                if (i > 0 && diagram.nodes[i].parentIndex == 0) {
                    row += 10.0
                }
                x[i] = Float64(depths[i]) * 28.0 + widths[i] / 2.0
                y[i] = row
                row += heights[i] + 10.0
            }
        } else {
            y[0] = -heights[0] / 2.0
            for (i in 0..n) {
                if (i > 0) {
                    y[i] = band[i] + own[i]
                }
                for (c in children[i]) {
                    if (i > 0) {
                        side[c] = side[i]
                        band[c] = band[i] + kids[i] + rel[c]
                    }
                    x[c] = x[i] + side[c] * (widths[i] / 2.0 + if (i == 0) {
                        52.0
                    } else {
                        36.0
                    } + widths[c] / 2.0)
                }
            }
        }
        var minX = 0.0
        var maxX = 0.0
        var minY = 0.0
        var maxY = 0.0
        for (i in 0..n) {
            minX = min(minX, x[i] - widths[i] / 2.0)
            maxX = max(maxX, x[i] + widths[i] / 2.0)
            minY = min(minY, y[i])
            maxY = max(maxY, y[i] + heights[i])
        }
        let offsetX = padding - minX
        let offsetY = padding - minY
        let nodes = Array<MindmapLayoutNode>(
            n,
            {
                i =>
                    let node = diagram.nodes[i]
                    let css = if (node.parentIndex < 0) {
                        "mindmap-node section-root section--1"
                    } else {
                        "mindmap-node section-${sections[i].getOrThrow()}"
                    }
                    MindmapLayoutNode("mindmap-${i}", node.label, node.level, node.parentIndex, sections[i], node.shape,
                        node.icon, node.className, css + if (node.className.isEmpty()) {
                            ""
                        } else {
                            " ${node.className}"
                        }, 0.0, widths[i], heights[i], x[i] + offsetX, y[i] + heights[i] / 2.0 + offsetY,
                        labelLines: labels[i], prepared: prepared[i], labelElement: facets[i],
                        labelInherited: inherited[i], authorId: node.id, shapeStyle: shapeStyles[i])
            }
        )
        let trunk = Array<Float64>(n, {_ => 0.0})
        let edgeNodes = ArrayList<Int64>();
        for (i in 1..n) {
            if (diagram.nodes[i].parentIndex >= 0) {
                edgeNodes.add(i)
            }
        }
        let edges = Array<MindmapLayoutEdge>(
            edgeNodes.size,
            {
                k =>
                    let i = edgeNodes[k]
                    let parent = diagram.nodes[i].parentIndex
                    let start = nodes[parent]
                    let end = nodes[i]
                    let dir = side[i]
                    if (down) {
                        let left = start.x - start.width / 2.0
                        let stem = if (parent == 0) {
                            min(max(12.0, start.height / 2.0), 20.0)
                        } else {
                            12.0
                        }
                        let inset = match (start.shape) {
                            case MindmapNodeShape.Cloud => max(stem, start.height * 0.275)
                            case _ => stem
                        }
                        let x1 = left + min(inset, start.width / 2.0)
                        let y1 = if (trunk[parent] == 0.0) {
                            outlineStemStart(start, x1)
                        } else {
                            trunk[parent]
                        }
                        let target = boundary(end, x1, end.y, !children[i].isEmpty())
                        let bend = max(0.0, min(8.0, min(target.x - x1, target.y - y1)))
                        trunk[parent] = target.y - bend
                        let source = AnchorPoint(x1, y1)
                        let endY = target.y
                        let path = "M${x1},${y1}V${endY - bend}Q${x1},${endY} ${x1 + bend},${endY}H${target.x}"
                        let edge = MindmapLayoutEdge("edge_${parent}_${i}", start.id, end.id, depths[i], sections[i],
                            "edge section-edge-${sections[i].getOrThrow()} edge-depth-${depths[i]}",
                            points: [source, target], path: path)
                        edge.outlineRoute = Some(MindmapOutlineRoute(source, target, bend))
                        return edge
                    }
                    let sourcePoint = match (start.shape) {
                        case MindmapNodeShape.Cloud => mindmapCloudBoundary(start.width, start.height, dir, 0.0)
                        case MindmapNodeShape.Bang =>
                            let point = boundary(start, start.x + dir, start.y, !children[parent].isEmpty())
                            AnchorPoint(point.x - start.x, point.y - start.y)
                        case _ => AnchorPoint(dir * start.width / 2.0, 0.0)
                    }
                    let targetPoint = match (end.shape) {
                        case MindmapNodeShape.Cloud => mindmapCloudBoundary(end.width, end.height, -dir, 0.0)
                        case MindmapNodeShape.Bang =>
                            let point = boundary(end, end.x - dir, end.y, !children[i].isEmpty())
                            AnchorPoint(point.x - end.x, point.y - end.y)
                        case _ => AnchorPoint(-dir * end.width / 2.0, 0.0)
                    }
                    MindmapLayoutEdge("edge_${parent}_${i}", start.id, end.id, depths[i], sections[i],
                        "edge section-edge-${sections[i].getOrThrow()} edge-depth-${depths[i]}",
                        points: [AnchorPoint(start.x + sourcePoint.x, start.y + sourcePoint.y),
                            AnchorPoint(end.x + targetPoint.x, end.y + targetPoint.y)])
            }
        )
        synchronized(mutex) {
            let previous = if (down) {
                previousDown
            } else {
                previousAcross
            };
            previous.clear();
            for (i in 0..n) {
                previous[i] = mermaidMeasuredGeometrySnapshot(prepared[i].geometry)
            }
        }
        return MindmapLayoutResult(ceil(maxX - minX + 2.0 * padding), ceil(maxY - minY + 2.0 * padding), nodes, edges,
            down: down, warnings: warnings.toArray(), rootStyle: rootStyle,
            outlineOrigin: if (down) { Some(AnchorPoint(offsetX, offsetY)) } else { None<AnchorPoint> })
    }

    private func outlineStemStart(node: MindmapLayoutNode, x: Float64): Float64 {
        let halfHeight = node.height / 2.0
        let dx = abs(x - node.x)
        return node.y + match (node.shape) {
            case MindmapNodeShape.Circle => sqrt(max(0.0, halfHeight * halfHeight - dx * dx))
            case MindmapNodeShape.Hexagon =>
                min(halfHeight, max(0.0, node.width / 2.0 - dx) * 2.0)
            case MindmapNodeShape.Bang =>
                let column = (x - node.x) / node.width + 0.5
                let vertices = bangOutline()
                var bottom = 0.5
                for (i in 0..vertices.size) {
                    let a = vertices[i]
                    let b = vertices[(i + 1) % vertices.size]
                    if (a.x != b.x && column >= min(a.x, b.x) && column <= max(a.x, b.x)) {
                        bottom = max(bottom, a.y + (b.y - a.y) * (column - a.x) / (b.x - a.x))
                    }
                }
                (bottom - 0.5) * node.height
            case _ => halfHeight
        }
    }

    private func bangOutline(): Array<GraphPoint> {
        Array<GraphPoint>(28, {i =>
            let angle = 3.141592653589793 * Float64(i) / 14.0 - 3.141592653589793 / 2.0
            let radius = if (i % 2 == 0) { 0.5 } else { 0.41 }
            GraphPoint(0.5 + radius * cos(angle), 0.5 + radius * sin(angle))
        })
    }

    // Exact physical boundary for outline ports; the accepted Cloud scalar is
    // reused without changing its producer or the natural bilateral route.
    private func boundary(node: MindmapLayoutNode, tx: Float64, ty: Float64, branch: Bool): AnchorPoint {
        let dx = tx - node.x;
        let dy = ty - node.y
        if ((match(node.shape){case MindmapNodeShape.Cloud=>true;case _=>false})) {
            let p = mindmapCloudBoundary(node.width, node.height, dx, dy);
            return AnchorPoint(node.x + p.x, node.y + p.y)
        }
        let outline = match (node.shape) {
            case MindmapNodeShape.Circle => GraphOutline.Ellipse
            case MindmapNodeShape.Hexagon =>
                let inset = node.height / (4.0 * node.width)
                GraphOutline.Polygon(
                    [GraphPoint(inset, 0.0), GraphPoint(1.0 - inset, 0.0), GraphPoint(1.0, 0.5),
                        GraphPoint(1.0 - inset, 1.0), GraphPoint(inset, 1.0), GraphPoint(0.0, 0.5)])
            case MindmapNodeShape.Bang => GraphOutline.Polygon(bangOutline())
            case _ => GraphOutline.Rectangle
        }
        let box = GraphNodeBox(node.x - node.width / 2.0, node.y - node.height / 2.0, node.width, node.height)
        let point = graphPortPosition(box, outline, GraphPort(GraphSide.Auto), GraphPoint(tx, ty))
        let r = match (node.shape) {
            case MindmapNodeShape.Default =>
                if (branch || node.parentIndex < 0) {
                    node.height / 2.0
                } else {
                    0.0
                }
            case MindmapNodeShape.Rounded => min(12.0, node.height / 2.0)
            case MindmapNodeShape.Square => min(4.0, node.height / 2.0)
            case _ => 0.0
        }
        let px = point.x - node.x;
        let py = point.y - node.y
        if (r <= 0.0 || abs(px) <= node.width / 2.0 - r || abs(py) <= node.height / 2.0 - r) {
            return AnchorPoint(point.x, point.y)
        }
        let qx = if (px < 0.0) {
            -node.width / 2.0 + r
        } else {
            node.width / 2.0 - r
        };
        let qy = if (py < 0.0) {
            -node.height / 2.0 + r
        } else {
            node.height / 2.0 - r
        }
        let a = dx * dx + dy * dy;
        let b = -2.0 * (dx * qx + dy * qy);
        let c = qx * qx + qy * qy - r * r
        if (a == 0.0 || b * b - 4.0 * a * c < 0.0) {
            return AnchorPoint(point.x, point.y)
        }
        let t = (-b + sqrt(b * b - 4.0 * a * c)) / (2.0 * a);
        return AnchorPoint(node.x + dx * t, node.y + dy * t)
    }

    private func stack(list: ArrayList<Int64>, from: Int64, to: Int64, gap: Float64, children: Array<ArrayList<Int64>>,
        heights: Array<Float64>, extent: Array<Float64>, rel: Array<Float64>, own: Array<Float64>): (Float64, Float64) {
        var y = 0.0
        var last = 0.0
        for (k in from..to) {
            let c = list[k]
            rel[c] = y
            let grouped = !children[c].isEmpty() || (k + 1 < to && !children[list[k + 1]].isEmpty())
            last = if (grouped) {
                max(gap, 18.0)
            } else {
                gap
            }
            y += extent[c] + last
        }
        let a = list[from]
        let b = list[to - 1]
        return ((rel[a] + own[a] + heights[a] / 2.0 + rel[b] + own[b] + heights[b] / 2.0) / 2.0, y - last)
    }

    private func nodeSize(shape: MindmapNodeShape, tw: Float64, th: Float64, root: Bool, branch: Bool): (Float64,
        Float64) {
        match (shape) {
            case MindmapNodeShape.Default =>
                if (root) {
                    return (tw + (th + 24.0) / 2.0 + 28.0, th + 24.0)
                }
                return (tw + if (branch) {
                        24.0
                    } else {
                        12.0
                    }, th + if (branch) {
                        6.0
                    } else {
                        0.0
                    })
            case MindmapNodeShape.Circle =>
                let d = max(sqrt(tw * tw + th * th) + 16.0, 44.0)
                return (d, d)
            case MindmapNodeShape.Hexagon => return (tw + 36.0 + (th + 24.0) / 2.0, th + 24.0)
            case MindmapNodeShape.Cloud => return (tw + 68.0, th + 48.0)
            case MindmapNodeShape.Bang => return (tw + 64.0, th + 48.0)
            case _ => return (max(tw + 36.0, 48.0), th + 24.0)
        }
    }

    private func abs64(value: Float64): Float64 {
        return if (value < 0.0) {
            -value
        } else {
            value
        }
    }
}
