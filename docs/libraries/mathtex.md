# mathtex · 数学排版

在仓颉程序中把 TeX 数学表达式转成网页或排版输出。浏览器中需要配套的样式和字体，输出 HTML 与 MathML 时还可保留机器可读的数学结构。

## 引入 mathtex

`mathtex` 已发布到仓颉中心仓。独立使用数学公式渲染库时，在 `cjpm.toml` 中添加：

```toml
[dependencies]
mathtex = { version = "0.1.0" }
```

## Cangjie API

```cangjie
import mathtex.{MathRenderOptions, MathRenderer, MathTex}

let renderer = MathRenderer()

let html = renderer.renderHtmlAndMathMl(
    "\\sum\\limits_{i=1}^n x_i",
    options: MathRenderOptions(displayMode: true)
)

let typst = renderer.renderTypst("\\frac{a}{b}")

let parser = MathTex().createSession(displayMode: false)
parser.feed("E = ")
parser.feed("mc^2")
let parsed = parser.finalize()
```

`MathRenderResult` 会给出渲染结果、是否完全支持以及诊断信息，适合在构建器、服务端或测试中做清晰的错误处理。

[查看文档中的写法和效果](../features/math.md)

## 继续阅读

[查看源码](https://gitcode.com/Cangjie-TPC/markit/tree/main/mathtex) · [选择其他库](project-map.md)
