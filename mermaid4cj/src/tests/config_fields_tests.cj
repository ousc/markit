package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import std.collection.HashMap
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
@Tag[MermaidSourceConfig]
class MermaidAllConfigFieldTests {
    @TestCase
    func field_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"default\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|0|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"base\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|1|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"dark\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|2|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"forest\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|3|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"neutral\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|4|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"neo\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|5|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"neo-dark\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|6|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"redux\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|7|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"redux-dark\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|8|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"redux-color\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|9|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"redux-dark-color\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|10|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"null\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|11|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|12|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"theme\": \"__not_registered_enum__\"}\n---\npie\n\"A\":1")
            println("CFG05|13|theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_themeVariables() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            let variables = HashMap<String, MermaidThemeValue>(); variables["primaryColor"] = MermaidThemeValue.Text("#123456"); variables["fontSize"] = MermaidThemeValue.Number(19.5); variables["customFlag"] = MermaidThemeValue.Flag(false)
            layer.themeVariables = Some(variables)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"themeVariables\": {\"primaryColor\": \"#123456\", \"fontSize\": 19.5, \"customFlag\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|14|themeVariables|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"themeVariables\": []}\n---\npie\n\"A\":1")
            println("CFG05|15|themeVariables|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_themeCSS() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.themeCSS = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"themeCSS\": \"test-value\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|16|themeCSS|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"themeCSS\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|17|themeCSS|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"look\": \"classic\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|18|look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"look\": \"handDrawn\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|19|look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"look\": \"neo\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|20|look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"look\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|21|look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"look\": \"__not_registered_enum__\"}\n---\npie\n\"A\":1")
            println("CFG05|22|look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_handDrawnSeed() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.handDrawnSeed = Some(0.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"handDrawnSeed\": 0}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|23|handDrawnSeed|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"handDrawnSeed\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|24|handDrawnSeed|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.layout = Some("elk")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"layout\": \"elk\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|25|layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"layout\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|26|layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_maxTextSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.maxTextSize = Some(50000.0)
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"maxTextSize\": 50000}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|27|maxTextSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"maxTextSize\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|28|maxTextSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_maxEdges() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.maxEdges = Some(500)
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"maxEdges\": 500}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|29|maxEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.maxEdges = Some(0)
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"maxEdges\": 0}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|30|maxEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"maxEdges\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|31|maxEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"maxEdges\": -1}\n---\npie\n\"A\":1")
            println("CFG05|32|maxEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_mergeEdges() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.mergeEdges = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"mergeEdges\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|33|elk_mergeEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"mergeEdges\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|34|elk_mergeEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_nodePlacementStrategy() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementStrategy = Some("SIMPLE")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementStrategy\": \"SIMPLE\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|35|elk_nodePlacementStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementStrategy = Some("NETWORK_SIMPLEX")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementStrategy\": \"NETWORK_SIMPLEX\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|36|elk_nodePlacementStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementStrategy = Some("LINEAR_SEGMENTS")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementStrategy\": \"LINEAR_SEGMENTS\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|37|elk_nodePlacementStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementStrategy = Some("BRANDES_KOEPF")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementStrategy\": \"BRANDES_KOEPF\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|38|elk_nodePlacementStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementStrategy\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|39|elk_nodePlacementStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementStrategy\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|40|elk_nodePlacementStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_nodePlacementAlignment() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementAlignment = Some("NONE")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementAlignment\": \"NONE\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|41|elk_nodePlacementAlignment|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementAlignment = Some("LEFTUP")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementAlignment\": \"LEFTUP\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|42|elk_nodePlacementAlignment|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementAlignment = Some("LEFTDOWN")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementAlignment\": \"LEFTDOWN\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|43|elk_nodePlacementAlignment|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementAlignment = Some("RIGHTUP")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementAlignment\": \"RIGHTUP\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|44|elk_nodePlacementAlignment|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementAlignment = Some("RIGHTDOWN")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementAlignment\": \"RIGHTDOWN\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|45|elk_nodePlacementAlignment|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.nodePlacementAlignment = Some("BALANCED")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementAlignment\": \"BALANCED\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|46|elk_nodePlacementAlignment|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementAlignment\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|47|elk_nodePlacementAlignment|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"nodePlacementAlignment\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|48|elk_nodePlacementAlignment|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_preset() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.preset = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"preset\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|49|elk_preset|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.preset = Some("legacy")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"preset\": \"legacy\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|50|elk_preset|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.preset = Some("modelOrder")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"preset\": \"modelOrder\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|51|elk_preset|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.preset = Some("depthFirst")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"preset\": \"depthFirst\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|52|elk_preset|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"preset\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|53|elk_preset|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"preset\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|54|elk_preset|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_straightenEdges() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.straightenEdges = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"straightenEdges\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|55|elk_straightenEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"straightenEdges\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|56|elk_straightenEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_lineHops() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.lineHops = Some(MermaidLineHops.Disabled)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"lineHops\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|57|elk_lineHops|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"lineHops\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|58|elk_lineHops|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_layeringStrategy() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.layeringStrategy = Some("NETWORK_SIMPLEX")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": \"NETWORK_SIMPLEX\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|59|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.layeringStrategy = Some("LONGEST_PATH")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": \"LONGEST_PATH\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|60|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.layeringStrategy = Some("LONGEST_PATH_SOURCE")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": \"LONGEST_PATH_SOURCE\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|61|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.layeringStrategy = Some("COFFMAN_GRAHAM")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": \"COFFMAN_GRAHAM\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|62|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.layeringStrategy = Some("MIN_WIDTH")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": \"MIN_WIDTH\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|63|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.layeringStrategy = Some("STRETCH_WIDTH")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": \"STRETCH_WIDTH\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|64|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.layeringStrategy = Some("INTERACTIVE")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": \"INTERACTIVE\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|65|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|66|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringStrategy\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|67|elk_layeringStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_layeringLayerBound() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.layeringLayerBound = Some(4.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringLayerBound\": 4}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|68|elk_layeringLayerBound|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"layeringLayerBound\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|69|elk_layeringLayerBound|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_cycleBreakingStrategy() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.cycleBreakingStrategy = Some("GREEDY")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"cycleBreakingStrategy\": \"GREEDY\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|70|elk_cycleBreakingStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.cycleBreakingStrategy = Some("DEPTH_FIRST")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"cycleBreakingStrategy\": \"DEPTH_FIRST\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|71|elk_cycleBreakingStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.cycleBreakingStrategy = Some("INTERACTIVE")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"cycleBreakingStrategy\": \"INTERACTIVE\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|72|elk_cycleBreakingStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.cycleBreakingStrategy = Some("MODEL_ORDER")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"cycleBreakingStrategy\": \"MODEL_ORDER\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|73|elk_cycleBreakingStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.cycleBreakingStrategy = Some("GREEDY_MODEL_ORDER")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"cycleBreakingStrategy\": \"GREEDY_MODEL_ORDER\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|74|elk_cycleBreakingStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"cycleBreakingStrategy\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|75|elk_cycleBreakingStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"cycleBreakingStrategy\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|76|elk_cycleBreakingStrategy|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_forceNodeModelOrder() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.forceNodeModelOrder = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"forceNodeModelOrder\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|77|elk_forceNodeModelOrder|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"forceNodeModelOrder\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|78|elk_forceNodeModelOrder|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_considerModelOrder() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.considerModelOrder = Some("NONE")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"considerModelOrder\": \"NONE\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|79|elk_considerModelOrder|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.considerModelOrder = Some("NODES_AND_EDGES")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"considerModelOrder\": \"NODES_AND_EDGES\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|80|elk_considerModelOrder|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.considerModelOrder = Some("PREFER_EDGES")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"considerModelOrder\": \"PREFER_EDGES\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|81|elk_considerModelOrder|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.considerModelOrder = Some("PREFER_NODES")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"considerModelOrder\": \"PREFER_NODES\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|82|elk_considerModelOrder|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"considerModelOrder\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|83|elk_considerModelOrder|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"considerModelOrder\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|84|elk_considerModelOrder|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_keepEntryNodeOnTop() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.keepEntryNodeOnTop = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"keepEntryNodeOnTop\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|85|elk_keepEntryNodeOnTop|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"keepEntryNodeOnTop\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|86|elk_keepEntryNodeOnTop|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_elk_orientFeedbackEdges() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.elk.orientFeedbackEdges = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"orientFeedbackEdges\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|87|elk_orientFeedbackEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"elk\": {\"orientFeedbackEdges\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|88|elk_orientFeedbackEdges|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_darkMode() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.darkMode = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"darkMode\": false}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|89|darkMode|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"darkMode\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|90|darkMode|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_htmlLabels() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.htmlLabels = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"htmlLabels\": false}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|91|htmlLabels|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"htmlLabels\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|92|htmlLabels|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_fontFamily() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.fontFamily = Some("\"trebuchet ms\", verdana, arial, sans-serif;")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"fontFamily\": \"\\\"trebuchet ms\\\", verdana, arial, sans-serif;\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|93|fontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"fontFamily\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|94|fontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_altFontFamily() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.altFontFamily = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"altFontFamily\": \"test-value\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|95|altFontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"altFontFamily\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|96|altFontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_securityLevel() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.securityLevel = Some("strict")
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"securityLevel\": \"strict\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|97|securityLevel|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.securityLevel = Some("loose")
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"securityLevel\": \"loose\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|98|securityLevel|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.securityLevel = Some("antiscript")
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"securityLevel\": \"antiscript\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|99|securityLevel|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.securityLevel = Some("sandbox")
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"securityLevel\": \"sandbox\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|100|securityLevel|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"securityLevel\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|101|securityLevel|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"securityLevel\": \"__not_registered_enum__\"}\n---\npie\n\"A\":1")
            println("CFG05|102|securityLevel|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_arrowMarkerAbsolute() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.arrowMarkerAbsolute = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"arrowMarkerAbsolute\": false}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|103|arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"arrowMarkerAbsolute\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|104|arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_secure() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.secure = Some(["secure", "securityLevel", "startOnLoad", "maxTextSize", "suppressErrorRendering", "maxEdges"])
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"secure\": [\"secure\", \"securityLevel\", \"startOnLoad\", \"maxTextSize\", \"suppressErrorRendering\", \"maxEdges\"]}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|105|secure|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"secure\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|106|secure|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_deterministicIds() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.deterministicIds = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"deterministicIds\": false}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|107|deterministicIds|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"deterministicIds\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|108|deterministicIds|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_deterministicIDSeed() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.deterministicIDSeed = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"deterministicIDSeed\": \"test-value\"}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|109|deterministicIDSeed|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"deterministicIDSeed\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|110|deterministicIDSeed|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_wrap() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.wrap = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"wrap\": false}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|111|wrap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"wrap\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|112|wrap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_fontSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.fontSize = Some(16.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"fontSize\": 16}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|113|fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"fontSize\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|114|fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_markdownAutoWrap() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.markdownAutoWrap = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"markdownAutoWrap\": true}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|115|markdownAutoWrap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"markdownAutoWrap\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|116|markdownAutoWrap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_suppressErrorRendering() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.suppressErrorRendering = Some(false)
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"suppressErrorRendering\": false}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|117|suppressErrorRendering|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"suppressErrorRendering\": {\"invalid\": true}}\n---\npie\n\"A\":1")
            println("CFG05|118|suppressErrorRendering|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_useWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.useWidth = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"useWidth\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|119|flowchart_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"useWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|120|flowchart_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_useMaxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.useMaxWidth = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"useMaxWidth\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|121|flowchart_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"useMaxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|122|flowchart_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|123|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"base\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|124|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|125|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"forest\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|126|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"neutral\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|127|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|128|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"neo-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|129|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"redux\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|130|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"redux-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|131|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"redux-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|132|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"redux-dark-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|133|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"null\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|134|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|135|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"theme\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|136|flowchart_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"look\": \"classic\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|137|flowchart_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"look\": \"handDrawn\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|138|flowchart_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"look\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|139|flowchart_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"look\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|140|flowchart_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"look\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|141|flowchart_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.layout = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"layout\": \"test-value\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|142|flowchart_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"layout\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|143|flowchart_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_titleTopMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.titleTopMargin = Some(25)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"titleTopMargin\": 25}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|144|flowchart_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.titleTopMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"titleTopMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|145|flowchart_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"titleTopMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|146|flowchart_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"titleTopMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|147|flowchart_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_subGraphTitleMargin_top() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.subGraphTitleMargin.top = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"subGraphTitleMargin\": {\"top\": 0}}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|148|flowchart_subGraphTitleMargin_top|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"subGraphTitleMargin\": {\"top\": {\"invalid\": true}}}}\n---\npie\n\"A\":1")
            println("CFG05|149|flowchart_subGraphTitleMargin_top|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"subGraphTitleMargin\": {\"top\": -1}}}\n---\npie\n\"A\":1")
            println("CFG05|150|flowchart_subGraphTitleMargin_top|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_subGraphTitleMargin_bottom() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.subGraphTitleMargin.bottom = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"subGraphTitleMargin\": {\"bottom\": 0}}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|151|flowchart_subGraphTitleMargin_bottom|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"subGraphTitleMargin\": {\"bottom\": {\"invalid\": true}}}}\n---\npie\n\"A\":1")
            println("CFG05|152|flowchart_subGraphTitleMargin_bottom|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"subGraphTitleMargin\": {\"bottom\": -1}}}\n---\npie\n\"A\":1")
            println("CFG05|153|flowchart_subGraphTitleMargin_bottom|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_arrowMarkerAbsolute() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.arrowMarkerAbsolute = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"arrowMarkerAbsolute\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|154|flowchart_arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"arrowMarkerAbsolute\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|155|flowchart_arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_diagramPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.diagramPadding = Some(8)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"diagramPadding\": 8}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|156|flowchart_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.diagramPadding = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"diagramPadding\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|157|flowchart_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"diagramPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|158|flowchart_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"diagramPadding\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|159|flowchart_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_htmlLabels() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.htmlLabels = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"htmlLabels\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|160|flowchart_htmlLabels|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"htmlLabels\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|161|flowchart_htmlLabels|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_nodeSpacing() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.nodeSpacing = Some(50)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"nodeSpacing\": 50}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|162|flowchart_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.nodeSpacing = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"nodeSpacing\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|163|flowchart_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"nodeSpacing\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|164|flowchart_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"nodeSpacing\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|165|flowchart_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_rankSpacing() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.rankSpacing = Some(50)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"rankSpacing\": 50}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|166|flowchart_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.rankSpacing = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"rankSpacing\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|167|flowchart_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"rankSpacing\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|168|flowchart_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"rankSpacing\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|169|flowchart_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_curve() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("basis")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"basis\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|170|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("bumpX")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"bumpX\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|171|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("bumpY")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"bumpY\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|172|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("cardinal")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"cardinal\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|173|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("catmullRom")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"catmullRom\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|174|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("linear")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"linear\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|175|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("monotoneX")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"monotoneX\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|176|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("monotoneY")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"monotoneY\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|177|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("natural")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"natural\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|178|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("step")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"step\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|179|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("stepAfter")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"stepAfter\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|180|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("stepBefore")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"stepBefore\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|181|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.curve = Some("rounded")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"rounded\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|182|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|183|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"curve\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|184|flowchart_curve|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_padding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.padding = Some(15.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"padding\": 15}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|185|flowchart_padding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"padding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|186|flowchart_padding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_wrappingWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.wrappingWidth = Some(120.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"wrappingWidth\": 120}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|187|flowchart_wrappingWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"wrappingWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|188|flowchart_wrappingWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_minNodeWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.minNodeWidth = Some(120.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"minNodeWidth\": 120}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|189|flowchart_minNodeWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"minNodeWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|190|flowchart_minNodeWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_flowchart_inheritDir() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.flowchart.inheritDir = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"inheritDir\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|191|flowchart_inheritDir|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"flowchart\": {\"inheritDir\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|192|flowchart_inheritDir|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_useWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.useWidth = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"useWidth\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|193|sequence_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"useWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|194|sequence_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_useMaxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.useMaxWidth = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"useMaxWidth\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|195|sequence_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"useMaxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|196|sequence_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|197|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"base\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|198|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|199|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"forest\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|200|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"neutral\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|201|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|202|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"neo-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|203|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"redux\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|204|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"redux-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|205|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"redux-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|206|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"redux-dark-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|207|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"null\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|208|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|209|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"theme\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|210|sequence_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"look\": \"classic\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|211|sequence_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"look\": \"handDrawn\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|212|sequence_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"look\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|213|sequence_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"look\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|214|sequence_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"look\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|215|sequence_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.layout = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"layout\": \"test-value\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|216|sequence_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"layout\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|217|sequence_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_arrowMarkerAbsolute() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.arrowMarkerAbsolute = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"arrowMarkerAbsolute\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|218|sequence_arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"arrowMarkerAbsolute\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|219|sequence_arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_hideUnusedParticipants() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.hideUnusedParticipants = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"hideUnusedParticipants\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|220|sequence_hideUnusedParticipants|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"hideUnusedParticipants\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|221|sequence_hideUnusedParticipants|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_activationWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.activationWidth = Some(10)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"activationWidth\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|222|sequence_activationWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.activationWidth = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"activationWidth\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|223|sequence_activationWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"activationWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|224|sequence_activationWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"activationWidth\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|225|sequence_activationWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_diagramMarginX() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.diagramMarginX = Some(50)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"diagramMarginX\": 50}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|226|sequence_diagramMarginX|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.diagramMarginX = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"diagramMarginX\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|227|sequence_diagramMarginX|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"diagramMarginX\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|228|sequence_diagramMarginX|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"diagramMarginX\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|229|sequence_diagramMarginX|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_diagramMarginY() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.diagramMarginY = Some(10)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"diagramMarginY\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|230|sequence_diagramMarginY|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.diagramMarginY = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"diagramMarginY\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|231|sequence_diagramMarginY|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"diagramMarginY\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|232|sequence_diagramMarginY|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"diagramMarginY\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|233|sequence_diagramMarginY|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_actorMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorMargin = Some(50)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorMargin\": 50}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|234|sequence_actorMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|235|sequence_actorMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|236|sequence_actorMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|237|sequence_actorMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_width() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.width = Some(150)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"width\": 150}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|238|sequence_width|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.width = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"width\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|239|sequence_width|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"width\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|240|sequence_width|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"width\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|241|sequence_width|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_height() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.height = Some(65)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"height\": 65}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|242|sequence_height|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.height = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"height\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|243|sequence_height|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"height\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|244|sequence_height|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"height\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|245|sequence_height|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_boxMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.boxMargin = Some(10)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"boxMargin\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|246|sequence_boxMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.boxMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"boxMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|247|sequence_boxMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"boxMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|248|sequence_boxMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"boxMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|249|sequence_boxMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_boxTextMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.boxTextMargin = Some(5)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"boxTextMargin\": 5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|250|sequence_boxTextMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.boxTextMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"boxTextMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|251|sequence_boxTextMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"boxTextMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|252|sequence_boxTextMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"boxTextMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|253|sequence_boxTextMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_noteMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteMargin = Some(10)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteMargin\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|254|sequence_noteMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|255|sequence_noteMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|256|sequence_noteMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|257|sequence_noteMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_messageMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageMargin = Some(35)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageMargin\": 35}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|258|sequence_messageMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|259|sequence_messageMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|260|sequence_messageMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|261|sequence_messageMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_messageAlign() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageAlign = Some("left")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageAlign\": \"left\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|262|sequence_messageAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageAlign = Some("center")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageAlign\": \"center\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|263|sequence_messageAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageAlign = Some("right")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageAlign\": \"right\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|264|sequence_messageAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageAlign\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|265|sequence_messageAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageAlign\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|266|sequence_messageAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_mirrorActors() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.mirrorActors = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"mirrorActors\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|267|sequence_mirrorActors|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"mirrorActors\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|268|sequence_mirrorActors|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_bottomMarginAdj() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.bottomMarginAdj = Some(1)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"bottomMarginAdj\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|269|sequence_bottomMarginAdj|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.bottomMarginAdj = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"bottomMarginAdj\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|270|sequence_bottomMarginAdj|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"bottomMarginAdj\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|271|sequence_bottomMarginAdj|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"bottomMarginAdj\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|272|sequence_bottomMarginAdj|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_rightAngles() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.rightAngles = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"rightAngles\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|273|sequence_rightAngles|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"rightAngles\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|274|sequence_rightAngles|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_showSequenceNumbers() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.showSequenceNumbers = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"showSequenceNumbers\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|275|sequence_showSequenceNumbers|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"showSequenceNumbers\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|276|sequence_showSequenceNumbers|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_actorFontSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontSize = Some(MermaidCssNumber.Number(14.0))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontSize\": 14}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|277|sequence_actorFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontSize = Some(MermaidCssNumber.Number(12.5))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontSize\": 12.5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|278|sequence_actorFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontSize = Some(MermaidCssNumber.Text("20px"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontSize\": \"20px\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|279|sequence_actorFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontSize = Some(MermaidCssNumber.Text("1.5em"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontSize\": \"1.5em\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|280|sequence_actorFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontSize = Some(MermaidCssNumber.Text("125%"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontSize\": \"125%\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|281|sequence_actorFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontSize\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|282|sequence_actorFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_actorFontFamily() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontFamily = Some("\"Open Sans\", sans-serif")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontFamily\": \"\\\"Open Sans\\\", sans-serif\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|283|sequence_actorFontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontFamily\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|284|sequence_actorFontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_actorFontWeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontWeight = Some(MermaidCssNumber.Number(400.0))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontWeight\": 400}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|285|sequence_actorFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontWeight = Some(MermaidCssNumber.Number(12.5))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontWeight\": 12.5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|286|sequence_actorFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontWeight = Some(MermaidCssNumber.Text("20px"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontWeight\": \"20px\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|287|sequence_actorFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontWeight = Some(MermaidCssNumber.Text("1.5em"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontWeight\": \"1.5em\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|288|sequence_actorFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFontWeight = Some(MermaidCssNumber.Text("125%"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontWeight\": \"125%\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|289|sequence_actorFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFontWeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|290|sequence_actorFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_noteFontSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontSize = Some(MermaidCssNumber.Number(14.0))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontSize\": 14}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|291|sequence_noteFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontSize = Some(MermaidCssNumber.Number(12.5))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontSize\": 12.5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|292|sequence_noteFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontSize = Some(MermaidCssNumber.Text("20px"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontSize\": \"20px\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|293|sequence_noteFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontSize = Some(MermaidCssNumber.Text("1.5em"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontSize\": \"1.5em\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|294|sequence_noteFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontSize = Some(MermaidCssNumber.Text("125%"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontSize\": \"125%\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|295|sequence_noteFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontSize\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|296|sequence_noteFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_noteFontFamily() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontFamily = Some("\"trebuchet ms\", verdana, arial, sans-serif")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontFamily\": \"\\\"trebuchet ms\\\", verdana, arial, sans-serif\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|297|sequence_noteFontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontFamily\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|298|sequence_noteFontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_noteFontWeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontWeight = Some(MermaidCssNumber.Number(400.0))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontWeight\": 400}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|299|sequence_noteFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontWeight = Some(MermaidCssNumber.Number(12.5))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontWeight\": 12.5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|300|sequence_noteFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontWeight = Some(MermaidCssNumber.Text("20px"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontWeight\": \"20px\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|301|sequence_noteFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontWeight = Some(MermaidCssNumber.Text("1.5em"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontWeight\": \"1.5em\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|302|sequence_noteFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFontWeight = Some(MermaidCssNumber.Text("125%"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontWeight\": \"125%\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|303|sequence_noteFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFontWeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|304|sequence_noteFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_noteAlign() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteAlign = Some("left")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteAlign\": \"left\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|305|sequence_noteAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteAlign = Some("center")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteAlign\": \"center\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|306|sequence_noteAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteAlign = Some("right")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteAlign\": \"right\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|307|sequence_noteAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteAlign\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|308|sequence_noteAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteAlign\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|309|sequence_noteAlign|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_messageFontSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontSize = Some(MermaidCssNumber.Number(16.0))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontSize\": 16}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|310|sequence_messageFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontSize = Some(MermaidCssNumber.Number(12.5))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontSize\": 12.5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|311|sequence_messageFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontSize = Some(MermaidCssNumber.Text("20px"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontSize\": \"20px\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|312|sequence_messageFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontSize = Some(MermaidCssNumber.Text("1.5em"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontSize\": \"1.5em\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|313|sequence_messageFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontSize = Some(MermaidCssNumber.Text("125%"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontSize\": \"125%\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|314|sequence_messageFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontSize\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|315|sequence_messageFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_messageFontFamily() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontFamily = Some("\"trebuchet ms\", verdana, arial, sans-serif")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontFamily\": \"\\\"trebuchet ms\\\", verdana, arial, sans-serif\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|316|sequence_messageFontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontFamily\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|317|sequence_messageFontFamily|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_messageFontWeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontWeight = Some(MermaidCssNumber.Number(400.0))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontWeight\": 400}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|318|sequence_messageFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontWeight = Some(MermaidCssNumber.Number(12.5))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontWeight\": 12.5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|319|sequence_messageFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontWeight = Some(MermaidCssNumber.Text("20px"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontWeight\": \"20px\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|320|sequence_messageFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontWeight = Some(MermaidCssNumber.Text("1.5em"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontWeight\": \"1.5em\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|321|sequence_messageFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFontWeight = Some(MermaidCssNumber.Text("125%"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontWeight\": \"125%\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|322|sequence_messageFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFontWeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|323|sequence_messageFontWeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_wrap() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.wrap = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"wrap\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|324|sequence_wrap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"wrap\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|325|sequence_wrap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_wrapPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.wrapPadding = Some(10.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"wrapPadding\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|326|sequence_wrapPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"wrapPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|327|sequence_wrapPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_labelBoxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.labelBoxWidth = Some(50.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"labelBoxWidth\": 50}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|328|sequence_labelBoxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"labelBoxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|329|sequence_labelBoxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_labelBoxHeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.labelBoxHeight = Some(20.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"labelBoxHeight\": 20}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|330|sequence_labelBoxHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"labelBoxHeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|331|sequence_labelBoxHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_messageFont() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.messageFont = Some(MermaidFontStyle(family: "Arial", size: 19.5))
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFont\": {\"family\": \"Arial\", \"size\": 19.5}}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|332|sequence_messageFont|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"messageFont\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|333|sequence_messageFont|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_noteFont() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.noteFont = Some(MermaidFontStyle(family: "Arial", size: 19.5))
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFont\": {\"family\": \"Arial\", \"size\": 19.5}}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|334|sequence_noteFont|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"noteFont\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|335|sequence_noteFont|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_sequence_actorFont() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.sequence.actorFont = Some(MermaidFontStyle(family: "Arial", size: 19.5))
            host.overlay(layer)
            let expected = mergeMermaidConfig(MermaidConfig.defaults(), host)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFont\": {\"family\": \"Arial\", \"size\": 19.5}}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|336|sequence_actorFont|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"sequence\": {\"actorFont\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|337|sequence_actorFont|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_useWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.useWidth = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"useWidth\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|338|class_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"useWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|339|class_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_useMaxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.useMaxWidth = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"useMaxWidth\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|340|class_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"useMaxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|341|class_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|342|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"base\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|343|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|344|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"forest\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|345|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"neutral\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|346|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|347|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"neo-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|348|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"redux\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|349|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"redux-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|350|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"redux-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|351|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"redux-dark-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|352|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"null\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|353|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|354|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"theme\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|355|class_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"look\": \"classic\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|356|class_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"look\": \"handDrawn\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|357|class_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"look\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|358|class_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"look\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|359|class_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"look\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|360|class_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.layout = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"layout\": \"test-value\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|361|class_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"layout\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|362|class_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_titleTopMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.titleTopMargin = Some(25)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"titleTopMargin\": 25}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|363|class_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.titleTopMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"titleTopMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|364|class_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"titleTopMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|365|class_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"titleTopMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|366|class_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_arrowMarkerAbsolute() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.arrowMarkerAbsolute = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"arrowMarkerAbsolute\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|367|class_arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"arrowMarkerAbsolute\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|368|class_arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_dividerMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.dividerMargin = Some(10.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"dividerMargin\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|369|class_dividerMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"dividerMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|370|class_dividerMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_padding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.padding = Some(5.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"padding\": 5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|371|class_padding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"padding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|372|class_padding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_textHeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.textHeight = Some(10.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"textHeight\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|373|class_textHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"textHeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|374|class_textHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_nodeSpacing() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.nodeSpacing = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"nodeSpacing\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|375|class_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"nodeSpacing\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|376|class_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"nodeSpacing\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|377|class_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_rankSpacing() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.rankSpacing = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"rankSpacing\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|378|class_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"rankSpacing\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|379|class_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"rankSpacing\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|380|class_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_diagramPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.diagramPadding = Some(20)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"diagramPadding\": 20}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|381|class_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.diagramPadding = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"diagramPadding\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|382|class_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"diagramPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|383|class_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"diagramPadding\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|384|class_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_htmlLabels() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.htmlLabels = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"htmlLabels\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|385|class_htmlLabels|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"htmlLabels\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|386|class_htmlLabels|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_hideEmptyMembersBox() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.hideEmptyMembersBox = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"hideEmptyMembersBox\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|387|class_hideEmptyMembersBox|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"hideEmptyMembersBox\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|388|class_hideEmptyMembersBox|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_class_hierarchicalNamespaces() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.classDiagram.hierarchicalNamespaces = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"hierarchicalNamespaces\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|389|class_hierarchicalNamespaces|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"class\": {\"hierarchicalNamespaces\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|390|class_hierarchicalNamespaces|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_useWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.useWidth = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"useWidth\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|391|er_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"useWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|392|er_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_useMaxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.useMaxWidth = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"useMaxWidth\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|393|er_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"useMaxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|394|er_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|395|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"base\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|396|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|397|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"forest\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|398|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"neutral\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|399|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|400|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"neo-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|401|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"redux\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|402|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"redux-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|403|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"redux-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|404|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"redux-dark-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|405|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"null\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|406|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|407|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"theme\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|408|er_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"look\": \"classic\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|409|er_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"look\": \"handDrawn\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|410|er_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"look\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|411|er_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"look\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|412|er_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"look\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|413|er_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.layout = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"layout\": \"test-value\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|414|er_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"layout\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|415|er_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_titleTopMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.titleTopMargin = Some(25)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"titleTopMargin\": 25}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|416|er_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.titleTopMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"titleTopMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|417|er_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"titleTopMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|418|er_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"titleTopMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|419|er_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_diagramPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.diagramPadding = Some(20)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"diagramPadding\": 20}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|420|er_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.diagramPadding = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"diagramPadding\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|421|er_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"diagramPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|422|er_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"diagramPadding\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|423|er_diagramPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_layoutDirection() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.layoutDirection = Some("TB")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"layoutDirection\": \"TB\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|424|er_layoutDirection|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.layoutDirection = Some("BT")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"layoutDirection\": \"BT\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|425|er_layoutDirection|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.layoutDirection = Some("LR")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"layoutDirection\": \"LR\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|426|er_layoutDirection|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.layoutDirection = Some("RL")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"layoutDirection\": \"RL\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|427|er_layoutDirection|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"layoutDirection\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|428|er_layoutDirection|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"layoutDirection\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|429|er_layoutDirection|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_minEntityWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.minEntityWidth = Some(100)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"minEntityWidth\": 100}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|430|er_minEntityWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.minEntityWidth = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"minEntityWidth\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|431|er_minEntityWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"minEntityWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|432|er_minEntityWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"minEntityWidth\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|433|er_minEntityWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_minEntityHeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.minEntityHeight = Some(75)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"minEntityHeight\": 75}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|434|er_minEntityHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.minEntityHeight = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"minEntityHeight\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|435|er_minEntityHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"minEntityHeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|436|er_minEntityHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"minEntityHeight\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|437|er_minEntityHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_entityPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.entityPadding = Some(15)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"entityPadding\": 15}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|438|er_entityPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.entityPadding = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"entityPadding\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|439|er_entityPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"entityPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|440|er_entityPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"entityPadding\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|441|er_entityPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_nodeSpacing() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.nodeSpacing = Some(140)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"nodeSpacing\": 140}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|442|er_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.nodeSpacing = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"nodeSpacing\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|443|er_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"nodeSpacing\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|444|er_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"nodeSpacing\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|445|er_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_rankSpacing() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.rankSpacing = Some(80)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"rankSpacing\": 80}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|446|er_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.rankSpacing = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"rankSpacing\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|447|er_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"rankSpacing\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|448|er_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"rankSpacing\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|449|er_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_stroke() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.stroke = Some("gray")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"stroke\": \"gray\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|450|er_stroke|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"stroke\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|451|er_stroke|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_fill() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.fill = Some("honeydew")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"fill\": \"honeydew\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|452|er_fill|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"fill\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|453|er_fill|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_er_fontSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.fontSize = Some(12)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"fontSize\": 12}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|454|er_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.er.fontSize = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"fontSize\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|455|er_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"fontSize\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|456|er_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"er\": {\"fontSize\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|457|er_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_useWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.useWidth = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"useWidth\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|458|gantt_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"useWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|459|gantt_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_useMaxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.useMaxWidth = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"useMaxWidth\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|460|gantt_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"useMaxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|461|gantt_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|462|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"base\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|463|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|464|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"forest\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|465|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"neutral\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|466|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|467|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"neo-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|468|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"redux\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|469|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"redux-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|470|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"redux-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|471|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"redux-dark-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|472|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"null\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|473|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|474|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"theme\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|475|gantt_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"look\": \"classic\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|476|gantt_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"look\": \"handDrawn\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|477|gantt_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"look\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|478|gantt_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"look\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|479|gantt_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"look\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|480|gantt_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.layout = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"layout\": \"test-value\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|481|gantt_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"layout\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|482|gantt_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_titleTopMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.titleTopMargin = Some(25)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"titleTopMargin\": 25}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|483|gantt_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.titleTopMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"titleTopMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|484|gantt_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"titleTopMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|485|gantt_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"titleTopMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|486|gantt_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_barHeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.barHeight = Some(20)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"barHeight\": 20}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|487|gantt_barHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.barHeight = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"barHeight\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|488|gantt_barHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"barHeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|489|gantt_barHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"barHeight\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|490|gantt_barHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_barGap() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.barGap = Some(4)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"barGap\": 4}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|491|gantt_barGap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.barGap = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"barGap\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|492|gantt_barGap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"barGap\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|493|gantt_barGap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"barGap\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|494|gantt_barGap|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_topPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.topPadding = Some(50)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"topPadding\": 50}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|495|gantt_topPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.topPadding = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"topPadding\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|496|gantt_topPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"topPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|497|gantt_topPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"topPadding\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|498|gantt_topPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_rightPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.rightPadding = Some(75)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"rightPadding\": 75}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|499|gantt_rightPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.rightPadding = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"rightPadding\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|500|gantt_rightPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"rightPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|501|gantt_rightPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"rightPadding\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|502|gantt_rightPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_leftPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.leftPadding = Some(75)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"leftPadding\": 75}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|503|gantt_leftPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.leftPadding = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"leftPadding\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|504|gantt_leftPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"leftPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|505|gantt_leftPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"leftPadding\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|506|gantt_leftPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_gridLineStartPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.gridLineStartPadding = Some(35)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"gridLineStartPadding\": 35}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|507|gantt_gridLineStartPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.gridLineStartPadding = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"gridLineStartPadding\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|508|gantt_gridLineStartPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"gridLineStartPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|509|gantt_gridLineStartPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"gridLineStartPadding\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|510|gantt_gridLineStartPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_fontSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.fontSize = Some(11)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"fontSize\": 11}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|511|gantt_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.fontSize = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"fontSize\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|512|gantt_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"fontSize\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|513|gantt_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"fontSize\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|514|gantt_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_sectionFontSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.sectionFontSize = Some(MermaidCssNumber.Number(11.0))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"sectionFontSize\": 11}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|515|gantt_sectionFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.sectionFontSize = Some(MermaidCssNumber.Number(0.0))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"sectionFontSize\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|516|gantt_sectionFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.sectionFontSize = Some(MermaidCssNumber.Number(12.5))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"sectionFontSize\": 12.5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|517|gantt_sectionFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.sectionFontSize = Some(MermaidCssNumber.Text("20px"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"sectionFontSize\": \"20px\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|518|gantt_sectionFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.sectionFontSize = Some(MermaidCssNumber.Text("1.5em"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"sectionFontSize\": \"1.5em\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|519|gantt_sectionFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.sectionFontSize = Some(MermaidCssNumber.Text("125%"))
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"sectionFontSize\": \"125%\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|520|gantt_sectionFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"sectionFontSize\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|521|gantt_sectionFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"sectionFontSize\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|522|gantt_sectionFontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_numberSectionStyles() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.numberSectionStyles = Some(4)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"numberSectionStyles\": 4}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|523|gantt_numberSectionStyles|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.numberSectionStyles = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"numberSectionStyles\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|524|gantt_numberSectionStyles|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"numberSectionStyles\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|525|gantt_numberSectionStyles|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"numberSectionStyles\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|526|gantt_numberSectionStyles|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_axisFormat() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.axisFormat = Some("%Y-%m-%d")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"axisFormat\": \"%Y-%m-%d\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|527|gantt_axisFormat|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"axisFormat\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|528|gantt_axisFormat|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_tickInterval() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.tickInterval = Some("1millisecond")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"tickInterval\": \"1millisecond\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|529|gantt_tickInterval|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.tickInterval = Some("1second")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"tickInterval\": \"1second\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|530|gantt_tickInterval|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.tickInterval = Some("1minute")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"tickInterval\": \"1minute\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|531|gantt_tickInterval|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.tickInterval = Some("1hour")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"tickInterval\": \"1hour\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|532|gantt_tickInterval|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.tickInterval = Some("1day")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"tickInterval\": \"1day\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|533|gantt_tickInterval|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.tickInterval = Some("1week")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"tickInterval\": \"1week\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|534|gantt_tickInterval|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.tickInterval = Some("1month")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"tickInterval\": \"1month\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|535|gantt_tickInterval|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"tickInterval\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|536|gantt_tickInterval|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_topAxis() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.topAxis = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"topAxis\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|537|gantt_topAxis|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"topAxis\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|538|gantt_topAxis|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_displayMode() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.displayMode = Some("")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"displayMode\": \"\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|539|gantt_displayMode|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.displayMode = Some("compact")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"displayMode\": \"compact\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|540|gantt_displayMode|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"displayMode\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|541|gantt_displayMode|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"displayMode\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|542|gantt_displayMode|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_gantt_weekday() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.weekday = Some("monday")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": \"monday\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|543|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.weekday = Some("tuesday")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": \"tuesday\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|544|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.weekday = Some("wednesday")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": \"wednesday\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|545|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.weekday = Some("thursday")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": \"thursday\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|546|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.weekday = Some("friday")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": \"friday\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|547|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.weekday = Some("saturday")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": \"saturday\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|548|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.gantt.weekday = Some("sunday")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": \"sunday\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|549|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|550|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"gantt\": {\"weekday\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|551|gantt_weekday|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_useWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.useWidth = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"useWidth\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|552|pie_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"useWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|553|pie_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_useMaxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.useMaxWidth = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"useMaxWidth\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|554|pie_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"useMaxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|555|pie_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|556|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"base\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|557|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|558|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"forest\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|559|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"neutral\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|560|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|561|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"neo-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|562|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"redux\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|563|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"redux-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|564|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"redux-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|565|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"redux-dark-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|566|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"null\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|567|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|568|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"theme\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|569|pie_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"look\": \"classic\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|570|pie_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"look\": \"handDrawn\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|571|pie_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"look\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|572|pie_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"look\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|573|pie_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"look\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|574|pie_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.layout = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"layout\": \"test-value\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|575|pie_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"layout\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|576|pie_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_textPosition() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.textPosition = Some(0.75)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"textPosition\": 0.75}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|577|pie_textPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.textPosition = Some(0.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"textPosition\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|578|pie_textPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.textPosition = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"textPosition\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|579|pie_textPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"textPosition\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|580|pie_textPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"textPosition\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|581|pie_textPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"textPosition\": 1.01}}\n---\npie\n\"A\":1")
            println("CFG05|582|pie_textPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_donutHole() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.donutHole = Some(0.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"donutHole\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|583|pie_donutHole|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.donutHole = Some(0.9)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"donutHole\": 0.9}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|584|pie_donutHole|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"donutHole\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|585|pie_donutHole|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"donutHole\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|586|pie_donutHole|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"donutHole\": 0.91}}\n---\npie\n\"A\":1")
            println("CFG05|587|pie_donutHole|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_legendPosition() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.legendPosition = Some("top")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"legendPosition\": \"top\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|588|pie_legendPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.legendPosition = Some("bottom")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"legendPosition\": \"bottom\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|589|pie_legendPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.legendPosition = Some("left")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"legendPosition\": \"left\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|590|pie_legendPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.legendPosition = Some("right")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"legendPosition\": \"right\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|591|pie_legendPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.legendPosition = Some("center")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"legendPosition\": \"center\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|592|pie_legendPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"legendPosition\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|593|pie_legendPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"legendPosition\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|594|pie_legendPosition|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_pie_highlightSlice() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.pie.highlightSlice = Some("")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"highlightSlice\": \"\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|595|pie_highlightSlice|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"pie\": {\"highlightSlice\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|596|pie_highlightSlice|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_mindmap_useWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.useWidth = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"useWidth\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|597|mindmap_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"useWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|598|mindmap_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_mindmap_useMaxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.useMaxWidth = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"useMaxWidth\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|599|mindmap_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"useMaxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|600|mindmap_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_mindmap_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|601|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"base\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|602|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|603|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"forest\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|604|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"neutral\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|605|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|606|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"neo-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|607|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"redux\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|608|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"redux-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|609|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"redux-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|610|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"redux-dark-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|611|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"null\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|612|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|613|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"theme\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|614|mindmap_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_mindmap_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"look\": \"classic\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|615|mindmap_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"look\": \"handDrawn\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|616|mindmap_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"look\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|617|mindmap_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"look\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|618|mindmap_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"look\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|619|mindmap_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_mindmap_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.layout = Some("test-value")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"layout\": \"test-value\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|620|mindmap_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"layout\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|621|mindmap_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_mindmap_padding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.padding = Some(10.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"padding\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|622|mindmap_padding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"padding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|623|mindmap_padding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_mindmap_maxNodeWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.maxNodeWidth = Some(200.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"maxNodeWidth\": 200}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|624|mindmap_maxNodeWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"maxNodeWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|625|mindmap_maxNodeWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_mindmap_layoutAlgorithm() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.mindmap.layoutAlgorithm = Some("cose-bilkent")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"layoutAlgorithm\": \"cose-bilkent\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|626|mindmap_layoutAlgorithm|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"mindmap\": {\"layoutAlgorithm\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|627|mindmap_layoutAlgorithm|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_useWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.useWidth = Some(1.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"useWidth\": 1}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|628|state_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"useWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|629|state_useWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_useMaxWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.useMaxWidth = Some(true)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"useMaxWidth\": true}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|630|state_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"useMaxWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|631|state_useMaxWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_theme() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("default")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"default\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|632|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("base")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"base\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|633|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|634|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("forest")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"forest\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|635|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("neutral")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"neutral\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|636|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|637|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("neo-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"neo-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|638|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("redux")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"redux\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|639|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("redux-dark")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"redux-dark\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|640|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("redux-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"redux-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|641|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("redux-dark-color")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"redux-dark-color\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|642|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.theme = Some("null")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"null\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|643|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|644|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"theme\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|645|state_theme|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_look() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.look = Some("classic")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"look\": \"classic\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|646|state_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.look = Some("handDrawn")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"look\": \"handDrawn\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|647|state_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.look = Some("neo")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"look\": \"neo\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|648|state_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"look\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|649|state_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"look\": \"__not_registered_enum__\"}}\n---\npie\n\"A\":1")
            println("CFG05|650|state_look|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_layout() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.layout = Some("elk")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"layout\": \"elk\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|651|state_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"layout\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|652|state_layout|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_wrappingWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.wrappingWidth = Some(120.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"wrappingWidth\": 120}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|653|state_wrappingWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"wrappingWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|654|state_wrappingWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_minNodeWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.minNodeWidth = Some(120.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"minNodeWidth\": 120}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|655|state_minNodeWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"minNodeWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|656|state_minNodeWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_titleTopMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.titleTopMargin = Some(25)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"titleTopMargin\": 25}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|657|state_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.titleTopMargin = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"titleTopMargin\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|658|state_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"titleTopMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|659|state_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"titleTopMargin\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|660|state_titleTopMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_arrowMarkerAbsolute() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.arrowMarkerAbsolute = Some(false)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"arrowMarkerAbsolute\": false}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|661|state_arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"arrowMarkerAbsolute\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|662|state_arrowMarkerAbsolute|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_dividerMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.dividerMargin = Some(10.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"dividerMargin\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|663|state_dividerMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"dividerMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|664|state_dividerMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_sizeUnit() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.sizeUnit = Some(5.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"sizeUnit\": 5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|665|state_sizeUnit|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"sizeUnit\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|666|state_sizeUnit|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_padding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.padding = Some(8.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"padding\": 8}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|667|state_padding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"padding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|668|state_padding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_textHeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.textHeight = Some(10.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"textHeight\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|669|state_textHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"textHeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|670|state_textHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_titleShift() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.titleShift = Some(-15.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"titleShift\": -15}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|671|state_titleShift|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"titleShift\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|672|state_titleShift|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_noteMargin() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.noteMargin = Some(10.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"noteMargin\": 10}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|673|state_noteMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"noteMargin\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|674|state_noteMargin|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_nodeSpacing() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.nodeSpacing = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"nodeSpacing\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|675|state_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"nodeSpacing\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|676|state_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"nodeSpacing\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|677|state_nodeSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_rankSpacing() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.rankSpacing = Some(0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"rankSpacing\": 0}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|678|state_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"rankSpacing\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|679|state_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"rankSpacing\": -1}}\n---\npie\n\"A\":1")
            println("CFG05|680|state_rankSpacing|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_forkWidth() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.forkWidth = Some(70.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"forkWidth\": 70}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|681|state_forkWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"forkWidth\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|682|state_forkWidth|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_forkHeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.forkHeight = Some(7.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"forkHeight\": 7}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|683|state_forkHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"forkHeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|684|state_forkHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_miniPadding() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.miniPadding = Some(2.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"miniPadding\": 2}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|685|state_miniPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"miniPadding\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|686|state_miniPadding|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_fontSizeFactor() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.fontSizeFactor = Some(5.02)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"fontSizeFactor\": 5.02}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|687|state_fontSizeFactor|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"fontSizeFactor\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|688|state_fontSizeFactor|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_fontSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.fontSize = Some(24.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"fontSize\": 24}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|689|state_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"fontSize\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|690|state_fontSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_labelHeight() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.labelHeight = Some(16.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"labelHeight\": 16}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|691|state_labelHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"labelHeight\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|692|state_labelHeight|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_edgeLengthFactor() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.edgeLengthFactor = Some("20")
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"edgeLengthFactor\": \"20\"}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|693|state_edgeLengthFactor|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"edgeLengthFactor\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|694|state_edgeLengthFactor|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_compositTitleSize() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.compositTitleSize = Some(35.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"compositTitleSize\": 35}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|695|state_compositTitleSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"compositTitleSize\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|696|state_compositTitleSize|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
    @TestCase
    func field_state_radius() {
        if (true) {
            let host = MermaidConfig(); host.secure = Some([])
            let layer = MermaidConfig()
            layer.state.radius = Some(5.0)
            let expected = mergeMermaidConfig(mergeMermaidConfig(MermaidConfig.defaults(), host), layer)
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"radius\": 5}}\n---\npie\n\"A\":1", options: MermaidParseOptions(config: host))
            println("CFG05|697|state_radius|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.config.fingerprint(), expected.fingerprint())
        }
        if (true) {
            let actual = MermaidSourcePreprocessor().prepare("---\nconfig: {\"state\": {\"radius\": {\"invalid\": true}}}\n---\npie\n\"A\":1")
            println("CFG05|698|state_radius|" + actual.config.fingerprint())
            @Expect(actual.hasErrors(), false)
            @Expect(actual.diagnostics.isEmpty(), false)
        }
    }
}
