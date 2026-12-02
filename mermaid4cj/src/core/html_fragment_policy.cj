package mermaid4cj.core

// DOMPurify3.4.17 literal allowlist adaptation (Apache-2.0 choice).
// Product application requires the preserved-prefix source/license notice.
internal let fragmentAllowedAttributes: Array<String> = ["accent", "accent-height", "accentunder", "accept",
    "accumulate", "action", "additive", "align", "alignment-baseline", "alt", "amplitude", "ascent", "attributename",
    "attributetype", "autocapitalize", "autocomplete", "autopictureinpicture", "autoplay", "azimuth", "background",
    "basefrequency", "baseline-shift", "begin", "bevelled", "bgcolor", "bias", "border", "by", "capture", "cellpadding",
    "cellspacing", "checked", "cite", "class", "clear", "clip", "clip-path", "clip-rule", "clippathunits", "close",
    "color", "color-interpolation", "color-interpolation-filters", "color-profile", "color-rendering", "cols", "colspan",
    "columnalign", "columnlines", "columnspacing", "columnspan", "command", "commandfor", "controls", "controlslist",
    "coords", "crossorigin", "cx", "cy", "d", "datetime", "decoding", "default", "denomalign", "depth",
    "diffuseconstant", "dir", "direction", "disabled", "disablepictureinpicture", "disableremoteplayback", "display",
    "displaystyle", "divisor", "dominant-baseline", "download", "draggable", "dur", "dx", "dy", "edgemode", "elevation",
    "encoding", "enctype", "end", "enterkeyhint", "exponent", "exportparts", "face", "fence", "fill", "fill-opacity",
    "fill-rule", "filter", "filterunits", "flood-color", "flood-opacity", "font-family", "font-size", "font-size-adjust",
    "font-stretch", "font-style", "font-variant", "font-weight", "for", "frame", "fx", "fy", "g1", "g2", "glyph-name",
    "glyphref", "gradienttransform", "gradientunits", "headers", "height", "hidden", "high", "href", "hreflang", "id",
    "image-rendering", "in", "in2", "inert", "inputmode", "integrity", "intercept", "ismap", "k", "k1", "k2", "k3", "k4",
    "kernelmatrix", "kernelunitlength", "kerning", "keypoints", "keysplines", "keytimes", "kind", "label", "lang",
    "largeop", "length", "lengthadjust", "letter-spacing", "lighting-color", "linethickness", "list", "loading", "local",
    "loop", "low", "lquote", "lspace", "marker-end", "marker-mid", "marker-start", "markerheight", "markerunits",
    "markerwidth", "mask", "mask-type", "maskcontentunits", "maskunits", "mathbackground", "mathcolor", "mathsize",
    "mathvariant", "max", "maxlength", "maxsize", "media", "method", "min", "minlength", "minsize", "mode",
    "movablelimits", "multiple", "muted", "name", "nonce", "noshade", "notation", "novalidate", "nowrap", "numalign",
    "numoctaves", "offset", "opacity", "open", "operator", "optimum", "order", "orient", "orientation", "origin",
    "overflow", "paint-order", "part", "path", "pathlength", "pattern", "patterncontentunits", "patterntransform",
    "patternunits", "placeholder", "playsinline", "pointer-events", "points", "popover", "popovertarget",
    "popovertargetaction", "poster", "preload", "preservealpha", "preserveaspectratio", "primitiveunits", "pubdate", "r",
    "radiogroup", "radius", "readonly", "refx", "refy", "rel", "repeatcount", "repeatdur", "required", "restart",
    "result", "rev", "reversed", "role", "rotate", "rowalign", "rowlines", "rows", "rowspacing", "rowspan", "rquote",
    "rspace", "rx", "ry", "scale", "scope", "scriptlevel", "scriptminsize", "scriptsizemultiplier", "seed", "selected",
    "selection", "separator", "separators", "shape", "shape-rendering", "size", "sizes", "slope", "slot", "span",
    "specularconstant", "specularexponent", "spellcheck", "spreadmethod", "src", "srclang", "srcset", "start",
    "startoffset", "stddeviation", "step", "stitchtiles", "stop-color", "stop-opacity", "stretchy", "stroke",
    "stroke-dasharray", "stroke-dashoffset", "stroke-linecap", "stroke-linejoin", "stroke-miterlimit", "stroke-opacity",
    "stroke-width", "style", "subscriptshift", "summary", "supscriptshift", "surfacescale", "symmetric",
    "systemlanguage", "tabindex", "tablevalues", "targetx", "targety", "text-anchor", "text-decoration",
    "text-orientation", "text-rendering", "textlength", "title", "transform", "transform-origin", "translate", "type",
    "u1", "u2", "unicode", "usemap", "valign", "value", "values", "vector-effect", "version", "vert-adv-y",
    "vert-origin-x", "vert-origin-y", "viewbox", "visibility", "voffset", "width", "word-spacing", "wrap",
    "writing-mode", "x", "x1", "x2", "xchannelselector", "xlink:href", "xlink:title", "xml:id", "xml:space", "xmlns",
    "xmlns:xlink", "y", "y1", "y2", "ychannelselector", "z", "zoomandpan"]
