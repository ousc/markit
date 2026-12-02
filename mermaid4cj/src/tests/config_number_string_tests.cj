package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.parser.FlowchartParser
@Test
@Tag[MermaidSourceConfig]
class MermaidNumberStringConsumerTests {
    @TestCase
    func frontmatterNumbersAndTruthyCollectionsMatch24ActualJsRows() {
        let expectations: Array<(String, ?String)> = [
            ("0", None<String>),
            ("-0", None<String>),
            ("0.0", None<String>),
            ("-0.0", None<String>),
            ("0e0", None<String>),
            (".nan", None<String>),
            ("1e3", Some("1000")),
            (".inf", Some("Infinity")),
            ("-.inf", Some("-Infinity")),
            ("1.0000000000000001", Some("1")),
            ("1.2345678901234567", Some("1.2345678901234567")),
            ("1e21", Some("1e+21")),
            ("1e-7", Some("1e-7")),
            ("1e-6", Some("0.000001")),
            ("0x10", Some("16")),
            ("false", None<String>),
            ("true", Some("true")),
            ("null", None<String>),
            ("[]", Some("")),
            ("[null]", Some("")),
            ("[0,false]", Some("0,false")),
            ("{}", Some("[object Object]")),
            ("\"\"", None<String>),
            ("\"0\"", Some("0"))
        ]
        for ((raw, expected) in expectations) {
            let source = "---\ntitle: " + raw + "\n---\nflowchart LR\nA-->B"
            let parsed = FlowchartParser().parse(source)
            @Expect(parsed.hasErrors(), false)
            @Expect(parsed.context.original, source)
            @Expect(parsed.context.metadata.title, expected)
        }
    }
    @TestCase
    func formattingDoesNotChangeNumericConfigOrOriginalScalarSpan() {
        let source = "---\ntitle: 1e3\nconfig: {fontSize: 0.12345678901234568}\n---\nflowchart LR\nA-->B"
        let parsed = FlowchartParser().parse(source)
        @Expect(parsed.hasErrors(), false)
        @Expect(parsed.context.metadata.title.getOrThrow(), "1000")
        @Expect(parsed.context.config.fontSize.getOrThrow().toBits(), 0.12345678901234568.toBits())
        let position = parsed.context.metadata.titleSpan.getOrThrow()
        @Expect(source[position.startByte..position.endByte], "1e3")
        @Expect(parsed.diagram.nodes[0].id, "A")
    }
}
