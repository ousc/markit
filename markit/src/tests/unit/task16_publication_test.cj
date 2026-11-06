package markit.tests.unit

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import mathtex.MathRenderer
import markit.Markit
import markit.core.nodes.{NodeCodec, RawSyntaxNode}
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.heading.*
import markit.plugins.i18n.I18nPlugin
import markit.plugins.i18n.config.I18nConfig
import markit.plugins.i18n.block.registerI18nEditingCodecs
import markit.plugins.gfm.block.math_block.*
import markit.plugins.standard.pilot.{StandardEditingPilot, StandardPilotResources}

private class PublicationProbe {
    var allowed: Bool = true
    let transactions = ArrayList<String>()
}

@Test
@Tag[ProgressivePublication]
class Task16PublicationTests {
    @TestCase
    func acceptedSameByteEditKeepsCurrentRegisteredViewsWithoutParsingAndTheNextRealEditStillWorks() {
        let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin())
            .use(I18nPlugin(config: I18nConfig(defaultLanguage: "en", targetLanguage: "en")))
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec); registerI18nEditingCodecs(codec)
        let source = "front\n\n# Title\n\noutside"
        let session = app.createEditingSession("same-byte-publication", source, codec)
        let old = session.snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
        try {
            session.applyEdits(0, [EditingTextEdit(EditingRange(0, 1), "F")])
            @Expect(session.flush().committed, true)
            let before = session.snapshot(); let beforeHtml = before.tree.materializeLegacy().toHtml()
            try {
                @Expect(session.applyEdits(1, [EditingTextEdit(EditingRange(0, 1), "F")]).identity.version, 2)
                let result = session.flush()
                @Expect(result.committed, true); @Expect(result.reason, "")
                @Expect(result.syntaxUnitsParsed, 0); @Expect(result.semanticOwnersReplayed, 0)
                @Expect(session.versions.sourceVersion, 2); @Expect(session.versions.parseVersion, 2)
                let same = session.snapshot()
                try {
                    @Expect(same.tree.version, 2)
                    @Expect(refEq((before.tree.root as RawSyntaxNode).getOrThrow(), (same.tree.root as RawSyntaxNode).getOrThrow()), true)
                    @Expect(same.tree.exportProjections().size, before.tree.exportProjections().size)
                    for (projection in before.tree.exportProjections()) { @Expect(same.tree.exportProjection(projection.owner).isSome(), true) }
                    @Expect(same.tree.exportProjection("HeadingPlugin").isSome(), true)
                    @Expect(same.tree.exportProjection("I18nPlugin").isSome(), true)
                    @Expect(same.tree.materializeLegacy().toHtml(), beforeHtml)
                    let at = source.indexOf("outside").getOrThrow()
                    session.applyEdits(2, [EditingTextEdit(EditingRange(at, at + 1), "O")])
                    @Expect(session.flush().committed, true)
                    let after = session.snapshot()
                    try {
                        let expected = app.parse("Front" + source[5..at] + "O" + source[at + 1..])
                        let actual = after.tree.materializeLegacy()
                        @Expect(actual.toHtml(), expected.html()); @Expect(actual.toMarkdown(), expected.markdown()); @Expect(actual.toTypst(), expected.typst())
                        @Expect(same.tree.materializeLegacy().toHtml(), beforeHtml)
                    } finally { after.release() }
                } finally { same.release() }
                @Expect(before.tree.materializeLegacy().toHtml(), beforeHtml)
            } finally { before.release() }
            @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
        } finally { old.release(); session.close() }
    }
    @TestCase
    func frontCommitPrecedesActualLaterNativeRenderingAndOnlyContainsItsInstalledChild() {
        let app = Markit.empty().use(ParagraphPlugin()).use(MathBlockPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerMathBlockEditingCodecs(codec)
        let source = "front\n\n$$\nx+160001\n$$\n\noutside"
        let before = MathRenderer.sharedCacheStats()
        let session = app.createEditingSession("progressive-native", source, codec)
        let snapshot = session.snapshot(); let resources = StandardPilotResources(); let probe = PublicationProbe()
        try {
            @Expect(MathRenderer.sharedCacheStats().writerCalls, before.writerCalls)
            let complete = StandardEditingPilot.publishInitialIfCurrent(snapshot, { => true }, { transaction, canCommit =>
                if (probe.transactions.isEmpty()) {
                    @Expect(MathRenderer.sharedCacheStats().writerCalls, before.writerCalls)
                    @Expect(transaction.contains("front"), true)
                    @Expect(transaction.contains("outside"), false)
                    @Expect(transaction.contains("x+160001"), false)
                    let children = transaction.indexOf("\"children\":[").getOrThrow()
                    @Expect(transaction[..children].contains("\"childEnd\""), false)
                }
                if (canCommit()) { probe.transactions.add(transaction); true } else { false }
            }, resources: Some(resources))
            @Expect(complete, true); @Expect(probe.transactions.size, 3)
            @Expect(probe.transactions[0].contains("\"op\":\"initialize\""), true)
            @Expect(probe.transactions[1].contains("\"op\":\"spliceChildren\""), true)
            @Expect(probe.transactions[2].contains("\"start\":2"), true)
            @Expect(MathRenderer.sharedCacheStats().writerCalls > before.writerCalls, true)
        } finally { resources.close(); snapshot.release(); session.close() }
    }
    @TestCase
    func finalTransportGuardCanRejectAUnitAfterAnEarlierPrefixCommitWithoutFinishingTheDisplay() {
        let app = Markit.empty().use(ParagraphPlugin())
        let codec = NodeCodec(); registerParagraphEditingCodecs(codec)
        let session = app.createEditingSession("progressive-cancel", "front\n\nsecond\n\noutside", codec)
        let snapshot = session.snapshot(); let resources = StandardPilotResources(); let probe = PublicationProbe()
        try {
            let complete = StandardEditingPilot.publishInitialIfCurrent(snapshot, { => probe.allowed }, { transaction, canCommit =>
                if (!probe.transactions.isEmpty()) { probe.allowed = false }
                if (canCommit()) { probe.transactions.add(transaction); true } else { false }
            }, resources: Some(resources))
            @Expect(complete, false); @Expect(probe.transactions.size, 1)
            probe.allowed = true
            let retried = StandardEditingPilot.publishInitialIfCurrent(snapshot, { => probe.allowed }, { transaction, canCommit =>
                if (canCommit()) { probe.transactions.add(transaction); true } else { false }
            }, resources: Some(resources))
            @Expect(retried, true); @Expect(probe.transactions.size, 4)
        } finally { resources.close(); snapshot.release(); session.close() }
    }
}
