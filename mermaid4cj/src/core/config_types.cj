package mermaid4cj.core

import std.collection.{HashMap, ArrayList}

// Sparse concrete values preserve explicit false, zero and empty overrides.
public enum MermaidThemeValue {
    Text(String) | Number(Float64) | Flag(Bool)
}

public enum MermaidCssNumber {
    Text(String) | Number(Float64)
}

public enum MermaidLineHops {
    Disabled | Arc | Gap
}

public class MermaidConfig {
    public let familySettings = HashMap<String, MermaidThemeValue>()
    public var theme: ?String = None
    public var themeVariables: ?HashMap<String, MermaidThemeValue> = None
    public var themeCSS: ?String = None
    public var look: ?String = None
    public var handDrawnSeed: ?Float64 = None
    public var layout: ?String = None
    public var maxTextSize: ?Float64 = None
    public var maxEdges: ?Int64 = None
    public var darkMode: ?Bool = None
    public var htmlLabels: ?Bool = None
    public var fontFamily: ?String = None
    public var altFontFamily: ?String = None
    public var securityLevel: ?String = None
    public var arrowMarkerAbsolute: ?Bool = None
    public var secure: ?Array<String> = None
    public var deterministicIds: ?Bool = None
    public var deterministicIDSeed: ?String = None
    public var wrap: ?Bool = None
    public var fontSize: ?Float64 = None
    public var markdownAutoWrap: ?Bool = None
    public var suppressErrorRendering: ?Bool = None
    public let elk = MermaidElkConfig()
    public let flowchart = MermaidFlowchartConfig()
    public let sequence = MermaidSequenceConfig()
    public let classDiagram = MermaidClassConfig()
    public let er = MermaidErConfig()
    public let gantt = MermaidGanttConfig()
    public let pie = MermaidPieConfig()
    public let mindmap = MermaidMindmapConfig()
    public let state = MermaidStateConfig()
    public MermaidConfig() {}

