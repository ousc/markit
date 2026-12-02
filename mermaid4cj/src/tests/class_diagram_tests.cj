package mermaid4cj.tests

import std.fs.{Path, exists, remove}
import std.collection.ArrayList
import std.convert.*
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.{ClassDef, MermaidHtmlOptions, MermaidRenderCache, MermaidRenderOptions, MermaidRenderer,
    MermaidTextMeasurer, ThemeTokens}

class WideClassTextMeasurer <: MermaidTextMeasurer {
    public WideClassTextMeasurer() {}

    public func measureText(text: String): Float64 {
        if (text.contains("+login(password: String) : bool")) {
            return 280.0
        }
        return Float64(text.size) * 8.0
    }

    public func countLines(text: String): Int64 {
        return 1
    }
}

@Test
@Tag[Mermaid4cj]
class MermaidClassDiagramTests {
    @TestCase
    func appliesClassLabelModeToNodesNotesAndRelations() {
        let body = "classDiagram\n  class A[\"Node<br/>Title\"]\n  note for A \"Note<br/>Second\"\n  A --> B : Edge<br/>Two"
        let source = "---\nconfig:\n  class:\n    htmlLabels: false\n---\n" + body
        let renderer = MermaidRenderer()
        let literal = renderer.renderSvg(source)
        let rich = renderer.renderSvg(source.replace("htmlLabels: false", "htmlLabels: true"))
        @Assert(literal.supported && rich.supported)
        for (label in ["Node", "Note", "Edge"]) {
            @Expect(literal.svg.contains(label + "&lt;br"), true)
            @Expect(rich.svg.contains(label + "&lt;br"), false)
            @Expect(rich.svg.contains(">" + label + "</tspan>"), true)
        }
    }

    @TestCase
    func preservesLiteralBackslashInClassNotes() {
        let source = "classDiagram\nclass A\nnote \"Literal \\. here\"\nnote for A \"Attached \\. here\""
        let renderer = MermaidRenderer()
        let result = renderer.renderSvg(source)
        @Assert(result.supported)
        @Expect(result.svg.contains("Literal \\. here"), true)
        @Expect(result.svg.contains("Attached \\. here"), true)
    }

    @TestCase
    func effectiveClassFontSizeChangesStyleAndGraphGeometry() {
        let body = "classDiagram\n  class Catalog {\n    +String name\n  }\n  Catalog --> Item"
        let renderer = MermaidRenderer()
        let regular = renderer.renderSvg(body)
        let large = renderer.renderSvg("---\nconfig:\n  fontSize: 30\n---\n" + body)
        @Assert(regular.supported && large.supported)
        @Expect(large.svg.contains("font-size:30px"), true)
        let (_, _, normalWidth, normalHeight) = classTestRect(regular.svg, "Catalog")
        let (_, _, largeWidth, largeHeight) = classTestRect(large.svg, "Catalog")
        @Expect(largeWidth > normalWidth && largeHeight > normalHeight, true)
        let zero = renderer.renderSvg("---\nconfig:\n  class:\n    useWidth: 0\n---\n" + body)
        @Assert(zero.supported)
        @Expect(zero.svg.split(" viewBox=\"")[1].split("\"")[0],
            regular.svg.split(" viewBox=\"")[1].split("\"")[0])
    }

