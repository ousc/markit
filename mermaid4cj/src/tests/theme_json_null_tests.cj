package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor

private func nullThemeValue(config: MermaidConfig, path: String): ?String {
    match(path) {
        case "theme" => return config.theme
        case "flowchart.theme" => return config.flowchart.theme
        case "sequence.theme" => return config.sequence.theme
        case "class.theme" => return config.classDiagram.theme
        case "er.theme" => return config.er.theme
        case "gantt.theme" => return config.gantt.theme
        case "pie.theme" => return config.pie.theme
        case "mindmap.theme" => return config.mindmap.theme
        case "state.theme" => return config.state.theme
        case _ => return None<String>
    }
}
private func setNullThemeHost(config: MermaidConfig, path: String, value: String): Unit {
    match(path) {
        case "theme" => config.theme = Some(value)
        case "flowchart.theme" => config.flowchart.theme = Some(value)
        case "sequence.theme" => config.sequence.theme = Some(value)
        case "class.theme" => config.classDiagram.theme = Some(value)
        case "er.theme" => config.er.theme = Some(value)
        case "gantt.theme" => config.gantt.theme = Some(value)
        case "pie.theme" => config.pie.theme = Some(value)
        case "mindmap.theme" => config.mindmap.theme = Some(value)
        case "state.theme" => config.state.theme = Some(value)
        case _ => ()
    }
}
private func nullThemeJson(path: String, value: String): String {
    if(path == "theme") { return "{\"theme\":" + value + "}" }
    let kind = path[..path.size - 6]
    return "{\"" + kind + "\":{\"theme\":" + value + "}}"
}
private func nullThemeCases(): Array<(String, String)> {
    return [
        ("theme", "flowchart TD\nA-->B\n"),
        ("flowchart.theme", "flowchart TD\nA-->B\n"),
        ("sequence.theme", "sequenceDiagram\nA->>B: hi\n"),
        ("class.theme", "classDiagram\nclass A\n"),
        ("er.theme", "erDiagram\nA ||--|| B : owns\n"),
        ("gantt.theme", "gantt\ndateFormat YYYY-MM-DD\nA:a,2024-01-01,1d\n"),
        ("pie.theme", "pie\n\"A\":1\n"),
        ("mindmap.theme", "mindmap\n  root((A))\n"),
        ("state.theme", "stateDiagram-v2\nA-->B\n")
    ]
}

@Test
@Tag[MermaidThemeJsonNull]
class MermaidThemeJsonNullTests {
    @TestCase
    func jsonNullAtRootAndEveryKindRetainsLowerHostWithOriginalWarningSpan() {
        for((path, body) in nullThemeCases()) {
            for(front in [false, true]) {
                let host = MermaidConfig(); setNullThemeHost(host, path, "dark")
                let overlay = nullThemeJson(path, "null")
                let prefix = if(front) { "---\r\nconfig: " + overlay + "\r\n---\r\n" } else {
                    "%%{init: " + overlay + "}%%\r\n"
                }
                let source = "\u{FEFF}" + prefix + body
                let context = MermaidSourcePreprocessor().prepare(source, options: MermaidParseOptions(config: host))
                @Expect(context.hasErrors(), false)
                @Expect(nullThemeValue(context.config, path), Some("dark"))
                let declaration = context.declaration(path).getOrThrow()
                @Expect(match(declaration.origin){case MermaidConfigOrigin.Host => true;case _ => false},true)
                @Expect(declaration.span.isNone(), true)
                var warnings: Int64 = 0
                for(diagnostic in context.diagnostics) {
                    if(diagnostic.code == "config.value") {
                        warnings++
                        @Expect(source[diagnostic.span.startByte..diagnostic.span.endByte], "null")
                        @Expect(match(diagnostic.severity){case MermaidDiagnosticSeverity.Warning => true;case _=>false},true)
                    }
                }
                @Expect(warnings, 1)
                @Expect(context.original, source)
            }
        }
    }
    @TestCase
    func literalStringNullRemainsValidAtHostFrontmatterAndInitForAllNinePaths() {
        for((path, body) in nullThemeCases()) {
            let direct = MermaidConfig(); setNullThemeHost(direct, path, "null")
            let hostOnly = MermaidSourcePreprocessor().prepare(body, options: MermaidParseOptions(config: direct))
            @Expect(nullThemeValue(hostOnly.config, path), Some("null"))
            @Expect(match(hostOnly.declaration(path).getOrThrow().origin){case MermaidConfigOrigin.Host=>true;case _=>false},true)
            for(front in [false,true]) {
                let host = MermaidConfig();setNullThemeHost(host,path,"dark")
                let overlay = nullThemeJson(path,"\"null\"")
                let source = if(front) { "---\nconfig: "+overlay+"\n---\n"+body } else { "%%{init: "+overlay+"}%%\n"+body }
                let context = MermaidSourcePreprocessor().prepare(source,options:MermaidParseOptions(config:host))
                @Expect(context.hasErrors(),false)
                @Expect(nullThemeValue(context.config,path),Some("null"))
                let d = context.declaration(path).getOrThrow();let span=d.span.getOrThrow()
                @Expect(source[span.startByte..span.endByte],"\"null\"")
                @Expect(match(d.origin){case MermaidConfigOrigin.Frontmatter=>front;case MermaidConfigOrigin.Init(_)=> !front;case _=>false},true)
                for(diagnostic in context.diagnostics){@Expect(diagnostic.code == "config.value",false)}
            }
        }
    }
    @TestCase
    func rejectedKindNullKeepsRootDeclarationAndRejectedInitKeepsValidFrontmatter() {
        for((path,body) in nullThemeCases()) {
            let host = MermaidConfig();host.theme=Some("dark")
            let source = "---\nconfig: "+nullThemeJson(path,"null")+"\n---\n"+body
            let context=MermaidSourcePreprocessor().prepare(source,options:MermaidParseOptions(config:host))
            @Expect(nullThemeValue(context.config,path),Some("dark"))
            @Expect(context.declaration(path).getOrThrow().declaredPath,"theme")
            @Expect(match(context.declaration(path).getOrThrow().origin){case MermaidConfigOrigin.Host=>true;case _=>false},true)
            let layered="---\nconfig: "+nullThemeJson(path,"\"forest\"")+"\n---\n%%{init: "+nullThemeJson(path,"null")+"}%%\n"+body
            let merged=MermaidSourcePreprocessor().prepare(layered,options:MermaidParseOptions(config:host))
            @Expect(nullThemeValue(merged.config,path),Some("forest"))
            let d=merged.declaration(path).getOrThrow();let span=d.span.getOrThrow()
            @Expect(match(d.origin){case MermaidConfigOrigin.Frontmatter=>true;case _=>false},true)
            @Expect(layered[span.startByte..span.endByte],"\"forest\"")
        }
    }
}
