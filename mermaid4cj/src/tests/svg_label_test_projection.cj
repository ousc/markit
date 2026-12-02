package mermaid4cj.tests

import mermaid4cj.core.{MermaidLabelParser, MermaidLabelProfile, MermaidLabelSyntax}

// The fixed SVG serializer splits glyphs into tspan elements. Alias only those
// tag names to the existing HTML span grammar before projecting label text.
internal func mermaidTestSvgLabelText(svg: String): String {
    let aliases = svg.replace("<tspan ", "<span ").replace("<tspan>", "<span>").replace("</tspan>", "</span>")
    return MermaidLabelParser.parse(aliases, MermaidLabelProfile(MermaidLabelSyntax.Plain, html: true)).plainText()
}
