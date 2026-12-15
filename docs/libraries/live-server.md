# live-server · 本地 HTTP 预览

用 `live_server` 将生成目录映射为本地网址。若只想预览现有 Markit 文档，直接使用 [markit serve](../showcase/terminal.md)。

## 托管静态目录

在调用方的 `cjpm.toml` 中添加源码依赖，将路径替换为本机完整仓库中的目录：

```toml
[dependencies]
live_server = { path = "/path/to/markit/live-server" }
```

准备 `dist/index.html`，在仓颉程序中启动服务：

```cangjie
import live_server.LiveServer

main() {
    let server = LiveServer("dist", "127.0.0.1", 8080)
    server.start()
}
```

打开 `http://127.0.0.1:8080/` 即可访问 `dist/index.html`。根目录路径相对于程序的当前工作目录解析，也可以传入绝对路径。

服务支持 `GET` 和 `HEAD`，目录请求读取 `index.html`，不存在的路径会尝试补全 `.html`。对于 Markit 多语言站点，如果某语言下的页面不存在且该语言首页存在，会重定向到对应语言首页。

## 监听源文件变化

在 `start()` 前注册监听路径和回调：

```cangjie
import live_server.LiveServer
import std.core.Duration

main() {
    let server = LiveServer("dist", "127.0.0.1", 8080)
    server.watch("docs", { changedFiles =>
        for (path in changedFiles) {
            println("Changed: ${path}")
        }
        // 在这里调用应用自己的构建逻辑。
    }, recursive: true, debounce: Duration.millisecond * 250)
    server.start()
}
```

回调接收一批去重后的变化路径，重命名事件会包含原路径和新路径。省略可选参数时，默认递归监听，并使用 250 毫秒的防抖时间；也可以只指定 `recursive`。

监听目录应指向输入文档，静态服务目录指向构建产物，避免构建输出再次触发源文件监听。监听回调负责触发重建；浏览器自动刷新需要由调用方的前端配合实现。

## 继续阅读

[查看源码](https://gitcode.com/Cangjie-TPC/markit/tree/main/live-server) · [选择其他库](project-map.md)
