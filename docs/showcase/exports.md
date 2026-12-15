# 将仓颉规约导出为 PDF 和 Markdown

沿用[双语案例](spec.md)中的仓库和版本。这次只导出中文，两个输出目录分别保存，方便比对。

## 生成可以打印的 PDF

先确认 `typst --version` 可用。本次使用 Typst 0.14.2。

```bash
export cjHeapSize=8GB
markit render -i build/pdf -o target/pdf -c build/pdf/markit.json
```

打开 `target/pdf/zh/merged.pdf`。本次生成 400 页 A4，文件大小为 6,747,302 字节。字体和 Typst 版本变化可能影响分页。下图直接取自生成文件第 100 页。

![生成的仓颉规约 PDF 第 100 页，含语法高亮和中文解释](../assets/shots/spec-pdf.png)

要微调排版，可从 `target/pdf/zh/merged.typ` 入手。保留旁边的章节文件和资源。需要长期保留的修改应写回模板或输入文件，下次构建会清理输出。

## 合并为一个 Markdown 文件

```bash
markit render -i build/markdown -o target/markdown -c build/markdown/markit.json
```

本次生成的 `target/markdown/zh/merged.md` 为 590,091 字节，以「1 词法结构」开头。用编辑器查找「仓颉语法」可以核对附录和正文之间的链接。要单独审阅某一章，打开同目录的 `docs` 子目录。

![终端读取实际生成的 merged.md 前十二行](../assets/shots/terminal-markdown.png)
