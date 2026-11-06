package markit.core.render

import seajson.JsonWriter
import markit.core.editing.SourceCoordinate

private func writeSourcePosition(w: JsonWriter, position: SourceCoordinate): Unit {
    w.beginObject().name("byteOffset").value(position.byteOffset)
        .name("utf16Offset").value(position.utf16Offset).name("line").value(position.line)
        .name("utf16Column").value(position.utf16Column).endObject()
}

// The caller supplies coordinates from its captured snapshot, never a mutable
// store's current source. Missing/synthetic boundaries grant no exact range.
public func writeSourceRange(w: JsonWriter, version: Int64, start: ?SourceCoordinate, end: ?SourceCoordinate): Unit {
    if (let Some(a) <- start) { if (let Some(b) <- end) {
        if (a.byteOffset > b.byteOffset) { return }
        w.name("sourceRange").beginObject().name("version").value(version).name("start")
        writeSourcePosition(w, a); w.name("end"); writeSourcePosition(w, b); w.endObject()
    } }
}

public func writeSourceDamage(w: JsonWriter, changes: Array<(Int64, Int64, Int64, Int64, Int64, Int64, Int64)>): Unit {
    w.name("sourceDamage").beginArray()
    for ((version, start, end, start16, end16, inserted, inserted16) in changes) {
        w.beginArray().value(version).value(start).value(end).value(start16).value(end16).value(inserted).value(inserted16).endArray()
    }
    w.endArray()
}
