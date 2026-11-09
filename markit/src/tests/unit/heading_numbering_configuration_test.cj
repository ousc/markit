package markit.tests.unit

import std.unittest.*
import std.unittest.testmacro.*
import markit.Markit
import markit.core.editing.{EditingRange, EditingTextEdit}
import markit.core.incremental.EditingDocumentSnapshot
import markit.core.nodes.{NodeCodec, RawSyntaxNode, PersistentTextPayload}
import markit.plugins.standard.block.paragraph.*
import markit.plugins.standard.block.heading.*
import markit.plugins.toc.HeadingQuerySnapshot

private func numberingConfigurationApp(config: HeadingNumberingConfig): Markit {
    return Markit.empty().use(ParagraphPlugin()).use(HeadingPlugin(numberingConfig: config))
}
private func numberingConfigurationCodec(): NodeCodec {
    let codec = NodeCodec(); registerParagraphEditingCodecs(codec); registerHeadingEditingCodecs(codec); return codec
}
private func numberingConfigurationRoot(snapshot: EditingDocumentSnapshot): RawSyntaxNode {
    return (snapshot.tree.root as RawSyntaxNode).getOrThrow()
}
private func numberingConfigurationFresh(snapshot: EditingDocumentSnapshot, config: HeadingNumberingConfig, source: String): Unit {
    let actual = snapshot.tree.materializeLegacy(); let expected = numberingConfigurationApp(config).parse(source)
    @Expect(actual.toHtml(), expected.html()); @Expect(actual.toMarkdown(), expected.markdown()); @Expect(actual.toTypst(), expected.typst())
}

@Test
@Tag[Task15HeadingNumberingConfiguration, WorkspaceEditing]
class Task15HeadingNumberingConfigurationTests {
    @TestCase
    func enablingAndChangingDepthStartsAndSeparatorRecomputesAllHeadingHeadersWithoutSourceEdits() {
        let source = "# A\n\n## B\n\n### C\n\nbody\n\ncold"
        let original = HeadingNumberingConfig(enabled: false)
        let session = numberingConfigurationApp(original).createEditingSession("numbering-configuration-headers", source, numberingConfigurationCodec())
        let old = session.snapshot(); let root = numberingConfigurationRoot(old); let cold = root.childAt(4)
        let text = (cold.childAt(0).payload as PersistentTextPayload).getOrThrow()
        let oldQuery = HeadingQuerySnapshot(old.tree); let positive = oldQuery.findSlug("b"); let negative = oldQuery.findSlug("missing")
        let sourceRoot = session.source.current
        try {
            let allLevels = HeadingNumberingConfig(enabled: true)
            let enabled = setHeadingNumberingConfiguration(session, allLevels)
            try {
                numberingConfigurationFresh(enabled, allLevels, source)
                let enabledQuery = oldQuery.advance(enabled.tree)
                @Expect(enabledQuery.values[0].number, "1"); @Expect(enabledQuery.values[1].number, "1.1")
                @Expect(enabledQuery.values[2].number, "1.1.1")
                @Expect(positive.isCurrent(enabledQuery), false); @Expect(negative.isCurrent(enabledQuery), true)
                // The first H1's number AND output counters are unchanged by
                // this depth change. Later H2/H3 must still lose old numbers.
                let shallow = HeadingNumberingConfig(enabled: true, maxDepth: 1, includeInHtml: false)
                let limited = setHeadingNumberingConfiguration(session, shallow)
                try {
                    numberingConfigurationFresh(limited, shallow, source)
                    let limitedQuery = enabledQuery.advance(limited.tree)
                    @Expect(limitedQuery.values[0].number, "1")
                    @Expect(limitedQuery.values[1].number, ""); @Expect(limitedQuery.values[2].number, "")
                    @Expect(limited.tree.materializeLegacy().children[0].bool("numberInHtml"), Some(false))
                    let starts = HeadingNumberingConfig(enabled: true, startFrom: (3, 4, 5, 1, 1, 1),
                        maxDepth: 2, includeInHtml: false, separator: ":")
                    let changed = setHeadingNumberingConfiguration(session, starts)
                    try {
                        numberingConfigurationFresh(changed, starts, source)
                        let query = limitedQuery.advance(changed.tree)
                        @Expect(query.values[0].number, "3"); @Expect(query.values[1].number, "3:4")
                        @Expect(query.values[2].number, "")
                        let index = headingIndexFor(changed.effects).getOrThrow()
                        @Expect(index.numberingConfiguration.maxDepth, 2)
                        @Expect(index.numberingConfiguration.separator, ":")
                        @Expect(index.numberingConfiguration.startFrom[1], 4)
                        @Expect(session.versions.sourceVersion, 0); @Expect(session.versions.parseVersion, 0)
                        @Expect(refEq((sourceRoot as Object).getOrThrow(), (session.source.current as Object).getOrThrow()), true)
                        @Expect(refEq(cold, numberingConfigurationRoot(changed).childAt(4)), true)
                        @Expect((numberingConfigurationRoot(changed).childAt(4).childAt(0).payload as PersistentTextPayload).getOrThrow().sharesTextRoot(text), true)
                        numberingConfigurationFresh(old, original, source)
                        numberingConfigurationFresh(enabled, allLevels, source)
                        numberingConfigurationFresh(limited, shallow, source)
                    } finally { changed.release() }
                } finally { limited.release() }
            } finally { enabled.release() }
        } finally { old.release(); session.close() }
    }

