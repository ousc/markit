package mermaid4cj.tests
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*

@Test
@Tag[MermaidMindmapOutputBoundary]
class MermaidMindmapOutputBoundaryTests {
    private func count(lines: Array<String>, token: String): Int64 {
        var result: Int64 = 0
        for (line in lines) { if (line.contains(token)) { result++ } }
        return result
    }
    private let source = "mindmap\n  root\n    child\n"
    @TestCase
    func skippedMindmapGrammarRepairsWithExplicitAndFreshDefaultFacts() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let bad=renderer.parseMindmap(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone")))
        @Expect(bad.bodyParsed,false)
        let utc=MermaidRenderOptions(nowMillis:Some(0),timeZone:Some("UTC"))
        let first=renderer.renderMindmapSvg(bad,options:utc)
        let fresh=renderer.renderMindmapSvg(renderer.parseMindmap(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC"))),options:utc)
        @Expect(first.supported,true);@Expect(first.svg,fresh.svg);@Expect(first.svg.contains("child"),true)
        @Expect(count(first.diagnostics,"source.time-zone"),0);@Expect(cache.stats.parseCalls,1)
        let defaultResult=renderer.renderMindmapSvg(bad)
        @Expect(defaultResult.supported,true);@Expect(defaultResult.svg,renderer.renderMindmapSvg(renderer.parseMindmap(source)).svg)
        @Expect(count(defaultResult.diagnostics,"source.time-zone"),0);@Expect(cache.stats.parseCalls,2)
        @Expect(bad.rebind(freshContext()).bodyParsed,false)
    }
    private func freshContext(): MermaidSourceContext {
        return MermaidRenderer().parseMindmap(source,options:MermaidParseOptions(timeZone:Some("UTC"))).context
    }
    @TestCase
    func semanticWidthAndPaddingReparseButClockZoneAndSameEffectiveValuesKeepManualNodes() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let parsed=renderer.parseMindmap(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        parsed.diagram.nodes[0].width=777.0
        parsed.diagram.nodes.add(MindmapNode("MANUAL_KEEP","MANUAL_KEEP",1,0))
        let keep=renderer.renderMindmapSvg(parsed,options:MermaidRenderOptions(timeZone:Some("UTC")))
        @Expect(keep.supported,true);@Expect(keep.svg.contains("MANUAL_KEEP"),true);@Expect(cache.stats.parseCalls,0)
        @Expect(renderer.renderMindmapSvg(parsed,options:MermaidRenderOptions(nowMillis:Some(1),timeZone:Some("Asia/Shanghai"))).svg.contains("MANUAL_KEEP"),true)
        @Expect(cache.stats.parseCalls,0);@Expect(parsed.diagram.nodes[0].width,777.0)
        let defaults=MermaidConfig();defaults.mindmap.padding=Some(10.0);defaults.mindmap.maxNodeWidth=Some(200.0)
        let same=renderer.renderMindmapSvg(parsed,options:MermaidRenderOptions(config:defaults,timeZone:Some("UTC"),nowMillis:Some(2)))
        @Expect(same.supported,true);@Expect(same.svg.contains("MANUAL_KEEP"),true)
        @Expect(parsed.diagram.nodes[0].width,777.0);@Expect(cache.stats.parseCalls,0)
        let padding=MermaidConfig();padding.mindmap.padding=Some(15.0)
        let padOptions=MermaidRenderOptions(config:padding,timeZone:Some("UTC"),nowMillis:Some(0))
        let changed=renderer.renderMindmapSvg(parsed,options:padOptions)
        @Expect(changed.supported,true);@Expect(changed.svg.contains("MANUAL_KEEP"),false);@Expect(cache.stats.parseCalls,1)
        let padFresh=renderer.parseMindmap(source,options:MermaidParseOptions(config:padding,timeZone:Some("UTC"),nowMillis:Some(0)))
        @Expect(changed.svg,renderer.renderMindmapSvg(padFresh,options:padOptions).svg)
        let width=MermaidConfig();width.mindmap.maxNodeWidth=Some(260.0)
        let wide=renderer.renderMindmapSvg(parsed,options:MermaidRenderOptions(config:width,timeZone:Some("UTC"),nowMillis:Some(0)))
        @Expect(wide.supported,true);@Expect(wide.svg.contains("MANUAL_KEEP"),false);@Expect(cache.stats.parseCalls,2)
        let wideFresh=renderer.parseMindmap(source,options:MermaidParseOptions(config:width,timeZone:Some("UTC"),nowMillis:Some(0)))
        @Expect(wideFresh.diagram.nodes[0].width,260.0)
        let front="---\nconfig:\n  mindmap:\n    maxNodeWidth: 180\n    padding: 12\n---\n"+source
        let authored=renderer.parseMindmap(front,options:MermaidParseOptions(timeZone:Some("UTC"),nowMillis:Some(0)))
        authored.diagram.nodes.add(MindmapNode("SOURCE_KEEP","SOURCE_KEEP",1,0))
        @Expect(renderer.renderMindmapSvg(authored,options:MermaidRenderOptions(config:width,timeZone:Some("UTC"),nowMillis:Some(2))).svg.contains("SOURCE_KEEP"),true)
        @Expect(cache.stats.parseCalls,2)
    }
    @TestCase
    func typedBodyDiagnosticsAndManualForestEdgesUseFreshContextOnce() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let parsed=renderer.parseMindmap(source,options:MermaidParseOptions(timeZone:Some("UTC"),nowMillis:Some(0)))
        let bad=renderer.parseMindmap(source,options:MermaidParseOptions(timeZone:Some("NoSuch/Zone"),nowMillis:Some(0)))
        let span=MermaidSourceSpan(1,4)
        let warning=MermaidDiagnostic("mindmap.manual","same body message",span,MermaidDiagnosticSeverity.Warning)
        let error=MermaidDiagnostic("mindmap.manual","same body message",span,MermaidDiagnosticSeverity.Error)
        let mixed=MindmapParseResult(parsed.diagram,context:Some(bad.context),bodyDiagnostics:[warning,error])
        let result=renderer.renderMindmapSvg(mixed,options:MermaidRenderOptions(timeZone:Some("UTC"),nowMillis:Some(0)))
        @Expect(result.supported,false);@Expect(count(result.diagnostics,"warning mindmap.manual [bytes 1..4"),1)
        @Expect(count(result.diagnostics,"error mindmap.manual [bytes 1..4"),1);@Expect(count(result.diagnostics,"syntax.body"),0)
        @Expect(count(result.diagnostics,"source.time-zone"),0);@Expect(cache.stats.parseCalls,0)
        let accepted=MindmapParseResult(parsed.diagram,context:Some(bad.context),bodyDiagnostics:[warning])
        let visible=renderer.renderMindmapSvg(accepted,options:MermaidRenderOptions(timeZone:Some("UTC"),nowMillis:Some(0)))
        @Expect(visible.supported,true);@Expect(count(visible.diagnostics,"warning mindmap.manual [bytes 1..4"),1)
        let nodes=ArrayList<MindmapNode>();nodes.add(MindmapNode("ROOT_A","ROOT_A",0,-1));nodes.add(MindmapNode("ROOT_B","ROOT_B",0,-1))
        let config=MermaidConfig();config.maxEdges=Some(0)
        let singleRoot="mindmap\n  root\n"
        let limitedContext=renderer.parseMindmap(singleRoot,options:MermaidParseOptions(config:config,timeZone:Some("UTC"),nowMillis:Some(0))).context
        let forest=MindmapParseResult(MindmapDiagram(singleRoot,nodes:nodes),context:Some(limitedContext))
        // Forest edge-count rebinding is supported; legacy forest geometry is not claimed here.
        let rebound=forest.rebind(limitedContext)
        @Expect(forest.diagram.edgeCount,0);@Expect(rebound.context.hasErrors(),false)
        @Expect(count(rebound.context.formattedDiagnostics([]),"source.max-edges"),0)
        @Expect(cache.stats.parseCalls,0)
    }
    @TestCase
    func rawCacheAndAttemptedGrammarKeepTheirTypedFailureBoundary() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let bad=MermaidRenderOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone"))
        @Expect(renderer.renderSvg(source,options:bad).supported,false)
        let good=MermaidRenderOptions(nowMillis:Some(0),timeZone:Some("UTC"))
        let first=renderer.renderSvg(source,options:good);let second=renderer.renderSvg(source,options:good)
        @Expect(first.supported,true);@Expect(first.svg,second.svg);@Expect(count(second.diagnostics,"source.time-zone"),0)
        let span=MermaidSourceSpan(2,5);let context=renderer.parseMindmap(source,options:MermaidParseOptions(timeZone:Some("UTC"))).context
        let attempted=MindmapParseResult(MindmapDiagram(source),context:Some(context),bodyDiagnostics:[MermaidDiagnostic("mindmap.syntax","attempted body",span,MermaidDiagnosticSeverity.Error)])
        @Expect(attempted.bodyParsed,true)
        let before=cache.stats.parseCalls;let failed=renderer.renderMindmapSvg(attempted,options:good)
        @Expect(failed.supported,false);@Expect(count(failed.diagnostics,"error mindmap.syntax [bytes 2..5"),1)
        @Expect(count(failed.diagnostics,"syntax.body"),0);@Expect(cache.stats.parseCalls,before)
    }
}
