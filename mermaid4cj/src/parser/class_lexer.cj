package mermaid4cj.parser

import std.collection.ArrayList
import std.regex.{Regex, RegexFlag}
import mermaid4cj.core.{MermaidDiagnostic, MermaidDiagnosticSeverity, MermaidSourceContext, MermaidSourceSpan}

private let classLexPatterns: Array<String> = ["^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+TB[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+BT[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+RL[^\\n]*)",
    "^(?:[^\\n\\r\u{2028}\u{2029}]*direction[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+LR[^\\n]*)",
    "^(?:%%(?!\\{)*[^\\n]*(\\r?\\n?)+)", "^(?:%%[^\\n]*(\\r?\\n)*)",
    "^(?:accTitle[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:(?!\\n||)*[^\\n]*)",
    "^(?:accDescr[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:(?!\\n||)*[^\\n]*)",
    "^(?:accDescr[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\{[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*)",
    "^(?:[\\}])", "^(?:[^\\}]*)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*(\\r?\\n)+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:classDiagram-v2(?=\\z|[^A-Za-z0-9_]))", "^(?:classDiagram(?=\\z|[^A-Za-z0-9_]))", "^(?:\\[\\*\\])",
    "^(?:call[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:\\([\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\))",
    "^(?:\\()", "^(?:[^(]*)", "^(?:\\))", "^(?:[^)]*)", "^(?:[\"])", "^(?:[^\"]*)", "^(?:[\"])",
    "^(?:style(?=\\z|[^A-Za-z0-9_]))", "^(?:classDef(?=\\z|[^A-Za-z0-9_]))", "^(?:namespace(?=\\z|[^A-Za-z0-9_]))",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*(\\r?\\n)+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)", "^(?:[{])",
    "^(?:[}])", "^(?:[}])", "^(?:\\z)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*(\\r?\\n)+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)",
    "^(?:\\[\\*\\])", "^(?:class(?=\\z|[^A-Za-z0-9_]))",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*(\\r?\\n)+)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]+)", "^(?:[}])",
    "^(?:[{])", "^(?:[}])", "^(?:\\z)", "^(?:\\[\\*\\])", "^(?:[{])", "^(?:[\\n])", "^(?:[^{}\\n]*)",
    "^(?:cssClass(?=\\z|[^A-Za-z0-9_]))", "^(?:callback(?=\\z|[^A-Za-z0-9_]))", "^(?:link(?=\\z|[^A-Za-z0-9_]))",
    "^(?:click(?=\\z|[^A-Za-z0-9_]))", "^(?:note for(?=\\z|[^A-Za-z0-9_]))", "^(?:note(?=\\z|[^A-Za-z0-9_]))", "^(?:<<)",
    "^(?:>>)", "^(?:href(?=\\z|[^A-Za-z0-9_]))", "^(?:[~])", "^(?:[^~]*)", "^(?:~)", "^(?:[`])", "^(?:[^`]+)",
    "^(?:[`])", "^(?:_self(?=\\z|[^A-Za-z0-9_]))", "^(?:_blank(?=\\z|[^A-Za-z0-9_]))",
    "^(?:_parent(?=\\z|[^A-Za-z0-9_]))", "^(?:_top(?=\\z|[^A-Za-z0-9_]))",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*<\\|)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\|>)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*>)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*<)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\*)",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*o(?=\\z|[^A-Za-z0-9_]))",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}]*\\(\\))",
    "^(?:--)", "^(?:\\.\\.)", "^(?::{1}[^:\\n;]+)", "^(?::{3})", "^(?:-)", "^(?:\\.)", "^(?:\\+)", "^(?::)", "^(?:,)",
    "^(?:#)", "^(?:#)", "^(?:%)", "^(?:=)", "^(?:=)", "^(?:[A-Za-z0-9_]+)", "^(?:\\[)", "^(?:\\])",
    "^(?:[!\"#$%&'*+,-.`?\\\\/])", "^(?:[0-9]+)",
    "^(?:[\u{aa}\u{b5}\u{ba}\u{c0}-\u{d6}\u{d8}-\u{f6}]|[\u{f8}-\u{2c1}\u{2c6}-\u{2d1}\u{2e0}-\u{2e4}\u{2ec}\u{2ee}\u{370}-\u{374}\u{376}\u{377}]|[\u{37a}-\u{37d}\u{386}\u{388}-\u{38a}\u{38c}\u{38e}-\u{3a1}\u{3a3}-\u{3f5}]|[\u{3f7}-\u{481}\u{48a}-\u{527}\u{531}-\u{556}\u{559}\u{561}-\u{587}\u{5d0}-\u{5ea}]|[\u{5f0}-\u{5f2}\u{620}-\u{64a}\u{66e}\u{66f}\u{671}-\u{6d3}\u{6d5}\u{6e5}\u{6e6}\u{6ee}]|[\u{6ef}\u{6fa}-\u{6fc}\u{6ff}\u{710}\u{712}-\u{72f}\u{74d}-\u{7a5}\u{7b1}\u{7ca}-\u{7ea}]|[\u{7f4}\u{7f5}\u{7fa}\u{800}-\u{815}\u{81a}\u{824}\u{828}\u{840}-\u{858}\u{8a0}]|[\u{8a2}-\u{8ac}\u{904}-\u{939}\u{93d}\u{950}\u{958}-\u{961}\u{971}-\u{977}]|[\u{979}-\u{97f}\u{985}-\u{98c}\u{98f}\u{990}\u{993}-\u{9a8}\u{9aa}-\u{9b0}\u{9b2}]|[\u{9b6}-\u{9b9}\u{9bd}\u{9ce}\u{9dc}\u{9dd}\u{9df}-\u{9e1}\u{9f0}\u{9f1}\u{a05}-\u{a0a}]|[\u{a0f}\u{a10}\u{a13}-\u{a28}\u{a2a}-\u{a30}\u{a32}\u{a33}\u{a35}\u{a36}\u{a38}\u{a39}]|[\u{a59}-\u{a5c}\u{a5e}\u{a72}-\u{a74}\u{a85}-\u{a8d}\u{a8f}-\u{a91}\u{a93}-\u{aa8}]|[\u{aaa}-\u{ab0}\u{ab2}\u{ab3}\u{ab5}-\u{ab9}\u{abd}\u{ad0}\u{ae0}\u{ae1}\u{b05}-\u{b0c}]|[\u{b0f}\u{b10}\u{b13}-\u{b28}\u{b2a}-\u{b30}\u{b32}\u{b33}\u{b35}-\u{b39}\u{b3d}\u{b5c}]|[\u{b5d}\u{b5f}-\u{b61}\u{b71}\u{b83}\u{b85}-\u{b8a}\u{b8e}-\u{b90}\u{b92}-\u{b95}\u{b99}]|[\u{b9a}\u{b9c}\u{b9e}\u{b9f}\u{ba3}\u{ba4}\u{ba8}-\u{baa}\u{bae}-\u{bb9}\u{bd0}]|[\u{c05}-\u{c0c}\u{c0e}-\u{c10}\u{c12}-\u{c28}\u{c2a}-\u{c33}\u{c35}-\u{c39}\u{c3d}]|[\u{c58}\u{c59}\u{c60}\u{c61}\u{c85}-\u{c8c}\u{c8e}-\u{c90}\u{c92}-\u{ca8}\u{caa}-\u{cb3}]|[\u{cb5}-\u{cb9}\u{cbd}\u{cde}\u{ce0}\u{ce1}\u{cf1}\u{cf2}\u{d05}-\u{d0c}\u{d0e}-\u{d10}]|[\u{d12}-\u{d3a}\u{d3d}\u{d4e}\u{d60}\u{d61}\u{d7a}-\u{d7f}\u{d85}-\u{d96}\u{d9a}-\u{db1}]|[\u{db3}-\u{dbb}\u{dbd}\u{dc0}-\u{dc6}\u{e01}-\u{e30}\u{e32}\u{e33}\u{e40}-\u{e46}\u{e81}]|[\u{e82}\u{e84}\u{e87}\u{e88}\u{e8a}\u{e8d}\u{e94}-\u{e97}\u{e99}-\u{e9f}\u{ea1}-\u{ea3}]|[\u{ea5}\u{ea7}\u{eaa}\u{eab}\u{ead}-\u{eb0}\u{eb2}\u{eb3}\u{ebd}\u{ec0}-\u{ec4}\u{ec6}]|[\u{edc}-\u{edf}\u{f00}\u{f40}-\u{f47}\u{f49}-\u{f6c}\u{f88}-\u{f8c}\u{1000}-\u{102a}]|[\u{103f}\u{1050}-\u{1055}\u{105a}-\u{105d}\u{1061}\u{1065}\u{1066}\u{106e}-\u{1070}\u{1075}-\u{1081}]|[\u{108e}\u{10a0}-\u{10c5}\u{10c7}\u{10cd}\u{10d0}-\u{10fa}\u{10fc}-\u{1248}\u{124a}-\u{124d}]|[\u{1250}-\u{1256}\u{1258}\u{125a}-\u{125d}\u{1260}-\u{1288}\u{128a}-\u{128d}\u{1290}-\u{12b0}]|[\u{12b2}-\u{12b5}\u{12b8}-\u{12be}\u{12c0}\u{12c2}-\u{12c5}\u{12c8}-\u{12d6}\u{12d8}-\u{1310}]|[\u{1312}-\u{1315}\u{1318}-\u{135a}\u{1380}-\u{138f}\u{13a0}-\u{13f4}\u{1401}-\u{166c}]|[\u{166f}-\u{167f}\u{1681}-\u{169a}\u{16a0}-\u{16ea}\u{1700}-\u{170c}\u{170e}-\u{1711}]|[\u{1720}-\u{1731}\u{1740}-\u{1751}\u{1760}-\u{176c}\u{176e}-\u{1770}\u{1780}-\u{17b3}\u{17d7}]|[\u{17dc}\u{1820}-\u{1877}\u{1880}-\u{18a8}\u{18aa}\u{18b0}-\u{18f5}\u{1900}-\u{191c}]|[\u{1950}-\u{196d}\u{1970}-\u{1974}\u{1980}-\u{19ab}\u{19c1}-\u{19c7}\u{1a00}-\u{1a16}]|[\u{1a20}-\u{1a54}\u{1aa7}\u{1b05}-\u{1b33}\u{1b45}-\u{1b4b}\u{1b83}-\u{1ba0}\u{1bae}\u{1baf}]|[\u{1bba}-\u{1be5}\u{1c00}-\u{1c23}\u{1c4d}-\u{1c4f}\u{1c5a}-\u{1c7d}\u{1ce9}-\u{1cec}]|[\u{1cee}-\u{1cf1}\u{1cf5}\u{1cf6}\u{1d00}-\u{1dbf}\u{1e00}-\u{1f15}\u{1f18}-\u{1f1d}]|[\u{1f20}-\u{1f45}\u{1f48}-\u{1f4d}\u{1f50}-\u{1f57}\u{1f59}\u{1f5b}\u{1f5d}\u{1f5f}-\u{1f7d}]|[\u{1f80}-\u{1fb4}\u{1fb6}-\u{1fbc}\u{1fbe}\u{1fc2}-\u{1fc4}\u{1fc6}-\u{1fcc}\u{1fd0}-\u{1fd3}]|[\u{1fd6}-\u{1fdb}\u{1fe0}-\u{1fec}\u{1ff2}-\u{1ff4}\u{1ff6}-\u{1ffc}\u{2071}\u{207f}]|[\u{2090}-\u{209c}\u{2102}\u{2107}\u{210a}-\u{2113}\u{2115}\u{2119}-\u{211d}\u{2124}\u{2126}\u{2128}]|[\u{212a}-\u{212d}\u{212f}-\u{2139}\u{213c}-\u{213f}\u{2145}-\u{2149}\u{214e}\u{2183}\u{2184}]|[\u{2c00}-\u{2c2e}\u{2c30}-\u{2c5e}\u{2c60}-\u{2ce4}\u{2ceb}-\u{2cee}\u{2cf2}\u{2cf3}]|[\u{2d00}-\u{2d25}\u{2d27}\u{2d2d}\u{2d30}-\u{2d67}\u{2d6f}\u{2d80}-\u{2d96}\u{2da0}-\u{2da6}]|[\u{2da8}-\u{2dae}\u{2db0}-\u{2db6}\u{2db8}-\u{2dbe}\u{2dc0}-\u{2dc6}\u{2dc8}-\u{2dce}]|[\u{2dd0}-\u{2dd6}\u{2dd8}-\u{2dde}\u{2e2f}\u{3005}\u{3006}\u{3031}-\u{3035}\u{303b}\u{303c}]|[\u{3041}-\u{3096}\u{309d}-\u{309f}\u{30a1}-\u{30fa}\u{30fc}-\u{30ff}\u{3105}-\u{312d}]|[\u{3131}-\u{318e}\u{31a0}-\u{31ba}\u{31f0}-\u{31ff}\u{3400}-\u{4db5}\u{4e00}-\u{9fcc}]|[\u{a000}-\u{a48c}\u{a4d0}-\u{a4fd}\u{a500}-\u{a60c}\u{a610}-\u{a61f}\u{a62a}\u{a62b}]|[\u{a640}-\u{a66e}\u{a67f}-\u{a697}\u{a6a0}-\u{a6e5}\u{a717}-\u{a71f}\u{a722}-\u{a788}]|[\u{a78b}-\u{a78e}\u{a790}-\u{a793}\u{a7a0}-\u{a7aa}\u{a7f8}-\u{a801}\u{a803}-\u{a805}]|[\u{a807}-\u{a80a}\u{a80c}-\u{a822}\u{a840}-\u{a873}\u{a882}-\u{a8b3}\u{a8f2}-\u{a8f7}\u{a8fb}]|[\u{a90a}-\u{a925}\u{a930}-\u{a946}\u{a960}-\u{a97c}\u{a984}-\u{a9b2}\u{a9cf}\u{aa00}-\u{aa28}]|[\u{aa40}-\u{aa42}\u{aa44}-\u{aa4b}\u{aa60}-\u{aa76}\u{aa7a}\u{aa80}-\u{aaaf}\u{aab1}\u{aab5}]|[\u{aab6}\u{aab9}-\u{aabd}\u{aac0}\u{aac2}\u{aadb}-\u{aadd}\u{aae0}-\u{aaea}\u{aaf2}-\u{aaf4}]|[\u{ab01}-\u{ab06}\u{ab09}-\u{ab0e}\u{ab11}-\u{ab16}\u{ab20}-\u{ab26}\u{ab28}-\u{ab2e}]|[\u{abc0}-\u{abe2}\u{ac00}-\u{d7a3}\u{d7b0}-\u{d7c6}\u{d7cb}-\u{d7fb}\u{f900}-\u{fa6d}]|[\u{fa70}-\u{fad9}\u{fb00}-\u{fb06}\u{fb13}-\u{fb17}\u{fb1d}\u{fb1f}-\u{fb28}\u{fb2a}-\u{fb36}]|[\u{fb38}-\u{fb3c}\u{fb3e}\u{fb40}\u{fb41}\u{fb43}\u{fb44}\u{fb46}-\u{fbb1}\u{fbd3}-\u{fd3d}]|[\u{fd50}-\u{fd8f}\u{fd92}-\u{fdc7}\u{fdf0}-\u{fdfb}\u{fe70}-\u{fe74}\u{fe76}-\u{fefc}]|[\u{ff21}-\u{ff3a}\u{ff41}-\u{ff5a}\u{ff66}-\u{ffbe}\u{ffc2}-\u{ffc7}\u{ffca}-\u{ffcf}]|[\u{ffd2}-\u{ffd7}\u{ffda}-\u{ffdc}])",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}])",
    "^(?:[\\x09-\\x0D\\x20\\xA0\u{1680}\u{2000}-\u{200a}\u{2028}\u{2029}\u{202f}\u{205f}\u{3000}\u{feff}])", "^(?:\\z)"]