    @TestCase
    func classCacheSeparatesResolvedGraphGeometryFromPaint() {
        let source = "classDiagram\nclass Repository {\n+loadOrderHistory(accountIdentifier) OrderHistory\n}\n" +
            "Repository --> Record : queries"
        let cache = MermaidRenderCache()
        let renderer = MermaidRenderer(cache: cache)
        let light = renderer.renderSvg(source)
        @Assert(light.supported)
        let first = cache.stats
        @Expect(first.parseCalls, 1)
        @Expect(first.layoutCalls, 1)
        let dark = renderer.renderSvg(source,
            options: MermaidRenderOptions(tokens: ThemeTokens(surface: "#374151", foreground: "#f9fafb")))
        @Assert(dark.supported)
        @Expect(dark.svg.contains("fill:#374151;"), true)
        @Expect(dark.svg.split(" viewBox=\"")[1].split("\"")[0],
            light.svg.split(" viewBox=\"")[1].split("\"")[0])
        @Expect(cache.stats.parseCalls, first.parseCalls)
        @Expect(cache.stats.layoutCalls, first.layoutCalls)
        let narrow = renderer.renderSvg(source, options: MermaidRenderOptions(availableWidth: 260.0))
        @Assert(narrow.supported)
        @Expect(narrow.svg.split(" viewBox=\"")[1].split("\"")[0] !=
            light.svg.split(" viewBox=\"")[1].split("\"")[0], true)
        @Expect(cache.stats.parseCalls, first.parseCalls)
        @Expect(cache.stats.layoutCalls, first.layoutCalls + 1)
        let revised = renderer.renderSvg(source,
            options: MermaidRenderOptions(availableWidth: 260.0, fontRevision: "revised"))
        @Assert(revised.supported)
        @Expect(cache.stats.parseCalls, first.parseCalls)
        @Expect(cache.stats.layoutCalls, first.layoutCalls + 2)
    }

    @TestCase
    func classNamespaceBoundsContainTheirOwnChildren() {
        let source = """
---
config:
  class:
    hierarchicalNamespaces: true
---
classDiagram
  namespace Company.Engineering.Backend {
    class Developer {
      +writeCode()
    }
  }
  namespace Company.Engineering.Frontend {
    class Designer {
      +createMockup()
    }
  }
  namespace Company {
    class CEO {
      +makeDecisions()
    }
  }
  CEO --> Developer : oversees
  CEO --> Designer : oversees
"""
        let result = MermaidRenderer().renderSvg(source)
        @Assert(result.supported)
        for ((parent, child) in [
            ("Company", "Company.Engineering"), ("Company", "CEO"),
            ("Company.Engineering", "Company.Engineering.Backend"),
            ("Company.Engineering", "Company.Engineering.Frontend"),
            ("Company.Engineering.Backend", "Developer"), ("Company.Engineering.Frontend", "Designer")
        ]) {
            let (px, py, pw, ph) = classTestRect(result.svg, parent)
            let (cx, cy, cw, ch) = classTestRect(result.svg, child)
            @Expect(px < cx && py < cy && cx + cw < px + pw && cy + ch < py + ph, true)
        }
        @Expect(result.svg.split("class=\"class-relation-group\"").size, 3)
    }

    private func classTestRect(svg: String, id: String): (Float64, Float64, Float64, Float64) {
        let rect = svg.split("data-id=\"" + id + "\"")[1].split("<rect")[1].split(">")[0]
        return (classTestRectAttribute(rect, "x"), classTestRectAttribute(rect, "y"),
            classTestRectAttribute(rect, "width"), classTestRectAttribute(rect, "height"))
    }

    private func classTestRectAttribute(rect: String, name: String): Float64 {
        return Float64.parse(rect.split(" " + name + "=\"")[1].split("\"")[0])
    }

    @TestCase
    func classMarkersUseTheHostDocumentOrRelocatableFragments() {
        let source = """
---
config:
  arrowMarkerAbsolute: true
  class:
    arrowMarkerAbsolute: true
---
classDiagram
  Parent <|-- Child
  Child *-- Part
"""
        let renderer = MermaidRenderer()
        let hosted = renderer.renderMarkitHtml(source, options: MermaidHtmlOptions(idPrefix: "classes",
            baseUri: "https://example.com/docs/classes.html#prior-fragment"))
        @Assert(hosted.supported)
        for (marker in ["inheritance", "composition"]) {
            let id = "classes-css-class-" + marker
            @Expect(hosted.html.contains("https://example.com/docs/classes.html#" + id), true)
            @Expect(hosted.html.contains("id=\"" + id + "\""), true)
        }
        @Expect(hosted.html.contains("#prior-fragment"), false)
        let standalone = renderer.renderSvg(source, options: MermaidRenderOptions(idPrefix: "standalone"))
        @Assert(standalone.supported)
        for (marker in ["inheritance", "composition"]) {
            let id = "standalone-class-" + marker
            @Expect(standalone.svg.contains("url(#" + id + ")"), true)
            @Expect(standalone.svg.contains("id=\"" + id + "\""), true)
        }
        @Expect(standalone.diagnostics.iterator().any({message => message.contains("render.marker-base")}), true)
    }

