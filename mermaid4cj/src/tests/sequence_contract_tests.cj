package mermaid4cj.tests

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
@Tag[SequenceSemanticContract]
class SequenceSemanticContractTests {
    @TestCase
    func preservesMixedDiagnosticChannelsAndMetadataWithFreshHost() {
        let source = "sequenceDiagram\nA->>B: hi\n"
        let oldContext = mermaidBodyContext(source).withMetadata(
            MermaidMetadata(title: Some("Body title"), accTitle: Some("Body accessibility"),
                accDescription: Some("Body description")))
        let warning = MermaidDiagnostic("sequence.warning", "body warning", MermaidSourceSpan(16, 17),
            MermaidDiagnosticSeverity.Warning)
        let parsed = SequenceParseResult(SequenceDiagram(source), diagnostics: ["Line 2: legacy error"],
            context: Some(oldContext), bodyDiagnostics: [warning])
        @Expect(parsed.structuredDiagnostics.size, 2)
        @Expect(parsed.diagnostics.size, 1)
        @Expect(parsed.hasErrors(), true)
        let host = MermaidConfig();
        host.sequence.showSequenceNumbers = Some(true)
        let fresh = MermaidSourcePreprocessor().prepare(source,
            options: MermaidParseOptions(config: host, nowMillis: Some(9), timeZone: Some("UTC")))
        let rebound = parsed.rebind(fresh)
        @Expect(rebound.context.config.sequence.showSequenceNumbers.getOrThrow(), true)
        @Expect(rebound.context.nowMillis, 9)
        @Expect(rebound.context.metadata.accTitle.getOrThrow(), "Body accessibility")
        @Expect(rebound.structuredDiagnostics.size, 2)
    }

    @TestCase
    func neverDeduplicatesWarningAgainstErrorAtTheSameLocation() {
        let span = MermaidSourceSpan(0, 1)
        let warning = MermaidDiagnostic("sequence.same", "same message", span, MermaidDiagnosticSeverity.Warning)
        let error = MermaidDiagnostic("sequence.same", "same message", span, MermaidDiagnosticSeverity.Error)
        let prepared = mermaidBodyContext("sequenceDiagram").withDiagnostics([warning])
        let parsed = SequenceParseResult(SequenceDiagram("sequenceDiagram"), context: Some(prepared),
            bodyDiagnostics: [error, error])
        @Expect(parsed.context.diagnostics.size, 2)
        @Expect(parsed.structuredDiagnostics.size, 2)
        @Expect(parsed.hasErrors(), true)
        @Expect(parsed.diagnostics.size, 1)
    }

    @TestCase
    func keepsCanonicalMutableEventsAndExplicitlyUnavailableLegacyNumbering() {
        let zeroEvents = ArrayList<SequenceEvent>()
        zeroEvents.add(
            SequenceEvent(SequenceEventKind.Autonumber,
                numbering: Some(SequenceNumberingDirective(true, start: Some(5.0), step: Some(2.0)))))
        zeroEvents.add(
            SequenceEvent(SequenceEventKind.Autonumber,
                numbering: Some(SequenceNumberingDirective(true, start: Some(0.0), step: Some(0.0)))))
        let zero = SequenceDiagram("sequenceDiagram", events: zeroEvents)
        @Expect(zero.autonumberStart, 500)
        @Expect(zero.autonumberStep, 200)
        let events = ArrayList<SequenceEvent>()
        let messages = ArrayList<SequenceMessage>()
        messages.add(SequenceMessage("A", "B", "large", numbering: Some(SequenceNumberingState(1.0e18, true))))
        events.add(
            SequenceEvent(SequenceEventKind.Autonumber,
                numbering: Some(SequenceNumberingDirective(true, start: Some(1.0e18), step: Some(1.0)))))
        events.add(SequenceEvent(SequenceEventKind.Message, messageIndex: 0))
        let diagram = SequenceDiagram("sequenceDiagram", autonumber: true, autonumberStart: 1010, autonumberStep: 1,
            events: events, messages: messages)
        @Expect(diagram.messages[0].number.getOrThrow(), 1.0e18)
        @Expect(diagram.legacyAutonumberStart.isNone(), true)
        @Expect(diagram.legacyAutonumberStep.isNone(), true)
        var explicitFailure = false
        try {
            let invalid = diagram.autonumberStart
        } catch (error: IllegalStateException) {
            explicitFailure = error.message.contains("Int64 hundredths")
        }
        @Expect(explicitFailure, true)
        let rebound = diagram.withSource("sequenceDiagram\nA->>B: large\n")
        @Expect(rebound.legacyNumbering.isNone(), true)
        events.remove(at: 1);
        events.remove(at: 0);
        messages.remove(at: 0)
        @Expect(diagram.events.size, 0)
        @Expect(rebound.events.size, 0)
        @Expect(diagram.autonumberStart, 1010)
        @Expect(rebound.autonumberStep, 1)
        rebound.events.add(SequenceEvent(SequenceEventKind.Activate, actor: "A"))
        @Expect(diagram.events.size, 1)
    }
}
