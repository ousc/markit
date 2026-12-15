<a href="https://markit.cangjie.design/"><img src="../assets/logo.png" width="80" alt="Markit"></a>

# Markit CLI

> Build Markdown outputs, serve documentation locally, and run persistent editor previews.

## 🚀 功能特性

- **渲染转换**: 支持 Markdown 文件转换为 Website/PDF/Markdown/Typst/... 格式
- **HTTP预览**: 内置HTTP服务器，支持实时预览
- **文件监控/热重载**: 自动检测文件变化并实时渲染
- **multi tab代码块，全网最好的 Cangjie 代码高亮支持**
- **高性能，支持并行转换**
- **Editor preview** runs a persistent worker that accepts versioned document edits and publishes render transactions.

## Parser integration

CLI 侧通过配置构造 parser，不再伸进 `PluginRegistry` 修改插件实例状态：

```cangjie
let parser = CliMarkitFactory.build(
    config,
    linkConfig: Some(linkConfig),
    currentPagePath: currentPagePath,
    headingInitialState: Some(headingInitialState)
)

let output = parser.parse(content)
let document = CliMarkitFactory.documentOf(output)
```

这让 CLI 可以独立处理 FileTree、HeadingInfo、RenderMode、heading numbering 和 i18n 配置，同时保持 `markit` core 干净可插拔。

## 📖 使用说明

[📖完整命令行选项和配置项文档](documentation.md)

## Prebuilt binaries

