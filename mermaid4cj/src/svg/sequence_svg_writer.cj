package mermaid4cj.svg

import mermaid4cj.core.{ThemePaints, SeriesPalette, mermaidThemePaints}
import mermaid4cj.core.DiagramKind
import std.collection.{ArrayList, HashMap, HashSet}
import std.sort.sort
import std.math.{abs, ceil, round}
import mermaid4cj.svg.xml.XmlWriter
import mermaid4cj.layout.GraphPoint
import mermaid4cj.core.{MermaidFontStyle, MermaidLabelLayout, MermaidLabelParser, MermaidLabelProfile,
    MermaidLabelRole, MermaidLabelSyntax, MermaidMeasuredLabel, MermaidRenderOptions, SequenceControl, SequenceControlKind, SequenceDiagram, SequenceEventKind,
    SequenceCentralConnection, SequenceEvent, SequenceParticipant, SequenceMessage, SequenceMessageType, SequenceNote, SequenceNotePlacement, SequenceParticipantType, SequencePropertyValue,
    MermaidTextRole, MermaidCssNumber, MermaidStyleElement, MermaidStyleResolver, mermaidCssLength, mermaidCssFontWeight, mermaidCssColorText,
    mermaidContrastInk, mermaidOutputColorStatus, mermaidJsNumberString, mermaidDefaultTextMeasurer, mermaidResolveOutputPaint, mermaidSafeHref, mermaidTextPresentation, mermaidThemeRoot}

private let sequenceFrameTabHeight = 20.0
private let sequenceLoopWidth = 28.0
private let sequenceLoopLabelInset = 36.0

public class SequenceSvgWriter {
    public SequenceSvgWriter() {}

    public func write(diagram: SequenceDiagram, options: MermaidRenderOptions): String {
        let config = options.config.sequence
        let authoredWidth = if (options.isConfigExplicit("sequence.useWidth")) {
            config.useWidth.flatMap({value =>
                if (value > 0.0 && !value.isNaN() && !value.isInf()) { Some(value) } else { None<Float64> }
            })
        } else { None<Float64> }
        let budget = if (let Some(width) <- authoredWidth) {
            Some(min(width, options.availableWidth ?? width))
        } else { options.availableWidth }
        let root = mermaidThemeRoot(options, DiagramKind.Sequence).font
        let compact = sequenceCompact(options) && root.weight == 400 && !root.italic && root.letterSpacing == 0.0
        let (loose, width) = draw(diagram, options, authoredWidth, budget, false, root, compact)
        if (let Some(limit) <- budget && limit > 0.0 && width > limit) {
            let (tight, tightWidth) = draw(diagram, options, authoredWidth, budget, true, root, compact)
            if (tightWidth < width) { return tight }
        }
        return loose
    }

