# 创建第一个文档站

建一个空目录，在里面创建 `docs` 文件夹。下面三份文件分别负责站点配置、导航和正文。所有命令都在 `docs` 的上一级运行。

## 创建站点配置

创建 `docs/markit.json`。先只建一个叫「指南」的栏目。

```json
{
  "title": "我的手册",
  "format": "website",
  "theme": "arctic",
  "toc": true,
  "i18n": { "default": "zh", "target": "zh" },
  "summary": [{ "file": "markit.md", "label": "指南" }]
}
```

## 配置侧栏导航

创建 `docs/markit.md`。一级标题定义侧栏分组，列表条目决定文章顺序。路径相对于这份目录文件。

```markdown
# 入门

- [欢迎](welcome.md)
```

再创建 `docs/welcome.md`。二级标题会出现在右侧的本页目录里。

```markdown
# 欢迎

这是我的第一篇文档。

## 下一步

修改这一行，保存后查看预览。
```

## 启动本地预览

```bash
markit serve -i docs -o target/preview -p 8080
```

打开 [欢迎页](http://127.0.0.1:8080/zh/welcome.html)，修改 `welcome.md` 并保存，观察浏览器刷新。端口被占用时，把命令和地址中的 `8080` 一起改为 `8081`。按 Ctrl+C 停止服务。

## 生成可部署的文件

> 完整构建会清理输出目录。为每个目标指定独立目录，切勿把源码目录、仓库根目录或已有站点作为输出目录。

```bash
markit render -i docs -o target/site -c docs/markit.json
```

检查 `target/site/zh/welcome.html`。部署时复制 `target/site` 内的所有文件，包括根目录入口和共享资源。只复制 `zh` 会丢失样式和脚本。

## 加入下一篇文章

在 `docs` 下创建 `install.md`，在 `markit.md` 列表末尾新增 `- [安装](install.md)`，然后再次构建。要给不同读者安排独立栏目，可以在 `summary` 中继续添加目录文件。参考[仓颉规约实测](../showcase/spec.md)了解怎样复用同一批章节。
