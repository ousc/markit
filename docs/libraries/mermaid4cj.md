# mermaid4cj · 图表渲染

从 Mermaid 文本生成图表。静态网页可使用带主题的 HTML，导出 PDF 或交给其他排版工具时可选择独立 SVG。

## 引入 mermaid4cj

`mermaid4cj` 已发布到仓颉中心仓。独立使用 Mermaid SVG 渲染库时，在 `cjpm.toml` 中添加：

```toml
[dependencies]
mermaid4cj = { version = "0.1.0" }
```

## Cangjie API

网站 HTML 使用 `renderMarkitHtml`：

```cangjie
import mermaid4cj.{MermaidRenderer, MermaidHtmlOptions}

let result = MermaidRenderer().renderMarkitHtml(
    source,
    options: MermaidHtmlOptions(
        classPrefix: "mk-mermaid",
        idPrefix: "page-1-mermaid-0"
    )
)

if (result.supported) {
    println(result.html)
}
```

独立宿主页可使用 `MermaidRenderer.markitThemeCss()` 提供的 CSS 变量配色。独立 SVG 使用 `renderSvg`：

```cangjie
import mermaid4cj.{MermaidRenderer, MermaidRenderOptions, ThemeTokens}

let result = MermaidRenderer().renderSvg(
    "flowchart TD\nA[Start] --> B[Done]",
    options: MermaidRenderOptions(
        classPrefix: "mk-mermaid",
        idPrefix: "page-1-mermaid-0"
    )
)

if (result.supported) {
    println(result.svg)
}
```

同一份源码需要生成多个独立 SVG 或 PDF 资产时，可以先 parse 再多次 render，减少重复扫描。

[查看文档中的写法和效果](../features/mermaid.md)

## 继续阅读

[查看源码](https://gitcode.com/Cangjie-TPC/markit/tree/main/mermaid4cj) · [选择其他库](project-map.md)
