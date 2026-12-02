package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.parser.SequenceParser

@Test
@Tag[SequenceTitleContribution]
class SequenceTitleContributionTests {
    @TestCase
    func bodyTitleContributesToPreparedMetadataWithoutReparsing() {
        let source = "\u{FEFF}---\r\ntitle: Front A\r\n---\r\nsequenceDiagram\r\n  title Body 😀\r\nA->>B: keep\r\n"
        let parsed = SequenceParser().parse(source)
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.title.getOrThrow(), "Body 😀")
        @Expect(parsed.context.metadata.title.getOrThrow(), "Body 😀")
        let first = source.indexOf("title Body 😀").getOrThrow()
        @Expect(parsed.context.metadata.titleSpan.getOrThrow().startByte, first)
        @Expect(parsed.context.metadata.titleSpan.getOrThrow().endByte, first + "title Body 😀".size)
        @Expect(parsed.context.original, source)
        @Expect(parsed.diagram.messages.size, 1)
    }
    @TestCase
    func repeatedBodyTitleRetainsTheLastActualSourceDeclaration() {
        let source = "sequenceDiagram\ntitle First\n  title: Last\nA->>B: unchanged\n"
        let parsed = SequenceParser().parse(source)
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.diagram.title.getOrThrow(), "Last")
        @Expect(parsed.context.metadata.title.getOrThrow(), "Last")
        let first = source.indexOf("title: Last").getOrThrow()
        @Expect(parsed.context.metadata.titleSpan.getOrThrow().startByte, first)
        @Expect(parsed.context.metadata.titleSpan.getOrThrow().endByte, first + "title: Last".size)
        @Expect(parsed.diagram.messages[0].text, "unchanged")
    }
}
