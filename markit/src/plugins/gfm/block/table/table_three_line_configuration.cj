package markit.plugins.gfm.block.table

import markit.core.editing.{OwnedEffectPayload, OwnedSemanticEffect}
import markit.core.incremental.{DocumentEditingSession, EditingDocumentSnapshot}
import markit.core.session.OwnedEffectSnapshot

private let tableThreeLineConfigurationKey = "gfm.table.three-line.configuration"
private class TableThreeLineConfigurationValue <: OwnedEffectPayload {
    public TableThreeLineConfigurationValue(public let enabled: Bool) {}
    public func cloneEffectPayload(): OwnedEffectPayload { return this }
}
func currentTableThreeLineConfiguration(effects: OwnedEffectSnapshot, fallback: Bool): Bool {
    if (let Some(effect) <- effects.winner(tableThreeLineConfigurationKey)) {
        if (let value: TableThreeLineConfigurationValue <- effect.payload) { return value.enabled }
    }
    return fallback
}
public func setTableThreeLineConfiguration(session: DocumentEditingSession, enabled: Bool): EditingDocumentSnapshot {
    return session.publishSemanticChanges(session.versions.sourceVersion, { context =>
        let previous = context.effects.peek(tableThreeLineConfigurationKey)
        let owner = previous.map({ value => value.ownerId }) ?? context.session.allocateNodeId()
        context.effects.replay(owner, [OwnedSemanticEffect(owner, tableThreeLineConfigurationKey,
            TableThreeLineConfigurationValue(enabled), 0)])
        []
    })
}
