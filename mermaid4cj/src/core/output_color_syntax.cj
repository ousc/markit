package mermaid4cj.core

import std.collection.ArrayList

// The syntax consumer shares the canonical token and color grammar authority;
// an accepted CSS color need not have enough facts for literal paint conversion.
protected func mermaidIsCssColorSyntax(value: String): Bool {
    if (mermaidCssKeyword(value) == Some("none")) {
        return false
    }
    let tokens = mermaidCssTokens(value)
    let stack = ArrayList<String>()
    var variable = false
    for (token in tokens) {
        if (token.kind == MermaidCssTokenKind.Function) {
            let name = token.value.toAsciiLower()
            stack.add(name)
            if (name == "var") {
                variable = true
            }
        } else if (token.kind == MermaidCssTokenKind.Delimiter) {
            if (["(", "[", "{"].contains(token.value)) {
                stack.add(token.value)
            } else if ([")", "]", "}"].contains(token.value)) {
                if (!stack.isEmpty()) {
                    stack.remove(at: stack.size - 1)
                }
            } else if ((token.value == ";" || token.value == "!") && (stack.isEmpty() || stack[stack.size - 1] == "var")) {
                return false
            }
        }
    }
    if (variable) {
        return mermaidOutputColorStatus(value) >= 0
    }
    return MermaidStaticColorParser(value, MermaidStaticColorFacts()).syntax()
}
