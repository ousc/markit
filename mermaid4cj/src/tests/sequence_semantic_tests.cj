package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.parser.SequenceParser

// Fixed source IDs/oracles are retained in evidence/11/upstream-cases.json.
@Test
@Tag[SequenceFullSemantics]
class SequenceFullSemanticTests {
    @TestCase
    func preservesAllHalfArrowVariantsWithoutChangingAuthorIds() {
        let sources = ["sequenceDiagram\n participant A\n participant B\n A-|\\B: half-0\n",
"sequenceDiagram\n participant A\n participant B\n A-|/B: half-1\n",
"sequenceDiagram\n participant A\n participant B\n A-\\\\B: half-2\n",
"sequenceDiagram\n participant A\n participant B\n A-//B: half-3\n",
"sequenceDiagram\n participant A\n participant B\n A/|-B: half-4\n",
"sequenceDiagram\n participant A\n participant B\n A\\|-B: half-5\n",
"sequenceDiagram\n participant A\n participant B\n A//-B: half-6\n",
"sequenceDiagram\n participant A\n participant B\n A\\\\-B: half-7\n",
"sequenceDiagram\n participant A\n participant B\n A--|\\B: half-8\n",
"sequenceDiagram\n participant A\n participant B\n A--|/B: half-9\n",
"sequenceDiagram\n participant A\n participant B\n A--\\\\B: half-10\n",
"sequenceDiagram\n participant A\n participant B\n A--//B: half-11\n",
"sequenceDiagram\n participant A\n participant B\n A/|--B: half-12\n",
"sequenceDiagram\n participant A\n participant B\n A\\|--B: half-13\n",
"sequenceDiagram\n participant A\n participant B\n A//--B: half-14\n",
"sequenceDiagram\n participant A\n participant B\n A\\\\--B: half-15\n"]
        let expected = [SequenceMessageType.SolidTop, SequenceMessageType.SolidBottom, SequenceMessageType.StickTop, SequenceMessageType.StickBottom,
            SequenceMessageType.SolidTopReverse, SequenceMessageType.SolidBottomReverse, SequenceMessageType.StickTopReverse, SequenceMessageType.StickBottomReverse,
            SequenceMessageType.SolidTopDotted, SequenceMessageType.SolidBottomDotted, SequenceMessageType.StickTopDotted, SequenceMessageType.StickBottomDotted,
            SequenceMessageType.SolidTopReverseDotted, SequenceMessageType.SolidBottomReverseDotted, SequenceMessageType.StickTopReverseDotted, SequenceMessageType.StickBottomReverseDotted]
        for (i in 0..sources.size) {
            let result = SequenceParser().parse(sources[i]); @Expect(result.hasErrors(), false)
            @Expect(result.diagram.messages.size, 1); @Expect(result.diagram.messages[0].source, "A"); @Expect(result.diagram.messages[0].target, "B")
            @Expect(sameArrow(result.diagram.messages[0].messageType, expected[i]), true)
        }
    }
    @TestCase
    func matchesImplicitActivationPairsAndKeepsCentralConnectionsDistinct() {
        let active = SequenceParser().parse("sequenceDiagram\n A->>+B: Begin\n B-->>-A: End\n")
        @Expect(active.hasErrors(), false); @Expect(active.diagram.events.size, 4)
        let start = active.diagram.events[1]; let end = active.diagram.events[3]
        @Expect(start.implicit, true); @Expect(end.implicit, true); @Expect(start.matchingEvent.getOrThrow(), 3); @Expect(end.matchingEvent.getOrThrow(), 1)
        @Expect(start.associatedMessageIndex.getOrThrow(), 0); @Expect(end.associatedMessageIndex.getOrThrow(), 1)
        @Expect(start.activationDepth, 1); @Expect(end.activationDepth, 0)
        let central = SequenceParser().parse("sequenceDiagram\n participant A\n participant B\n A->>()B: Target central\n A()->>B: Source central\n A()->>()B: Both central\n")
        @Expect(central.hasErrors(), false); @Expect(central.diagram.messages.size, 3); @Expect(central.diagram.events.size, 7)
        @Expect(match(central.diagram.messages[2].connection) { case SequenceCentralConnection.Dual => true; case _ => false }, true)
        @Expect(match(central.diagram.events[1].kind) { case SequenceEventKind.CentralConnection => true; case _ => false }, true)
    }
    @TestCase
    func recordsCreationDestructionBoundariesAndBoxOwnership() {
        let life = SequenceParser().parse("sequenceDiagram\n participant A\n create actor B as Born\n A->>B: Create\n destroy B\n A-xB: Destroy\n")
        @Expect(life.hasErrors(), false); @Expect(life.diagram.events.size, 4)
        @Expect(life.diagram.events[0].actor, "B"); @Expect(life.diagram.events[0].signalIndex.getOrThrow(), 0)
        @Expect(life.diagram.events[0].associatedMessageIndex.getOrThrow(), 0)
        @Expect(life.diagram.events[2].signalIndex.getOrThrow(), 1); @Expect(life.diagram.events[2].associatedMessageIndex.getOrThrow(), 1)
        let grouped = SequenceParser().parse("sequenceDiagram\n box rgb(220,240,255) Backend\n participant A\n participant B\n end\n A->>B: Inside group\n")
        @Expect(grouped.hasErrors(), false); @Expect(grouped.diagram.boxes.size, 1)
        @Expect(grouped.diagram.boxes[0].fill, "rgb(220,240,255)"); @Expect(grouped.diagram.boxes[0].name.getOrThrow(), "Backend")
        @Expect(grouped.diagram.boxes[0].participantIndices.size, 2); @Expect(grouped.diagram.participants[1].boxIndex.getOrThrow(), 0)
    }
    @TestCase
    func matchesNestedFrameAndBranchRangesInOneEventSequence() {
        let parsed = SequenceParser().parse("sequenceDiagram\n loop Retry\n alt Good\n A->>B: First\n else Bad\n opt Maybe\n B-->>A: Second\n end\n end\n end\n break Failed\n A->>B: Stop\n end\n")
        @Expect(parsed.hasErrors(), false); let d = parsed.diagram
        @Expect(d.controls.size, 9); @Expect(d.events.size, 12)
        @Expect(d.controls[0].matchingIndex.getOrThrow(), 6); @Expect(d.controls[6].matchingIndex.getOrThrow(), 0)
        @Expect(d.controls[1].parentIndex.getOrThrow(), 0); @Expect(d.controls[1].branches.size, 2)
        @Expect(d.controls[1].branches[0].startEvent, 2); @Expect(d.controls[1].branches[0].endEvent, 3)
        @Expect(d.controls[1].branches[1].startEvent, 4); @Expect(d.controls[1].branches[1].endEvent, 7)
        @Expect(d.controls[3].parentIndex.getOrThrow(), 1); @Expect(d.events[4].matchingEvent.getOrThrow(), 6)
        let critical = SequenceParser().parse("sequenceDiagram\n critical Connect\n A->>B: Try\n option Timeout\n B-->>A: Fail\n option Rejected\n B-->>A: Denied\n end\n")
        @Expect(critical.hasErrors(), false); @Expect(critical.diagram.controls[0].branches.size, 3)
        @Expect(match(critical.diagram.controls[1].kind) { case SequenceControlKind.Option => true; case _ => false }, true)
        let par = SequenceParser().parse("sequenceDiagram\n par_over Parallel\n A->>B: First\n and Second path\n A->>C: Second\n end\n")
        @Expect(par.hasErrors(), false); @Expect(match(par.diagram.controls[0].kind) { case SequenceControlKind.ParOver => true; case _ => false }, true)
    }
    @TestCase
    func retainsPerMessageNumberingAcrossOffAndHostVisibility() {
        let parsed = SequenceParser().parse("sequenceDiagram\n autonumber\n A->>B: Numbered\n autonumber off\n B-->>A: Unnumbered\n")
        @Expect(parsed.hasErrors(), false); @Expect(parsed.diagram.messages[0].number.getOrThrow(), 1.0)
        @Expect(parsed.diagram.messages[1].number.isNone(), true)
        @Expect(parsed.diagram.messages[1].numbering.getOrThrow().value, 2.0)
        let config = MermaidConfig(); config.sequence.showSequenceNumbers = Some(true)
        let forced = SequenceParser().parse("sequenceDiagram\n autonumber\n A->>B: Numbered\n autonumber off\n B-->>A: Unnumbered\n", options: MermaidParseOptions(config: config))
        @Expect(forced.hasErrors(), false); @Expect(forced.diagram.messages[1].number.getOrThrow(), 2.0)
        @Expect(parsed.diagram.autonumber, false)
    }
    @TestCase
    func retainsLinkMetadataAndReportsOriginalNegativeSpans() {
        let parsed = SequenceParser().parse("sequenceDiagram\n participant A\n participant B\n link A: Dashboard @ https://example.com/dashboard\n links B: {\"Docs\":\"https://example.com/docs\"}\n A->>B: Read\n")
        @Expect(parsed.hasErrors(), false); @Expect(parsed.diagram.participants[0].links[0].target, "https://example.com/dashboard")
        @Expect(parsed.diagram.participants[1].links[0].safeTarget.getOrThrow(), "https://example.com/docs")
        let bad = SequenceParser().parse("sequenceDiagram\n participant A\n deactivate A\n")
        @Expect(bad.hasErrors(), true); @Expect(bad.structuredDiagnostics[0].code, "sequence.activation.inactive")
        @Expect(bad.structuredDiagnostics[0].span.startByte > 0, true)
        @Expect(SequenceParser().parse("sequenceDiagram\n A->>B: Hello\n end\n").hasErrors(), true)
        @Expect(SequenceParser().parse("sequenceDiagram\n loop Missing end\n A->>B: Hello\n").hasErrors(), true)
    }
    @TestCase
    func retainsTypedActorMetadataAndLegacyStringConstructor() {
        let old = SequenceParticipant("Legacy", "Legacy text", participantType: SequenceParticipantType.Actor)
        @Expect(old.description, "Legacy text"); @Expect(old.descriptionText.getOrThrow(), "Legacy text")
        @Expect(match(old.participantType) { case SequenceParticipantType.Actor => true; case _ => false }, true)
        let zero = SequenceParser().parse("sequenceDiagram\nparticipant A@{ alias: 0e0 }\nA->>B: ok\n")
        @Expect(zero.hasErrors(), false); @Expect(zero.diagram.participants[0].description, "A")
        let typed = SequenceParser().parse("sequenceDiagram\nparticipant A@{ alias: 1e3 }\nA->>B: ok\n")
        @Expect(typed.hasErrors(), false); @Expect(typed.diagram.participants[0].descriptionText.isNone(), true)
        @Expect(match(typed.diagram.participants[0].descriptionValue) { case SequencePropertyValue.Number(n) => n == 1000.0; case _ => false }, true)
        var warning = false
        for (message in typed.structuredDiagnostics) {
            if (message.code == "sequence.label.type") {
                warning = match(message.severity) { case MermaidDiagnosticSeverity.Warning => true; case _ => false }
                @Expect(message.span.startByte, typed.diagram.participants[0].descriptionSpan.startByte)
                @Expect(message.span.endByte, typed.diagram.participants[0].descriptionSpan.endByte)
            }
        }
        @Expect(warning, true)
        let rawType = SequenceParser().parse("sequenceDiagram\nparticipant A@{ type: .nan }\nA->>B: ok\n")
        @Expect(rawType.hasErrors(), false); @Expect(rawType.diagram.participants[0].sourceType.isNone(), true)
        @Expect(match(rawType.diagram.participants[0].sourceTypeValue.getOrThrow()) { case SequencePropertyValue.Number(n) => n.isNaN(); case _ => false }, true)
        @Expect(match(rawType.diagram.participants[0].participantType) { case SequenceParticipantType.Participant => true; case _ => false }, true)
    }

