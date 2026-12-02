package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.core.*
import mermaid4cj.parser.{MermaidSourcePreprocessor, PieParser}

@Test
@Tag[MermaidSourceConfig]
class MermaidConfigUnicodeTests {
    @TestCase
    func quotedAndUnquotedUnicodeCssFontFamily() {
        let quoted = MermaidLabelParser.parse("<span style=\"font-family:'微软雅黑';font-size:18px\">X</span>", MermaidLabelProfile(MermaidLabelSyntax.Plain))
        @Expect(quoted.runs[0].font.family, "'微软雅黑'")
        @Expect(quoted.runs[0].font.size, 18.0)
        let bare = MermaidLabelParser.parse("<span style=\"font-family:微软雅黑;font-size:18px\">X</span>", MermaidLabelProfile(MermaidLabelSyntax.Plain))
        @Expect(bare.runs[0].font.family, "微软雅黑")
    }
    @TestCase
    func unicodeCustomPropertyNameAndCalcResolution() {
        let variables = HashMap<String,String>(); variables["--字号"] = "18px"
        @Expect(mermaidCssLength("var(--字号)", variables: variables), Some(18.0))
        let label = MermaidLabelParser.parse("<span style=\"--字号:18px;font-size:var(--字号)\">X</span>", MermaidLabelProfile(MermaidLabelSyntax.Plain))
        @Expect(label.runs[0].font.size, 18.0)
        @Expect(mermaidCssLength("微字号").isNone(), true)
    }
    @TestCase
    func unicodeYamlMetadataBodyAndOriginalUtf8Span() {
        let source = "\u{FEFF}---\r\nconfig:\r\n  fontFamily: \"微软雅黑😀\"\r\n---\r\npie\r\naccTitle: 中文标题\r\n\"中文\":1\r\n"
        let parsed = PieParser().parse(source)
        @Expect(parsed.hasErrors(), false)
        let context = parsed.context
        @Expect(context.hasErrors(), false)
        @Expect(context.config.fontFamily, Some("微软雅黑😀"))
        @Expect(context.metadata.accTitle, Some("中文标题"))
        let label = "\"中文\""; let start = context.body.indexOf(label).getOrThrow()
        let span = context.originalSpan(start, start + label.size)
        @Expect(span.startByte, source.indexOf(label).getOrThrow())
        @Expect(span.endByte, source.indexOf(label).getOrThrow() + label.size)
    }
    @TestCase
    func unicodeThemeCssIdentityAndInvalidEscapeAreBounded() {
        let first = MermaidConfig(); let second = MermaidConfig()
        first.themeCSS = Some(".节点 {--字号:18px;font-size:var(--字号);fill:red}")
        second.themeCSS = Some(".节点 {--字号:20px;font-size:var(--字号);fill:red}")
        @Expect(first.geometryIdentity() == second.geometryIdentity(), false)
        let invalid = MermaidSourcePreprocessor().prepare("---\nconfig: {fontFamily: \"\\u坏\"}\n---\npie\n\"中文\":1")
        @Expect(invalid.hasErrors(), true)
    }
}
