package mermaid4cj.tests
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.{mermaidIsCssColorSyntax, MermaidStyleResolver, MermaidRenderOptions, MermaidStyleElement}
@Test
@Tag[MermaidColorSyntax]
class MermaidColorSyntaxTests {
    @TestCase
    func matchesActualChromeWordAndFunctionSyntaxControls() {
        let values = ["aliceblue", "antiquewhite", "aqua", "aquamarine", "azure", "beige", "bisque", "black", "blanchedalmond", "blue", "blueviolet", "brown", "burlywood", "cadetblue", "chartreuse", "chocolate", "coral", "cornflowerblue", "cornsilk", "crimson", "cyan", "darkblue", "darkcyan", "darkgoldenrod", "darkgray", "darkgreen", "darkgrey", "darkkhaki", "darkmagenta", "darkolivegreen", "darkorange", "darkorchid", "darkred", "darksalmon", "darkseagreen", "darkslateblue", "darkslategray", "darkslategrey", "darkturquoise", "darkviolet", "deeppink", "deepskyblue", "dimgray", "dimgrey", "dodgerblue", "firebrick", "floralwhite", "forestgreen", "fuchsia", "gainsboro", "ghostwhite", "gold", "goldenrod", "gray", "green", "greenyellow", "grey", "honeydew", "hotpink", "indianred", "indigo", "ivory", "khaki", "lavender", "lavenderblush", "lawngreen", "lemonchiffon", "lightblue", "lightcoral", "lightcyan", "lightgoldenrodyellow", "lightgray", "lightgreen", "lightgrey", "lightpink", "lightsalmon", "lightseagreen", "lightskyblue", "lightslategray", "lightslategrey", "lightsteelblue", "lightyellow", "lime", "limegreen", "linen", "magenta", "maroon", "mediumaquamarine", "mediumblue", "mediumorchid", "mediumpurple", "mediumseagreen", "mediumslateblue", "mediumspringgreen", "mediumturquoise", "mediumvioletred", "midnightblue", "mintcream", "mistyrose", "moccasin", "navajowhite", "navy", "oldlace", "olive", "olivedrab", "orange", "orangered", "orchid", "palegoldenrod", "palegreen", "paleturquoise", "palevioletred", "papayawhip", "peachpuff", "peru", "pink", "plum", "powderblue", "purple", "rebeccapurple", "red", "rosybrown", "royalblue", "saddlebrown", "salmon", "sandybrown", "seagreen", "seashell", "sienna", "silver", "skyblue", "slateblue", "slategray", "slategrey", "snow", "springgreen", "steelblue", "tan", "teal", "thistle", "tomato", "turquoise", "violet", "wheat", "white", "whitesmoke", "yellow", "yellowgreen", "transparent", "currentcolor", "inherit", "initial", "unset", "revert", "accentcolor", "accentcolortext", "activetext", "buttonborder", "buttonface", "buttontext", "canvas", "canvastext", "field", "fieldtext", "graytext", "highlight", "highlighttext", "linktext", "mark", "marktext", "selecteditem", "selecteditemtext", "visitedtext", "activeborder", "activecaption", "appworkspace", "background", "buttonhighlight", "buttonshadow", "captiontext", "inactiveborder", "inactivecaption", "inactivecaptiontext", "infobackground", "infotext", "menu", "menutext", "scrollbar", "threeddarkshadow", "threedface", "threedhighlight", "threedlightshadow", "threedshadow", "window", "windowframe", "windowtext", "revert-layer", "Another Group", "Group1", "mystery", "none", "#abc", "#1234", "#12abef", "#12abef89", "#12", "#ggg", " rgb(220,240,255) ", "rgb(34,56,0)", "RGBA(1,2,3,.5)", "hsl(120,50%,50%)", "hsla(120,50%,50%,.5)", "rgb(1 2 3)", "rgb(1% 2 3)", "rgb(1%,2,3)", "hsl(120 50 50)", "rgb(none 0 0 / none)", "rgba(1,2,3,none)", "rgb(1 2 3 4)", "rgb(1 2 3 / 50%)", "rgb(1,2,3 / .5)", "rgb(1,2)", "hsl(1px 50% 50%)", "hsl(1turn 20% 30% / 20%)", "hsl(400grad 20% 30%)", "rgb(calc(1 + 2) 0 0)", "rgb(calc(1+2) 0 0)", "rgb(calc(100% - 10%) 0% 0%)", "rgb(var(--channels))", "rgb(foo var(--channels))", "var(--x)", "var(--x, red)", "VAR(--日本語)", "var(x)", "var(--x,)", "var(--)", "var(--x) red", "foo(var(--x))", "var(--x);red", "var(--x)!important", "var(--x,;)", "rgb(1/**/2/**/3)", "rgb(1+2+3)", "red/**/", "r/**/ed", "rgb/**/(1,2,3)", "rgb(1e999 0 0)", "rgb(-20 260 10)", "hsl(-.5turn 150% -20%)"]
        let expected = [true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, false, false, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, false, false, false, false, true, true, true, true, false, false, true, true, true, true, true, true, false, false, true, true, false, false, true, false, false, false, true, true, true, false, true, true, true, true, true, true, false, true, false, true, true, false, false, false, true, true, true, false, false, true, true, true]
        for (i in 0..values.size) {
            let actual = mermaidIsCssColorSyntax(values[i])
            if (actual != expected[i]) {
                println("CSS color syntax mismatch index=${i} value=" + values[i] + " actual=${actual} expected=${expected[i]}")
            }
            @Expect(actual, expected[i])
        }
        @Expect(mermaidIsCssColorSyntax("fovar(--x)"), false)
        @Expect(mermaidIsCssColorSyntax("rgb(fovar(--x))"), false)
        @Expect(mermaidIsCssColorSyntax("rgb(foo var(--x))"), true)
        // The same four fixed Chrome inputs now pass through the actual
        // declaration cascade, rather than only the syntax predicate.
        let controls=["rgb(1% 2 3)","hsl(120 50 50)","rgb(none 0 0 / none)","var(--x,;)"]
        let accepted=[false,true,true,false]
        let resolver=MermaidStyleResolver(MermaidRenderOptions().withCssVariables(true))
        for(i in 0..controls.size){
            let style=resolver.resolve(MermaidStyleElement("text"),inlineStyle:"fill:red;fill:"+controls[i])
            @Expect(style.properties["fill"],if(accepted[i]){controls[i]}else{"red"})
            @Expect(style.unpositionedWarnings.size,if(accepted[i]){0}else{1})
            @Expect(style.diagnostics.size,0)
        }
        @Expect(resolver.resolve(MermaidStyleElement("path"),inlineStyle:"fill:none;stroke:none").properties["fill"],"none")
    }
}
