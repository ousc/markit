# codehl · 语法高亮

给定语言名称和代码，构建时生成高亮 HTML。适合把高亮结果嵌入已有网页。需要自定义语言时同时准备 grammar 和主题，部署时保留对应资源。

## 引入 codehl

`codehl` 已发布到仓颉中心仓。独立使用代码高亮库时，在 `cjpm.toml` 中添加：

```toml
[dependencies]
codehl = { version = "0.1.0" }
```

## codehl 库能力

`codehl` 是 Markit 使用的纯仓颉构建期高亮库。它读取 VS Code/TextMate grammar JSON 和主题 JSON，生成 token 中间结构或 HTML 片段。JSON 解析依赖第三方库 [`seajson`](https://pkg.cangjie-lang.cn/package/seajson)。

```cangjie
import codehl.{Highlighter, HighlightOptions}

let highlighter = Highlighter()
let html = highlighter.highlight(
    "let value = 1",
    options: HighlightOptions(lang: "cangjie", themeName: "light-plus")
)

println(html)
```

核心能力：

| API | 用途 |
| --- | --- |
| `supportsLanguage(lang)` | 检查语言是否能解析到 tokenizer |
| `supportsTheme(theme)` | 检查主题是否可加载 |
| `codeToTokens(code, options)` | 输出 `CodeBlock` token IR |
| `highlight(code, options)` | 输出单主题 HTML |
| `highlightPlain(code, options)` | 输出 escaped plain HTML |
| `highlightDualTheme(code, options)` | 输出浅色/暗色双主题 wrapper |
| `highlightDualThemeFragments(code, options)` | 分别返回浅色/暗色 HTML 片段，便于上层写入节点 meta |

`HighlightOptions` 可设置 `lang`、`classPrefix`、`highlightLines`、`i18nLines`、`targetLang`、`themeName` 和 `theme`。Markit 的 Markdown 代码块语法会被解析为这些选项，再交给 `codehl` 生成最终 HTML。

[查看文档中的写法和效果](../features/code-highlighting.md)

## 继续阅读

[查看源码](https://gitcode.com/Cangjie-TPC/markit/tree/main/codehl) · [选择其他库](project-map.md)
