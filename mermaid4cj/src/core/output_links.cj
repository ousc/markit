package mermaid4cj.core

// Input is the grammar/HTML adapter's once-decoded semantic URI, not raw markup.
// This function neither fetches a resource nor executes callback metadata.
public func mermaidSafeHref(value: String): ?String {
    for (rune in value.runes()) {
        let code = UInt32(rune)
        if (code <= 32 || code == 127) {
            return None
        }
    }
    if (value.startsWith("//") || value.startsWith("\\") || value.startsWith("/\\")) {
        return None
    }
    let lower = value.toAsciiLower()
    if (value.contains(":")) {
        if (!(lower.startsWith("https:") || lower.startsWith("http:") || lower.startsWith("mailto:"))) {
            return None
        }
    }
    return Some(value)
}
