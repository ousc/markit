package mermaid4cj.tests

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.MindmapParser

@Test
@Tag[Mermaid4cj]
class MermaidMindmapSemantic21Tests {
    @TestCase
    func m2101KeepsBareRootAndRootPrefixAuthorIds() {
        let p = MindmapParser().parse("mindmap\n rootCause\n   rootedChild\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes.size, 2)
        @Expect(p.diagram.nodes[0].label, "rootCause"); @Expect(p.diagram.nodes[0].id, "rootCause")
        @Expect(p.diagram.nodes[1].nodeId, "rootedChild"); @Expect(p.diagram.nodes[1].label, "rootedChild")
        @Expect(p.diagram.nodes[0].ordinal.getOrThrow(), 0); @Expect(p.diagram.nodes[1].ordinal.getOrThrow(), 1)
    }
    @TestCase
    func m2102KeepsRepeatedAuthorIdsAndDistinctOrdinals() {
        let p = MindmapParser().parse("mindmap\n ROOT21\n   Same[First]\n   Same[Second]\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes.size, 3)
        @Expect(p.diagram.nodes[1].id, "Same"); @Expect(p.diagram.nodes[2].id, "Same")
        @Expect(p.diagram.nodes[1].ordinal.getOrThrow(), 1); @Expect(p.diagram.nodes[2].ordinal.getOrThrow(), 2)
        @Expect(p.diagram.edgeCount, 2)
    }
    @TestCase
    func m2103CountsTabsAndUnicodeWhitespaceAsJsLength() {
        let tab = MindmapParser().parse("mindmap\n\tTabRoot\n\t\tTabChild\n")
        let nbsp = MindmapParser().parse("mindmap\n\u{A0}SpaceRoot\n\u{A0}\u{A0}Child\n")
        @Expect(tab.hasErrors(), false); @Expect(nbsp.hasErrors(), false)
        @Expect(tab.diagram.nodes[1].level, 1); @Expect(nbsp.diagram.nodes[1].level, 1)
    }
    @TestCase
    func m2104UsesLatestLowerIndentParentForUnevenLevels() {
        let p = MindmapParser().parse("mindmap\n Root L\n     Deeper L\n   Sibling L\n        Leaf L\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes.size, 4)
        @Expect(p.diagram.nodes[1].level, 4); @Expect(p.diagram.nodes[2].level, 2)
        @Expect(p.diagram.nodes[2].parentIndex, 0); @Expect(p.diagram.nodes[3].parentIndex, 2)
        @Expect(p.diagram.nodes[3].level, 7)
    }
    @TestCase
    func m2105KeepsAllShapesAndShapeSensitiveDbPadding() {
        let p = MindmapParser().parse("mindmap\n R\n  sq[Square]\n  ro(Round)\n  ci((Circle))\n  cl)Cloud(\n  ba))Bang((\n  he{{Hex}}\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes.size, 7)
        @Expect(m21Shape(p.diagram.nodes[1].shape), "square"); @Expect(m21Shape(p.diagram.nodes[2].shape), "rounded")
        @Expect(m21Shape(p.diagram.nodes[3].shape), "circle"); @Expect(m21Shape(p.diagram.nodes[4].shape), "cloud")
        @Expect(m21Shape(p.diagram.nodes[5].shape), "bang"); @Expect(m21Shape(p.diagram.nodes[6].shape), "hexagon")
        @Expect(p.diagram.nodes[1].padding, 20.0); @Expect(p.diagram.nodes[2].padding, 20.0)
        @Expect(p.diagram.nodes[3].padding, 10.0); @Expect(p.diagram.nodes[6].padding, 20.0)
    }
    @TestCase
    func m2106UsesActualGetTypeForAcceptedUnpairedDelimiters() {
        let p = MindmapParser().parse("mindmap\n shape21(Payload21]\n")
        @Expect(p.hasErrors(), false); @Expect(m21Shape(p.diagram.nodes[0].shape), "cloud")
        @Expect(p.diagram.nodes[0].label, "Payload21"); @Expect(p.diagram.nodes[0].padding, 10.0)
    }
    @TestCase
    func m2107KeepsNodeWithoutIdAndAuthorTrailingSpace() {
        let first = MindmapParser().parse("mindmap\n [No Id21]\n")
        @Expect(first.hasErrors(), false); @Expect(first.diagram.nodes[0].id, "No Id21")
        let p = MindmapParser().parse("mindmap\n author [Display label]\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes[0].id, "author ")
    }
    @TestCase
    func m2108KeepsMultilineMarkdownAndPlainProducerValues() {
        let p = MindmapParser().parse("mindmap\n mId[\"`多行 **粗体**\n第二行 *斜体*`\"]\n   after[After]\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes.size, 2)
        @Expect(p.diagram.nodes[0].label, "多行 **粗体**\n第二行 *斜体*")
        let plain = MindmapParser().parse("mindmap\n pId[\"first row\nsecond row\"]\n")
        @Expect(plain.hasErrors(), false); @Expect(plain.diagram.nodes[0].label, "first row\nsecond row")
    }
    @TestCase
    func m2109UsesSharedHtmlProducerAndRetainsWireEntities() {
        let p = MindmapParser().parse("mindmap\n htmlId[\"<b title=\"value\">粗体</b><br />换行\"]\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes[0].label, "<b title=\"value\">粗体</b><br>换行")
        let entity = MindmapParser().parse("mindmap\n id#65;[\"实体 #9829; &amp;amp; 中\"]\n")
        @Expect(entity.hasErrors(), false); @Expect(entity.diagram.nodes[0].id, "idﬂ°°65¶ß")
        @Expect(entity.diagram.nodes[0].label, "实体 ﬂ°°9829¶ß &amp;amp; 中")
    }
    @TestCase
    func m2110UsesFrozenCommentCleanupAndPreservesBareInlinePercent() {
        let p = MindmapParser().parse("mindmap\n id[\"`first\n%% real cleanup removes this\nlast`\"]\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes[0].label, "first\nlast")
        let bare = MindmapParser().parse("mindmap\n RawRoot\n   Raw %%not shape comment\n")
        @Expect(bare.hasErrors(), false); @Expect(bare.diagram.nodes[1].label, "Raw %%not shape comment")
    }
    @TestCase
    func m2111KeepsDecoratorOrderAndOriginalDeclarationBindings() {
        let source = "mindmap\n A21[Decorated]\n :::first\n ::icon(one)\n :::second large\n ::icon(two)\n"
        let p = MindmapParser().parse(source); let node = p.diagram.nodes[0]
        @Expect(p.hasErrors(), false); @Expect(node.className, "second large"); @Expect(node.icon, "two")
        @Expect(node.decorations.size, 4); @Expect(node.decorations[3].order, 4)
        @Expect(source[node.classSpan.getOrThrow().startByte..node.classSpan.getOrThrow().endByte], ":::second large")
        @Expect(source[node.iconSpan.getOrThrow().startByte..node.iconSpan.getOrThrow().endByte], "::icon(two)")
        node.setClass(Some("manual")); node.setIcon(Some(""))
        @Expect(node.classSpan.isNone(), true); @Expect(node.iconSpan.isNone(), true)
        @Expect(node.iconValue.isSome(), true); @Expect(node.icon, ""); @Expect(node.decorations.size, 4)
    }
    @TestCase
    func m2112SeparatesBareInlineSpellingFromDecoratorGrammar() {
        let p = MindmapParser().parse("mindmap\n Raw21:::hot\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes[0].id, "Raw21:::hot")
        @Expect(p.diagram.nodes[0].classValue.isNone(), true)
        let icon = MindmapParser().parse("mindmap\n Root21::icon(book)\n")
        @Expect(icon.hasErrors(), false); @Expect(icon.diagram.nodes[0].id, "Root21::icon")
        @Expect(icon.diagram.nodes[0].label, "book"); @Expect(icon.diagram.nodes[0].iconValue.isNone(), true)
        let shaped = MindmapParser().parse("mindmap\n n21[Node]:::hot\n")
        @Expect(shaped.hasErrors(), true); @Expect(shaped.diagram.nodes.size, 0)
    }
    @TestCase
    func m2113KeepsActualPartialModelOnDbAndLexicalFailure() {
        let root = MindmapParser().parse("mindmap\n Kept21\n Extra21\n")
        @Expect(root.hasErrors(), true); @Expect(root.diagram.nodes.size, 1); @Expect(root.diagram.nodes[0].id, "Kept21")
        let lex = MindmapParser().parse("mindmap\n Kept22\n   child22\n   bad}\n")
        @Expect(lex.hasErrors(), true); @Expect(lex.diagram.nodes.size, 2); @Expect(lex.diagram.nodes[1].id, "child22")
        @Expect(lex.structuredDiagnostics[0].code, "mindmap.lexical")
    }
    @TestCase
    func m2114KeepsSanitizedEmptyClassPresenceBeforeLaterFailure() {
        let p = MindmapParser().parse("mindmap\n Safe21\n :::<script>bad()</script>\n ::icon(<script>bad()</script>)\n")
        @Expect(p.hasErrors(), true); @Expect(p.diagram.nodes.size, 1)
        @Expect(p.diagram.nodes[0].classValue.isSome(), true); @Expect(p.diagram.nodes[0].className, "")
        @Expect(p.diagram.nodes[0].iconValue.isNone(), true)
    }
    @TestCase
    func m2115KeepsForeignMetadataLookingBodyAsNodesAndFrontTitle() {
        let p = MindmapParser().parse("mindmap\n MetaRoot21\n   accTitle: this is a node\n   title User title is a node\n")
        @Expect(p.hasErrors(), false); @Expect(p.diagram.nodes.size, 3); @Expect(p.context.metadata.accTitle.isNone(), true)
        @Expect(p.diagram.nodes[1].label, "accTitle: this is a node")
        let front = MindmapParser().parse("---\ntitle: Visible front21\n---\nmindmap\n FrontRoot21\n")
        @Expect(front.hasErrors(), false); @Expect(front.context.metadata.title.getOrThrow(), "Visible front21")
    }
    @TestCase
    func m2116MapsOriginalUtf8TokenOriginRangesAcrossWrappers() {
        let source = "\u{FEFF}---\r\ntitle: 中文\r\n---\r\n%%{init:{\"mindmap\":{\"padding\":7}}}%%\r\nmindmap\r\n node[\"中国😀\"]\r\n :::样式\r\n"
        let p = MindmapParser().parse(source); let node = p.diagram.nodes[0]
        @Expect(p.hasErrors(), false)
        @Expect(source[node.idSpan.getOrThrow().startByte..node.idSpan.getOrThrow().endByte], "node")
        @Expect(source[node.labelSpan.getOrThrow().startByte..node.labelSpan.getOrThrow().endByte], "中国😀")
        @Expect(source[node.classSpan.getOrThrow().startByte..node.classSpan.getOrThrow().endByte], ":::样式")
        @Expect(p.context.original, source); @Expect(node.padding, 14.0)
    }
    @TestCase
    func m2117UsesSingleLiveFlatContainerForChildrenAndSections() {
        let values = ArrayList<MindmapNode>(); let diagram = MindmapDiagram("manual", nodes: values)
        values.add(MindmapNode("Root", "Root", 0, -1))
        for (i in 1..16) { values.add(MindmapNode("Node${i}", "Node${i}", 1, 0)) }
        @Expect(diagram.nodes.size, 16); @Expect(diagram.childrenOf(0).size, 15); @Expect(diagram.edgeCount, 15)
        @Expect(diagram.sectionOf(1).getOrThrow(), 0); @Expect(diagram.sectionOf(11).getOrThrow(), 10)
        @Expect(diagram.sectionOf(12).getOrThrow(), 0); @Expect(diagram.sectionOf(15).getOrThrow(), 3)
        @Expect(diagram.sectionOf(0).isNone(), true); @Expect(values[0].ordinal.isNone(), true)
        @Expect(values[0].sourceSpan.isNone(), true)
    }
    @TestCase
    func m2118KeepsTypedWarningsAndFreshRebindWithoutStaleHostError() {
        let p = MindmapParser().parse("mindmap\n RebindRoot21\n")
        let span = p.diagram.nodes[0].idSpan.getOrThrow()
        let typed = MindmapParseResult(p.diagram, context: Some(p.context), bodyDiagnostics: [
            MermaidDiagnostic("mindmap.test.warning", "body warning", span, MermaidDiagnosticSeverity.Warning)])
        @Expect(typed.hasErrors(), false); @Expect(typed.structuredDiagnostics.size, 1)
        let repaired = typed.rebind(p.context)
        @Expect(repaired.hasErrors(), false); @Expect(repaired.structuredDiagnostics.size, 1)
        @Expect(repaired.structuredDiagnostics[0].span.startByte, span.startByte)
        let bad = MindmapParser().parse("mindmap\n RebindRoot21\n", options: MermaidParseOptions(timeZone: Some("No/Zone21")))
        @Expect(bad.hasErrors(), true); @Expect(bad.diagram.nodes.isEmpty(), true)
    }
}

private func m21Shape(shape: MindmapNodeShape): String {
    return match (shape) {
        case MindmapNodeShape.Default => "default"; case MindmapNodeShape.Square => "square"
        case MindmapNodeShape.Rounded => "rounded"; case MindmapNodeShape.Circle => "circle"
        case MindmapNodeShape.Cloud => "cloud"; case MindmapNodeShape.Bang => "bang"
        case MindmapNodeShape.Hexagon => "hexagon"
    }
}
