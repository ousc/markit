# 查看构建进度与预览状态

[双语构建](spec.md)运行时，先观察语言和文件数量，再看解析及渲染进度。下面的终端画面由实际运行的 ANSI 输出回放截取。

## 构建进度

![中文目标正在处理第十份文档](../assets/shots/terminal-progress.png)

- `Building language 1/2: zh` 表示正在生成第一种语言。后面还会处理英文。
- `Analyzed 18 files` 对应规约的 17 章和附录。
- `rendered` 和 `parsed` 分别记录渲染与解析进度。进度达到总数后，还要等待索引、首页和共享资源写入完成。

## 启动预览

下面只预览中文，另用 `target/preview` 保存临时文件，避免覆盖双语站点。在规约仓库根目录执行：

```bash
export cjHeapSize=8GB
markit serve -i build/website -o target/preview -c build/website/markit.json -p 8086
```

![实际 serve 输出，包含配置表格、8086 监听地址和文件监听状态](../assets/shots/terminal-serve.png)

看到 `Server started` 后打开 [本地预览](http://127.0.0.1:8086/)。最后两行显示文件监听是否开启，以及正在监听哪个目录。

## 验证热重载

在[第一个站点](../getting-started/first-site.md)里修改 `docs/welcome.md` 的标题并保存，观察浏览器是否更新。规约项目将正文放在输入目录外，排查时先核对终端的 `Watching` 路径。若外部改动未触发重建，重新执行构建命令。按 Ctrl+C 可以停止服务。
