# 在 VS Code 中预览

在 VS Code 中打开[仓颉规约](../showcase/spec.md)的 `docs/Chapter_09_Generics.md`。左侧是中英文原文，右侧是 Markit Preview 渲染的当前语言版本。点击截图可查看原图。

## 预览中文和英文

首次打开预览时选择 `zh`。右侧显示「9 泛型」，下方的「9.1 类型形参与类型变元」沿用规约的章节编号。

[![VS Code 中的双语 Markdown 原文与中文预览「9 泛型」](../assets/shots/spec-vscode.png)](../assets/shots/spec-vscode.png)

点击底部状态栏的 `Markit: zh`，选择 `en`。右侧标题变为「9 Generics」，正文切换为同一文件中 `:::en` 标记内的英文译文。

[![切换语言后，同一份 Markdown 在右侧显示英文预览「9 Generics」](../assets/shots/spec-vscode-en.png)](../assets/shots/spec-vscode-en.png)

## 安装扩展并打开预览

需要 VS Code 1.85 或以上版本、[Markit CLI](install.md) 和 [Markit Preview 0.1.0](https://github.com/ousc/markit/releases/download/v1.0.0/markit-preview-0.1.0.vsix)。扩展负责连接编辑器，本机 CLI 负责解析和渲染。

1. 在扩展面板的「…」菜单中选择「从 VSIX 安装」，选中下载的文件。升级后按提示重新加载窗口。
2. 打开可信的文档项目文件夹，确保配置、目录和被引用的文件都在工作区内。
3. 打开 Markdown 正文，运行 `Markit: Open Preview to the Side`。
4. 如果未检测到 CLI，点击预览里的「选择 Markit 可执行文件」，选择解压目录中的 `markit` 或 `markit.exe`。选择后会自动重新打开当前预览。
5. 首次打开多语言项目时选择语言。以后可用状态栏切换。

## 验证同步

在编辑器里修改标题，先不保存，观察右侧文字是否更新。再滚动或选中一段正文，检查另一侧是否定位到相应内容。浏览器中的 `serve` 依赖磁盘保存事件，扩展可以接收编辑器中尚未保存的改动。

## 找不到「选择 Markit 可执行文件」按钮

![Markit Preview 0.1.0 的配置页，提供选择可执行文件和下载 CLI 两个按钮](../assets/shots/preview-setup.png)

图中为已打包插件的配置页，使用 Chromium 加载扩展 Webview 内容并模拟深色主题。

检查扩展版本。旧版本可以通过命令面板运行 `Markit: Select Executable`。路径已失效时重新选择文件，并确认同级存在 `assets/js/markit.bundle.js`。若需要排查启动错误，请在「输出」中选择 Markit Preview。
