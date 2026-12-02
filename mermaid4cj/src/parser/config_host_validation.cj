package mermaid4cj.parser

import std.collection.{ArrayList, HashMap}
import mermaid4cj.core.*

internal func mermaidValidatedHostConfig(input: MermaidConfig, diagnostics: ArrayList<MermaidDiagnostic>): MermaidConfig {
    let result = input.snapshot()
    if (let Some(value) <- result.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration theme; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.handDrawnSeed) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.handDrawnSeed = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration handDrawnSeed; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.maxTextSize) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.maxTextSize = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration maxTextSize; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.maxEdges) {
        if (!(value >= 0)) {
            result.maxEdges = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration maxEdges; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.elk.nodePlacementStrategy) {
        if (!((value == "SIMPLE" || value == "NETWORK_SIMPLEX" || value == "LINEAR_SEGMENTS" || value == "BRANDES_KOEPF"))) {
            result.elk.nodePlacementStrategy = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration elk.nodePlacementStrategy; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.elk.nodePlacementAlignment) {
        if (!((value == "NONE" || value == "LEFTUP" || value == "LEFTDOWN" || value == "RIGHTUP" || value == "RIGHTDOWN" ||
            value == "BALANCED"))) {
            result.elk.nodePlacementAlignment = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration elk.nodePlacementAlignment; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.elk.preset) {
        if (!((value == "default" || value == "legacy" || value == "modelOrder" || value == "depthFirst"))) {
            result.elk.preset = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration elk.preset; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.elk.layeringStrategy) {
        if (!((value == "NETWORK_SIMPLEX" || value == "LONGEST_PATH" || value == "LONGEST_PATH_SOURCE" || value ==
            "COFFMAN_GRAHAM" || value == "MIN_WIDTH" || value == "STRETCH_WIDTH" || value == "INTERACTIVE"))) {
            result.elk.layeringStrategy = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration elk.layeringStrategy; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.elk.layeringLayerBound) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.elk.layeringLayerBound = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration elk.layeringLayerBound; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.elk.cycleBreakingStrategy) {
        if (!((value == "GREEDY" || value == "DEPTH_FIRST" || value == "INTERACTIVE" || value == "MODEL_ORDER" ||
            value == "GREEDY_MODEL_ORDER"))) {
            result.elk.cycleBreakingStrategy = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration elk.cycleBreakingStrategy; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.elk.considerModelOrder) {
        if (!((value == "NONE" || value == "NODES_AND_EDGES" || value == "PREFER_EDGES" || value == "PREFER_NODES"))) {
            result.elk.considerModelOrder = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration elk.considerModelOrder; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.securityLevel) {
        if (!((value == "strict" || value == "loose" || value == "antiscript" || value == "sandbox"))) {
            result.securityLevel = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration securityLevel; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.fontSize) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.fontSize = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration fontSize; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.useWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.flowchart.useWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.useWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.flowchart.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.theme; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.flowchart.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration flowchart.look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.titleTopMargin) {
        if (!(value >= 0)) {
            result.flowchart.titleTopMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.titleTopMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.subGraphTitleMargin.top) {
        if (!(value >= 0)) {
            result.flowchart.subGraphTitleMargin.top = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.subGraphTitleMargin.top; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.subGraphTitleMargin.bottom) {
        if (!(value >= 0)) {
            result.flowchart.subGraphTitleMargin.bottom = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.subGraphTitleMargin.bottom; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.diagramPadding) {
        if (!(value >= 0)) {
            result.flowchart.diagramPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.diagramPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.nodeSpacing) {
        if (!(value >= 0)) {
            result.flowchart.nodeSpacing = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.nodeSpacing; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.rankSpacing) {
        if (!(value >= 0)) {
            result.flowchart.rankSpacing = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.rankSpacing; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.curve) {
        if (!((value == "basis" || value == "bumpX" || value == "bumpY" || value == "cardinal" || value == "catmullRom" ||
            value == "linear" || value == "monotoneX" || value == "monotoneY" || value == "natural" || value == "step" ||
            value == "stepAfter" || value == "stepBefore" || value == "rounded"))) {
            result.flowchart.curve = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.curve; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.padding) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.flowchart.padding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.padding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.wrappingWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.flowchart.wrappingWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.wrappingWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.flowchart.minNodeWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.flowchart.minNodeWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration flowchart.minNodeWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.useWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.sequence.useWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.useWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.sequence.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration sequence.theme; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.sequence.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration sequence.look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.activationWidth) {
        if (!(value >= 0)) {
            result.sequence.activationWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.activationWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.diagramMarginX) {
        if (!(value >= 0)) {
            result.sequence.diagramMarginX = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.diagramMarginX; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.diagramMarginY) {
        if (!(value >= 0)) {
            result.sequence.diagramMarginY = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.diagramMarginY; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.actorMargin) {
        if (!(value >= 0)) {
            result.sequence.actorMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.actorMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.width) {
        if (!(value >= 0)) {
            result.sequence.width = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration sequence.width; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.height) {
        if (!(value >= 0)) {
            result.sequence.height = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.height; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.boxMargin) {
        if (!(value >= 0)) {
            result.sequence.boxMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.boxMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.boxTextMargin) {
        if (!(value >= 0)) {
            result.sequence.boxTextMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.boxTextMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.noteMargin) {
        if (!(value >= 0)) {
            result.sequence.noteMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.noteMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.messageMargin) {
        if (!(value >= 0)) {
            result.sequence.messageMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.messageMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.messageAlign) {
        if (!((value == "left" || value == "center" || value == "right"))) {
            result.sequence.messageAlign = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.messageAlign; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.bottomMarginAdj) {
        if (!(value >= 0)) {
            result.sequence.bottomMarginAdj = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.bottomMarginAdj; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.noteAlign) {
        if (!((value == "left" || value == "center" || value == "right"))) {
            result.sequence.noteAlign = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.noteAlign; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.wrapPadding) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.sequence.wrapPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.wrapPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.labelBoxWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.sequence.labelBoxWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.labelBoxWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.labelBoxHeight) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.sequence.labelBoxHeight = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration sequence.labelBoxHeight; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.useWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.classDiagram.useWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration class.useWidth; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.classDiagram.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration class.theme; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.classDiagram.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration class.look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.titleTopMargin) {
        if (!(value >= 0)) {
            result.classDiagram.titleTopMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration class.titleTopMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.dividerMargin) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.classDiagram.dividerMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration class.dividerMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.padding) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.classDiagram.padding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration class.padding; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.textHeight) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.classDiagram.textHeight = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration class.textHeight; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.nodeSpacing) {
        if (!(value >= 0)) {
            result.classDiagram.nodeSpacing = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration class.nodeSpacing; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.rankSpacing) {
        if (!(value >= 0)) {
            result.classDiagram.rankSpacing = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration class.rankSpacing; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.classDiagram.diagramPadding) {
        if (!(value >= 0)) {
            result.classDiagram.diagramPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration class.diagramPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.useWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.er.useWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration er.useWidth; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.er.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration er.theme; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.er.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration er.look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.titleTopMargin) {
        if (!(value >= 0)) {
            result.er.titleTopMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration er.titleTopMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.diagramPadding) {
        if (!(value >= 0)) {
            result.er.diagramPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration er.diagramPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.layoutDirection) {
        if (!((value == "TB" || value == "BT" || value == "LR" || value == "RL"))) {
            result.er.layoutDirection = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration er.layoutDirection; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.minEntityWidth) {
        if (!(value >= 0)) {
            result.er.minEntityWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration er.minEntityWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.minEntityHeight) {
        if (!(value >= 0)) {
            result.er.minEntityHeight = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration er.minEntityHeight; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.entityPadding) {
        if (!(value >= 0)) {
            result.er.entityPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration er.entityPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.nodeSpacing) {
        if (!(value >= 0)) {
            result.er.nodeSpacing = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration er.nodeSpacing; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.rankSpacing) {
        if (!(value >= 0)) {
            result.er.rankSpacing = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration er.rankSpacing; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.er.fontSize) {
        if (!(value >= 0)) {
            result.er.fontSize = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration er.fontSize; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.useWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.gantt.useWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration gantt.useWidth; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.gantt.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration gantt.theme; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.gantt.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration gantt.look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.titleTopMargin) {
        if (!(value >= 0)) {
            result.gantt.titleTopMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.titleTopMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.barHeight) {
        if (!(value >= 0)) {
            result.gantt.barHeight = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.barHeight; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.barGap) {
        if (!(value >= 0)) {
            result.gantt.barGap = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration gantt.barGap; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.topPadding) {
        if (!(value >= 0)) {
            result.gantt.topPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.topPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.rightPadding) {
        if (!(value >= 0)) {
            result.gantt.rightPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.rightPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.leftPadding) {
        if (!(value >= 0)) {
            result.gantt.leftPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.leftPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.gridLineStartPadding) {
        if (!(value >= 0)) {
            result.gantt.gridLineStartPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.gridLineStartPadding; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.fontSize) {
        if (!(value >= 0)) {
            result.gantt.fontSize = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration gantt.fontSize; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.numberSectionStyles) {
        if (!(value >= 0)) {
            result.gantt.numberSectionStyles = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.numberSectionStyles; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.tickInterval) {
        if (!(mermaidTickIntervalValid(value))) {
            result.gantt.tickInterval = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.tickInterval; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.displayMode) {
        if (!((value == "" || value == "compact"))) {
            result.gantt.displayMode = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration gantt.displayMode; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.weekday) {
        if (!((value == "monday" || value == "tuesday" || value == "wednesday" || value == "thursday" || value ==
            "friday" || value == "saturday" || value == "sunday"))) {
            result.gantt.weekday = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration gantt.weekday; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.pie.useWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.pie.useWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration pie.useWidth; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.pie.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.pie.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration pie.theme; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.pie.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.pie.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration pie.look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.pie.textPosition) {
        if (!(!value.isNaN() && !value.isInf() && value >= 0.0 && value <= 1.0)) {
            result.pie.textPosition = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration pie.textPosition; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.pie.donutHole) {
        if (!(!value.isNaN() && !value.isInf() && value >= 0.0 && value <= 0.9)) {
            result.pie.donutHole = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration pie.donutHole; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.pie.legendPosition) {
        if (!((value == "top" || value == "bottom" || value == "left" || value == "right" || value == "center"))) {
            result.pie.legendPosition = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration pie.legendPosition; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.mindmap.useWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.mindmap.useWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration mindmap.useWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.mindmap.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.mindmap.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration mindmap.theme; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.mindmap.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.mindmap.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration mindmap.look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.mindmap.padding) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.mindmap.padding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration mindmap.padding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.mindmap.maxNodeWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.mindmap.maxNodeWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration mindmap.maxNodeWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.useWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.useWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration state.useWidth; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.theme) {
        if (!((value == "default" || value == "base" || value == "dark" || value == "forest" || value == "neutral" ||
            value == "neo" || value == "neo-dark" || value == "redux" || value == "redux-dark" || value == "redux-color" ||
            value == "redux-dark-color" || value == "null"))) {
            result.state.theme = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration state.theme; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.look) {
        if (!((value == "classic" || value == "handDrawn" || value == "neo"))) {
            result.state.look = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration state.look; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.wrappingWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.wrappingWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.wrappingWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.minNodeWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.minNodeWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.minNodeWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.titleTopMargin) {
        if (!(value >= 0)) {
            result.state.titleTopMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.titleTopMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.dividerMargin) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.dividerMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.dividerMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.sizeUnit) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.sizeUnit = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration state.sizeUnit; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.padding) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.padding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration state.padding; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.textHeight) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.textHeight = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.textHeight; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.titleShift) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.titleShift = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.titleShift; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.noteMargin) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.noteMargin = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.noteMargin; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.nodeSpacing) {
        if (!(value >= 0)) {
            result.state.nodeSpacing = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.nodeSpacing; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.rankSpacing) {
        if (!(value >= 0)) {
            result.state.rankSpacing = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.rankSpacing; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.forkWidth) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.forkWidth = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.forkWidth; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.forkHeight) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.forkHeight = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.forkHeight; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.miniPadding) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.miniPadding = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.miniPadding; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.fontSizeFactor) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.fontSizeFactor = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.fontSizeFactor; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.fontSize) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.fontSize = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration state.fontSize; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.labelHeight) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.labelHeight = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.labelHeight; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.edgeLengthFactor) {
        if (!(mermaidFiniteString(value))) {
            result.state.edgeLengthFactor = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.edgeLengthFactor; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.compositTitleSize) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.compositTitleSize = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value",
                    "Invalid host configuration state.compositTitleSize; lower layer retained", MermaidSourceSpan(0, 0),
                    MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.state.radius) {
        if (!(!value.isNaN() && !value.isInf())) {
            result.state.radius = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host configuration state.radius; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.actorFontSize) {
        if (let MermaidCssNumber.Number(number) <- value) {
            if (number.isNaN() || number.isInf()) {
                result.sequence.actorFontSize = None
                diagnostics.add(
                    MermaidDiagnostic("config.host-value",
                        "Non-finite host configuration sequence.actorFontSize; lower layer retained",
                        MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
            }
        }
    }
    if (let Some(value) <- result.sequence.actorFontWeight) {
        if (let MermaidCssNumber.Number(number) <- value) {
            if (number.isNaN() || number.isInf()) {
                result.sequence.actorFontWeight = None
                diagnostics.add(
                    MermaidDiagnostic("config.host-value",
                        "Non-finite host configuration sequence.actorFontWeight; lower layer retained",
                        MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
            }
        }
    }
    if (let Some(value) <- result.sequence.noteFontSize) {
        if (let MermaidCssNumber.Number(number) <- value) {
            if (number.isNaN() || number.isInf()) {
                result.sequence.noteFontSize = None
                diagnostics.add(
                    MermaidDiagnostic("config.host-value",
                        "Non-finite host configuration sequence.noteFontSize; lower layer retained",
                        MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
            }
        }
    }
    if (let Some(value) <- result.sequence.noteFontWeight) {
        if (let MermaidCssNumber.Number(number) <- value) {
            if (number.isNaN() || number.isInf()) {
                result.sequence.noteFontWeight = None
                diagnostics.add(
                    MermaidDiagnostic("config.host-value",
                        "Non-finite host configuration sequence.noteFontWeight; lower layer retained",
                        MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
            }
        }
    }
    if (let Some(value) <- result.sequence.messageFontSize) {
        if (let MermaidCssNumber.Number(number) <- value) {
            if (number.isNaN() || number.isInf()) {
                result.sequence.messageFontSize = None
                diagnostics.add(
                    MermaidDiagnostic("config.host-value",
                        "Non-finite host configuration sequence.messageFontSize; lower layer retained",
                        MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
            }
        }
    }
    if (let Some(value) <- result.sequence.messageFontWeight) {
        if (let MermaidCssNumber.Number(number) <- value) {
            if (number.isNaN() || number.isInf()) {
                result.sequence.messageFontWeight = None
                diagnostics.add(
                    MermaidDiagnostic("config.host-value",
                        "Non-finite host configuration sequence.messageFontWeight; lower layer retained",
                        MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
            }
        }
    }
    if (let Some(value) <- result.sequence.messageFont) {
        if (value.size.isNaN() || value.size.isInf() || value.size <= 0.0 || value.lineHeight.isNaN() ||
            value.lineHeight.isInf() || value.lineHeight <= 0.0 || value.letterSpacing.isNaN() ||
            value.letterSpacing.isInf() || value.baselineShift.isNaN() || value.baselineShift.isInf() || value.weight < 1 ||
            value.weight > 1000) {
            result.sequence.messageFont = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host font sequence.messageFont; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.noteFont) {
        if (value.size.isNaN() || value.size.isInf() || value.size <= 0.0 || value.lineHeight.isNaN() ||
            value.lineHeight.isInf() || value.lineHeight <= 0.0 || value.letterSpacing.isNaN() ||
            value.letterSpacing.isInf() || value.baselineShift.isNaN() || value.baselineShift.isInf() || value.weight < 1 ||
            value.weight > 1000) {
            result.sequence.noteFont = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host font sequence.noteFont; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.sequence.actorFont) {
        if (value.size.isNaN() || value.size.isInf() || value.size <= 0.0 || value.lineHeight.isNaN() ||
            value.lineHeight.isInf() || value.lineHeight <= 0.0 || value.letterSpacing.isNaN() ||
            value.letterSpacing.isInf() || value.baselineShift.isNaN() || value.baselineShift.isInf() || value.weight < 1 ||
            value.weight > 1000) {
            result.sequence.actorFont = None
            diagnostics.add(
                MermaidDiagnostic("config.host-value", "Invalid host font sequence.actorFont; lower layer retained",
                    MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
        }
    }
    if (let Some(value) <- result.gantt.sectionFontSize) {
        if (let MermaidCssNumber.Number(number) <- value) {
            if (number.isNaN() || number.isInf()) {
                result.gantt.sectionFontSize = None
                diagnostics.add(
                    MermaidDiagnostic("config.host-value",
                        "Non-finite host configuration gantt.sectionFontSize; lower layer retained",
                        MermaidSourceSpan(0, 0), MermaidDiagnosticSeverity.Warning))
            }
        }
    }
    if (let Some(variables) <- result.themeVariables) {
        let accepted = HashMap<String, MermaidThemeValue>()
        for ((name, value) in variables) {
            var valid = true
            if (let MermaidThemeValue.Number(number) <- value) {
                valid = !number.isNaN() && !number.isInf()
            }
            if (valid) {
                accepted[name] = value
            } else {
                diagnostics.add(
                    MermaidDiagnostic("config.host-value", "Non-finite theme variable " + name, MermaidSourceSpan(0, 0),
                        MermaidDiagnosticSeverity.Warning))
            }
        }
        result.themeVariables = Some(accepted)
    }
    // Host font warnings have no source location. SourceContext formats them
    // from its existing immutable original Host snapshot without a fake span.
    return result
}
