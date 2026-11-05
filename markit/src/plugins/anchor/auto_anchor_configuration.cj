package markit.plugins.anchor

import markit.core.editing.{OwnedEffectPayload, OwnedSemanticEffect}
import markit.core.incremental.{DocumentEditingSession, EditingDocumentSnapshot}
import markit.core.session.OwnedEffectSnapshot

private let autoAnchorConfigurationKey = "standard.auto-anchor.configuration"

private class AutoAnchorConfigurationValue <: OwnedEffectPayload {
    let config: AutoAnchorConfig
    AutoAnchorConfigurationValue(value: AutoAnchorConfig) {
        config = AutoAnchorConfig(list: value.list, code: value.code, math: value.math,
            table: value.table, block: value.block)
    }
    public func cloneEffectPayload(): OwnedEffectPayload { return AutoAnchorConfigurationValue(config) }
}

// The current immutable document effect remains authoritative after any old
// syntax checkpoint is restored. Full/stream keep their constructor config.
func currentAutoAnchorConfiguration(effects: OwnedEffectSnapshot, fallback: AutoAnchorConfig): AutoAnchorConfig {
    if (let Some(effect) <- effects.winner(autoAnchorConfigurationKey)) {
        if (let value: AutoAnchorConfigurationValue <- effect.payload) { return value.config }
    }
    return fallback
}

public func setAutoAnchorConfiguration(session: DocumentEditingSession,
    config: AutoAnchorConfig): EditingDocumentSnapshot {
    let next = AutoAnchorConfigurationValue(config)
    return session.publishSemanticChanges(session.versions.sourceVersion, { context =>
        let previous = context.effects.peek(autoAnchorConfigurationKey)
        let owner = previous.map({ value => value.ownerId }) ?? context.session.allocateNodeId()
        context.effects.replay(owner, [OwnedSemanticEffect(owner, autoAnchorConfigurationKey, next, 0)])
        []
    })
}