internal let fragmentVoidTags: Array<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input", "keygen",
    "link", "meta", "param", "source", "track", "wbr"]
internal let fragmentFormattingTags: Array<String> = ["a", "b", "big", "code", "em", "font", "i", "nobr", "s", "small",
    "strike", "strong", "tt", "u"]
internal let fragmentBlocks: Array<String> = ["address", "article", "aside", "blockquote", "center", "details", "dialog",
    "dir", "div", "dl", "fieldset", "figcaption", "figure", "footer", "header", "hgroup", "main", "menu", "nav", "ol",
    "p", "search", "section", "summary", "ul", "h1", "h2", "h3", "h4", "h5", "h6", "pre", "listing", "table"]
internal let fragmentForbiddenContent: Array<String> = ["annotation-xml", "audio", "colgroup", "desc", "foreignobject",
    "head", "iframe", "math", "mi", "mn", "mo", "ms", "mtext", "noembed", "noframes", "noscript", "plaintext", "script",
    "selectedcontent", "style", "svg", "template", "thead", "title", "video", "xmp"]
internal let fragmentUriSafeAttributes: Array<String> = ["alt", "class", "for", "id", "label", "name", "pattern",
    "placeholder", "role", "summary", "title", "value", "style", "xmlns"]
internal let fragmentDataUriTags: Array<String> = ["audio", "video", "img", "source", "image", "track"]

internal let fragmentForeignBreakout: Array<String> = ["b", "big", "blockquote", "body", "br", "center", "code", "dd",
    "div", "dl", "dt", "em", "embed", "h1", "h2", "h3", "h4", "h5", "h6", "head", "hr", "i", "img", "li", "listing",
    "menu", "meta", "nobr", "ol", "p", "pre", "ruby", "s", "small", "span", "strong", "strike", "sub", "sup", "table",
    "tt", "u", "ul", "var"]

