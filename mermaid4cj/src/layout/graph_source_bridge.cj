package mermaid4cj.layout

import std.math.floor

// Typed numeric bridge only. Source parsing/schema diagnostics remain with05;
// this helper does not accept or legitimize invalid source strings.
// ELK's fractional/non-finite/Int32-overflow numeric property falls back to an
// unbounded domain; nonpositive integers clamp to one. Never truncate 2.5 to2.
public func graphSourceLayerBound(value: Float64, domainNodeCount: Int64): Int64 {
    let unbounded = if (domainNodeCount > 0) {
        domainNodeCount
    } else {
        1
    }
    if (!graphFinite(value) || value < -2147483648.0 || value > 2147483647.0) {
        return unbounded
    }
    if (floor(value) != value) {
        return unbounded
    }
    if (value <= 0.0) {
        return 1
    }
    // Clamp before conversion; huge finite values cannot overflow Int64.
    if (value >= Float64(unbounded)) {
        return unbounded
    }
    return Int64(value)
}
