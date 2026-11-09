# 流式解析与增量编辑演示

## 流式追加

<div class="stream-lab" data-stream-lab></div>

## 修改已有文档

<div class="stream-lab" data-editing-lab></div>

## 将文本改为行内代码

<div class="stream-lab" data-structure-lab></div>

## 删除代码块起始符

<div class="stream-lab" data-deletion-lab></div>

<pre hidden id="streaming-source">package ai_streaming_example

import markit.Markit
import markit.bundles.GFMBundle

main(): Unit {
    // chunks 用来模拟 AI 传入的内容片段。
    let chunks = ["# 小示例\n", "```cj\n", "let a = 2\n",
                  "let sum = a + 3\n", "```\n",
                  "&gt; 这是一个引用块\n\n",
                  "$$\na^2 + b^2 = c^2\n", "$$\n"]
    let session = Markit(GFMBundle()).createSession() // 启用块级公式解析。
    let html = StringBuilder() // 保存已生成的 HTML。
    for (chunk in chunks) { // 按顺序取出分片。
        let update = session.feed(chunk) // 解析分片并取得本轮结果。
        let ast = session.snapshot().root // 读取 AST 根节点。
        for (fragment in update.emittedHtmlFragments) { // 遍历本轮新生成的 HTML。
            html.append(fragment.html) // 追加到预览缓冲区。
        }
    }
    let finalUpdate = session.finalize() // 解析剩余输入。
    for (fragment in finalUpdate.emittedHtmlFragments) { // 补上收尾时生成的 HTML。
        html.append(fragment.html)
    }
}
</pre>
<pre hidden id="editing-source">package document_editing_example

import markit.Markit
import markit.bundles.GFMBundle
import markit.core.document.PersistentDocumentStore
import markit.core.editing.{EditingCoordinate, EditingRange, EditingTextEdit}
import markit.core.nodes.NodeCodec
import markit.plugins.gfm.block.task_list.registerTaskListEditingCodecs
import markit.plugins.standard.block.fenced_code_block.registerFencedCodeBlockEditingCodecs
import markit.plugins.standard.block.heading.registerHeadingEditingCodecs
import markit.plugins.standard.block.paragraph.registerParagraphEditingCodecs

main(): Unit {
    let source = "# 出行清单\n\n天气：晴天。\n\n" +
                 "```md\n- [ ] 买票\n- [x] 查天气\n```\n\n车票已经保存。\n"
    let codec = NodeCodec() // 注册预览树使用的块级节点类型。
    registerHeadingEditingCodecs(codec)
    registerParagraphEditingCodecs(codec)
    registerFencedCodeBlockEditingCodecs(codec)
    registerTaskListEditingCodecs(codec)
    let session = Markit(GFMBundle()).createEditingSession("travel.md", source, codec)
    let before = session.snapshot() // 保存当前解析版本。
    let preview = PersistentDocumentStore(before.tree) // 建立预览用的树。
    var html = preview.snapshot.materializeLegacy().toHtml() // 生成初始 HTML。
    // 提交本轮编辑。
    session.applyEdits(session.versions.sourceVersion, [
        {{edit}}
    ])
    session.flush() // 增量解析并生成补丁。
    let after = session.snapshot() // 读取本轮解析结果。
    // 从预览树的当前版本开始应用补丁。
    let transaction = preview.beginPreparedTransaction(after.patchBaseVersion)
    for (patch in after.patches) { // 按顺序读取节点补丁。
        if (let Some(replacement) &lt;- patch.replacement) {
            transaction.replace(patch.replacedId, replacement) // 更新已有节点。
        } else {
            // 按父节点 ID 和区间替换子节点。
            transaction.spliceChildren(
                patch.parentId, patch.start, patch.deleteCount,
                patch.inserted, after.tree.version
            )
        }
    }
    transaction.commit(after.tree.version) // 发布更新后的预览树。
    html = preview.snapshot.materializeLegacy().toHtml() // 重新渲染整份文档。
    after.release() // 释放编辑后的快照。
    before.release() // 释放编辑前的快照。
    session.close() // 关闭编辑会话。
}
</pre>
