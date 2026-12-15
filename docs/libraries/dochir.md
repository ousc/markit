# dochir · 生成仓颉 API 文档

从编译器取得公开包、类型和成员信息，适合生成随代码一起更新的 API 手册。普通 Markdown 构建不需要加载该插件。

## 构建分为两个阶段

1. 编译器插件采集公开的 `stdx.chir.Package` 数据，将中间模型写入 `.dochir/model`。
2. `build.cj` 中的辅助函数聚合各个包，再按目标格式生成 Markdown 或网站。生成的 Markdown 可纳入手写文档的 Summary。

## 项目接入

将插件加入构建脚本依赖，并在目标平台的 `compile-option` 中配置实际插件路径。

```toml
[script-dependencies]
dochir = { path = "../dochir" }
```

编译器、`stdx.chir` 和 `stdx.plugin` 的版本必须匹配。Windows、Linux、macOS 分别使用 DLL、SO 和 dylib。具体路径取决于项目名和目标平台，参见[完整构建脚本](https://gitcode.com/Cangjie-TPC/markit/blob/main/dochir/README.md)。

## 构建脚本示例

```cangjie
import dochir.*

main(): Int64 {
    return dochirBuild(DocChirConfig(
        projectName: "my_package",
        outputRoot: "dochir-output",
        formats: ["markdown", "website"],
        defaultLang: "en",
        languages: ["en", "zh"],
        sourceRepository: "https://github.com/org/repo",
        sourceBranch: "main",
        assetRoot: "path/to/markit-kit/assets"
    ))
}
```

## 继续阅读

[查看源码](https://gitcode.com/Cangjie-TPC/markit/tree/main/dochir) · [选择其他库](project-map.md)