private let classLexConditionOffsets: Array<Int64> = [0, 48, 94, 141, 186, 229, 271, 313, 356, 400, 441, 482, 525, 568,
    611, 676]
private let classLexActiveRules: Array<Int64> = [26, 29, 34, 35, 36, 37, 38, 39, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61,
    64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96,
    98, 26, 29, 30, 31, 32, 33, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75,
    76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98, 26, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53,
    54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90,
    91, 92, 93, 94, 95, 96, 98, 26, 40, 41, 42, 43, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70,
    71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98, 11, 12, 26, 50, 51, 52,
    53, 54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89,
    90, 91, 92, 93, 94, 95, 96, 98, 9, 26, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72,
    73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98, 7, 26, 50, 51, 52, 53, 54, 55,
    56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92,
    93, 94, 95, 96, 98, 22, 23, 26, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74,
    75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98, 19, 20, 21, 26, 50, 51, 52, 53, 54, 55,
    56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92,
    93, 94, 95, 96, 98, 26, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76,
    77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98, 26, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 64,
    65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98,
    26, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79,
    80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98, 26, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 62, 63, 64, 65,
    66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98, 24,
    25, 26, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80,
    81, 82, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 98, 0, 1, 2, 3, 4, 5, 6, 8, 10, 13, 14, 15, 16, 17, 18, 26, 27, 28,
    29, 39, 50, 51, 52, 53, 54, 55, 56, 57, 58, 61, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80,
    81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98]

