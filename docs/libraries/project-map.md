<a id="project-map"></a>
# 按任务选择仓颉库

文档作者可以直接[运行 CLI](../getting-started/install.md)。如果你在开发工具、编辑器或服务端应用，先确定要处理的输入，再决定引入哪个库。

## 解析 Markdown 与构建站点

| 你的输入与目标 | 入口 |
| --- | --- |
| 一段 Markdown，输出 HTML、Typst 或结构化结果 | [markit](markit-core.md) |
| 多个文件、目录和配置，输出一整个站点或 PDF | [markit-kit](markit-kit.md) |
| 不断到来的文本片段，边接收边展示 | [markit 的会话 API](../advanced/streaming-incremental.md) |

## 代码高亮、公式与图表

| 输入 | 库 | 输出 |
| --- | --- | --- |
| 源代码与语言标记 | [codehl](codehl.md) | 带语法高亮的代码 |
| TeX 数学表达式 | [mathtex](mathtex.md) | HTML、MathML 或 Typst |
| Mermaid 图表声明 | [mermaid4cj](mermaid4cj.md) | SVG 或带主题的 HTML |

## 构建开发工具

- [commandline](commandline.md)　组织子命令、选项和终端进度。
- [fswatch](fswatch.md)　把目录变化转换成文件事件。
- [live-server](live-server.md)　托管已生成的静态目录，连接变更监听和刷新。
- [dochir](dochir.md)　从仓颉编译器模型提取公开 API，生成参考文档。

首次接入可以从[仓颉代码示例](../getting-started/quick-start.md)开始。要查看各库在一个项目里怎样配合，阅读[模块如何协作](../core-concepts/design.md)。
