package mathtex.core

import mathtex.html.HtmlMathWriter
import mathtex.mathml.MathMlWriter
import mathtex.ast.{MathErrorNode, MathNode, MathExpression}
import mathtex.parser.TexCommandRegistry
import mathtex.typst.MathTypstWriter

public class MathRenderer {
    private static let sharedCache = MathRenderCache()
    private let cache: MathRenderCache
    public MathRenderer(cache!: ?MathRenderCache = None) { this.cache = cache ?? sharedCache }

    public static func sharedCacheStats(): MathRenderCacheStats { return sharedCache.stats }

    public func renderHtmlAndMathMl(tex: String, options!: MathRenderOptions = MathRenderOptions()): MathRenderResult {
        return render(tex, MathOutputMode.HtmlAndMathMl, options)
    }

    public func renderHtml(tex: String, options!: MathRenderOptions = MathRenderOptions()): MathRenderResult {
        return render(tex, MathOutputMode.Html, options)
    }

    public func renderMathMl(tex: String, options!: MathRenderOptions = MathRenderOptions()): MathRenderResult {
        return render(tex, MathOutputMode.MathMl, options)
    }

    public func renderTypst(tex: String, options!: MathRenderOptions = MathRenderOptions()): MathRenderResult {
        return render(tex, MathOutputMode.Typst, options)
    }

    public func supportsCommand(_name: String): Bool {
        return TexCommandRegistry.supports(_name)
    }

    public func render(tex: String, mode: MathOutputMode, options: MathRenderOptions): MathRenderResult {
        return cache.render(tex, mode, options)
    }
    // A content cache may finish an obsolete computation, but a caller's
    // document/unit/configuration revision must still match before publishing.
    public func renderIfCurrent(tex: String, mode: MathOutputMode, options: MathRenderOptions,
        isCurrent: () -> Bool): ?MathRenderResult {
        if (!isCurrent()) { return None }
        let result = render(tex, mode, options)
        return if (isCurrent()) { Some(result) } else { None }
    }
    static func expressionSupported(expression: MathExpression): Bool { return !hasError(expression.root) }
    static func renderParsed(expression: MathExpression, tex: String, mode: MathOutputMode, options: MathRenderOptions): MathRenderResult {
        let supported = expressionSupported(expression)
        let diagnostics: Array<String> = if (supported) { [] } else { ["Unsupported TeX expression"] }
        if (!supported && options.throwOnError) {
            throw IllegalArgumentException("Unsupported TeX expression: ${tex}")
        }
        match (mode) {
            case MathOutputMode.Html => return MathRenderResult(
                HtmlMathWriter().writeHtml(expression, options.classPrefix, options.errorColor),
                diagnostics: diagnostics,
                supported: supported
            )
            case MathOutputMode.MathMl => return MathRenderResult(
                MathMlWriter().write(expression),
                diagnostics: diagnostics,
                supported: supported
            )
            case MathOutputMode.HtmlAndMathMl => return MathRenderResult(
                HtmlMathWriter().writeHtmlAndMathMl(expression, options.classPrefix, options.errorColor),
                diagnostics: diagnostics,
                supported: supported
            )
            case MathOutputMode.Typst => return MathRenderResult(
                if (options.displayMode) {
                    MathTypstWriter().writeBlock(expression)
                } else {
                    MathTypstWriter().writeInline(expression)
                },
                diagnostics: diagnostics,
                supported: supported
            )
        }
    }

    private static func hasError(node: MathNode): Bool {
        if (let _: MathErrorNode <- node) {
            return true
        }
        for (child in node.children) {
            if (hasError(child)) {
                return true
            }
        }
        return false
    }

}