    private func draw(diagram: SequenceDiagram, options: MermaidRenderOptions, authoredWidth: ?Float64,
        budget: ?Float64, tight: Bool, root: MermaidFontStyle, compact: Bool): (String, Float64) {
        let theme = mermaidThemePaints(options, DiagramKind.Sequence)
        let diagramConfig = options.config
        let config = diagramConfig.sequence
        let neo = (config.look ?? diagramConfig.look ?? "classic") == "neo"
        let noteResolver: ?MermaidStyleResolver = if (diagramConfig.themeCSS.isSome()) {
            MermaidStyleResolver(options)
        } else { None }
        let used = HashSet<String>()
        if (config.hideUnusedParticipants ?? false) {
            for (message in diagram.messages) {
                used.add(message.source)
                used.add(message.target)
            }
        }
        let visibleActors = ArrayList<SequenceParticipant>()
        for (actor in diagram.participants) {
            if (!(config.hideUnusedParticipants ?? false) || used.contains(actor.id)) {
                visibleActors.add(actor)
            }
        }
        let participants = visibleActors.toArray()
        let actorCount = participants.size
        let notePad = if (tight) { min(6.0, Float64(config.noteMargin ?? 10)) } else { Float64(config.noteMargin ?? 10) }
        let configuredActorWidth = if (options.isConfigExplicit("sequence.width")) { config.width ?? 64 } else { 64 }
        let configuredActorHeight = if (options.isConfigExplicit("sequence.height")) { config.height ?? 44 }
            else if (compact) { Int64(round(root.size * 1.5)) + 20 } else { 44 }
        let configuredActorGap = if (options.isConfigExplicit("sequence.actorMargin")) { config.actorMargin ?? 40 } else { 40 }
        let actorWidth = if (tight) { min(48.0, Float64(configuredActorWidth)) } else { Float64(configuredActorWidth) }
        let actorGap = if (tight) { min(8.0, Float64(configuredActorGap)) } else { Float64(configuredActorGap) }
        let marginX = if (!options.isConfigExplicit("sequence.diagramMarginX")) {
            8.0
        } else {
            Float64(config.diagramMarginX ?? 8)
        }
        let wrap: ?Float64 = if (tight) {
            let maxWrap = if (compact) { sequenceCompactWrapWidth(options) } else { 160.0 }
            Some(min(maxWrap, max(32.0, ((budget ?? 320.0) - 2.0 * marginX) /
                Float64(max(1, actorCount)) - actorGap - 24.0)))
        } else { None }
        let actorLabels = Array<MermaidMeasuredLabel>(actorCount, {
            i => sequenceLabel(participants[i].description, options, MermaidLabelRole.Node, width: wrap,
                wrap: participants[i].wrap)
        })
        let actorSizes = Array<(Float64, Float64)>(actorCount, {
            i => sequenceActorSize(participants[i].participantType, actorLabels[i], actorWidth,
                Float64(configuredActorHeight), if (tight) { 8.0 } else { 16.0 }, neo)
        })
        let actorWidths = Array<Float64>(actorCount, {i => actorSizes[i][0]})
        let events = diagram.events
        let createdAt = HashMap<String, Int64>()
        let destroyedAt = HashMap<String, Int64>()
        if (compact) {
            for (event in events) {
                match (event.kind) {
                    case SequenceEventKind.Create =>
                        if (let Some(index) <- event.associatedMessageIndex && index >= 0 && index < diagram.messages.size) {
                            let message = diagram.messages[index]
                            if (event.actor == message.target && message.source != message.target) {
                                createdAt[event.actor] = index
                            }
                        }
                    case SequenceEventKind.Destroy =>
                        if (let Some(index) <- event.associatedMessageIndex && index >= 0 && index < diagram.messages.size) {
                            let message = diagram.messages[index]
                            if (event.actor == message.source || event.actor == message.target) {
                                destroyedAt[event.actor] = index
                            }
                        }
                    case _ => ()
                }
            }
        }
        var actorHeight = 0.0
        var footerHeight = 0.0
        let actorIndices = HashMap<String, Int64>()
        for (i in 0..actorCount) {
            let actor = participants[i].id
            actorIndices[actor] = i
            if (!createdAt.contains(actor)) {
                actorHeight = max(actorHeight, actorSizes[i][1])
            }
            if (!destroyedAt.contains(actor)) {
                footerHeight = max(footerHeight, actorSizes[i][1])
            }
        }
        let activationWidth = max(1.0, Float64(config.activationWidth ?? 10))
        let mirrorActors = config.mirrorActors ?? true
        let compactTitle = diagram.title.flatMap({title =>
            if (!compact || title.isEmpty()) { return None<MermaidMeasuredLabel> }
            let font = MermaidFontStyle(family: root.family, size: root.size, weight: 700)
            let parsed = MermaidLabelParser.parse(title, MermaidLabelProfile(MermaidLabelSyntax.Literal, html: false), font: font)
            let measured = MermaidLabelLayout.measure(parsed, measurer: mermaidDefaultTextMeasurer(options.textMeasurer),
                availableWidth: if (tight) { Some(max(120.0, (budget ?? 320.0) - 2.0 * marginX)) } else { None })
            return Some(svgMeasuredLabelGeometry(measured, root.size))
        })
        let titleHeight = if (let Some(title) <- compactTitle) { title.height + 12.0 }
            else if (!compact && diagram.title.isSome()) { 34.0 } else { 0.0 }
        let boxPad = if (tight) { min(6.0, Float64(config.boxMargin ?? 10)) } else { Float64(config.boxMargin ?? 10) }
        let boxTextMargin = Float64(config.boxTextMargin ?? 5)
        let boxLabels = Array<MermaidMeasuredLabel>(diagram.boxes.size, {
            i => sequenceLabel(diagram.boxes[i].name ?? "", options, MermaidLabelRole.Title, width: wrap,
                wrap: diagram.boxes[i].wrap)
        })
        var groupTitleHeight = 0.0
        for (i in 0..diagram.boxes.size) {
            if (!diagram.boxes[i].participantIndices.isEmpty()) {
                let labelHeight = boxLabels[i].height
                let titleGap = if (compact) {
                    if (labelHeight > 0.0) { labelHeight + 4.0 } else { 0.0 }
                } else { labelHeight + boxTextMargin }
                groupTitleHeight = max(groupTitleHeight, boxPad + titleGap)
            }
        }
        let marginY = if (options.isConfigExplicit("sequence.diagramMarginY")) {
            Float64(config.diagramMarginY ?? 8)
        } else { 8.0 }
        let headerY = marginY + titleHeight + groupTitleHeight
        let eventTop = headerY + actorHeight + 6.0
        let defaultMessageGap = 14.0
        let messageGap = max(4.0, defaultMessageGap + Float64(config.messageMargin ?? 35) - 35.0)
        let eventGap = 20.0 + messageGap
        let controlBadge: ?(Float64, Float64) = if (options.isConfigExplicit("sequence.labelBoxWidth") ||
            options.isConfigExplicit("sequence.labelBoxHeight")) {
            Some((max(50.0, config.labelBoxWidth ?? 50.0),
                max(1.0, config.labelBoxHeight ?? 20.0) + (if (neo) { 15.0 } else { 0.0 })))
        } else { None }
        let positions = sequenceColumns(diagram, options, participants, actorWidths, actorGap, marginX, notePad, wrap,
            boxPad, compact, activationWidth, tight, createdAt)
        let frames = if (compact && !diagram.controls.isEmpty()) {
            prepareCompactSequenceFrames(diagram, options, positions, participants, wrap, notePad, activationWidth, tight)
        } else { HashMap<Int64, SequenceControlFrame>() }
        var minimumControlWidth = 0.0
        var cursor = eventTop
        var previousBottom = headerY + actorHeight
        let captions = Array<?MermaidMeasuredLabel>(diagram.controls.size, repeat: None<MermaidMeasuredLabel>)
        let messageY = HashMap<Int64, Float64>()
        let messageDepths = Array<(Int64, Int64)>(diagram.messages.size, repeat: (0, 0))
        let active = HashMap<String, Int64>()
        let createY = HashMap<String, Float64>()
        let destroyY = HashMap<String, Float64>()
        let destroyOrder = ArrayList<String>()
        let closedActivations = ArrayList<(Int64, Float64)>()
        let pendingActivations = HashMap<String, ArrayList<Int64>>()
        let loopExtents = HashMap<String, Float64>()
        let eventY = Array<Float64>(events.size, repeat: 0.0)
        for (i in 0..events.size) {
            let event = events[i]
            eventY[i] = cursor
            match (event.kind) {
                case SequenceEventKind.Message =>
                    let message = diagram.messages[event.messageIndex]
                    let fromDepth = active.get(message.source) ?? 0
                    let starting = if (compact) {
                        sequenceStartingActivations(events, i + 1, message.target)
                    } else if (message.activateTarget) { 1 } else { 0 }
                    let toDepth = (active.get(message.target) ?? 0) + starting
                    messageDepths[event.messageIndex] = (fromDepth, toDepth)
                    let room = if (compact) { sequenceMessageWrapRoom(message, options, wrap, positions) } else { None<Float64> }
                    let label = sequenceMessageLabel(message, options, wrap, compact: compact, room: room)
                    let loop = message.source == message.target
                    let createdHeight = if (createdAt.get(message.target) == Some(event.messageIndex)) {
                        actorIndices.get(message.target).map({index => actorSizes[index][1]}) ?? 0.0
                    } else { 0.0 }
                    let before = if (loop) { max(0.0, label.height / 2.0 - 11.0) } else { max(0.0, label.height + 2.0 - 6.0) }
                    let after = if (loop) { max(22.0, label.height / 2.0 + 11.0) } else { 0.0 }
                    let y = if (compact) {
                        if (loop) { cursor + messageGap + max(0.0, (label.height - 22.0) / 2.0) } else {
                            cursor + messageGap + max(if (label.height > 0.0) { label.height + 2.0 } else { 6.0 },
                                if (createdHeight > 0.0) { createdHeight / 2.0 - messageGap + 6.0 } else { 0.0 })
                        }
                    } else if (loop) { max(cursor, previousBottom + 8.0 + before) } else {
                        max(cursor, previousBottom + 6.0) + messageGap + max(6.0, label.height + 2.0)
                    }
                    eventY[i] = y
                    messageY[event.messageIndex] = y
                    previousBottom = y + after
                    if (loop) {
                        let from = sequenceActivationEdge(0.0, fromDepth, activationWidth, true)
                        let to = sequenceActivationEdge(0.0, toDepth, activationWidth, true)
                        let badgeWidth = sequenceNumberBadgeWidth(message, options, compact)
                        let rightmost = if (compact) {
                            max(activationWidth + badgeWidth, max(from, to) + badgeWidth / 2.0) +
                                sequenceLoopLabelInset + label.width
                        } else {
                            max(from + max(sequenceLoopWidth, sequenceLoopLabelInset + label.width),
                                to + (if (neo) { 3.0 } else { 0.0 }) + 8.0)
                        }
                        loopExtents[message.source] = max(loopExtents.get(message.source) ?? 0.0, rightmost)
                    }
                    cursor = if (compact) { if (loop) { y + after } else { y } }
                    else if (loop) { y + max(eventGap, after + 8.0) } else { y + 6.0 }
                    if (createdHeight > 0.0) {
                        createY[message.target] = y
                        cursor = max(cursor, y + createdHeight / 2.0 - 6.0)
                    }
                    if (compact) {
                        let crossY = y + after + 16.0
                        if (destroyedAt.get(message.source) == Some(event.messageIndex)) {
                            destroyY[message.source] = crossY
                            destroyOrder.add(message.source)
                            cursor = max(cursor, crossY + 6.0)
                        }
                        if (!loop && destroyedAt.get(message.target) == Some(event.messageIndex)) {
                            destroyY[message.target] = crossY
                            destroyOrder.add(message.target)
                            cursor = max(cursor, crossY + 6.0)
                        }
                    }
                case SequenceEventKind.Note =>
                    let note = diagram.notes[event.noteIndex]
                    let label = sequenceLabel(note.text, options, MermaidLabelRole.Note, width: wrap, wrap: note.wrap)
                    let inset = sequenceNotePadding(note, options, notePad)
                    let half = label.height / 2.0 + (if (compact) { max(4.0, inset - 4.0) } else { inset })
                    let y = if (compact) { cursor + 10.0 + half } else { max(cursor, previousBottom + 8.0 + half) }
                    eventY[i] = y
                    previousBottom = y + half
                    cursor = if (compact) { y + half } else { y + max(eventGap, half + 8.0) }
                case SequenceEventKind.ControlStart | SequenceEventKind.ControlDivider =>
                    let control = diagram.controls[event.controlIndex]
                    if (compact) {
                        if (let Some(frame) <- frames.get(i) && frame.end >= 0) {
                            if (let SequenceEventKind.ControlStart <- event.kind) {
                                let top = cursor + (if (frame.isRect) { 8.0 } else { 12.0 })
                                eventY[i] = top
                                cursor = top + (if (frame.isRect) { 0.0 } else {
                                    max(sequenceFrameTabHeight, (frame.captions[0].map({label => label.height}) ?? 0.0) + 2.0)
                                })
                            } else {
                                let y = cursor + 12.0
                                eventY[i] = y
                                cursor = y + (frame.captions[frame.dividerOrdinals[i]].map({label => label.height}) ?? 0.0)
                            }
                        }
                    } else if (let SequenceControlKind.Rect <- control.kind) {
                        cursor += eventGap
                    } else {
                        let (badgeWidth, badgeHeight) = if (let SequenceEventKind.ControlStart <- event.kind) {
                            controlBadge ?? (0.0, 0.0)
                        } else { (0.0, 0.0) }
                        let title = if (badgeWidth > 0.0) { control.text } else { controlLabel(control) }
                        let caption = sequenceLabel(title, options, MermaidLabelRole.Title, width: wrap, wrap: control.wrap)
                        captions[event.controlIndex] = caption
                        minimumControlWidth = max(minimumControlWidth,
                            badgeWidth + caption.width + Float64(control.depth) * 20.0 + 24.0)
                        let lift = if (let SequenceEventKind.ControlStart <- event.kind) { 22.0 } else { 10.0 }
                        let y = max(cursor, previousBottom + 8.0 + lift)
                        eventY[i] = y
                        previousBottom = y - lift + max(badgeHeight, caption.height)
                        cursor = max(y + eventGap, previousBottom + 8.0)
                    }
                case SequenceEventKind.ControlEnd =>
                    cursor += if (compact) { 12.0 } else { eventGap }
                    if (compact) { eventY[i] = cursor }
                case SequenceEventKind.Autonumber | SequenceEventKind.Create | SequenceEventKind.Destroy |
                    SequenceEventKind.CentralConnection => ()
                case SequenceEventKind.Activate =>
                    active[event.actor] = event.activationDepth
                    if (!compact && !event.implicit) { cursor += eventGap }
                    if (compact && actorIndices.contains(event.actor) && event.matchingEvent.isNone()) {
                        let pending = pendingActivations.get(event.actor) ?? ArrayList<Int64>()
                        pending.add(i)
                        pendingActivations[event.actor] = pending
                    }
                case SequenceEventKind.Deactivate =>
                    active[event.actor] = event.activationDepth
                    if (!compact && !event.implicit) { cursor += eventGap }
                    if (let Some(start) <- event.matchingEvent && compact && actorIndices.contains(event.actor)) {
                        cursor = max(cursor, eventY[start] + 14.0)
                        closedActivations.add((start, cursor))
                    }
                case _ => cursor += eventGap
            }
        }
        var left = marginX
        var right = if (actorCount == 0) { marginX + actorWidth } else {
            positions[participants[actorCount - 1].id] + actorWidths[actorCount - 1] / 2.0
        }
        for ((actor, extent) in loopExtents) {
            right = max(right, positions[actor] + extent)
        }
        for (note in diagram.notes) {
            if (sequenceHasNoteActors(note, positions)) {
                let noteWidth = sequencePlacedNoteWidth(note, positions, sequenceNoteWidth(note, options, notePad, wrap),
                    tight, compact)
                let x = sequenceNoteCenter(note, positions, noteWidth, compact: compact)
                left = min(left, x - noteWidth / 2.0)
                right = max(right, x + noteWidth / 2.0)
            }
        }
        let boxes = ArrayList<(Int64, Float64, Float64)>()
        for (i in 0..diagram.boxes.size) {
            var x0 = Float64.Max
            var x1 = -Float64.Max
            for (j in 0..participants.size) {
                let actor = participants[j]
                if (actor.boxIndex != Some(i)) { continue }
                let x = positions[actor.id]
                x0 = min(x0, x - actorWidths[j] / 2.0)
                x1 = max(x1, x + actorWidths[j] / 2.0)
            }
            if (x0 > x1) { continue }
            let extra = max(0.0, (boxLabels[i].width - (x1 - x0)) / 2.0) + boxPad
            boxes.add((i, x0 - extra, x1 + extra))
            left = min(left, x0 - extra)
            right = max(right, x1 + extra)
        }
        for (i in 0..events.size) {
            if (let Some(frame) <- frames.get(i) && frame.start == i) {
                left = min(left, frame.left)
                right = max(right, frame.right)
            }
        }
        if (let Some(title) <- compactTitle) {
            let cx = (left + right) / 2.0
            left = min(left, cx - title.width / 2.0)
            right = max(right, cx + title.width / 2.0)
        }
        let contentWidth = right - left
        let naturalWidth = max(contentWidth, minimumControlWidth) + marginX * 2.0
        let width = max(naturalWidth, authoredWidth ?? 0.0)
        let shift = (width - contentWidth) / 2.0 - left
        let originX = if (compact && actorCount > 0) { positions[participants[0].id] } else { 0.0 }
        let originY = if (compact) { marginY + titleHeight } else { 0.0 }
        let offset = if (compact) { -originX } else { shift }
        for (participant in participants) {
            positions[participant.id] = positions[participant.id] + offset
        }
        let footerY = if (compact) { cursor + 20.0 - originY } else { max(cursor, previousBottom + 20.0) }
        let bottomMargin = if (mirrorActors) {
            footerHeight + Float64((config.bottomMarginAdj ?? 1) - 1)
        } else { 0.0 }
        let neoAllowance = if (neo && actorCount > 0) { 30.0 } else { 0.0 }
        let height = footerY + originY + bottomMargin + marginY + neoAllowance +
            (if (compact && !boxes.isEmpty()) { boxPad } else { 0.0 })

        let out = StringBuilder(4096 + diagram.source.size)
        let autoSize = options.cssVariables && authoredWidth.isNone()
        let viewportWidth = if (autoSize) { ceil(width) } else { width }
        let viewportHeight = if (autoSize) { ceil(height) } else { height }
        let displayWidth = authoredWidth ?? viewportWidth
        let displayHeight = if (viewportWidth > 0.0) {
            viewportHeight * (displayWidth / viewportWidth)
        } else { viewportHeight }
        let responsive = config.useMaxWidth ?? true
        let sizing = if (options.isConfigExplicit("sequence.useMaxWidth")) {
            if (responsive) { "max-width:100%;height:auto" } else { "max-width:none;height:auto" }
        } else { "" }
        let svg = SvgDocument(out, options, options.classPrefix + "-sequence mermaid4cj-sequence",
            "0 0 " + svgRouteCoordinate(viewportWidth) + " " + svgRouteCoordinate(viewportHeight),
            svgRouteCoordinate(displayWidth), svgRouteCoordinate(displayHeight), sizing,
            diagram: if (options.cssVariables) { Some("sequence") } else { None<String> },
            alignedTheme: if (options.cssVariables) {
                Some(SvgDocumentTheme(theme, root, responsive))
            } else { None<SvgDocumentTheme> }, scopeId: !compact)
        let xml = svg.body
        if (compact) {
            xml.start("g")
            xml.attribute("transform", "translate(" + svgRouteCoordinate(originX + shift) + "," +
                svgRouteCoordinate(originY) + ")")
        } else {
            appendStyle(xml, options, theme, svg.usesAlignedTheme)
        }
        let boxesLayer = SvgDocumentLayer(svg, compact)
        let rectsLayer = SvgDocumentLayer(svg, compact)
        let lifeLayer = SvgDocumentLayer(svg, compact)
        let activationsLayer = SvgDocumentLayer(svg, compact)
        let framesLayer = SvgDocumentLayer(svg, compact)
        let edgesLayer = SvgDocumentLayer(svg, compact)
        let destroysLayer = SvgDocumentLayer(svg, compact)
        let labelsLayer = SvgDocumentLayer(svg, compact)
        let notesLayer = SvgDocumentLayer(svg, compact)
        let actorsLayer = SvgDocumentLayer(svg, compact)
        let boxXml = boxesLayer.writer
        let actorXml = actorsLayer.writer
        let lifeXml = lifeLayer.writer
        let edgeXml = edgesLayer.writer
        let labelXml = labelsLayer.writer
        let noteXml = notesLayer.writer
        let activationXml = activationsLayer.writer
        let frameXml = framesLayer.writer
        let rectXml = rectsLayer.writer
        let destroyXml = destroysLayer.writer
        if (!svgUseInlineEndpoints(options, DiagramKind.Sequence) || neo) {
            appendMarkers(xml, options.idPrefix, theme, diagram.messages)
        }
        if (neo && actorCount > 0) {
            appendSequenceShadow(xml, options.idPrefix, config.theme ?? diagramConfig.theme ?? "")
        }
        if (let Some(title) <- compactTitle) {
            appendCssLabel(xml, title, "sequence-title", width / 2.0 - originX - shift, -titleHeight,
                title: true, centeredBaseline: true, semanticSpans: supportsSemanticCssLabel(title))
        } else if (!compact && let Some(title) <- diagram.title) {
            xml.start("text")
            xml.attribute("class", "sequence-title")
            xml.attribute("x", (width / 2.0).toString())
            xml.attribute("y", "24")
            xml.attribute("text-anchor", "middle")
            xml.text(title)
            xml.end()
        }
        let contrast = HashMap<String, ?String>()
        let boxInks: Array<?String> = if (compact) {
            Array<?String>(diagram.boxes.size, {i => sequenceContrast(diagram.boxes[i].fill, contrast)})
        } else { [] }
        for ((index, x0, x1) in boxes) {
            let box = diagram.boxes[index]
            let y = if (compact) { 0.0 } else { 20.0 + titleHeight }
            boxXml.start("g")
            boxXml.attribute("class", "sequence-box")
            if (let Some(name) <- box.name) { boxXml.attribute("data-id", name) }
            boxXml.start("rect")
            boxXml.attribute("x", svgRouteCoordinate(x0 + offset))
            boxXml.attribute("y", svgRouteCoordinate(y))
            boxXml.attribute("width", svgRouteCoordinate(x1 - x0))
            boxXml.attribute("height", svgRouteCoordinate(if (compact) { footerY + bottomMargin + boxPad } else { height - y - 12.0 }))
            if (compact) {
                boxXml.attribute("fill", theme.surfaceAlt)
                boxXml.attribute("stroke", theme.border)
                let fill = if (box.fill.toAsciiLower() == "transparent" && !sequenceExplicitTransparentBox(diagram, index)) {
                    ""
                } else { box.fill }
                appendCompactSequenceRegionPaint(boxXml, fill)
            } else {
                boxXml.attribute("rx", "4")
                let paint = mermaidResolveOutputPaint(box.fill).rgba
                boxXml.attribute("fill", paint ?? theme.surfaceAlt)
                if (paint.isNone()) { boxXml.attribute("fill-opacity", "0.5") }
                boxXml.attribute("stroke", theme.border)
            }
            boxXml.end()
            appendCssLabel(boxXml, boxLabels[index], "sequence-box-label", (x0 + x1) / 2.0 + offset,
                y + (if (compact) { boxPad / 2.0 + 2.0 } else { boxTextMargin }),
                fill: if (compact) { boxInks[index] ?? theme.muted } else { theme.foreground }, centeredBaseline: compact)
            boxXml.end()
        }
        if (!compact) {
            for (i in 0..events.size) {
                let event = events[i]
                match (event.kind) {
                    case SequenceEventKind.Create => createY[event.actor] = sequenceEventY(event, messageY, eventY[i])
                    case SequenceEventKind.Destroy =>
                        let y = sequenceEventY(event, messageY, eventY[i])
                        let loop = event.associatedMessageIndex.map({index =>
                            let message = diagram.messages[index]
                            message.source == message.target
                        }) ?? false
                        destroyY[event.actor] = y + (if (loop) { 22.0 } else { 0.0 }) + 16.0
                    case _ => ()
                }
            }
            for (participant in participants) {
                if (destroyY.contains(participant.id)) { destroyOrder.add(participant.id) }
            }
        } else {
            for (participant in participants) {
                if (let Some(pending) <- pendingActivations.get(participant.id)) {
                    for (i in 0..pending.size) {
                        let start = pending[pending.size - i - 1]
                        closedActivations.add((start, max(footerY + originY, eventY[start] + 14.0)))
                    }
                }
            }
            for (i in 0..closedActivations.size) {
                let (start, end) = closedActivations[closedActivations.size - i - 1]
                let event = events[start]
                let x = positions[event.actor] + Float64(max(0, event.activationDepth - 1)) * 4.0
                appendActivation(activationXml, x, eventY[start] - originY,
                    end - eventY[start], width: activationWidth, actor: Some(event.actor))
            }
        }
        if (compact && mirrorActors) {
            for (i in 0..actorCount) {
                let actor = participants[i]
                if (destroyY.contains(actor.id)) { continue }
                appendParticipant(actorXml, options, actor, actorLabels[i],
                    positions[actor.id] - actorWidths[i] / 2.0, footerY, actorWidths[i], actorSizes[i][1], neo,
                    footer: true, compact: true)
            }
        }
        if (!compact) {
            xml.start("g")
            xml.attribute("class", "actors")
        }
        for (i in 0..actorCount) {
            let participant = participants[i]
            let boxWidth = actorWidths[i]
            let cx = positions[participant.id]
            let boxHeight = actorSizes[i][1]
            let top = createY.get(participant.id).map({y => y - originY - boxHeight / 2.0}) ??
                (headerY + actorHeight - boxHeight - originY)
            let bottom = destroyY.get(participant.id).map({y => y - originY}) ?? footerY
            appendParticipant(actorXml, options, participant, actorLabels[i],
                cx - boxWidth / 2.0, top, boxWidth, boxHeight, neo, compact: compact)
            if (compact) {
                if (bottom > top + boxHeight) {
                    lifeXml.start("path")
                    lifeXml.attribute("class", "sequence-lifeline")
                    lifeXml.attribute("data-id", participant.id)
                    lifeXml.attribute("d", "M" + svgRouteCoordinate(cx) + "," +
                        svgRouteCoordinate(top + boxHeight) + "V" + svgRouteCoordinate(bottom))
                    lifeXml.end()
                }
            } else {
                appendLifeLine(lifeXml, cx, top + boxHeight, max(top + boxHeight, bottom))
                if (mirrorActors && !destroyY.contains(participant.id)) {
                    appendParticipant(actorXml, options, participant, actorLabels[i],
                        cx - boxWidth / 2.0, footerY, boxWidth, boxHeight, neo, footer: true)
                }
            }
        }
        if (!compact) {
            xml.end()
            xml.start("g")
            xml.attribute("class", "sequence-events")
        }
        let rectInks = ArrayList<?String>()
        for (i in 0..events.size) {
            let event = events[i]
            let y = sequenceEventY(event, messageY, eventY[i]) - originY
            match (event.kind) {
                case SequenceEventKind.Message =>
                    let message = diagram.messages[event.messageIndex]
                    let (sourceDepth, targetDepth) = messageDepths[event.messageIndex]
                    let source = positions[message.source]
                    let target = positions[message.target]
                    let forward = target >= source
                    let loop = message.source == message.target
                    let from = sequenceActivationEdge(source, sourceDepth, activationWidth, forward)
                    let to = if (createdAt.get(message.target) == Some(event.messageIndex)) {
                        let targetActor = actorIndices[message.target]
                        let clearance = match (participants[targetActor].participantType) {
                            case SequenceParticipantType.Participant | SequenceParticipantType.Collections |
                                SequenceParticipantType.Queue => actorWidths[targetActor] / 2.0 + 1.0
                            case _ => 18.0
                        }
                        target + (if (forward) { -clearance } else { clearance })
                    } else { sequenceActivationEdge(target, targetDepth, activationWidth, loop || !forward) }
                    let ink = if (!compact) { None<String> } else if (!rectInks.isEmpty()) {
                        rectInks[rectInks.size - 1]
                    } else {
                        sequenceBoxInk(boxes, boxInks, offset, min(from, to), max(from, to))
                    }
                    appendMessage(edgeXml, labelXml, options, theme, message, from, to, y, wrap, neo, boxes, offset,
                        compact: compact, eventId: event.signalIndex ?? i, positions: positions, ink: ink)
                case SequenceEventKind.Note => appendNote(noteXml, options, diagram.notes[event.noteIndex], positions, y,
                    notePad, wrap, theme, noteResolver, compact: compact, eventId: event.signalIndex ?? i)
                case SequenceEventKind.Activate =>
                    if (let Some(x) <- positions.get(event.actor) && !compact) {
                        let end = if (let Some(pair) <- event.matchingEvent) {
                            sequenceEventY(events[pair], messageY, eventY[pair]) - originY
                        } else { footerY }
                        appendActivation(activationXml, x + Float64(max(0, event.activationDepth - 1)) * 4.0,
                            y, max(14.0, end - y), width: activationWidth)
                    }
                case SequenceEventKind.ControlStart =>
                    if (compact) {
                        if (let Some(frame) <- frames.get(i) && frame.isRect && frame.end >= 0) {
                            rectInks.add(sequenceContrast(frame.control.text, contrast))
                        }
                        continue
                    }
                    let start = y - 22.0
                    let end = event.matchingEvent.map({pair => eventY[pair] + 6.0 - originY}) ?? footerY
                    let control = diagram.controls[event.controlIndex]
                    appendControlStart(frameXml, options, control, marginX,
                        start, width - marginX * 2.0, max(eventGap, end - start), controlBadge, theme,
                        captions[event.controlIndex])
                case SequenceEventKind.ControlDivider =>
                    if (!compact) {
                        appendControlDivider(frameXml, diagram.controls[event.controlIndex], marginX, y - 10.0,
                            width - marginX * 2.0, captions[event.controlIndex].getOrThrow())
                    }
                case SequenceEventKind.ControlEnd =>
                    if (let Some(frame) <- frames.get(i) && compact) {
                        if (frame.isRect) {
                            if (!rectInks.isEmpty()) { rectInks.remove(at: rectInks.size - 1) }
                        } else {
                            let frameInk: (Float64, Float64) -> ?String = if (rectInks.isEmpty()) {
                                {left: Float64, right: Float64 => sequenceBoxInk(boxes, boxInks, offset, left, right)}
                            } else {
                                let rectInk = rectInks[rectInks.size - 1]
                                {_left: Float64, _right: Float64 => rectInk}
                            }
                            appendCompactSequenceFrame(frameXml, options, frame, eventY, originX, originY, positions,
                                theme, frameInk)
                        }
                    }
                case SequenceEventKind.Deactivate | SequenceEventKind.Autonumber |
                    SequenceEventKind.Create | SequenceEventKind.Destroy | SequenceEventKind.CentralConnection => ()
            }
        }
        if (!compact) { xml.end() }
        if (!destroyY.isEmpty()) {
            if (!compact) {
                xml.start("g")
                xml.attribute("class", "sequence-destroys")
                xml.attribute("fill", "none")
                xml.attribute("stroke", theme.line)
                xml.attribute("stroke-width", "1.5")
                xml.attribute("stroke-linecap", "round")
            }
            for (actor in destroyOrder) {
                appendDestroyCross(destroyXml, actor, positions[actor], destroyY[actor] - originY)
            }
            if (!compact) { xml.end() }
        }
        if (compact) {
            let small = svgRouteCoordinate(round(root.size * 0.875))
            boxesLayer.append(xml, "sequence-boxes", [("font-size", small)])
            var lastEvent = events.size
            while (lastEvent > 0) {
                lastEvent--
                if (let Some(frame) <- frames.get(lastEvent) && frame.end == lastEvent && frame.isRect) {
                    appendCompactSequenceRect(rectXml, frame, eventY, originX, originY)
                }
            }
            rectsLayer.append(xml, "sequence-rects", [("fill", theme.surfaceAlt)])
            lifeLayer.append(xml, "sequence-lifelines", [("fill", "none"), ("stroke", theme.border)])
            activationsLayer.append(xml, "sequence-activations", [("fill", theme.surface), ("stroke", theme.border)])
            framesLayer.append(xml, "sequence-frames", [("font-size", small), ("stroke", theme.border)])
            edgesLayer.append(xml, "sequence-edges", [("fill", "none"), ("stroke", theme.line), ("stroke-linecap", "round")])
            destroysLayer.append(xml, "sequence-destroys", [("fill", "none"), ("stroke", theme.line),
                ("stroke-width", "1.5"), ("stroke-linecap", "round")])
            labelsLayer.append(xml, "sequence-edge-labels", [("font-size", small)])
            notesLayer.append(xml, "sequence-notes", [("font-size", small), ("fill", theme.surfaceAlt), ("stroke", theme.border)])
            actorsLayer.append(xml, "sequence-nodes", [])
            xml.end()
        }
        return (svg.finish(), naturalWidth)
    }

