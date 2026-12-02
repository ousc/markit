package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.parser.MermaidSourcePreprocessor
import mermaid4cj.core.MermaidConfig

@Test
@Tag[SourceConfigMindmapRouting]
class SourceMindmapCommentRoutingTests {
    @TestCase
    func rawPinnedCommentsUseTheExistingSingleScanAndPreserveOriginalUnicodeMap() {
        let source="\u{FEFF}---\r\nconfig: {}\r\n---\r\nmindmap\r\nid[\"`first\r\n%% real cleanup removes this\r\n末😀`\"]\r\n"
        let context=MermaidSourcePreprocessor().prepare(source)
        @Expect(!context.hasErrors())
        @Expect(context.original==source)
        @Expect(context.body.contains("first\n末😀"))
        @Expect(!context.body.contains("real cleanup"))
        let bodyStart=context.body.indexOf("末😀").getOrThrow()
        let original=context.originalSpan(bodyStart,bodyStart+"末😀".size)
        @Expect(original.startByte==source.indexOf("末😀").getOrThrow())
        @Expect(source[original.startByte..original.endByte]=="末😀")
        let inline=MermaidSourcePreprocessor().prepare("mindmap\n id[\"100%% literal\"]\n")
        @Expect(!inline.hasErrors())
        @Expect(inline.body.contains("100%% literal"))
    }
    @TestCase
    func mindmapSemanticIdentityUsesResolvedDbDefaultsAndExactEffectiveInputs() {
        let absent=MermaidConfig()
        let defaults=MermaidConfig();defaults.mindmap.padding=Some(10.0);defaults.mindmap.maxNodeWidth=Some(200.0)
        @Expect(absent.mindmap.semanticIdentity()==defaults.mindmap.semanticIdentity())
        let changed=MermaidConfig();changed.mindmap.padding=Some(21.5);changed.mindmap.maxNodeWidth=Some(155.25)
        @Expect(absent.mindmap.semanticIdentity()!=changed.mindmap.semanticIdentity())
        let positive=MermaidConfig();positive.mindmap.padding=Some(0.0);positive.mindmap.maxNodeWidth=Some(0.0)
        let negative=MermaidConfig();negative.mindmap.padding=Some(-0.0);negative.mindmap.maxNodeWidth=Some(-0.0)
        @Expect(positive.mindmap.semanticIdentity()==negative.mindmap.semanticIdentity())
        @Expect(absent.mindmap.padding.isNone())
        @Expect(defaults.mindmap.padding.getOrThrow()==10.0)
    }

}
