# markit-kit · 构建文档项目

需要在程序中读配置、解析目录、生成多语言站点或 PDF 时，调用 `markit_kit`。如果输入只是一段字符串，使用 [markit](markit-core.md) 更直接。

## 从源码构建

需要仓颉 SDK 1.1.0 或更新版本，以及 Node.js 20+ 和 npm。在完整仓库中执行：

```bash
git clone https://gitcode.com/Cangjie-TPC/markit.git
cd markit/markit-kit
cjpm build
```

构建前钩子会安装 `ts-render` 的 npm 依赖、构建浏览器脚本，并将同仓库 `codehl/assets` 中的语法和主题资源同步到本库的 `assets` 目录。开发时需要保留仓库的兄弟目录布局；PDF 输出还需要将 Typst 命令行工具加入 `PATH`。

## 在仓颉程序中使用

在调用方的 `cjpm.toml` 中添加源码依赖，将路径替换为本机完整仓库中的目录：

```toml
[dependencies]
markit_kit = { path = "/path/to/markit/markit-kit", output-type = "static" }
```

先完成上面的资源构建，再调用 `BuildCoordinator`：

```cangjie
import markit_kit.builders.BuildCoordinator

main(): Int64 {
    return Int64(BuildCoordinator.build(
        ["docs/markit.json"],
        "docs",
        "dist",
        "/path/to/markit/markit-kit/assets",
        parallelJobs: 2
    ))
}
```

`build` 返回 `0` 表示成功，`1` 表示失败。`assetRoot` 指向构建后的完整 `assets` 目录；部署程序时需要一同分发这些资源，并传入部署后的路径。

示例读取 `docs/markit.json`，以配置所在目录作为输入根目录，输出到 `dist`。完整构建会清理输出目录，因此输入文档和输出产物应放在不同目录。`configPaths` 为空时，会在 `inputPath` 对应位置自动查找 `markit.json`。`parallelJobs` 为 `1` 时串行构建，大于 `1` 时并行构建，`0` 时自动选择 CPU 核心数。

## 继续阅读

[查看源码](https://gitcode.com/Cangjie-TPC/markit/tree/main/markit-kit) · [选择其他库](project-map.md)
