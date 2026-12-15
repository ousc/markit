# fswatch · 监听目录变化

如果你只需要知道文件发生了什么变化，可以单独使用文件监听。事件回调负责筛选目标路径，构建由调用方安排。保存操作可能产生多次事件，耗时重建应合并相邻通知。

## 接入示例


`fswatch` 是跨平台文件监听库，适合本地预览、自动重建和开发工具。

```cangjie
import fswatch.{FileMonitor, EventType}
import std.fs.Path

let monitor = FileMonitor()

monitor.addEventHandler { event =>
    match (event.eventType) {
        case EventType.Created => println("created: ${event.path}")
        case EventType.Modified => println("modified: ${event.path}")
        case EventType.Deleted => println("deleted: ${event.path}")
        case _ => {}
    }
}

monitor.watch(Path("./docs"), recursive: true)
monitor.start()
```

后端选择：

| 平台 | 后端 |
| --- | --- |
| Linux | `inotify` |
| macOS | `FSEvents` |
| Windows | `PollingBackend` |
| 其他平台 | `PollingBackend` |

`BackendType.Auto` 会优先尝试 native 后端，不可用时回退到 polling。

## 继续阅读

[查看源码](https://gitcode.com/Cangjie-TPC/markit/tree/main/fswatch) · [选择其他库](project-map.md)
