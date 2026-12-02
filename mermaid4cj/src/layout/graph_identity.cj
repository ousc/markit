package mermaid4cj.layout

internal func graphDirectionKey(value: GraphDirection): String {
    match (value) {
        case GraphDirection.TB => "TB"
        case GraphDirection.BT => "BT"
        case GraphDirection.LR => "LR"
        case GraphDirection.RL => "RL"
    }
}

internal func graphSideKey(value: GraphSide): String {
    match (value) {
        case GraphSide.Auto => "auto"
        case GraphSide.Top => "top"
        case GraphSide.Right => "right"
        case GraphSide.Bottom => "bottom"
        case GraphSide.Left => "left"
    }
}

internal func graphKeyText(builder: StringBuilder, text: String): Unit {
    builder.append("${text.size}:${text};")
}

internal func graphKeyFloat(builder: StringBuilder, value: Float64): Unit {
    // Default Float64 printing rounds; cache identity must retain every bit.
    builder.append("${value.toBits()};")
}

internal func graphKeyOptionalText(builder: StringBuilder, value: ?String): Unit {
    if (let Some(text) <- value) {
        builder.append("+");
        graphKeyText(builder, text)
    } else {
        builder.append("-;")
    }
}

internal func graphKeyPort(builder: StringBuilder, value: GraphPort): Unit {
    graphKeyText(builder, graphSideKey(value.side));
    graphKeyFloat(builder, value.offset)
}

// No hashing or retained cache here. The consumer composes this unambiguous,
// versioned measured-geometry identity with its semantic and font identities.
public func graphGeometryIdentity(nodes: Array<GraphNode>, edges: Array<GraphEdge>,
    options!: GraphLayoutOptions = GraphLayoutOptions()): String {
    let b = StringBuilder("indexed-graph-v2;")
    b.append("${nodes.size};${edges.size};")
    for (node in nodes) {
        graphKeyFloat(b, node.width);
        graphKeyFloat(b, node.height)
        if (let Some(parent) <- node.parent) {
            b.append("p${parent};")
        } else {
            b.append("p-;")
        }
        b.append("${node.container};")
        match (node.outline) {
            case GraphOutline.Rectangle => b.append("rect;")
            case GraphOutline.Ellipse => b.append("ellipse;")
            case GraphOutline.Polygon(points) =>
                b.append("poly;${points.size};")
                for (point in points) {
                    graphKeyFloat(b, point.x);
                    graphKeyFloat(b, point.y)
                }
        }
        if (let Some(direction) <- node.localDirection) {
            graphKeyText(b, graphDirectionKey(direction))
        } else {
            b.append("-;")
        }
        graphKeyFloat(b, node.headerWidth);
        graphKeyFloat(b, node.headerHeight);
        graphKeyFloat(b, node.padding)
        if (let Some(point) <- node.initialPosition) {
            b.append("+");
            graphKeyFloat(b, point.x);
            graphKeyFloat(b, point.y)
        } else {
            b.append("-;")
        }
        graphKeyOptionalText(b, node.algorithm)
        if (let Some(span) <- node.sideSpan) {
            b.append("+");
            graphKeyFloat(b, span)
        } else {
            b.append("-;")
        }
    }
    for (edge in edges) {
        b.append("${edge.source};${edge.target};${edge.minRankLength};")
        graphKeyFloat(b, edge.labelWidth);
        graphKeyFloat(b, edge.labelHeight)
        graphKeyFloat(b, edge.sourceLabelWidth);
        graphKeyFloat(b, edge.sourceLabelHeight)
        graphKeyFloat(b, edge.targetLabelWidth);
        graphKeyFloat(b, edge.targetLabelHeight);
        graphKeyFloat(b, edge.labelSpacing)
        graphKeyPort(b, edge.sourcePort);
        graphKeyPort(b, edge.targetPort)
        graphKeyFloat(b, edge.targetClearance)
        b.append("${edge.curvedBank};")
    }
    graphKeyText(b, graphDirectionKey(options.direction));
    graphKeyText(b, options.layout);
    graphKeyText(b, options.ranker)
    graphKeyFloat(b, options.nodeSpacing);
    graphKeyFloat(b, options.rankSpacing);
    graphKeyFloat(b, options.edgeSpacing);
    graphKeyFloat(b, options.padding)
    if (let Some(width) <- options.availableWidth) {
        b.append("+");
        graphKeyFloat(b, width)
    } else {
        b.append("-;")
    }
    b.append("${options.allowDirectionAdaptation};")
    graphKeyText(b, options.preset)
    graphKeyOptionalText(b, options.nodePlacementStrategy);
    graphKeyOptionalText(b, options.containerPlacementStrategy)
    graphKeyOptionalText(b, options.nodePlacementAlignment);
    graphKeyOptionalText(b, options.layeringStrategy)
    b.append("${options.layeringLayerBound};")
    graphKeyOptionalText(b, options.cycleBreakingStrategy)
    b.append("${options.forceNodeModelOrder};")
    graphKeyText(b, options.considerModelOrder)
    b.append("${options.mergeEdges};${options.straightenEdges};")
    graphKeyText(b, options.lineHops)
    b.append("${options.keepEntryNodeOnTop};${options.orientFeedbackEdges};${options.seed};${options.alignRankToEdges};")
    graphKeyFloat(b, options.compoundPortSpacing)
    b.append("${options.minimizeFlatCrossings};")
    b.append("${options.orderedRelationPorts};${options.spreadSidePortsFirst};${options.orderContainersByMembers};${options.wideFanTracks};")
    return b.toString()
}
