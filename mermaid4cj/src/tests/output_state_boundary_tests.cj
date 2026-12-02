package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*

@Test
@Tag[MermaidStateOutputBoundary]
class MermaidStateOutputBoundaryTests {
    private let source = "stateDiagram-v2\nA --> B\n"
    private func count(lines: Array<String>, token: String): Int64 {
        var found: Int64 = 0
        for (line in lines) { if (line.contains(token)) { found++ } }
        return found
    }
    private func occurrences(text: String, token: String): Int64 {
        var found: Int64 = 0; var cursor: Int64 = 0
        while (cursor + token.size <= text.size) {
            if (text[cursor..cursor+token.size] == token) { found++; cursor += token.size } else { cursor++ }
        }
        return found
    }
    private func goodOptions(): MermaidRenderOptions {
        return MermaidRenderOptions(nowMillis: Some(0), timeZone: Some("UTC"))
    }
    @TestCase
    func skippedStateGrammarRepairsOnceButLegalRequestFactsRetainManualNodes() {
        let cache=MermaidRenderCache(); let renderer=MermaidRenderer(cache:cache)
        let bad=renderer.parseStateDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone")))
        let good=renderer.parseStateDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(bad.bodyParsed,false); @Expect(good.bodyParsed,true)
        let repaired=renderer.renderStateSvg(bad,options:goodOptions())
        @Expect(repaired.supported,true); @Expect(repaired.svg,renderer.renderStateSvg(good,options:goodOptions()).svg)
        @Expect(count(repaired.diagnostics,"source.time-zone"),0); @Expect(cache.stats.parseCalls,1)
        let defaultRepair=renderer.renderStateSvg(bad)
        @Expect(defaultRepair.supported,true); @Expect(defaultRepair.svg,renderer.renderStateSvg(renderer.parseStateDiagram(source)).svg)
        @Expect(count(defaultRepair.diagnostics,"source.time-zone"),0); @Expect(cache.stats.parseCalls,2)
        @Expect(bad.rebind(good.context).bodyParsed,false)
        good.diagram.nodes.add(StateNode("MANUAL_KEEP"))
        let retained=renderer.renderStateSvg(good,options:MermaidRenderOptions(nowMillis:Some(1),timeZone:Some("Asia/Shanghai")))
        @Expect(retained.supported,true); @Expect(retained.svg.contains("MANUAL_KEEP"),true)
        @Expect(renderer.renderStateSvg(good).svg.contains("MANUAL_KEEP"),true); @Expect(cache.stats.parseCalls,2)
    }
    @TestCase
    func typedStateDiagnosticsKeepCodeSeveritySpanAndFreshHostRepair() {
        let cache=MermaidRenderCache(); let renderer=MermaidRenderer(cache:cache)
        let good=renderer.parseStateDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        let bad=renderer.parseStateDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone")))
        let span=MermaidSourceSpan(1,4)
        let warning=MermaidDiagnostic("state.manual","same body message",span,MermaidDiagnosticSeverity.Warning)
        let error=MermaidDiagnostic("state.manual","same body message",span,MermaidDiagnosticSeverity.Error)
        let mixed=StateParseResult(good.diagram,context:Some(bad.context),bodyDiagnostics:[warning,error])
        let result=renderer.renderStateSvg(mixed,options:goodOptions())
        @Expect(result.supported,false); @Expect(count(result.diagnostics,"warning state.manual [bytes 1..4"),1)
        @Expect(count(result.diagnostics,"error state.manual [bytes 1..4"),1)
        @Expect(count(result.diagnostics,"source.time-zone"),0); @Expect(count(result.diagnostics,"syntax.body"),0)
        let accepted=StateParseResult(good.diagram,context:Some(bad.context),bodyDiagnostics:[warning])
        let visible=renderer.renderStateSvg(accepted,options:goodOptions())
        @Expect(visible.supported,true); @Expect(count(visible.diagnostics,"warning state.manual [bytes 1..4"),1)
        @Expect(cache.stats.parseCalls,0)
        let attempted=StateParseResult(good.diagram,context:Some(good.context),bodyDiagnostics:[error],bodyParsed:true)
        @Expect(renderer.renderStateSvg(attempted,options:goodOptions()).supported,false); @Expect(cache.stats.parseCalls,0)
    }
    @TestCase
    func rawStateCacheAndBodyScaleUseTheCurrentEffectiveContext() {
        let cache=MermaidRenderCache(); let renderer=MermaidRenderer(cache:cache)
        let scaled="stateDiagram-v2\nscale 350 width\nA --> B\n"
        let parsed=renderer.parseStateDiagram(scaled,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false); @Expect(parsed.context.config.state.useWidth,Some(350.0))
        let host=MermaidConfig(); host.state.useWidth=Some(640.0)
        let fresh=renderer.parseStateDiagram(scaled,options:MermaidParseOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC"))).context
        let rebound=parsed.rebind(fresh)
        @Expect(rebound.context.config.state.useWidth,Some(640.0))
        @Expect(match(rebound.context.declaration("state.useWidth").getOrThrow().origin){case MermaidConfigOrigin.Host=>true;case _=>false},true)
        let options=MermaidRenderOptions(config:host,nowMillis:Some(0),timeZone:Some("UTC"))
        let direct=renderer.renderStateSvg(parsed,options:options)
        let first=renderer.renderSvg(scaled,options:options); let cached=renderer.renderSvg(scaled,options:options)
        @Expect(direct.supported,true); @Expect(first.svg,direct.svg); @Expect(cached.svg,first.svg)
        @Expect(cached.diagnostics,first.diagnostics)
        let limited=MermaidConfig(); limited.maxEdges=Some(0)
        let failed=renderer.renderStateSvg(parsed,options:MermaidRenderOptions(config:limited,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(failed.supported,false); @Expect(count(failed.diagnostics,"source.max-edges"),1)
        @Expect(count(failed.diagnostics,"syntax.body"),0)
    }
    @TestCase
    func currentStateDataReportsUnpositionedManualWarningsAndErrorsWithoutInventedSpans() {
        let renderer=MermaidRenderer()
        let parsed=renderer.parseStateDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        parsed.diagram.transitions.add(StateTransition("A","Missing"))
        let warned=renderer.renderStateSvg(parsed,options:goodOptions())
        @Expect(warned.supported,true); @Expect(count(warned.diagnostics,"warning state.edge.endpoint:"),1)
        @Expect(count(warned.diagnostics,"state.edge.endpoint [bytes"),0)
        @Expect(warned.svg.contains("Missing"),false); @Expect(occurrences(warned.svg,"class=\"state-transition\""),1)
        let group=renderer.parseStateDiagram("stateDiagram-v2\nstate Group {\nA\n}\nGroup: title\nGroup: second\n",options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        let positioned=renderer.renderStateSvg(group,options:goodOptions())
        @Expect(positioned.supported,false); @Expect(count(positioned.diagnostics,"error state.group.description [bytes"),1)
        for(node in group.diagram.nodes){if(node.id=="Group"){let facts=node.facts.getOrThrow()
            facts.declarations[1].description=Some(StateDescriptionValue.Text("Changed first"))
            facts.declarations[2].description=Some(StateDescriptionValue.Text("Changed second"))
        }}
        // Rebuild the public result from the current model, excluding the obsolete source-body error.
        let manual=StateParseResult(group.diagram,context:Some(group.context.withDiagnostics([])))
        let rejected=renderer.renderStateSvg(manual,options:goodOptions())
        @Expect(rejected.supported,false); @Expect(count(rejected.diagnostics,"error state.group.description:"),1)
        @Expect(count(rejected.diagnostics,"state.group.description [bytes"),0)
        @Expect(count(rejected.diagnostics,"syntax.body"),0); @Expect(rejected.svg.contains("Mermaid rendering error"),true)
        let suppressed=renderer.renderStateSvg(manual,options:MermaidRenderOptions(errorSvg:false,nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(suppressed.supported,false); @Expect(suppressed.svg,"")
        @Expect(count(suppressed.diagnostics,"error state.group.description:"),1)
    }
    @TestCase
    func lateAuthorCollisionKeepsSyntheticAndManualTransitionTargetsDistinct() {
        let renderer=MermaidRenderer()
        let parsed=renderer.parseStateDiagram("stateDiagram-v2\n[*] --> A\nA --> [*]\n",options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        parsed.diagram.nodes.add(StateNode("root_start",label:"Late author"))
        parsed.diagram.transitions.add(StateTransition("root_start","A",label:"manual author"))
        let result=renderer.renderStateSvg(parsed,options:goodOptions())
        @Expect(result.supported,true); @Expect(mermaidTestSvgLabelText(result.svg).contains("Late author"),true)
        @Expect(occurrences(result.svg,"data-id=\"root_start\""),1)
        @Expect(occurrences(result.svg,"data-state-key=\"state-node-"),0)
        @Expect(occurrences(result.svg,"class=\"state-transition\""),3)
        @Expect(parsed.diagram.nodes[0].id,"root_start")
        let drawing=stateLegacyDrawingDiagram(parsed.diagram)
        @Expect(drawing.diagram.transitions[0].source!=drawing.diagram.transitions[2].source,true)
        @Expect(drawing.authorId(drawing.diagram.transitions[0].source),None<String>)
        @Expect(drawing.authorId(drawing.diagram.transitions[2].source),Some("root_start"))
        let authored="stateDiagram-v2\n[*] --> A\nA --> [*]\nroot_start: Late author\nroot_start --> A: manual author\n"
        let fresh=renderer.parseStateDiagram(authored,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        let direct=renderer.renderStateSvg(fresh,options:goodOptions())
        let raw=renderer.renderSvg(authored,options:goodOptions()); let cached=renderer.renderSvg(authored,options:goodOptions())
        @Expect(direct.supported,true); @Expect(raw.svg,direct.svg); @Expect(cached.svg,direct.svg)
        @Expect(occurrences(raw.svg,"data-id=\"root_start\""),1)
        @Expect(occurrences(raw.svg,"data-state-key=\"state-node-"),0)
        @Expect(occurrences(raw.svg,"class=\"state-transition\""),3)
    }
}
