package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.core.*

@Test
@Tag[MermaidDirectFreshRequest]
class MermaidDirectFreshRequestTests {
    private func count(lines: Array<String>, token: String): Int64 {
        var found: Int64=0
        for(line in lines){if(line.contains(token)){found++}}
        return found
    }
    @TestCase
    func flowOmittedRequestFactsRepairPreparationAndKeepValidManualEdits() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let source="flowchart LR\nAlpha-->Beta\n"
        let bad=renderer.parseFlowchart(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone")))
        @Expect(bad.bodyParsed,false)
        let repaired=renderer.renderFlowchartSvg(bad)
        let fresh=renderer.parseFlowchart(source)
        @Expect(repaired.supported,true)
        @Expect(repaired.svg,renderer.renderFlowchartSvg(fresh).svg)
        @Expect(count(repaired.diagnostics,"source.time-zone"),0);@Expect(cache.stats.parseCalls,1)
        let valid=renderer.parseFlowchart(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        valid.diagram.nodes.add(FlowNode("MANUAL_KEEP",TextRange(0,0),labelText:Some("MANUAL_KEEP")))
        let omitted=renderer.renderFlowchartSvg(valid)
        let changed=renderer.renderFlowchartSvg(valid,options:MermaidRenderOptions(nowMillis:Some(1),timeZone:Some("Asia/Shanghai")))
        @Expect(omitted.supported,true);@Expect(changed.supported,true)
        @Expect(omitted.svg.contains("MANUAL_KEEP"),true);@Expect(changed.svg.contains("MANUAL_KEEP"),true)
        @Expect(cache.stats.parseCalls,1)
        let warning=MermaidDiagnostic("body.current","manual warning",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Warning)
        let error=MermaidDiagnostic("body.current","manual error",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Error)
        let manual=FlowParseResult(valid.diagram,context:Some(bad.context),bodyDiagnostics:[warning,error])
        let failed=renderer.renderFlowchartSvg(manual)
        @Expect(failed.supported,false);@Expect(cache.stats.parseCalls,1)
        @Expect(count(failed.diagnostics,"warning body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"error body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"source.time-zone"),0);@Expect(count(failed.diagnostics,"syntax.body"),0)
        let raw=renderer.renderSvg(source);let cached=renderer.renderSvg(source)
        @Expect(raw.supported,true);@Expect(cached.svg,raw.svg)
        @Expect(count(cached.diagnostics,"source.time-zone"),0)
    }
    @TestCase
    func sequenceOmittedRequestFactsRepairPreparationAndKeepValidManualEdits() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let source="sequenceDiagram\nAlpha->>Beta: Hello\n"
        let bad=renderer.parseSequence(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone")))
        @Expect(bad.bodyParsed,false)
        let repaired=renderer.renderSequenceSvg(bad)
        let fresh=renderer.parseSequence(source)
        @Expect(repaired.supported,true)
        @Expect(repaired.svg,renderer.renderSequenceSvg(fresh).svg)
        @Expect(count(repaired.diagnostics,"source.time-zone"),0);@Expect(cache.stats.parseCalls,1)
        let valid=renderer.parseSequence(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        valid.diagram.participants.add(SequenceParticipant("MANUAL_KEEP","MANUAL_KEEP"))
        let omitted=renderer.renderSequenceSvg(valid)
        let changed=renderer.renderSequenceSvg(valid,options:MermaidRenderOptions(nowMillis:Some(1),timeZone:Some("Asia/Shanghai")))
        @Expect(omitted.supported,true);@Expect(changed.supported,true)
        @Expect(omitted.svg.contains("MANUAL_KEEP"),true);@Expect(changed.svg.contains("MANUAL_KEEP"),true)
        @Expect(cache.stats.parseCalls,1)
        let warning=MermaidDiagnostic("body.current","manual warning",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Warning)
        let error=MermaidDiagnostic("body.current","manual error",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Error)
        let manual=SequenceParseResult(valid.diagram,context:Some(bad.context),bodyDiagnostics:[warning,error])
        let failed=renderer.renderSequenceSvg(manual)
        @Expect(failed.supported,false);@Expect(cache.stats.parseCalls,1)
        @Expect(count(failed.diagnostics,"warning body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"error body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"source.time-zone"),0);@Expect(count(failed.diagnostics,"syntax.body"),0)
        let raw=renderer.renderSvg(source);let cached=renderer.renderSvg(source)
        @Expect(raw.supported,true);@Expect(cached.svg,raw.svg)
        @Expect(count(cached.diagnostics,"source.time-zone"),0)
    }
    @TestCase
    func classOmittedRequestFactsRepairPreparationAndKeepValidManualEdits() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let source="classDiagram\nclass Alpha\n"
        let bad=renderer.parseClassDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone")))
        @Expect(bad.bodyParsed,false)
        let repaired=renderer.renderClassSvg(bad)
        let fresh=renderer.parseClassDiagram(source)
        @Expect(repaired.supported,true)
        @Expect(repaired.svg,renderer.renderClassSvg(fresh).svg)
        @Expect(count(repaired.diagnostics,"source.time-zone"),0);@Expect(cache.stats.parseCalls,1)
        let valid=renderer.parseClassDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        valid.diagram.classes.add(ClassDef("MANUAL_KEEP"))
        let omitted=renderer.renderClassSvg(valid)
        let changed=renderer.renderClassSvg(valid,options:MermaidRenderOptions(nowMillis:Some(1),timeZone:Some("Asia/Shanghai")))
        @Expect(omitted.supported,true);@Expect(changed.supported,true)
        @Expect(omitted.svg.contains("MANUAL_KEEP"),true);@Expect(changed.svg.contains("MANUAL_KEEP"),true)
        @Expect(cache.stats.parseCalls,1)
        let warning=MermaidDiagnostic("body.current","manual warning",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Warning)
        let error=MermaidDiagnostic("body.current","manual error",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Error)
        let manual=ClassParseResult(valid.diagram,context:Some(bad.context),bodyDiagnostics:[warning,error])
        let failed=renderer.renderClassSvg(manual)
        @Expect(failed.supported,false);@Expect(cache.stats.parseCalls,1)
        @Expect(count(failed.diagnostics,"warning body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"error body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"source.time-zone"),0);@Expect(count(failed.diagnostics,"syntax.body"),0)
        let raw=renderer.renderSvg(source);let cached=renderer.renderSvg(source)
        @Expect(raw.supported,true);@Expect(cached.svg,raw.svg)
        @Expect(count(cached.diagnostics,"source.time-zone"),0)
    }
    @TestCase
    func erOmittedRequestFactsRepairPreparationAndKeepValidManualEdits() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let source="erDiagram\nAlpha ||--o{ Beta : owns\n"
        let bad=renderer.parseErDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone")))
        @Expect(bad.bodyParsed,false)
        let repaired=renderer.renderErSvg(bad)
        let fresh=renderer.parseErDiagram(source)
        @Expect(repaired.supported,true)
        @Expect(repaired.svg,renderer.renderErSvg(fresh).svg)
        @Expect(count(repaired.diagnostics,"source.time-zone"),0);@Expect(cache.stats.parseCalls,1)
        let valid=renderer.parseErDiagram(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        valid.diagram.entities.add(ErEntity("MANUAL_KEEP"))
        let omitted=renderer.renderErSvg(valid)
        let changed=renderer.renderErSvg(valid,options:MermaidRenderOptions(nowMillis:Some(1),timeZone:Some("Asia/Shanghai")))
        @Expect(omitted.supported,true);@Expect(changed.supported,true)
        @Expect(omitted.svg.contains("MANUAL_KEEP"),true);@Expect(changed.svg.contains("MANUAL_KEEP"),true)
        @Expect(cache.stats.parseCalls,1)
        let warning=MermaidDiagnostic("body.current","manual warning",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Warning)
        let error=MermaidDiagnostic("body.current","manual error",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Error)
        let manual=ErParseResult(valid.diagram,context:Some(bad.context),bodyDiagnostics:[warning,error])
        let failed=renderer.renderErSvg(manual)
        @Expect(failed.supported,false);@Expect(cache.stats.parseCalls,1)
        @Expect(count(failed.diagnostics,"warning body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"error body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"source.time-zone"),0);@Expect(count(failed.diagnostics,"syntax.body"),0)
        let raw=renderer.renderSvg(source);let cached=renderer.renderSvg(source)
        @Expect(raw.supported,true);@Expect(cached.svg,raw.svg)
        @Expect(count(cached.diagnostics,"source.time-zone"),0)
    }
    @TestCase
    func pieOmittedRequestFactsRepairPreparationAndKeepValidManualEdits() {
        let cache=MermaidRenderCache();let renderer=MermaidRenderer(cache:cache)
        let source="pie\n\"Alpha\":1\n\"Beta\":2\n"
        let bad=renderer.parsePie(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("NoSuch/Zone")))
        @Expect(bad.bodyParsed,false)
        let repaired=renderer.renderPieSvg(bad)
        let fresh=renderer.parsePie(source)
        @Expect(repaired.supported,true)
        @Expect(repaired.svg,renderer.renderPieSvg(fresh).svg)
        @Expect(count(repaired.diagnostics,"source.time-zone"),0);@Expect(cache.stats.parseCalls,1)
        let valid=renderer.parsePie(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        valid.diagram.slices.add(PieSlice("MANUAL_KEEP",1.0))
        let omitted=renderer.renderPieSvg(valid)
        let changed=renderer.renderPieSvg(valid,options:MermaidRenderOptions(nowMillis:Some(1),timeZone:Some("Asia/Shanghai")))
        @Expect(omitted.supported,true);@Expect(changed.supported,true)
        @Expect(omitted.svg.contains("MANUAL_KEEP"),true);@Expect(changed.svg.contains("MANUAL_KEEP"),true)
        @Expect(cache.stats.parseCalls,1)
        let warning=MermaidDiagnostic("body.current","manual warning",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Warning)
        let error=MermaidDiagnostic("body.current","manual error",MermaidSourceSpan(1,4),MermaidDiagnosticSeverity.Error)
        let manual=PieParseResult(valid.diagram,context:Some(bad.context),bodyDiagnostics:[warning,error])
        let failed=renderer.renderPieSvg(manual)
        @Expect(failed.supported,false);@Expect(cache.stats.parseCalls,1)
        @Expect(count(failed.diagnostics,"warning body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"error body.current [bytes 1..4"),1)
        @Expect(count(failed.diagnostics,"source.time-zone"),0);@Expect(count(failed.diagnostics,"syntax.body"),0)
        let raw=renderer.renderSvg(source);let cached=renderer.renderSvg(source)
        @Expect(raw.supported,true);@Expect(cached.svg,raw.svg)
        @Expect(count(cached.diagnostics,"source.time-zone"),0)
    }
}