    @TestCase
    func preprocessingErrorsStopBothPublicEntrypointsBeforeInvalidBodyParsing() {
        let config = MermaidConfig(); config.maxTextSize = Some(1.0)
        let options = MermaidParseOptions(config: config)
        let source = "sequenceDiagram\nend\nA->>B: never\n"
        for (result in [SequenceParser().parse(source, options: options), MermaidRenderer().parseSequence(source, options: options)]) {
            @Expect(result.hasErrors(), true); @Expect(result.diagram.messages.size, 0)
            @Expect(result.diagram.participants.size, 0); @Expect(result.diagram.events.size, 0)
            @Expect(result.structuredDiagnostics.size, 1)
            @Expect(result.structuredDiagnostics[0].code, "source.max-text-size")
            @Expect(result.context.original, source)
        }
        // Ordinary shared config warnings must still allow the valid family body.
        let warning = SequenceParser().parse("---\nconfig: {sequence: {forceMenus: wrong}}\n---\nsequenceDiagram\nA->>B: allowed\n")
        @Expect(warning.hasErrors(), false); @Expect(warning.diagram.messages.size, 1)
        @Expect(warning.structuredDiagnostics.isEmpty(), false)
    }

    @TestCase
    func preservesActualRootWrapTruthinessAcrossFourBoolCombinations() {
        let sources = [
            "---\nconfig: {wrap: false, sequence: {wrap: false}}\n---\nsequenceDiagram\nparticipant A\nA->>B: default wrap\nB-->>A:nowrap: explicit no wrap\n",
            "---\nconfig: {wrap: false, sequence: {wrap: true}}\n---\nsequenceDiagram\nparticipant A\nA->>B: default wrap\nB-->>A:nowrap: explicit no wrap\n",
            "---\nconfig: {wrap: true, sequence: {wrap: false}}\n---\nsequenceDiagram\nparticipant A\nA->>B: default wrap\nB-->>A:nowrap: explicit no wrap\n",
            "---\nconfig: {wrap: true, sequence: {wrap: true}}\n---\nsequenceDiagram\nparticipant A\nA->>B: default wrap\nB-->>A:nowrap: explicit no wrap\n"]
        let expected = [false, true, true, true]
        for (i in 0..sources.size) {
            let result = SequenceParser().parse(sources[i]); @Expect(result.hasErrors(), false)
            @Expect(result.autoWrap, expected[i]); @Expect(result.diagram.participants[0].wrap, expected[i])
            @Expect(result.diagram.messages[0].wrap, expected[i]); @Expect(result.diagram.messages[1].wrap, false)
        }
    }

