package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.block.LeafBlockParser
import markit.core.editing.{IncrementalParseRequest, IncrementalParserFacet, EditingTextEdit, EditingRange}
import markit.core.nodes.{Node, NodeCodec}
import markit.core.plugin.{Plugin, PluginRegistrar, PostFinalizeProcessor, NodeBatchProcessor, NodeEmissionFilter}
import markit.core.session.{ParseSession, SessionSymbolTableStore}
import std.collection.ArrayList
import markit.plugins.standard.block.heading.HeadingPlugin
import markit.plugins.standard.block.heading.registerHeadingEditingCodecs
import markit.plugins.standard.block.paragraph.{ParagraphPlugin, registerParagraphEditingCodecs}
import markit.tests.utils.{EditingLegacyNoticePlugin, ParseModeTestKit}

private class SingleHookCalls {
    public var fullCalls: Int64 = 0
    public var localCalls: Int64 = 0
}

private class SingleHookLegacyLeaf <: LeafBlockParser {
    public prop name: String { get() { return "original-parser" } }
    public prop ownerPlugin: String { get() { return "task06-test" } }
    public prop priority: Int64 { get() { return 1 } }
    public prop startBytes: Array<Byte> { get() { return [b'~'] } }
    public prop acceptsAnyNonBlank: Bool { get() { return false } }
    public func tryParse(session: ParseSession, line: String): ?Node {
        if (!line.startsWith("~legacy ")) { return None }
        return Some(session.createTextNode(line[8..], session.currentLineSpan()))
    }
}
private class SingleHookPlugin <: Plugin {
    public prop name: String { get() { return "task06-test" } }
    public prop version: String { get() { return "1" } }
    public func register(registrar: PluginRegistrar): Unit {
        registrar.registerLeafBlockParser(SingleHookLegacyLeaf())
        HeadingPlugin().register(registrar)
        registrar.registerSessionFinalizeProcessor({ session: ParseSession =>
            session.root.setString("single-hook-finalized", "yes")
        })
    }
}
private class PostOnlyPlugin <: Plugin {
    public prop name: String { get() { return "post-only-test" } }
    public prop version: String { get() { return "1" } }
    public func register(registrar: PluginRegistrar): Unit {
        registrar.registerPostFinalizeProcessor({ root, _ =>
            root.addChild(Node("Text", literal: "|post-only"))
        })
    }
}
private class TypedPostOnlyProcessor <: PostFinalizeProcessor {
    public func process(root: Node, _: SessionSymbolTableStore): Unit {
        root.addChild(Node("Text", literal: "|typed-post"))
    }
}
private class DefaultBatchOnlyProcessor <: NodeBatchProcessor {
    public prop ownerPlugin: String { get() { return "batch-only-test" } }
    public func process(_: ParseSession, nodes: ArrayList<Node>): ArrayList<Node> { return nodes }
}
private class DefaultEmissionOnlyProcessor <: NodeEmissionFilter {
    public prop ownerPlugin: String { get() { return "filter-only-test" } }
    public func accept(_: ParseSession, node: Node): Bool {
        node.setString("actual-default-filter", "visited"); return true
    }
}
private class DefaultProcessorOnlyPlugin <: Plugin {
    public DefaultProcessorOnlyPlugin(private let phase: String) {}
    public prop name: String { get() { return "default-processor-only-test" } }
    public prop version: String { get() { return "1" } }
    public func register(registrar: PluginRegistrar): Unit {
        if (phase == "batch") { registrar.registerNodeBatchProcessor(DefaultBatchOnlyProcessor()) }
        else if (phase == "emission") { registrar.registerNodeEmissionFilter(DefaultEmissionOnlyProcessor()) }
        else if (phase == "session") {
            registrar.registerSessionFinalizeProcessor({ session => session.root.setString("default-session", "visited") })
        } else {
            registrar.registerPostFinalizeProcessor(TypedPostOnlyProcessor())
            registrar.registerPostFinalizeProcessor({ root, _ => root.addChild(Node("Text", literal: "|after-typed")) })
        }
    }
}