When a release provides prebuilt archives, download the one for your platform from the [official Markit releases](https://github.com/ousc/markit/releases). Keep the bundled `assets/` directory next to the executable.

```bash
export PATH="/path/to/markit-cli:$PATH"
markit help --command render
```

## Build from source

Use Cangjie SDK 1.1.0 or newer and Node.js 20 or newer with npm.

```bash
git clone https://gitcode.com/Cangjie-TPC/markit.git
cd markit/markit-cli
cjpm build
./target/release/bin/main help --command render
```

On Windows the executable is `target/release/bin/main.exe`. If you move it, move its adjacent `assets/` directory with it. Install Typst for PDF output.

### 渲染 markit

将 Markdown 文件转换为各种格式：

```bash
# 转换单个文件
./markit render -i input.md -o output

# 转换目录（会自动读取 markit.json）
./markit render -i ./docs -o ./output

# 多语言
./markit render -i ./docs -o ./output -c=path/to/markit.json,path/to/markit-en.json
```

### serve 命令

启动HTTP预览服务器：

```bash
# 基本用法
./markit serve -i ./docs

# 自定义主机和端口
./markit serve -i ./docs -H 0.0.0.0 -p 3000

# 文件监控默认开启
./markit serve -i ./docs -w false
```

## ⚙️ 命令参数

### render 命令参数

- `-i, --input`: 输入文件或目录 (必需)
- `-o, --output`: 输出路径 (默认: ./processed)
- 输出格式通过 `markit.json` 中的 `format` 指定，支持 `website` / `pdf` / `markdown` / `typst`

### serve 命令参数

- `-i, --input`: 输入文件或目录 (必需)
- `-H, --host`: 服务器主机 (默认: 127.0.0.1)
- `-p, --port`: 服务器端口 (默认: 8080)
- `-w, --watch`: 启用文件监控 (默认: true)
- `serve` 仅用于 `website` 模式

### Single-page output

`render --page` accepts the absolute path of a Markdown page in a website project. It writes the requested page while keeping the project's Summary, heading, link, and numbering context. Use `render` without `--page` to build the full site.

```bash
markit render --input ./docs --output ./output --page /absolute/path/to/docs/chapter.md
```

### Persistent editor worker

The [VS Code extension](../vscode-extension/README.md) starts `markit worker --client PORT` after opening a TCP listener on `127.0.0.1`. The worker connects with Cangjie's `std.net.TcpSocket`, keeps document sessions open, and accepts unsaved edits over that socket. Responses and render transactions use the same connection; stdout and stderr carry diagnostics. Use the worker for editor preview and `render --page` for a file output.

Each request and response is a UTF-8 JSON payload preceded by `Content-Length: <byte count>\r\n\r\n`. The extension supplies a per-launch 64-character hexadecimal `MARKIT_WORKER_TOKEN` in the worker's environment. The worker first sends a framed `{"protocolVersion":1,"type":"worker-connect","token":"..."}` message. After checking the token, the extension closes its listener and sends `initialize` using protocol version 1 and an empty `workerEpoch`. Use the epoch returned by the worker on subsequent requests.

```json
{"protocolVersion":1,"requestId":"init-1","workerEpoch":"","method":"initialize"}
```

Document requests carry the `workspaceId` and `uri`. Use the returned `sessionId` for requests after open.

| Request | Behavior |
| --- | --- |
| `workspace/open` | Discover projects under the supplied absolute `roots` and return a workspace ID. |
| `document/open` | Open a Markdown URI at source version 0. Supply `text` for an unsaved buffer. The response returns document and session identities. Render output begins on flush. |
| `document/change` | Submit edits against `baseVersion` with `newVersion = baseVersion + 1`. Each edit contains `startUtf16`, `endUtf16`, and `text`. An `OK` response acknowledges the source version. |
| `document/flush` | Request parse and render for the accepted source `version`. `QUEUED` acknowledges admission. `COMMITTED` confirms the work completed. |
| `workspace/language` | Change the target language of the selected project. Use the returned invalidated document IDs to refresh affected previews. |
| `cancel`, `resync` | Cancel a pending open, flush, or resync, or request a fresh render using the accepted source version and the client's `lastRenderRevision`. |
| `document/close`, `shutdown` | Release a document session or stop the worker. Reopening returns a new session ID. |

A render transaction emits `begin`, one or more `patch` frames, and then `commit` or `abort`. Apply only a complete committed transaction with the expected document identity and render base revision. The first flush can publish several committed prefixes. Subsequent edits can update individual text or render records. If a request returns `E_VERSION_RESYNC`, reconcile the source version before sending more edits.

## 📄 许可证

## 顶部导航与侧边栏

`summary` 是按顶部导航顺序排列的数组。首页项使用 `home: true`，栏目项使用 `file` 指定独立的 Markdown Summary；每个栏目拥有自己的侧栏和上一篇/下一篇。`file` 相对于当前语言的输入根目录解析，`showDrafts` 默认为 `true`，仅控制侧栏空链接草稿条目是否显示。

`i18n.summary.<语言>` 是与整个 `summary` 数组按下标对应的文案数组，根据 `i18n.target` 选择。没有对应语言时使用条目的 `label`；数组中的 `null` 回退到该项 `label`。已配置的数组长度必须与 `summary` 完全一致，隐藏的首页项仍占位置；调整栏目顺序时须同步调整翻译数组。未填写 `label` 时，首页使用 `Home`，栏目使用文件名。

最多允许一个首页项，首页项不能同时指定 `file`。省略首页项或设置 `home: false` 时不显示首页链接，语言入口跳转到第一个有效栏目。启用首页时，内容取第一个栏目 Summary 的 `<!-- homepage -->` 部分；没有该内容则跳转到第一个有效章节。没有自定义首页也会显示配置的栏目导航。

栏目入口是其第一个实际参与构建的非草稿章节。页面按规范化后的完整路径匹配栏目；同一页面被多个栏目引用时只构建一次，归属配置中最先引用它的栏目并给出警告。所有配置的 Summary 文件均不作为正文渲染；目录文件缺失或不可解析时报告构建错误，不回退扫描整个输入目录。草稿父项下面的子树不参与构建。

任一 Summary 或配置文件发生变化时，`serve --watch` 重新构建全站导航。PDF、Markdown、Typst 按栏目顺序合并并去重页面，首页前置内容最多插入一次。未配置 `summary` 时默认使用首页项和 `markit.md` 栏目；默认 `markit.md` 不存在时仍可按文件系统收集文档。

```json
{
  "summary": [
    { "home": true, "label": "首页" },
    { "file": "markit.md", "showDrafts": true, "label": "文档" },
    { "file": "demo.md", "showDrafts": true, "label": "示例" },
    { "file": "api-reference.md", "showDrafts": false, "label": "API 参考" }
  ],
  "i18n": {
    "default": "zh",
    "target": "en",
    "summary": {
      "en": ["Home", "Documentation", "Examples", "API Reference"],
      "jp": ["ホーム", "ドキュメント", "サンプル", "API リファレンス"]
    }
  }
}
```

Apache License 2.0

## 导航回归验证

构建 CLI 并确保可执行文件旁存在正常的 `assets/` 目录后，设置 `MARKIT_TEST_BINARY` 为可执行文件的绝对路径，再运行：

```bash
python -m unittest discover -s markit-cli/tests -v
```

在仓库根目录执行；测试会创建临时文档，验证多栏目、翻译回退、相对路径、合并输出和预览热更新。