    @TestCase
    func appliesScopedAuthorCssToActualClassBoxes() {
        let source = """
---
config:
  themeCSS: |
    .class-node .class-box { fill: #fff4cc; stroke: #7a2850; stroke-width: 3px; }
---
classDiagram
  class Gateway
  class Store
  Gateway --> Store : saves
"""
        let result = MermaidRenderer().renderSvg(source)
        @Assert(result.supported)
        @Expect(result.svg.split("fill:#fff4cc;stroke:#7a2850;stroke-width:3").size, 3)
        @Expect(result.svg.contains("marker-end=\"url(#"), true)
    }

    @TestCase
    func drawsDeterministicClassSketchesAndNeoCorners() {
        let body = "classDiagram\n  direction LR\n  A <|-- B\n  A <|-- C\n  B --> D\n  C --> D"
        let renderer = MermaidRenderer()
        let sketchSource = "---\nconfig:\n  look: handDrawn\n  handDrawnSeed: 73\n---\n" + body
        let sketch = renderer.renderSvg(sketchSource)
        let next = renderer.renderSvg(sketchSource.replace("73", "74"))
        @Assert(sketch.supported && next.supported)
        @Expect(sketch.svg.contains("class=\"class-rough-outline\""), true)
        @Expect(sketch.svg.contains("class=\"class-rough-relation\""), true)
        @Expect(sketch.svg.contains("marker-end=\"url(#"), true)
        @Expect(sketch.svg, renderer.renderSvg(sketchSource).svg)
        @Expect(sketch.svg != next.svg, true)
        let neoSource = "---\nconfig:\n  layout: elk\n  look: neo\n  theme: dark\n---\n" + body
        let neo = renderer.renderSvg(neoSource,
            options: MermaidRenderOptions(tokens: ThemeTokens(surface: "#374151", foreground: "#f9fafb")))
        @Assert(neo.supported)
        @Expect(neo.svg.contains("rx=\"6\""), true)
        @Expect(neo.svg.contains("class=\"class-rough-outline\""), false)
        @Expect(neo.svg.split("class=\"class-relation-group\"").size, 5)
        @Expect(neo.svg.contains("fill:#374151;"), true)
        @Expect(neo.svg.contains("fill:#f9fafb"), true)
        let light = renderer.renderSvg(neoSource)
        @Assert(light.supported)
        @Expect(neo.svg.split(" viewBox=\"")[1].split("\"")[0],
            light.svg.split(" viewBox=\"")[1].split("\"")[0])
    }

    @TestCase
    func rendersRichClassTitleWithMeasuredLines() {
        let source = """
---
config:
  htmlLabels: true
  class:
    htmlLabels: true
---
classDiagram
  class Gateway["Gateway<br/><b>Public</b>"]
  class Service
  note for Gateway "call<br/>authenticate"
  Gateway --> Service : routes
"""
        let renderer = MermaidRenderer()
        let rich = renderer.renderSvg(source)
        if (!rich.supported) { throw IllegalStateException(String.join(rich.diagnostics, delimiter: "\n")) }
        @Assert(rich.supported)
        let title = rich.svg.split("class=\"class-name\"")[1].split("</text>")[0]
        @Expect(title.contains(">Gateway</tspan>"), true)
        @Expect(title.contains("font-weight=\"var(--_w)\">Public</tspan>"), true)
        let literal = renderer.renderSvg(source.replace("htmlLabels: true", "htmlLabels: false"))
        @Assert(literal.supported)
        @Expect(literal.svg.contains("&lt;br&gt;"), true)
    }

