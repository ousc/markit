# 安装命令行工具

[下载 Markit CLI](https://markit.cangjie.design/#download)。使用预构建包即可运行，不需要安装仓颉 SDK。只有生成 PDF 时才需要额外安装 [Typst](https://typst.app/)。

## 选择平台

| 设备 | 压缩包 |
| --- | --- |
| Mac，M 系列芯片 | [macOS ARM64](https://github.com/ousc/markit/releases/download/v1.0.1/markit-macos-arm64.tar.gz) |
| Mac，Intel 处理器 | [macOS x64](https://github.com/ousc/markit/releases/download/v1.0.1/markit-macos-x64.tar.gz) |
| Windows，Intel 或 AMD 64 位 | [Windows x64](https://github.com/ousc/markit/releases/download/v1.0.1/markit-windows-x64.zip) |
| Linux，x86_64 | [Linux x64](https://github.com/ousc/markit/releases/download/v1.0.1/markit-linux-x64.tar.gz) |

在 Mac 的「关于本机」中查看芯片类型，或在终端运行 `uname -m`。解压后保留整个目录。主题、字体和脚本存放在 `assets` 下，运行库也要跟随可执行文件一起移动。

## macOS 和 Linux

在下载目录打开终端。下面以 Intel Mac 为例，其他平台同时替换压缩包名和解压目录名。

```bash
tar -xzf markit-macos-x64.tar.gz
export PATH="$PWD/markit-macos-x64:$PATH"
markit help --command render
```

## Windows

在下载目录打开 PowerShell。

```powershell
Expand-Archive .\markit-windows-x64.zip -DestinationPath .
$env:Path = "$PWD\markit-windows-x64;$env:Path"
markit help --command render
```

## 验证安装

看到 `render` 的帮助和 `--input`、`--output`、`--config` 参数，就可以[创建第一份文档](first-site.md)了。

上面的 PATH 只在当前终端有效。要长期使用，将解压目录的绝对路径加入用户 PATH，重新打开终端。如果 VS Code 没有继承新的 PATH，可以[直接选择可执行文件](editor.md)。

- **命令不存在**　用 `command -v markit` 或 PowerShell 的 `Get-Command markit` 检查实际路径。
- **缺少资源或动态库**　重新解压完整发行包，不要单独复制可执行文件。
- **能生成网页但不能生成 PDF**　运行 `typst --version`，确认同一终端可以启动 Typst。
