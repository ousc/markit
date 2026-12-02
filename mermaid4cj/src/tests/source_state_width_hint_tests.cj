package mermaid4cj.tests

import std.collection.HashMap
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
@Tag[SourceConfigStateWidthHint]
class SourceStateWidthHintTests {
    @TestCase
    func bodyFallbackPreservesOriginalContextAndHasExactPositionedOrigin() {
        let source="stateDiagram-v2\nscale 350 width\nA --> B\n"
        let base=MermaidSourcePreprocessor().prepare(source)
        let start=source.indexOf("350").getOrThrow();let span=MermaidSourceSpan(start,start+3)
        let hinted=base.withStateWidthHint(350.0,span)
        @Expect(base.config.state.useWidth.isNone())
        @Expect(hinted.config.state.useWidth.getOrThrow()==350.0)
        @Expect(hinted.original==base.original)
        @Expect(hinted.body==base.body)
        @Expect(hinted.isExplicit("state.useWidth"))
        let origin=hinted.declaration("state.useWidth").getOrThrow()
        @Expect(match(origin.origin){case MermaidConfigOrigin.Body=>true;case _=>false})
        @Expect(origin.span.getOrThrow().startByte==start)
        @Expect(hinted.original[origin.span.getOrThrow().startByte..origin.span.getOrThrow().endByte]=="350")
        let escaped=hinted.config;escaped.state.useWidth=Some(900.0)
        @Expect(hinted.config.state.useWidth.getOrThrow()==350.0)
    }
    @TestCase
    func acceptedHostFrontmatterAndInitWidthsWinOverBodyHint() {
        let host=MermaidConfig();host.state.useWidth=Some(640.0)
        let parser=MermaidSourcePreprocessor();let span=MermaidSourceSpan(0,0)
        let hostContext=parser.prepare("stateDiagram-v2\nA\n",options:MermaidParseOptions(config:host))
        @Expect(hostContext.withStateWidthHint(350.0,span).config.state.useWidth.getOrThrow()==640.0)
        let front=parser.prepare("---\nconfig: {state: {useWidth: 450}}\n---\nstateDiagram-v2\nA\n")
        @Expect(front.withStateWidthHint(350.0,span).config.state.useWidth.getOrThrow()==450.0)
        let initialized=parser.prepare("%%{init: {\"state\": {\"useWidth\": 550}}}%%\nstateDiagram-v2\nA\n")
        @Expect(initialized.withStateWidthHint(350.0,span).config.state.useWidth.getOrThrow()==550.0)
    }
    @TestCase
    func invalidExplicitDoesNotBlockHintAndFreshRebindRetainsHostDiagnostics() {
        let parser=MermaidSourcePreprocessor();let span=MermaidSourceSpan(0,0)
        let invalid=parser.prepare("%%{init: {\"state\": {\"useWidth\": false}}}%%\nstateDiagram-v2\nA\n")
        @Expect(!invalid.isExplicit("state.useWidth"))
        let hinted=invalid.withStateWidthHint(350.0,span)
        @Expect(hinted.config.state.useWidth.getOrThrow()==350.0)
        @Expect(hinted.diagnostics.size==invalid.diagnostics.size)
        @Expect(hinted.diagnostics.size>0)
        let host=MermaidConfig();host.state.useWidth=Some(700.0)
        let fresh=parser.prepare(invalid.original,options:MermaidParseOptions(config:host))
        let rebound=fresh.withStateWidthHint(350.0,span)
        @Expect(rebound.config.state.useWidth.getOrThrow()==700.0)
        @Expect(match(rebound.declaration("state.useWidth").getOrThrow().origin){case MermaidConfigOrigin.Host=>true;case _=>false})
        @Expect(rebound.diagnostics.size==fresh.diagnostics.size)
    }
    @TestCase
    func lastBodyHintReplacesOnlyBodyAndNonpositiveUsesExistingNaturalContract() {
        let base=MermaidSourcePreprocessor().prepare("stateDiagram-v2\nA\n")
        let span=MermaidSourceSpan(0,0)
        let updated=base.withStateWidthHint(350.0,span).withStateWidthHint(600.0,span)
        @Expect(updated.config.state.useWidth.getOrThrow()==600.0)
        @Expect(base.withStateWidthHint(0.0,span).config.state.useWidth.getOrThrow()==0.0)
        @Expect(base.withStateWidthHint(-1.0,span).config.state.useWidth.getOrThrow()==-1.0)
        @Expect(base.withStateWidthHint(Float64.Inf,span).config.state.useWidth.isNone())
        @Expect(base.withStateWidthHint(Float64.NaN,span).config.state.useWidth.isNone())
    }
    @TestCase
    func rawTypedContextWidthWithoutDeclarationIsPreservedWithoutInventedOrigin() {
        let source="stateDiagram-v2\nA\n";let typed=MermaidConfig();typed.state.useWidth=Some(640.0)
        let raw=MermaidSourceContext(source,source,[MermaidSourceSegment(0,source.size,0,source.size)],
            typed,MermaidMetadata(),[],0,"UTC")
        let rebound=raw.withStateWidthHint(350.0,MermaidSourceSpan(0,0))
        @Expect(rebound.config.state.useWidth.getOrThrow()==640.0)
        @Expect(rebound.declaration("state.useWidth").isNone())
        let invalid=MermaidConfig();invalid.state.useWidth=Some(Float64.Inf)
        let invalidRaw=MermaidSourceContext(source,source,[MermaidSourceSegment(0,source.size,0,source.size)],
            invalid,MermaidMetadata(),[],0,"UTC")
        @Expect(invalidRaw.withStateWidthHint(350.0,MermaidSourceSpan(0,0)).config.state.useWidth.getOrThrow()==350.0)
        let origins=HashMap<String,MermaidConfigDeclaration>()
        origins["state.useWidth"]=MermaidConfigDeclaration(MermaidConfigOrigin.Host,"state.useWidth")
        let invalidWithOrigin=MermaidSourceContext(source,source,[MermaidSourceSegment(0,source.size,0,source.size)],
            invalid,MermaidMetadata(),[],0,"UTC",configDeclarations:origins)
        @Expect(invalidWithOrigin.withStateWidthHint(350.0,MermaidSourceSpan(0,0)).config.state.useWidth.getOrThrow()==350.0)
    }

}