    @TestCase
    func wrapsLongClassMembersInTheHostWidth() {
        let source = """
classDiagram
  direction BT
  class Repository {
    +String 订单历史查询条件
    +loadOrderHistory(accountIdentifier) OrderHistory
  }
  class Record {
    +String referenceNumber
  }
  Repository "1" --> "*" Record : 查找记录
"""
        let renderer = MermaidRenderer()
        let natural = renderer.renderSvg(source)
        let narrow = renderer.renderSvg(source, options: MermaidRenderOptions(availableWidth: 320.0))
        @Assert(natural.supported && narrow.supported)
        let naturalWidth = Float64.parse(natural.svg.split(" viewBox=\"0 0 ")[1].split(" ")[0])
        let narrowWidth = Float64.parse(narrow.svg.split(" viewBox=\"0 0 ")[1].split(" ")[0])
        @Expect(narrowWidth < naturalWidth, true)
        @Expect(narrowWidth <= 320.0, true)
        @Expect(narrow.svg.contains(">OrderHistory</tspan>"), true)
        @Expect(narrow.svg.contains("class=\"class-cardinality\""), true)
    }

    @TestCase
    func appliesClassWidthAndResponsiveOverrideFromSource() {
        let input = """
---
title: Catalog classes
config:
  class:
    titleTopMargin: 54
    dividerMargin: 18
    padding: 22
    textHeight: 24
    nodeSpacing: 82
    rankSpacing: 118
    diagramPadding: 32
    useWidth: 640
    useMaxWidth: false
---
classDiagram
  direction LR
  class Catalog {
    +String name
    +list() Item
  }
  class Item
  class Category
  Catalog --> Item : contains
  Catalog --> Category : indexes
"""
        let renderer = MermaidRenderer()
        let fixed = renderer.renderSvg(input)
        @Assert(fixed.supported)
        let root = fixed.svg.split(">")[0]
        @Expect(Float64.parse(root.split(" width=\"")[1].split("\"")[0]), 640.0)
        @Expect(root.contains("style=\"max-width:none;height:auto\""), true)
        @Expect(fixed.svg.contains(">Catalog classes</text>"), true)
        @Expect(fixed.svg.contains(">Category</text>"), true)
        let fluid = renderer.renderSvg(input.replace("useMaxWidth: false", "useMaxWidth: true"))
        @Assert(fluid.supported)
        @Expect(fluid.svg.split(">")[0].contains("style=\"max-width:100%;height:auto\""), true)
    }

    @TestCase
    func keepsThemePaintForClassesWithoutAuthorStyles() {
        let result = MermaidRenderer().renderSvg("classDiagram\nclass Account\nclass Ledger\nstyle Account fill:#dcebff")
        @Assert(result.supported)
        let ledger = result.svg.split("data-id=\"Ledger\"")[1].split("</g>")[0]
        @Expect(ledger.contains("fill:#f3f3f3;"), true)
        @Expect(ledger.contains("stroke:#8a8a8a;"), true)
        @Expect(result.svg.contains("fill:#dcebff;"), true)
    }

    @TestCase
    func appliesClassPaintInCompactHtml() {
        let source = """
classDiagram
class Account:::warm
class Ledger:::warm
classDef warm fill:#abcdef,stroke:#ff0000,stroke-width:4px
style Ledger fill:#bae0ff,stroke-dasharray:5 5,color:#012345
"""
        let result = MermaidRenderer().renderMarkitHtml(source)
        @Assert(result.supported)
        @Expect(result.html.contains("style=\"rx:var(--_r);fill:#abcdef;stroke:#ff0000;stroke-width:4px;\""))
        @Expect(result.html.contains("stroke-dasharray:5 5;"))
        @Expect(result.html.contains("style=\"stroke:#ff0000\""))
        @Expect(result.html.contains("fill=\"var(--mmd-fg-on-light,#1f1f1f)\""))
        @Expect(result.html.contains("style=\"fill:#012345;\""))
    }

