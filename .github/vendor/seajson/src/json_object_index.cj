package seajson

import std.collection.{ArrayList, HashMap}

// ============================================================================
// JsonObjectIndex - O(1) object field access helpers
// ============================================================================
//
// SeaJson keeps object entries in insertion order for compact DOM storage and
// stable serialization. When the same object is queried multiple times, a
// secondary index can amortize repeated field scans.
//
// These helpers intentionally preserve the current `jsonField*` semantics for
// duplicate keys: the first matching field wins.
//
// == Lazy Build with Threshold (OD-I1) ==
//
// The HashMap index is NOT built eagerly. It is only built on the first query
// call AND only when the object has at least `minFields` entries. For small
// objects (fewer fields than the threshold), queries fall back to linear scan
// — the build cost is simply not worth it.
//
// The default threshold is 16 fields. Tune via `JsonReadOptions.objectIndexMinFields`.
//
// ============================================================================

/// Default minimum object field count before building a HashMap index.
/// Objects with fewer fields use linear scan — no memory overhead, no build cost.
public let DEFAULT_OBJECT_INDEX_MIN_FIELDS: Int64 = 16

/// Index for repeated lookups on a JsonValue object.
public class JsonObjectIndex {
    private let entries: ArrayList<(String, JsonValue)>
    private var fields: ?HashMap<String, JsonValue>
    private let minFields: Int64
    private var built: Bool

    /// Create an index that will build lazily (on first query) if entries.size >= minFields.
    public init(entries: ArrayList<(String, JsonValue)>) {
        this.entries = entries
        this.fields = None
        this.minFields = DEFAULT_OBJECT_INDEX_MIN_FIELDS
        this.built = false
    }

    /// Create an index with a custom minimum-field threshold.
    public init(entries: ArrayList<(String, JsonValue)>, minFields!: Int64) {
        this.entries = entries
        this.fields = None
        this.minFields = minFields
        this.built = false
    }

    /// Ensure the HashMap index is built (if threshold is met).
    private func ensureBuilt(): Unit {
        if (!built) {
            built = true
            if (entries.size >= minFields) {
                let map = HashMap<String, JsonValue>()
                var i: Int64 = 0
                while (i < entries.size) {
                    let (key, value) = entries[i]
                    match (map.get(key)) {
                        case Some(_) => ()
                        case None => map[key] = value
                    }
                    i += 1
                }
                fields = Some(map)
            }
        }
    }

    /// Number of unique keys in this index.
    /// For objects below the threshold, returns the entry count (may include duplicate keys).
    public func size(): Int64 {
        ensureBuilt()
        match (fields) {
            case Some(map) => map.size
            case None => entries.size
        }
    }

    /// Check if a key exists in the index.
    public func contains(key: String): Bool {
        ensureBuilt()
        match (fields) {
            case Some(map) =>
                match (map.get(key)) {
                    case Some(_) => true
                    case None => false
                }
            case None =>
                var i: Int64 = 0
                while (i < entries.size) {
                    let (k, _) = entries[i]
                    if (k == key) { return true }
                    i += 1
                }
                false
        }
    }

    /// Get a field value by key.
    public func field(key: String): ?JsonValue {
        ensureBuilt()
        match (fields) {
            case Some(map) => map.get(key)
            case None =>
                var i: Int64 = 0
                while (i < entries.size) {
                    let (k, v) = entries[i]
                    if (k == key) { return Some(v) }
                    i += 1
                }
                None
        }
    }

    /// Get a string field value by key.
    public func stringField(key: String): ?String {
        match (field(key)) {
            case Some(JsonStrVal(s)) => Some(s)
            case _ => None
        }
    }

    /// Get an Int64 field value by key.
    public func intField(key: String): ?Int64 {
        match (field(key)) {
            case Some(JsonIntVal(n)) => Some(n)
            case Some(JsonInt32Val(n)) => Some(Int64(n))
            case _ => None
        }
    }

    /// Get an Int32 field value by key.
    public func int32Field(key: String): ?Int32 {
        match (field(key)) {
            case Some(JsonInt32Val(n)) => Some(n)
            case Some(JsonIntVal(n)) => Some(Int32(n))
            case _ => None
        }
    }

    /// Get a Float64 field value by key.
    public func floatField(key: String): ?Float64 {
        match (field(key)) {
            case Some(JsonFloatVal(f)) => Some(f)
            case Some(JsonIntVal(n)) => Some(Float64(n))
            case Some(JsonInt32Val(n)) => Some(Float64(n))
            case _ => None
        }
    }

    /// Get a Bool field value by key.
    public func boolField(key: String): ?Bool {
        match (field(key)) {
            case Some(JsonBoolVal(b)) => Some(b)
            case _ => None
        }
    }

    /// Get an object field by key, returning None if the field is not an object.
    public func objectField(key: String): ?JsonValue {
        let result = field(key)
        match (result) {
            case Some(JsonObjVal(_)) => result
            case _ => None
        }
    }

    /// Get an array field by key, returning None if the field is not an array.
    public func arrayField(key: String): ?JsonValue {
        let result = field(key)
        match (result) {
            case Some(JsonArrVal(_)) => result
            case _ => None
        }
    }

    /// Create a nested object index for a field, if the field is an object.
    public func nestedObjectIndex(key: String): ?JsonObjectIndex {
        match (field(key)) {
            case Some(JsonObjVal(entries)) => Some(JsonObjectIndex(entries, minFields: minFields))
            case _ => None
        }
    }
}

