package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
class MermaidFontLayerTests {
    @TestCase
    func rawFontStringsAndOriginsRemainMetadataUntilPhysicalUse() {
        let source="---\nconfig: {fontFamily: Courier New}\n---\n%%{init:{\"fontFamily\":\"Arial,\"}}%%\nflowchart LR\nA-->B"
        let context=MermaidSourcePreprocessor().prepare(source)
        @Expect(context.config.fontFamily.getOrThrow(),"Arial,")
        let declaration=context.declaration("fontFamily").getOrThrow()
        @Expect(source[declaration.span.getOrThrow().startByte..declaration.span.getOrThrow().endByte],"\"Arial,\"")
        @Expect(context.config.themeVariables.isNone(),true)
        @Expect(context.diagnostics.size,0)
        let physical=mermaidThemeRoot(MermaidRenderOptions().withSourceContext(context),DiagramKind.Flowchart)
        @Expect(physical.font.family,"Arial")
        @Expect(physical.diagnostics.size,1)
        @Expect(physical.diagnostics[0].code,"style.font-family")
        let span=physical.diagnostics[0].span
        @Expect(source[span.startByte..span.endByte],"\"Arial,\"")
    }
    @TestCase
    func hostFontFactsStayRawAndPhysicalWarningsHaveNoInventedSourceSpan() {
        let host=MermaidConfig();host.fontFamily="Arial;display:none"
        let context=MermaidSourcePreprocessor().prepare("flowchart LR\nA-->B",options:MermaidParseOptions(config:host))
        @Expect(context.config.fontFamily.getOrThrow(),"Arial;display:none")
        @Expect(context.declaration("fontFamily").getOrThrow().span.isNone(),true)
        @Expect(context.formattedDiagnostics([]).size,0)
        let options=MermaidRenderOptions(config:host).withSourceContext(context)
        let input=mermaidTextPresentation(options,DiagramKind.State,MermaidTextRole.Node,options.tokens)
        @Expect(input.rootProperties["font-family"],"Arial;display:none")
        @Expect(input.rootDeclarationFacts["font-family"][0].declaredPath,"fontFamily")
        let physical=mermaidThemeRoot(options,DiagramKind.State)
        @Expect(physical.font.family,"Arial")
        @Expect(physical.diagnostics.size,0)
        @Expect(physical.unpositionedWarnings.size,1)
        @Expect(physical.unpositionedWarnings[0].contains("[bytes"),false)
        @Expect(physical.properties["font-family"].contains("display"),false)
        @Expect(host.fontFamily.getOrThrow(),"Arial;display:none")
    }
}