    @TestCase
    func preservesZeroSizedEffectiveFontsFromBothNumericAndCssSourceValues() {
        let sources = ["---\nconfig: {\"sequence\": {\"actorFontSize\": 0}}\n---\nsequenceDiagram\nparticipant A as actor A\nparticipant B\nparticipant UNUSED\nautonumber off\nA->>+B: first\nautonumber 10.1 .01\nB-->>-A: reply\nNote over A,B: note\n",
            "---\nconfig: {\"sequence\": {\"actorFontSize\": \"0px\"}}\n---\nsequenceDiagram\nparticipant A as actor A\nparticipant B\nparticipant UNUSED\nautonumber off\nA->>+B: first\nautonumber 10.1 .01\nB-->>-A: reply\nNote over A,B: note\n",
            "---\nconfig: {\"sequence\": {\"noteFontSize\": 0}}\n---\nsequenceDiagram\nparticipant A as actor A\nparticipant B\nparticipant UNUSED\nautonumber off\nA->>+B: first\nautonumber 10.1 .01\nB-->>-A: reply\nNote over A,B: note\n",
            "---\nconfig: {\"sequence\": {\"noteFontSize\": \"0px\"}}\n---\nsequenceDiagram\nparticipant A as actor A\nparticipant B\nparticipant UNUSED\nautonumber off\nA->>+B: first\nautonumber 10.1 .01\nB-->>-A: reply\nNote over A,B: note\n",
            "---\nconfig: {\"sequence\": {\"messageFontSize\": 0}}\n---\nsequenceDiagram\nparticipant A as actor A\nparticipant B\nparticipant UNUSED\nautonumber off\nA->>+B: first\nautonumber 10.1 .01\nB-->>-A: reply\nNote over A,B: note\n",
            "---\nconfig: {\"sequence\": {\"messageFontSize\": \"0px\"}}\n---\nsequenceDiagram\nparticipant A as actor A\nparticipant B\nparticipant UNUSED\nautonumber off\nA->>+B: first\nautonumber 10.1 .01\nB-->>-A: reply\nNote over A,B: note\n"]
        for (i in 0..sources.size) {
            let result = SequenceParser().parse(sources[i]); @Expect(result.hasErrors(), false)
            let font = if (i < 2) { mermaidSequenceActorFont(result.context.config) }
                else if (i < 4) { mermaidSequenceNoteFont(result.context.config) }
                else { mermaidSequenceMessageFont(result.context.config) }
            @Expect(font.isSome(), true); @Expect(font.getOrThrow().size, 0.0)
        }
        let negative = MermaidConfig(); negative.sequence.actorFontSize = Some(MermaidCssNumber.Number(-1.0))
        @Expect(mermaidSequenceActorFont(negative).isNone(), true)
    }

