# mermaid4cj

`mermaid4cj` 是一个用仓颉实现的构建期 Mermaid 渲染库，主要服务于 Markit/markit-cli。

它在 Markdown 编译阶段把支持的 Mermaid 图表渲染成静态 SVG。网站页面不需要加载 Mermaid JS；PDF/Typst 输出也可以直接引用生成好的 SVG 资产。

当前分支支持 33 种图表。各图声明见[支持列表](#support-matrix)，逐例输出见 [Mermaid.js 离线对照画廊](mermaid4cj-gallery.html)。

## Public API

Import from the package root:

```cangjie
import mermaid4cj.{
    MermaidRenderer,
    MermaidRenderOptions,
    MermaidHtmlOptions,
    ThemeTokens
}
```

### SVG string

用于获取独立 SVG 字符串，由调用方管理保存或后续处理。

```cangjie
let result = MermaidRenderer().renderSvg(
    "flowchart TD\nA[Start] --> B[Done]",
    options: MermaidRenderOptions(
        classPrefix: "mk-mermaid",
        idPrefix: "page-1-mermaid-0",
        title: "Build flow"
    )
)

if (result.supported) {
    let svg = result.svg
}
```

### Parse once, render multiple times

同一份 Mermaid 源码需要渲染多个变体时，可以先 parse 再 render，避免重复扫描源码。

```cangjie
let renderer = MermaidRenderer()
let parsed = renderer.parseFlowchart(source)

let light = renderer.renderFlowchartSvg(
    parsed,
    options: MermaidRenderOptions(idPrefix: "diagram-light")
)
let dark = renderer.renderFlowchartSvg(
    parsed,
    options: MermaidRenderOptions(tokens: ThemeTokens(surface: "#374151", foreground: "#f9fafb"), idPrefix: "diagram-dark")
)
```

`MermaidRenderer` uses a shared bounded `MermaidRenderCache` by default. The cache reuses prepared diagrams for matching source and stores SVG or HTML for matching cacheable output options. Pass `cache: cache` to use a caller-owned cache.

`renderSvgIfCurrent` and `renderMarkitHtmlIfCurrent` check the caller's predicate before and after rendering. They return `None` when the request is obsolete. A change to the diagram source prepares a new diagram.

### SVG stream

调用方已有 `OutputStream` 时可以直接写流。

```cangjie
MermaidRenderer().renderSvgToStream(source, out)
```

### SVG file

用于 `markit-cli` 生成 Typst/PDF 资产，父目录会自动创建。

```cangjie
let result = MermaidRenderer().renderSvgFile(
    source,
    Path("assets/typst/page-mermaid-0.svg"),
    options: MermaidRenderOptions(idPrefix: "page-mermaid-0")
)
```

SVG 字符串、文件和流输出使用显式颜色，可直接交给 Typst/PDF。通过 `ThemeTokens` 设置九个角色颜色，通过 `seriesColors` 设置最多八个系列颜色。需要静态解析 CSS 变量时，在 `resolvedVariables` 中传入实际变量值。

## Markit HTML API

`renderMarkitHtml` 输出一份内联 SVG，不需要浏览器端 Mermaid runtime。颜色从宿主页继承，切换颜色不会重新解析、布局或替换 SVG。

```cangjie
let html = MermaidRenderer().renderMarkitHtml(
    source,
    options: MermaidHtmlOptions(
        classPrefix: "mk-mermaid",
        idPrefix: "page-1-mermaid-0",
        title: "Build flow"
    )
).html
```

```html
<div class="mk-mermaid-container mermaid4cj-container"
     data-mermaid4cj="native" data-mermaid4cj-theme="css">
  <div class="mk-mermaid-diagram mk-mermaid-theme-css">
    <svg id="page-1-mermaid-0-css">...</svg>
  </div>
</div>
```

每份 SVG 的节点、marker 和样式使用确定性的 ID 前缀。`includeSource: true` 可以附带转义后的源码。返回结果提供 `html`、`diagnostics` 和 `supported`。`renderMarkitHtmlToStream(source, out)` 可以将同样的 HTML 直接写入流。

## CSS Color Themes

网站入口使用 mermaid4cj 的 CSS 主题变量，宿主页切换它们时复用同一份 SVG。可以在文档或图表容器上设置：

```css
.my-document {
  --mmd-surface: #edf4f5;
  --mmd-border: #397a89;
  --mmd-fg: #20383e;
  --mmd-line: #527c88;
  --mmd-series-1: #397a89;
}
```

九个角色为 `--mmd-bg`、`--mmd-fg`、`--mmd-muted`、`--mmd-line`、`--mmd-surface`、`--mmd-surface-alt`、`--mmd-border`、`--mmd-accent`、`--mmd-critical`。`--mmd-bg` 用于不透明文字衬底等纸面角色，SVG 画布保持透明。

系列颜色使用 `--mmd-series-1` 至 `--mmd-series-8`。Pie 读取 `themeVariables.pie1..8`，Mindmap 读取 `themeVariables.cScale1..8`。可判断对比度的自定义系列使用 `--mmd-fg-on-light` / `--mmd-fg-on-dark`。作者 `classDef` / `style` 仍由同一 CSS 级联决定。

Arctic 主题定义页面明暗配色。独立宿主页可加入 `MermaidRenderer.markitThemeCss()` 返回的变量定义。HTML 使用 `renderMarkitHtml`；独立文件、流和 PDF 使用对应的 SVG 入口和显式 `ThemeTokens`。

## Support Matrix

在 Markdown 中使用 `mermaid` 代码块，将表中的声明写在图表正文的第一行。下表列出 mermaid4cj 支持的 33 种图及常用写法。

| 图表 | 代码块中的图表声明 | 支持示例 |
| --- | --- | --- |
| 流程图 | `flowchart`、`graph` | 节点、连线、子图、方向和作者样式 |
| 时序图 | `sequenceDiagram` | 参与者、消息、激活区间、注释和分支 |
| 类图 | `classDiagram` | 类成员、泛型、命名空间和关系标签 |
| 实体关系图 | `erDiagram` | 实体属性、键、基数和关系标签 |
| 甘特图 | `gantt` | 分组、任务依赖、里程碑和紧凑排程 |
| 饼图 | `pie` | 数值、百分比、图例和数据标签 |
| 思维导图 | `mindmap` | 分支层级、节点形状和自适应布局 |
| 状态图 | `stateDiagram`、`stateDiagram-v2` | 状态转换、复合状态、方向和注释 |
| 架构图 | `architecture-beta` | 服务、分组和连接端口 |
| Git 分支图 | `gitGraph` | 提交、分支与合并 |
| XY 图 | `xychart` | 坐标轴、折线和柱形 |
| 时间线 | `timeline` | 时期、分段和事件 |
| 块图 | `block-beta` | 网格、块和连接线 |
| C4 图 | `C4Context`、`C4Container`、`C4Component`、`C4Dynamic`、`C4Deployment` | 上下文、容器、组件、交互和部署视图 |
| 看板 | `kanban` | 按列组织卡片 |
| 用户旅程图 | `journey` | 分段、任务和参与者 |
| 象限图 | `quadrantChart` | 坐标轴、象限和数据点 |
| 需求图 | `requirementDiagram` | 需求、元素和关系 |
| 用例图 | `usecase-beta` | 参与者、用例和系统边界 |
| 泳道图 | `swimlane-beta` | 泳道和跨泳道连线 |
| 目录树 | `treeView-beta` | 目录层级和连接引导线 |
| 桑基图 | `sankey` | 节点间的流量 |
| 数据包图 | `packet` | 字段和位区间 |
| 雷达图 | `radar-beta` | 多轴数值和图例 |
| 矩形树图 | `treemap-beta` | 层级和面积占比 |
| 铁路图 | `railroad-beta`、`railroad-ebnf-beta`、`railroad-abnf-beta`、`railroad-peg-beta` | 文法规则、分支和重复 |
| 韦恩图 | `venn-beta` | 集合与交集 |
| 鱼骨图 | `ishikawa-beta` | 原因与分支 |
| Agent 流程图 | `agentflow-beta` | 流程分组和语义连线 |
| 事件建模图 | `eventmodeling` | 按时间排列事件与界面 |
| Wardley 地图 | `wardley-beta` | 组件、依赖和演化位置 |
| Cynefin 图 | `cynefin-beta` | 决策域和边界 |
| 版本信息 | `info` | 显示 mermaid4cj 品牌 |

仓库收录 4,340 个输入，含有效图和预期拒绝的输入。下载[离线画廊](mermaid4cj-gallery.html)后直接打开，可查看 mermaid4cj 与 Mermaid.js 12.1.0 对同一输入的输出或诊断。


### Flowchart Boundary

`flowchart` 当前覆盖 Markit 文档中的主力场景：

- `graph` / `flowchart`
- `flowchart-v2` / `flowchart-elk` are accepted as flowchart aliases
- directions: `TD`, `TB`, `BT`, `LR`, `RL`, plus Mermaid aliases `>`, `<`, `^`, `v`
- common nodes: rectangle, rounded, circle, stadium, diamond, subroutine, database/cylinder, document, cloud, delay, brace, text, and many Mermaid node-data shape aliases
- edges: open, point, circle, cross, thick, dotted, and point double-ended variants such as `---`, `-->`, `--o`, `--x`, `==>`, `-.->`, `<-->`, `<==>`, `<-.->`
- edge IDs: `A e1@--> B`
- chained edges: `A-->B-->C`
- multiple targets: `A --> B & C`
- edge labels: `-->|label|`, `-- label -->`, `-. label .->`
- basic `classDef`, `class`, and `style` for `fill`, `stroke`, `color`
- comments beginning with `%%`
- pure SVG text labels for Typst/PDF output
- deterministic fallback SVG for unsupported diagrams

## Markit Integration

Markit 的 Mermaid 代码块由 `mermaid4cj` 在构建期渲染：

- 网站输出使用 `renderMarkitHtml`，写入一份内联 SVG，由继承的 CSS 颜色变量切换明暗主题。
- PDF/Typst 输出使用单主题 SVG 文件，Typst 直接引用该 SVG。
- 生成的网站不加载 Mermaid JS。
- 不支持的 Mermaid 图会保留稳定错误 SVG 和诊断信息，避免构建期静默失败。

## Verification

常用验证命令：

```powershell
cd mermaid4cj
cjpm test --no-progress

cd ..\markit-cli
cjpm build --skip-script -V
.\target\release\bin\main.exe render -i .\example -o ..\target\example-mermaid-pdf
```

最近一次完整验证状态：

- `mermaid4cj`: full test suite passed。
- `markit-cli` example PDF 可以生成 `target/example-mermaid-pdf/zh/merged.pdf`。

## Known Boundaries

其他图种会返回 `supported: false`、诊断信息和错误 SVG。图表在构建期生成，浏览器中的点击回调和动态布局不在支持范围内。
