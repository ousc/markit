# 多语言与多格式发布

站点、PDF 和合并 Markdown 可以共用同一批正文。为每种格式维护单独的配置和目录文件，就能让网页按任务导航，同时让 PDF 保持书本的章节顺序。

## 配置中英文共用的章节目录

在[仓颉规约](../showcase/spec.md)的目录文件 `build/website/markit.md` 中，第九章的中文标题是「泛型」，英文标题是「Generics」。两个标题指向同一个 Markdown 文件。

```markdown
- [泛型:en{Generics}:](../../docs/Chapter_09_Generics.md)
```

将 `markit.json` 复制为 `markit.en.json`。两份配置的 `summary` 都引用 `markit.md`，分别把 `i18n.target` 设为 `zh` 和 `en`。Markit 按这个设置选取目录标题和正文译文，正文中的英文内容需要作者提供。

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
