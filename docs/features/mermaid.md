<a id="mermaid"></a>
# Mermaid 图表

Markit 的 Mermaid 图表由 `mermaid4cj` 提供。它在构建阶段把 Markdown 中的 Mermaid 代码块渲染为静态 SVG，生成的网站不需要加载 Mermaid JS；PDF/Typst 输出也可以直接引用 SVG 资产。网站使用一份内联 SVG，通过 CSS 颜色变量切换明暗或自定义配色；文件导出使用已解析的固定颜色。

## 引入 mermaid4cj

`mermaid4cj` 已发布到仓颉中心仓。独立使用 Mermaid SVG 渲染库时，在 `cjpm.toml` 中添加：

```toml
[dependencies]
mermaid4cj = { version = "0.1.0" }
```

## Markdown 写法

````markdown
```mermaid
flowchart LR
    A["Markdown"] --> B["Markit"]
    B --> C["HTML / PDF / Typst"]
```
````

markit-cli 会识别语言为 `mermaid` 的 fenced code block，并在构建阶段生成图表。

## 常用图表示例

### Flowchart

```mermaid
flowchart LR
    A["写 Markdown"] --> B["markit-cli render"]
    B --> C["生成网站"]
    B --> D["生成 Typst / PDF"]
    B --> E["生成 JSON / AST"]
```

flowchart 支持常见方向、节点形状、边标签、子图、class/style 和多目标边：

```mermaid
flowchart TD
    subgraph Build["构建流程"]
        Source[Markdown 源文件] --> Parse{解析成功?}
        Parse -- 是 --> Html[HTML 页面]
        Parse -- 是 --> Pdf[PDF 资产]
        Parse -- 否 --> Error[诊断信息]
    end

    classDef ok fill:#ecfdf5,stroke:#10b981,color:#065f46
    classDef warn fill:#fff7ed,stroke:#f97316,color:#7c2d12
    class Html,Pdf ok
    class Error warn
```

### Sequence Diagram

```mermaid
sequenceDiagram
    participant User as 文档作者
    participant CLI as markit-cli
    participant Core as markit
    participant Site as 静态网站

    User->>CLI: markit render -i docs -o dist
    CLI->>Core: parse Markdown
    Core-->>CLI: AST + rich content
    CLI->>Site: write HTML assets
```

### Class Diagram

```mermaid
classDiagram
    class Markit {
        +parse(markdown)
        +createSession()
    }
    class ParseOutput {
        +toHtml()
        +toMarkdown()
        +toTypst()
    }
    Markit --> ParseOutput
```

### ER Diagram

```mermaid
erDiagram
    CUSTOMER ||--o{ ORDER : places
    ORDER ||--|{ LINE_ITEM : contains
    CUSTOMER }|..|{ DELIVERY_ADDRESS : uses
    PRODUCT ||--o{ LINE_ITEM : includes
```

### Gantt

```mermaid
gantt
    title 文档站发布计划
    dateFormat  YYYY-MM-DD
    section Docs
    信息架构      :done,    a1, 2026-06-01, 2d
    功能页补充    :active,  a2, after a1, 3d
    section Build
    站点生成      :b1, after a2, 1d
    发布校验      :b2, after b1, 1d
```

### Pie

```mermaid
pie showData
    title 文档内容组成
    "指南" : 35
    "API" : 30
    "示例" : 25
    "参考" : 10
```

### Mindmap

```mermaid
mindmap
  root((Markit))
    CLI
      render
      serve
      pdf
    Parser
      CommonMark
      GFM
      i18n
    Rich Content
      codehl
      mathtex
      mermaid4cj
```

### State Diagram

```mermaid
stateDiagram-v2
    [*] --> Draft
    Draft --> Built: render
    Built --> Preview: serve
    Preview --> Published: deploy
    Preview --> Draft: edit
    Published --> [*]
```

## 支持的图表

当前仓库版本可在 Markdown 中渲染 33 种图表。上面的八个示例展示了常用写法。完整的[图表声明列表](https://gitcode.com/Cangjie-TPC/markit/blob/main/mermaid4cj/README.md#support-matrix)列出了其余图种，包括架构图、泳道图、桑基图、雷达图和事件建模图。部分声明需要保留 `-beta` 后缀，例如泳道图使用 `swimlane-beta LR`。

下载 [Mermaid.js 离线对照画廊](https://gitcode.com/Cangjie-TPC/markit/raw/main/mermaid4cj/mermaid4cj-gallery.html)后，可按图种或输入搜索 4,340 个用例，查看同一份源码在两个渲染器中的结果。

不支持的 Mermaid 类型会输出稳定的错误 SVG 和诊断信息，避免构建时静默生成错误图。

## 主题输出

网站输出一份内联 SVG，颜色通过 `--mmd-*` CSS 变量从宿主页继承。Arctic 主题在页面明暗模式之间切换这些变量；SVG 节点和布局保持原样，无需浏览器端重新渲染。

```html
<div class="mk-mermaid-container" data-mermaid4cj="native" data-mermaid4cj-theme="css">
  <div class="mk-mermaid-diagram mk-mermaid-theme-css"><svg>...</svg></div>
</div>
```

可以在文档或图表容器上定义 `--mmd-surface`、`--mmd-border`、`--mmd-fg`、`--mmd-line` 和 `--mmd-series-1` 至 `--mmd-series-8` 等变量来设置配色。源码中显式声明的 `style` / `classDef` 颜色保持不变。

PDF/Typst 输出使用已解析为固定颜色的单主题 SVG 文件，由 Typst 直接引用。完整主题 API 和变量表见 [mermaid4cj README](https://gitcode.com/Cangjie-TPC/markit/blob/main/mermaid4cj/README.md#css-color-themes)。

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