    private func sequenceContrast(fill: String, cache: HashMap<String, ?String>): ?String {
        if (let Some(value) <- cache.get(fill)) { return value }
        let value = mermaidContrastInk(fill, true, HashMap<String, String>())
        cache[fill] = value
        return value
    }

    private func sequenceBoxInk(boxes: ArrayList<(Int64, Float64, Float64)>, inks: Array<?String>, shift: Float64,
        left: Float64, right: Float64): ?String {
        for ((index, x0, x1) in boxes) {
            if (left >= x0 + shift && right <= x1 + shift) { return inks[index] }
        }
        return None
    }

    private func sequenceActivationEdge(x: Float64, depth: Int64, width: Float64, right: Bool): Float64 {
        if (depth <= 0) { return x }
        return if (right) { x + width / 2.0 + Float64(depth - 1) * 4.0 } else { x - width / 2.0 }
    }

    // Like the renderer, establish adjacent gaps first, then satisfy wider spans
    // shortest-first by sharing any missing space among their gaps.
    private func sequenceColumns(diagram: SequenceDiagram, options: MermaidRenderOptions, participants: Array<SequenceParticipant>, widths: Array<Float64>,
        actorGap: Float64, margin: Float64, notePad: Float64, wrap: ?Float64, boxPad: Float64,
        compact: Bool, activationWidth: Float64, tight: Bool, createdAt: HashMap<String, Int64>): HashMap<String, Float64> {
        let count = widths.size
        let index = HashMap<String, Int64>()
        let result = HashMap<String, Float64>()
        if (count == 0) { return result }
        for (i in 0..count) {
            index[participants[i].id] = i
        }
        let gaps = Array<Float64>(count - 1, {
            i =>
                let left = participants[i].boxIndex
                let right = participants[i + 1].boxIndex
                let boundary = if (left != right) {
                    (if (left.isSome()) { boxPad } else { 0.0 }) + (if (right.isSome()) { boxPad } else { 0.0 })
                } else { 0.0 }
                (widths[i] + widths[i + 1]) / 2.0 + actorGap + boundary
        })
        let required = HashMap<Int64, Float64>()
        for (messageIndex in 0..diagram.messages.size) {
            let message = diagram.messages[messageIndex]
            let from = index[message.source]
            let to = index[message.target]
            let width = sequenceMessageLabel(message, options, wrap, compact: compact).width
            let badgeWidth = sequenceNumberBadgeWidth(message, options, compact)
            if (from == to) {
                let clearance = if (compact) { 16.0 + activationWidth } else { 34.0 }
                sequenceNeed(required, count, from, from + 1, sequenceLoopLabelInset + width + clearance + badgeWidth)
            } else {
                let inset = sequenceMessagePadding(message, options, wrap, compact: compact)
                let clearance = if (compact) { 2.0 * inset + activationWidth } else { max(34.0, 2.0 * inset) }
                let central = if (let SequenceCentralConnection.NoConnection <- message.connection) { 0.0 } else {
                    if (compact) { 16.0 } else { 0.0 }
                }
                let created = if (createdAt.get(message.target) == Some(messageIndex)) { widths[to] / 2.0 } else { 0.0 }
                sequenceNeed(required, count, min(from, to), max(from, to), width + clearance + badgeWidth + central + created)
            }
        }
        for (note in diagram.notes) {
            if (!sequenceHasNoteActors(note, index)) { continue }
            let width = sequenceNoteWidth(note, options, notePad, wrap)
            let first = index[note.actors[0]]
            let last = index[note.actors[note.actors.size - 1]]
            match (note.placement) {
                case SequenceNotePlacement.LeftOf => sequenceNeed(required, count, first - 1, first, width + 30.0)
                case SequenceNotePlacement.RightOf => sequenceNeed(required, count, last, last + 1, width + 30.0)
                case SequenceNotePlacement.Over =>
                    if (first == last) {
                        sequenceNeed(required, count, first - 1, first, width / 2.0 + 10.0)
                        sequenceNeed(required, count, first, first + 1, width / 2.0 + 10.0)
                    } else {
                        let overhang = if (!compact) { 0.0 } else if (tight) { 16.0 } else { 32.0 }
                        sequenceNeed(required, count, min(first, last), max(first, last), width - overhang)
                    }
            }
        }
        let spans = ArrayList<Int64>()
        for ((key, width) in required) {
            let first = key / count
            if (key % count - first == 1) {
                gaps[first] = max(gaps[first], width)
            } else {
                spans.add(key)
            }
        }
        sort(spans, lessThan: {left, right =>
            let leftSpan = left % count - left / count
            let rightSpan = right % count - right / count
            leftSpan < rightSpan || (leftSpan == rightSpan && left < right)
        })
        for (key in spans) {
            let first = key / count
            let last = key % count
            var existing = 0.0
            for (i in first..last) { existing += gaps[i] }
            let extra = max(0.0, required[key] - existing) / Float64(last - first)
            for (i in first..last) { gaps[i] += extra }
        }
        var x = margin + widths[0] / 2.0
        for (i in 0..count) {
            if (i > 0) { x += gaps[i - 1] }
            result[participants[i].id] = x
        }
        return result
    }

