package mermaid4cj.core

import std.collection.{HashMap, ArrayList}

public enum MermaidConfigOrigin {
    Host | Frontmatter | Init(Int64) | Wrap | Body
}

public class MermaidConfigDeclaration {
    public MermaidConfigDeclaration(public let origin: MermaidConfigOrigin, public let declaredPath: String,
        public let span!: ?MermaidSourceSpan = None) {}
}

internal func mermaidDeclarationKey(declarations: HashMap<String, MermaidConfigDeclaration>, config: MermaidConfig,
    geometry: Bool): String {
    let names = ArrayList<String>()
    for ((name, _) in declarations) {
        if (!geometry || mermaidGeometryDeclaration(name, config)) {
            names.add(name)
        }
    }
    var i: Int64 = 0
    while (i < names.size) {
        var j = i + 1;
        while (j < names.size) {
            if (names[j] < names[i]) {
                let temporary = names[i];
                names[i] = names[j]
                names[j] = temporary
            };
            j++
        };
        i++
    }
    var key = "";
    for (name in names) {
        key += mermaidConfigField(name)
    };
    return key
}
