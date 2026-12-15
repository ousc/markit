<img src="assets/markit-logo.svg" width="64" alt="Markit">

# Markit 文档

- [使用指南](getting-started/overview.md) · 安装二进制、建立站点、预览与发布
- [实测演示](showcase/spec.md) · 从仓颉规约生成双语站点、PDF 和 Markdown
- [架构设计](core-concepts/design.md) · 阅读模块依赖、解析流程和增量编辑设计
- [库与 API](libraries/project-map.md) · 按任务选择仓颉库，查看接入示例

## 在本地查看

在仓库根目录运行 `markit serve -i docs -o target/preview` 预览文档。要同时构建官网首页和文档，请执行以下命令。

```bash
bash website/build-docs.sh
python3 -m http.server 8080 --directory target/site
```

访问 [本地站点](http://127.0.0.1:8080/)。
