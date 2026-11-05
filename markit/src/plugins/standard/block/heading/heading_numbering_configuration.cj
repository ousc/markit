package markit.plugins.standard.block.heading

import markit.core.incremental.{DocumentEditingSession, EditingDocumentSnapshot}

// The existing immutable HeadingIndexPayload remains the sole document-owned
// numbering configuration. Old checkpoint factories keep their full-parser
// constructor configuration and editing binds the current index afterwards.
public func setHeadingNumberingConfiguration(session: DocumentEditingSession,
    config: HeadingNumberingConfig): EditingDocumentSnapshot {
    return session.publishSemanticChanges(session.versions.sourceVersion, { context =>
        let state = context.session.symbolTables.get(HeadingPlugin.stateKey)
        state.setNumberingConfiguration(context, config)
        takeHeadingPayloadUpdates(context)
    })
}