    private func sequenceNeed(required: HashMap<Int64, Float64>, count: Int64, first: Int64, last: Int64,
        width: Float64): Unit {
        if (first >= 0 && last < count && first < last) {
            let key = first * count + last
            required[key] = max(required.get(key) ?? 0.0, width)
        }
    }

    private func sequenceEventY(event: SequenceEvent, messageY: HashMap<Int64, Float64>, row: Float64): Float64 {
        return event.associatedMessageIndex.flatMap({index => messageY.get(index)}) ?? row
    }

    private func sequenceStartingActivations(events: ArrayList<SequenceEvent>, start: Int64, actor: String): Int64 {
        var starting = 0
        for (i in start..events.size) {
            let event = events[i]
            match (event.kind) {
                case SequenceEventKind.Activate =>
                    if (event.actor == actor) { starting++ }
                case SequenceEventKind.Deactivate | SequenceEventKind.CentralConnection |
                    SequenceEventKind.Create | SequenceEventKind.Destroy => ()
                case _ => return starting
            }
        }
        return starting
    }

    private func appendStyle(xml: XmlWriter, options: MermaidRenderOptions, theme: ThemePaints, inherited: Bool): Unit {
        let idPrefix = options.idPrefix
        let out = StringBuilder()
        if (!inherited) {
            appendSvgStyleScope(out, idPrefix)
            out.append("{")
            out.append(theme.rootStyle + ";--_w:700;--_fm:monospace")
            out.append(";font-family:Arial,sans-serif;font-size:14px}")
        }
        appendSvgStyleScopeSelector(out, idPrefix, "text")
        out.append("{fill:")
        out.append(theme.foreground)
        out.append("}")
        appendSvgStyleScopeSelector(out, idPrefix, ".messageText")
        out.append("{fill:" + theme.foreground + "}")
        appendSvgStyleScopeSelector(out, idPrefix, ".actor-box")
        out.append("{fill:")
        out.append(theme.surface)
        out.append(";stroke:")
        out.append(theme.border)
        out.append(";stroke-width:1.5}")
        appendSvgStyleScopeSelector(out, idPrefix, ".actor-line")
        out.append("{stroke:")
        out.append(theme.line)
        out.append(";stroke-width:1;stroke-dasharray:3 3}")
        appendSvgStyleScopeSelector(out, idPrefix, ".message-line")
        out.append("{stroke:")
        out.append(theme.line)
        out.append(";stroke-width:1.6;fill:none}")
        appendSvgStyleScopeSelector(out, idPrefix, ".message-dotted")
        out.append("{stroke-dasharray:4 4}")
        appendSvgStyleScopeSelector(out, idPrefix, ".note")
        out.append("{fill:" + theme.surfaceAlt + ";stroke:" + theme.border + ";stroke-width:1.2}")
        appendSvgStyleScopeSelector(out, idPrefix, ".activation")
        out.append("{fill:")
        out.append(theme.background)
        out.append(";stroke:")
        out.append(theme.line)
        out.append(";stroke-width:1}")
        appendSvgStyleScopeSelector(out, idPrefix, ".sequence-control")
        out.append("{fill:")
        out.append(theme.background)
        out.append(";stroke:")
        out.append(theme.line)
        out.append(";stroke-width:1;stroke-dasharray:5 3;opacity:.92}")
        appendSvgStyleScopeSelector(out, idPrefix, ".sequence-control-divider")
        out.append("{stroke:")
        out.append(theme.line)
        out.append(";stroke-width:1;stroke-dasharray:4 4}")
        appendSequenceFontRule(out, options, ".actors .actor text", MermaidLabelRole.Node)
        appendSequenceFontRule(out, options, "g.note>text", MermaidLabelRole.Note)
        appendSequenceFontRule(out, options, ".messageText", MermaidLabelRole.Edge)
        appendSequenceFontRule(out, options, ".sequence-title", MermaidLabelRole.Title)
        appendSequenceFontRule(out, options, ".sequence-box-label", MermaidLabelRole.Title)
        appendSequenceFontRule(out, options, ".sequence-control-label", MermaidLabelRole.Title)
        appendSequenceFontRule(out, options, ".sequence-control-keyword", MermaidLabelRole.Title)
        xml.start("style")
        xml.text(out.toString())
        xml.end()
    }

    private func sequenceMarker(kind: SequenceMessageType): String {
        if (sequenceHalfHead(kind).isSome()) { return "" }
        return match (kind) {
            case SequenceMessageType.SolidOpen | SequenceMessageType.DottedOpen |
                SequenceMessageType.SolidPoint | SequenceMessageType.DottedPoint => ""
            case SequenceMessageType.SolidCross | SequenceMessageType.DottedCross => "cross"
            case _ => "arrow"
        }
    }

    private func appendMarkers(xml: XmlWriter, idPrefix: String, theme: ThemePaints,
        messages: ArrayList<SequenceMessage>): Unit {
        var arrow = false
        var cross = false
        for (message in messages) {
            match (sequenceMarker(message.messageType)) {
                case "arrow" => arrow = true
                case "cross" => cross = true
                case _ => ()
            }
        }
        if (!arrow && !cross) { return }
        xml.start("defs")
        if (arrow) {
            beginSvgMarker(xml, idPrefix + "-seq-arrow", "0 0 10 10", "9", "5", "8")
            xml.start("path")
            xml.attribute("d", "M 0 0 L 10 5 L 0 10 z")
            xml.attribute("fill", theme.line)
            xml.end()
            xml.end()
        }
        if (cross) {
            beginSvgMarker(xml, idPrefix + "-seq-cross", "0 0 10 10", "9", "5", "8", orient: "auto")
            xml.start("path")
            xml.attribute("d", "M 1 1 L 9 9 M 9 1 L 1 9")
            xml.attribute("stroke", theme.line)
            xml.attribute("stroke-width", "2")
            xml.end()
            xml.end()
        }
        xml.end()
    }

    private func appendSequenceShadow(xml: XmlWriter, idPrefix: String, theme: String): Unit {
        xml.start("defs")
        xml.start("filter")
        xml.identifier("id", idPrefix + "-seq-shadow")
        xml.attribute("height", "130%")
        xml.attribute("width", "130%")
        xml.start("feDropShadow")
        xml.attribute("dx", "4")
        xml.attribute("dy", "4")
        xml.attribute("stdDeviation", "0")
        xml.attribute("flood-opacity", "0.06")
        xml.attribute("flood-color", if (theme == "redux" || theme == "redux-color") { "#000" } else { "#fff" })
        xml.end()
        xml.end()
        xml.end()
    }

    private func sequenceActorSize(kind: SequenceParticipantType, label: MermaidMeasuredLabel,
        minWidth: Float64, minHeight: Float64, padding: Float64, neo: Bool): (Float64, Float64) {
        let width = max(minWidth, label.width + 2.0 * padding)
        let height = max(minHeight, label.height + 20.0)
        return match (kind) {
            case SequenceParticipantType.Actor | SequenceParticipantType.Boundary | SequenceParticipantType.Control |
                SequenceParticipantType.Entity | SequenceParticipantType.Database =>
                (max(40.0, label.width + 8.0), (if (neo) { 50.0 } else { 38.0 }) + label.height)
            case SequenceParticipantType.Collections => (width + 5.0, height + 5.0)
            case SequenceParticipantType.Queue => (width + 12.0, height)
            case _ => (width, height)
        }
    }

    private func appendParticipant(xml: XmlWriter, options: MermaidRenderOptions, participant: SequenceParticipant,
        label: MermaidMeasuredLabel, x: Float64, y: Float64, width: Float64, height: Float64, neo: Bool,
        footer!: Bool = false, compact!: Bool = false): Unit {
        let theme = mermaidThemePaints(options, DiagramKind.Sequence)
        let participantType = participant.participantType
        let id = if (footer) { participant.id + "-bottom" } else { participant.id }
        let cx = x + width / 2.0
        let center = svgRouteCoordinate(cx)
        let at = {dy: Float64 => svgRouteCoordinate(y + dy)}
        let along = {dx: Float64 => svgRouteCoordinate(cx + dx)}
        xml.start("g")
        xml.attribute("class", "actor actor-" + participantTypeClass(participantType) +
            (if (compact && footer) { " actor-footer" } else { "" }))
        if (compact) { xml.attribute("data-id", participant.id) }
        else { xml.identifier("id", options.idPrefix + "-" + id) }
        let staticLink = if (footer) { None<String> } else { appendParticipantMetadata(xml, participant) }
        if (neo) {
            xml.start("g")
            xml.attribute("class", "sequence-neo-shape")
            xml.attribute("filter", "url(#" + options.idPrefix + "-seq-shadow)")
        }
        var baseline = y + height / 2.0 + 5.0
        var labelX = cx
        var labelOffset = 0.0
        match (participantType) {
            case SequenceParticipantType.Actor =>
                sequenceCircle(xml, cx, y + 7.0, 6.0, theme.surface, theme.border)
                sequencePath(xml, "M${center},${at(13.0)}V${at(24.0)}M${along(-10.0)},${at(17.0)}H${along(10.0)}" +
                    "M${along(-8.0)},${at(34.0)}L${center},${at(24.0)}L${along(8.0)},${at(34.0)}", "none", theme.border)
                baseline = y + 51.0
            case SequenceParticipantType.Boundary =>
                sequencePath(xml, "M${along(-19.0)},${at(6.0)}V${at(28.0)}M${along(-19.0)},${at(17.0)}H${along(-8.0)}",
                    "none", theme.border)
                sequenceCircle(xml, cx + 3.0, y + 17.0, 11.0, theme.surface, theme.border)
                baseline = y + 51.0
            case SequenceParticipantType.Control =>
                sequenceCircle(xml, cx, y + 21.0, 11.0, theme.surface, theme.border)
                sequencePath(xml, "M${along(5.0)},${at(5.0)}L${along(-1.0)},${at(10.0)}L${along(5.0)},${at(15.0)}",
                    "none", theme.border)
                baseline = y + 51.0
            case SequenceParticipantType.Entity =>
                sequenceCircle(xml, cx, y + 15.0, 11.0, theme.surface, theme.border)
                sequencePath(xml, "M${along(-11.0)},${at(30.0)}H${along(11.0)}", "none", theme.border)
                baseline = y + 51.0
            case SequenceParticipantType.Database =>
                let l = along(-14.0)
                let r = along(14.0)
                sequencePath(xml, "M${l},${at(7.0)}V${at(27.0)}A14,5 0 0 0 ${r},${at(27.0)}" +
                    "V${at(7.0)}A14,5 0 0 0 ${l},${at(7.0)}Z", theme.surface, theme.border)
                sequencePath(xml, "M${l},${at(7.0)}A14,5 0 0 0 ${r},${at(7.0)}", "none", theme.border)
                baseline = y + 51.0
            case SequenceParticipantType.Collections =>
                sequenceActorBox(xml, x + 5.0, y, width - 5.0, height - 5.0, paint: if (compact) { Some(theme) } else { None })
                sequenceActorBox(xml, x, y + 5.0, width - 5.0, height - 5.0, paint: if (compact) { Some(theme) } else { None })
                if (compact) {
                    labelX -= 2.5
                    labelOffset = 2.5
                }
            case SequenceParticipantType.Queue =>
                if (compact) { labelX -= 3.0 }
                let l = svgRouteCoordinate(x + 6.0)
                let r = svgRouteCoordinate(x + width - 6.0)
                let ry = svgRouteCoordinate(height / 2.0)
                let top = at(0.0)
                let bottom = at(height)
                sequencePath(xml, "M${l},${top}H${r}A6,${ry} 0 0 1 ${r},${bottom}H${l}A6,${ry} 0 0 1 ${l},${top}Z",
                    theme.surface, theme.border)
                sequencePath(xml, "M${r},${top}A6,${ry} 0 0 0 ${r},${bottom}", "none", theme.border)
            case _ => sequenceActorBox(xml, x, y, width, height, paint: if (compact) { Some(theme) } else { None })
        }
        if (neo) { xml.end() }
        let top = if (baseline == y + 51.0) {
            y + (if (neo) { 50.0 } else { 38.0 })
        } else { y + (height - label.height) / 2.0 + labelOffset }
        if (let Some(href) <- staticLink) {
            xml.start("a")
            xml.attribute("href", href)
        }
        appendCssLabel(xml, label, if (compact) { "sequence-label" } else { "" }, labelX, top, fill: if (compact) { None } else { Some(theme.foreground) },
            centeredBaseline: compact)
        if (staticLink.isSome()) { xml.end() }
        xml.end()
    }

