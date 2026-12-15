package seajson

import std.collection.ArrayList

/// Controls the level of diagnostic detail maintained during JSON parsing.
///
/// - FullDiagnostics: Tracks line, column, and JSON path for detailed error messages.
///   This is the default and safest mode. All error messages include precise position
///   and path information.
///
/// - LightDiagnostics: Skips line/column tracking and path building to reduce
///   hot-path overhead. Error messages still include the byte offset but lose
///   line/column and path detail.
///
/// LightDiagnostics is useful when you trust the input and only need parse success
/// vs failure, without sacrificing parse throughput.
public enum DiagnosticStrategy {
    | FullDiagnostics
    | LightDiagnostics
}

// ============================================================================
// JsonReadOptions - Reader tuning and future performance hooks
// ============================================================================
//
// JsonReadOptions keeps parser behavior, key interning, and buffer pooling
// behind one public entry so callers can evolve from strict parsing to more
// performance-oriented setups without changing parser internals.
//
// The current implementation supports:
//   - read feature flags
//   - optional object-key interning via StringPool
//   - optional escape-buffer reuse via JsonBufferPool
//   - objectIndex minimum field threshold (OD-I1)
//   - diagnostic strategy (OD-P1): light vs full diagnostics
//
// ============================================================================

public class JsonReadOptions {
    public let features: ArrayList<JsonReadFeature>
    public let internObjectKeys: Bool
    public let useBufferPool: Bool
    public let keyPool: StringPool
    public let bufferPool: JsonBufferPool
    public let objectIndexMinFields: Int64
    public let diagnosticStrategy: DiagnosticStrategy

    public init() {
        this.features = ArrayList<JsonReadFeature>()
        this.internObjectKeys = false
        this.useBufferPool = false
        this.keyPool = defaultStringPool
        this.bufferPool = defaultBufferPool
        this.objectIndexMinFields = DEFAULT_OBJECT_INDEX_MIN_FIELDS
        this.diagnosticStrategy = FullDiagnostics
    }

    public init(features!: ArrayList<JsonReadFeature>) {
        this.features = features
        this.internObjectKeys = false
        this.useBufferPool = false
        this.keyPool = defaultStringPool
        this.bufferPool = defaultBufferPool
        this.objectIndexMinFields = DEFAULT_OBJECT_INDEX_MIN_FIELDS
        this.diagnosticStrategy = FullDiagnostics
    }

    public init(
        features!: ArrayList<JsonReadFeature>,
        internObjectKeys!: Bool,
        useBufferPool!: Bool,
        keyPool!: StringPool,
        bufferPool!: JsonBufferPool
    ) {
        this.features = features
        this.internObjectKeys = internObjectKeys
        this.useBufferPool = useBufferPool
        this.keyPool = keyPool
        this.bufferPool = bufferPool
        this.objectIndexMinFields = DEFAULT_OBJECT_INDEX_MIN_FIELDS
        this.diagnosticStrategy = FullDiagnostics
    }

    public init(
        features!: ArrayList<JsonReadFeature>,
        internObjectKeys!: Bool,
        useBufferPool!: Bool,
        keyPool!: StringPool,
        bufferPool!: JsonBufferPool,
        objectIndexMinFields!: Int64
    ) {
        this.features = features
        this.internObjectKeys = internObjectKeys
        this.useBufferPool = useBufferPool
        this.keyPool = keyPool
        this.bufferPool = bufferPool
        this.objectIndexMinFields = objectIndexMinFields
        this.diagnosticStrategy = FullDiagnostics
    }

    /// Construct with explicit diagnostic strategy.
    public init(
        features!: ArrayList<JsonReadFeature>,
        internObjectKeys!: Bool,
        useBufferPool!: Bool,
        keyPool!: StringPool,
        bufferPool!: JsonBufferPool,
        objectIndexMinFields!: Int64,
        diagnosticStrategy!: DiagnosticStrategy
    ) {
        this.features = features
        this.internObjectKeys = internObjectKeys
        this.useBufferPool = useBufferPool
        this.keyPool = keyPool
        this.bufferPool = bufferPool
        this.objectIndexMinFields = objectIndexMinFields
        this.diagnosticStrategy = diagnosticStrategy
    }

    /// Returns a copy with the given diagnostic strategy.
    /// Convenience for callers who want to override diagnostics
    /// after constructing with defaults.
    public func withDiagnostic(strategy: DiagnosticStrategy): JsonReadOptions {
        JsonReadOptions(
            features: this.features,
            internObjectKeys: this.internObjectKeys,
            useBufferPool: this.useBufferPool,
            keyPool: this.keyPool,
            bufferPool: this.bufferPool,
            objectIndexMinFields: this.objectIndexMinFields,
            diagnosticStrategy: strategy
        )
    }
}