    private func sameArrow(actual: SequenceMessageType, expected: SequenceMessageType): Bool {
        return arrowOrdinal(actual) == arrowOrdinal(expected)
    }
    private func arrowOrdinal(value: SequenceMessageType): Int64 {
        return match(value) {
            case SequenceMessageType.Solid => 0
            case SequenceMessageType.Dotted => 1
            case SequenceMessageType.SolidOpen => 2
            case SequenceMessageType.DottedOpen => 3
            case SequenceMessageType.SolidCross => 4
            case SequenceMessageType.DottedCross => 5
            case SequenceMessageType.SolidPoint => 6
            case SequenceMessageType.DottedPoint => 7
            case SequenceMessageType.BidirectionalSolid => 8
            case SequenceMessageType.BidirectionalDotted => 9
            case SequenceMessageType.SolidTop => 10
            case SequenceMessageType.SolidBottom => 11
            case SequenceMessageType.StickTop => 12
            case SequenceMessageType.StickBottom => 13
            case SequenceMessageType.SolidTopReverse => 14
            case SequenceMessageType.SolidBottomReverse => 15
            case SequenceMessageType.StickTopReverse => 16
            case SequenceMessageType.StickBottomReverse => 17
            case SequenceMessageType.SolidTopDotted => 18
            case SequenceMessageType.SolidBottomDotted => 19
            case SequenceMessageType.StickTopDotted => 20
            case SequenceMessageType.StickBottomDotted => 21
            case SequenceMessageType.SolidTopReverseDotted => 22
            case SequenceMessageType.SolidBottomReverseDotted => 23
            case SequenceMessageType.StickTopReverseDotted => 24
            case SequenceMessageType.StickBottomReverseDotted => 25
        }
    }
}
