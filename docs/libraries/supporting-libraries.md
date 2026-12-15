<a id="supporting-libraries"></a>
# 如何组合开发工具

## 命令行与预览服务

[commandline](commandline.md) 解析端口、目录等选项。生成站点后，由 [live-server](live-server.md) 托管输出目录，通过 [fswatch](fswatch.md) 监听输入。监听目录要避开输出目录，以免生成的文件再次触发构建。

## 自动生成 API 参考

[dochir](dochir.md) 在编译时提取公开 API。把生成的 Markdown 放到独立目录，检查链接再纳入 [markit-kit](markit-kit.md) 的导航。手写的教程应当保存在生成目录之外。
