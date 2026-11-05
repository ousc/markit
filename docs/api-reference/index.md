<a id="index"></a>
# API 速查

常用导入：

```cangjie
import markit.{Markit, ParseCallbacks, ParseOutput}
import markit.bundles.{StandardMarkdownBundle, CommonMarkBundle, GFMBundle}
import markit.core.incremental.{AstPatch, HtmlFragment, IncrementalSession, IncrementalUpdate, PendingTailState}
import markit.core.nodes.Node
import markit.core.editing.{EditingCoordinate, EditingRange, EditingTextEdit}
import markit.core.plugin.{Bundle, Plugin, PluginRegistrar}
import markit.core.session.ParseOptions
import markit.core.source.{Cursor, LineIndex, SourceBuffer, SourceRetentionMode, SourceSpan, TextView}
```

常用输出：

```cangjie
out.toHtml()
out.toMarkdown()
out.toTypst()
out.toJson()
out.toString()

out.writeHtml(stream)
out.writeMarkdown(stream)
out.writeTypst(stream)
out.writeJson(stream)
out.writeJson(jsonWriter)
out.write(stream)

out.dumpHtml(path, filename: "doc.html")
```

常用流式：

```cangjie
let session = Markit().createSession()
let update = session.feed("# title\n")
let byteUpdate = session.feedBytes("# 中文\n".toArray())
let finalUpdate = session.finalize()
let snapshot = session.snapshot()
```

常用 snapshot：

```cangjie
snapshot.root
snapshot.nodeCount()
snapshot.nodeById(1)
snapshot.nodesInByteRange(0, 32)
snapshot.lineAt(0)
snapshot.stableHash()
```

已有文档编辑使用 `Markit.createEditingSession(documentId, text, codec)`。会话按源码版本接收编辑，并发布可保留的结果快照。

| API | 用途 |
| --- | --- |
| `applyEdits(expectedVersion, edits)` | 接收相对于批次前源码的编辑范围和插入文本。 |
| `flush()` | 解析已接收的编辑并发布结果。 |
| `snapshot()` | 读取最近发布的快照，使用后调用 `release()`。 |
| `cancelComputation()` | 取消计算，已接收的源码仍可继续提交解析。 |
| `close()` | 释放会话。 |

UTF-16、UTF-8 byte、Unicode rune 坐标和完整示例见[已有文档编辑](../advanced/streaming-incremental.md#editing-an-existing-document)。

常用插件 state：

```cangjie
let state = out.symbolTables().get(MyPlugin.stateKey)
let dynamic = out.symbolTables()["MyPlugin.state"]
```
