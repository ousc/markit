package markit.tests.unit.core

import std.unittest.*
import std.unittest.testmacro.*
import markit.core.nodes.{TextNode, PersistentTextPayload}
import markit.core.source.SourceSpan
import markit.plugins.standard.inline.link.LinkNode

@Test
@Tag[SemanticNodeView]
class SemanticNodeViewTests {
    @TestCase
    func typedOutputPreservesSourceIdentityAndCallerMetadataWithoutChangingSyntax() {
        let source = TextNode(42, SourceSpan(2, 6, 2, 6), "[r]")
        source.setRawContent("\\[r]")
        source.setString("custom.source", "caller value")
        source.setInt("custom.rank", 9); source.setBool("custom.visible", true)
        let target = LinkNode(42, SourceSpan.empty(), "r", "/target", "title")
        source.copyBaseToSemanticView(target)
        @Expect(target.kind, "Link"); @Expect(target.id, source.id)
        @Expect(target.string("custom.source"), Some("caller value"))
        @Expect(target.int("custom.rank"), Some(9)); @Expect(target.bool("custom.visible"), Some(true))
        @Expect(target.rawContent(), source.rawContent()); @Expect(target.sourceSpan.startByte, 2)
        @Expect(target.url, "/target"); @Expect(source.kind, "Text"); @Expect(source.literal, "[r]")
        @Expect(source.children.isEmpty(), true); @Expect(target.parent.isNone(), true)
    }

    @TestCase
    func sourceCodecCopyRemainsStrictAndSemanticCopyRejectsOtherIdentities() {
        let source = TextNode(42, SourceSpan.empty(), "[r]")
        var wrongKindRejected = false; var wrongIdRejected = false; var aliasRejected = false
        try { source.copyBaseTo(LinkNode(42, SourceSpan.empty(), "r", "/r", "")) }
        catch (_: IllegalArgumentException) { wrongKindRejected = true }
        try { source.copyBaseToSemanticView(LinkNode(43, SourceSpan.empty(), "r", "/r", "")) }
        catch (_: IllegalArgumentException) { wrongIdRejected = true }
        try { source.copyBaseToSemanticView(source) }
        catch (_: IllegalArgumentException) { aliasRejected = true }
        @Expect(wrongKindRejected, true); @Expect(wrongIdRejected, true); @Expect(aliasRejected, true)
        @Expect(source.kind, "Text"); @Expect(source.literal, "[r]")
    }

    @TestCase
    func persistentLiteralHeaderExposesMetadataWithoutExportingItsTextOrRaw() {
        let content = String.fromUtf8(Array<Byte>(65536, repeat: b'a'))
        let source = TextNode(7, SourceSpan(0, content.size, 0, content.size), content)
        source.setString("refLabel", "r"); source.setString("custom.value", "preserved")
        let payload = PersistentTextPayload.fromNode(source)
        let shell = payload.materializeRenderShell(7, source.sourceSpan)
        @Expect(shell.id, 7); @Expect(shell.literal, ""); @Expect(shell.content, "")
        @Expect(shell.rawContent(), ""); @Expect(shell.string("custom.value"), Some("preserved"))
        @Expect(shell.string("refLabel"), Some("r")); @Expect(payload.byteLength, 65536)
        @Expect(source.literal.size, 65536)
    }
}