    @TestCase
    func drawsClassMemberClassifiersAndAuthorPaint() {
        let result = MermaidRenderer().renderSvg("""
classDiagram
class Ledger {
    +close()*
    +Int counter$
}
style Ledger fill:#ad1234,stroke:#123456
""")
        @Expect(result.supported, true)
        @Expect(result.svg.contains("#ad1234"), true)
        @Expect(result.svg.contains("#123456"), true)
        @Expect(result.svg.contains("font-style:italic"), true)
        @Expect(result.svg.contains("text-decoration:underline"), true)
        @Expect(result.svg.contains("close()*"), false)
    }

    @TestCase
    func migratesUpstreamDocsAnimalExampleCoreSemantics() {
        let parsed = MermaidRenderer().parseClassDiagram("""
classDiagram
    note "From Duck till Zebra"
    Animal <|-- Duck
    note for Duck "can fly<br>can swim<br>can dive<br>can help in debugging"
    Animal <|-- Fish
    Animal <|-- Zebra
    Animal : +int age
    Animal : +String gender
    Animal: +isMammal()
    Animal: +mate()
    class Duck{
        +String beakColor
        +swim()
        +quack()
    }
    class Fish{
        -int sizeInFeet
        -canEat()
    }
    class Zebra{
        +bool is_wild
        +run()
    }
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.classes.size, 4)
        @Expect(parsed.diagram.relations.size, 3)
        @Expect(parsed.diagram.notes.size, 2)
        let animal = findClassIndex(parsed.diagram.classes, "Animal")
        let duck = findClassIndex(parsed.diagram.classes, "Duck")
        @Expect(animal >= 0, true)
        @Expect(duck >= 0, true)
        @Expect(parsed.diagram.classes[animal].members.size, 4)
        @Expect(parsed.diagram.classes[duck].members.size, 3)
        @Expect(parsed.diagram.classes[duck].members[1].isMethod, true)
        @Expect(parsed.diagram.relations[0].source, "Animal")
        @Expect(parsed.diagram.relations[0].target, "Duck")
        @Expect(parsed.diagram.relations[0].token, "<|--")
    }

    @TestCase
    func migratesClassLabelsBackticksAndRelationLabels() {
        let parsed = MermaidRenderer().parseClassDiagram("""
classDiagram
    class Animal["Animal with a label"]
    class `Car Class`
    Animal --> `Car Class` : owns
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        let animal = findClassIndex(parsed.diagram.classes, "Animal")
        let car = findClassIndex(parsed.diagram.classes, "Car Class")
        @Expect(parsed.diagram.classes[animal].label, "Animal with a label")
        @Expect(car >= 0, true)
        @Expect(parsed.diagram.relations[0].target, "Car Class")
        @Expect(parsed.diagram.relations[0].label, "owns")
        @Expect(parsed.diagram.relations[0].endMarker, "association")
    }

    @TestCase
    func migratesGenericMembersAnnotationsAndReturnTypes() {
        let parsed = MermaidRenderer().parseClassDiagram("""
classDiagram
class Square~Shape~{
    <<interface>>
    int id
    List~int~ position
    setPoints(List~int~ points)
    getPoints() List~int~
}
Square : -List~string~ messages
Square : +getDistanceMatrix() List~List~int~~
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        let square = parsed.diagram.classes[findClassIndex(parsed.diagram.classes, "Square")]
        @Expect(square.genericType.getOrThrow(), "Shape")
        @Expect(square.annotation.getOrThrow(), "interface")
        @Expect(square.members.size, 6)
        @Expect(square.members[3].text, "getPoints() : List<int>")
        @Expect(square.members[5].text, "+getDistanceMatrix() : List<List<int>>")
    }

    @TestCase
    func migratesNamespacesFromUpstreamSpec() {
        let parsed = MermaidRenderer().parseClassDiagram("""
classDiagram
namespace Company.Project {
  class User {
    +login(username: String, password: String)
    +logout()
  }
}
namespace Company.Project.Module {
  class Admin {
    +addUser(user: User)
    +removeUser(user: User)
  }
}
Admin --> User : manages
""")
        @Expect(parsed.diagnostics.isEmpty(), true)
        @Expect(parsed.diagram.namespaces.size >= 3, true)
        let user = parsed.diagram.classes[findClassIndex(parsed.diagram.classes, "User")]
        let admin = parsed.diagram.classes[findClassIndex(parsed.diagram.classes, "Admin")]
        @Expect(user.namespaceId.getOrThrow(), "Company.Project")
        @Expect(admin.namespaceId.getOrThrow(), "Company.Project.Module")
        @Expect(parsed.diagram.relations[0].label, "manages")
    }

    @TestCase
    func rendersDedicatedClassSvgAndMarkitInterfaces() {
        let source = """
classDiagram
class BankAccount{
    +String owner
    +BigDecimal balance
    +deposit(amount)
    +withdrawal(amount) bool
}
Customer --> BankAccount : owns
"""
        let result = MermaidRenderer().renderSvg(source, options: MermaidRenderOptions(idPrefix: "cls1", classPrefix: "mk"))
        @Expect(result.supported, true)
        @Expect(result.svg.contains("id=\"cls1\""), true)
        @Expect(result.svg.contains("class=\"mk-class mermaid4cj-class\""), true)
        @Expect(result.svg.contains("class-box"), true)
        @Expect(result.svg.contains("class-divider"), true)
        @Expect(result.svg.contains("width=\"184\""), false)
        @Expect(result.svg.contains("marker-end=\"url(#cls1-class-association)\""), true)
        @Expect(result.svg.contains("<text class=\"class-relation-label\""), true)
        @Expect(result.svg.contains(">owns</text>"), true)
        @Expect(result.svg.contains("class-relation-label-bg"), false)
        @Expect(result.svg.contains("paint-order:stroke"), false)
        @Expect(result.svg.contains("stroke-width:5"), false)
        @Expect(result.svg.contains("+withdrawal(amount) : bool"), true)

        let html = MermaidRenderer().renderMarkitHtml(source, options: MermaidHtmlOptions(classPrefix: "mk-mermaid", idPrefix: "class-html"))
        @Expect(html.supported, true)
        @Expect(html.html.contains("class-relation-label-background"), true)
        @Expect(html.html.contains("class-members"), true)
        @Expect(html.html.contains("id=\"class-html-css\""), false)
        @Expect(html.html.contains("class-html-dark"), false)

        let path = Path("build/mermaid4cj-class-test.svg")
        let fileResult = MermaidRenderer().renderSvgFile(source, path, options: MermaidRenderOptions(idPrefix: "class-file"))
        @Expect(fileResult.supported, true)
        @Expect(exists(path), true)
        remove(path)
    }

    @TestCase
    func classBoxWidthUsesConfiguredTextMeasurer() {
        let source = """
classDiagram
class User {
  +String name
  +login(password: String) bool
}
"""
        let renderer = MermaidRenderer()
        let ordinary = renderer.renderSvg(source)
        let result = renderer.renderSvg(source,
            options: MermaidRenderOptions(idPrefix: "cls-measure", textMeasurer: WideClassTextMeasurer()))
        @Expect(ordinary.supported, true)
        @Expect(result.supported, true)
        let ordinaryBox = ordinary.svg.split("class=\"class-box\"")[1]
        let measuredBox = result.svg.split("class=\"class-box\"")[1]
        let ordinaryWidth = Float64.parse(ordinaryBox.split("width=\"")[1].split("\"")[0])
        let measuredWidth = Float64.parse(measuredBox.split("width=\"")[1].split("\"")[0])
        @Expect(measuredWidth > ordinaryWidth, true)
        @Expect(result.svg.contains("+login(password: String) : bool"), true)
    }

    @TestCase
    func acceptsUnknownClassStyleAsActualDbNoOp() {
        let result=MermaidRenderer().parseClassDiagram("classDiagram\nstyle Animal fill:#fff\n")
        @Expect(result.hasErrors(),false)
        @Expect(result.diagram.classes.size,0)
    }
}

private func findClassIndex(classes: ArrayList<ClassDef>, id: String): Int64 {
    for (i in 0..classes.size) {
        if (classes[i].id == id) {
            return i
        }
    }
    return -1
}
