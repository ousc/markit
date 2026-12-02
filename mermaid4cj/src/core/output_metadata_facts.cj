package mermaid4cj.core

// Shared pure facts for physical selector topology and the SVG envelope.
// Presence is an Optional fact: an explicit empty accTitle still emits its
// empty root title and clears fallback. Plain caller text bypasses wire decode.
protected func mermaidOutputMetadataPlan(options: MermaidRenderOptions, fallbackTitle!: ?String = None<String>): (?String,
    ?String) {
    let preferred = if (let Some(context) <- options.sourceContext) {
        if (context.metadata.accTitle.isSome()) {
            context.metadata.accTitle.map({value => mermaidMetadataPlainText(value)})
        } else {
            options.title
        }
    } else {
        options.title
    }
    let title = if (preferred.isSome()) {
        preferred
    } else {
        fallbackTitle.map({value => mermaidMetadataLiteralText(value)})
    }
    let description = options.sourceContext.flatMap({
        context => context.metadata.accDescription.map({value => mermaidMetadataPlainText(value)})
    })
    return (title, description)
}

protected func mermaidOutputMetadataId(prefix: String): String {
    let digits = "0123456789abcdef";
    let out = StringBuilder("mmd-a11y-")
    for (byte in prefix.toArray()) {
        let high = Int64(byte / 16);
        let low = Int64(byte % 16)
        out.append(digits[high..high + 1]);
        out.append(digits[low..low + 1])
    }
    return out.toString()
}
