package codehl.tests

import std.unittest.*
import std.unittest.testmacro.*
import codehl.core.{Highlighter, TokenLineCache, CodeLine, DualThemeOptions, HighlightOptions, TokenHtmlRenderer}
import codehl.languages.GrammarTokenizer
import codehl.languages.Token
import codehl.themes.{Theme, ThemeRule}

@Test
@Tag[IncrementalCodeLines]
class LineRenderServiceTests {
    @TestCase
    func themeContentRevisionDoesNotReuseResolverOnlyByDisplayName() {
        let row = CodeLine(1, "x", [Token(0, 1, "keyword.test")], false, true)
        let writer = TokenHtmlRenderer()
        let first = writer.renderLineBody(row, theme: Some(Theme(name: "same-display-name",
            rules: [ThemeRule("keyword.test", foreground: "#123456")])))
        let second = writer.renderLineBody(row, theme: Some(Theme(name: "same-display-name",
            rules: [ThemeRule("keyword.test", foreground: "#abcdef")])))
        @Expect(first.contains("#123456"), true); @Expect(second.contains("#abcdef"), true)
        @Expect(first != second, true)
    }
    @TestCase
    func configuredTokenizerAndCachedDualThemeLineUseActualFullWriterWithoutRetokenizing() {
        let highlighter = Highlighter()
        let cache = TokenLineCache.create(highlighter.lineTokenizer("cangjie"), ["let value = 1"], "builtin-v1")
        let row = cache.line(0)
        let options = DualThemeOptions(base: HighlightOptions(lang: "cangjie", highlightLines: [1]))
        let full = highlighter.highlightDualThemeFragments(row.text, options: options)
        GrammarTokenizer.enableDiagnostics()
        let line = CodeLine(1, row.text, row.tokens, true, true)
        let actual = highlighter.renderTokenLine(line, options: options)
        let hidden = highlighter.renderTokenLine(CodeLine(1, row.text, row.tokens, false, false), options: options)
        let diagnostics = GrammarTokenizer.disableDiagnostics()
        @Expect(diagnostics.regexFindCalls, 0); @Expect(diagnostics.ruleCandidateScans, 0)
        let prefix = "<pre class=\"codehl codehl-lang-cangjie\"><code>"
        @Expect(prefix + actual.lightHtml + "</code></pre>", full.lightHtml)
        @Expect(prefix + actual.darkHtml + "</code></pre>", full.darkHtml)
        @Expect(highlighter.renderTokenShell(actual.lightHtml, "cj"), full.lightHtml)
        @Expect(highlighter.renderTokenShell(actual.darkHtml, "cj"), full.darkHtml)
        let body = highlighter.renderTokenLineBody(line, options: options)
        @Expect(TokenHtmlRenderer().renderLineShell(body.lightHtml, 1, true), actual.lightHtml)
        @Expect(TokenHtmlRenderer().renderLineShell(body.darkHtml, 1, true), actual.darkHtml)
        @Expect(TokenHtmlRenderer().renderLineShell("opaque-child-slot", 1, true, visible: false), "")
        @Expect(hidden.lightHtml, ""); @Expect(hidden.darkHtml, "")
        let plain = TokenLineCache.create(highlighter.lineTokenizer("not-an-installed-language"), ["<text>"], "plain-v1")
        @Expect(plain.line(0).tokens.size, 0); @Expect(plain.line(0).outputState().isInitial(), true)
        @Expect(row.text, "let value = 1")
    }
}
