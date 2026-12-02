package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*

private class StateBudgetThrowingMeter <: MermaidTextMeasurer {
    public func measureText(_: String): Float64 { throw IllegalStateException("Host text measurement failed") }
    public func countLines(_: String): Int64 { return 1 }
}

@Test
@Tag[MermaidStateCurrentBudget]
class MermaidStateCurrentBudgetTests {
    private func count(messages:Array<String>, token:String):Int64 {
        var n:Int64=0
        for(message in messages){if(message.contains(token)){n++}}
        return n
    }
    private func zero():MermaidConfig { let host=MermaidConfig();host.maxEdges=Some(0);return host }
    @TestCase
    func noteEdgesUseTheSameActualBudgetForSourceDirectRawCacheAndHtml() {
        let renderer=MermaidRenderer();let host=zero()
        let source="stateDiagram-v2\nA\nnote right of A: Body\n"
        let parseOptions=MermaidParseOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC"))
        let options=MermaidRenderOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC"))
        let parsed=renderer.parseStateDiagram(source,options:parseOptions)
        @Expect(parsed.diagram.transitions.size,0);@Expect(parsed.diagram.data(parsed.context).edges.size,1)
        @Expect(parsed.hasErrors(),true)
        var positioned:Int64=0
        for(message in parsed.structuredDiagnostics){if(message.code=="source.max-edges"){
            @Expect(message.span.startByte,18);@Expect(message.span.endByte,39);@Expect(source[message.span.startByte..message.span.endByte],"note right of A: Body");positioned++
        }}
        @Expect(positioned,1)
        for(result in [renderer.renderStateSvg(parsed,options:options),renderer.renderSvg(source,options:options),renderer.renderSvg(source,options:options)]){
            @Expect(result.supported,false);@Expect(count(result.diagnostics,"source.max-edges"),1)
            @Expect(count(result.diagnostics,"Graph contains 1 edges; host maximum is 0"),1)
        }
        let html=renderer.renderMarkitHtml(source,options:MermaidHtmlOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(html.supported,false);@Expect(count(html.diagnostics,"source.max-edges"),1)
    }
    @TestCase
    func missingManualEndpointDoesNotConsumeBudgetOrReparseAndKeepsUnknownOriginWarning() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache);let host=zero()
        let parsed=renderer.parseStateDiagram("stateDiagram-v2\nA\n",options:MermaidParseOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false);parsed.diagram.transitions.add(StateTransition("A","Missing"))
        @Expect(parsed.diagram.transitions.size,1);@Expect(parsed.diagram.data(parsed.context).edges.size,0)
        let result=renderer.renderStateSvg(parsed,options:MermaidRenderOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(result.supported,true);@Expect(cache.stats.parseCalls,0)
        @Expect(count(result.diagnostics,"source.max-edges"),0)
        @Expect(count(result.diagnostics,"warning state.edge.endpoint:"),1)
        @Expect(count(result.diagnostics,"state.edge.endpoint [bytes"),0)
    }
    @TestCase
    func deletingAnOverBudgetParsedTransitionDropsTheOldBudgetExactlyOnce() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache);let host=zero()
        let parsed=renderer.parseStateDiagram("stateDiagram-v2\nA --> B\n",options:MermaidParseOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),true);parsed.diagram.transitions.clear()
        let result=renderer.renderStateSvg(parsed,options:MermaidRenderOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(result.supported,true);@Expect(cache.stats.parseCalls,0)
        @Expect(count(result.diagnostics,"source.max-edges"),0)
    }
    @TestCase
    func manualActualEdgeBudgetHasNoInventedOriginalSpan() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache);let host=zero()
        let parsed=renderer.parseStateDiagram("stateDiagram-v2\nA\nB\n",options:MermaidParseOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false);parsed.diagram.transitions.add(StateTransition("A","B"))
        @Expect(parsed.diagram.data(parsed.context).edges.size,1)
        let result=renderer.renderStateSvg(parsed,options:MermaidRenderOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(result.supported,false);@Expect(cache.stats.parseCalls,0)
        @Expect(count(result.diagnostics,"error source.max-edges:"),1)
        @Expect(count(result.diagnostics,"source.max-edges [bytes"),0)
        @Expect(count(result.diagnostics,"state.edge.endpoint"),0)
    }
    @TestCase
    func hostMeasurementExceptionHasNoBodySpanAndLaterDiagramsStillRender() {
        let renderer=MermaidRenderer();let source="flowchart LR\nA[Host text] --> B\n"
        let failed=renderer.renderSvg(source,options:MermaidRenderOptions(textMeasurer:StateBudgetThrowingMeter()))
        @Expect(failed.supported,false);@Expect(count(failed.diagnostics,"error render.exception:"),1)
        @Expect(count(failed.diagnostics,"[bytes"),0);@Expect(count(failed.diagnostics,"line 1"),0)
        @Expect(failed.svg.contains("mermaid4cj-error"),true)
        let suppressed=renderer.renderSvg(source,options:MermaidRenderOptions(textMeasurer:StateBudgetThrowingMeter(),errorSvg:false))
        @Expect(suppressed.supported,false);@Expect(suppressed.svg.isEmpty(),true)
        @Expect(count(suppressed.diagnostics,"error render.exception:"),1)
        @Expect(renderer.renderSvg("flowchart LR\nHealthy --> Next\n").supported,true)
    }
}
