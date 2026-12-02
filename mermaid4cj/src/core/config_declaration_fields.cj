package mermaid4cj.core

import std.collection.HashMap

public func mermaidHostConfigDeclarations(config: MermaidConfig): HashMap<String, MermaidConfigDeclaration> {
    let declarations = HashMap<String, MermaidConfigDeclaration>()
    for ((path, _) in config.familySettings) {
        declarations[path] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, path)
    }
    if (config.theme.isSome()) {
        declarations["theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "theme")
    }
    if (config.themeVariables.isSome()) {
        declarations["themeVariables"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "themeVariables")
    }
    if (let Some(variables) <- config.themeVariables) {
        for ((name, _) in variables) {
            let path = "themeVariables." + name;
            declarations[path] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, path)
        }
    }
    if (config.themeCSS.isSome()) {
        declarations["themeCSS"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "themeCSS")
    }
    if (config.look.isSome()) {
        declarations["look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "look")
    }
    if (config.handDrawnSeed.isSome()) {
        declarations["handDrawnSeed"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "handDrawnSeed")
    }
    if (config.layout.isSome()) {
        declarations["layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "layout")
    }
    if (config.maxTextSize.isSome()) {
        declarations["maxTextSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "maxTextSize")
    }
    if (config.maxEdges.isSome()) {
        declarations["maxEdges"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "maxEdges")
    }
    if (config.elk.mergeEdges.isSome()) {
        declarations["elk.mergeEdges"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "elk.mergeEdges")
    }
    if (config.elk.nodePlacementStrategy.isSome()) {
        declarations["elk.nodePlacementStrategy"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "elk.nodePlacementStrategy")
    }
    if (config.elk.nodePlacementAlignment.isSome()) {
        declarations["elk.nodePlacementAlignment"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "elk.nodePlacementAlignment")
    }
    if (config.elk.preset.isSome()) {
        declarations["elk.preset"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "elk.preset")
    }
    if (config.elk.straightenEdges.isSome()) {
        declarations["elk.straightenEdges"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "elk.straightenEdges")
    }
    if (config.elk.lineHops.isSome()) {
        declarations["elk.lineHops"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "elk.lineHops")
    }
    if (config.elk.layeringStrategy.isSome()) {
        declarations["elk.layeringStrategy"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "elk.layeringStrategy")
    }
    if (config.elk.layeringLayerBound.isSome()) {
        declarations["elk.layeringLayerBound"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "elk.layeringLayerBound")
    }
    if (config.elk.cycleBreakingStrategy.isSome()) {
        declarations["elk.cycleBreakingStrategy"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "elk.cycleBreakingStrategy")
    }
    if (config.elk.forceNodeModelOrder.isSome()) {
        declarations["elk.forceNodeModelOrder"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "elk.forceNodeModelOrder")
    }
    if (config.elk.considerModelOrder.isSome()) {
        declarations["elk.considerModelOrder"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "elk.considerModelOrder")
    }
    if (config.elk.keepEntryNodeOnTop.isSome()) {
        declarations["elk.keepEntryNodeOnTop"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "elk.keepEntryNodeOnTop")
    }
    if (config.elk.orientFeedbackEdges.isSome()) {
        declarations["elk.orientFeedbackEdges"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "elk.orientFeedbackEdges")
    }
    if (config.darkMode.isSome()) {
        declarations["darkMode"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "darkMode")
    }
    if (config.htmlLabels.isSome()) {
        declarations["htmlLabels"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "htmlLabels")
    }
    if (config.fontFamily.isSome()) {
        declarations["fontFamily"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "fontFamily")
    }
    if (config.altFontFamily.isSome()) {
        declarations["altFontFamily"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "altFontFamily")
    }
    if (config.securityLevel.isSome()) {
        declarations["securityLevel"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "securityLevel")
    }
    if (config.arrowMarkerAbsolute.isSome()) {
        declarations["arrowMarkerAbsolute"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "arrowMarkerAbsolute")
    }
    if (config.secure.isSome()) {
        declarations["secure"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "secure")
    }
    if (config.deterministicIds.isSome()) {
        declarations["deterministicIds"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "deterministicIds")
    }
    if (config.deterministicIDSeed.isSome()) {
        declarations["deterministicIDSeed"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "deterministicIDSeed")
    }
    if (config.wrap.isSome()) {
        declarations["wrap"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "wrap")
    }
    if (config.fontSize.isSome()) {
        declarations["fontSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "fontSize")
    }
    if (config.markdownAutoWrap.isSome()) {
        declarations["markdownAutoWrap"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "markdownAutoWrap")
    }
    if (config.suppressErrorRendering.isSome()) {
        declarations["suppressErrorRendering"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "suppressErrorRendering")
    }
    if (config.flowchart.useWidth.isSome()) {
        declarations["flowchart.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "flowchart.useWidth")
    }
    if (config.flowchart.useMaxWidth.isSome()) {
        declarations["flowchart.useMaxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.useMaxWidth")
    }
    if (config.flowchart.theme.isSome()) {
        declarations["flowchart.theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "flowchart.theme")
    }
    if (config.flowchart.look.isSome()) {
        declarations["flowchart.look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "flowchart.look")
    }
    if (config.flowchart.layout.isSome()) {
        declarations["flowchart.layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "flowchart.layout")
    }
    if (config.flowchart.titleTopMargin.isSome()) {
        declarations["flowchart.titleTopMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.titleTopMargin")
    }
    if (config.flowchart.subGraphTitleMargin.top.isSome()) {
        declarations["flowchart.subGraphTitleMargin.top"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.subGraphTitleMargin.top")
    }
    if (config.flowchart.subGraphTitleMargin.bottom.isSome()) {
        declarations["flowchart.subGraphTitleMargin.bottom"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.subGraphTitleMargin.bottom")
    }
    if (config.flowchart.arrowMarkerAbsolute.isSome()) {
        declarations["flowchart.arrowMarkerAbsolute"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.arrowMarkerAbsolute")
    }
    if (config.flowchart.diagramPadding.isSome()) {
        declarations["flowchart.diagramPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.diagramPadding")
    }
    if (config.flowchart.htmlLabels.isSome()) {
        declarations["flowchart.htmlLabels"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "flowchart.htmlLabels")
    }
    if (config.flowchart.nodeSpacing.isSome()) {
        declarations["flowchart.nodeSpacing"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.nodeSpacing")
    }
    if (config.flowchart.rankSpacing.isSome()) {
        declarations["flowchart.rankSpacing"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.rankSpacing")
    }
    if (config.flowchart.curve.isSome()) {
        declarations["flowchart.curve"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "flowchart.curve")
    }
    if (config.flowchart.padding.isSome()) {
        declarations["flowchart.padding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "flowchart.padding")
    }
    if (config.flowchart.wrappingWidth.isSome()) {
        declarations["flowchart.wrappingWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.wrappingWidth")
    }
    if (config.flowchart.minNodeWidth.isSome()) {
        declarations["flowchart.minNodeWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "flowchart.minNodeWidth")
    }
    if (config.flowchart.inheritDir.isSome()) {
        declarations["flowchart.inheritDir"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "flowchart.inheritDir")
    }
    if (config.sequence.useWidth.isSome()) {
        declarations["sequence.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.useWidth")
    }
    if (config.sequence.useMaxWidth.isSome()) {
        declarations["sequence.useMaxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.useMaxWidth")
    }
    if (config.sequence.theme.isSome()) {
        declarations["sequence.theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.theme")
    }
    if (config.sequence.look.isSome()) {
        declarations["sequence.look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.look")
    }
    if (config.sequence.layout.isSome()) {
        declarations["sequence.layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.layout")
    }
    if (config.sequence.arrowMarkerAbsolute.isSome()) {
        declarations["sequence.arrowMarkerAbsolute"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.arrowMarkerAbsolute")
    }
    if (config.sequence.hideUnusedParticipants.isSome()) {
        declarations["sequence.hideUnusedParticipants"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.hideUnusedParticipants")
    }
    if (config.sequence.activationWidth.isSome()) {
        declarations["sequence.activationWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.activationWidth")
    }
    if (config.sequence.diagramMarginX.isSome()) {
        declarations["sequence.diagramMarginX"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.diagramMarginX")
    }
    if (config.sequence.diagramMarginY.isSome()) {
        declarations["sequence.diagramMarginY"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.diagramMarginY")
    }
    if (config.sequence.actorMargin.isSome()) {
        declarations["sequence.actorMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.actorMargin")
    }
    if (config.sequence.width.isSome()) {
        declarations["sequence.width"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.width")
    }
    if (config.sequence.height.isSome()) {
        declarations["sequence.height"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.height")
    }
    if (config.sequence.boxMargin.isSome()) {
        declarations["sequence.boxMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.boxMargin")
    }
    if (config.sequence.boxTextMargin.isSome()) {
        declarations["sequence.boxTextMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.boxTextMargin")
    }
    if (config.sequence.noteMargin.isSome()) {
        declarations["sequence.noteMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.noteMargin")
    }
    if (config.sequence.messageMargin.isSome()) {
        declarations["sequence.messageMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.messageMargin")
    }
    if (config.sequence.messageAlign.isSome()) {
        declarations["sequence.messageAlign"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.messageAlign")
    }
    if (config.sequence.mirrorActors.isSome()) {
        declarations["sequence.mirrorActors"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.mirrorActors")
    }
    if (config.sequence.forceMenus.isSome()) {
        declarations["sequence.forceMenus"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.forceMenus")
    }
    if (config.sequence.bottomMarginAdj.isSome()) {
        declarations["sequence.bottomMarginAdj"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.bottomMarginAdj")
    }
    if (config.sequence.rightAngles.isSome()) {
        declarations["sequence.rightAngles"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.rightAngles")
    }
    if (config.sequence.showSequenceNumbers.isSome()) {
        declarations["sequence.showSequenceNumbers"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.showSequenceNumbers")
    }
    if (config.sequence.actorFontSize.isSome()) {
        declarations["sequence.actorFontSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.actorFontSize")
    }
    if (config.sequence.actorFontFamily.isSome()) {
        declarations["sequence.actorFontFamily"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.actorFontFamily")
    }
    if (config.sequence.actorFontWeight.isSome()) {
        declarations["sequence.actorFontWeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.actorFontWeight")
    }
    if (config.sequence.noteFontSize.isSome()) {
        declarations["sequence.noteFontSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.noteFontSize")
    }
    if (config.sequence.noteFontFamily.isSome()) {
        declarations["sequence.noteFontFamily"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.noteFontFamily")
    }
    if (config.sequence.noteFontWeight.isSome()) {
        declarations["sequence.noteFontWeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.noteFontWeight")
    }
    if (config.sequence.noteAlign.isSome()) {
        declarations["sequence.noteAlign"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.noteAlign")
    }
    if (config.sequence.messageFontSize.isSome()) {
        declarations["sequence.messageFontSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.messageFontSize")
    }
    if (config.sequence.messageFontFamily.isSome()) {
        declarations["sequence.messageFontFamily"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.messageFontFamily")
    }
    if (config.sequence.messageFontWeight.isSome()) {
        declarations["sequence.messageFontWeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.messageFontWeight")
    }
    if (config.sequence.wrap.isSome()) {
        declarations["sequence.wrap"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.wrap")
    }
    if (config.sequence.wrapPadding.isSome()) {
        declarations["sequence.wrapPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.wrapPadding")
    }
    if (config.sequence.labelBoxWidth.isSome()) {
        declarations["sequence.labelBoxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.labelBoxWidth")
    }
    if (config.sequence.labelBoxHeight.isSome()) {
        declarations["sequence.labelBoxHeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "sequence.labelBoxHeight")
    }
    if (config.sequence.messageFont.isSome()) {
        declarations["sequence.messageFont"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.messageFont")
    }
    if (config.sequence.noteFont.isSome()) {
        declarations["sequence.noteFont"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.noteFont")
    }
    if (config.sequence.actorFont.isSome()) {
        declarations["sequence.actorFont"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "sequence.actorFont")
    }
    if (config.classDiagram.useWidth.isSome()) {
        declarations["class.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.useWidth")
    }
    if (config.classDiagram.useMaxWidth.isSome()) {
        declarations["class.useMaxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.useMaxWidth")
    }
    if (config.classDiagram.theme.isSome()) {
        declarations["class.theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.theme")
    }
    if (config.classDiagram.look.isSome()) {
        declarations["class.look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.look")
    }
    if (config.classDiagram.layout.isSome()) {
        declarations["class.layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.layout")
    }
    if (config.classDiagram.titleTopMargin.isSome()) {
        declarations["class.titleTopMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.titleTopMargin")
    }
    if (config.classDiagram.arrowMarkerAbsolute.isSome()) {
        declarations["class.arrowMarkerAbsolute"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "class.arrowMarkerAbsolute")
    }
    if (config.classDiagram.dividerMargin.isSome()) {
        declarations["class.dividerMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.dividerMargin")
    }
    if (config.classDiagram.padding.isSome()) {
        declarations["class.padding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.padding")
    }
    if (config.classDiagram.textHeight.isSome()) {
        declarations["class.textHeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.textHeight")
    }
    if (config.classDiagram.nodeSpacing.isSome()) {
        declarations["class.nodeSpacing"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.nodeSpacing")
    }
    if (config.classDiagram.rankSpacing.isSome()) {
        declarations["class.rankSpacing"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.rankSpacing")
    }
    if (config.classDiagram.diagramPadding.isSome()) {
        declarations["class.diagramPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.diagramPadding")
    }
    if (config.classDiagram.htmlLabels.isSome()) {
        declarations["class.htmlLabels"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "class.htmlLabels")
    }
    if (config.classDiagram.hideEmptyMembersBox.isSome()) {
        declarations["class.hideEmptyMembersBox"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "class.hideEmptyMembersBox")
    }
    if (config.classDiagram.hierarchicalNamespaces.isSome()) {
        declarations["class.hierarchicalNamespaces"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "class.hierarchicalNamespaces")
    }
    if (config.er.useWidth.isSome()) {
        declarations["er.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.useWidth")
    }
    if (config.er.useMaxWidth.isSome()) {
        declarations["er.useMaxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.useMaxWidth")
    }
    if (config.er.theme.isSome()) {
        declarations["er.theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.theme")
    }
    if (config.er.look.isSome()) {
        declarations["er.look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.look")
    }
    if (config.er.layout.isSome()) {
        declarations["er.layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.layout")
    }
    if (config.er.titleTopMargin.isSome()) {
        declarations["er.titleTopMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.titleTopMargin")
    }
    if (config.er.diagramPadding.isSome()) {
        declarations["er.diagramPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.diagramPadding")
    }
    if (config.er.layoutDirection.isSome()) {
        declarations["er.layoutDirection"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.layoutDirection")
    }
    if (config.er.minEntityWidth.isSome()) {
        declarations["er.minEntityWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.minEntityWidth")
    }
    if (config.er.minEntityHeight.isSome()) {
        declarations["er.minEntityHeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.minEntityHeight")
    }
    if (config.er.entityPadding.isSome()) {
        declarations["er.entityPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.entityPadding")
    }
    if (config.er.nodeSpacing.isSome()) {
        declarations["er.nodeSpacing"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.nodeSpacing")
    }
    if (config.er.rankSpacing.isSome()) {
        declarations["er.rankSpacing"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.rankSpacing")
    }
    if (config.er.stroke.isSome()) {
        declarations["er.stroke"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.stroke")
    }
    if (config.er.fill.isSome()) {
        declarations["er.fill"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.fill")
    }
    if (config.er.fontSize.isSome()) {
        declarations["er.fontSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "er.fontSize")
    }
    if (config.gantt.useWidth.isSome()) {
        declarations["gantt.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.useWidth")
    }
    if (config.gantt.useMaxWidth.isSome()) {
        declarations["gantt.useMaxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.useMaxWidth")
    }
    if (config.gantt.theme.isSome()) {
        declarations["gantt.theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.theme")
    }
    if (config.gantt.look.isSome()) {
        declarations["gantt.look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.look")
    }
    if (config.gantt.layout.isSome()) {
        declarations["gantt.layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.layout")
    }
    if (config.gantt.titleTopMargin.isSome()) {
        declarations["gantt.titleTopMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.titleTopMargin")
    }
    if (config.gantt.barHeight.isSome()) {
        declarations["gantt.barHeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.barHeight")
    }
    if (config.gantt.barGap.isSome()) {
        declarations["gantt.barGap"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.barGap")
    }
    if (config.gantt.topPadding.isSome()) {
        declarations["gantt.topPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.topPadding")
    }
    if (config.gantt.rightPadding.isSome()) {
        declarations["gantt.rightPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.rightPadding")
    }
    if (config.gantt.leftPadding.isSome()) {
        declarations["gantt.leftPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.leftPadding")
    }
    if (config.gantt.gridLineStartPadding.isSome()) {
        declarations["gantt.gridLineStartPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "gantt.gridLineStartPadding")
    }
    if (config.gantt.fontSize.isSome()) {
        declarations["gantt.fontSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.fontSize")
    }
    if (config.gantt.sectionFontSize.isSome()) {
        declarations["gantt.sectionFontSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "gantt.sectionFontSize")
    }
    if (config.gantt.numberSectionStyles.isSome()) {
        declarations["gantt.numberSectionStyles"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "gantt.numberSectionStyles")
    }
    if (config.gantt.axisFormat.isSome()) {
        declarations["gantt.axisFormat"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.axisFormat")
    }
    if (config.gantt.tickInterval.isSome()) {
        declarations["gantt.tickInterval"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.tickInterval")
    }
    if (config.gantt.topAxis.isSome()) {
        declarations["gantt.topAxis"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.topAxis")
    }
    if (config.gantt.displayMode.isSome()) {
        declarations["gantt.displayMode"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.displayMode")
    }
    if (config.gantt.weekday.isSome()) {
        declarations["gantt.weekday"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "gantt.weekday")
    }
    if (config.pie.useWidth.isSome()) {
        declarations["pie.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.useWidth")
    }
    if (config.pie.useMaxWidth.isSome()) {
        declarations["pie.useMaxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.useMaxWidth")
    }
    if (config.pie.theme.isSome()) {
        declarations["pie.theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.theme")
    }
    if (config.pie.look.isSome()) {
        declarations["pie.look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.look")
    }
    if (config.pie.layout.isSome()) {
        declarations["pie.layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.layout")
    }
    if (config.pie.textPosition.isSome()) {
        declarations["pie.textPosition"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.textPosition")
    }
    if (config.pie.donutHole.isSome()) {
        declarations["pie.donutHole"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.donutHole")
    }
    if (config.pie.legendPosition.isSome()) {
        declarations["pie.legendPosition"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.legendPosition")
    }
    if (config.pie.highlightSlice.isSome()) {
        declarations["pie.highlightSlice"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "pie.highlightSlice")
    }
    if (config.mindmap.useWidth.isSome()) {
        declarations["mindmap.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "mindmap.useWidth")
    }
    if (config.mindmap.useMaxWidth.isSome()) {
        declarations["mindmap.useMaxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "mindmap.useMaxWidth")
    }
    if (config.mindmap.theme.isSome()) {
        declarations["mindmap.theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "mindmap.theme")
    }
    if (config.mindmap.look.isSome()) {
        declarations["mindmap.look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "mindmap.look")
    }
    if (config.mindmap.layout.isSome()) {
        declarations["mindmap.layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "mindmap.layout")
    }
    if (config.mindmap.padding.isSome()) {
        declarations["mindmap.padding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "mindmap.padding")
    }
    if (config.mindmap.maxNodeWidth.isSome()) {
        declarations["mindmap.maxNodeWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "mindmap.maxNodeWidth")
    }
    if (config.mindmap.layoutAlgorithm.isSome()) {
        declarations["mindmap.layoutAlgorithm"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "mindmap.layoutAlgorithm")
    }
    if (config.state.useWidth.isSome()) {
        declarations["state.useWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.useWidth")
    }
    if (config.state.useMaxWidth.isSome()) {
        declarations["state.useMaxWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.useMaxWidth")
    }
    if (config.state.theme.isSome()) {
        declarations["state.theme"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.theme")
    }
    if (config.state.look.isSome()) {
        declarations["state.look"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.look")
    }
    if (config.state.layout.isSome()) {
        declarations["state.layout"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.layout")
    }
    if (config.state.wrappingWidth.isSome()) {
        declarations["state.wrappingWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.wrappingWidth")
    }
    if (config.state.minNodeWidth.isSome()) {
        declarations["state.minNodeWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.minNodeWidth")
    }
    if (config.state.titleTopMargin.isSome()) {
        declarations["state.titleTopMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.titleTopMargin")
    }
    if (config.state.arrowMarkerAbsolute.isSome()) {
        declarations["state.arrowMarkerAbsolute"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "state.arrowMarkerAbsolute")
    }
    if (config.state.dividerMargin.isSome()) {
        declarations["state.dividerMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.dividerMargin")
    }
    if (config.state.sizeUnit.isSome()) {
        declarations["state.sizeUnit"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.sizeUnit")
    }
    if (config.state.padding.isSome()) {
        declarations["state.padding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.padding")
    }
    if (config.state.textHeight.isSome()) {
        declarations["state.textHeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.textHeight")
    }
    if (config.state.titleShift.isSome()) {
        declarations["state.titleShift"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.titleShift")
    }
    if (config.state.noteMargin.isSome()) {
        declarations["state.noteMargin"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.noteMargin")
    }
    if (config.state.nodeSpacing.isSome()) {
        declarations["state.nodeSpacing"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.nodeSpacing")
    }
    if (config.state.rankSpacing.isSome()) {
        declarations["state.rankSpacing"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.rankSpacing")
    }
    if (config.state.forkWidth.isSome()) {
        declarations["state.forkWidth"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.forkWidth")
    }
    if (config.state.forkHeight.isSome()) {
        declarations["state.forkHeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.forkHeight")
    }
    if (config.state.miniPadding.isSome()) {
        declarations["state.miniPadding"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.miniPadding")
    }
    if (config.state.fontSizeFactor.isSome()) {
        declarations["state.fontSizeFactor"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.fontSizeFactor")
    }
    if (config.state.fontSize.isSome()) {
        declarations["state.fontSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.fontSize")
    }
    if (config.state.labelHeight.isSome()) {
        declarations["state.labelHeight"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.labelHeight")
    }
    if (config.state.edgeLengthFactor.isSome()) {
        declarations["state.edgeLengthFactor"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "state.edgeLengthFactor")
    }
    if (config.state.compositTitleSize.isSome()) {
        declarations["state.compositTitleSize"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host,
            "state.compositTitleSize")
    }
    if (config.state.radius.isSome()) {
        declarations["state.radius"] = MermaidConfigDeclaration(MermaidConfigOrigin.Host, "state.radius")
    }
    return declarations
}

public func mermaidApplyAppearanceDeclarations(layer: MermaidConfig,
    declarations: HashMap<String, MermaidConfigDeclaration>): Unit {
    if (layer.flowchart.theme.isNone() && layer.theme.isSome()) {
        if (let Some(declaration) <- declarations.get("theme")) {
            declarations["flowchart.theme"] = declaration
        }
    }
    if (layer.flowchart.look.isNone() && layer.look.isSome()) {
        if (let Some(declaration) <- declarations.get("look")) {
            declarations["flowchart.look"] = declaration
        }
    }
    if (layer.flowchart.layout.isNone() && layer.layout.isSome()) {
        if (let Some(declaration) <- declarations.get("layout")) {
            declarations["flowchart.layout"] = declaration
        }
    }
    if (layer.sequence.theme.isNone() && layer.theme.isSome()) {
        if (let Some(declaration) <- declarations.get("theme")) {
            declarations["sequence.theme"] = declaration
        }
    }
    if (layer.sequence.look.isNone() && layer.look.isSome()) {
        if (let Some(declaration) <- declarations.get("look")) {
            declarations["sequence.look"] = declaration
        }
    }
    if (layer.sequence.layout.isNone() && layer.layout.isSome()) {
        if (let Some(declaration) <- declarations.get("layout")) {
            declarations["sequence.layout"] = declaration
        }
    }
    if (layer.classDiagram.theme.isNone() && layer.theme.isSome()) {
        if (let Some(declaration) <- declarations.get("theme")) {
            declarations["class.theme"] = declaration
        }
    }
    if (layer.classDiagram.look.isNone() && layer.look.isSome()) {
        if (let Some(declaration) <- declarations.get("look")) {
            declarations["class.look"] = declaration
        }
    }
    if (layer.classDiagram.layout.isNone() && layer.layout.isSome()) {
        if (let Some(declaration) <- declarations.get("layout")) {
            declarations["class.layout"] = declaration
        }
    }
    if (layer.er.theme.isNone() && layer.theme.isSome()) {
        if (let Some(declaration) <- declarations.get("theme")) {
            declarations["er.theme"] = declaration
        }
    }
    if (layer.er.look.isNone() && layer.look.isSome()) {
        if (let Some(declaration) <- declarations.get("look")) {
            declarations["er.look"] = declaration
        }
    }
    if (layer.er.layout.isNone() && layer.layout.isSome()) {
        if (let Some(declaration) <- declarations.get("layout")) {
            declarations["er.layout"] = declaration
        }
    }
    if (layer.gantt.theme.isNone() && layer.theme.isSome()) {
        if (let Some(declaration) <- declarations.get("theme")) {
            declarations["gantt.theme"] = declaration
        }
    }
    if (layer.gantt.look.isNone() && layer.look.isSome()) {
        if (let Some(declaration) <- declarations.get("look")) {
            declarations["gantt.look"] = declaration
        }
    }
    if (layer.gantt.layout.isNone() && layer.layout.isSome()) {
        if (let Some(declaration) <- declarations.get("layout")) {
            declarations["gantt.layout"] = declaration
        }
    }
    if (layer.pie.theme.isNone() && layer.theme.isSome()) {
        if (let Some(declaration) <- declarations.get("theme")) {
            declarations["pie.theme"] = declaration
        }
    }
    if (layer.pie.look.isNone() && layer.look.isSome()) {
        if (let Some(declaration) <- declarations.get("look")) {
            declarations["pie.look"] = declaration
        }
    }
    if (layer.pie.layout.isNone() && layer.layout.isSome()) {
        if (let Some(declaration) <- declarations.get("layout")) {
            declarations["pie.layout"] = declaration
        }
    }
    if (layer.mindmap.theme.isNone() && layer.theme.isSome()) {
        if (let Some(declaration) <- declarations.get("theme")) {
            declarations["mindmap.theme"] = declaration
        }
    }
    if (layer.mindmap.look.isNone() && layer.look.isSome()) {
        if (let Some(declaration) <- declarations.get("look")) {
            declarations["mindmap.look"] = declaration
        }
    }
    if (layer.mindmap.layout.isNone() && layer.layout.isSome()) {
        if (let Some(declaration) <- declarations.get("layout")) {
            declarations["mindmap.layout"] = declaration
        }
    }
    if (layer.state.theme.isNone() && layer.theme.isSome()) {
        if (let Some(declaration) <- declarations.get("theme")) {
            declarations["state.theme"] = declaration
        }
    }
    if (layer.state.look.isNone() && layer.look.isSome()) {
        if (let Some(declaration) <- declarations.get("look")) {
            declarations["state.look"] = declaration
        }
    }
    if (layer.state.layout.isNone() && layer.layout.isSome()) {
        if (let Some(declaration) <- declarations.get("layout")) {
            declarations["state.layout"] = declaration
        }
    }
}

internal func mermaidGeometryDeclaration(path: String, config: MermaidConfig): Bool {
    if (path == "themeVariables") {
        return false
    }
    if (path.startsWith("themeVariables.")) {
        if (let Some(variables) <- config.themeVariables) {
            return mermaidThemeGeometryNames(variables).contains(path[15..])
        };
        return false
    }
    if (path == "themeCSS") {
        return !mermaidCssGeometryKey(config.themeCSS ?? "").isEmpty()
    }
    match (path) {
        case "look" => return true
        case "layout" => return true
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
        case "htmlLabels" => return true
        case "fontFamily" => return true
        case "altFontFamily" => return true
        case "wrap" => return true
        case "fontSize" => return true
        case "markdownAutoWrap" => return true
        case "flowchart.useWidth" => return true
        case "flowchart.look" => return true
        case "flowchart.layout" => return true
        case "flowchart.titleTopMargin" => return true
        case "flowchart.subGraphTitleMargin.top" => return true
        case "flowchart.subGraphTitleMargin.bottom" => return true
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
        case "sequence.look" => return true
        case "sequence.layout" => return true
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
        case "sequence.bottomMarginAdj" => return true
        case "sequence.rightAngles" => return true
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
        case "class.look" => return true
        case "class.layout" => return true
        case "class.titleTopMargin" => return true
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
        case "er.fontSize" => return true
        case "gantt.useWidth" => return true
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
        case "pie.look" => return true
        case "pie.layout" => return true
        case "pie.textPosition" => return true
        case "pie.donutHole" => return true
        case "pie.legendPosition" => return true
        case "mindmap.useWidth" => return true
        case "mindmap.look" => return true
        case "mindmap.layout" => return true
        case "mindmap.padding" => return true
        case "mindmap.maxNodeWidth" => return true
        case "mindmap.layoutAlgorithm" => return true
        case "state.useWidth" => return true
        case "state.look" => return true
        case "state.layout" => return true
        case "state.wrappingWidth" => return true
        case "state.minNodeWidth" => return true
        case "state.titleTopMargin" => return true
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
