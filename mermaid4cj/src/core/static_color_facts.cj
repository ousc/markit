package mermaid4cj.core

import std.collection.{ArrayList, HashMap}

// Pure, request-local inputs. No implicit host/theme state is sampled here.
protected class MermaidStaticColorFacts {
    protected let currentColor: ?String
    protected let dark: ?Bool
    private let suppliedSystemColors: HashMap<String, String>
    protected MermaidStaticColorFacts(currentColor!: ?String = None, dark!: ?Bool = None,
        systemColors!: HashMap<String, String> = HashMap<String, String>()) {
        this.currentColor = currentColor
        this.dark = dark
        suppliedSystemColors = HashMap<String, String>()
        for ((name, value) in systemColors) {
            suppliedSystemColors[name.toAsciiLower()] = value
        }
    }
    protected prop systemColors: HashMap<String, String> {
        get() {
            return suppliedSystemColors.clone()
        }
    }
}

protected class MermaidStaticColorResult {
    protected let rgba: ?String
    protected let valid: Bool
    protected let requiresFacts: Bool
    protected let reason: String
    protected MermaidStaticColorResult(rgba: ?String, valid: Bool, requiresFacts: Bool, reason: String) {
        this.rgba = rgba
        this.valid = valid
        this.requiresFacts = requiresFacts
        this.reason = reason
    }
}