// Actual same Chrome121 parser casing facts, recorded in svg-case-oracle.json.
internal func fragmentSerializedName(name: String, namespace: Int64, attribute: Bool): String {
    if (namespace == 2 && attribute && name == "definitionurl") {
        return "definitionURL"
    }
    if (namespace != 1) {
        return name
    }
    if (attribute) {
        match (name) {
            case "attributename" => return "attributeName"
            case "attributetype" => return "attributeType"
            case "basefrequency" => return "baseFrequency"
            case "clippathunits" => return "clipPathUnits"
            case "diffuseconstant" => return "diffuseConstant"
            case "edgemode" => return "edgeMode"
            case "filterunits" => return "filterUnits"
            case "glyphref" => return "glyphRef"
            case "gradientunits" => return "gradientUnits"
            case "gradienttransform" => return "gradientTransform"
            case "keypoints" => return "keyPoints"
            case "keysplines" => return "keySplines"
            case "keytimes" => return "keyTimes"
            case "lengthadjust" => return "lengthAdjust"
            case "kernelmatrix" => return "kernelMatrix"
            case "kernelunitlength" => return "kernelUnitLength"
            case "markerheight" => return "markerHeight"
            case "markerunits" => return "markerUnits"
            case "markerwidth" => return "markerWidth"
            case "maskcontentunits" => return "maskContentUnits"
            case "maskunits" => return "maskUnits"
            case "numoctaves" => return "numOctaves"
            case "pathlength" => return "pathLength"
            case "patterncontentunits" => return "patternContentUnits"
            case "patterntransform" => return "patternTransform"
            case "patternunits" => return "patternUnits"
            case "preservealpha" => return "preserveAlpha"
            case "preserveaspectratio" => return "preserveAspectRatio"
            case "primitiveunits" => return "primitiveUnits"
            case "refx" => return "refX"
            case "refy" => return "refY"
            case "repeatcount" => return "repeatCount"
            case "repeatdur" => return "repeatDur"
            case "specularconstant" => return "specularConstant"
            case "specularexponent" => return "specularExponent"
            case "spreadmethod" => return "spreadMethod"
            case "startoffset" => return "startOffset"
            case "stddeviation" => return "stdDeviation"
            case "stitchtiles" => return "stitchTiles"
            case "surfacescale" => return "surfaceScale"
            case "systemlanguage" => return "systemLanguage"
            case "tablevalues" => return "tableValues"
            case "targetx" => return "targetX"
            case "targety" => return "targetY"
            case "textlength" => return "textLength"
            case "viewbox" => return "viewBox"
            case "xchannelselector" => return "xChannelSelector"
            case "ychannelselector" => return "yChannelSelector"
            case "zoomandpan" => return "zoomAndPan"
            case _ => ()
        }
    } else {
        match (name) {
            case "altglyph" => return "altGlyph"
            case "altglyphdef" => return "altGlyphDef"
            case "altglyphitem" => return "altGlyphItem"
            case "animatecolor" => return "animateColor"
            case "animatemotion" => return "animateMotion"
            case "animatetransform" => return "animateTransform"
            case "clippath" => return "clipPath"
            case "glyphref" => return "glyphRef"
            case "lineargradient" => return "linearGradient"
            case "radialgradient" => return "radialGradient"
            case "textpath" => return "textPath"
            case "feblend" => return "feBlend"
            case "fecolormatrix" => return "feColorMatrix"
            case "fecomponenttransfer" => return "feComponentTransfer"
            case "fecomposite" => return "feComposite"
            case "feconvolvematrix" => return "feConvolveMatrix"
            case "fediffuselighting" => return "feDiffuseLighting"
            case "fedisplacementmap" => return "feDisplacementMap"
            case "fedistantlight" => return "feDistantLight"
            case "fedropshadow" => return "feDropShadow"
            case "feflood" => return "feFlood"
            case "fefunca" => return "feFuncA"
            case "fefuncb" => return "feFuncB"
            case "fefuncg" => return "feFuncG"
            case "fefuncr" => return "feFuncR"
            case "fegaussianblur" => return "feGaussianBlur"
            case "feimage" => return "feImage"
            case "femerge" => return "feMerge"
            case "femergenode" => return "feMergeNode"
            case "femorphology" => return "feMorphology"
            case "feoffset" => return "feOffset"
            case "fepointlight" => return "fePointLight"
            case "fespecularlighting" => return "feSpecularLighting"
            case "fespotlight" => return "feSpotLight"
            case "fetile" => return "feTile"
            case "feturbulence" => return "feTurbulence"
            case "foreignobject" => return "foreignObject"
            case _ => ()
        }
    }
    return name
}

