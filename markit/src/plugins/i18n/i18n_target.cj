package markit.plugins.i18n

import markit.core.incremental.{DocumentEditingSession, EditingDocumentSnapshot}
import markit.plugins.i18n.config.I18nConfig

// A language request changes the derived view while preserving source syntax.
// The session publishes the immutable projection and owns its independent
// retention lease; callers release the returned snapshot normally.
public func setI18nTargetLanguage(session: DocumentEditingSession, language: String): EditingDocumentSnapshot {
    let before = session.snapshot()
    try {
        let current = before.tree.exportProjection("I18nPlugin")
        if (let Some(projection) <- current) {
            if (let value: I18nExportProjection <- projection) {
                return session.publishProjection(before.tree.version, value.forTarget(language))
            }
        }
        throw IllegalArgumentException("I18nPlugin has no current language projection")
    } finally { before.release() }
}

// The same source-bound projection publication also accepts a changed inherited
// default. Subsequent capture advances this immutable current configuration.
public func setI18nConfiguration(session: DocumentEditingSession, config: I18nConfig): EditingDocumentSnapshot {
    let before = session.snapshot()
    try {
        if (let Some(projection) <- before.tree.exportProjection("I18nPlugin")) {
            if (let value: I18nExportProjection <- projection) {
                return session.publishProjection(before.tree.version, value.forConfiguration(config))
            }
        }
        throw IllegalArgumentException("I18nPlugin has no current language projection")
    } finally { before.release() }
}
