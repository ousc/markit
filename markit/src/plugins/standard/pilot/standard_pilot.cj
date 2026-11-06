package markit.plugins.standard.pilot

import markit.Markit
import markit.core.incremental.{DocumentEditingSession, EditingDocumentSnapshot}
import markit.core.nodes.NodeCodec
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.heading.*
import markit.plugins.standard.block.blockquote.*
import markit.plugins.standard.block.divider.*
import markit.plugins.standard.block.fenced_code_block.*
import markit.plugins.standard.block.list.*
import markit.plugins.standard.inline.bold.BoldPlugin
import markit.plugins.standard.inline.italic.ItalicPlugin
import markit.plugins.standard.inline.inline_code.InlineCodePlugin
import markit.plugins.standard.inline.hard_break.HardBreakPlugin
import markit.plugins.standard.inline.link.LinkPlugin
import markit.plugins.standard.inline.image.ImagePlugin
import markit.plugins.standard.inline.reference_link.*

public struct PilotRenderTransaction {
    public PilotRenderTransaction(public let json: String, public let baseVersion: Int64,
        public let targetVersion: Int64, public let initialize: Bool) {}
}

private class PilotConfiguration {
    public PilotConfiguration(public let app: Markit, public let codec: NodeCodec) {}
}
private func pilotConfiguration(numbering: Bool, closable: Bool): PilotConfiguration {
    let codec = NodeCodec()
    registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec)
    registerBlockquoteEditingCodecs(codec); registerReferenceEditingCodecs(codec)
    registerDividerEditingCodecs(codec); registerFencedCodeBlockEditingCodecs(codec); registerListEditingCodecs(codec)
    let app = Markit.empty().use(ParagraphPlugin())
        .use(HeadingPlugin(numberingConfig: HeadingNumberingConfig(enabled: numbering),
            closableConfig: HeadingClosableConfig(enabled: closable)))
        .use(ReferenceLinkPlugin()).use(BlockquotePlugin()).use(DividerPlugin()).use(ListPlugin())
        .use(FencedCodeBlockPlugin()).use(InlineCodePlugin()).use(BoldPlugin()).use(ItalicPlugin())
        .use(LinkPlugin()).use(ImagePlugin()).use(HardBreakPlugin())
    return PilotConfiguration(app, codec)
}

public class StandardEditingPilot {
    public static func createSession(uri: String, text: String, numbering!: Bool = false,
        closable!: Bool = false): DocumentEditingSession {
        let configuration = pilotConfiguration(numbering, closable)
        return configuration.app.createEditingSession(uri, text, configuration.codec)
    }
    // Explicit initial/fresh output only. Hot edits use renderChanges below.
    public static func render(snapshot: EditingDocumentSnapshot): String { return renderStandardPilotSnapshot(snapshot) }
    public static func renderChanges(snapshot: EditingDocumentSnapshot, previous!: ?EditingDocumentSnapshot = None,
        resources!: ?StandardPilotResources = None): String {
        return renderChangesIfCurrent(snapshot, { => true }, previous: previous, resources: resources).getOrThrow()
    }
    // A caller-owned resource session stages its current unit caches until the
    // actual source/unit/config revision still matches after rendering.
    public static func renderChangesIfCurrent(snapshot: EditingDocumentSnapshot, isCurrent: () -> Bool,
        previous!: ?EditingDocumentSnapshot = None, resources!: ?StandardPilotResources = None): ?String {
        if (!isCurrent()) { return None }
        var committed = false
        try {
            if (let Some(state) <- resources) { state.begin(snapshot, previous) }
            let result = renderStandardPilotChanges(snapshot, previous: previous, resources: resources)
            if (!isCurrent()) { return None }
            if (let Some(state) <- resources) { state.commit(snapshot) }
            committed = true; return Some(result)
        } finally {
            if (!committed) { if (let Some(state) <- resources) { state.rollback() } }
        }
    }
    // The transport must check canCommit immediately before writing its commit
    // frame. A true return acknowledges that complete frame, not just chunks.
    public static func publishChangesIfCurrent(snapshot: EditingDocumentSnapshot, isCurrent: () -> Bool,
        publish: (String, () -> Bool) -> Bool, previous!: ?EditingDocumentSnapshot = None,
        resources!: ?StandardPilotResources = None): Bool {
        return publishChangeTransactionIfCurrent(snapshot, isCurrent,
            { transaction, canCommit => publish(transaction.json, canCommit) }, previous: previous, resources: resources)
    }
    public static func publishChangeTransactionIfCurrent(snapshot: EditingDocumentSnapshot, isCurrent: () -> Bool,
        publish: (PilotRenderTransaction, () -> Bool) -> Bool, previous!: ?EditingDocumentSnapshot = None,
        resources!: ?StandardPilotResources = None): Bool {
        if (!isCurrent()) { return false }
        var committed = false
        try {
            if (let Some(state) <- resources) { state.begin(snapshot, previous) }
            let transaction = renderStandardPilotTransaction(snapshot, previous: previous, resources: resources)
            if (!isCurrent() || !publish(transaction, isCurrent)) { return false }
            if (let Some(state) <- resources) { state.commit(snapshot) }
            committed = true; return true
        } finally {
            if (!committed) { if (let Some(state) <- resources) { state.rollback() } }
        }
    }
    // Each callback is one independently valid display transaction. Completion
    // means the entire initial display is installed; false may leave a valid
    // already committed prefix, never an imaginary full previous snapshot.
    public static func publishInitialIfCurrent(snapshot: EditingDocumentSnapshot, isCurrent: () -> Bool,
        publish: (String, () -> Bool) -> Bool, resources!: ?StandardPilotResources = None): Bool {
        return publishInitialTransactionsIfCurrent(snapshot, isCurrent,
            { transaction, canCommit => publish(transaction.json, canCommit) }, resources: resources)
    }
    public static func publishInitialTransactionsIfCurrent(snapshot: EditingDocumentSnapshot, isCurrent: () -> Bool,
        publish: (PilotRenderTransaction, () -> Bool) -> Bool, resources!: ?StandardPilotResources = None): Bool {
        return publishStandardPilotInitial(snapshot, isCurrent, publish, resources: resources)
    }
    public static func fresh(text: String, numbering!: Bool = false, closable!: Bool = false): String {
        return pilotConfiguration(numbering, closable).app.parse(text).html()
    }
}