protected class ClassLexTraceEvent {
    ClassLexTraceEvent(let rule: Int64, let wireStart: Int64, let wireEnd: Int64, let bodyStart: Int64,
        let bodyEnd: Int64, let text: String, let raw: String, let before: Array<Int64>, let after: Array<Int64>,
        let symbol: Int64) {}
}

protected class ClassGrammarTrace {
    let lexical = ArrayList<ClassLexTraceEvent>()
    let productions = ArrayList<Int64>()
    ClassGrammarTrace() {}
}

internal class ClassLexToken {
    ClassLexToken(let symbol: Int64, let raw: String, let text: String, let span: MermaidSourceSpan,
        let bodyStart: Int64, let bodyEnd: Int64) {}
}

internal class ClassNativeLexer {
    let context: MermaidSourceContext
    let input: ClassWireText
    let lowered: String
    let patterns: Array<Regex>
    let states = ArrayList<Int64>()
    let trace: ?ClassGrammarTrace
    var offset: Int64 = 0
    var done = false
    var error: ?MermaidDiagnostic = None
    ClassNativeLexer(context: MermaidSourceContext, trace!: ?ClassGrammarTrace = None) {
        this.context = context
        this.trace = trace
        input = classMakeWire(context.body)
        lowered = input.wire
        patterns = Array<Regex>(classLexPatterns.size, {i => Regex(classLexPatterns[i], [RegexFlag.Unicode])})
        states.add(14)
    }
    func push(state: Int64): Unit {
        states.add(state)
    }
    func pop(): Unit {
        if (states.size > 1) {
            states.remove(at: states.size - 1)
        }
    }
    func action(rule: Int64): Int64 {
        match (rule) {
            case 0 => return 62
            case 1 => return 63
            case 2 => return 64
            case 3 => return 65
            case 4 => return 0
            case 5 => return 0
            case 6 =>
                push(6);
                return 33
            case 7 =>
                pop();
                return 34
            case 8 =>
                push(5);
                return 35
            case 9 =>
                pop();
                return 36
            case 10 =>
                push(4);
                return 0
            case 11 =>
                pop();
                return 0
            case 12 => return 37
            case 13 => return 8
            case 14 => return 0
            case 15 => return 7
            case 16 => return 7
            case 17 => return -1
            case 18 =>
                push(8);
                return 0
            case 19 =>
                pop();
                return 0
            case 20 =>
                pop();
                push(7);
                return 0
            case 21 => return 79
            case 22 =>
                pop();
                return 0
            case 23 => return 80
            case 24 =>
                pop();
                return 0
            case 25 => return 13
            case 26 =>
                push(13);
                return 0
            case 27 => return 82
            case 28 => return 57
            case 29 =>
                push(1);
                return 42
            case 30 =>
                pop();
                return 8
            case 31 => return 0
            case 32 =>
                push(0);
                return 39
            case 33 =>
                pop();
                offset--;
                return 0
            case 34 =>
                pop();
                return 41
            case 35 => return -1
            case 36 => return 8
            case 37 => return 0
            case 38 => return -1
            case 39 =>
                push(3);
                return 48
            case 40 =>
                pop();
                return 8
            case 41 => return 0
            case 42 =>
                pop();
                pop();
                return 41
            case 43 =>
                push(2);
                return 39
            case 44 =>
                pop();
                return 41
            case 45 => return -1
            case 46 => return -1
            case 47 => return -1
            case 48 => return 0
            case 49 => return 51
            case 50 => return 83
            case 51 => return 75
            case 52 => return 76
            case 53 => return 78
            case 54 => return 54
            case 55 => return 56
            case 56 => return 46
            case 57 => return 47
            case 58 => return 81
            case 59 =>
                pop();
                return 0
            case 60 => return 20
            case 61 =>
                push(11);
                return 0
            case 62 =>
                pop();
                return 0
            case 63 => return 103
            case 64 =>
                push(12);
                return 0
            case 65 => return 77
            case 66 => return 77
            case 67 => return 77
            case 68 => return 77
            case 69 => return 69
            case 70 => return 69
            case 71 => return 71
            case 72 => return 71
            case 73 => return 70
            case 74 => return 68
            case 75 => return 72
            case 76 => return 73
            case 77 => return 74
            case 78 => return 22
            case 79 => return 44
            case 80 => return 100
            case 81 => return 18
            case 82 => return -1
            case 83 => return 87
            case 84 => return 61
            case 85 => return 89
            case 86 => return 89
            case 87 => return 90
            case 88 => return -1
            case 89 => return -1
            case 90 => return 60
            case 91 => return 12
            case 92 => return 14
            case 93 => return -1
            case 94 => return 86
            case 95 => return 102
            case 96 => return 50
            case 97 => return 50
            case 98 => return 9
            case _ => return -1
        }
    }
    func eof(): ClassLexToken {
        let point = context.originalSpan(context.body.size, context.body.size)
        return ClassLexToken(1, "", "", point, context.body.size, context.body.size)
    }
    func next(): ClassLexToken {
        while (!done) {
            if (offset >= input.wire.size) {
                done = true
            }
            let state = states[states.size - 1];
            let oldSize = states.size
            var matched = false
            for (at in classLexConditionOffsets[state]..classLexConditionOffsets[state + 1]) {
                let rule = classLexActiveRules[at]
                if (let Some(found) <- patterns[rule].find(lowered[offset..])) {
                    let position = found.matchPosition()
                    if (position.start != 0) {
                        throw IllegalStateException("Anchored Class lexical pattern moved")
                    }
                    let first = offset;
                    offset += position.end
                    matched = true
                    let startBody = input.bodyStart(first)
                    let endBody = if (offset == first) {
                        startBody
                    } else {
                        input.bodyEnd(offset)
                    }
                    var text = input.wire[first..offset];
                    var raw = context.body[startBody..endBody]
                    let before = if (trace.isSome()) {
                        states.toArray()
                    } else {
                        Array<Int64>()
                    }
                    let symbol = action(rule)
                    if (let Some(record) <- trace) {
                        record
                            .lexical
                            .add(
                                ClassLexTraceEvent(rule, first, offset, startBody, endBody, text, raw, before,
                                    states.toArray(), symbol))
                    }
                    if (symbol != 0) {
                        return ClassLexToken(symbol, raw, text, context.originalSpan(startBody, endBody), startBody,
                            endBody)
                    }
                    if (offset == first && state == states[states.size - 1] && oldSize == states.size && !done) {
                        throw IllegalStateException("Empty Class lexer action made no progress")
                    }
                    break
                }
            }
            if (!matched) {
                if (done) {
                    return eof()
                }
                let start = input.bodyStart(offset);
                let end = input.bodyEnd(classNextScalar(input.wire, offset))
                error = Some(
                    MermaidDiagnostic("class.lexical", "Unrecognized Class declaration token",
                        context.originalSpan(start, max(start, end)), MermaidDiagnosticSeverity.Error))
                done = true
                return eof()
            }
        }
        return eof()
    }
}
