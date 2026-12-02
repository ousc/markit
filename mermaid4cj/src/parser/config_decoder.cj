package mermaid4cj.parser

import std.collection.{ArrayList, HashMap, HashSet}
import std.convert.*
import mermaid4cj.core.*

// Exhaustive scalar dispatch generated from the frozen schema ledger.
internal class MermaidConfigDecoder {
    let diagnostics: ArrayList<MermaidDiagnostic>
    let span: (Int64, Int64) -> MermaidSourceSpan
    let secure: Array<String>
    let declarations: HashMap<String, MermaidConfigDeclaration>
    let origin: MermaidConfigOrigin
    let visited = HashSet<Int64>()
    MermaidConfigDecoder(diagnostics: ArrayList<MermaidDiagnostic>, span: (Int64, Int64) -> MermaidSourceSpan,
        secure: Array<String>,
        declarations!: HashMap<String, MermaidConfigDeclaration> = HashMap<String, MermaidConfigDeclaration>(),
        origin!: MermaidConfigOrigin = MermaidConfigOrigin.Host) {
        this.diagnostics = diagnostics
        this.span = span
        this.secure = secure
        this.declarations = declarations
        this.origin = origin
    }
    func declare(path: String, value: MermaidInputValue): Unit {
        declarations[path] = MermaidConfigDeclaration(origin, path, span: Some(span(value.start, value.end)))
    }
    func warning(code: String, message: String, value: MermaidInputValue): Unit {
        diagnostics.add(MermaidDiagnostic(code, message, span(value.start, value.end), MermaidDiagnosticSeverity.Warning))
    }
    func resolved(value: MermaidInputValue): ?MermaidInputValue {
        var item = value;
        let seen = ArrayList<MermaidInputValue>()
        while (item.kind == 6) {
            for (previous in seen) {
                if (refEq(previous, item)) {
                    warning("config.alias-cycle", "Cyclic YAML alias cannot be a finite configuration value", value);
                    return None
                }
            }
            seen.add(item)
            if (let Some(target) <- item.target) {
                item = target
            } else {
                return None
            }
        }
        return Some(item)
    }
    func known(path: String): Bool {
        match (path) {
            case "theme" => return true
            case "themeVariables" => return true
            case "themeCSS" => return true
            case "look" => return true
            case "handDrawnSeed" => return true
            case "layout" => return true
            case "maxTextSize" => return true
            case "maxEdges" => return true
            case "elk.mergeEdges" => return true
            case "elk.nodePlacementStrategy" => return true
            case "elk.nodePlacementAlignment" => return true
            case "elk.preset" => return true
            case "elk.straightenEdges" => return true
            case "elk.lineHops" => return true
            case "elk.layeringStrategy" => return true
            case "elk.layeringLayerBound" => return true
            case "elk.cycleBreakingStrategy" => return true
            case "elk.forceNodeModelOrder" => return true
            case "elk.considerModelOrder" => return true
            case "elk.keepEntryNodeOnTop" => return true
            case "elk.orientFeedbackEdges" => return true
            case "darkMode" => return true
            case "htmlLabels" => return true
            case "fontFamily" => return true
            case "altFontFamily" => return true
            case "securityLevel" => return true
            case "arrowMarkerAbsolute" => return true
            case "secure" => return true
            case "deterministicIds" => return true
            case "deterministicIDSeed" => return true
            case "wrap" => return true
            case "fontSize" => return true
            case "markdownAutoWrap" => return true
            case "suppressErrorRendering" => return true
            case "flowchart.useWidth" => return true
            case "flowchart.useMaxWidth" => return true
            case "flowchart.theme" => return true
            case "flowchart.look" => return true
            case "flowchart.layout" => return true
            case "flowchart.titleTopMargin" => return true
            case "flowchart.subGraphTitleMargin.top" => return true
            case "flowchart.subGraphTitleMargin.bottom" => return true
            case "flowchart.arrowMarkerAbsolute" => return true
            case "flowchart.diagramPadding" => return true
            case "flowchart.htmlLabels" => return true
            case "flowchart.nodeSpacing" => return true
            case "flowchart.rankSpacing" => return true
            case "flowchart.curve" => return true
            case "flowchart.padding" => return true
            case "flowchart.wrappingWidth" => return true
            case "flowchart.minNodeWidth" => return true
            case "flowchart.inheritDir" => return true
            case "sequence.useWidth" => return true
            case "sequence.useMaxWidth" => return true
            case "sequence.theme" => return true
            case "sequence.look" => return true
            case "sequence.layout" => return true
            case "sequence.arrowMarkerAbsolute" => return true
            case "sequence.hideUnusedParticipants" => return true
            case "sequence.activationWidth" => return true
            case "sequence.diagramMarginX" => return true
            case "sequence.diagramMarginY" => return true
            case "sequence.actorMargin" => return true
            case "sequence.width" => return true
            case "sequence.height" => return true
            case "sequence.boxMargin" => return true
            case "sequence.boxTextMargin" => return true
            case "sequence.noteMargin" => return true
            case "sequence.messageMargin" => return true
            case "sequence.messageAlign" => return true
            case "sequence.mirrorActors" => return true
            case "sequence.forceMenus" => return true
            case "sequence.bottomMarginAdj" => return true
            case "sequence.rightAngles" => return true
            case "sequence.showSequenceNumbers" => return true
            case "sequence.actorFontSize" => return true
            case "sequence.actorFontFamily" => return true
            case "sequence.actorFontWeight" => return true
            case "sequence.noteFontSize" => return true
            case "sequence.noteFontFamily" => return true
            case "sequence.noteFontWeight" => return true
            case "sequence.noteAlign" => return true
            case "sequence.messageFontSize" => return true
            case "sequence.messageFontFamily" => return true
            case "sequence.messageFontWeight" => return true
            case "sequence.wrap" => return true
            case "sequence.wrapPadding" => return true
            case "sequence.labelBoxWidth" => return true
            case "sequence.labelBoxHeight" => return true
            case "sequence.messageFont" => return true
            case "sequence.noteFont" => return true
            case "sequence.actorFont" => return true
            case "class.useWidth" => return true
            case "class.useMaxWidth" => return true
            case "class.theme" => return true
            case "class.look" => return true
            case "class.layout" => return true
            case "class.titleTopMargin" => return true
            case "class.arrowMarkerAbsolute" => return true
            case "class.dividerMargin" => return true
            case "class.padding" => return true
            case "class.textHeight" => return true
            case "class.nodeSpacing" => return true
            case "class.rankSpacing" => return true
            case "class.diagramPadding" => return true
            case "class.htmlLabels" => return true
            case "class.hideEmptyMembersBox" => return true
            case "class.hierarchicalNamespaces" => return true
            case "er.useWidth" => return true
            case "er.useMaxWidth" => return true
            case "er.theme" => return true
            case "er.look" => return true
            case "er.layout" => return true
            case "er.titleTopMargin" => return true
            case "er.diagramPadding" => return true
            case "er.layoutDirection" => return true
            case "er.minEntityWidth" => return true
            case "er.minEntityHeight" => return true
            case "er.entityPadding" => return true
            case "er.nodeSpacing" => return true
            case "er.rankSpacing" => return true
            case "er.stroke" => return true
            case "er.fill" => return true
            case "er.fontSize" => return true
            case "gantt.useWidth" => return true
            case "gantt.useMaxWidth" => return true
            case "gantt.theme" => return true
            case "gantt.look" => return true
            case "gantt.layout" => return true
            case "gantt.titleTopMargin" => return true
            case "gantt.barHeight" => return true
            case "gantt.barGap" => return true
            case "gantt.topPadding" => return true
            case "gantt.rightPadding" => return true
            case "gantt.leftPadding" => return true
            case "gantt.gridLineStartPadding" => return true
            case "gantt.fontSize" => return true
            case "gantt.sectionFontSize" => return true
            case "gantt.numberSectionStyles" => return true
            case "gantt.axisFormat" => return true
            case "gantt.tickInterval" => return true
            case "gantt.topAxis" => return true
            case "gantt.displayMode" => return true
            case "gantt.weekday" => return true
            case "pie.useWidth" => return true
            case "pie.useMaxWidth" => return true
            case "pie.theme" => return true
            case "pie.look" => return true
            case "pie.layout" => return true
            case "pie.textPosition" => return true
            case "pie.donutHole" => return true
            case "pie.legendPosition" => return true
            case "pie.highlightSlice" => return true
            case "mindmap.useWidth" => return true
            case "mindmap.useMaxWidth" => return true
            case "mindmap.theme" => return true
            case "mindmap.look" => return true
            case "mindmap.layout" => return true
            case "mindmap.padding" => return true
            case "mindmap.maxNodeWidth" => return true
            case "mindmap.layoutAlgorithm" => return true
            case "state.useWidth" => return true
            case "state.useMaxWidth" => return true
            case "state.theme" => return true
            case "state.look" => return true
            case "state.layout" => return true
            case "state.wrappingWidth" => return true
            case "state.minNodeWidth" => return true
            case "state.titleTopMargin" => return true
            case "state.arrowMarkerAbsolute" => return true
            case "state.dividerMargin" => return true
            case "state.sizeUnit" => return true
            case "state.padding" => return true
            case "state.textHeight" => return true
            case "state.titleShift" => return true
            case "state.noteMargin" => return true
            case "state.nodeSpacing" => return true
            case "state.rankSpacing" => return true
            case "state.forkWidth" => return true
            case "state.forkHeight" => return true
            case "state.miniPadding" => return true
            case "state.fontSizeFactor" => return true
            case "state.fontSize" => return true
            case "state.labelHeight" => return true
            case "state.edgeLengthFactor" => return true
            case "state.compositTitleSize" => return true
            case "state.radius" => return true
            case _ => return false
        }
    }
    private func isFamilySetting(path: String): Bool {
        if (path.startsWith("treeView.filenameIcons.") || path.startsWith("treeView.extensionIcons.") ||
            path.startsWith("sankey.nodeColors.")) {
            return true
        }
        let split = path.lastIndexOf(".")
        if (split.isNone()) { return false }
        let at = split.getOrThrow()
        let name = path[at + 1..]
        match (path[..at]) {
            case "architecture" => ["iconSize", "fontSize", "padding"].contains(name)
            case "gitGraph" => ["mainBranchName", "mainBranchOrder", "showBranches", "showCommitLabel", "rotateCommitLabel", "parallelCommits"].contains(name)
            case "xyChart" => ["width", "height", "chartOrientation", "showTitle", "showLegend", "showDataLabel"].contains(name)
            case "xyChart.xAxis" | "xyChart.yAxis" => ["showLabel", "showTitle", "showTick", "showAxisLine"].contains(name)
            case "timeline" => ["disableMulticolor"].contains(name)
            case "block" => ["padding"].contains(name)
            case "usecase" => ["nodeSpacing", "rankSpacing", "useMaxWidth"].contains(name)
            case "agentflow" => ["wrappingWidth", "minNodeWidth", "nodeSpacing", "rankSpacing"].contains(name)
            case "sankey" => ["width", "height", "nodeWidth", "nodePadding", "showValues", "prefix", "suffix",
                "labelStyle", "nodeAlignment", "linkColor"].contains(name)
            case "packet" => ["bitsPerRow", "rowHeight", "bitWidth", "paddingX", "paddingY", "showBits", "bitOrder"].contains(name)
            case "radar" => ["width", "height", "axisScaleFactor", "axisLabelFactor", "curveTension", "marginLeft",
                "marginRight", "marginTop", "marginBottom"].contains(name)
            case "treemap" => ["diagramPadding", "nodeWidth", "nodeHeight", "showValues", "valueFormat", "padding"].contains(name)
            case "treeView" => ["showIcons", "defaultIconPack", "paddingX", "paddingY", "rowIndent", "lineThickness"].contains(name)
            case "railroad" => ["fontSize", "padding", "horizontalSeparation", "verticalSeparation", "arcRadius", "showMarkers", "markerRadius", "strokeWidth"].contains(name)
            case "kanban" => ["sectionWidth", "ticketBaseUrl"].contains(name)
            case "quadrantChart" => ["titleFontSize", "quadrantLabelFontSize", "xAxisLabelFontSize", "yAxisLabelFontSize", "pointLabelFontSize", "chartWidth", "chartHeight", "quadrantPadding", "xAxisLabelPadding", "yAxisLabelPadding", "titlePadding", "xAxisPosition", "yAxisPosition", "quadrantTextTopPadding", "pointRadius", "pointTextPadding"].contains(name)
            case _ => false
        }
    }
    func unknown(path: String, raw: MermaidInputValue): Unit {
        let outside = path.split(".")[0]
        if (outside == "agentflow" || outside == "architecture" || outside == "block" || outside == "c4" || outside ==
            "cynefin" || outside == "eventmodeling" || outside == "gitGraph" || outside == "ishikawa" || outside ==
            "journey" || outside == "kanban" || outside == "packet" || outside == "quadrantChart" || outside == "radar" ||
            outside == "railroad" || outside == "requirement" || outside == "sankey" || outside == "swimlane" ||
            outside == "timeline" || outside == "treeView" || outside == "usecase" || outside == "venn" || outside ==
            "wardley-beta" || outside == "xyChart") {
            warning("config.other-kind", "Configuration belongs to an unselected diagram family: " + path, raw)
        } else {
            warning("config.unknown", "Unknown or host-only configuration key retained in original source: " + path, raw)
        }
    }
    func number(value: MermaidInputValue): ?Float64 {
        if (value.kind != 2) {
            return None
        }
        try {
            let result = mermaidInputNumber(value);
            if (!result.isNaN() && !result.isInf()) {
                return Some(result)
            }
        } catch (_: Exception) {
            ()
        }
        return None
    }
    func decode(value: MermaidInputValue): MermaidConfig {
        let result = MermaidConfig()
        walk(value, "", result, ArrayList<MermaidInputValue>())
        return result
    }
    func walk(raw: MermaidInputValue, path: String, result: MermaidConfig, ancestors: ArrayList<MermaidInputValue>): Unit {
        let found = resolved(raw);
        if (found.isNone()) {
            return
        };
        let value = found.getOrThrow()
        if (path == "" || path == "elk" || path == "flowchart" || path == "sequence" || path == "class" || path == "er" ||
            ["railroad", "treeView", "treeView.filenameIcons", "treeView.extensionIcons", "usecase", "agentflow",
             "sankey", "sankey.nodeColors", "packet", "radar", "treemap"].contains(path) ||
            ["architecture","gitGraph","xyChart","xyChart.xAxis","xyChart.yAxis","timeline","block","kanban","quadrantChart"].contains(path) ||
            path == "gantt" || path == "pie" || path == "mindmap" || path == "state" || path ==
            "flowchart.subGraphTitleMargin") {
            if (value.kind != 4) {
                warning("config.type", "Expected configuration mapping at " + path, raw);
                return
            }
            for (previous in ancestors) {
                if (refEq(previous, value)) {
                    warning("config.alias-cycle", "Cyclic configuration mapping", raw);
                    return
                }
            }
            ancestors.add(value)
            for ((name, child) in value.fields) {
                let childPath = if (path.isEmpty()) {
                    name
                } else {
                    path + "." + name
                }
                var blocked = name == "secure"
                if (path.isEmpty()) {
                    for (key in secure) {
                        if (name == key) {
                            blocked = true
                        }
                    }
                }
                if (blocked) {
                    warning("config.secure", "Source cannot override host secure key " + childPath, child)
                } else {
                    walk(child, childPath, result, ancestors)
                }
            }
            ancestors.remove(at: ancestors.size - 1);
            return
        }
        if (isFamilySetting(path)) {
            if (value.kind == 0) { return }
            if (value.kind == 1) {
                result.familySettings[path] = MermaidThemeValue.Text(value.text)
            } else if (value.kind == 3) {
                result.familySettings[path] = MermaidThemeValue.Flag(value.flag)
            } else if (let Some(numeric) <- number(value)) {
                result.familySettings[path] = MermaidThemeValue.Number(numeric)
            } else {
                warning("config.type", "Expected finite scalar at " + path, raw)
                return
            }
            declare(path, raw)
            return
        }
        if (value.kind == 0) {
            if (!known(path)) {
                unknown(path, raw);
                return
            }
            // JSON null is an absent override, not the distinct valid string "null".
            // Reject only these nonnullable theme enums and the existing forceMenus Bool;
            // other known-null compatibility behavior remains unchanged.
            if (path == "theme" || path.endsWith(".theme") || path == "sequence.forceMenus") {
                warning("config.value", "Invalid type, enum or numeric boundary for " + path + "; lower layer retained",
                    raw)
            }
            return
        }
        var accepted = false
        match (path) {
            case "theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.theme = Some(value.text)
                    accepted = true
                }
            case "themeVariables" =>
                if (value.kind == 4) {
                    let variables = HashMap<String, MermaidThemeValue>()
                    for ((name, rawEntry) in value.fields) {
                        if (let Some(entry) <- resolved(rawEntry)) {
                            if (name == "xyChart" && entry.kind == 4) {
                                for ((key, rawColor) in entry.fields) {
                                    if (key == "plotColorPalette" && let Some(color) <- resolved(rawColor) && color.kind == 1) {
                                        variables["xyChart." + key] = MermaidThemeValue.Text(color.text)
                                        declare("themeVariables.xyChart." + key, rawColor)
                                    } else {
                                        warning("config.theme-variable", "Unknown or invalid xyChart palette setting: " + key, rawColor)
                                    }
                                }
                                continue
                            }
                            if (mermaidIsOutputColorKey(name) && (entry.kind != 1 ||
                                mermaidOutputColorStatus(entry.text) < 0)) {
                                warning("config.color",
                                    "Invalid color for themeVariables." + name + "; lower layer retained", rawEntry)
                                continue
                            }
                            if (entry.kind == 1) {
                                variables[name] = MermaidThemeValue.Text(entry.text)
                                declare("themeVariables." + name, rawEntry)
                            } else if (entry.kind == 3) {
                                variables[name] = MermaidThemeValue.Flag(entry.flag)
                                declare("themeVariables." + name, rawEntry)
                            } else if (let Some(numeric) <- number(entry)) {
                                variables[name] = MermaidThemeValue.Number(numeric)
                                declare("themeVariables." + name, rawEntry)
                            } else {
                                warning("config.theme-variable", "Theme variable must be a finite scalar: " + name,
                                    rawEntry)
                            }
                        }
                    }
                    result.themeVariables = Some(variables)
                    accepted = true
                }
            case "themeCSS" =>
                if (value.kind == 1) {
                    result.themeCSS = Some(value.text)
                    accepted = true
                }
            case "look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.look = Some(value.text)
                    accepted = true
                }
            case "handDrawnSeed" =>
                if (let Some(numeric) <- number(value)) {
                    result.handDrawnSeed = Some(numeric)
                    accepted = true
                }
            case "layout" =>
                if (value.kind == 1) {
                    result.layout = Some(value.text)
                    accepted = true
                }
            case "maxTextSize" =>
                if (let Some(numeric) <- number(value)) {
                    result.maxTextSize = Some(numeric)
                    accepted = true
                }
            case "maxEdges" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.maxEdges = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "elk.mergeEdges" =>
                if (value.kind == 3) {
                    result.elk.mergeEdges = Some(value.flag)
                    accepted = true
                }
            case "elk.nodePlacementStrategy" =>
                if (value.kind == 1 && (value.text == "SIMPLE" || value.text == "NETWORK_SIMPLEX" || value.text ==
                    "LINEAR_SEGMENTS" || value.text == "BRANDES_KOEPF")) {
                    result.elk.nodePlacementStrategy = Some(value.text)
                    accepted = true
                }
            case "elk.nodePlacementAlignment" =>
                if (value.kind == 1 && (value.text == "NONE" || value.text == "LEFTUP" || value.text == "LEFTDOWN" ||
                    value.text == "RIGHTUP" || value.text == "RIGHTDOWN" || value.text == "BALANCED")) {
                    result.elk.nodePlacementAlignment = Some(value.text)
                    accepted = true
                }
            case "elk.preset" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "legacy" || value.text == "modelOrder" ||
                    value.text == "depthFirst")) {
                    result.elk.preset = Some(value.text)
                    accepted = true
                }
            case "elk.straightenEdges" =>
                if (value.kind == 3) {
                    result.elk.straightenEdges = Some(value.flag)
                    accepted = true
                }
            case "elk.lineHops" =>
                if (value.kind == 3) {
                    result.elk.lineHops = Some(if (value.flag) {
                        MermaidLineHops.Arc
                    } else {
                        MermaidLineHops.Disabled
                    })
                    accepted = true
                } else if (value.kind == 1 && (value.text == "arc" || value.text == "gap")) {
                    result.elk.lineHops = Some(if (value.text == "arc") {
                        MermaidLineHops.Arc
                    } else {
                        MermaidLineHops.Gap
                    })
                    accepted = true
                }
            case "elk.layeringStrategy" =>
                if (value.kind == 1 && (value.text == "NETWORK_SIMPLEX" || value.text == "LONGEST_PATH" || value.text ==
                    "LONGEST_PATH_SOURCE" || value.text == "COFFMAN_GRAHAM" || value.text == "MIN_WIDTH" ||
                    value.text == "STRETCH_WIDTH" || value.text == "INTERACTIVE")) {
                    result.elk.layeringStrategy = Some(value.text)
                    accepted = true
                }
            case "elk.layeringLayerBound" =>
                if (let Some(numeric) <- number(value)) {
                    result.elk.layeringLayerBound = Some(numeric)
                    accepted = true
                }
            case "elk.cycleBreakingStrategy" =>
                if (value.kind == 1 && (value.text == "GREEDY" || value.text == "DEPTH_FIRST" || value.text ==
                    "INTERACTIVE" || value.text == "MODEL_ORDER" || value.text == "GREEDY_MODEL_ORDER")) {
                    result.elk.cycleBreakingStrategy = Some(value.text)
                    accepted = true
                }
            case "elk.forceNodeModelOrder" =>
                if (value.kind == 3) {
                    result.elk.forceNodeModelOrder = Some(value.flag)
                    accepted = true
                }
            case "elk.considerModelOrder" =>
                if (value.kind == 1 && (value.text == "NONE" || value.text == "NODES_AND_EDGES" || value.text ==
                    "PREFER_EDGES" || value.text == "PREFER_NODES")) {
                    result.elk.considerModelOrder = Some(value.text)
                    accepted = true
                }
            case "elk.keepEntryNodeOnTop" =>
                if (value.kind == 3) {
                    result.elk.keepEntryNodeOnTop = Some(value.flag)
                    accepted = true
                }
            case "elk.orientFeedbackEdges" =>
                if (value.kind == 3) {
                    result.elk.orientFeedbackEdges = Some(value.flag)
                    accepted = true
                }
            case "darkMode" =>
                if (value.kind == 3) {
                    result.darkMode = Some(value.flag)
                    accepted = true
                }
            case "htmlLabels" =>
                if (value.kind == 3) {
                    result.htmlLabels = Some(value.flag)
                    accepted = true
                }
            case "fontFamily" =>
                if (value.kind == 1) {
                    result.fontFamily = Some(value.text)
                    accepted = true
                }
            case "altFontFamily" =>
                if (value.kind == 1) {
                    result.altFontFamily = Some(value.text)
                    accepted = true
                }
            case "securityLevel" =>
                if (value.kind == 1 && (value.text == "strict" || value.text == "loose" || value.text == "antiscript" ||
                    value.text == "sandbox")) {
                    result.securityLevel = Some(value.text)
                    accepted = true
                }
            case "arrowMarkerAbsolute" =>
                if (value.kind == 3) {
                    result.arrowMarkerAbsolute = Some(value.flag)
                    accepted = true
                }
            case "secure" =>
                if (value.kind == 5) {
                    let strings = ArrayList<String>();
                    var valid = true;
                    for (rawItem in value.items) {
                        if (let Some(item) <- resolved(rawItem)) {
                            if (item.kind == 1) {
                                strings.add(item.text)
                            } else {
                                valid = false
                            }
                        } else {
                            valid = false
                        }
                    };
                    if (valid) {
                        result.secure = Some(strings.toArray())
                        accepted = true
                    }
                }
            case "deterministicIds" =>
                if (value.kind == 3) {
                    result.deterministicIds = Some(value.flag)
                    accepted = true
                }
            case "deterministicIDSeed" =>
                if (value.kind == 1) {
                    result.deterministicIDSeed = Some(value.text)
                    accepted = true
                }
            case "wrap" =>
                if (value.kind == 3) {
                    result.wrap = Some(value.flag)
                    accepted = true
                }
            case "fontSize" =>
                if (let Some(numeric) <- number(value)) {
                    result.fontSize = Some(numeric)
                    accepted = true
                }
            case "markdownAutoWrap" =>
                if (value.kind == 3) {
                    result.markdownAutoWrap = Some(value.flag)
                    accepted = true
                }
            case "suppressErrorRendering" =>
                if (value.kind == 3) {
                    result.suppressErrorRendering = Some(value.flag)
                    accepted = true
                }
            case "flowchart.useWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.flowchart.useWidth = Some(numeric)
                    accepted = true
                }
            case "flowchart.useMaxWidth" =>
                if (value.kind == 3) {
                    result.flowchart.useMaxWidth = Some(value.flag)
                    accepted = true
                }
            case "flowchart.theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.flowchart.theme = Some(value.text)
                    accepted = true
                }
            case "flowchart.look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.flowchart.look = Some(value.text)
                    accepted = true
                }
            case "flowchart.layout" =>
                if (value.kind == 1) {
                    result.flowchart.layout = Some(value.text)
                    accepted = true
                }
            case "flowchart.titleTopMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.flowchart.titleTopMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "flowchart.subGraphTitleMargin.top" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.flowchart.subGraphTitleMargin.top = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "flowchart.subGraphTitleMargin.bottom" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.flowchart.subGraphTitleMargin.bottom = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "flowchart.arrowMarkerAbsolute" =>
                if (value.kind == 3) {
                    result.flowchart.arrowMarkerAbsolute = Some(value.flag)
                    accepted = true
                }
            case "flowchart.diagramPadding" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.flowchart.diagramPadding = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "flowchart.htmlLabels" =>
                if (value.kind == 3) {
                    result.flowchart.htmlLabels = Some(value.flag)
                    accepted = true
                }
            case "flowchart.nodeSpacing" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.flowchart.nodeSpacing = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "flowchart.rankSpacing" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.flowchart.rankSpacing = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "flowchart.curve" =>
                if (value.kind == 1 && (value.text == "basis" || value.text == "bumpX" || value.text == "bumpY" ||
                    value.text == "cardinal" || value.text == "catmullRom" || value.text == "linear" || value.text ==
                    "monotoneX" || value.text == "monotoneY" || value.text == "natural" || value.text == "step" ||
                    value.text == "stepAfter" || value.text == "stepBefore" || value.text == "rounded")) {
                    result.flowchart.curve = Some(value.text)
                    accepted = true
                }
            case "flowchart.padding" =>
                if (let Some(numeric) <- number(value)) {
                    result.flowchart.padding = Some(numeric)
                    accepted = true
                }
            case "flowchart.wrappingWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.flowchart.wrappingWidth = Some(numeric)
                    accepted = true
                }
            case "flowchart.minNodeWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.flowchart.minNodeWidth = Some(numeric)
                    accepted = true
                }
            case "flowchart.inheritDir" =>
                if (value.kind == 3) {
                    result.flowchart.inheritDir = Some(value.flag)
                    accepted = true
                }
            case "sequence.useWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.sequence.useWidth = Some(numeric)
                    accepted = true
                }
            case "sequence.useMaxWidth" =>
                if (value.kind == 3) {
                    result.sequence.useMaxWidth = Some(value.flag)
                    accepted = true
                }
            case "sequence.theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.sequence.theme = Some(value.text)
                    accepted = true
                }
            case "sequence.look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.sequence.look = Some(value.text)
                    accepted = true
                }
            case "sequence.layout" =>
                if (value.kind == 1) {
                    result.sequence.layout = Some(value.text)
                    accepted = true
                }
            case "sequence.arrowMarkerAbsolute" =>
                if (value.kind == 3) {
                    result.sequence.arrowMarkerAbsolute = Some(value.flag)
                    accepted = true
                }
            case "sequence.hideUnusedParticipants" =>
                if (value.kind == 3) {
                    result.sequence.hideUnusedParticipants = Some(value.flag)
                    accepted = true
                }
            case "sequence.activationWidth" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.activationWidth = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.diagramMarginX" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.diagramMarginX = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.diagramMarginY" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.diagramMarginY = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.actorMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.actorMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.width" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.width = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.height" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.height = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.boxMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.boxMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.boxTextMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.boxTextMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.noteMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.noteMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.messageMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.messageMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.messageAlign" =>
                if (value.kind == 1 && (value.text == "left" || value.text == "center" || value.text == "right")) {
                    result.sequence.messageAlign = Some(value.text)
                    accepted = true
                }
            case "sequence.mirrorActors" =>
                if (value.kind == 3) {
                    result.sequence.mirrorActors = Some(value.flag)
                    accepted = true
                }
            case "sequence.forceMenus" =>
                if (value.kind == 3) {
                    result.sequence.forceMenus = Some(value.flag)
                    accepted = true
                }
            case "sequence.bottomMarginAdj" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.sequence.bottomMarginAdj = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "sequence.rightAngles" =>
                if (value.kind == 3) {
                    result.sequence.rightAngles = Some(value.flag)
                    accepted = true
                }
            case "sequence.showSequenceNumbers" =>
                if (value.kind == 3) {
                    result.sequence.showSequenceNumbers = Some(value.flag)
                    accepted = true
                }
            case "sequence.actorFontSize" =>
                if (value.kind == 1) {
                    result.sequence.actorFontSize = Some(MermaidCssNumber.Text(value.text))
                    accepted = true
                } else if (let Some(numeric) <- number(value)) {
                    result.sequence.actorFontSize = Some(MermaidCssNumber.Number(numeric))
                    accepted = true
                }
            case "sequence.actorFontFamily" =>
                if (value.kind == 1) {
                    result.sequence.actorFontFamily = Some(value.text)
                    accepted = true
                }
            case "sequence.actorFontWeight" =>
                if (value.kind == 1) {
                    result.sequence.actorFontWeight = Some(MermaidCssNumber.Text(value.text))
                    accepted = true
                } else if (let Some(numeric) <- number(value)) {
                    result.sequence.actorFontWeight = Some(MermaidCssNumber.Number(numeric))
                    accepted = true
                }
            case "sequence.noteFontSize" =>
                if (value.kind == 1) {
                    result.sequence.noteFontSize = Some(MermaidCssNumber.Text(value.text))
                    accepted = true
                } else if (let Some(numeric) <- number(value)) {
                    result.sequence.noteFontSize = Some(MermaidCssNumber.Number(numeric))
                    accepted = true
                }
            case "sequence.noteFontFamily" =>
                if (value.kind == 1) {
                    result.sequence.noteFontFamily = Some(value.text)
                    accepted = true
                }
            case "sequence.noteFontWeight" =>
                if (value.kind == 1) {
                    result.sequence.noteFontWeight = Some(MermaidCssNumber.Text(value.text))
                    accepted = true
                } else if (let Some(numeric) <- number(value)) {
                    result.sequence.noteFontWeight = Some(MermaidCssNumber.Number(numeric))
                    accepted = true
                }
            case "sequence.noteAlign" =>
                if (value.kind == 1 && (value.text == "left" || value.text == "center" || value.text == "right")) {
                    result.sequence.noteAlign = Some(value.text)
                    accepted = true
                }
            case "sequence.messageFontSize" =>
                if (value.kind == 1) {
                    result.sequence.messageFontSize = Some(MermaidCssNumber.Text(value.text))
                    accepted = true
                } else if (let Some(numeric) <- number(value)) {
                    result.sequence.messageFontSize = Some(MermaidCssNumber.Number(numeric))
                    accepted = true
                }
            case "sequence.messageFontFamily" =>
                if (value.kind == 1) {
                    result.sequence.messageFontFamily = Some(value.text)
                    accepted = true
                }
            case "sequence.messageFontWeight" =>
                if (value.kind == 1) {
                    result.sequence.messageFontWeight = Some(MermaidCssNumber.Text(value.text))
                    accepted = true
                } else if (let Some(numeric) <- number(value)) {
                    result.sequence.messageFontWeight = Some(MermaidCssNumber.Number(numeric))
                    accepted = true
                }
            case "sequence.wrap" =>
                if (value.kind == 3) {
                    result.sequence.wrap = Some(value.flag)
                    accepted = true
                }
            case "sequence.wrapPadding" =>
                if (let Some(numeric) <- number(value)) {
                    result.sequence.wrapPadding = Some(numeric)
                    accepted = true
                }
            case "sequence.labelBoxWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.sequence.labelBoxWidth = Some(numeric)
                    accepted = true
                }
            case "sequence.labelBoxHeight" =>
                if (let Some(numeric) <- number(value)) {
                    result.sequence.labelBoxHeight = Some(numeric)
                    accepted = true
                }
            case "sequence.messageFont" =>
                warning("config.host-function",
                    "Font calculator is derived from the typed actor/note/message font fields; source functions are not executable",
                    raw);
                return
            case "sequence.noteFont" =>
                warning("config.host-function",
                    "Font calculator is derived from the typed actor/note/message font fields; source functions are not executable",
                    raw);
                return
            case "sequence.actorFont" =>
                warning("config.host-function",
                    "Font calculator is derived from the typed actor/note/message font fields; source functions are not executable",
                    raw);
                return
            case "class.useWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.classDiagram.useWidth = Some(numeric)
                    accepted = true
                }
            case "class.useMaxWidth" =>
                if (value.kind == 3) {
                    result.classDiagram.useMaxWidth = Some(value.flag)
                    accepted = true
                }
            case "class.theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.classDiagram.theme = Some(value.text)
                    accepted = true
                }
            case "class.look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.classDiagram.look = Some(value.text)
                    accepted = true
                }
            case "class.layout" =>
                if (value.kind == 1) {
                    result.classDiagram.layout = Some(value.text)
                    accepted = true
                }
            case "class.titleTopMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.classDiagram.titleTopMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "class.arrowMarkerAbsolute" =>
                if (value.kind == 3) {
                    result.classDiagram.arrowMarkerAbsolute = Some(value.flag)
                    accepted = true
                }
            case "class.dividerMargin" =>
                if (let Some(numeric) <- number(value)) {
                    result.classDiagram.dividerMargin = Some(numeric)
                    accepted = true
                }
            case "class.padding" =>
                if (let Some(numeric) <- number(value)) {
                    result.classDiagram.padding = Some(numeric)
                    accepted = true
                }
            case "class.textHeight" =>
                if (let Some(numeric) <- number(value)) {
                    result.classDiagram.textHeight = Some(numeric)
                    accepted = true
                }
            case "class.nodeSpacing" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.classDiagram.nodeSpacing = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "class.rankSpacing" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.classDiagram.rankSpacing = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "class.diagramPadding" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.classDiagram.diagramPadding = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "class.htmlLabels" =>
                if (value.kind == 3) {
                    result.classDiagram.htmlLabels = Some(value.flag)
                    accepted = true
                }
            case "class.hideEmptyMembersBox" =>
                if (value.kind == 3) {
                    result.classDiagram.hideEmptyMembersBox = Some(value.flag)
                    accepted = true
                }
            case "class.hierarchicalNamespaces" =>
                if (value.kind == 3) {
                    result.classDiagram.hierarchicalNamespaces = Some(value.flag)
                    accepted = true
                }
            case "er.useWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.er.useWidth = Some(numeric)
                    accepted = true
                }
            case "er.useMaxWidth" =>
                if (value.kind == 3) {
                    result.er.useMaxWidth = Some(value.flag)
                    accepted = true
                }
            case "er.theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.er.theme = Some(value.text)
                    accepted = true
                }
            case "er.look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.er.look = Some(value.text)
                    accepted = true
                }
            case "er.layout" =>
                if (value.kind == 1) {
                    result.er.layout = Some(value.text)
                    accepted = true
                }
            case "er.titleTopMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.er.titleTopMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "er.diagramPadding" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.er.diagramPadding = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "er.layoutDirection" =>
                if (value.kind == 1 && (value.text == "TB" || value.text == "BT" || value.text == "LR" || value.text ==
                    "RL")) {
                    result.er.layoutDirection = Some(value.text)
                    accepted = true
                }
            case "er.minEntityWidth" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.er.minEntityWidth = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "er.minEntityHeight" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.er.minEntityHeight = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "er.entityPadding" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.er.entityPadding = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "er.nodeSpacing" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.er.nodeSpacing = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "er.rankSpacing" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.er.rankSpacing = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "er.stroke" =>
                if (value.kind == 1) {
                    result.er.stroke = Some(value.text)
                    accepted = true
                }
            case "er.fill" =>
                if (value.kind == 1) {
                    result.er.fill = Some(value.text)
                    accepted = true
                }
            case "er.fontSize" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.er.fontSize = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.useWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.gantt.useWidth = Some(numeric)
                    accepted = true
                }
            case "gantt.useMaxWidth" =>
                if (value.kind == 3) {
                    result.gantt.useMaxWidth = Some(value.flag)
                    accepted = true
                }
            case "gantt.theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.gantt.theme = Some(value.text)
                    accepted = true
                }
            case "gantt.look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.gantt.look = Some(value.text)
                    accepted = true
                }
            case "gantt.layout" =>
                if (value.kind == 1) {
                    result.gantt.layout = Some(value.text)
                    accepted = true
                }
            case "gantt.titleTopMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.titleTopMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.barHeight" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.barHeight = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.barGap" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.barGap = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.topPadding" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.topPadding = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.rightPadding" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.rightPadding = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.leftPadding" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.leftPadding = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.gridLineStartPadding" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.gridLineStartPadding = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.fontSize" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.fontSize = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.sectionFontSize" =>
                if (value.kind == 1) {
                    result.gantt.sectionFontSize = Some(MermaidCssNumber.Text(value.text))
                    accepted = true
                } else if (let Some(numeric) <- number(value)) {
                    if (numeric >= 0.0) {
                        result.gantt.sectionFontSize = Some(MermaidCssNumber.Number(numeric))
                        accepted = true
                    }
                }
            case "gantt.numberSectionStyles" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.gantt.numberSectionStyles = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "gantt.axisFormat" =>
                if (value.kind == 1) {
                    result.gantt.axisFormat = Some(value.text)
                    accepted = true
                }
            case "gantt.tickInterval" =>
                if (value.kind == 1 && mermaidTickIntervalValid(value.text)) {
                    result.gantt.tickInterval = Some(value.text)
                    accepted = true
                }
            case "gantt.topAxis" =>
                if (value.kind == 3) {
                    result.gantt.topAxis = Some(value.flag)
                    accepted = true
                }
            case "gantt.displayMode" =>
                if (value.kind == 1 && (value.text == "" || value.text == "compact")) {
                    result.gantt.displayMode = Some(value.text)
                    accepted = true
                }
            case "gantt.weekday" =>
                if (value.kind == 1 && (value.text == "monday" || value.text == "tuesday" || value.text == "wednesday" ||
                    value.text == "thursday" || value.text == "friday" || value.text == "saturday" || value.text ==
                    "sunday")) {
                    result.gantt.weekday = Some(value.text)
                    accepted = true
                }
            case "pie.useWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.pie.useWidth = Some(numeric)
                    accepted = true
                }
            case "pie.useMaxWidth" =>
                if (value.kind == 3) {
                    result.pie.useMaxWidth = Some(value.flag)
                    accepted = true
                }
            case "pie.theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.pie.theme = Some(value.text)
                    accepted = true
                }
            case "pie.look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.pie.look = Some(value.text)
                    accepted = true
                }
            case "pie.layout" =>
                if (value.kind == 1) {
                    result.pie.layout = Some(value.text)
                    accepted = true
                }
            case "pie.textPosition" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= 0.0 && numeric <= 1.0) {
                        result.pie.textPosition = Some(numeric)
                        accepted = true
                    }
                }
            case "pie.donutHole" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= 0.0 && numeric <= 0.9) {
                        result.pie.donutHole = Some(numeric)
                        accepted = true
                    }
                }
            case "pie.legendPosition" =>
                if (value.kind == 1 && (value.text == "top" || value.text == "bottom" || value.text == "left" ||
                    value.text == "right" || value.text == "center")) {
                    result.pie.legendPosition = Some(value.text)
                    accepted = true
                }
            case "pie.highlightSlice" =>
                if (value.kind == 1) {
                    result.pie.highlightSlice = Some(value.text)
                    accepted = true
                }
            case "mindmap.useWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.mindmap.useWidth = Some(numeric)
                    accepted = true
                }
            case "mindmap.useMaxWidth" =>
                if (value.kind == 3) {
                    result.mindmap.useMaxWidth = Some(value.flag)
                    accepted = true
                }
            case "mindmap.theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.mindmap.theme = Some(value.text)
                    accepted = true
                }
            case "mindmap.look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.mindmap.look = Some(value.text)
                    accepted = true
                }
            case "mindmap.layout" =>
                if (value.kind == 1) {
                    result.mindmap.layout = Some(value.text)
                    accepted = true
                }
            case "mindmap.padding" =>
                if (let Some(numeric) <- number(value)) {
                    result.mindmap.padding = Some(numeric)
                    accepted = true
                }
            case "mindmap.maxNodeWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.mindmap.maxNodeWidth = Some(numeric)
                    accepted = true
                }
            case "mindmap.layoutAlgorithm" =>
                if (value.kind == 1) {
                    result.mindmap.layoutAlgorithm = Some(value.text)
                    accepted = true
                }
            case "state.useWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.useWidth = Some(numeric)
                    accepted = true
                }
            case "state.useMaxWidth" =>
                if (value.kind == 3) {
                    result.state.useMaxWidth = Some(value.flag)
                    accepted = true
                }
            case "state.theme" =>
                if (value.kind == 1 && (value.text == "default" || value.text == "base" || value.text == "dark" ||
                    value.text == "forest" || value.text == "neutral" || value.text == "neo" || value.text == "neo-dark" ||
                    value.text == "redux" || value.text == "redux-dark" || value.text == "redux-color" || value.text ==
                    "redux-dark-color" || value.text == "null")) {
                    result.state.theme = Some(value.text)
                    accepted = true
                }
            case "state.look" =>
                if (value.kind == 1 && (value.text == "classic" || value.text == "handDrawn" || value.text == "neo")) {
                    result.state.look = Some(value.text)
                    accepted = true
                }
            case "state.layout" =>
                if (value.kind == 1) {
                    result.state.layout = Some(value.text)
                    accepted = true
                }
            case "state.wrappingWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.wrappingWidth = Some(numeric)
                    accepted = true
                }
            case "state.minNodeWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.minNodeWidth = Some(numeric)
                    accepted = true
                }
            case "state.titleTopMargin" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.state.titleTopMargin = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "state.arrowMarkerAbsolute" =>
                if (value.kind == 3) {
                    result.state.arrowMarkerAbsolute = Some(value.flag)
                    accepted = true
                }
            case "state.dividerMargin" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.dividerMargin = Some(numeric)
                    accepted = true
                }
            case "state.sizeUnit" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.sizeUnit = Some(numeric)
                    accepted = true
                }
            case "state.padding" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.padding = Some(numeric)
                    accepted = true
                }
            case "state.textHeight" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.textHeight = Some(numeric)
                    accepted = true
                }
            case "state.titleShift" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.titleShift = Some(numeric)
                    accepted = true
                }
            case "state.noteMargin" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.noteMargin = Some(numeric)
                    accepted = true
                }
            case "state.nodeSpacing" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.state.nodeSpacing = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "state.rankSpacing" =>
                if (let Some(numeric) <- number(value)) {
                    if (numeric >= -9223372036854775807.0 && numeric < 9223372036854775807.0 &&
                        Float64(Int64(numeric)) == numeric && numeric >= 0.0) {
                        result.state.rankSpacing = Some(Int64(numeric))
                        accepted = true
                    }
                }
            case "state.forkWidth" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.forkWidth = Some(numeric)
                    accepted = true
                }
            case "state.forkHeight" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.forkHeight = Some(numeric)
                    accepted = true
                }
            case "state.miniPadding" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.miniPadding = Some(numeric)
                    accepted = true
                }
            case "state.fontSizeFactor" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.fontSizeFactor = Some(numeric)
                    accepted = true
                }
            case "state.fontSize" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.fontSize = Some(numeric)
                    accepted = true
                }
            case "state.labelHeight" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.labelHeight = Some(numeric)
                    accepted = true
                }
            case "state.edgeLengthFactor" =>
                if (value.kind == 1 && mermaidFiniteString(value.text)) {
                    result.state.edgeLengthFactor = Some(value.text)
                    accepted = true
                }
            case "state.compositTitleSize" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.compositTitleSize = Some(numeric)
                    accepted = true
                }
            case "state.radius" =>
                if (let Some(numeric) <- number(value)) {
                    result.state.radius = Some(numeric)
                    accepted = true
                }
            case _ =>
                unknown(path, raw)
                return
        }
        if (accepted) {
            declare(path, raw)
        }
        if (!accepted) {
            warning("config.value", "Invalid type, enum or numeric boundary for " + path + "; lower layer retained", raw)
        }
    }
}

internal func mermaidFiniteString(value: String): Bool {
    try {
        let number = Float64.parse(value);
        return !number.isNaN() && !number.isInf()
    } catch (_: Exception) {
        return false
    }
}

internal func mermaidTickIntervalValid(value: String): Bool {
    var i: Int64 = 0;
    while (i < value.size && value[i] >= b'0' && value[i] <= b'9') {
        i++
    }
    if (i == 0 || value[0] == b'0') {
        return false
    }
    let unit = value[i..];
    return unit == "millisecond" || unit == "second" || unit == "minute" || unit == "hour" || unit == "day" || unit ==
        "week" || unit == "month"
}