internal let fragmentAllSvgTags: Array<String> = ["svg", "a", "altglyph", "altglyphdef", "altglyphitem", "animatecolor",
    "animatemotion", "animatetransform", "circle", "clippath", "defs", "desc", "ellipse", "enterkeyhint", "exportparts",
    "filter", "font", "g", "glyph", "glyphref", "hkern", "image", "inputmode", "line", "lineargradient", "marker",
    "mask", "metadata", "mpath", "part", "path", "pattern", "polygon", "polyline", "radialgradient", "rect", "stop",
    "style", "switch", "symbol", "text", "textpath", "title", "tref", "tspan", "view", "vkern", "feblend",
    "fecolormatrix", "fecomponenttransfer", "fecomposite", "feconvolvematrix", "fediffuselighting", "fedisplacementmap",
    "fedistantlight", "fedropshadow", "feflood", "fefunca", "fefuncb", "fefuncg", "fefuncr", "fegaussianblur", "feimage",
    "femerge", "femergenode", "femorphology", "feoffset", "fepointlight", "fespecularlighting", "fespotlight", "fetile",
    "feturbulence", "animate", "color-profile", "cursor", "discard", "font-face", "font-face-format", "font-face-name",
    "font-face-src", "font-face-uri", "foreignobject", "hatch", "hatchpath", "mesh", "meshgradient", "meshpatch",
    "meshrow", "missing-glyph", "script", "set", "solidcolor", "unknown", "use"]

internal let fragmentAllMathTags: Array<String> = ["math", "menclose", "merror", "mfenced", "mfrac", "mglyph", "mi",
    "mlabeledtr", "mmultiscripts", "mn", "mo", "mover", "mpadded", "mphantom", "mroot", "mrow", "ms", "mspace", "msqrt",
    "mstyle", "msub", "msup", "msubsup", "mtable", "mtd", "mtext", "mtr", "munder", "munderover", "mprescripts",
    "maction", "maligngroup", "malignmark", "mlongdiv", "mscarries", "mscarry", "msgroup", "mstack", "msline", "msrow",
    "semantics", "annotation", "annotation-xml", "none"]

internal let fragmentGlobalTags: Array<String> = ["a", "abbr", "acronym", "address", "area", "article", "aside", "audio",
    "b", "bdi", "bdo", "big", "blink", "blockquote", "body", "br", "button", "canvas", "caption", "center", "cite",
    "code", "col", "colgroup", "content", "data", "datalist", "dd", "decorator", "del", "details", "dfn", "dialog",
    "dir", "div", "dl", "dt", "element", "em", "fieldset", "figcaption", "figure", "font", "footer", "form", "h1", "h2",
    "h3", "h4", "h5", "h6", "head", "header", "hgroup", "hr", "html", "i", "img", "input", "ins", "kbd", "label",
    "legend", "li", "main", "map", "mark", "marquee", "menu", "menuitem", "meter", "nav", "nobr", "ol", "optgroup",
    "option", "output", "p", "picture", "pre", "progress", "q", "rp", "rt", "ruby", "s", "samp", "search", "section",
    "select", "shadow", "slot", "small", "source", "spacer", "span", "strike", "strong", "sub", "summary", "sup",
    "table", "tbody", "td", "template", "textarea", "tfoot", "th", "thead", "time", "tr", "track", "tt", "u", "ul",
    "var", "video", "wbr", "svg", "altglyph", "altglyphdef", "altglyphitem", "animatecolor", "animatemotion",
    "animatetransform", "circle", "clippath", "defs", "desc", "ellipse", "enterkeyhint", "exportparts", "filter", "g",
    "glyph", "glyphref", "hkern", "image", "inputmode", "line", "lineargradient", "marker", "mask", "metadata", "mpath",
    "part", "path", "pattern", "polygon", "polyline", "radialgradient", "rect", "stop", "switch", "symbol", "text",
    "textpath", "title", "tref", "tspan", "view", "vkern", "feblend", "fecolormatrix", "fecomponenttransfer",
    "fecomposite", "feconvolvematrix", "fediffuselighting", "fedisplacementmap", "fedistantlight", "fedropshadow",
    "feflood", "fefunca", "fefuncb", "fefuncg", "fefuncr", "fegaussianblur", "feimage", "femerge", "femergenode",
    "femorphology", "feoffset", "fepointlight", "fespecularlighting", "fespotlight", "fetile", "feturbulence", "math",
    "menclose", "merror", "mfenced", "mfrac", "mglyph", "mi", "mlabeledtr", "mmultiscripts", "mn", "mo", "mover",
    "mpadded", "mphantom", "mroot", "mrow", "ms", "mspace", "msqrt", "mstyle", "msub", "msup", "msubsup", "mtable",
    "mtd", "mtext", "mtr", "munder", "munderover", "mprescripts"]
