package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.StateDiagramParser

@Test
@Tag[Mermaid4cj]
class MermaidStateBareAnnotationTests {
    private func node(diagram: StateDiagram, id: String): ?StateNode {
        for (value in diagram.nodes) { if (value.id == id) { return Some(value) } }
        return None<StateNode>
    }
    @TestCase
    func standaloneStateAnnotationDoesNotApplyAClass() {
        let source = "stateDiagram-v2\n classDef hot fill:#ff0000,stroke:#000000\n state A:::hot\n A --> B\n class B hot\n style A color:#ffffff\n"
        let parsed = StateDiagramParser().parse(source)
        @Expect(!parsed.hasErrors())
        @Expect(parsed.diagram.source, source)
        @Expect(parsed.diagram.nodes.size, 2)
        @Expect(node(parsed.diagram, "A:::hot").isNone())
        let a = node(parsed.diagram, "A").getOrThrow()
        let b = node(parsed.diagram, "B").getOrThrow()
        @Expect(a.facts.getOrThrow().classes.isEmpty())
        @Expect(b.facts.getOrThrow().classes[0], "hot")
        for (value in parsed.diagram.data(parsed.context).nodes) {
            if (value.sourceNode.map({ original => original.id == "A" }).getOrDefault({ => false })) {
                @Expect(!value.cssClasses.startsWith("hot "))
                @Expect(value.cssStyles.contains("color:#ffffff"))
            }
        }
        // Quoted/composite aliases never go through the bare reduction. Invalid
        // annotation spellings remain the accepted23 whole bare token.
        let literal = StateDiagramParser().parse("stateDiagram-v2\nstate Plain\nstate Keep::::raw\nstate \"Caption:::hot\" as Quoted\nstate \"Box\" as Q:::literal {\nChild\n}\n")
        @Expect(!literal.hasErrors())
        @Expect(node(literal.diagram, "Plain").isSome())
        @Expect(node(literal.diagram, "Keep::::raw").isSome())
        @Expect(node(literal.diagram, "Quoted").getOrThrow().label, "Caption:::hot")
        @Expect(node(literal.diagram, "Q:::literal").isSome())
        literal.diagram.nodes.add(StateNode("M:::hot"))
        @Expect(node(literal.diagram, "M:::hot").isSome())
        var manualPreserved = false
        for (value in literal.diagram.data(literal.context).nodes) {
            if (value.sourceNode.map({ original => original.id == "M:::hot" }).getOrDefault({ => false })) {
                manualPreserved = true
                @Expect(!value.cssClasses.startsWith("hot "))
            }
        }
        @Expect(manualPreserved)
    }
}