    private func appendParticipantMetadata(xml: XmlWriter, participant: SequenceParticipant): ?String {
        if (participant.links.isEmpty() && participant.properties.isEmpty() && participant.details.isEmpty()) { return None }
        xml.start("metadata")
        xml.start("actor")
        xml.attribute("xmlns", "urn:mermaid4cj:sequence")
        xml.attribute("data-actor-id", participant.id)
        var safeCount = 0
        var staticLink: ?String = None
        for (link in participant.links) {
            xml.start("link")
            xml.attribute("label", link.label)
            if (let Some(href) <- link.safeTarget.flatMap({value => mermaidSafeHref(value)})) {
                xml.attribute("target", href)
                staticLink = href
                safeCount += 1
            }
            xml.end()
        }
        for (property in participant.properties) {
            xml.start("property")
            xml.attribute("name", property.name)
            writeParticipantValue(xml, property.value)
            xml.end()
        }
        for (detail in participant.details) {
            xml.start("details")
            xml.text(detail.target)
            xml.end()
        }
        xml.end()
        xml.end()
        return if (safeCount == 1) { staticLink } else { None }
    }

    private func writeParticipantValue(xml: XmlWriter, value: SequencePropertyValue): Unit {
        match (value) {
            case SequencePropertyValue.Null => xml.attribute("type", "null")
            case SequencePropertyValue.Text(text) =>
                xml.attribute("type", "string")
                xml.text(text)
            case SequencePropertyValue.Number(number) =>
                xml.attribute("type", "number")
                xml.text(mermaidJsNumberString(number))
            case SequencePropertyValue.Flag(flag) =>
                xml.attribute("type", "boolean")
                xml.text(flag.toString())
            case SequencePropertyValue.Items(items) =>
                xml.attribute("type", "array")
                for (item in items) {
                    xml.start("item")
                    writeParticipantValue(xml, item)
                    xml.end()
                }
            case SequencePropertyValue.Fields(fields) =>
                xml.attribute("type", "object")
                for (field in fields) {
                    xml.start("property")
                    xml.attribute("name", field.name)
                    writeParticipantValue(xml, field.value)
                    xml.end()
                }
        }
    }

    private func sequenceActorBox(xml: XmlWriter, x: Float64, y: Float64, width: Float64, height: Float64,
        paint!: ?ThemePaints = None): Unit {
        xml.start("rect")
        if (paint.isNone()) { xml.attribute("class", "actor-box") }
        xml.attribute("x", svgRouteCoordinate(x))
        xml.attribute("y", svgRouteCoordinate(y))
        xml.attribute("width", svgRouteCoordinate(width))
        xml.attribute("height", svgRouteCoordinate(height))
        if (let Some(theme) <- paint) {
            xml.attribute("fill", theme.surface)
            xml.attribute("stroke", theme.border)
            xml.attribute("style", svgThemeRoundedStyle)
        } else { xml.attribute("rx", "4") }
        xml.end()
    }

    private func sequenceCircle(xml: XmlWriter, x: Float64, y: Float64, radius: Float64, fill: String, stroke: String): Unit {
        xml.start("circle")
        xml.attribute("cx", svgRouteCoordinate(x))
        xml.attribute("cy", svgRouteCoordinate(y))
        xml.attribute("r", svgRouteCoordinate(radius))
        xml.attribute("fill", fill)
        xml.attribute("stroke", stroke)
        xml.end()
    }

    private func sequencePath(xml: XmlWriter, d: String, fill: String, stroke: String): Unit {
        xml.start("path")
        xml.attribute("d", d)
        xml.attribute("fill", fill)
        xml.attribute("stroke", stroke)
        xml.end()
    }

    private func participantTypeClass(participantType: SequenceParticipantType): String {
        match (participantType) {
            case SequenceParticipantType.Actor => return "person"
            case SequenceParticipantType.Boundary => return "boundary"
            case SequenceParticipantType.Control => return "control"
            case SequenceParticipantType.Entity => return "entity"
            case SequenceParticipantType.Database => return "database"
            case SequenceParticipantType.Collections => return "collections"
            case SequenceParticipantType.Queue => return "queue"
            case _ => return "participant"
        }
    }

    private func appendLifeLine(xml: XmlWriter, x: Float64, y1: Float64, y2: Float64): Unit {
        xml.start("line")
        xml.attribute("class", "actor-line")
        xml.attribute("x1", svgRouteCoordinate(x))
        xml.attribute("y1", svgRouteCoordinate(y1))
        xml.attribute("x2", svgRouteCoordinate(x))
        xml.attribute("y2", svgRouteCoordinate(y2))
        xml.end()
    }

    private func appendDestroyCross(xml: XmlWriter, actor: String, x: Float64, y: Float64): Unit {
        let left = svgRouteCoordinate(x - 6.0)
        let right = svgRouteCoordinate(x + 6.0)
        let top = svgRouteCoordinate(y - 6.0)
        let bottom = svgRouteCoordinate(y + 6.0)
        xml.start("path")
        xml.attribute("class", "sequence-destroy")
        xml.attribute("data-id", actor)
        xml.attribute("d", "M${left},${top}L${right},${bottom}M${right},${top}L${left},${bottom}")
        xml.end()
    }

    private func appendMessage(xml: XmlWriter, labelXml: XmlWriter, options: MermaidRenderOptions, theme: ThemePaints,
        message: SequenceMessage, x1: Float64, x2: Float64, y: Float64, wrap: ?Float64, neo: Bool,
        boxes: ArrayList<(Int64, Float64, Float64)>, shift: Float64, compact!: Bool, eventId!: Int64,
        positions!: HashMap<String, Float64>, ink!: ?String = None): Unit {
        if (compact) {
            appendSequenceMessage(xml, labelXml, options, theme, message, x1, x2, y, wrap, eventId, positions, ink)
            return
        }
        let loop = message.source == message.target
        let y2 = if (loop) { y + 22.0 } else { y }
        let tipDirection = if (loop || x2 < x1) { -1.0 } else { 1.0 }
        let endX = if (!neo) { x2 } else if (let SequenceMessageType.SolidOpen <- message.messageType) {
            x2
        } else { x2 - tipDirection * 3.0 }
        let startX = if (let SequenceMessageType.BidirectionalSolid | SequenceMessageType.BidirectionalDotted
            <- message.messageType && neo) {
            x1 + (if (loop) { 1.0 } else { tipDirection }) * 3.0
        } else { x1 }
        let inlineEndpoints = svgUseInlineEndpoints(options, DiagramKind.Sequence) && !neo
        let marker = sequenceMarker(message.messageType)
        let kind = if (marker == "arrow") { "point" } else { marker }
        let trim = if (inlineEndpoints) { svgEndpointTrim(kind) } else { 0.0 }
        let doubled = if (let SequenceMessageType.BidirectionalSolid | SequenceMessageType.BidirectionalDotted
            <- message.messageType) { true } else { false }
        let start = svgRouteCoordinate(startX + (if (doubled) { (if (loop) { 1.0 } else { tipDirection }) * trim } else { 0.0 }))
        let end = svgRouteCoordinate(endX - tipDirection * trim)
        let top = svgRouteCoordinate(y)
        let bottom = svgRouteCoordinate(y2)
        let half = sequenceHalfHead(message.messageType)
        xml.start("g")
        xml.attribute("class", "message")
        xml.start("path")
        xml.attribute("class", if (isDotted(message.messageType)) { "message-line message-dotted" } else { "message-line" })
        let path = if (loop) {
            let inner = svgRouteCoordinate(x1 + sequenceLoopWidth - 6.0)
            let outer = svgRouteCoordinate(x1 + sequenceLoopWidth)
            if (options.config.sequence.rightAngles ?? false) {
                "M${start},${top}H${outer}V${bottom}H${end}"
            } else {
                "M${start},${top}H${inner}A6,6 0 0 1 ${outer},${svgRouteCoordinate(y + 6.0)}" +
                    "V${svgRouteCoordinate(y2 - 6.0)}A6,6 0 0 1 ${inner},${bottom}H${end}"
            }
        } else {
            "M${start},${top}L${end},${bottom}"
        }
        xml.attribute("d", path)
        if (!inlineEndpoints && half.isNone()) { appendMessageMarker(xml, options, message.messageType) }
        xml.end()
        if (inlineEndpoints && !kind.isEmpty()) {
            appendSvgEndpoint(xml, kind, GraphPoint(endX, y2), GraphPoint(endX - tipDirection, y2),
                theme.line, theme.background)
            if (doubled) {
                let inward = if (loop) { 1.0 } else { tipDirection }
                appendSvgEndpoint(xml, kind, GraphPoint(startX, y), GraphPoint(startX + inward, y),
                    theme.line, theme.background)
            }
        }

        if (let Some((atStart, lower, stick)) <- half) {
            let x = if (atStart) { startX } else { endX }
            let tipY = if (atStart) { y } else { y2 }
            let dir = if (atStart && !loop) { -tipDirection } else { tipDirection }
            let lowerOnCanvas = if (loop && !atStart) { !lower } else { lower }
            let wing = tipY + (if (lowerOnCanvas) { 1.0 } else { -1.0 }) * (if (stick) { 5.0 } else { 4.5 })
            let base = svgRouteCoordinate(x - dir * 8.0)
            let leg = "M${svgRouteCoordinate(x)},${svgRouteCoordinate(tipY)}L${base},${svgRouteCoordinate(wing)}"
            sequencePath(xml, if (stick) { leg } else { leg + "V" + svgRouteCoordinate(tipY) + "Z" },
                if (stick) { "none" } else { theme.line }, if (stick) { theme.line } else { "none" })
        } else if (let SequenceMessageType.SolidPoint | SequenceMessageType.DottedPoint <- message.messageType) {
            let back = svgRouteCoordinate(endX - tipDirection * 8.0)
            sequencePath(xml, "M${back},${svgRouteCoordinate(y2 - 4.5)}L${end},${bottom}L${back},${svgRouteCoordinate(y2 + 4.5)}",
                "none", theme.line)
        }
        match (message.connection) {
            case SequenceCentralConnection.Source | SequenceCentralConnection.Dual =>
                sequenceCircle(xml, x1, y, 4.0, theme.line, "none")
            case _ => ()
        }
        match (message.connection) {
            case SequenceCentralConnection.Target | SequenceCentralConnection.Dual =>
                sequenceCircle(xml, x2, y2, 4.0, theme.line, "none")
            case _ => ()
        }
        let label = sequenceMessageLabel(message, options, wrap)
        let labelPadding = sequenceMessagePadding(message, options, wrap)
        let (labelX, anchor) = if (loop) {
            (x1 + sequenceLoopLabelInset + label.width / 2.0, "middle")
        } else {
            match (options.config.sequence.messageAlign ?? "center") {
                case "left" => (min(x1, x2) + labelPadding, "start")
                case "right" => (max(x1, x2) - labelPadding, "end")
                case _ => ((x1 + x2) / 2.0, "middle")
            }
        }
        let labelTop = if (loop) { (y + y2 - label.height) / 2.0 } else { y - label.height - 4.0 }
        if (options.cssVariables && !loop && !boxes.isEmpty()) {
            let center = match (anchor) {
                case "start" => labelX + label.width / 2.0
                case "end" => labelX - label.width / 2.0
                case _ => labelX
            }
            let left = center - label.width / 2.0
            let right = center + label.width / 2.0
            if (boxes.iterator().any({box =>
                (box[1] + shift > left && box[1] + shift < right) || (box[2] + shift > left && box[2] + shift < right)
            })) {
                appendSvgLabelBackground(xml, label, "sequence-message-background", center, labelTop + label.height / 2.0,
                    theme.background, insetX: 3.0, insetY: 2.0)
            }
        }
        appendCssLabel(labelXml, label, "messageText", labelX, labelTop, anchor: anchor,
            semanticSpans: supportsSemanticCssLabel(label), centeredBaseline: options.cssVariables)
        labelXml.end()
    }

