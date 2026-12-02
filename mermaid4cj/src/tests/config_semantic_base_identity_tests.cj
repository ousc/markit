package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.*
import mermaid4cj.parser.MermaidSourcePreprocessor
@Test
@Tag[MermaidSourceConfig]
class MermaidSemanticBaseIdentityTests {
    @TestCase
    func allEightExistingIdentitiesRetainClockAndZoneDependencyBoundary() {
        let preprocessor = MermaidSourcePreprocessor()
        let source = "pie\n\"A\":1"
        let left = preprocessor.prepare(source, options: MermaidParseOptions(nowMillis: Some(1000), timeZone: Some("UTC")))
        let right = preprocessor.prepare(source, options: MermaidParseOptions(nowMillis: Some(86401000), timeZone: Some("America/Los_Angeles")))
        @Expect(left.hasErrors(), false)
        @Expect(right.hasErrors(), false)
        @Expect(left.semanticBaseIdentity(), right.semanticBaseIdentity())
        for (kind in [DiagramKind.Flowchart, DiagramKind.Sequence, DiagramKind.Class, DiagramKind.Er, DiagramKind.Gantt, DiagramKind.Pie, DiagramKind.Mindmap, DiagramKind.State]) {
            let expected = match (kind) { case DiagramKind.Gantt => false; case _ => true }
            @Expect(left.semanticIdentity(kind) == right.semanticIdentity(kind), expected)
        }
    }
    @TestCase
    func semanticBaseStillTracksOriginalBodyAndTypedSemanticConfig() {
        let preprocessor = MermaidSourcePreprocessor()
        let left = preprocessor.prepare("pie\n\"A\":1")
        let changedBody = preprocessor.prepare("pie\n\"B\":1")
        @Expect(left.semanticBaseIdentity() == changedBody.semanticBaseIdentity(), false)
        let config = MermaidConfig(); config.maxEdges = Some(2)
        let changedConfig = preprocessor.prepare("pie\n\"A\":1", options: MermaidParseOptions(config: config))
        @Expect(left.semanticBaseIdentity() == changedConfig.semanticBaseIdentity(), false)
    }
}
