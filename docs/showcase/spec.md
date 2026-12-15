# 用仓颉规约构建双语网站

同一份《仓颉编程语言规约》，读者可以在网页里按章节检索，也可以下载 PDF 阅读。本次使用 [Cangjie/cangjie_spec](https://gitcode.com/Cangjie/cangjie_spec) 的 `8316ab3` 提交，在 Intel Mac 上用 Markit v1.0.0 发布包构建。正文包含 17 章和一份 BNF 附录。

## 中英文页面预览

中文站点的第九章「泛型」。正文中的语法规则、侧栏章节和本页目录同时可见。

![浏览器中生成的中文泛型章节](../assets/shots/spec-zh.png)

切换到英文目标后，相同文件名对应英文标题 Generics。下图使用深色主题。

![英文 Generics 章节的深色主题](../assets/shots/spec-en.png)

要在编辑时对照双语原文和渲染结果，请看 [VS Code 分栏预览](../getting-started/editor.md)。

## 下载规约源码

先[安装 CLI](../getting-started/install.md)，确认可以运行 `markit help --command render`。在一个新目录中执行以下命令。

```bash
git clone https://gitcode.com/Cangjie/cangjie_spec.git
cd cangjie_spec
git switch --detach 8316ab3
```

`docs` 存放章节，`build/website` 保存站点配置、目录和自定义资源。输入参数指向 `build/website`，这样 Markit 才能从目录文件找到章节及其顺序。

## 构建中英文站点

```bash
export cjHeapSize=8GB
markit render -i build/website -o target/website -c build/website/markit.json,build/website/markit.en.json
```

在本次 Intel Mac 的 Nightly 运行时上，默认堆设置曾导致构建中断或 UTF-8 错误。首行是本次复现实验的设置，其他小项目可以先使用默认值。

![终端中完成两种语言的构建并写入 target/website](../assets/shots/terminal-built.png)

## 检查页面和链接

在仓库根目录执行 `python3 -m http.server 8080 --directory target/website`，用浏览器打开下列页面。

| 检查项 | 本次结果 |
| --- | --- |
| [中文泛型](http://127.0.0.1:8080/zh/docs/Chapter_09_Generics.html) | 第九章标题为「泛型」 |
| [英文泛型](http://127.0.0.1:8080/en/docs/Chapter_09_Generics.html) | 同一章标题为 Generics |
| HTML 文件 | 41 个，包含目录页和入口页 |
| 本地引用与页内片段 | 2,325 个引用、907 个片段，检查结果为 0 个问题 |

最后一项使用规约仓库随附的检查脚本，可在相同目录复核。

```bash
python3 skills/cangjie-spec-translation/scripts/audit_links.py target/website
```

继续查看[构建进度和本地服务](terminal.md)，或[导出 PDF 和 Markdown](exports.md)。
