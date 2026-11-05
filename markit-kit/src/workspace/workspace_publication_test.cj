package markit_kit.workspace

import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.plugins.standard.block.paragraph.ParagraphPlugin
import markit.plugins.standard.block.heading.HeadingPlugin
import markit.plugins.standard.block.fenced_code_block.{FencedCodeBlockPlugin, FencedCodeBlockConfig}

private class DocumentPublicationProbe {
    var allowed: Bool = true
    let transactions = ArrayList<String>()
}
private func publicationDocument(text: String): WorkspaceDocument {
    let app = Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin()).use(FencedCodeBlockPlugin(config: FencedCodeBlockConfig(
        codehlGrammarDirs: ["../codehl/assets/grammars"], codehlThemeDirs: ["../codehl/assets/themes"])))
    return WorkspaceDocument("publication-document", "page.html", text, app, WorkspaceProjectIndex(["page.html"]))
}
@Test
@Tag[WorkspacePublication, WorkspaceEditing]
class WorkspacePublicationTests {
    @TestCase
    func interruptedInitialPrefixCanAcceptANewSourceAndInitializeWithResourcesAtTheNewVersion() {
        let source = "front\n\n```json\n{\"value\":1}\n```\n\noutside"
        let document = publicationDocument(source); let old = document.snapshot()
        let oldHtml = old.tree.materializeLegacy().toHtml(); let probe = DocumentPublicationProbe()
        try {
            let complete = document.publishIfCurrent({ transaction, canCommit =>
                if (!probe.transactions.isEmpty()) { probe.allowed = false }
                if (canCommit()) { probe.transactions.add(transaction); true } else { false }
            }, isCurrent: { => probe.allowed })
            @Expect(complete, false); @Expect(probe.transactions.size, 1)
            @Expect(document.change(0, [EditingTextEdit(EditingRange(0, 1), "F")]), 1)
            @Expect(document.flush().committed, true)
            probe.allowed = true
            let retried = document.publishIfCurrent({ transaction, canCommit =>
                if (canCommit()) { probe.transactions.add(transaction); true } else { false }
            }, isCurrent: { => probe.allowed })
            @Expect(retried, true); @Expect(probe.transactions.size, 4)
            @Expect(probe.transactions[1].contains("\"op\":\"initialize\""), true)
            @Expect(probe.transactions[1].contains("\"targetVersion\":1"), true)
            @Expect(document.lastRenderWasResync, true)
            @Expect(document.lastResynchronizationReason, "initial-publication-interrupted")
            @Expect(document.sourceVersion, 1); @Expect(document.parseVersion, 1)
            @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
        } finally { old.release(); document.close() }
    }
    @TestCase
    func explicitResyncDoesNotParseAndARejectedWarmTransactionDoesNotAdvanceItsPublishedSourceBase() {
        let source = "front\n\n```json\n{\"value\":1}\n```\n\noutside"
        let document = publicationDocument(source); let probe = DocumentPublicationProbe()
        try {
            @Expect(document.publishIfCurrent({ transaction, canCommit =>
                if (canCommit()) { probe.transactions.add(transaction); true } else { false }
            }), true)
            document.requestResync()
            @Expect(document.sourceVersion, 0); @Expect(document.parseVersion, 0)
            @Expect(document.publishIfCurrent({ transaction, canCommit =>
                if (canCommit()) { probe.transactions.add(transaction); true } else { false }
            }), true)
            @Expect(probe.transactions.size, 6); @Expect(document.lastResynchronizationReason, "client-request")
            let at = source.indexOf("outside").getOrThrow()
            document.change(0, [EditingTextEdit(EditingRange(at, at + 1), "O")]); @Expect(document.flush().committed, true)
            @Expect(document.publishIfCurrent({ _, canCommit => probe.allowed = false; canCommit() },
                isCurrent: { => probe.allowed }), false)
            probe.allowed = true
            @Expect(document.publishIfCurrent({ transaction, canCommit =>
                if (canCommit()) { probe.transactions.add(transaction); true } else { false }
            }, isCurrent: { => probe.allowed }), true)
            @Expect(probe.transactions.size, 7)
            @Expect(probe.transactions[6].contains("\"baseVersion\":0"), true)
            @Expect(probe.transactions[6].contains("\"op\":\"initialize\""), false)
            @Expect(document.lastCodeTokenizeCalls, 0); @Expect(document.lastCodeLineWriterCalls, 0)
        } finally { document.close() }
    }
}
