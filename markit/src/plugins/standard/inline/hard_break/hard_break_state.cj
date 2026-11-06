package markit.plugins.standard.inline.hard_break

import markit.core.session.{SessionState, SessionStateSnapshot, SessionStatePayload, RestorableSessionStateSnapshot}

// The registered legacy state is intentionally empty; its complete snapshot
// restores that exact empty value rather than advertising an opaque name only.
private class HardBreakStatePayload <: SessionStatePayload {
    public prop fingerprint: String { get() { return "standard.hard-break.empty.v1" } }
    public func detachedCopy(): SessionStatePayload { return this }
}
public class HardBreakState <: SessionState {
    public func reset(): Unit {}
    public prop supportsStateRestore: Bool { get() { return true } }
    public func snapshot(): SessionStateSnapshot {
        return RestorableSessionStateSnapshot("HardBreakPlugin.enabled", 0,
            "standard.hard-break.empty.v1", HardBreakStatePayload())
    }
    public func restoreSnapshot(saved: SessionStateSnapshot): Bool {
        return saved.dynamicName == "HardBreakPlugin.enabled" && saved.contextFingerprint == "standard.hard-break.empty.v1" &&
            saved.payloadCopy().isSome() && saved.payloadCopy().getOrThrow() is HardBreakStatePayload
    }
}
