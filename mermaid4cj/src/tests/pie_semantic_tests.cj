package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.parser.PieParser

@Test
@Tag[PieFullSemantics]
class PieFullSemanticTests {
    @TestCase
    func preservesQuotedPunctuationAndMultilineLabelWithOriginalUtf8Spans() {
        let source = "\u{feff}pie\r\n\"HTTP:200\":3\r\n\"100%% complete\":7\r\n\"字😀\r\nnext\":1\r\n"
        let result = PieParser().parse(source)
        @Expect(result.hasErrors(), false); @Expect(result.diagram.slices.size, 3)
        @Expect(result.diagram.slices[0].label, "HTTP:200")
        @Expect(result.diagram.slices[1].label, "100%% complete")
        @Expect(result.diagram.slices[2].label, "字😀\nnext")
        let label = result.diagram.slices[2].labelSpan.getOrThrow()
        @Expect(source[label.startByte..label.endByte], "\"字😀\r\nnext\"")
        let value = result.diagram.slices[0].valueSpan.getOrThrow()
        @Expect(source[value.startByte..value.endByte], "3")
    }

    @TestCase
    func keepsFirstDuplicateZeroAndChecksDomainBeforeIgnoringDuplicate() {
        let result = PieParser().parse("pie showData\n\"Zero\":0\n\"A\":2\n\"Zero\":9\n\"A\":4\n\"B\":0\n")
        @Expect(result.hasErrors(), false); @Expect(result.diagram.showData, true)
        @Expect(result.diagram.slices.size, 3)
        @Expect(result.diagram.slices[0].label, "Zero"); @Expect(result.diagram.slices[0].value, 0.0)
        @Expect(result.diagram.slices[1].label, "A"); @Expect(result.diagram.slices[1].value, 2.0)
        @Expect(result.diagram.slices[2].label, "B"); @Expect(result.diagram.slices[2].value, 0.0)
        let invalid = PieParser().parse("pie\n\"A\":1\n\"A\":-1\n")
        @Expect(invalid.hasErrors(), true)
        @Expect(invalid.structuredDiagnostics[0].code, "pie.value.negative")
        let span = invalid.structuredDiagnostics[0].span
        @Expect(invalid.context.original[span.startByte..span.endByte], "-1")
    }

    @TestCase
    func matchesNumericGrammarAndPreservesNonFiniteDbFactWithWarning() {
        let result = PieParser().parse("pie\n\"A\":0.123456789012345\n\"B\":001.2000\n")
        @Expect(result.hasErrors(), false); @Expect(result.diagram.slices[0].value, 0.123456789012345)
        @Expect(result.diagram.slices[1].value, 1.2)
        for (number in ["001", ".5", "1.", "1e3", "NaN"]) {
            @Expect(PieParser().parse("pie\n\"A\":" + number + "\n").hasErrors(), true)
        }
        let huge = "9999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999"
        let overflow = PieParser().parse("pie\n\"Huge\":" + huge + "\n")
        @Expect(overflow.hasErrors(), false); @Expect(overflow.diagram.slices[0].value.isInf(), true)
        @Expect(overflow.structuredDiagnostics.size, 1)
        @Expect(overflow.structuredDiagnostics[0].code, "pie.value.non-finite")
        @Expect(match(overflow.structuredDiagnostics[0].severity) { case MermaidDiagnosticSeverity.Warning => true; case _ => false }, true)
    }

    @TestCase
    func appliesFinalTruthyLangiumMetadataWithoutCreatingAccessibilitySlices() {
        let source = "---\ntitle: Front\n---\npie\ntitle Earlier body\ntitle\naccTitle:123\naccDescr {\n  a\t\t b\n\n  c   d\n}\n\"A\":1\n"
        let result = PieParser().parse(source)
        @Expect(result.hasErrors(), false); @Expect(result.diagram.slices.size, 1)
        @Expect(result.context.metadata.title.getOrThrow(), "Front")
        @Expect(result.diagram.title.getOrThrow(), "Front")
        @Expect(result.context.metadata.accTitle.getOrThrow(), "123")
        @Expect(result.context.metadata.accDescription.getOrThrow(), "a b\nc d")
        @Expect(result.context.metadata.accTitleSpan.isSome(), true)
        let empty = PieParser().parse("pie\naccTitle: Earlier\naccTitle:\naccDescr: Earlier\naccDescr:\n\"A\":1\n")
        @Expect(empty.hasErrors(), false); @Expect(empty.context.metadata.accTitle.isNone(), true)
        @Expect(empty.context.metadata.accDescription.isNone(), true)
    }

    @TestCase
    func composesSharedConfigAndKeepsLiteralTypedValuesForOutput() {
        let host = MermaidConfig(); host.pie.textPosition = Some(0.2); host.pie.legendPosition = Some("left")
        let source = "---\nconfig: {pie: {donutHole: 0.5, textPosition: 0.6}}\n---\n%%{init: {pie: {textPosition: 0.8}}}%%\npie\n\"A\":1\n"
        let result = PieParser().parse(source, options: MermaidParseOptions(config: host))
        @Expect(result.hasErrors(), false)
        @Expect(result.context.config.pie.textPosition.getOrThrow(), 0.8)
        @Expect(result.context.config.pie.donutHole.getOrThrow(), 0.5)
        @Expect(result.context.config.pie.legendPosition.getOrThrow(), "left")
        @Expect(result.diagram.slices.size, 1)
        @Expect(host.pie.textPosition.getOrThrow(), 0.2)
        @Expect(PieParser().parse("pie\n").context.config.pie.donutHole.getOrThrow(), 0.0)
    }

    @TestCase
    func sourceErrorsStopParsingWhileOrdinaryWarningsPreserveValidBody() {
        let config = MermaidConfig(); config.maxTextSize = Some(1.0)
        let result = PieParser().parse("pie\nUnquoted:-1\n", options: MermaidParseOptions(config: config))
        @Expect(result.hasErrors(), true); @Expect(result.diagram.slices.size, 0)
        @Expect(result.structuredDiagnostics.size, 1)
        @Expect(result.structuredDiagnostics[0].code, "source.max-text-size")
        let valid = PieParser().parse("---\nconfig: {pie: {legendPosition: bad}}\n---\npie\n\"A\":1\n")
        @Expect(valid.hasErrors(), false); @Expect(valid.diagram.slices.size, 1)
        @Expect(valid.structuredDiagnostics.isEmpty(), false)
    }

    @TestCase
    func rebindsOneMutableSliceContainerAndPreservesMixedDiagnosticSeverities() {
        let span = MermaidSourceSpan(0, 1)
        let warning = MermaidDiagnostic("pie.control", "same message", span, MermaidDiagnosticSeverity.Warning)
        let error = MermaidDiagnostic("pie.control", "same message", span, MermaidDiagnosticSeverity.Error)
        let initial = PieParser().parse("pie\n\"A\":1\n")
        let result = PieParseResult(initial.diagram, diagnostics: ["legacy message"], context: Some(initial.context), bodyDiagnostics: [warning, error])
        @Expect(result.hasErrors(), true); @Expect(result.structuredDiagnostics.size, 3)
        let bound = result.rebind(initial.context)
        @Expect(bound.structuredDiagnostics.size, 3)
        bound.diagram.slices.add(PieSlice("B", 2.0))
        @Expect(initial.diagram.slices.size, 2)
        @Expect(bound.diagram.slices[1].span.isNone(), true)
    }
}
