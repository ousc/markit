package markit.plugins.standard.block.heading

import markit.core.incremental.{DocumentEditingSession, EditingDocumentSnapshot}

// The workspace supplies a file's entry counters, never a fabricated edit.
public func setHeadingInitialCounters(session: DocumentEditingSession,
    counters: Array<Int64>): EditingDocumentSnapshot {
    if (counters.size != 6) { throw IllegalArgumentException("Heading initial counters require six values") }
    let values = counters.clone()
    return session.publishSemanticChanges(session.versions.sourceVersion, { context =>
        let state = context.session.symbolTables.get(HeadingPlugin.stateKey)
        state.setInitialCounters(context, values)
        takeHeadingPayloadUpdates(context)
    })
}
