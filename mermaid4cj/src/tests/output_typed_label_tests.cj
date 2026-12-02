package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.{MermaidRenderer, MermaidRenderCache}
import mermaid4cj.core.*

@Test
@Tag[MermaidOutputTypedLabels]
class MermaidOutputTypedLabelTests {
    @TestCase
    func acceptedActorYamlPreservesActualRendererDomainAcrossParsedAndCachedOutput() {
        // Expectations come from all 22 DB-accepted cases in the fixed actual 24-case oracle.
        // Non-String sourceType alone is not a label failure and must remain renderable.
        let sources = ["sequenceDiagram\nparticipant A@{ alias: 0 }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: 0.0 }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: 0e0 }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: 1e3 }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: .nan }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: .inf }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: false }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: null }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: [] }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: true }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ alias: \"Named\" }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: 0 }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: 0.0 }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: 0e0 }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: 1e3 }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: .nan }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: .inf }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: false }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: null }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: [] }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: true }\nA->>B: ok\n",
            "sequenceDiagram\nparticipant A@{ type: \"actor\" }\nA->>B: ok\n"]
        let supported = [true, true, true, false, true, false, true, true, false, false, true, true, true, true, true, true, true, true, true, true, true, true]
        let cache = MermaidRenderCache(); let renderer = MermaidRenderer(cache: Some(cache))
        for (i in 0..sources.size) {
            let parsed = renderer.parseSequence(sources[i])
            @Expect(parsed.hasErrors(), false)
            let direct = renderer.renderSequenceSvg(parsed)
            let first = renderer.renderSvg(sources[i]); let second = renderer.renderSvg(sources[i])
            for (result in [direct, first, second]) {
                @Expect(match (result.kind) { case DiagramKind.Sequence => true; case _ => false }, true)
                @Expect(result.supported, supported[i])
                if (!supported[i]) {
                    @Expect(result.svg.contains("Unsupported Mermaid label"), true)
                    var count: Int64 = 0
                    for (message in result.diagnostics) {
                        @Expect(message.contains("syntax.body"), false)
                        @Expect(message.contains("render.exception"), false)
                        if (message.startsWith("warning sequence.label.type")) { count++ }
                    }
                    @Expect(count, 1)
                }
            }
            @Expect(first.svg, second.svg)
            @Expect(first.diagnostics, second.diagnostics)
        }
    }
    @TestCase
    func unsupportedActorDescriptionKeepsWarningWhenErrorSvgIsDisabledOrSuppressed() {
        let source = "sequenceDiagram\nparticipant A@{ alias: 1e3 }\nA->>B: ok\n"
        let renderer = MermaidRenderer(cache: Some(MermaidRenderCache()))
        let parsed = renderer.parseSequence(source)
        let config = MermaidConfig(); config.suppressErrorRendering = Some(true)
        for (options in [MermaidRenderOptions(errorSvg: false), MermaidRenderOptions(config: config)]) {
            for (result in [renderer.renderSequenceSvg(parsed, options: options), renderer.renderSvg(source, options: options)]) {
                @Expect(result.supported, false)
                @Expect(match (result.kind) { case DiagramKind.Sequence => true; case _ => false }, true)
                @Expect(result.svg, "")
                var count: Int64 = 0
                for (message in result.diagnostics) {
                    if (message.startsWith("warning sequence.label.type")) { count++ }
                    @Expect(message.contains("syntax.body"), false)
                }
                @Expect(count, 1)
            }
        }
    }
}
