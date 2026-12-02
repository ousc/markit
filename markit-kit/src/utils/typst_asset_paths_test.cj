package markit_kit.utils

import std.unittest.*
import std.unittest.testmacro.*

@Test
@Tag[MermaidTypstAssetPaths]
class MermaidTypstAssetPathTests {
    @TestCase
    func rootAndAlreadyCorrectNestedReferencesShareOneMergedAssetRoot() {
        let root = "#image(\"../assets/typst/diagrams/en/root page.typ/mermaid-1.svg\")"
        @Expect(TypstAssetPaths.rebaseImages(root, "en/root page.typ", "en/merged.typ"), root)
        let nested = "#image(\"../../../assets/typst/diagrams/en/nested/空间 space/chapter 中文.typ/mermaid-1.svg\")"
        @Expect(TypstAssetPaths.rebaseImages(nested, "en/nested/空间 space/chapter 中文.typ", "en/merged.typ"),
            "#image(\"../assets/typst/diagrams/en/nested/空间 space/chapter 中文.typ/mermaid-1.svg\")")
        let home = "#figure(image(\"../../assets/typst/diagrams/navigation/summary.typ/mermaid-0.svg\"), caption: [home])"
        @Expect(TypstAssetPaths.rebaseImages(home, "navigation/summary.typ", "merged.typ"),
            "#figure(image(\"../assets/typst/diagrams/navigation/summary.typ/mermaid-0.svg\"), caption: [home])")
        let diagram = "#figure(markit-mermaid-image(\"../../assets/typst/diagrams/nested/page.typ/mermaid-0.svg\", 230mm), caption: [diagram])"
        @Expect(TypstAssetPaths.rebaseImages(diagram, "nested/page.typ", "merged.typ"),
            "#figure(markit-mermaid-image(\"../assets/typst/diagrams/nested/page.typ/mermaid-0.svg\", 230mm), caption: [diagram])")
    }
    @TestCase
    func literalImageCallsRebaseWhileQuotedCodeCommentsAndOtherFunctionsRemainIntact() {
        let untouched = "// image(\"../../assets/comment.svg\")\n" +
            "/* image(\"../../assets/comment.svg\") /* nested */ */\n" +
            "#raw(\"image(\\\"../../assets/code.svg\\\")\")\n" +
            "#custom.image(\"../../assets/member.svg\")\n" +
            "#my-image(\"../../assets/name.svg\")\n" +
            "ordinary prose image(\"../../assets/prose.svg\")\n" +
            "#custom(image(\"../../assets/nested.svg\"))\n" +
            "\\#image(\"../../assets/escaped.svg\")\n" +
            "\\\\\\#image(\"../../assets/three-escaped.svg\")\n"
        let source = untouched + "#image(\"../../assets/ordinary image 中文.svg\", width: 100%)\n" +
            "#figure( image( \"../../assets/generated.svg\", width: 100%), caption: [diagram])\n" +
            "\\\\#image(\"../../assets/two-slashes.svg\")\n"
        @Expect(TypstAssetPaths.rebaseImages(source, "en/nested/page.typ", "en/merged.typ"),
            untouched + "#image(\"../assets/ordinary image 中文.svg\", width: 100%)\n" +
            "#figure( image( \"../assets/generated.svg\", width: 100%), caption: [diagram])\n" +
            "\\\\#image(\"../assets/two-slashes.svg\")\n")
    }
    @TestCase
    func windowsSeparatorsUnicodeAndDriveOrSchemePathsAreClassifiedOnThisHost() {
        @Expect(PathUtils.rebaseRelativeDocumentPath("..\\..\\assets\\图 表.svg", "en\\nested\\page.typ", "en\\merged.typ"),
            "../assets/图 表.svg")
        for (path in ["C:\\assets\\图.svg", "c:/assets/图.svg", "\\\\server\\share\\图.svg", "/assets/图.svg", "HTTPS://example.org/image.svg", "data:image/svg+xml,test", "#fragment"]) {
            @Expect(PathUtils.isRelativeLocalPath(path), false)
        }
        @Expect(PathUtils.isRelativeLocalPath("../assets/图 表.svg"), true)
        let paths = "#image(\"C:\\\\assets\\\\图.svg\") #image(\"HTTPS://example.org/image.svg\")"
        @Expect(TypstAssetPaths.rebaseImages(paths, "en/nested/page.typ", "en/merged.typ"), paths)
    }
    @TestCase
    func quotesAndBackslashesRoundTripThroughGeneratedTypstStringEscapes() {
        let source = "#image(\"../../assets/a\\\"b.svg\")"
        @Expect(TypstAssetPaths.rebaseImages(source, "en/nested/page.typ", "en/merged.typ"),
            "#image(\"../assets/a\\\"b.svg\")")
        // Unknown escape syntax is retained rather than guessed into a different filename.
        let unknown = "#image(\"../../assets/a\\u{20}b.svg\")"
        @Expect(TypstAssetPaths.rebaseImages(unknown, "en/nested/page.typ", "en/merged.typ"), unknown)
    }
}