@Test
@Tag[EditingContracts]
class EditingParserHookTests {
    @TestCase
    func allRegisteredProcessorDefaultsPreserveFullAndPostRegistrationOrder() {
        let baselineApp = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin())
        let baselineCodec = NodeCodec(); registerParagraphEditingCodecs(baselineCodec); registerHeadingEditingCodecs(baselineCodec)
        let baseline = baselineApp.createEditingSession("only-overrides-baseline", "# old", baselineCodec)
        let baselineSnapshot = baseline.snapshot()
        @Expect(baselineSnapshot.legacySnapshot.isNone(), true)
        baselineSnapshot.release(); baseline.close()
        for (phase in ["batch", "emission", "session", "post"]) {
            let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(DefaultProcessorOnlyPlugin(phase))
            let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
            let session = app.createEditingSession("default-" + phase, "# old", codec)
            let before = session.snapshot(); let old = before.legacySnapshot.getOrThrow().root
            @Expect(old.toHtml(), app.parse("# old").html())
            if (phase == "emission") { @Expect(old.children[0].string("actual-default-filter"), Some("visited")) }
            if (phase == "session") { @Expect(old.string("default-session"), Some("visited")) }
            if (phase == "post") { @Expect(old.toHtml().endsWith("|typed-post|after-typed"), true) }
            session.applyEdits(0, [EditingTextEdit(EditingRange(2, 5), "new")])
            @Expect(session.flush().committed, true)
            let after = session.snapshot()
            @Expect(after.legacySnapshot.getOrThrow().root.toHtml(), app.parse("# new").html())
            @Expect(old.toHtml(), app.parse("# old").html())
            session.applyEdits(1, [EditingTextEdit(EditingRange(2, 5), "next")])
            @Expect(session.flush().committed, true)
            let next = session.snapshot()
            @Expect(next.legacySnapshot.getOrThrow().root.toHtml(), app.parse("# next").html())
            @Expect(after.legacySnapshot.getOrThrow().root.toHtml(), app.parse("# new").html())
            @Expect(old.toHtml(), app.parse("# old").html())
            @Expect(session.versions.sourceVersion, 2); @Expect(session.versions.parseVersion, 2)
            before.release(); after.release(); next.release(); session.close()
        }
    }
    @TestCase
    func processorOnlyDefaultPreservesTheCompleteOriginalPipeline() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(PostOnlyPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
        let session = app.createEditingSession("post-only-default", "# old", codec)
        let before = session.snapshot()
        @Expect(before.legacySnapshot.getOrThrow().root.toHtml(), app.parse("# old").html())
        @Expect(before.legacySnapshot.getOrThrow().root.children.size, 2)
        session.applyEdits(0, [EditingTextEdit(EditingRange(2, 5), "new")])
        @Expect(session.flush().committed, true)
        let after = session.snapshot()
        @Expect(after.legacySnapshot.getOrThrow().root.toHtml(), app.parse("# new").html())
        @Expect(after.legacySnapshot.getOrThrow().root.children.size, 2)
        @Expect(before.legacySnapshot.getOrThrow().root.toHtml(), app.parse("# old").html())
        @Expect(session.versions.sourceVersion, 1); @Expect(session.versions.parseVersion, 1)
        before.release(); after.release(); session.close()
    }
    @TestCase
    func defaultCallsOriginalFullAndOnlyTheOverrideUsesTheLocalBody() {
        let registrar = PluginRegistrar(); SingleHookPlugin().register(registrar)
        let app = Markit.empty().use(SingleHookPlugin())
        let calls = SingleHookCalls()
        let request = IncrementalParseRequest<String>({ => calls.fullCalls += 1; app.parse("~legacy original").html() },
            { facet: IncrementalParserFacet =>
                calls.localCalls += 1
                @Expect(facet.owner, "HeadingPlugin")
                app.parse("# edited").html()
            })
        @Expect(registrar.leafBlockParsers[0].parseIncremental(request), "original")
        @Expect(calls.fullCalls, 1); @Expect(calls.localCalls, 0)
        @Expect(registrar.leafBlockParsers[1].parseIncremental(request), "<h1 id=\"edited\">edited</h1>")
        @Expect(calls.fullCalls, 1); @Expect(calls.localCalls, 1)
        for (result in ParseModeTestKit.collect({ => Markit.empty().use(SingleHookPlugin()) }, "~legacy old\n# new")) {
            @Expect(result.html, "old<h1 id=\"new\">new</h1>")
        }
    }
    @TestCase
    func mixedDefaultAndOverridePublishesTheOriginalFullPipeline() {
        let app = Markit.empty().use(SingleHookPlugin())
        let editing = app.createEditingSession("mixed-single-hook", "~legacy old\n# new", NodeCodec())
        let before = editing.snapshot()
        @Expect(before.legacySnapshot.getOrThrow().root.string("single-hook-finalized"), Some("yes"))
        @Expect(before.legacySnapshot.getOrThrow().root.children[0].literal, "old")
        editing.applyEdits(0, [EditingTextEdit(EditingRange(8, 11), "OLD")])
        @Expect(editing.versions.sourceVersion, 1); @Expect(editing.versions.parseVersion, 0)
        @Expect(editing.flush().committed, true)
        let after = editing.snapshot()
        let current = after.legacySnapshot.getOrThrow().root
        @Expect(current.toHtml(), app.parse("~legacy OLD\n# new").html())
        @Expect(current.string("single-hook-finalized"), Some("yes"))
        @Expect(current.children[0].literal, "OLD")
        @Expect(current.children[1].literal, "new")
        @Expect(before.legacySnapshot.getOrThrow().root.children[0].literal, "old")
        before.release(); after.release(); editing.close()
    }
    @TestCase
    func frozenLegacyThirdPartySourceStillParsesAndAppendsUnchanged() {
        for (result in ParseModeTestKit.collect({ => Markit().use(EditingLegacyNoticePlugin()) }, "~note 甲😀\r\n!note second")) {
            @Expect(result.html, "甲😀second")
            @Expect(result.root.children.size, 2)
        }
    }
    @TestCase
    func legacyParserWithDefaultBundlePublishesFullEditingSnapshots() {
        let app = Markit().use(EditingLegacyNoticePlugin())
        let original = "~note 甲😀\r\n\r\n# Heading"
        let updated = "~note new 甲😀\r\n\r\n# Heading"
        let editing = app.createEditingSession("legacy-with-default-bundle", original, NodeCodec())
        let before = editing.snapshot()
        editing.applyEdits(0, [EditingTextEdit(EditingRange(6, 6), "new ")])
        let result = editing.flush()
        @Expect(result.committed, true)
        @Expect(result.parseVersion, 1)
        let after = editing.snapshot()
        @Expect(before.legacySnapshot.getOrThrow().root.toHtml(), app.parse(original).html())
        @Expect(after.legacySnapshot.getOrThrow().root.toHtml(), app.parse(updated).html())
        before.release(); after.release(); editing.close()
    }
}