    private func appendSequenceMessage(xml: XmlWriter, labelXml: XmlWriter, options: MermaidRenderOptions, theme: ThemePaints,
        message: SequenceMessage, x1: Float64, x2: Float64, y: Float64, wrap: ?Float64, eventId: Int64,
        positions: HashMap<String, Float64>, ink: ?String): Unit {
        let loop = message.source == message.target
        let targetY = if (loop) { y + 22.0 } else { y }
        let sourceX = positions[message.source]
        let targetX = positions[message.target]
        let dir = if (targetX < sourceX) { -1.0 } else { 1.0 }
        let (circleFrom, circleTo) = match (message.connection) {
            case SequenceCentralConnection.Source => (true, false)
            case SequenceCentralConnection.Target => (false, true)
            case SequenceCentralConnection.Dual => (true, true)
            case _ => (false, false)
        }
        var fromX = if (circleFrom) { sourceX + (if (loop) { 4.0 } else { dir * 4.0 }) } else { x1 }
        var toX = if (circleTo) { targetX + (if (loop) { 4.0 } else { -dir * 4.0 }) } else { x2 }
        let kind = message.messageType
        let half = sequenceHalfHead(kind)
        let sourceHead = half.map({head => head[0]}) ?? false
        let doubled = if (let SequenceMessageType.BidirectionalSolid | SequenceMessageType.BidirectionalDotted <- kind) {
            true
        } else { false }
        let atStart = sourceHead || doubled
        let atEnd = !sourceHead
        let marker = sequenceMarker(kind)
        let fullHead = if (marker == "arrow") { "point" } else { marker }
        let trim = svgEndpointTrim(fullHead)
        let badgeWidth = sequenceNumberBadgeWidth(message, options, true)
        let outer = max(fromX, toX) + sequenceLoopWidth + badgeWidth / 2.0
        var badgeX = if (sourceHead) { toX } else { fromX }
        let badgeY = if (sourceHead) { targetY } else { y }
        if (badgeWidth > 0.0) {
            if (sourceHead) {
                if (!loop && circleTo) { badgeX -= dir * (badgeWidth / 2.0 + 2.0) }
                toX = badgeX + (if (loop) { 1.0 } else { -dir }) * badgeWidth / 2.0
            } else {
                if (!loop && circleFrom) { badgeX += dir * (badgeWidth / 2.0 + 2.0) }
                fromX = badgeX + (if (loop) { 1.0 } else { dir }) * badgeWidth / 2.0
            }
        }
        let start = svgRouteCoordinate(fromX + (if (atStart) { (if (loop) { 1.0 } else { dir }) * trim } else { 0.0 }))
        let end = svgRouteCoordinate(toX + (if (atEnd) { (if (loop) { 1.0 } else { -dir }) * trim } else { 0.0 }))
        let top = svgRouteCoordinate(y)
        let bottom = svgRouteCoordinate(targetY)
        let path = if (!loop) {
            "M${start},${top}H${end}"
        } else {
            let right = svgRouteCoordinate(outer)
            if (options.config.sequence.rightAngles ?? false) {
                "M${start},${top}H${right}V${bottom}H${end}"
            } else {
                let inner = svgRouteCoordinate(outer - 6.0)
                "M${start},${top}H${inner}A6,6 0 0 1 ${right},${svgRouteCoordinate(y + 6.0)}" +
                    "V${svgRouteCoordinate(targetY - 6.0)}A6,6 0 0 1 ${inner},${bottom}H${end}"
            }
        }
        let lower = half.map({head => head[1]}) ?? false
        let wing = (if (lower) { 1.0 } else { -1.0 }) * (if (loop) { 1.0 } else { dir })
        let id = "i" + eventId.toString()
        xml.start("g")
        xml.attribute("class", "message")
        xml.attribute("data-id", id)
        if (let Some(value) <- ink) { xml.attribute("stroke", value) }
        let linePaint = ink ?? theme.line
        xml.start("path")
        let dotted = isDotted(kind)
        xml.attribute("class", if (dotted) { "message-line message-dotted" } else { "message-line" })
        xml.attribute("d", path)
        if (dotted) { xml.attribute("stroke-dasharray", "4 4") }
        xml.end()
        if (atStart) {
            appendSequenceHeadMarker(xml, kind, fullHead, fromX, y, if (loop) { -1.0 } else { -dir }, wing, half, linePaint, theme.background)
        }
        if (atEnd) {
            appendSequenceHeadMarker(xml, kind, fullHead, toX, targetY, if (loop) { -1.0 } else { dir },
                if (loop) { -wing } else { wing }, half, linePaint, theme.background)
        }
        if (circleFrom) { sequenceCircle(xml, sourceX, y, 4.0, linePaint, "none") }
        if (circleTo) { sequenceCircle(xml, targetX, targetY, 4.0, linePaint, "none") }
        if (badgeWidth > 0.0) { appendSequenceNumberBadge(xml, message, options, theme, badgeX, badgeY, badgeWidth) }
        xml.end()

        let room = sequenceMessageWrapRoom(message, options, wrap, positions)
        let label = sequenceMessageLabel(message, options, wrap, compact: true, room: room)
        if (label.width <= 0.0) { return }
        let labelX = if (loop) {
            outer + 8.0 + label.width / 2.0
        } else {
            let padding = sequenceMessagePadding(message, options, wrap, compact: true)
            match (options.config.sequence.messageAlign ?? "center") {
                case "left" => min(fromX, toX) + padding + label.width / 2.0
                case "right" => max(fromX, toX) - padding - label.width / 2.0
                case _ => (fromX + toX) / 2.0
            }
        }
        let labelTop = if (loop) { (y + targetY - label.height) / 2.0 } else { y - label.height - 4.0 }
        labelXml.start("g")
        labelXml.attribute("class", "sequence-edge-label")
        labelXml.attribute("data-id", id)
        let backed = !loop && positions.iterator().any({point => point[1] > labelX - label.width / 2.0 &&
            point[1] < labelX + label.width / 2.0})
        if (backed) {
            appendSvgLabelBackground(labelXml, label, "sequence-message-background", labelX, labelTop + label.height / 2.0,
                theme.background, insetX: 3.0, insetY: 2.0, stroke: Some("none"))
        }
        appendCssLabel(labelXml, label, "", labelX, labelTop,
            semanticSpans: supportsSemanticCssLabel(label), centeredBaseline: true,
            fill: if (backed) { None } else { ink })
        labelXml.end()
    }

    private func appendSequenceHeadMarker(xml: XmlWriter, kind: SequenceMessageType, fullHead: String, x: Float64, y: Float64,
        dir: Float64, wing: Float64, half: ?(Bool, Bool, Bool), paint: String, background: String): Unit {
        if (!fullHead.isEmpty()) {
            appendSvgEndpoint(xml, fullHead, GraphPoint(x, y), GraphPoint(x - dir, y),
                paint, background, inheritCrossPaint: true)
            return
        }
        let tail = svgRouteCoordinate(x - dir * 8.0)
        let tip = svgRouteCoordinate(x)
        let center = svgRouteCoordinate(y)
        if (let Some((_, _, stick)) <- half) {
            let leg = "M${tip},${center}L${tail},${svgRouteCoordinate(y + wing * (if (stick) { 5.0 } else { 4.5 }))}"
            xml.start("path")
            xml.attribute("class", "edge-marker")
            xml.attribute("d", if (stick) { leg } else { leg + "V" + center + "Z" })
            if (!stick) {
                xml.attribute("fill", paint)
                xml.attribute("stroke", "none")
            }
            xml.end()
        } else if (let SequenceMessageType.SolidPoint | SequenceMessageType.DottedPoint <- kind) {
            xml.start("path")
            xml.attribute("class", "edge-marker")
            xml.attribute("d", "M${tail},${svgRouteCoordinate(y - 4.5)}L${tip},${center}L${tail},${svgRouteCoordinate(y + 4.5)}")
            xml.attribute("stroke-linejoin", "round")
            xml.end()
        }
    }

    private func sequenceMessageLabel(message: SequenceMessage, options: MermaidRenderOptions,
        wrap: ?Float64, compact!: Bool = false, room!: ?Float64 = None): MermaidMeasuredLabel {
        let text = if (compact) { message.text } else {
            (message.number.map({value => mermaidJsNumberString(value) + ". "}) ?? "") + message.text
        }
        return sequenceLabel(text, options, MermaidLabelRole.Edge, width: room ?? wrap, wrap: message.wrap,
            hardWrap: compact && wrap.isSome())
    }

    // Size the first pass against wrapW, then offer wrapped messages the
    // actual room between the settled lifelines.
    private func sequenceMessageWrapRoom(message: SequenceMessage, options: MermaidRenderOptions, wrap: ?Float64,
        positions: HashMap<String, Float64>): ?Float64 {
        if (message.source == message.target || (!message.wrap && wrap.isNone())) { return wrap }
        let distance = abs(positions[message.target] - positions[message.source])
        let padding = sequenceMessagePadding(message, options, wrap, compact: true)
        let activation = max(1.0, Float64(options.config.sequence.activationWidth ?? 10))
        return Some(max(wrap ?? sequenceCompactWrapWidth(options), distance - padding * 2.0 - activation))
    }

    private func sequenceMessagePadding(message: SequenceMessage, options: MermaidRenderOptions,
        wrap: ?Float64, compact!: Bool = false): Float64 {
        if (!compact && message.wrap) { return options.config.sequence.wrapPadding ?? 10.0 }
        return if (wrap.isSome()) { 6.0 } else { 12.0 }
    }

    private func appendMessageMarker(xml: XmlWriter, options: MermaidRenderOptions, kind: SequenceMessageType): Unit {
        let marker = sequenceMarker(kind)
        if (marker.isEmpty()) { return }
        let reference = mermaidSvgMarkerReference(options.idPrefix + "-seq-" + marker, options, DiagramKind.Sequence)
        if (let SequenceMessageType.BidirectionalSolid | SequenceMessageType.BidirectionalDotted <- kind) {
            xml.attribute("marker-start", reference)
        }
        xml.attribute("marker-end", reference)
    }

    private func sequenceRole(role: MermaidLabelRole): MermaidTextRole {
        match (role) {
            case MermaidLabelRole.Node => MermaidTextRole.Actor
            case MermaidLabelRole.Note => MermaidTextRole.Note
            case _ => MermaidTextRole.Message
        }
    }

    private func sequenceFont(options: MermaidRenderOptions, role: MermaidLabelRole): MermaidFontStyle {
        let inputs = mermaidTextPresentation(options, DiagramKind.Sequence, sequenceRole(role), options.tokens)
        let declared = inputs.properties
        let config = options.config
        let configuredSize = config.fontSize ?? 16.0
        let rootSize = if (configuredSize > 0.0 && !configuredSize.isNaN() && !configuredSize.isInf()) {
            configuredSize
        } else { 16.0 }
        let pinnedSize = mermaidCssLength(declared["font-size"], parentFontSize: rootSize, rootFontSize: rootSize,
            percentBase: rootSize) ?? rootSize
        let pixels = if (inputs.declarations("font-size").isEmpty() && options.isConfigExplicit("fontSize")) {
            rootSize
        } else { pinnedSize }
        let rootFamily = if (options.isConfigExplicit("fontFamily")) {
            config.fontFamily ?? "Arial,sans-serif"
        } else { "Arial,sans-serif" }
        let weight = declared.get("font-weight").flatMap({value => mermaidCssFontWeight(MermaidCssNumber.Text(value))}) ?? 400
        return MermaidFontStyle(family: declared.get("font-family") ?? rootFamily, size: pixels, weight: weight)
    }

    private func appendSequenceFontRule(out: StringBuilder, options: MermaidRenderOptions, selector: String,
        role: MermaidLabelRole): Unit {
        let font = sequenceFont(options, role)
        appendSvgStyleScopeSelector(out, options.idPrefix, selector)
        out.append("{font-family:" + mermaidCssColorText(font.family) + ";font-size:" +
            svgRouteCoordinate(font.size) + "px;font-weight:" + font.weight.toString() + "}")
    }

    private func sequenceCompactWrapWidth(options: MermaidRenderOptions): Float64 {
        return if (options.isConfigExplicit("sequence.width")) {
            max(1.0, Float64(options.config.sequence.width ?? 160))
        } else { 160.0 }
    }

