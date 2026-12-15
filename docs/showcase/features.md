# 代码高亮、公式与流程图

下面的例子直接由本页渲染。把相同的 Markdown 粘到[第一篇文章](../getting-started/first-site.md)里，保存后可以对照结果。

## 让读者复制代码

在围栏后标明语言 `cangjie`。点击代码块上的复制按钮，粘贴到编辑器后检查行号是否被排除。

```cangjie
main() {
    let chapters = 17
    println("含附录共 ${chapters + 1} 篇")
}
```

[行高亮、多文件代码组和自定义语法](../features/code-highlighting.md)

## 将公式写进段落

输入 `$E=mc^2$` 会得到 $E=mc^2$。长公式可使用一对独占行的 `$$` 标记。

$$
\sum_{k=1}^{n} k = \frac{n(n+1)}{2}
$$

[查看更多数学公式](../features/math.md)

## 用文本画流程图

使用 `mermaid` 围栏描述节点和连线。下图展示了同一份原稿的三个交付目标。

```mermaid
flowchart LR
  A[Markdown] --> B[Markit]
  B --> C[Website]
  B --> D[PDF]
  B --> E[Markdown]
```

[图表语法和可用图种](../features/mermaid.md) · [体验流式输入](../advanced/ai-streaming.md)
