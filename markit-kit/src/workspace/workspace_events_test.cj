package markit_kit.workspace

import std.unittest.*
import std.unittest.testmacro.*
import std.fs.{Path, Directory, remove, rename}
import markit.core.editing.{EditingTextEdit, EditingRange}
import markit.core.nodes.RawSyntaxNode
import markit_kit.utils.FileHandler
import markit_kit.workspace.discovery.DiscoveredProject

private class EventFixture {
    public let root: String
    public EventFixture() { root = Directory.createTemp(Path(".")).toString().replace("\\", "/") }
    public func path(value: String): String { return root + "/" + value }
    public func put(value: String, content: String): String {
        let file = path(value); FileHandler.writeFileContent(file, content); return file
    }
    public func close(): Unit { remove(Path(root), recursive: true) }
}
private func eventProject(session: WorkspaceSession): DiscoveredProject { return session.projects[0] }
private func eventConfig(highlight!: Bool = false): String {
    return "{\"format\":\"website\",\"codeBlock\":{\"enabled\":${highlight}},\"i18n\":{\"default\":\"en\",\"target\":\"en\"},\"heading\":{\"number\":{\"enabled\":true,\"resetFor\":\"never\"}},\"summary\":[{\"file\":\"markit.md\",\"showDrafts\":false}]}"
}
private func expectEventFresh(session: WorkspaceSession, document: WorkspaceDocument, source: String, initial: Array<Int64>): Unit {
    let profile = WorkspaceProfile(eventProject(session), "en", "")
    let expected = profile.createApp(document.linkBinding.index, document.filePath, initial).parse(source)
    let snapshot = document.snapshot()
    try {
        let node = snapshot.tree.materializeLegacy()
        @Expect(node.toHtml(), expected.html()); @Expect(node.toMarkdown(), expected.markdown()); @Expect(node.toTypst(), expected.typst())
    } finally { snapshot.release() }
}