    private func sequenceLabel(text: String, options: MermaidRenderOptions, role: MermaidLabelRole,
        width!: ?Float64 = None, wrap!: Bool = false, hardWrap!: Bool = false): MermaidMeasuredLabel {
        let compact = sequenceCompact(options)
        let font = if (compact) {
            let rootSize = options.config.fontSize ?? 16.0
            let size = if (let MermaidLabelRole.Node <- role) { rootSize } else { round(rootSize * 0.875) }
            MermaidFontStyle(family: options.config.fontFamily ?? "Arial,sans-serif", size: size)
        } else { sequenceFont(options, role) }
        let profile = MermaidLabelProfile.forKind(DiagramKind.Sequence, role: role)
        let budget = if (compact && wrap) {
            Some(width ?? sequenceCompactWrapWidth(options))
        } else if (wrap) {
            let config = options.config.sequence
            let natural = max(1.0, Float64(config.width ?? 160) - 2.0 * (config.wrapPadding ?? 10.0))
            Some(min(width ?? natural, natural))
        } else { width }
        let measurer = if (compact) { mermaidDefaultTextMeasurer(options.textMeasurer) } else { options.textMeasurer }
        if (compact && let Some(limit) <- budget) {
            let resolver = MermaidStyleResolver(options, baseFont: font)
            let measured = MermaidLabelLayout.measureStyled(text, profile, MermaidStyleElement("text"), resolver,
                measurer: measurer, availableWidth: limit)
            let geometry = svgMeasuredLabelGeometry(measured, font.size)
            // Tight layouts permit emergency splitting only after normal word wrapping.
            if (!hardWrap || geometry.width <= max(120.0, limit)) { return geometry }
            let parsed = MermaidLabelParser.parse(text, profile, font: font)
            return svgMeasuredLabelGeometry(MermaidLabelLayout.measure(parsed, measurer: measurer,
                availableWidth: max(120.0, limit)), font.size)
        }
        let parsed = MermaidLabelParser.parse(text, profile, font: font)
        let measured = MermaidLabelLayout.measure(parsed, measurer: measurer, availableWidth: budget)
        return if (compact) { svgMeasuredLabelGeometry(measured, font.size) } else { measured }
    }

    private func sequenceNoteWidth(note: SequenceNote, options: MermaidRenderOptions, notePad: Float64, wrap: ?Float64): Float64 {
        return sequenceLabel(note.text, options, MermaidLabelRole.Note, width: wrap, wrap: note.wrap).width +
            sequenceNotePadding(note, options, notePad) * 2.0
    }

    private func sequenceNotePadding(note: SequenceNote, options: MermaidRenderOptions, notePad: Float64): Float64 {
        return if (note.wrap) { max(notePad, options.config.sequence.wrapPadding ?? 10.0) } else { notePad }
    }

    private func sequenceHasNoteActors<T>(note: SequenceNote, positions: HashMap<String, T>): Bool {
        return !note.actors.isEmpty() && positions.contains(note.actors[0]) &&
            positions.contains(note.actors[note.actors.size - 1])
    }

    private func sequencePlacedNoteWidth(note: SequenceNote, positions: HashMap<String, Float64>,
        labelWidth: Float64, tight: Bool, compact: Bool): Float64 {
        if (let SequenceNotePlacement.Over <- note.placement && compact && note.actors.size > 1) {
            let first = positions[note.actors[0]]
            let last = positions[note.actors[note.actors.size - 1]]
            if (first != last) {
                let inset = if (tight) { 8.0 } else { 16.0 }
                return max(labelWidth, max(first, last) - min(first, last) + 2.0 * inset)
            }
        }
        return labelWidth
    }

    private func sequenceNoteCenter(note: SequenceNote, positions: HashMap<String, Float64>, width: Float64,
        compact!: Bool = false): Float64 {
        let first = positions[note.actors[0]]
        let gap = if (compact) { 10.0 } else { 16.0 }
        match (note.placement) {
            case SequenceNotePlacement.LeftOf => first - width / 2.0 - gap
            case SequenceNotePlacement.RightOf => first + width / 2.0 + gap
            case SequenceNotePlacement.Over => (first + positions[note.actors[note.actors.size - 1]]) / 2.0
        }
    }

    private func appendNote(xml: XmlWriter, options: MermaidRenderOptions, note: SequenceNote,
        positions: HashMap<String, Float64>, y: Float64, notePad: Float64, wrap: ?Float64, theme: ThemePaints,
        resolver: ?MermaidStyleResolver, compact!: Bool, eventId!: Int64): Unit {
        if (!sequenceHasNoteActors(note, positions)) { return }
        let label = sequenceLabel(note.text, options, MermaidLabelRole.Note, width: wrap, wrap: note.wrap)
        let inset = sequenceNotePadding(note, options, notePad)
        let noteWidth = sequencePlacedNoteWidth(note, positions, label.width + inset * 2.0, wrap.isSome(), compact)
        let noteHeight = label.height + (if (compact) { max(4.0, inset - 4.0) } else { inset }) * 2.0
        let cx = sequenceNoteCenter(note, positions, noteWidth, compact: compact)
        var noteTextStyle: ?String = None
        var noteBoxStyle: ?String = None
        if (let Some(cascade) <- resolver) {
            let root = MermaidStyleElement("svg", id: options.idPrefix,
                classes: [options.classPrefix + "-sequence", "mermaid4cj-sequence"])
            let events = MermaidStyleElement("g", classes: ["sequence-events"], parent: root)
            let group = MermaidStyleElement("g", classes: ["note"], parent: events)
            let rect = MermaidStyleElement("rect", classes: ["note"], parent: group, index: 1, count: 2)
            let text = MermaidStyleElement("text", parent: group, previousSibling: rect, index: 2, count: 2)
            let defaults = HashMap<String, String>()
            defaults["fill"] = theme.surfaceAlt
            defaults["stroke"] = theme.border
            defaults["stroke-width"] = "1.2"
            let rectStyle = cascade.resolve(rect, presentation: defaults)
            let boxPaint = StringBuilder()
            for (name in ["fill", "stroke", "stroke-width", "fill-opacity", "stroke-opacity", "opacity"]) {
                if (let Some(value) <- rectStyle.readProperty(name)) {
                    boxPaint.append(name + ":" + mermaidCssColorText(value) + ";")
                }
            }
            noteBoxStyle = boxPaint.toString()
            let textDefaults = HashMap<String, String>()
            textDefaults["fill"] = theme.foreground
            let textStyle = cascade.resolve(text, presentation: textDefaults)
            noteTextStyle = textStyle.readProperty("fill").map({value => "fill:" + mermaidCssColorText(value)})
        }
        xml.start("g")
        xml.attribute("class", "note")
        if (compact) { xml.attribute("data-id", "i" + eventId.toString()) }
        xml.start("rect")
        if (!compact) { xml.attribute("class", "note") }
        xml.attribute("x", svgRouteCoordinate(cx - noteWidth / 2.0))
        xml.attribute("y", svgRouteCoordinate(y - noteHeight / 2.0))
        xml.attribute("width", svgRouteCoordinate(noteWidth))
        xml.attribute("height", svgRouteCoordinate(noteHeight))
        if (compact) { xml.attribute("style", svgThemeRoundedStyle) }
        if (let Some(style) <- noteBoxStyle) {
            appendSvgElementPaint(xml, style, options.cssVariables, existing: {name =>
                if (["fill", "stroke", "stroke-width"].contains(name)) { Some("") } else { None<String> }
            })
        }
        xml.end()
        let (x, anchor) = match (options.config.sequence.noteAlign ?? "center") {
            case "left" => (cx - noteWidth / 2.0 + inset, "start")
            case "right" => (cx + noteWidth / 2.0 - inset, "end")
            case _ => (cx, "middle")
        }
        appendCssLabel(xml, label, if (compact) { "sequence-label" } else { "" }, x, y - label.height / 2.0,
            anchor: anchor, inlineStyle: noteTextStyle, centeredBaseline: compact,
            stroke: if (compact) { Some("none") } else { None },
            fill: if (compact) { Some(theme.foreground) } else { None })
        xml.end()
    }

    private func appendActivation(xml: XmlWriter, x: Float64, y: Float64, height: Float64, width!: Float64, actor!: ?String = None): Unit {
        xml.start("rect")
        xml.attribute("class", "activation")
        if (let Some(id) <- actor) { xml.attribute("data-id", id) }
        xml.attribute("x", svgRouteCoordinate(x - width / 2.0))
        xml.attribute("y", svgRouteCoordinate(y))
        xml.attribute("width", svgRouteCoordinate(width))
        xml.attribute("height", svgRouteCoordinate(height))
        xml.attribute("rx", "2")
        xml.end()
    }

    private func prepareCompactSequenceFrames(diagram: SequenceDiagram, options: MermaidRenderOptions,
        positions: HashMap<String, Float64>, participants: Array<SequenceParticipant>, wrap: ?Float64,
        notePad: Float64, activationWidth: Float64, tight: Bool): HashMap<Int64, SequenceControlFrame> {
        let frames = HashMap<Int64, SequenceControlFrame>()
        let open = ArrayList<SequenceControlFrame>()
        let framePad = if (tight) { 12.0 } else { 20.0 }
        let frameNest = if (tight) { 6.0 } else { 10.0 }
        let root = mermaidThemeRoot(options, DiagramKind.Sequence).font
        let tiny = MermaidFontStyle(family: root.family, size: round(root.size * 0.75), weight: 700)
        for (i in 0..diagram.events.size) {
            let event = diagram.events[i]
            match (event.kind) {
                case SequenceEventKind.ControlStart =>
                    let control = diagram.controls[event.controlIndex]
                    let isRect = if (let SequenceControlKind.Rect <- control.kind) { true } else { false }
                    let keyword = controlKeyword(control)
                    let tab = options.textMeasurer.measureText(keyword, tiny).width + 14.0
                    let frame = SequenceControlFrame(i, control, keyword, isRect, tab)
                    open.add(frame)
                    frames[i] = frame
                case SequenceEventKind.ControlDivider =>
                    if (!open.isEmpty()) {
                        let frame = open[open.size - 1]
                        frame.dividerOrdinals[i] = frame.dividers.size
                        frame.dividers.add(i)
                        frames[i] = frame
                    }
                case SequenceEventKind.ControlEnd =>
                    if (open.isEmpty()) { continue }
                    let frame = open.remove(at: open.size - 1)
                    frame.end = i
                    frames[i] = frame
                    if (frame.left > frame.right) {
                        frame.left = if (participants.isEmpty()) { 0.0 } else { positions[participants[0].id] - framePad }
                        frame.right = if (participants.isEmpty()) { 120.0 } else {
                            positions[participants[participants.size - 1].id] + framePad
                        }
                    }
                    if (!frame.isRect) {
                        for (j in 0..frame.dividers.size) {
                            let control = diagram.controls[diagram.events[frame.dividers[j]].controlIndex]
                            let tab = if (j == 0) { frame.tab + 8.0 } else { 0.0 }
                            let room = frame.right - frame.left - 16.0 - tab
                            if (control.text.isEmpty()) {
                                frame.right += max(0.0, -room)
                                frame.captions.add(None<MermaidMeasuredLabel>)
                                continue
                            }
                            let limit = if (tight) { min(240.0, wrap ?? 240.0) } else { 240.0 }
                            let label = sequenceLabel("[" + control.text + "]", options, MermaidLabelRole.Title,
                                width: max(room, limit), wrap: control.wrap)
                            let measured = svgMeasuredLabelGeometry(label, round(root.size * 0.875))
                            frame.right += max(0.0, measured.width - room)
                            frame.captions.add(measured)
                        }
                    } else {
                        frame.captions.add(None<MermaidMeasuredLabel>)
                    }
                    if (!open.isEmpty()) {
                        let parent = open[open.size - 1]
                        parent.include(frame.left - frameNest, frame.right + frameNest)
                    }
                case SequenceEventKind.Message =>
                    if (open.isEmpty()) { continue }
                    let message = diagram.messages[event.messageIndex]
                    if (let Some(a) <- positions.get(message.source) && let Some(b) <- positions.get(message.target)) {
                        let right = if (message.source == message.target) {
                            a + activationWidth + sequenceLoopWidth + 8.0 + sequenceMessageLabel(message, options, wrap, compact: true).width +
                                sequenceNumberBadgeWidth(message, options, true)
                        } else { max(a, b) }
                        open[open.size - 1].include(min(a, b) - framePad, right + framePad)
                    }
                case SequenceEventKind.Note =>
                    if (open.isEmpty()) { continue }
                    let note = diagram.notes[event.noteIndex]
                    if (sequenceHasNoteActors(note, positions)) {
                        let width = sequencePlacedNoteWidth(note, positions, sequenceNoteWidth(note, options, notePad, wrap),
                            tight, true)
                        let x = sequenceNoteCenter(note, positions, width, compact: true)
                        open[open.size - 1].include(x - width / 2.0 - framePad, x + width / 2.0 + framePad)
                    }
                case _ => ()
            }
        }
        return frames
    }