    @TestCase
    func currentIndexConfigurationSurvivesEntryChangesAndLaterBodyAndHeadingRecovery() {
        let source = "# A\n\nbody\n\n## B\n\ncold"
        let original = HeadingNumberingConfig(enabled: false)
        let session = numberingConfigurationApp(original).createEditingSession("numbering-configuration-next-edits", source, numberingConfigurationCodec())
        let old = session.snapshot()
        let configured = HeadingNumberingConfig(enabled: true, startFrom: (3, 4, 5, 1, 1, 1),
            maxDepth: 2, includeInHtml: false, separator: ":", initialCounters: Some([8, 2, 0, 0, 0, 0]))
        let first = setHeadingNumberingConfiguration(session, configured)
        try {
            numberingConfigurationFresh(first, configured, source)
            @Expect(HeadingQuerySnapshot(first.tree).values[0].number, "9")
            let entry = setHeadingInitialCounters(session, [20, 0, 0, 0, 0, 0])
            let effective = HeadingNumberingConfig(enabled: true, startFrom: (3, 4, 5, 1, 1, 1),
                maxDepth: 2, includeInHtml: false, separator: ":", initialCounters: Some([20, 0, 0, 0, 0, 0]))
            try {
                numberingConfigurationFresh(entry, effective, source)
                let query = HeadingQuerySnapshot(entry.tree); let positive = query.findSlug("a"); let negative = query.findSlug("inserted")
                @Expect(query.values[0].number, "21"); @Expect(query.values[1].number, "21:4")
                @Expect(session.versions.sourceVersion, 0)
                let root = numberingConfigurationRoot(entry); let cold = root.childAt(3); let heading = root.childAt(2)
                let bodyAt = source.indexOf("body").getOrThrow()
                session.applyEdits(0, [EditingTextEdit(EditingRange(bodyAt, bodyAt + 1), "B")])
                let bodyResult = session.flush(); @Expect(bodyResult.reason, ""); @Expect(bodyResult.committed, true)
                let body = session.snapshot(); let bodySource = source[..bodyAt] + "Body" + source[bodyAt + 4..]
                try {
                    numberingConfigurationFresh(body, effective, bodySource)
                    @Expect(refEq(heading, numberingConfigurationRoot(body).childAt(2)), true)
                    @Expect(refEq(cold, numberingConfigurationRoot(body).childAt(3)), true)
                    @Expect(positive.isCurrent(body.tree), true); @Expect(negative.isCurrent(body.tree), true)
                    let at = source.indexOf("## B").getOrThrow(); let inserted = "## Inserted\n\n"
                    session.applyEdits(1, [EditingTextEdit(EditingRange(at, at), inserted)])
                    let result = session.flush(); @Expect(result.reason, ""); @Expect(result.committed, true)
                    let next = session.snapshot()
                    try {
                        numberingConfigurationFresh(next, effective, bodySource[..at] + inserted + bodySource[at..])
                        let current = query.advance(next.tree)
                        @Expect(current.values[1].number, "21:4"); @Expect(current.values[2].number, "21:5")
                        @Expect(positive.isCurrent(current), true); @Expect(negative.isCurrent(current), false)
                        @Expect(current.findSlug("inserted").found, true)
                        @Expect(headingIndexFor(next.effects).getOrThrow().numberingConfiguration.separator, ":")
                        @Expect(refEq(cold, numberingConfigurationRoot(next).childAt(4)), true)
                        numberingConfigurationFresh(old, original, source)
                        numberingConfigurationFresh(first, configured, source)
                        numberingConfigurationFresh(entry, effective, source)
                    } finally { next.release() }
                } finally { body.release() }
            } finally { entry.release() }
        } finally { first.release(); old.release(); session.close() }
    }
}
