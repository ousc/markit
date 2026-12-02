package markit_kit.utils
import std.unittest.*
import std.unittest.testmacro.*

@Test
@Tag[MermaidWebsiteAssetPaths]
class MermaidWebsiteAssetPathTests {
    @TestCase
    func sourcePrefixAndSourcePageRemainDistinctFromPublishedPage() {
        @Expect(WebsiteAssetPaths.imageReference("logo.svg", "", "", ""), "public/logo.svg")
        @Expect(WebsiteAssetPaths.imageReference("../assets/普通 图.svg?tag=中文&amp;x=1#图", "nested/first.md", "index.html", "docs/english"),
            "../public/docs/english/assets/普通 图.svg?tag=中文&amp;x=1#图")
        @Expect(WebsiteAssetPaths.linkReference("../目标 页.html#标题", "navigation/summary.md", "index.html"), "目标 页.html#标题")
        @Expect(WebsiteAssetPaths.imageReference("assets/logo.svg", "root.md", "root.html", "en"), "../public/en/assets/logo.svg")
        @Expect(WebsiteAssetPaths.imageReference("../../assets/logo.svg", "nested/space/page.md", "nested/space/page.html", "en"), "../../../public/en/assets/logo.svg")
        @Expect(WebsiteAssetPaths.imageReference("../assets/logo.svg", "navigation/summary.md", "index.html", "docs/english"), "../public/docs/english/assets/logo.svg")
        @Expect(WebsiteAssetPaths.imageReference("../assets/logo.svg?x=1&amp;y=2#logo", "nested/first.md", "index.html", "docs/english"), "../public/docs/english/assets/logo.svg?x=1&amp;y=2#logo")
        @Expect(WebsiteAssetPaths.linkReference("../root.html#heading", "nested/first.md", "index.html"), "root.html#heading")
        @Expect(WebsiteAssetPaths.linkReference("other.html", "nested/first.md", "index.html"), "nested/other.html")
        @Expect(WebsiteAssetPaths.linkReference("#local", "nested/first.md", "index.html"), "#local")
        @Expect(WebsiteAssetPaths.imageReference("..\\assets\\logo.svg", "nested\\first.md", "index.html", "docs\\english"), "../public/docs/english/assets/logo.svg")
        @Expect(WebsiteAssetPaths.imageReference("logo.svg", "space 中文/page.md", "index.html", "docs/english"), "../public/docs/english/space%20%E4%B8%AD%E6%96%87/logo.svg")
        @Expect(WebsiteAssetPaths.imageReference("../assets/logo.svg", "nested/first.md", "index.html", ""), "../public/assets/logo.svg")
        for (url in ["C:\\assets\\logo.svg", "/assets/logo.svg", "https://example.com/a.svg", "data:image/png,x", "#logo"]) {
            @Expect(WebsiteAssetPaths.imageReference(url, "nested/first.md", "index.html", "docs/english"), url)
        }
    }
    @TestCase
    func rewriteTargetsRealAttributesAndPreservesRawTextCommentsAndDataAttributes() {
        let untouched = "<!-- <img src=\"fake.svg\"> -->" +
            "<script>const text = '<img src=\"fake.svg\">';</script>" +
            "<style>.test{content:'<img src=\"fake.svg\">'}</style>" +
            "<textarea><img src=\"fake.svg\"></textarea>" +
            "<span data-src=\"fake.svg\">safe</span>"
        let input = untouched + "<IMG title='src=\"fake.svg\"' src='../assets/logo.svg'>" +
            "<a href=\"other.html?q=1&amp;x=2#heading\">next</a>"
        @Expect(WebsiteAssetPaths.rewrite(input, "nested/first.md", "index.html", "docs/english"),
            untouched + "<IMG title='src=\"fake.svg\"' src='../public/docs/english/assets/logo.svg'>" +
            "<a href=\"nested/other.html?q=1&amp;x=2#heading\">next</a>")
        let same = "<img src=\"assets/a&#39;b.svg\"><a href=\"other.html\">next</a>"
        @Expect(WebsiteAssetPaths.rewrite(same, "root.md", "root.html", "en"),
            "<img src=\"../public/en/assets/a&#39;b.svg\"><a href=\"other.html\">next</a>")
    }
}
