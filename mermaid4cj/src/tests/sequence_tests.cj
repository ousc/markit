package mermaid4cj.tests

import std.unittest.*
import std.convert.*
import std.math.abs
import std.unittest.testmacro.*
import mermaid4cj.{MermaidRenderOptions, MermaidRenderer}
import mermaid4cj.core.{DefaultMermaidTextMeasurer, DiagramKind, MermaidFontStyle, SequenceControlKind, SequenceEventKind, SequenceMessageType, SequenceNotePlacement, SequenceParticipantType}
import mermaid4cj.parser.SequenceParser

@Test
@Tag[Mermaid4cj]
class MermaidSequenceTests {
    @TestCase
    func projectsRoleDefaultsAndRootOnlyFontToSvgText() {
        let renderer = MermaidRenderer()
        let source = """
sequenceDiagram
A->>B: This unusually long request makes the measured font change the canvas width
Note over A,B: A short note
"""
        let natural = renderer.renderSvg(source)
        let author = renderer.renderSvg("---\nconfig: {fontFamily: monospace, fontSize: 28}\n---\n" + source)
        @Assert(natural.supported && author.supported)
        @Expect(natural.svg.contains(".actors .actor text{font-family:Arial,sans-serif;font-size:16px"), true)
        @Expect(natural.svg.contains(".messageText{font-family:Arial,sans-serif;font-size:14px"), true)
        @Expect(natural.svg.contains("g.note&gt;text{font-family:Arial,sans-serif;font-size:14px"), true)
        @Expect(author.svg.contains(".actors .actor text{font-family:monospace;font-size:28px"), true)
        @Expect(author.svg.contains(".messageText{font-family:monospace;font-size:28px"), true)
        @Expect(author.svg.contains("g.note&gt;text{font-family:monospace;font-size:28px"), true)
        let naturalWidth = Float64.parse(natural.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        let authorWidth = Float64.parse(author.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        @Expect(authorWidth > naturalWidth, true)
    }

    @TestCase
    func ignoresNonPositiveSequenceUseWidthRatherThanEmittingInvisibleSvg() {
        let renderer = MermaidRenderer()
        let source = "sequenceDiagram\nA->>B: Request"
        let natural = renderer.renderSvg(source)
        for (width in ["0", "-1"]) {
            let result = renderer.renderSvg("---\nconfig: {sequence: {useWidth: " + width + "}}\n---\n" + source)
            @Assert(natural.supported && result.supported)
            @Expect(result.svg.split(" width=\"")[1].split("\"")[0], natural.svg.split(" width=\"")[1].split("\"")[0])
        }
    }

    @TestCase
    func wrapsParallelAndOptionCaptionsWithTheirActualKeywords() {
        let result = MermaidRenderer().renderSvg("""
---
config: {sequence: {wrap: true, width: 110}}
---
sequenceDiagram
par_over Parallel workers retry this long request before handling the next message
A->>B: First
and Next path
A->>C: Second
end
critical Connect
A->>B: Try
option Timeout
B-->>A: Retry
end
""")
        @Assert(result.supported)
        let labels = result.svg.split("class=\"sequence-control-label\"")
        @Assert(labels.size == 5)
        @Expect(labels[1].split("</text>")[0].contains(">par "), true)
        @Expect(labels[1].split("</text>")[0].split("<tspan").size > 2, true)
        let option = labels[4].split("</text>")[0]
        @Expect(option.contains(">option"), true)
        @Expect(option.contains("Timeout"), true)
    }

    @TestCase
    func keepsTallNotesAndMessageLabelsInSeparateRows() {
        let result = MermaidRenderer().renderSvg("""
sequenceDiagram
A->>B: First
Note over A,B: One<br/>Two<br/>Three<br/>Four<br/>Five<br/>Six<br/>Seven<br/>Eight
B-->>A: Reply<br/>with<br/>several<br/>lines
""")
        @Assert(result.supported)
        let firstPath = result.svg.split("class=\"message-line\" d=\"M")[1]
        let firstY = Float64.parse(firstPath.split(",")[1].split("L")[0])
        let note = result.svg.split("<g class=\"note\">")[1].split("/>")[0]
        let top = Float64.parse(note.split(" y=\"")[1].split("\"")[0])
        let height = Float64.parse(note.split(" height=\"")[1].split("\"")[0])
        let reply = result.svg.split("class=\"messageText\"")[2].split("</text>")[0]
        let firstReplyLine = Float64.parse(reply.split("<tspan x=\"")[1].split(" y=\"")[1].split("\"")[0])
        @Expect(top > firstY, true)
        @Expect(firstReplyLine > top + height, true)
    }

    @TestCase
    func keepsRightmostAndOnlyActorSelfLoopLabelsWithinViewport() {
        let caption = "A long labelled return call must stay inside the Sequence viewport"
        let renderer = MermaidRenderer()
        let measure = DefaultMermaidTextMeasurer()
        let messageFont = MermaidFontStyle(family: "Arial,sans-serif", size: 16.0)
        let expectedAdvance = measure.measureText("1. " + caption, messageFont).width
        for (preamble in ["participant Worker\n", "participant Caller\nparticipant Worker\n"]) {
            let source = "---\nconfig: {sequence: {messageFontSize: 16}}\n---\nsequenceDiagram\n" +
                preamble + "autonumber\nactivate Worker\nWorker->>Worker: " +
                caption + "\ndeactivate Worker"
            let result = renderer.renderSvg(source)
            @Assert(result.supported)
            let viewBox = result.svg.split("viewBox=\"0 0 ")[1].split(" ")[0]
            let viewportWidth = Float64.parse(viewBox)
            let labelX = Float64.parse(result.svg.split("class=\"messageText\" x=\"")[1].split("\"")[0])
            let returnPath = result.svg.split("class=\"message-line\" d=\"M")[1].split("\"")[0]
            let loopX = Float64.parse(returnPath.split("A6,6 0 0 1 ")[1].split(",")[0])
            @Expect(result.svg.contains("1. " + caption), true)
            @Expect(viewportWidth > labelX + expectedAdvance / 2.0, true)
            @Expect(viewportWidth > loopX, true)
        }
    }

    @TestCase
    func reservesAuthoredControlBadgeBounds() {
        let source = "sequenceDiagram\nloop retry\nA->>B: Request\nend"
        let renderer = MermaidRenderer()
        let natural = renderer.renderSvg(source)
        let authored = renderer.renderSvg(
            "---\nconfig: {sequence: {labelBoxWidth: 500, labelBoxHeight: 70}}\n---\n" + source)
        @Assert(natural.supported && authored.supported)
        let box = authored.svg.split("class=\"sequence-control-badge\" points=\"")[1].split("\"")[0].split(" ")
        let left = Float64.parse(box[0].split(",")[0])
        let top = Float64.parse(box[0].split(",")[1])
        let right = Float64.parse(box[1].split(",")[0])
        let bottom = Float64.parse(box[4].split(",")[1])
        @Expect(abs(right - left - 500.0) < 0.000001, true)
        @Expect(abs(bottom - top - 70.0) < 0.000001, true)
        let viewport = authored.svg.split("viewBox=\"0 0 ")[1].split(" ")
        @Expect(right < Float64.parse(viewport[0]), true)
        @Expect(sequenceCanvasHeight(authored.svg) > sequenceCanvasHeight(natural.svg), true)
    }

    @TestCase
    func drawsAuthoredRectPaintAcrossItsMessages() {
        let result = MermaidRenderer().renderSvg("""
sequenceDiagram
rect rgba(23, 54, 78, 0.25)
A->>B: First
B-->>A: Second
end
""")
        @Assert(result.supported)
        let area = result.svg.split("class=\"sequence-control-background\"")[1].split("/>")[0]
        @Expect(area.contains("fill=\"rgba(23,54,78,0.25)\""), true)
        let top = Float64.parse(area.split(" y=\"")[1].split("\"")[0])
        let height = Float64.parse(area.split(" height=\"")[1].split("\"")[0])
        let paths = result.svg.split("class=\"message-line")
        @Assert(paths.size == 3)
        for (i in 1..paths.size) {
            let y = Float64.parse(paths[i].split(" d=\"M")[1].split(",")[1].split("L")[0])
            @Expect(y > top && y < top + height, true)
        }
    }

    @TestCase
    func exportsTypedActorMetadataAndOnlySafeStaticLinks() {
        let result = MermaidRenderer().renderSvg("""
---
config: {sequence: {forceMenus: true}}
---
sequenceDiagram
participant A
participant B
link A: Guide @ https://example.com/guide
link A: Unsafe @ javascript:alert(1)
links B: {"API":"https://example.com/api","Docs":"https://example.com/docs"}
properties A: {"count":2,"flags":[true,null],"settings":{"name":"<team>"}}
details A: reference-card
A->>B: Request
""")
        @Assert(result.supported)
        @Expect(result.svg.split("<metadata>").size, 3)
        @Expect(result.svg.contains("xmlns=\"urn:mermaid4cj:sequence\" data-actor-id=\"A\""), true)
        @Expect(result.svg.contains("<property name=\"count\" type=\"number\">2</property>"), true)
        @Expect(result.svg.contains("<property name=\"flags\" type=\"array\"><item type=\"boolean\">true</item><item type=\"null\"/>"), true)
        @Expect(result.svg.contains("<property name=\"settings\" type=\"object\"><property name=\"name\" type=\"string\">&lt;team&gt;</property>"), true)
        @Expect(result.svg.contains("<details>reference-card</details>"), true)
        @Expect(result.svg.contains("<a href=\"https://example.com/guide\">"), true)
        @Expect(result.svg.contains("label=\"Unsafe\"/>"), true)
        @Expect(result.svg.contains("javascript:"), false)
        @Expect(result.svg.contains("label=\"API\" target=\"https://example.com/api\""), true)
        @Expect(result.svg.contains("label=\"Docs\" target=\"https://example.com/docs\""), true)
        @Expect(result.svg.contains("<a href=\"https://example.com/api\">"), false)
    }

    @TestCase
    func addsBottomMarginOnlyToMirroredSequenceCanvas() {
        let renderer = MermaidRenderer()
        let source = "sequenceDiagram\nA->>B: Request"
        let mirror = renderer.renderSvg("---\nconfig: {sequence: {mirrorActors: true, bottomMarginAdj: 1}}\n---\n" + source)
        let mirrorAdjusted = renderer.renderSvg("---\nconfig: {sequence: {mirrorActors: true, bottomMarginAdj: 21}}\n---\n" + source)
        let single = renderer.renderSvg("---\nconfig: {sequence: {mirrorActors: false, bottomMarginAdj: 1}}\n---\n" + source)
        let singleAdjusted = renderer.renderSvg("---\nconfig: {sequence: {mirrorActors: false, bottomMarginAdj: 21}}\n---\n" + source)
        @Assert(mirror.supported && mirrorAdjusted.supported && single.supported && singleAdjusted.supported)
        @Expect(sequenceCanvasHeight(mirrorAdjusted.svg), sequenceCanvasHeight(mirror.svg) + 20.0)
        @Expect(sequenceCanvasHeight(singleAdjusted.svg), sequenceCanvasHeight(single.svg))
    }

    @TestCase
    func anchorsWrappedMessageLinesAndPadsRightAlignedNote() {
        let result = MermaidRenderer().renderSvg("""
---
config:
  sequence:
    width: 142
    messageAlign: left
    noteAlign: right
    wrap: true
    wrapPadding: 20
---
sequenceDiagram
A->>B: This long request should wrap within the chosen width while staying aligned
Note over A,B: This note uses a right-aligned paragraph with deliberate inner padding
""")
        @Assert(result.supported)
        let message = result.svg.split("class=\"messageText\"")[1].split("</text>")[0]
        let messageLines = message.split("<tspan x=\"")
        @Assert(messageLines.size > 2)
        @Expect(message.contains("text-anchor=\"start\""), true)
        @Expect(messageLines[1].split("\"")[0], messageLines[2].split("\"")[0])
        let note = result.svg.split("<g class=\"note\">")[1].split("</g>")[0]
        let box = note.split("/>")[0]
        let left = Float64.parse(box.split(" x=\"")[1].split("\"")[0])
        let width = Float64.parse(box.split(" width=\"")[1].split("\"")[0])
        let rightAnchor = Float64.parse(note.split("<tspan x=\"")[1].split("\"")[0])
        @Expect(note.contains("text-anchor=\"end\""), true)
        @Expect(rightAnchor > left + width - 20.02 && rightAnchor < left + width - 19.98, true)
    }

    @TestCase
    func neoSequenceAddsActorShadowAndMovesArrowTipOffLifeline() {
        let source = "sequenceDiagram\nactor A\nparticipant B\nA->>B: Request"
        let renderer = MermaidRenderer()
        let classic = renderer.renderSvg(source)
        let neo = renderer.renderSvg("---\nconfig: {look: neo}\n---\n" + source)
        @Assert(classic.supported && neo.supported)
        @Expect(classic.svg.contains("<feDropShadow"), false)
        @Expect(neo.svg.contains("<feDropShadow dx=\"4\" dy=\"4\""), true)
        @Expect(neo.svg.contains("class=\"sequence-neo-shape\" filter=\"url(#"), true)
        @Expect(sequenceCanvasHeight(neo.svg) > sequenceCanvasHeight(classic.svg), true)
        let classicPath = classic.svg.split("class=\"message-line\" d=\"")[1].split("\"")[0]
        let neoPath = neo.svg.split("class=\"message-line\" d=\"")[1].split("\"")[0]
        let neoTip = Float64.parse(neoPath.split("L")[1].split(",")[0])
        let classicTip = Float64.parse(classicPath.split("L")[1].split(",")[0])
        @Expect(neoTip, classicTip - 3.0)
    }

    private func sequenceCanvasHeight(svg: String): Float64 {
        let box = svg.split("viewBox=\"")[1].split("\"")[0].split(" ")
        return Float64.parse(box[3])
    }

    @TestCase
    func preservesAllEightActorsInsideCompactCanvas() {
        let input = """
sequenceDiagram
participant P
actor A
participant B@{ "type": "boundary" }
participant C@{ "type": "control" }
participant E@{ "type": "entity" }
participant D@{ "type": "database" }
participant L@{ "type": "collections" }
participant Q@{ "type": "queue" }
P->>Q: Done
"""
        let result = MermaidRenderer().renderSvg(input, options: MermaidRenderOptions(availableWidth: 480.0))
        @Assert(result.supported)
        let width = Float64.parse(result.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        @Expect(width <= 480.0, true)
        @Expect(result.svg.split("class=\"actor actor-").size, 17)
        let boxes = result.svg.split("class=\"actor-box\"")
        for (i in 1..boxes.size) {
            let box = boxes[i].split("/>")[0]
            let left = Float64.parse(box.split(" x=\"")[1].split("\"")[0])
            let size = Float64.parse(box.split(" width=\"")[1].split("\"")[0])
            @Expect(left >= 0.0 && left + size <= width, true)
        }
    }

    @TestCase
    func usesThemeCssOnActualSequenceNoteFacets() {
        let result = MermaidRenderer().renderSvg("""
---
config:
  themeCSS: |
    svg { --mmd-bg: #111827; --mmd-fg: #f9fafb; --mmd-line: #93c5fd; }
    g.note > rect { fill: #663399; }
    g.note > text { fill: #ffffff; }
---
sequenceDiagram
A->>B: Request
Note over A,B: Custom note
B-->>A: Reply
""")
        @Assert(result.supported)
        let note = result.svg.split("<g class=\"note\">")[1].split("</g>")[0]
        @Expect(note.split("/>")[0].contains("fill:#663399;"), true)
        @Expect(note.split("<text")[1].contains("fill:#ffffff"), true)
        @Expect(result.svg.contains(".actor-line{stroke:#93c5fd;"), true)
        @Expect(result.svg.contains(".messageText{fill:#f9fafb}"), true)
        @Expect(result.svg.contains(".activation{fill:#111827;"), true)
    }

    @TestCase
    func reflowsAuthoredWrapInNaturalSequenceLayout() {
        let renderer = MermaidRenderer()
        let source = "sequenceDiagram\nA->>B: a long message that needs multiple lines when wrapping is enabled"
        let wrapped = renderer.renderSvg("---\nconfig:\n  sequence:\n    wrap: true\n    width: 140\n    wrapPadding: 12\n---\n" + source)
        let unwrapped = renderer.renderSvg("---\nconfig:\n  sequence:\n    wrap: false\n    width: 140\n    wrapPadding: 12\n---\n" + source)
        @Assert(wrapped.supported && unwrapped.supported)
        let wrappedMessage = wrapped.svg.split("class=\"messageText\"")[1].split("</text>")[0]
        let unwrappedMessage = unwrapped.svg.split("class=\"messageText\"")[1].split("</text>")[0]
        @Expect(wrappedMessage.split("<tspan").size > 2, true)
        @Expect(unwrappedMessage.contains("<tspan"), false)
    }

    @TestCase
    func authoredWidthReflowsTheSequenceCanvasAndControlsOutputSizing() {
        let renderer = MermaidRenderer()
        let source = """
sequenceDiagram
participant A as Sender
participant B as Receiver
A->>B: A message long enough to require a width decision
"""
        let natural = renderer.renderSvg(source)
        let constrained = renderer.renderSvg(
            "---\nconfig:\n  sequence:\n    useWidth: 440\n    useMaxWidth: false\n---\n" + source)
        @Assert(natural.supported && constrained.supported)
        let original = Float64.parse(natural.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        let canvas = Float64.parse(constrained.svg.split("viewBox=\"0 0 ")[1].split(" ")[0])
        let display = Float64.parse(constrained.svg.split(" width=\"")[1].split("\"")[0])
        @Expect(display, 440.0)
        @Expect(canvas, 440.0)
        @Expect(canvas < original, true)
        @Expect(constrained.svg.contains("max-width:none;height:auto"), true)
    }

    @TestCase
    func endsDestroyedActorLifelineAtCross() {
        let result = MermaidRenderer().renderSvg("""
sequenceDiagram
participant A
create actor B as Born
A->>B: Create
destroy B
A-xB: Destroy
""")
        @Assert(result.supported)
        @Assert(result.svg.contains("class=\"sequence-destroy\" data-id=\"B\""))
        let endpoints = result.svg.split("class=\"actor-line\"")
        @Assert(endpoints.size == 3)
        let bottom = Float64.parse(endpoints[2].split(" y2=\"")[1].split("\"")[0])
        let cross = result.svg.split("class=\"sequence-destroy\" data-id=\"B\" d=\"M")[1].split(",")[1]
        let crossTop = Float64.parse(cross.split("L")[0])
        @Expect(bottom, crossTop + 6.0)
        @Expect(result.svg.contains("-B-bottom\""), false)
    }

    @TestCase
    func alignsNoteTextWithinItsBox() {
        let input = "sequenceDiagram\nparticipant A\nNote over A: Longer line<br/>Short"
        let renderer = MermaidRenderer()
        let left = renderer.renderSvg("---\nconfig:\n  sequence:\n    noteAlign: left\n---\n" + input)
        let right = renderer.renderSvg("---\nconfig:\n  sequence:\n    noteAlign: right\n---\n" + input)
        @Assert(left.supported && right.supported)
        @Expect(left.svg.split("<g class=\"note\">")[1].contains("text-anchor=\"start\""), true)
        @Expect(right.svg.split("<g class=\"note\">")[1].contains("text-anchor=\"end\""), true)
    }

    @TestCase
    func hidesUnusedParticipantsAndWritesConfiguredRoleFonts() {
        let result = MermaidRenderer().renderSvg("""
---
config:
  sequence:
    hideUnusedParticipants: true
    actorFontSize: 22
    noteFontSize: 17
    messageFontSize: 13
---
sequenceDiagram
box Team
    participant A
    participant U
end
participant B
A->>B: request
Note over A,B: active pair
Note over U: hidden actor
""")
        @Assert(result.supported)
        @Expect(result.svg.contains("actor-box"), true)
        @Expect(result.svg.contains("Team"), true)
        @Expect(result.svg.contains("active pair"), true)
        @Expect(result.svg.contains("hidden actor"), false)
        @Expect(result.svg.contains("-U\""), false)
        @Expect(result.svg.contains("font-size:22px"), true)
        @Expect(result.svg.contains("font-size:17px"), true)
        @Expect(result.svg.contains("font-size:13px"), true)
    }

    @TestCase
    func positionsAuthoredMessageAlignmentAndSpacing() {
        let body = "sequenceDiagram\nA->>B: First\nA->>B: Second"
        let renderer = MermaidRenderer()
        let baseline = renderer.renderSvg(body)
        let authored = renderer.renderSvg(
            "---\nconfig:\n  sequence:\n    messageAlign: left\n    messageMargin: 60\n---\n" + body)
        @Assert(baseline.supported && authored.supported)
        let oldLabels = baseline.svg.split("class=\"messageText\" x=\"")
        let newLabels = authored.svg.split("class=\"messageText\" x=\"")
        @Assert(oldLabels.size == 3 && newLabels.size == 3)
        let oldX = Float64.parse(oldLabels[1].split("\"")[0])
        let newX = Float64.parse(newLabels[1].split("\"")[0])
        let oldY = Float64.parse(oldLabels[2].split(" y=\"")[1].split("\"")[0])
        let newY = Float64.parse(newLabels[2].split(" y=\"")[1].split("\"")[0])
        @Expect(newX < oldX, true)
        @Expect(newY > oldY, true)
    }

    @TestCase
    func compactsToHostWidthAndAttachesArrowToActivation() {
        let renderer = MermaidRenderer()
        let input = """
sequenceDiagram
participant A as A long participant name
participant B as Another participant name
A->>+B: a message with enough text to wrap in a compact diagram
B-->>-A: done
"""
        let loose = renderer.renderSvg(input)
        let tight = renderer.renderSvg(input, options: MermaidRenderOptions(availableWidth: Some(240.0)))
        @Expect(loose.supported && tight.supported, true)
        let looseWidth = Float64.parse(loose.svg.split("width=\"")[1].split("\"")[0])
        let tightWidth = Float64.parse(tight.svg.split("width=\"")[1].split("\"")[0])
        @Expect(tightWidth < looseWidth, true)
        let message = tight.svg.split("class=\"message-line\"")[1].split(" d=\"")[1].split("\"")[0]
        let tip = Float64.parse(message.split("L")[1].split(",")[0])
        let activation = tight.svg.split("class=\"activation\"")[1]
        let left = Float64.parse(activation.split(" x=\"")[1].split("\"")[0])
        @Expect(tip, left)
    }

    @TestCase
    func drawsParticipantFiguresAndHalfHeads() {
        let result = MermaidRenderer().renderSvg("""
sequenceDiagram
actor A
participant B@{ type: database }
participant C@{ type: collections }
A--|/B: half head
B<<->>C: two heads
""")
        @Expect(result.supported, true)
        @Expect(result.svg.contains("actor-person"), true)
        @Expect(result.svg.contains("actor-database"), true)
        @Expect(result.svg.contains("A14,5"), true)
        @Expect(result.svg.contains("actor-collections"), true)
        @Expect(result.svg.contains("message-dotted"), true)
        @Expect(result.svg.contains("marker-start="), true)
    }

    @TestCase
    func migratesUpstreamBasicSequenceDefinitionAndNotes() {
        let parsed = SequenceParser().parse("""
sequenceDiagram
Alice->Bob:Hello Bob, how are you?
Note right of Bob: Bob thinks
Bob-->Alice: I am good thanks!
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.participants.size, 2)
        @Expect(parsed.diagram.participants[0].id, "Alice")
        @Expect(parsed.diagram.participants[1].id, "Bob")
        @Expect(parsed.diagram.messages.size, 2)
        @Expect(parsed.diagram.messages[0].source, "Alice")
        @Expect(parsed.diagram.messages[0].target, "Bob")
        @Expect(messageTypeName(parsed.diagram.messages[0].messageType), "solid-open")
        @Expect(parsed.diagram.notes.size, 1)
        @Expect(notePlacementName(parsed.diagram.notes[0].placement), "right-of")
        @Expect(parsed.diagram.notes[0].actors[0], "Bob")
        @Expect(parsed.diagram.notes[0].text, "Bob thinks")
    }

    @TestCase
    func migratesUpstreamTitleAutonumberAndParticipantAliases() {
        let parsed = SequenceParser().parse("""
sequenceDiagram
title: Diagram Title
autonumber
participant A as Alice
actor B as Bob
A->>B:Hello Bob
B-->>A:Hello Alice
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.title.getOrThrow(), "Diagram Title")
        @Expect(parsed.diagram.autonumber, true)
        @Expect(parsed.diagram.participants.size, 2)
        @Expect(parsed.diagram.participants[0].id, "A")
        @Expect(parsed.diagram.participants[0].description, "Alice")
        @Expect(participantTypeName(parsed.diagram.participants[0].participantType), "participant")
        @Expect(parsed.diagram.participants[1].id, "B")
        @Expect(parsed.diagram.participants[1].description, "Bob")
        @Expect(participantTypeName(parsed.diagram.participants[1].participantType), "actor")
        @Expect(messageTypeName(parsed.diagram.messages[0].messageType), "solid")
        @Expect(messageTypeName(parsed.diagram.messages[1].messageType), "dotted")
    }

    @TestCase
    func migratesUpstreamSequenceMessageArrowTypes() {
        expectMessageType("sequenceDiagram\nAlice-xBob:Hello", "solid-cross")
        expectMessageType("sequenceDiagram\nAlice--xBob:Hello", "dotted-cross")
        expectMessageType("sequenceDiagram\nAlice-)Bob:Hello", "solid-point")
        expectMessageType("sequenceDiagram\nAlice--)Bob:Hello", "dotted-point")
        expectMessageType("sequenceDiagram\nAlice->>Bob:Hello", "solid")
        expectMessageType("sequenceDiagram\nAlice-->>Bob:Hello", "dotted")
        expectMessageType("sequenceDiagram\nAlice<<->>Bob:Hello", "bidirectional-solid")
        expectMessageType("sequenceDiagram\nAlice<<-->>Bob:Hello", "bidirectional-dotted")
    }

    @TestCase
    func preservesActualOpenArrowTargetAndRejectsFormerSuffixActivation() {
        let openResult = SequenceParser().parse("sequenceDiagram\nAlice->xBob:Hello")
        @Expect(openResult.hasErrors(), false)
        @Expect(messageTypeName(openResult.diagram.messages[0].messageType), "solid-open")
        @Expect(openResult.diagram.messages[0].target, "xBob")
        let suffix = SequenceParser().parse("""
sequenceDiagram
%% comment should be ignored
Alice-->>Bob+: Hello Bob
activate Bob
Bob-->>Alice-: Hello Alice
deactivate Bob
""")
        @Expect(suffix.hasErrors(), true)
        @Expect(suffix.structuredDiagnostics[0].code, "sequence.syntax")
        @Expect(SequenceParser().parse("sequenceDiagram\nA->>B-: done").hasErrors(), true)
    }

    @TestCase
    func migratesUpstreamActivationAndComments() {
        let parsed = SequenceParser().parse("""
sequenceDiagram
%% comment should be ignored
Alice-->>+Bob: Hello Bob
activate Bob
Bob-->>-Alice: Hello Alice
deactivate Bob
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.messages.size, 2)
        @Expect(parsed.diagram.messages[0].activateTarget, true)
        @Expect(parsed.diagram.messages[1].deactivateSource, true)
        @Expect(parsed.diagram.events.size, 6)
        @Expect(eventKindName(parsed.diagram.events[1].kind), "activate")
        @Expect(eventKindName(parsed.diagram.events[2].kind), "activate")
        @Expect(eventKindName(parsed.diagram.events[4].kind), "deactivate")
        @Expect(eventKindName(parsed.diagram.events[5].kind), "deactivate")
    }

    @TestCase
    func migratesCommonSequenceControlBlocks() {
        let parsed = SequenceParser().parse("""
sequenceDiagram
participant A as Alice
participant B as Bob
alt success
A->>B: request
else failure
B-->>A: error
end
loop retry
A->>B: again
end
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.controls.size, 5)
        @Expect(controlKindName(parsed.diagram.controls[0].kind), "alt")
        @Expect(parsed.diagram.controls[0].text, "success")
        @Expect(controlKindName(parsed.diagram.controls[1].kind), "else")
        @Expect(parsed.diagram.controls[1].text, "failure")
        @Expect(controlKindName(parsed.diagram.controls[3].kind), "loop")
        @Expect(eventKindName(parsed.diagram.events[0].kind), "control-start")
        @Expect(eventKindName(parsed.diagram.events[2].kind), "control-divider")
        @Expect(eventKindName(parsed.diagram.events[4].kind), "control-end")

        let rendered = MermaidRenderer().renderSvg(parsed.diagram.source)
        @Expect(rendered.supported, true)
        @Expect(rendered.svg.contains("sequence-control"), true)
        @Expect(rendered.svg.contains("alt success"), true)
        @Expect(rendered.svg.contains("else failure"), true)
        @Expect(rendered.svg.contains("loop retry"), true)
    }

    @TestCase
    func migratesUpstreamExtendedParticipantTypesAndAliases() {
        let parsed = SequenceParser().parse("""
sequenceDiagram
participant API@{ "type" : "boundary", "alias": "Internal API" } as Public API
participant Auth@{ type: "control", alias: "Auth Controller" }
participant DB@{ "type" : 'database' }
participant Jobs@{ "type" : "queue" }
actor User@{ "type" : "actor", "alias": "End User" }
API->>Auth: Request
Auth->>DB: Query
Jobs-->>Auth: Done
User->>API: Visit
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.participants.size, 5)
        @Expect(parsed.diagram.participants[0].id, "API")
        @Expect(parsed.diagram.participants[0].description, "Public API")
        @Expect(participantTypeName(parsed.diagram.participants[0].participantType), "boundary")
        @Expect(parsed.diagram.participants[1].description, "Auth Controller")
        @Expect(participantTypeName(parsed.diagram.participants[1].participantType), "control")
        @Expect(participantTypeName(parsed.diagram.participants[2].participantType), "database")
        @Expect(participantTypeName(parsed.diagram.participants[3].participantType), "queue")
        @Expect(parsed.diagram.participants[4].description, "End User")
        @Expect(participantTypeName(parsed.diagram.participants[4].participantType), "actor")

        let rendered = MermaidRenderer().renderSvg(parsed.diagram.source)
        @Expect(rendered.supported, true)
        @Expect(rendered.svg.contains("actor-boundary"), true)
        @Expect(rendered.svg.contains("actor-control"), true)
        @Expect(rendered.svg.contains("actor-database"), true)
        @Expect(rendered.svg.contains("actor-queue"), true)
        @Expect(rendered.svg.contains("Public API"), true)
    }

    @TestCase
    func migratesUpstreamDecimalAutonumberStartAndIncrement() {
        let parsed = SequenceParser().parse("""
sequenceDiagram
autonumber 10.1 .01
Alice->>Bob: Hello Bob
Bob-->>Alice: Hi Alice
Alice->>Bob: Bye
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.autonumber, true)
        @Expect(parsed.diagram.autonumberStart, 1010)
        @Expect(parsed.diagram.autonumberStep, 1)

        let rendered = MermaidRenderer().renderSvg(parsed.diagram.source)
        @Expect(rendered.supported, true)
        @Expect(rendered.svg.contains("10.1. Hello Bob"), true)
        @Expect(rendered.svg.contains("10.11. Hi Alice"), true)
        @Expect(rendered.svg.contains("10.12. Bye"), true)
    }

    @TestCase
    func rejectsAutonumberDecimalsBeyondHundredthsLikeUpstream() {
        let result = MermaidRenderer().renderSvg("""
sequenceDiagram
autonumber 10.001
Alice->>Bob: Hello
""")
        @Expect(result.supported, false)
        @Expect(result.diagnostics[0].contains("invalid sequence autonumber value"), true)
    }

    @TestCase
    func migratesUpstreamAutonumberOffAndInactiveDeactivateErrors() {
        let off = SequenceParser().parse("""
sequenceDiagram
autonumber
autonumber off
A->>B: hello
""")
        @Expect(off.diagnostics.isEmpty(), true)
        @Expect(off.diagram.autonumber, false)

        let explicitInactive = MermaidRenderer().renderSvg("""
sequenceDiagram
deactivate A
""")
        @Expect(explicitInactive.supported, false)
        @Expect(explicitInactive.diagnostics[0].contains("inactive participant"), true)

        let arrowInactive = MermaidRenderer().renderSvg("""
sequenceDiagram
A->>-B: done
""")
        @Expect(arrowInactive.supported, false)
        @Expect(arrowInactive.diagnostics[0].contains("inactive participant"), true)
    }

    @TestCase
    func reportsMalformedSequenceParticipantConfig() {
        let result = MermaidRenderer().renderSvg("""
sequenceDiagram
participant D@{ "type": "entity"
D->>D: process
""")
        @Expect(result.supported, false)
        @Expect(result.diagnostics[0].contains("malformed sequence participant config"), true)
        @Expect(result.svg.contains("Mermaid parse error"), true)
    }

    @TestCase
    func detectorRecognizesPrioritizedNonFlowchartKinds() {
        let renderer = MermaidRenderer()
        @Expect(diagramKindName(renderer.detectDiagramKind("sequenceDiagram\nA->>B: hi")), "sequence")
        @Expect(diagramKindName(renderer.detectDiagramKind("mindmap\n  root")), "mindmap")
        @Expect(diagramKindName(renderer.detectDiagramKind("classDiagram\nA <|-- B")), "class")
        @Expect(diagramKindName(renderer.detectDiagramKind("erDiagram\nA ||--|| B : has")), "er")
        @Expect(diagramKindName(renderer.detectDiagramKind("pie title Pets\n\"Cats\" : 10")), "pie")
        @Expect(diagramKindName(renderer.detectDiagramKind("gantt\ntitle Plan")), "gantt")
        @Expect(renderer.supportsDiagramKind(DiagramKind.Sequence), true)
        @Expect(renderer.supportsDiagramKind(DiagramKind.Mindmap), true)
        @Expect(renderer.supportsDiagramKind(DiagramKind.Class), true)
        @Expect(renderer.supportsDiagramKind(DiagramKind.Er), true)
        @Expect(renderer.supportsDiagramKind(DiagramKind.Pie), true)
        @Expect(renderer.supportsDiagramKind(DiagramKind.Gantt), true)
    }

    private func expectMessageType(source: String, expected: String): Unit {
        let parsed = SequenceParser().parse(source)
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.messages.size, 1)
        @Expect(messageTypeName(parsed.diagram.messages[0].messageType), expected)
    }

    private func participantTypeName(value: SequenceParticipantType): String {
        match (value) {
            case SequenceParticipantType.Actor => return "actor"
            case SequenceParticipantType.Boundary => return "boundary"
            case SequenceParticipantType.Control => return "control"
            case SequenceParticipantType.Entity => return "entity"
            case SequenceParticipantType.Database => return "database"
            case SequenceParticipantType.Collections => return "collections"
            case SequenceParticipantType.Queue => return "queue"
            case _ => return "participant"
        }
    }

    private func notePlacementName(value: SequenceNotePlacement): String {
        match (value) {
            case SequenceNotePlacement.LeftOf => return "left-of"
            case SequenceNotePlacement.RightOf => return "right-of"
            case _ => return "over"
        }
    }

    private func messageTypeName(value: SequenceMessageType): String {
        match (value) {
            case SequenceMessageType.Solid => return "solid"
            case SequenceMessageType.Dotted => return "dotted"
            case SequenceMessageType.SolidOpen => return "solid-open"
            case SequenceMessageType.DottedOpen => return "dotted-open"
            case SequenceMessageType.SolidCross => return "solid-cross"
            case SequenceMessageType.DottedCross => return "dotted-cross"
            case SequenceMessageType.SolidPoint => return "solid-point"
            case SequenceMessageType.DottedPoint => return "dotted-point"
            case SequenceMessageType.BidirectionalSolid => return "bidirectional-solid"
            case SequenceMessageType.BidirectionalDotted => return "bidirectional-dotted"
            case _ => return "half-arrow"
        }
    }

    private func controlKindName(value: SequenceControlKind): String {
        match (value) {
            case SequenceControlKind.Alt => return "alt"
            case SequenceControlKind.Opt => return "opt"
            case SequenceControlKind.Loop => return "loop"
            case SequenceControlKind.Par => return "par"
            case SequenceControlKind.Critical => return "critical"
            case SequenceControlKind.Break => return "break"
            case SequenceControlKind.Rect => return "rect"
            case SequenceControlKind.Else => return "else"
            case SequenceControlKind.And => return "and"
            case _ => return "end"
        }
    }

    private func eventKindName(value: SequenceEventKind): String {
        match (value) {
            case SequenceEventKind.ControlStart => return "control-start"
            case SequenceEventKind.ControlDivider => return "control-divider"
            case SequenceEventKind.ControlEnd => return "control-end"
            case SequenceEventKind.Note => return "note"
            case SequenceEventKind.Activate => return "activate"
            case SequenceEventKind.Deactivate => return "deactivate"
            case _ => return "message"
        }
    }

    private func diagramKindName(kind: DiagramKind): String {
        match (kind) {
            case DiagramKind.Sequence => return "sequence"
            case DiagramKind.Flowchart => return "flowchart"
            case DiagramKind.Mindmap => return "mindmap"
            case DiagramKind.Class => return "class"
            case DiagramKind.Er => return "er"
            case DiagramKind.Pie => return "pie"
            case DiagramKind.Gantt => return "gantt"
            case DiagramKind.State => return "state"
            case _ => return "unsupported"
        }
    }
}
