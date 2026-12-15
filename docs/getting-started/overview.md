<a id="overview"></a>
# 用 Markit 发布第一份文档

先准备一篇 Markdown。用 `markit serve` 在本地实时预览，定稿后用 `markit render` 生成可以部署的静态站点。同一批章节还可以排成 PDF，或者合并成一个 Markdown 文件。

<div class="guide-links">
<a href="install.html"><b>01　安装 CLI</b><span>选对平台，解压后验证命令</span></a>
<a href="first-site.html"><b>02　创建文档站</b><span>建目录、启动预览、发布静态文件</span></a>
<a href="../showcase/spec.html"><b>03　构建双语站点</b><span>把仓颉规约构建成中英文网站</span></a>
</div>

## 仓颉规约文档站预览

下面是用 macOS Intel 发布包构建的《仓颉编程语言规约》第九章。左侧的章节顺序取自项目目录文件，右侧的小节来自当前文章中的标题。正文内的仓颉代码在生成时完成高亮。

![仓颉规约第九章泛型的中文文档页面](../assets/shots/spec-zh.png)

[查看完整构建命令、终端进度和 PDF 页面](../showcase/spec.md)

## 按任务找文档

| 我想做什么 | 从这里开始 |
| --- | --- |
| 写带高亮、数学公式、流程图的教程 | [功能演示](../showcase/features.md) |
| 编辑时查看未保存的变更 | [VS Code 预览](../getting-started/editor.md) |
| 查端口、构建参数与多语言设置 | [命令行](../cli/markit-cli.md) · [配置参考](../reference/markit-cli-config.md) |
| 弄清一篇 Markdown 如何变成整个站点 | [架构设计](../core-concepts/design.md) |
| 在仓颉程序中渲染 Markdown | [库与 API](../libraries/project-map.md) |