@Test
@Tag[WorkspaceEvents, WorkspaceEditing]
class WorkspaceFileEventTests {
    @TestCase
    func missingTargetsCreateRenameAndDeleteThroughOriginalNavigationWithoutReadingTheReaderBody() {
        let fixture = EventFixture(); fixture.put("markit.json", eventConfig())
        let summaryText = "- [:{Reader}:](a.md)\n- [:{Target}:](b.md)\n"
        let summary = fixture.put("markit.md", summaryText)
        var readerSource = "# Reader\n\n[Target](~)\n\nunchanged reader body"
        let readerPath = fixture.put("a.md", readerSource)
        let session = WorkspaceSession([fixture.root])
        try {
            let reader = session.open(readerPath).document.getOrThrow()
            let old = reader.snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
            try {
                @Expect(oldHtml.contains("b.html#target"), false)
                session.render(reader.documentId); session.resetWorkCounts()
                let bodyAt = readerSource.indexOf("unchanged").getOrThrow()
                session.change(reader.documentId, 0, [EditingTextEdit(EditingRange(bodyAt, bodyAt + 1), "U")])
                readerSource = readerSource[..bodyAt] + "U" + readerSource[bodyAt + 1..]
                let target = fixture.put("b.md", "# Target\n\ntarget body")
                @Expect(session.files([WorkspaceFileEvent(target, 1, kind: "created")]).contains(reader.documentId), false)
                @Expect(reader.sourceVersion, 1); @Expect(reader.parseVersion, 0)
                @Expect(session.flush(reader.documentId).committed, true)
                @Expect(session.takeInvalidatedDocuments().contains(reader.documentId), true)
                @Expect(session.fileReadCount(readerPath), 0); @Expect(session.fileParseCount(readerPath), 0)
                @Expect(session.fileParseCount(target), 1)
                let created = reader.snapshot()
                @Expect(created.tree.materializeLegacy().toHtml().contains("b.html#target"), true); created.release()
                expectEventFresh(session, reader, readerSource, [0, 0, 0, 0, 0, 0])
                @Expect(session.render(reader.documentId).getOrThrow().contains("b.html#target"), true)
                session.resetWorkCounts()
                let updatedTarget = "# Target\n\ntarget Body"
                FileHandler.writeFileContent(target, updatedTarget)
                session.files([WorkspaceFileEvent(target, 2, text: Some(updatedTarget))])
                @Expect(session.fileReadCount(summary), 0); @Expect(session.fileParseCount(summary), 0)
                @Expect(session.fileReadCount(readerPath), 0); @Expect(session.fileParseCount(readerPath), 0)
                @Expect(session.fileParseCount(target), 1) // Refresh just the cold target's heading facts.
                let renamed = fixture.path("c.md"); rename(Path(target), to: Path(renamed), overwrite: false)
                session.files([WorkspaceFileEvent(renamed, 3, kind: "renamed", oldUri: Some(target))])
                @Expect(reader.linkBinding.index.headings("target").isEmpty(), true)
                session.resetWorkCounts()
                session.files([WorkspaceFileEvent(target, 1, kind: "created", text: Some("# Wrong stale target"))])
                @Expect(session.fileReadCount(target), 0); @Expect(session.fileParseCount(target), 0)
                let menu = session.open(summary).document.getOrThrow()
                let at = summaryText.indexOf("b.md").getOrThrow()
                session.change(menu.documentId, 0, [EditingTextEdit(EditingRange(at, at + 1), "c")])
                @Expect(session.flush(menu.documentId).committed, true)
                @Expect(reader.linkBinding.index.headings("target")[0].filePath, "c.html")
                let dirtyMenu = summaryText[..at] + "c" + summaryText[at + 1..]
                // A late disk notification cannot restore the stale Summary.
                session.files([WorkspaceFileEvent(summary, 4, text: Some(summaryText))])
                @Expect(menu.sourceVersion, 1); @Expect(reader.linkBinding.index.headings("target")[0].filePath, "c.html")
                session.files([WorkspaceFileEvent(summary, 5, text: Some(dirtyMenu))])
                FileHandler.writeFileContent(summary, dirtyMenu)
                remove(Path(renamed))
                session.files([WorkspaceFileEvent(renamed, 6, kind: "deleted")])
                @Expect(reader.linkBinding.index.headings("target").isEmpty(), true)
                @Expect(reader.sourceVersion, 1)
                @Expect(session.fileReadCount(readerPath), 0); @Expect(session.fileParseCount(readerPath), 0)
                expectEventFresh(session, reader, readerSource, [0, 0, 0, 0, 0, 0])
                @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
            } finally { old.release() }
        } finally { session.close(); fixture.close() }
    }
    @TestCase
    func dirtySummaryReordersOnlyActualCounterInputsAndDiskVersionsNeverReplaceAcceptedSource() {
        let fixture = EventFixture(); fixture.put("markit.json", eventConfig(highlight: true))
        let menuText = "- [:{A}:](a.md)\n- [:{B}:](b.md)\n- [:{C}:](c.md)\n"
        let menuPath = fixture.put("markit.md", menuText)
        let tail = "\n\n```cangjie\nlet coldDiskSentinel = 1\n```"
        let aPath = fixture.put("a.md", "# A\n\n旧😀 body" + tail)
        let bPath = fixture.put("b.md", "# B\n\nb body")
        let cPath = fixture.put("c.md", "# C\n\ncold body")
        let session = WorkspaceSession([fixture.root])
        try {
            let a = session.open(aPath).document.getOrThrow(); let b = session.open(bPath).document.getOrThrow()
            let cold = session.open(cPath).document.getOrThrow(); let menu = session.open(menuPath).document.getOrThrow()
            let old = a.snapshot(); let oldHtml = old.tree.materializeLegacy().toHtml()
            let oldRoot = (old.tree.root as RawSyntaxNode).getOrThrow(); let oldCode = oldRoot.childAt(oldRoot.childCount - 1)
            let coldBefore = cold.snapshot(); let coldRoot = (coldBefore.tree.root as RawSyntaxNode).getOrThrow()
            let coldEpoch = cold.contextVersion
            try {
                session.resetWorkCounts()
                let first = "- [:{A}:](a.md)\n- [:{B}:](b.md)\n"
                let next = "- [:{B}:](b.md)\n- [:{A}:](a.md)\n"
                session.change(menu.documentId, 0, [EditingTextEdit(EditingRange(0, first.size), next)])
                @Expect(session.flush(menu.documentId).committed, true)
                expectEventFresh(session, b, "# B\n\nb body", [0, 0, 0, 0, 0, 0])
                expectEventFresh(session, a, "# A\n\n旧😀 body" + tail, [1, 0, 0, 0, 0, 0])
                expectEventFresh(session, cold, "# C\n\ncold body", [2, 0, 0, 0, 0, 0])
                let coldAfter = cold.snapshot()
                @Expect(refEq((coldAfter.tree.root as RawSyntaxNode).getOrThrow(), coldRoot), true); coldAfter.release()
                @Expect(cold.contextVersion, coldEpoch)
                for (path in [aPath, bPath, cPath]) { @Expect(session.fileReadCount(path), 0); @Expect(session.fileParseCount(path), 0) }
                @Expect(a.sourceVersion, 0); @Expect(b.sourceVersion, 0); @Expect(cold.sourceVersion, 0)
                let at = "# A\n\n".size
                session.change(a.documentId, 0, [EditingTextEdit(EditingRange(at, at + "旧".size), "一")])
                @Expect(session.flush(a.documentId).committed, true)
                @Expect(session.render(a.documentId).isSome(), true)
                session.files([WorkspaceFileEvent(aPath, 8, text: Some("# A\n\n旧😀 disk" + tail))])
                @Expect(a.sourceVersion, 1); expectEventFresh(session, a, "# A\n\n一😀 body" + tail, [1, 0, 0, 0, 0, 0])
                session.files([WorkspaceFileEvent(aPath, 9, text: Some("# A\n\n一😀 body" + tail))])
                session.files([WorkspaceFileEvent(aPath, 7, text: Some("# A\n\nstale event" + tail))])
                @Expect(a.sourceVersion, 1)
                // 一/丁 share the first two UTF-8 bytes. The next notification
                // changes an emoji sharing its first three bytes. Neither may
                // create a half-scalar edit or rebuild the untouched code unit.
                let disk = "# A\n\n丁😀 body" + tail
                session.files([WorkspaceFileEvent(aPath, 10, text: Some(disk))])
                @Expect(a.sourceVersion, 2)
                let patch = session.render(a.documentId).getOrThrow()
                @Expect(patch.contains("\"op\":\"initialize\""), false)
                @Expect(patch.contains("coldDiskSentinel"), false)
                @Expect(a.lastCodeTokenizeCalls, 0); @Expect(a.lastCodeLineWriterCalls, 0)
                expectEventFresh(session, a, disk, [1, 0, 0, 0, 0, 0])
                let emoji = "# A\n\n丁😁 body" + tail
                session.files([WorkspaceFileEvent(aPath, 11, text: Some(emoji))])
                @Expect(a.sourceVersion, 3)
                @Expect(session.render(a.documentId).getOrThrow().contains("\"op\":\"initialize\""), false)
                @Expect(a.lastCodeTokenizeCalls, 0); @Expect(a.lastCodeLineWriterCalls, 0)
                expectEventFresh(session, a, emoji, [1, 0, 0, 0, 0, 0])
                let current = a.snapshot(); let root = (current.tree.root as RawSyntaxNode).getOrThrow()
                @Expect(refEq(root.childAt(root.childCount - 1), oldCode), true); current.release()
                @Expect(session.fileReadCount(bPath), 0); @Expect(session.fileParseCount(bPath), 0)
                @Expect(session.fileReadCount(cPath), 0); @Expect(session.fileParseCount(cPath), 0)
                @Expect(old.tree.materializeLegacy().toHtml(), oldHtml)
            } finally { old.release(); coldBefore.release() }
        } finally { session.close(); fixture.close() }
    }

}
