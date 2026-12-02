package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.{MermaidRenderer, MermaidRenderCache}
import mermaid4cj.core.*

@Test
@Tag[MermaidOutputFlowLabelTypes]
class MermaidOutputFlowLabelTypeTests {
    @TestCase
    func actualFalsyAndFirstMemberDomainsArePreservedInDirectRawAndCacheOutput() {
        // Real fixed DB+renderer cases include mixed and nested tails, empty first String,
        // invalid first values, and falsey scalar fallback; canonical arrays remain intact.
        let sources = ["flowchart LR\nA@{label: 0}",
            "flowchart LR\nA@{label: -0}",
            "flowchart LR\nA@{label: 0.0}",
            "flowchart LR\nA@{label: 0e0}",
            "flowchart LR\nA@{label: .nan}",
            "flowchart LR\nA@{label: false}",
            "flowchart LR\nA@{label: null}",
            "flowchart LR\nA@{label: []}",
            "flowchart LR\nA@{label: \"\"}",
            "flowchart LR\nA@{label: [one,two]}",
            "flowchart LR\nA@{label: [0,false,null]}",
            "flowchart LR\nA@{label: [one,0,null]}",
            "flowchart LR\nA@{label: [null,one]}",
            "flowchart LR\nA@{label: [[one],two]}",
            "flowchart LR\nA@{label: []}",
            "flowchart LR\nA@{label: [\"\",two]}",
            "flowchart LR\nA@{label: [false,one]}",
            "flowchart LR\nA@{label: [0,one]}",
            "flowchart LR\nA@{label: [one,[two]]}",
            "flowchart LR\nA@{label: 12.5}",
            "flowchart LR\nA@{label: true}"]
        let acceptedRender = [true, true, true, true, true, true, true, false, true, true, false, true, false, false, false, true, false, false, true, false, false]
        let visible = ["A", "A", "A", "A", "A", "A", "A", "", "A", "one", "", "one", "", "", "", "", "", "", "one", "", ""]
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: Some(cache))
        for (i in 0..sources.size) {
            let parsed = renderer.parseFlowchart(sources[i]); @Expect(parsed.hasErrors(), false)
            let direct = renderer.renderFlowchartSvg(parsed)
            let first = renderer.renderSvg(sources[i]); let second = renderer.renderSvg(sources[i])
            for (result in [direct, first, second]) {
                @Expect(result.supported, acceptedRender[i])
                @Expect(match (result.kind) { case DiagramKind.Flowchart => true; case _ => false }, true)
                var count: Int64 = 0
                for (message in result.diagnostics) {
                    @Expect(message.contains("syntax.body"), false)
                    @Expect(message.contains("render.exception"), false)
                    if (message.startsWith("warning flow.label.type")) { count++ }
                }
                @Expect(count, if (acceptedRender[i]) { 0 } else { 1 })
                if (!acceptedRender[i]) { @Expect(result.svg.contains("Unsupported Mermaid label"), true) }
                else if (!visible[i].isEmpty()) { @Expect(result.svg.contains(">" + visible[i] + "<"), true) }
                else { @Expect(result.svg.contains(">A<"), false) }
            }
            if (acceptedRender[i]) {
                @Expect(parsed.diagram.nodes[0].labelText, Some(visible[i]))
            }
            @Expect(first.svg, second.svg); @Expect(first.diagnostics, second.diagnostics)
        }
    }
}
