# 多语言与多格式发布

站点、PDF 和合并 Markdown 可以共用同一批正文。为每种格式维护单独的配置和目录文件，就能让网页按任务导航，同时让 PDF 保持书本的章节顺序。

## 两种语言，一套章节

以[仓颉规约实测](../showcase/spec.md)为例，`build/website/markit.md` 使用相对路径指向 `docs` 里的文章。下方是其中一条目录记录。

```markdown
- [泛型:en{Generics}:](../../docs/Chapter_09_Generics.md)
```

在 `markit.json` 中把 `i18n.target` 设为 `zh`，复制出 `markit.en.json` 并把目标设为 `en`。两份文件都引用同一个目录文件。正文也要提供翻译，切换目标语言只会选择已写好的内容。

```bash
markit render -i build/website -o target/website -c build/website/markit.json,build/website/markit.en.json
```

打开两个语言版本的同一章，检查标题和目录。缺少译文时先对照原稿的语言标记，再检查配置。

## 选择输出格式

| 配置中的 `format` | 交付内容 | 适合的工作 |
| --- | --- | --- |
| `website` | 页面、共享资源和搜索索引 | 在线阅读与检索 |
| `markdown` | 分章文件和 `merged.md` | 离线检索、审阅合稿 |
| `typst` | 可继续编辑的排版源文件 | 调整版式 |
| `pdf` | `merged.typ` 和 `merged.pdf` | 打印、归档和分发 |

网站可以一次传入多个配置。PDF 和 Markdown 每次传一个配置，分别写入独立的输出根目录。具体命令见[导出实测](../showcase/exports.md)。

## 部署前检查

1. 通过 HTTP 打开输出根目录，确认首页可以进入正文。
2. 搜索一个章节内的术语，检查跳转后语言和锚点。
3. 在手机宽度下检查菜单、长代码和表格，再检查深色主题。
4. 将整份输出部署到空目录，验证后再切换线上目录。保留前一次输出便于回退。