    public func overlay(upper: MermaidConfig): Unit {
        for ((path, value) in upper.familySettings) { familySettings[path] = value }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.themeVariables) {
            let merged = (themeVariables ?? HashMap<String, MermaidThemeValue>()).clone();
            for ((name, entry) in value) {
                merged[name] = entry
            };
            themeVariables = Some(merged)
        }
        if (let Some(value) <- upper.themeCSS) {
            themeCSS = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.handDrawnSeed) {
            handDrawnSeed = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.maxTextSize) {
            maxTextSize = Some(value)
        }
        if (let Some(value) <- upper.maxEdges) {
            maxEdges = Some(value)
        }
        if (let Some(value) <- upper.darkMode) {
            darkMode = Some(value)
        }
        if (let Some(value) <- upper.htmlLabels) {
            htmlLabels = Some(value)
        }
        if (let Some(value) <- upper.fontFamily) {
            fontFamily = Some(value)
        }
        if (let Some(value) <- upper.altFontFamily) {
            altFontFamily = Some(value)
        }
        if (let Some(value) <- upper.securityLevel) {
            securityLevel = Some(value)
        }
        if (let Some(value) <- upper.arrowMarkerAbsolute) {
            arrowMarkerAbsolute = Some(value)
        }
        if (let Some(value) <- upper.secure) {
            let merged = ArrayList<String>();
            for (entry in (secure ?? [])) {
                merged.add(entry)
            };
            for (entry in value) {
                var exists = false;
                for (previous in merged) {
                    if (previous == entry) {
                        exists = true
                    }
                };
                if (!exists) {
                    merged.add(entry)
                }
            };
            secure = Some(merged.toArray())
        }
        if (let Some(value) <- upper.deterministicIds) {
            deterministicIds = Some(value)
        }
        if (let Some(value) <- upper.deterministicIDSeed) {
            deterministicIDSeed = Some(value)
        }
        if (let Some(value) <- upper.wrap) {
            wrap = Some(value)
        }
        if (let Some(value) <- upper.fontSize) {
            fontSize = Some(value)
        }
        if (let Some(value) <- upper.markdownAutoWrap) {
            markdownAutoWrap = Some(value)
        }
        if (let Some(value) <- upper.suppressErrorRendering) {
            suppressErrorRendering = Some(value)
        }
        elk.overlay(upper.elk)
        flowchart.overlay(upper.flowchart)
        sequence.overlay(upper.sequence)
        classDiagram.overlay(upper.classDiagram)
        er.overlay(upper.er)
        gantt.overlay(upper.gantt)
        pie.overlay(upper.pie)
        mindmap.overlay(upper.mindmap)
        state.overlay(upper.state)
    }
    public func snapshot(): MermaidConfig {
        let result = MermaidConfig();
        result.overlay(this);
        return result
    }

    public static func defaults(): MermaidConfig {
        let result = MermaidConfig()
        result.handDrawnSeed = Some(0.0)
        result.maxTextSize = Some(50000.0)
        result.maxEdges = Some(500)
        result.elk.mergeEdges = Some(false)
        result.elk.preset = Some("default")
        result.elk.straightenEdges = Some(true)
        result.elk.lineHops = Some(MermaidLineHops.Arc)
        result.elk.layeringLayerBound = Some(4.0)
        result.elk.forceNodeModelOrder = Some(false)
        result.elk.considerModelOrder = Some("NODES_AND_EDGES")
        result.elk.keepEntryNodeOnTop = Some(false)
        result.elk.orientFeedbackEdges = Some(true)
        result.darkMode = Some(false)
        result.fontFamily = Some("\"trebuchet ms\", verdana, arial, sans-serif;")
        result.securityLevel = Some("strict")
        result.arrowMarkerAbsolute = Some(false)
        result.secure = Some(["secure", "securityLevel", "startOnLoad", "maxTextSize", "suppressErrorRendering",
            "maxEdges"])
        result.deterministicIds = Some(false)
        result.fontSize = Some(16.0)
        result.markdownAutoWrap = Some(true)
        result.suppressErrorRendering = Some(false)
        result.flowchart.useMaxWidth = Some(true)
        result.flowchart.titleTopMargin = Some(25)
        result.flowchart.diagramPadding = Some(8)
        result.flowchart.nodeSpacing = Some(50)
        result.flowchart.rankSpacing = Some(50)
        result.flowchart.curve = Some("basis")
        result.flowchart.padding = Some(15.0)
        result.flowchart.wrappingWidth = Some(120.0)
        result.flowchart.minNodeWidth = Some(120.0)
        result.flowchart.inheritDir = Some(false)
        result.sequence.useMaxWidth = Some(true)
        result.sequence.hideUnusedParticipants = Some(false)
        result.sequence.activationWidth = Some(10)
        result.sequence.diagramMarginX = Some(50)
        result.sequence.diagramMarginY = Some(10)
        result.sequence.actorMargin = Some(50)
        result.sequence.width = Some(150)
        result.sequence.height = Some(65)
        result.sequence.boxMargin = Some(10)
        result.sequence.boxTextMargin = Some(5)
        result.sequence.noteMargin = Some(10)
        result.sequence.messageMargin = Some(35)
        result.sequence.messageAlign = Some("center")
        result.sequence.mirrorActors = Some(true)
        result.sequence.forceMenus = Some(false)
        result.sequence.bottomMarginAdj = Some(1)
        result.sequence.rightAngles = Some(false)
        result.sequence.showSequenceNumbers = Some(false)
        result.sequence.actorFontSize = Some(MermaidCssNumber.Number(14.0))
        result.sequence.actorFontFamily = Some("\"Open Sans\", sans-serif")
        result.sequence.actorFontWeight = Some(MermaidCssNumber.Number(400.0))
        result.sequence.noteFontSize = Some(MermaidCssNumber.Number(14.0))
        result.sequence.noteFontFamily = Some("\"trebuchet ms\", verdana, arial, sans-serif")
        result.sequence.noteFontWeight = Some(MermaidCssNumber.Number(400.0))
        result.sequence.noteAlign = Some("center")
        result.sequence.messageFontSize = Some(MermaidCssNumber.Number(16.0))
        result.sequence.messageFontFamily = Some("\"trebuchet ms\", verdana, arial, sans-serif")
        result.sequence.messageFontWeight = Some(MermaidCssNumber.Number(400.0))
        result.sequence.wrap = Some(false)
        result.sequence.wrapPadding = Some(10.0)
        result.sequence.labelBoxWidth = Some(50.0)
        result.sequence.labelBoxHeight = Some(20.0)
        result.classDiagram.hideEmptyMembersBox = Some(false)
        result.classDiagram.hierarchicalNamespaces = Some(true)
        result.er.useMaxWidth = Some(true)
        result.er.titleTopMargin = Some(25)
        result.er.diagramPadding = Some(20)
        result.er.layoutDirection = Some("TB")
        result.er.minEntityWidth = Some(100)
        result.er.minEntityHeight = Some(75)
        result.er.entityPadding = Some(15)
        result.er.nodeSpacing = Some(140)
        result.er.rankSpacing = Some(80)
        result.er.stroke = Some("gray")
        result.er.fill = Some("honeydew")
        result.er.fontSize = Some(12)
        result.gantt.useMaxWidth = Some(true)
        result.gantt.titleTopMargin = Some(25)
        result.gantt.barHeight = Some(20)
        result.gantt.barGap = Some(4)
        result.gantt.topPadding = Some(50)
        result.gantt.rightPadding = Some(75)
        result.gantt.leftPadding = Some(75)
        result.gantt.gridLineStartPadding = Some(35)
        result.gantt.fontSize = Some(11)
        result.gantt.sectionFontSize = Some(MermaidCssNumber.Number(11.0))
        result.gantt.numberSectionStyles = Some(4)
        result.gantt.axisFormat = Some("%Y-%m-%d")
        result.gantt.topAxis = Some(false)
        result.gantt.displayMode = Some("")
        result.gantt.weekday = Some("sunday")
        result.pie.useMaxWidth = Some(true)
        result.pie.textPosition = Some(0.75)
        result.pie.donutHole = Some(0.0)
        result.pie.legendPosition = Some("right")
        result.pie.highlightSlice = Some("")
        result.mindmap.useMaxWidth = Some(true)
        result.mindmap.padding = Some(10.0)
        result.mindmap.maxNodeWidth = Some(200.0)
        result.mindmap.layoutAlgorithm = Some("cose-bilkent")
        result.state.useMaxWidth = Some(true)
        result.state.wrappingWidth = Some(120.0)
        result.state.minNodeWidth = Some(120.0)
        result.state.titleTopMargin = Some(25)
        result.state.dividerMargin = Some(10.0)
        result.state.sizeUnit = Some(5.0)
        result.state.padding = Some(8.0)
        result.state.textHeight = Some(10.0)
        result.state.titleShift = Some(-15.0)
        result.state.noteMargin = Some(10.0)
        result.state.forkWidth = Some(70.0)
        result.state.forkHeight = Some(7.0)
        result.state.miniPadding = Some(2.0)
        result.state.fontSizeFactor = Some(5.02)
        result.state.fontSize = Some(24.0)
        result.state.labelHeight = Some(16.0)
        result.state.edgeLengthFactor = Some("20")
        result.state.compositTitleSize = Some(35.0)
        result.state.radius = Some(5.0)
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        key += "maxTextSize:" + (if (let Some(value) <- maxTextSize) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "maxEdges:" + (if (let Some(value) <- maxEdges) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "securityLevel:" + (if (let Some(value) <- securityLevel) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "secure:" + (if (let Some(value) <- secure) {
            mermaidConfigStringsKey(value)
        } else {
            "none"
        }) + ";"
        key += "wrap:" + (if (let Some(value) <- wrap) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "elk:" + elk.semanticIdentity()
        key += "flowchart:" + flowchart.semanticIdentity()
        key += "sequence:" + sequence.semanticIdentity()
        key += "classDiagram:" + classDiagram.semanticIdentity()
        key += "er:" + er.semanticIdentity()
        key += "gantt:" + gantt.semanticIdentity()
        key += "pie:" + pie.semanticIdentity()
        key += "mindmap:" + mindmap.semanticIdentity()
        key += "state:" + state.semanticIdentity()
        if (!familySettings.isEmpty()) { key += "families:" + mermaidThemeVariablesKey(familySettings, "all") }
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "themeVariables:" + (if (let Some(value) <- themeVariables) {
            mermaidThemeVariablesKey(value, group)
        } else {
            ""
        }) + ";"
        key += "themeCSS:" + (if (let Some(value) <- themeCSS) {
            mermaidCssGeometryKey(value)
        } else {
            ""
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "fontFamily:" + (if (let Some(value) <- fontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "altFontFamily:" + (if (let Some(value) <- altFontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "wrap:" + (if (let Some(value) <- wrap) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "fontSize:" + (if (let Some(value) <- fontSize) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "markdownAutoWrap:" + (if (let Some(value) <- markdownAutoWrap) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "elk:" + elk.geometryIdentity()
        key += "flowchart:" + flowchart.geometryIdentity()
        key += "sequence:" + sequence.geometryIdentity()
        key += "classDiagram:" + classDiagram.geometryIdentity()
        key += "er:" + er.geometryIdentity()
        key += "gantt:" + gantt.geometryIdentity()
        key += "pie:" + pie.geometryIdentity()
        key += "mindmap:" + mindmap.geometryIdentity()
        key += "state:" + state.geometryIdentity()
        if (!familySettings.isEmpty()) { key += "families:" + mermaidThemeVariablesKey(familySettings, "all") }
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "themeVariables:" + (if (let Some(value) <- themeVariables) {
            mermaidThemeVariablesKey(value, group)
        } else {
            "none"
        }) + ";"
        key += "themeCSS:" + (if (let Some(value) <- themeCSS) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "handDrawnSeed:" + (if (let Some(value) <- handDrawnSeed) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "darkMode:" + (if (let Some(value) <- darkMode) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "deterministicIds:" + (if (let Some(value) <- deterministicIds) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "deterministicIDSeed:" + (if (let Some(value) <- deterministicIDSeed) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "suppressErrorRendering:" + (if (let Some(value) <- suppressErrorRendering) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "elk:" + elk.paintIdentity()
        key += "flowchart:" + flowchart.paintIdentity()
        key += "sequence:" + sequence.paintIdentity()
        key += "classDiagram:" + classDiagram.paintIdentity()
        key += "er:" + er.paintIdentity()
        key += "gantt:" + gantt.paintIdentity()
        key += "pie:" + pie.paintIdentity()
        key += "mindmap:" + mindmap.paintIdentity()
        key += "state:" + state.paintIdentity()
        if (!familySettings.isEmpty()) { key += "families:" + mermaidThemeVariablesKey(familySettings, "all") }
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "themeVariables:" + (if (let Some(value) <- themeVariables) {
            mermaidThemeVariablesKey(value, group)
        } else {
            "none"
        }) + ";"
        key += "themeCSS:" + (if (let Some(value) <- themeCSS) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "handDrawnSeed:" + (if (let Some(value) <- handDrawnSeed) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "maxTextSize:" + (if (let Some(value) <- maxTextSize) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "maxEdges:" + (if (let Some(value) <- maxEdges) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "darkMode:" + (if (let Some(value) <- darkMode) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "fontFamily:" + (if (let Some(value) <- fontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "altFontFamily:" + (if (let Some(value) <- altFontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "securityLevel:" + (if (let Some(value) <- securityLevel) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "secure:" + (if (let Some(value) <- secure) {
            mermaidConfigStringsKey(value)
        } else {
            "none"
        }) + ";"
        key += "deterministicIds:" + (if (let Some(value) <- deterministicIds) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "deterministicIDSeed:" + (if (let Some(value) <- deterministicIDSeed) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "wrap:" + (if (let Some(value) <- wrap) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "fontSize:" + (if (let Some(value) <- fontSize) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "markdownAutoWrap:" + (if (let Some(value) <- markdownAutoWrap) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "suppressErrorRendering:" + (if (let Some(value) <- suppressErrorRendering) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "elk:" + elk.fingerprint()
        key += "flowchart:" + flowchart.fingerprint()
        key += "sequence:" + sequence.fingerprint()
        key += "classDiagram:" + classDiagram.fingerprint()
        key += "er:" + er.fingerprint()
        key += "gantt:" + gantt.fingerprint()
        key += "pie:" + pie.fingerprint()
        key += "mindmap:" + mindmap.fingerprint()
        key += "state:" + state.fingerprint()
        if (!familySettings.isEmpty()) { key += "families:" + mermaidThemeVariablesKey(familySettings, "all") }
        return key
    }
}

public class MermaidFlowchartConfig {
    public var useWidth: ?Float64 = None
    public var useMaxWidth: ?Bool = None
    public var theme: ?String = None
    public var look: ?String = None
    public var layout: ?String = None
    public var titleTopMargin: ?Int64 = None
    public var arrowMarkerAbsolute: ?Bool = None
    public var diagramPadding: ?Int64 = None
    public var htmlLabels: ?Bool = None
    public var nodeSpacing: ?Int64 = None
    public var rankSpacing: ?Int64 = None
    public var curve: ?String = None
    public var padding: ?Float64 = None
    public var wrappingWidth: ?Float64 = None
    public var minNodeWidth: ?Float64 = None
    public var inheritDir: ?Bool = None
    public let subGraphTitleMargin = MermaidSubgraphTitleMargin()
    public MermaidFlowchartConfig() {}

    public func overlay(upper: MermaidFlowchartConfig): Unit {
        if (let Some(value) <- upper.useWidth) {
            useWidth = Some(value)
        }
        if (let Some(value) <- upper.useMaxWidth) {
            useMaxWidth = Some(value)
        }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.titleTopMargin) {
            titleTopMargin = Some(value)
        }
        if (let Some(value) <- upper.arrowMarkerAbsolute) {
            arrowMarkerAbsolute = Some(value)
        }
        if (let Some(value) <- upper.diagramPadding) {
            diagramPadding = Some(value)
        }
        if (let Some(value) <- upper.htmlLabels) {
            htmlLabels = Some(value)
        }
        if (let Some(value) <- upper.nodeSpacing) {
            nodeSpacing = Some(value)
        }
        if (let Some(value) <- upper.rankSpacing) {
            rankSpacing = Some(value)
        }
        if (let Some(value) <- upper.curve) {
            curve = Some(value)
        }
        if (let Some(value) <- upper.padding) {
            padding = Some(value)
        }
        if (let Some(value) <- upper.wrappingWidth) {
            wrappingWidth = Some(value)
        }
        if (let Some(value) <- upper.minNodeWidth) {
            minNodeWidth = Some(value)
        }
        if (let Some(value) <- upper.inheritDir) {
            inheritDir = Some(value)
        }
        subGraphTitleMargin.overlay(upper.subGraphTitleMargin)
    }
    public func snapshot(): MermaidFlowchartConfig {
        let result = MermaidFlowchartConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "subGraphTitleMargin:" + subGraphTitleMargin.semanticIdentity()
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramPadding:" + (if (let Some(value) <- diagramPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "nodeSpacing:" + (if (let Some(value) <- nodeSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rankSpacing:" + (if (let Some(value) <- rankSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "curve:" + (if (let Some(value) <- curve) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "padding:" + (if (let Some(value) <- padding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "wrappingWidth:" + (if (let Some(value) <- wrappingWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "minNodeWidth:" + (if (let Some(value) <- minNodeWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "inheritDir:" + (if (let Some(value) <- inheritDir) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "subGraphTitleMargin:" + subGraphTitleMargin.geometryIdentity()
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "subGraphTitleMargin:" + subGraphTitleMargin.paintIdentity()
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramPadding:" + (if (let Some(value) <- diagramPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "nodeSpacing:" + (if (let Some(value) <- nodeSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rankSpacing:" + (if (let Some(value) <- rankSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "curve:" + (if (let Some(value) <- curve) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "padding:" + (if (let Some(value) <- padding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "wrappingWidth:" + (if (let Some(value) <- wrappingWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "minNodeWidth:" + (if (let Some(value) <- minNodeWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "inheritDir:" + (if (let Some(value) <- inheritDir) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "subGraphTitleMargin:" + subGraphTitleMargin.fingerprint()
        return key
    }
}

public class MermaidSequenceConfig {
    public var useWidth: ?Float64 = None
    public var useMaxWidth: ?Bool = None
    public var theme: ?String = None
    public var look: ?String = None
    public var layout: ?String = None
    public var arrowMarkerAbsolute: ?Bool = None
    public var hideUnusedParticipants: ?Bool = None
    public var activationWidth: ?Int64 = None
    public var diagramMarginX: ?Int64 = None
    public var diagramMarginY: ?Int64 = None
    public var actorMargin: ?Int64 = None
    public var width: ?Int64 = None
    public var height: ?Int64 = None
    public var boxMargin: ?Int64 = None
    public var boxTextMargin: ?Int64 = None
    public var noteMargin: ?Int64 = None
    public var messageMargin: ?Int64 = None
    public var messageAlign: ?String = None
    public var mirrorActors: ?Bool = None
    public var forceMenus: ?Bool = None
    public var bottomMarginAdj: ?Int64 = None
    public var rightAngles: ?Bool = None
    public var showSequenceNumbers: ?Bool = None
    public var actorFontSize: ?MermaidCssNumber = None
    public var actorFontFamily: ?String = None
    public var actorFontWeight: ?MermaidCssNumber = None
    public var noteFontSize: ?MermaidCssNumber = None
    public var noteFontFamily: ?String = None
    public var noteFontWeight: ?MermaidCssNumber = None
    public var noteAlign: ?String = None
    public var messageFontSize: ?MermaidCssNumber = None
    public var messageFontFamily: ?String = None
    public var messageFontWeight: ?MermaidCssNumber = None
    public var wrap: ?Bool = None
    public var wrapPadding: ?Float64 = None
    public var labelBoxWidth: ?Float64 = None
    public var labelBoxHeight: ?Float64 = None
    public var messageFont: ?MermaidFontStyle = None
    public var noteFont: ?MermaidFontStyle = None
    public var actorFont: ?MermaidFontStyle = None
    public MermaidSequenceConfig() {}

    public func overlay(upper: MermaidSequenceConfig): Unit {
        if (let Some(value) <- upper.useWidth) {
            useWidth = Some(value)
        }
        if (let Some(value) <- upper.useMaxWidth) {
            useMaxWidth = Some(value)
        }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.arrowMarkerAbsolute) {
            arrowMarkerAbsolute = Some(value)
        }
        if (let Some(value) <- upper.hideUnusedParticipants) {
            hideUnusedParticipants = Some(value)
        }
        if (let Some(value) <- upper.activationWidth) {
            activationWidth = Some(value)
        }
        if (let Some(value) <- upper.diagramMarginX) {
            diagramMarginX = Some(value)
        }
        if (let Some(value) <- upper.diagramMarginY) {
            diagramMarginY = Some(value)
        }
        if (let Some(value) <- upper.actorMargin) {
            actorMargin = Some(value)
        }
        if (let Some(value) <- upper.width) {
            width = Some(value)
        }
        if (let Some(value) <- upper.height) {
            height = Some(value)
        }
        if (let Some(value) <- upper.boxMargin) {
            boxMargin = Some(value)
        }
        if (let Some(value) <- upper.boxTextMargin) {
            boxTextMargin = Some(value)
        }
        if (let Some(value) <- upper.noteMargin) {
            noteMargin = Some(value)
        }
        if (let Some(value) <- upper.messageMargin) {
            messageMargin = Some(value)
        }
        if (let Some(value) <- upper.messageAlign) {
            messageAlign = Some(value)
        }
        if (let Some(value) <- upper.mirrorActors) {
            mirrorActors = Some(value)
        }
        if (let Some(value) <- upper.forceMenus) {
            forceMenus = Some(value)
        }
        if (let Some(value) <- upper.bottomMarginAdj) {
            bottomMarginAdj = Some(value)
        }
        if (let Some(value) <- upper.rightAngles) {
            rightAngles = Some(value)
        }
        if (let Some(value) <- upper.showSequenceNumbers) {
            showSequenceNumbers = Some(value)
        }
        if (let Some(value) <- upper.actorFontSize) {
            actorFontSize = Some(value)
        }
        if (let Some(value) <- upper.actorFontFamily) {
            actorFontFamily = Some(value)
        }
        if (let Some(value) <- upper.actorFontWeight) {
            actorFontWeight = Some(value)
        }
        if (let Some(value) <- upper.noteFontSize) {
            noteFontSize = Some(value)
        }
        if (let Some(value) <- upper.noteFontFamily) {
            noteFontFamily = Some(value)
        }
        if (let Some(value) <- upper.noteFontWeight) {
            noteFontWeight = Some(value)
        }
        if (let Some(value) <- upper.noteAlign) {
            noteAlign = Some(value)
        }
        if (let Some(value) <- upper.messageFontSize) {
            messageFontSize = Some(value)
        }
        if (let Some(value) <- upper.messageFontFamily) {
            messageFontFamily = Some(value)
        }
        if (let Some(value) <- upper.messageFontWeight) {
            messageFontWeight = Some(value)
        }
        if (let Some(value) <- upper.wrap) {
            wrap = Some(value)
        }
        if (let Some(value) <- upper.wrapPadding) {
            wrapPadding = Some(value)
        }
        if (let Some(value) <- upper.labelBoxWidth) {
            labelBoxWidth = Some(value)
        }
        if (let Some(value) <- upper.labelBoxHeight) {
            labelBoxHeight = Some(value)
        }
        if (let Some(value) <- upper.messageFont) {
            messageFont = Some(value)
        }
        if (let Some(value) <- upper.noteFont) {
            noteFont = Some(value)
        }
        if (let Some(value) <- upper.actorFont) {
            actorFont = Some(value)
        }
    }
    public func snapshot(): MermaidSequenceConfig {
        let result = MermaidSequenceConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        key += "hideUnusedParticipants:" + (if (let Some(value) <- hideUnusedParticipants) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "showSequenceNumbers:" + (if (let Some(value) <- showSequenceNumbers) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "wrap:" + (if (let Some(value) <- wrap) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "activationWidth:" + (if (let Some(value) <- activationWidth) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramMarginX:" + (if (let Some(value) <- diagramMarginX) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramMarginY:" + (if (let Some(value) <- diagramMarginY) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "actorMargin:" + (if (let Some(value) <- actorMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "width:" + (if (let Some(value) <- width) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "height:" + (if (let Some(value) <- height) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "boxMargin:" + (if (let Some(value) <- boxMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "boxTextMargin:" + (if (let Some(value) <- boxTextMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "noteMargin:" + (if (let Some(value) <- noteMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "messageMargin:" + (if (let Some(value) <- messageMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "messageAlign:" + (if (let Some(value) <- messageAlign) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "mirrorActors:" + (if (let Some(value) <- mirrorActors) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "bottomMarginAdj:" + (if (let Some(value) <- bottomMarginAdj) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rightAngles:" + (if (let Some(value) <- rightAngles) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "actorFontSize:" + (if (let Some(value) <- actorFontSize) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "actorFontFamily:" + (if (let Some(value) <- actorFontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "actorFontWeight:" + (if (let Some(value) <- actorFontWeight) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "noteFontSize:" + (if (let Some(value) <- noteFontSize) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "noteFontFamily:" + (if (let Some(value) <- noteFontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "noteFontWeight:" + (if (let Some(value) <- noteFontWeight) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "noteAlign:" + (if (let Some(value) <- noteAlign) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "messageFontSize:" + (if (let Some(value) <- messageFontSize) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "messageFontFamily:" + (if (let Some(value) <- messageFontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "messageFontWeight:" + (if (let Some(value) <- messageFontWeight) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "wrap:" + (if (let Some(value) <- wrap) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "wrapPadding:" + (if (let Some(value) <- wrapPadding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "labelBoxWidth:" + (if (let Some(value) <- labelBoxWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "labelBoxHeight:" + (if (let Some(value) <- labelBoxHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "messageFont:" + (if (let Some(value) <- messageFont) {
            mermaidConfigFontKey(value)
        } else {
            "none"
        }) + ";"
        key += "noteFont:" + (if (let Some(value) <- noteFont) {
            mermaidConfigFontKey(value)
        } else {
            "none"
        }) + ";"
        key += "actorFont:" + (if (let Some(value) <- actorFont) {
            mermaidConfigFontKey(value)
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "hideUnusedParticipants:" + (if (let Some(value) <- hideUnusedParticipants) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "activationWidth:" + (if (let Some(value) <- activationWidth) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramMarginX:" + (if (let Some(value) <- diagramMarginX) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramMarginY:" + (if (let Some(value) <- diagramMarginY) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "actorMargin:" + (if (let Some(value) <- actorMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "width:" + (if (let Some(value) <- width) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "height:" + (if (let Some(value) <- height) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "boxMargin:" + (if (let Some(value) <- boxMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "boxTextMargin:" + (if (let Some(value) <- boxTextMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "noteMargin:" + (if (let Some(value) <- noteMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "messageMargin:" + (if (let Some(value) <- messageMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "messageAlign:" + (if (let Some(value) <- messageAlign) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "mirrorActors:" + (if (let Some(value) <- mirrorActors) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "forceMenus:" + (if (let Some(value) <- forceMenus) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "bottomMarginAdj:" + (if (let Some(value) <- bottomMarginAdj) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rightAngles:" + (if (let Some(value) <- rightAngles) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "showSequenceNumbers:" + (if (let Some(value) <- showSequenceNumbers) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "actorFontSize:" + (if (let Some(value) <- actorFontSize) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "actorFontFamily:" + (if (let Some(value) <- actorFontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "actorFontWeight:" + (if (let Some(value) <- actorFontWeight) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "noteFontSize:" + (if (let Some(value) <- noteFontSize) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "noteFontFamily:" + (if (let Some(value) <- noteFontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "noteFontWeight:" + (if (let Some(value) <- noteFontWeight) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "noteAlign:" + (if (let Some(value) <- noteAlign) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "messageFontSize:" + (if (let Some(value) <- messageFontSize) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "messageFontFamily:" + (if (let Some(value) <- messageFontFamily) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "messageFontWeight:" + (if (let Some(value) <- messageFontWeight) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "wrap:" + (if (let Some(value) <- wrap) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "wrapPadding:" + (if (let Some(value) <- wrapPadding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "labelBoxWidth:" + (if (let Some(value) <- labelBoxWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "labelBoxHeight:" + (if (let Some(value) <- labelBoxHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "messageFont:" + (if (let Some(value) <- messageFont) {
            mermaidConfigFontKey(value)
        } else {
            "none"
        }) + ";"
        key += "noteFont:" + (if (let Some(value) <- noteFont) {
            mermaidConfigFontKey(value)
        } else {
            "none"
        }) + ";"
        key += "actorFont:" + (if (let Some(value) <- actorFont) {
            mermaidConfigFontKey(value)
        } else {
            "none"
        }) + ";"
        return key
    }
}

public class MermaidClassConfig {
    public var useWidth: ?Float64 = None
    public var useMaxWidth: ?Bool = None
    public var theme: ?String = None
    public var look: ?String = None
    public var layout: ?String = None
    public var titleTopMargin: ?Int64 = None
    public var arrowMarkerAbsolute: ?Bool = None
    public var dividerMargin: ?Float64 = None
    public var padding: ?Float64 = None
    public var textHeight: ?Float64 = None
    public var nodeSpacing: ?Int64 = None
    public var rankSpacing: ?Int64 = None
    public var diagramPadding: ?Int64 = None
    public var htmlLabels: ?Bool = None
    public var hideEmptyMembersBox: ?Bool = None
    public var hierarchicalNamespaces: ?Bool = None
    public MermaidClassConfig() {}

    public func overlay(upper: MermaidClassConfig): Unit {
        if (let Some(value) <- upper.useWidth) {
            useWidth = Some(value)
        }
        if (let Some(value) <- upper.useMaxWidth) {
            useMaxWidth = Some(value)
        }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.titleTopMargin) {
            titleTopMargin = Some(value)
        }
        if (let Some(value) <- upper.arrowMarkerAbsolute) {
            arrowMarkerAbsolute = Some(value)
        }
        if (let Some(value) <- upper.dividerMargin) {
            dividerMargin = Some(value)
        }
        if (let Some(value) <- upper.padding) {
            padding = Some(value)
        }
        if (let Some(value) <- upper.textHeight) {
            textHeight = Some(value)
        }
        if (let Some(value) <- upper.nodeSpacing) {
            nodeSpacing = Some(value)
        }
        if (let Some(value) <- upper.rankSpacing) {
            rankSpacing = Some(value)
        }
        if (let Some(value) <- upper.diagramPadding) {
            diagramPadding = Some(value)
        }
        if (let Some(value) <- upper.htmlLabels) {
            htmlLabels = Some(value)
        }
        if (let Some(value) <- upper.hideEmptyMembersBox) {
            hideEmptyMembersBox = Some(value)
        }
        if (let Some(value) <- upper.hierarchicalNamespaces) {
            hierarchicalNamespaces = Some(value)
        }
    }
    public func snapshot(): MermaidClassConfig {
        let result = MermaidClassConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "dividerMargin:" + (if (let Some(value) <- dividerMargin) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "padding:" + (if (let Some(value) <- padding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "textHeight:" + (if (let Some(value) <- textHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "nodeSpacing:" + (if (let Some(value) <- nodeSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rankSpacing:" + (if (let Some(value) <- rankSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramPadding:" + (if (let Some(value) <- diagramPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "hideEmptyMembersBox:" + (if (let Some(value) <- hideEmptyMembersBox) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "hierarchicalNamespaces:" + (if (let Some(value) <- hierarchicalNamespaces) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "dividerMargin:" + (if (let Some(value) <- dividerMargin) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "padding:" + (if (let Some(value) <- padding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "textHeight:" + (if (let Some(value) <- textHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "nodeSpacing:" + (if (let Some(value) <- nodeSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rankSpacing:" + (if (let Some(value) <- rankSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramPadding:" + (if (let Some(value) <- diagramPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "htmlLabels:" + (if (let Some(value) <- htmlLabels) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "hideEmptyMembersBox:" + (if (let Some(value) <- hideEmptyMembersBox) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "hierarchicalNamespaces:" + (if (let Some(value) <- hierarchicalNamespaces) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }
}

public class MermaidErConfig {
    public var useWidth: ?Float64 = None
    public var useMaxWidth: ?Bool = None
    public var theme: ?String = None
    public var look: ?String = None
    public var layout: ?String = None
    public var titleTopMargin: ?Int64 = None
    public var diagramPadding: ?Int64 = None
    public var layoutDirection: ?String = None
    public var minEntityWidth: ?Int64 = None
    public var minEntityHeight: ?Int64 = None
    public var entityPadding: ?Int64 = None
    public var nodeSpacing: ?Int64 = None
    public var rankSpacing: ?Int64 = None
    public var stroke: ?String = None
    public var fill: ?String = None
    public var fontSize: ?Int64 = None
    public MermaidErConfig() {}

    public func overlay(upper: MermaidErConfig): Unit {
        if (let Some(value) <- upper.useWidth) {
            useWidth = Some(value)
        }
        if (let Some(value) <- upper.useMaxWidth) {
            useMaxWidth = Some(value)
        }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.titleTopMargin) {
            titleTopMargin = Some(value)
        }
        if (let Some(value) <- upper.diagramPadding) {
            diagramPadding = Some(value)
        }
        if (let Some(value) <- upper.layoutDirection) {
            layoutDirection = Some(value)
        }
        if (let Some(value) <- upper.minEntityWidth) {
            minEntityWidth = Some(value)
        }
        if (let Some(value) <- upper.minEntityHeight) {
            minEntityHeight = Some(value)
        }
        if (let Some(value) <- upper.entityPadding) {
            entityPadding = Some(value)
        }
        if (let Some(value) <- upper.nodeSpacing) {
            nodeSpacing = Some(value)
        }
        if (let Some(value) <- upper.rankSpacing) {
            rankSpacing = Some(value)
        }
        if (let Some(value) <- upper.stroke) {
            stroke = Some(value)
        }
        if (let Some(value) <- upper.fill) {
            fill = Some(value)
        }
        if (let Some(value) <- upper.fontSize) {
            fontSize = Some(value)
        }
    }
    public func snapshot(): MermaidErConfig {
        let result = MermaidErConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramPadding:" + (if (let Some(value) <- diagramPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "layoutDirection:" + (if (let Some(value) <- layoutDirection) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "minEntityWidth:" + (if (let Some(value) <- minEntityWidth) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "minEntityHeight:" + (if (let Some(value) <- minEntityHeight) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "entityPadding:" + (if (let Some(value) <- entityPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "nodeSpacing:" + (if (let Some(value) <- nodeSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rankSpacing:" + (if (let Some(value) <- rankSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "fontSize:" + (if (let Some(value) <- fontSize) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "stroke:" + (if (let Some(value) <- stroke) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "fill:" + (if (let Some(value) <- fill) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "diagramPadding:" + (if (let Some(value) <- diagramPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "layoutDirection:" + (if (let Some(value) <- layoutDirection) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "minEntityWidth:" + (if (let Some(value) <- minEntityWidth) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "minEntityHeight:" + (if (let Some(value) <- minEntityHeight) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "entityPadding:" + (if (let Some(value) <- entityPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "nodeSpacing:" + (if (let Some(value) <- nodeSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rankSpacing:" + (if (let Some(value) <- rankSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "stroke:" + (if (let Some(value) <- stroke) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "fill:" + (if (let Some(value) <- fill) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "fontSize:" + (if (let Some(value) <- fontSize) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }
}

public class MermaidGanttConfig {
    public var useWidth: ?Float64 = None
    public var useMaxWidth: ?Bool = None
    public var theme: ?String = None
    public var look: ?String = None
    public var layout: ?String = None
    public var titleTopMargin: ?Int64 = None
    public var barHeight: ?Int64 = None
    public var barGap: ?Int64 = None
    public var topPadding: ?Int64 = None
    public var rightPadding: ?Int64 = None
    public var leftPadding: ?Int64 = None
    public var gridLineStartPadding: ?Int64 = None
    public var fontSize: ?Int64 = None
    public var sectionFontSize: ?MermaidCssNumber = None
    public var numberSectionStyles: ?Int64 = None
    public var axisFormat: ?String = None
    public var tickInterval: ?String = None
    public var topAxis: ?Bool = None
    public var displayMode: ?String = None
    public var weekday: ?String = None
    public MermaidGanttConfig() {}

    public func overlay(upper: MermaidGanttConfig): Unit {
        if (let Some(value) <- upper.useWidth) {
            useWidth = Some(value)
        }
        if (let Some(value) <- upper.useMaxWidth) {
            useMaxWidth = Some(value)
        }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.titleTopMargin) {
            titleTopMargin = Some(value)
        }
        if (let Some(value) <- upper.barHeight) {
            barHeight = Some(value)
        }
        if (let Some(value) <- upper.barGap) {
            barGap = Some(value)
        }
        if (let Some(value) <- upper.topPadding) {
            topPadding = Some(value)
        }
        if (let Some(value) <- upper.rightPadding) {
            rightPadding = Some(value)
        }
        if (let Some(value) <- upper.leftPadding) {
            leftPadding = Some(value)
        }
        if (let Some(value) <- upper.gridLineStartPadding) {
            gridLineStartPadding = Some(value)
        }
        if (let Some(value) <- upper.fontSize) {
            fontSize = Some(value)
        }
        if (let Some(value) <- upper.sectionFontSize) {
            sectionFontSize = Some(value)
        }
        if (let Some(value) <- upper.numberSectionStyles) {
            numberSectionStyles = Some(value)
        }
        if (let Some(value) <- upper.axisFormat) {
            axisFormat = Some(value)
        }
        if (let Some(value) <- upper.tickInterval) {
            tickInterval = Some(value)
        }
        if (let Some(value) <- upper.topAxis) {
            topAxis = Some(value)
        }
        if (let Some(value) <- upper.displayMode) {
            displayMode = Some(value)
        }
        if (let Some(value) <- upper.weekday) {
            weekday = Some(value)
        }
    }
    public func snapshot(): MermaidGanttConfig {
        let result = MermaidGanttConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "barHeight:" + (if (let Some(value) <- barHeight) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "barGap:" + (if (let Some(value) <- barGap) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "topPadding:" + (if (let Some(value) <- topPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rightPadding:" + (if (let Some(value) <- rightPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "leftPadding:" + (if (let Some(value) <- leftPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "gridLineStartPadding:" + (if (let Some(value) <- gridLineStartPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "fontSize:" + (if (let Some(value) <- fontSize) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "sectionFontSize:" + (if (let Some(value) <- sectionFontSize) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "numberSectionStyles:" + (if (let Some(value) <- numberSectionStyles) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "axisFormat:" + (if (let Some(value) <- axisFormat) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "tickInterval:" + (if (let Some(value) <- tickInterval) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "topAxis:" + (if (let Some(value) <- topAxis) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "displayMode:" + (if (let Some(value) <- displayMode) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "weekday:" + (if (let Some(value) <- weekday) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "barHeight:" + (if (let Some(value) <- barHeight) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "barGap:" + (if (let Some(value) <- barGap) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "topPadding:" + (if (let Some(value) <- topPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rightPadding:" + (if (let Some(value) <- rightPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "leftPadding:" + (if (let Some(value) <- leftPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "gridLineStartPadding:" + (if (let Some(value) <- gridLineStartPadding) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "fontSize:" + (if (let Some(value) <- fontSize) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "sectionFontSize:" + (if (let Some(value) <- sectionFontSize) {
            mermaidCssNumberKey(value)
        } else {
            "none"
        }) + ";"
        key += "numberSectionStyles:" + (if (let Some(value) <- numberSectionStyles) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "axisFormat:" + (if (let Some(value) <- axisFormat) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "tickInterval:" + (if (let Some(value) <- tickInterval) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "topAxis:" + (if (let Some(value) <- topAxis) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "displayMode:" + (if (let Some(value) <- displayMode) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "weekday:" + (if (let Some(value) <- weekday) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }
}

public class MermaidPieConfig {
    public var useWidth: ?Float64 = None
    public var useMaxWidth: ?Bool = None
    public var theme: ?String = None
    public var look: ?String = None
    public var layout: ?String = None
    public var textPosition: ?Float64 = None
    public var donutHole: ?Float64 = None
    public var legendPosition: ?String = None
    public var highlightSlice: ?String = None
    public MermaidPieConfig() {}

    public func overlay(upper: MermaidPieConfig): Unit {
        if (let Some(value) <- upper.useWidth) {
            useWidth = Some(value)
        }
        if (let Some(value) <- upper.useMaxWidth) {
            useMaxWidth = Some(value)
        }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.textPosition) {
            textPosition = Some(value)
        }
        if (let Some(value) <- upper.donutHole) {
            donutHole = Some(value)
        }
        if (let Some(value) <- upper.legendPosition) {
            legendPosition = Some(value)
        }
        if (let Some(value) <- upper.highlightSlice) {
            highlightSlice = Some(value)
        }
    }
    public func snapshot(): MermaidPieConfig {
        let result = MermaidPieConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "textPosition:" + (if (let Some(value) <- textPosition) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "donutHole:" + (if (let Some(value) <- donutHole) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "legendPosition:" + (if (let Some(value) <- legendPosition) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "highlightSlice:" + (if (let Some(value) <- highlightSlice) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "textPosition:" + (if (let Some(value) <- textPosition) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "donutHole:" + (if (let Some(value) <- donutHole) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "legendPosition:" + (if (let Some(value) <- legendPosition) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "highlightSlice:" + (if (let Some(value) <- highlightSlice) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }
}

public class MermaidMindmapConfig {
    public var useWidth: ?Float64 = None
    public var useMaxWidth: ?Bool = None
    public var theme: ?String = None
    public var look: ?String = None
    public var layout: ?String = None
    public var padding: ?Float64 = None
    public var maxNodeWidth: ?Float64 = None
    public var layoutAlgorithm: ?String = None
    public MermaidMindmapConfig() {}

    public func overlay(upper: MermaidMindmapConfig): Unit {
        if (let Some(value) <- upper.useWidth) {
            useWidth = Some(value)
        }
        if (let Some(value) <- upper.useMaxWidth) {
            useMaxWidth = Some(value)
        }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.padding) {
            padding = Some(value)
        }
        if (let Some(value) <- upper.maxNodeWidth) {
            maxNodeWidth = Some(value)
        }
        if (let Some(value) <- upper.layoutAlgorithm) {
            layoutAlgorithm = Some(value)
        }
    }
    public func snapshot(): MermaidMindmapConfig {
        let result = MermaidMindmapConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        let resolvedPadding = padding ?? 10.0
        let resolvedWidth = maxNodeWidth ?? 200.0
        key += "padding:f:" + (if (resolvedPadding == 0.0) {
            UInt64(0)
        } else {
            resolvedPadding.toBits()
        }).toString() + ";"
        key += "maxNodeWidth:f:" + (if (resolvedWidth == 0.0) {
            UInt64(0)
        } else {
            resolvedWidth.toBits()
        }).toString() + ";"
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "padding:" + (if (let Some(value) <- padding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "maxNodeWidth:" + (if (let Some(value) <- maxNodeWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "layoutAlgorithm:" + (if (let Some(value) <- layoutAlgorithm) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "padding:" + (if (let Some(value) <- padding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "maxNodeWidth:" + (if (let Some(value) <- maxNodeWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "layoutAlgorithm:" + (if (let Some(value) <- layoutAlgorithm) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        return key
    }
}

public class MermaidStateConfig {
    public var useWidth: ?Float64 = None
    public var useMaxWidth: ?Bool = None
    public var theme: ?String = None
    public var look: ?String = None
    public var layout: ?String = None
    public var wrappingWidth: ?Float64 = None
    public var minNodeWidth: ?Float64 = None
    public var titleTopMargin: ?Int64 = None
    public var arrowMarkerAbsolute: ?Bool = None
    public var dividerMargin: ?Float64 = None
    public var sizeUnit: ?Float64 = None
    public var padding: ?Float64 = None
    public var textHeight: ?Float64 = None
    public var titleShift: ?Float64 = None
    public var noteMargin: ?Float64 = None
    public var nodeSpacing: ?Int64 = None
    public var rankSpacing: ?Int64 = None
    public var forkWidth: ?Float64 = None
    public var forkHeight: ?Float64 = None
    public var miniPadding: ?Float64 = None
    public var fontSizeFactor: ?Float64 = None
    public var fontSize: ?Float64 = None
    public var labelHeight: ?Float64 = None
    public var edgeLengthFactor: ?String = None
    public var compositTitleSize: ?Float64 = None
    public var radius: ?Float64 = None
    public MermaidStateConfig() {}

    public func overlay(upper: MermaidStateConfig): Unit {
        if (let Some(value) <- upper.useWidth) {
            useWidth = Some(value)
        }
        if (let Some(value) <- upper.useMaxWidth) {
            useMaxWidth = Some(value)
        }
        if (let Some(value) <- upper.theme) {
            theme = Some(value)
        }
        if (let Some(value) <- upper.look) {
            look = Some(value)
        }
        if (let Some(value) <- upper.layout) {
            layout = Some(value)
        }
        if (let Some(value) <- upper.wrappingWidth) {
            wrappingWidth = Some(value)
        }
        if (let Some(value) <- upper.minNodeWidth) {
            minNodeWidth = Some(value)
        }
        if (let Some(value) <- upper.titleTopMargin) {
            titleTopMargin = Some(value)
        }
        if (let Some(value) <- upper.arrowMarkerAbsolute) {
            arrowMarkerAbsolute = Some(value)
        }
        if (let Some(value) <- upper.dividerMargin) {
            dividerMargin = Some(value)
        }
        if (let Some(value) <- upper.sizeUnit) {
            sizeUnit = Some(value)
        }
        if (let Some(value) <- upper.padding) {
            padding = Some(value)
        }
        if (let Some(value) <- upper.textHeight) {
            textHeight = Some(value)
        }
        if (let Some(value) <- upper.titleShift) {
            titleShift = Some(value)
        }
        if (let Some(value) <- upper.noteMargin) {
            noteMargin = Some(value)
        }
        if (let Some(value) <- upper.nodeSpacing) {
            nodeSpacing = Some(value)
        }
        if (let Some(value) <- upper.rankSpacing) {
            rankSpacing = Some(value)
        }
        if (let Some(value) <- upper.forkWidth) {
            forkWidth = Some(value)
        }
        if (let Some(value) <- upper.forkHeight) {
            forkHeight = Some(value)
        }
        if (let Some(value) <- upper.miniPadding) {
            miniPadding = Some(value)
        }
        if (let Some(value) <- upper.fontSizeFactor) {
            fontSizeFactor = Some(value)
        }
        if (let Some(value) <- upper.fontSize) {
            fontSize = Some(value)
        }
        if (let Some(value) <- upper.labelHeight) {
            labelHeight = Some(value)
        }
        if (let Some(value) <- upper.edgeLengthFactor) {
            edgeLengthFactor = Some(value)
        }
        if (let Some(value) <- upper.compositTitleSize) {
            compositTitleSize = Some(value)
        }
        if (let Some(value) <- upper.radius) {
            radius = Some(value)
        }
    }
    public func snapshot(): MermaidStateConfig {
        let result = MermaidStateConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "wrappingWidth:" + (if (let Some(value) <- wrappingWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "minNodeWidth:" + (if (let Some(value) <- minNodeWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "dividerMargin:" + (if (let Some(value) <- dividerMargin) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "sizeUnit:" + (if (let Some(value) <- sizeUnit) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "padding:" + (if (let Some(value) <- padding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "textHeight:" + (if (let Some(value) <- textHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "titleShift:" + (if (let Some(value) <- titleShift) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "noteMargin:" + (if (let Some(value) <- noteMargin) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "nodeSpacing:" + (if (let Some(value) <- nodeSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rankSpacing:" + (if (let Some(value) <- rankSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "forkWidth:" + (if (let Some(value) <- forkWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "forkHeight:" + (if (let Some(value) <- forkHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "miniPadding:" + (if (let Some(value) <- miniPadding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "fontSizeFactor:" + (if (let Some(value) <- fontSizeFactor) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "fontSize:" + (if (let Some(value) <- fontSize) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "labelHeight:" + (if (let Some(value) <- labelHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "edgeLengthFactor:" + (if (let Some(value) <- edgeLengthFactor) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "compositTitleSize:" + (if (let Some(value) <- compositTitleSize) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "radius:" + (if (let Some(value) <- radius) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "useWidth:" + (if (let Some(value) <- useWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "useMaxWidth:" + (if (let Some(value) <- useMaxWidth) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "theme:" + (if (let Some(value) <- theme) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "look:" + (if (let Some(value) <- look) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layout:" + (if (let Some(value) <- layout) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "wrappingWidth:" + (if (let Some(value) <- wrappingWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "minNodeWidth:" + (if (let Some(value) <- minNodeWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "titleTopMargin:" + (if (let Some(value) <- titleTopMargin) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "arrowMarkerAbsolute:" + (if (let Some(value) <- arrowMarkerAbsolute) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "dividerMargin:" + (if (let Some(value) <- dividerMargin) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "sizeUnit:" + (if (let Some(value) <- sizeUnit) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "padding:" + (if (let Some(value) <- padding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "textHeight:" + (if (let Some(value) <- textHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "titleShift:" + (if (let Some(value) <- titleShift) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "noteMargin:" + (if (let Some(value) <- noteMargin) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "nodeSpacing:" + (if (let Some(value) <- nodeSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "rankSpacing:" + (if (let Some(value) <- rankSpacing) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "forkWidth:" + (if (let Some(value) <- forkWidth) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "forkHeight:" + (if (let Some(value) <- forkHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "miniPadding:" + (if (let Some(value) <- miniPadding) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "fontSizeFactor:" + (if (let Some(value) <- fontSizeFactor) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "fontSize:" + (if (let Some(value) <- fontSize) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "labelHeight:" + (if (let Some(value) <- labelHeight) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "edgeLengthFactor:" + (if (let Some(value) <- edgeLengthFactor) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "compositTitleSize:" + (if (let Some(value) <- compositTitleSize) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "radius:" + (if (let Some(value) <- radius) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        return key
    }
}

public class MermaidElkConfig {
    public var mergeEdges: ?Bool = None
    public var nodePlacementStrategy: ?String = None
    public var nodePlacementAlignment: ?String = None
    public var preset: ?String = None
    public var straightenEdges: ?Bool = None
    public var lineHops: ?MermaidLineHops = None
    public var layeringStrategy: ?String = None
    public var layeringLayerBound: ?Float64 = None
    public var cycleBreakingStrategy: ?String = None
    public var forceNodeModelOrder: ?Bool = None
    public var considerModelOrder: ?String = None
    public var keepEntryNodeOnTop: ?Bool = None
    public var orientFeedbackEdges: ?Bool = None
    public MermaidElkConfig() {}

    public func overlay(upper: MermaidElkConfig): Unit {
        if (let Some(value) <- upper.mergeEdges) {
            mergeEdges = Some(value)
        }
        if (let Some(value) <- upper.nodePlacementStrategy) {
            nodePlacementStrategy = Some(value)
        }
        if (let Some(value) <- upper.nodePlacementAlignment) {
            nodePlacementAlignment = Some(value)
        }
        if (let Some(value) <- upper.preset) {
            preset = Some(value)
        }
        if (let Some(value) <- upper.straightenEdges) {
            straightenEdges = Some(value)
        }
        if (let Some(value) <- upper.lineHops) {
            lineHops = Some(value)
        }
        if (let Some(value) <- upper.layeringStrategy) {
            layeringStrategy = Some(value)
        }
        if (let Some(value) <- upper.layeringLayerBound) {
            layeringLayerBound = Some(value)
        }
        if (let Some(value) <- upper.cycleBreakingStrategy) {
            cycleBreakingStrategy = Some(value)
        }
        if (let Some(value) <- upper.forceNodeModelOrder) {
            forceNodeModelOrder = Some(value)
        }
        if (let Some(value) <- upper.considerModelOrder) {
            considerModelOrder = Some(value)
        }
        if (let Some(value) <- upper.keepEntryNodeOnTop) {
            keepEntryNodeOnTop = Some(value)
        }
        if (let Some(value) <- upper.orientFeedbackEdges) {
            orientFeedbackEdges = Some(value)
        }
    }
    public func snapshot(): MermaidElkConfig {
        let result = MermaidElkConfig();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "mergeEdges:" + (if (let Some(value) <- mergeEdges) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "nodePlacementStrategy:" + (if (let Some(value) <- nodePlacementStrategy) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "nodePlacementAlignment:" + (if (let Some(value) <- nodePlacementAlignment) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "preset:" + (if (let Some(value) <- preset) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "straightenEdges:" + (if (let Some(value) <- straightenEdges) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "lineHops:" + (if (let Some(value) <- lineHops) {
            mermaidLineHopsKey(value)
        } else {
            "none"
        }) + ";"
        key += "layeringStrategy:" + (if (let Some(value) <- layeringStrategy) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layeringLayerBound:" + (if (let Some(value) <- layeringLayerBound) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "cycleBreakingStrategy:" + (if (let Some(value) <- cycleBreakingStrategy) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "forceNodeModelOrder:" + (if (let Some(value) <- forceNodeModelOrder) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "considerModelOrder:" + (if (let Some(value) <- considerModelOrder) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "keepEntryNodeOnTop:" + (if (let Some(value) <- keepEntryNodeOnTop) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "orientFeedbackEdges:" + (if (let Some(value) <- orientFeedbackEdges) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "mergeEdges:" + (if (let Some(value) <- mergeEdges) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "nodePlacementStrategy:" + (if (let Some(value) <- nodePlacementStrategy) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "nodePlacementAlignment:" + (if (let Some(value) <- nodePlacementAlignment) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "preset:" + (if (let Some(value) <- preset) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "straightenEdges:" + (if (let Some(value) <- straightenEdges) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "lineHops:" + (if (let Some(value) <- lineHops) {
            mermaidLineHopsKey(value)
        } else {
            "none"
        }) + ";"
        key += "layeringStrategy:" + (if (let Some(value) <- layeringStrategy) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "layeringLayerBound:" + (if (let Some(value) <- layeringLayerBound) {
            "f:${value.toBits()}"
        } else {
            "none"
        }) + ";"
        key += "cycleBreakingStrategy:" + (if (let Some(value) <- cycleBreakingStrategy) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "forceNodeModelOrder:" + (if (let Some(value) <- forceNodeModelOrder) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "considerModelOrder:" + (if (let Some(value) <- considerModelOrder) {
            mermaidConfigField(value)
        } else {
            "none"
        }) + ";"
        key += "keepEntryNodeOnTop:" + (if (let Some(value) <- keepEntryNodeOnTop) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        key += "orientFeedbackEdges:" + (if (let Some(value) <- orientFeedbackEdges) {
            "b:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }
}

public class MermaidSubgraphTitleMargin {
    public var top: ?Int64 = None
    public var bottom: ?Int64 = None
    public MermaidSubgraphTitleMargin() {}

    public func overlay(upper: MermaidSubgraphTitleMargin): Unit {
        if (let Some(value) <- upper.top) {
            top = Some(value)
        }
        if (let Some(value) <- upper.bottom) {
            bottom = Some(value)
        }
    }
    public func snapshot(): MermaidSubgraphTitleMargin {
        let result = MermaidSubgraphTitleMargin();
        result.overlay(this);
        return result
    }

    public func semanticIdentity(): String {
        let group = "semantic"
        var key = ""
        return key
    }

    public func geometryIdentity(): String {
        let group = "geometry"
        var key = ""
        key += "top:" + (if (let Some(value) <- top) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "bottom:" + (if (let Some(value) <- bottom) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }

    public func paintIdentity(): String {
        let group = "paint"
        var key = ""
        return key
    }

    public func fingerprint(): String {
        let group = "all"
        var key = ""
        key += "top:" + (if (let Some(value) <- top) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        key += "bottom:" + (if (let Some(value) <- bottom) {
            "i:${value}"
        } else {
            "none"
        }) + ";"
        return key
    }
}