    private func sequenceExplicitTransparentBox(diagram: SequenceDiagram, index: Int64): Bool {
        let span = diagram.boxes[index].span
        if (span.startByte < 0 || span.endByte <= span.startByte || span.endByte > diagram.source.size) {
            return false
        }
        let separators = [b'\r', b'\n', b';']
        var start = span.startByte
        while (start > 0 && !separators.contains(diagram.source[start - 1])) {
            start--
        }
        let declaration = diagram.source[start..span.endByte].trimAscii().toAsciiLower()
        let spaces = [b' ', b'\t']
        if (declaration.size <= 3 || !declaration.startsWith("box") || !spaces.contains(declaration[3])) {
            return false
        }
        let header = declaration[3..].trimAscii()
        let token = "transparent"
        if (!header.startsWith(token)) { return false }
        return header.size == token.size || spaces.contains(header[token.size]) || separators.contains(header[token.size])
    }

    private func appendCompactSequenceRegionPaint(xml: XmlWriter, authored: String): Unit {
        let value = authored.trimAscii()
        if (value.isEmpty() || mermaidOutputColorStatus(value) < 0) {
            xml.attribute("fill-opacity", "0.5")
            xml.attribute("style", svgThemeRoundedStyle)
        } else {
            xml.attribute("style", "rx:var(--_r);fill:" + mermaidCssColorText(value) + ";")
        }
    }

    private func appendCompactSequenceRect(xml: XmlWriter, frame: SequenceControlFrame, eventY: Array<Float64>,
        originX: Float64, originY: Float64): Unit {
        xml.start("rect")
        xml.attribute("class", "sequence-control-background")
        appendSequenceFrameBox(xml, frame.left - originX, eventY[frame.start] - originY, frame.right - frame.left,
            eventY[frame.end] - eventY[frame.start])
        appendCompactSequenceRegionPaint(xml, frame.control.text)
        xml.end()
    }

    private func appendCompactSequenceFrame(xml: XmlWriter, options: MermaidRenderOptions, frame: SequenceControlFrame,
        eventY: Array<Float64>, originX: Float64, originY: Float64, positions: HashMap<String, Float64>,
        theme: ThemePaints, ink: (Float64, Float64) -> ?String): Unit {
        let x = frame.left - originX
        let top = eventY[frame.start] - originY
        xml.start("g")
        xml.attribute("class", "sequence-control-group sequence-control-" + frame.keyword)
        xml.start("rect")
        appendSequenceFrameBox(xml, x, top, frame.right - frame.left, eventY[frame.end] - eventY[frame.start])
        xml.attribute("fill", "none")
        xml.attribute("style", svgThemeRoundedStyle)
        xml.end()
        for (i in 1..frame.dividers.size) {
            let dy = eventY[frame.dividers[i]] - originY
            xml.start("path")
            xml.attribute("class", "sequence-control-divider")
            xml.attribute("d", "M${svgRouteCoordinate(x)},${svgRouteCoordinate(dy)}H${svgRouteCoordinate(frame.right - originX)}")
            xml.attribute("stroke-dasharray", "4 4")
            xml.end()
            if (let Some(label) <- frame.captions[i]) {
                appendCompactFrameCaption(xml, label, x + 8.0, dy + 2.0, positions, theme, ink)
            }
        }
        xml.start("rect")
        appendSequenceFrameBox(xml, x, top, frame.tab, sequenceFrameTabHeight)
        xml.attribute("fill", theme.surface)
        xml.attribute("style", svgThemeRoundedStyle)
        xml.end()
        let font = round(mermaidThemeRoot(options, DiagramKind.Sequence).font.size * 0.75)
        xml.start("text")
        xml.attribute("class", "sequence-control-keyword")
        xml.attribute("x", svgRouteCoordinate(x + frame.tab / 2.0))
        xml.attribute("y", svgRouteCoordinate(top + sequenceFrameTabHeight / 2.0 + font * 0.35))
        xml.attribute("text-anchor", "middle")
        xml.attribute("font-size", svgRouteCoordinate(font))
        xml.attribute("font-weight", "var(--_hw)")
        xml.attribute("fill", theme.muted)
        xml.attribute("stroke", "none")
        xml.text(frame.keyword)
        xml.end()
        if (let Some(label) <- frame.captions[0]) {
            appendCompactFrameCaption(xml, label, x + frame.tab + 8.0,
                top + max(0.0, (sequenceFrameTabHeight - label.height) / 2.0), positions, theme, ink)
        }
        xml.end()
    }

    private func appendCompactFrameCaption(xml: XmlWriter, label: MermaidMeasuredLabel, x: Float64,
        top: Float64, positions: HashMap<String, Float64>, theme: ThemePaints,
        ink: (Float64, Float64) -> ?String): Unit {
        if (label.width <= 0.0) { return }
        var plate = false
        for ((_, actorX) in positions) {
            if (actorX > x && actorX < x + label.width) {
                xml.start("rect")
                appendSequenceFrameBox(xml, x - 3.0, top + 2.0, label.width + 6.0, label.height - 4.0)
                xml.attribute("rx", "3")
                xml.attribute("fill", theme.background)
                xml.attribute("stroke", "none")
                xml.end()
                plate = true
                break
            }
        }
        appendCssLabel(xml, label, "sequence-control-label", x + label.width / 2.0, top,
            fill: if (plate) { theme.muted } else { ink(x, x + label.width) ?? theme.muted },
            stroke: "none", strokeAfterFill: true, centeredBaseline: true)
    }

    private func appendSequenceFrameBox(xml: XmlWriter, x: Float64, y: Float64, width: Float64, height: Float64): Unit {
        xml.attribute("x", svgRouteCoordinate(x))
        xml.attribute("y", svgRouteCoordinate(y))
        xml.attribute("width", svgRouteCoordinate(width))
        xml.attribute("height", svgRouteCoordinate(height))
    }

    private func appendControlStart(xml: XmlWriter, options: MermaidRenderOptions, control: SequenceControl, x: Float64,
        y: Float64, width: Float64, height: Float64, badge: ?(Float64, Float64), theme: ThemePaints,
        caption: ?MermaidMeasuredLabel): Unit {
        let inset = Float64(control.depth) * 10.0
        let isRect = if (let SequenceControlKind.Rect <- control.kind) { true } else { false }
        xml.start("g")
        xml.attribute("class", "sequence-control-group")
        xml.start("rect")
        xml.attribute("class", if (isRect) { "sequence-control-background" } else { "sequence-control" })
        if (isRect) {
            let color = mermaidResolveOutputPaint(control.text)
            xml.attribute("fill", color.rgba ?? "none")
        }
        xml.attribute("x", svgRouteCoordinate(x + inset))
        xml.attribute("y", svgRouteCoordinate(y))
        xml.attribute("width", svgRouteCoordinate(max(20.0, width - inset * 2.0)))
        xml.attribute("height", svgRouteCoordinate(height))
        xml.end()
        if (let Some(label) <- caption) {
            if (let Some((badgeWidth, badgeHeight)) <- badge) {
                appendSequenceControlBadge(xml, options, control, x + inset, y, badgeWidth, badgeHeight, theme, label)
            } else {
                appendSequenceControlLabel(xml, label, x + inset + 8.0, y)
            }
        }
        xml.end()
    }

    private func appendSequenceControlBadge(xml: XmlWriter, options: MermaidRenderOptions, control: SequenceControl,
        x: Float64, y: Float64, width: Float64, height: Float64, theme: ThemePaints,
        title: MermaidMeasuredLabel): Unit {
        let left = svgRouteCoordinate(x)
        let top = svgRouteCoordinate(y)
        let right = svgRouteCoordinate(x + width)
        let bottom = svgRouteCoordinate(y + height)
        let cut = min(7.0, height)
        let cornerX = svgRouteCoordinate(x + width - cut * 1.2)
        let cornerY = svgRouteCoordinate(y + height - cut)
        xml.start("polygon")
        xml.attribute("class", "sequence-control-badge")
        xml.attribute("points", "${left},${top} ${right},${top} ${right},${cornerY} ${cornerX},${bottom} ${left},${bottom}")
        xml.attribute("fill", theme.surfaceAlt)
        xml.attribute("stroke", theme.line)
        xml.end()
        let keyword = sequenceLabel(controlKeyword(control), options, MermaidLabelRole.Title)
        appendCssLabel(xml, keyword, "sequence-control-keyword", x + width / 2.0, y + (height - keyword.height) / 2.0)
        appendCssLabel(xml, title, "sequence-control-label", x + width + 8.0, y + max(0.0, (height - title.height) / 2.0),
            anchor: "start")
    }

    private func appendControlDivider(xml: XmlWriter, control: SequenceControl, x: Float64,
        y: Float64, width: Float64, caption: MermaidMeasuredLabel): Unit {
        let inset = Float64(control.depth) * 10.0
        xml.start("g")
        xml.attribute("class", "sequence-control-divider-group")
        xml.start("path")
        xml.attribute("class", "sequence-control-divider")
        xml.attribute("d", "M${svgRouteCoordinate(x + inset)},${svgRouteCoordinate(y)}H${svgRouteCoordinate(x + width - inset)}")
        xml.end()
        appendSequenceControlLabel(xml, caption, x + inset + 8.0, y)
        xml.end()
    }

    private func appendSequenceControlLabel(xml: XmlWriter, label: MermaidMeasuredLabel, x: Float64, y: Float64): Unit {
        appendCssLabel(xml, label, "sequence-control-label", x, y, anchor: "start")
    }

    private func controlKeyword(control: SequenceControl): String {
        return match (control.kind) {
            case SequenceControlKind.Alt => "alt"
            case SequenceControlKind.Opt => "opt"
            case SequenceControlKind.Loop => "loop"
            case SequenceControlKind.Par | SequenceControlKind.ParOver => "par"
            case SequenceControlKind.Option => "option"
            case SequenceControlKind.Critical => "critical"
            case SequenceControlKind.Break => "break"
            case SequenceControlKind.Rect => "rect"
            case SequenceControlKind.And => "and"
            case SequenceControlKind.Else => "else"
            case _ => "end"
        }
    }

    private func controlLabel(control: SequenceControl): String {
        let prefix = controlKeyword(control)
        if (control.text.isEmpty()) {
            return prefix
        }
        return "${prefix} ${control.text}"
    }

    // (source head, lower half, open stick)
    private func sequenceHalfHead(kind: SequenceMessageType): ?(Bool, Bool, Bool) {
        match (kind) {
            case SequenceMessageType.SolidTop | SequenceMessageType.SolidTopDotted => Some((false, false, false))
            case SequenceMessageType.SolidBottom | SequenceMessageType.SolidBottomDotted => Some((false, true, false))
            case SequenceMessageType.StickTop | SequenceMessageType.StickTopDotted => Some((false, false, true))
            case SequenceMessageType.StickBottom | SequenceMessageType.StickBottomDotted => Some((false, true, true))
            case SequenceMessageType.SolidTopReverse | SequenceMessageType.SolidTopReverseDotted => Some((true, false, false))
            case SequenceMessageType.SolidBottomReverse | SequenceMessageType.SolidBottomReverseDotted => Some((true, true, false))
            case SequenceMessageType.StickTopReverse | SequenceMessageType.StickTopReverseDotted => Some((true, false, true))
            case SequenceMessageType.StickBottomReverse | SequenceMessageType.StickBottomReverseDotted => Some((true, true, true))
            case _ => None
        }
    }

    private func isDotted(messageType: SequenceMessageType): Bool {
        match (messageType) {
            case SequenceMessageType.Dotted | SequenceMessageType.DottedOpen | SequenceMessageType.DottedCross |
                SequenceMessageType.DottedPoint | SequenceMessageType.BidirectionalDotted |
                SequenceMessageType.SolidTopDotted | SequenceMessageType.SolidBottomDotted |
                SequenceMessageType.StickTopDotted | SequenceMessageType.StickBottomDotted |
                SequenceMessageType.SolidTopReverseDotted | SequenceMessageType.SolidBottomReverseDotted |
                SequenceMessageType.StickTopReverseDotted | SequenceMessageType.StickBottomReverseDotted => true
            case _ => false
        }
    }

}


private func sequenceCompact(options: MermaidRenderOptions): Bool {
    let config = options.config
    let sequence = config.sequence
    return options.cssVariables && svgUseInlineEndpoints(options, DiagramKind.Sequence) &&
        config.themeCSS.isNone() && (sequence.look ?? config.look ?? "classic") == "classic" &&
        (sequence.useMaxWidth ?? true) && ![
            "labelBoxWidth", "labelBoxHeight", "boxTextMargin", "noteAlign", "wrapPadding",
            "actorFont", "actorFontSize", "actorFontFamily", "actorFontWeight",
            "messageFont", "messageFontSize", "messageFontFamily", "messageFontWeight",
            "noteFont", "noteFontSize", "noteFontFamily", "noteFontWeight"
        ].iterator().any({key => options.isConfigExplicit("sequence." + key)})
}


private class SequenceControlFrame {
    var left = Float64.Max
    var right = -Float64.Max
    var end: Int64 = -1
    let dividers = ArrayList<Int64>()
    let dividerOrdinals = HashMap<Int64, Int64>()
    let captions = ArrayList<?MermaidMeasuredLabel>()

    SequenceControlFrame(let start: Int64, let control: SequenceControl, let keyword: String, let isRect: Bool,
        let tab: Float64) {
        dividers.add(start)
    }

    func include(x0: Float64, x1: Float64): Unit {
        left = min(left, x0)
        right = max(right, x1)
    }
}