/// Index for repeated lookups on a JsonValueView object.
public class JsonObjectViewIndex {
    private let entries: ArrayList<(StringView, JsonValueView)>
    private var fields: ?HashMap<String, JsonValueView>
    private let minFields: Int64
    private var built: Bool

    /// Create a view index that will build lazily (on first query) if entries.size >= minFields.
    public init(entries: ArrayList<(StringView, JsonValueView)>) {
        this.entries = entries
        this.fields = None
        this.minFields = DEFAULT_OBJECT_INDEX_MIN_FIELDS
        this.built = false
    }

    /// Create a view index with a custom minimum-field threshold.
    public init(entries: ArrayList<(StringView, JsonValueView)>, minFields!: Int64) {
        this.entries = entries
        this.fields = None
        this.minFields = minFields
        this.built = false
    }

    /// Ensure the HashMap index is built (if threshold is met).
    private func ensureBuilt(): Unit {
        if (!built) {
            built = true
            if (entries.size >= minFields) {
                let map = HashMap<String, JsonValueView>()
                var i: Int64 = 0
                while (i < entries.size) {
                    let (keyView, value) = entries[i]
                    let key = keyView.toString()
                    match (map.get(key)) {
                        case Some(_) => ()
                        case None => map[key] = value
                    }
                    i += 1
                }
                fields = Some(map)
            }
        }
    }

    /// Number of unique keys in this index.
    public func size(): Int64 {
        ensureBuilt()
        match (fields) {
            case Some(map) => map.size
            case None => entries.size
        }
    }

    /// Check if a key exists in the index.
    public func contains(key: String): Bool {
        ensureBuilt()
        match (fields) {
            case Some(map) =>
                match (map.get(key)) {
                    case Some(_) => true
                    case None => false
                }
            case None =>
                var i: Int64 = 0
                while (i < entries.size) {
                    let (k, _) = entries[i]
                    if (k.toString() == key) { return true }
                    i += 1
                }
                false
        }
    }

    /// Get a field value by key.
    public func field(key: String): ?JsonValueView {
        ensureBuilt()
        match (fields) {
            case Some(map) => map.get(key)
            case None =>
                var i: Int64 = 0
                while (i < entries.size) {
                    let (k, v) = entries[i]
                    if (k.toString() == key) { return Some(v) }
                    i += 1
                }
                None
        }
    }

    /// Get a string field value by key.
    public func stringField(key: String): ?StringView {
        match (field(key)) {
            case Some(JsonStrViewVal(sv)) => Some(sv)
            case _ => None
        }
    }

    /// Get an Int64 field value by key.
    public func intField(key: String): ?Int64 {
        match (field(key)) {
            case Some(JsonIntViewVal(n)) => Some(n)
            case Some(JsonInt32ViewVal(n)) => Some(Int64(n))
            case _ => None
        }
    }

    /// Get an Int32 field value by key.
    public func int32Field(key: String): ?Int32 {
        match (field(key)) {
            case Some(JsonInt32ViewVal(n)) => Some(n)
            case Some(JsonIntViewVal(n)) => Some(Int32(n))
            case _ => None
        }
    }

    /// Get a Float64 field value by key.
    public func floatField(key: String): ?Float64 {
        match (field(key)) {
            case Some(JsonFloatViewVal(f)) => Some(f)
            case Some(JsonIntViewVal(n)) => Some(Float64(n))
            case Some(JsonInt32ViewVal(n)) => Some(Float64(n))
            case _ => None
        }
    }

    /// Get a Bool field value by key.
    public func boolField(key: String): ?Bool {
        match (field(key)) {
            case Some(JsonBoolViewVal(b)) => Some(b)
            case _ => None
        }
    }

    /// Get an object field by key, returning None if the field is not an object.
    public func objectField(key: String): ?JsonValueView {
        let result = field(key)
        match (result) {
            case Some(JsonObjViewVal(_)) => result
            case _ => None
        }
    }

    /// Get an array field by key, returning None if the field is not an array.
    public func arrayField(key: String): ?JsonValueView {
        let result = field(key)
        match (result) {
            case Some(JsonArrViewVal(_)) => result
            case _ => None
        }
    }

    /// Create a nested object view index for a field, if the field is an object.
    public func nestedObjectIndex(key: String): ?JsonObjectViewIndex {
        match (field(key)) {
            case Some(JsonObjViewVal(entries)) => Some(JsonObjectViewIndex(entries, minFields: minFields))
            case _ => None
        }
    }
}

/// Build an object index for a JsonValue object.
public func jsonBuildObjectIndex(v: JsonValue): ?JsonObjectIndex {
    match (v) {
        case JsonObjVal(entries) => Some(JsonObjectIndex(entries))
        case _ => None
    }
}

/// Build an object index for a JsonValue object with custom threshold.
public func jsonBuildObjectIndex(v: JsonValue, options: JsonReadOptions): ?JsonObjectIndex {
    match (v) {
        case JsonObjVal(entries) => Some(JsonObjectIndex(entries, minFields: options.objectIndexMinFields))
        case _ => None
    }
}

/// Build an object view index for a JsonValueView object.
public func jsonBuildObjectViewIndex(v: JsonValueView): ?JsonObjectViewIndex {
    match (v) {
        case JsonObjViewVal(entries) => Some(JsonObjectViewIndex(entries))
        case _ => None
    }
}

/// Build an object view index for a JsonValueView object with custom threshold.
public func jsonBuildObjectViewIndex(v: JsonValueView, options: JsonReadOptions): ?JsonObjectViewIndex {
    match (v) {
        case JsonObjViewVal(entries) => Some(JsonObjectViewIndex(entries, minFields: options.objectIndexMinFields))
        case _ => None
    }
}
