package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor
import mermaid4cj.{MermaidRenderer, MermaidRenderCache}

@Test
class MermaidOutputColorValueTests {
    @TestCase
    func tokenColorChecksPreserveEscapesCommentsAndUnresolvedExtensions() {
        for (value in ["red", "ReD", "#abc", "#abcd", "#aabbcc", "#aabbccdd", "rgb(12, 34, 56)",
            "rgb(12 34 56 / 50%)", "hsl(120 50% 50%)", "transparent",
            "red/*</style><script type=application/json>INERT</script>*/", "#f00/**/", "r\\65 d",
            "rgb(1/**/2/**/3)", "rgb(calc(1 + 2) 0 0)", "rgb(1e999 0 0)", "red/*\u{1}*/", "none",
            "oklch(50% .2 120)", "lab(50% 10 20)", "color(display-p3 1 0 0)",
            "color-mix(in srgb, red 40%, blue)"]) {
            @Expect(mermaidOutputColorStatus(value), 1)
        }
        for (value in ["r/**/ed", "rgb/**/(1,2,3)", "rgb(calc(1/**/+2) 0 0)",
            "</style><script type=application/json>INERT</script>", "red;stroke:blue", "red}body{color:blue",
            "url(javascript:INERT)", "rgb(1 2)", "lab(1)", "var(x)", "var(--)", "var(\"--x\")"]) { @Expect(mermaidOutputColorStatus(value), -1) }
        for (value in ["var(--author, red)", "var(--作者, #135724)", "currentColor", "inherit", "light-dark(white, black)",
            "var(--a, </style><script type=application/json>INERT</script>)"]) {
            @Expect(mermaidOutputColorStatus(value), 0)
        }
        @Expect(mermaidIsOutputColorKey("mainBkg"), false)
        @Expect(mermaidIsOutputColorKey("cScale1"), true)
        @Expect(mermaidIsOutputColorKey("pie8"), true)
        @Expect(mermaidIsOutputColorKey("fontFamily"), false)
        @Expect(mermaidIsOutputColorKey("fontSize"), false)
        @Expect(mermaidIsOutputColorKey("darkMode"), false)
    }
    @TestCase
    func cssColorSerializationKeepsTokenBoundariesAndEscapesStrings() {
        @Expect(mermaidCssColorText("red/*</style><script>INERT</script>*/"), "red")
        @Expect(mermaidCssColorText("#f00/**/"), "#f00")
        @Expect(mermaidCssColorText("r\\65 d"), "red")
        @Expect(mermaidCssColorText("r/**/ed"), "r/**/ed")
        @Expect(mermaidCssColorText("rgb(1/**/2/**/3)"), "rgb(1/**/2/**/3)")
        let quoted = mermaidCssColorText("var(--a, \"\\< & ]]>\")")
        @Expect(quoted.contains("<"), false)
        @Expect(quoted.contains(">"), false)
        @Expect(quoted.contains("&"), false)
        @Expect(mermaidCssColorText("var(--a, </style><script type=application/json>INERT</script>)").contains("<"), false)
    }


}
