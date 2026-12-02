package mermaid4cj.tests

import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.MermaidSourcePreprocessor

@Test
@Tag[SequenceForceMenusMetadata]
class SequenceForceMenusMetadataTests {
    @TestCase
    func preservesBoolMetadataDefaultOverlayAndSnapshot() {
        @Expect(MermaidConfig.defaults().sequence.forceMenus, Some(false))
        let lower=MermaidConfig();lower.sequence.forceMenus=Some(true)
        let upper=MermaidConfig();upper.sequence.forceMenus=Some(false)
        lower.overlay(upper)
        @Expect(lower.sequence.forceMenus,Some(false))
        let copy=lower.snapshot();copy.sequence.forceMenus=Some(true)
        @Expect(lower.sequence.forceMenus,Some(false))
        @Expect(copy.fingerprint()!=lower.fingerprint(),true)
        @Expect(copy.semanticIdentity(),lower.semanticIdentity())
        @Expect(copy.geometryIdentity(),lower.geometryIdentity());@Expect(copy.paintIdentity(),lower.paintIdentity())
    }
    @TestCase
    func acceptedSourceBoolKeepsValueOriginAndOriginalSpan() {
        let host=MermaidConfig();host.sequence.forceMenus=Some(true)
        let source="\u{FEFF}---\r\nconfig: {sequence: {forceMenus: false}}\r\n---\r\nsequenceDiagram\r\nA->>B: hi"
        let parsed=MermaidSourcePreprocessor().prepare(source,options:MermaidParseOptions(config:host))
        @Expect(parsed.config.sequence.forceMenus,Some(false));@Expect(parsed.isExplicit("sequence.forceMenus"),true)
        let declaration=parsed.declaration("sequence.forceMenus").getOrThrow()
        @Expect(match(declaration.origin){case MermaidConfigOrigin.Frontmatter=>true;case _=>false},true)
        let span=declaration.span.getOrThrow();@Expect(source[span.startByte..span.endByte],"false")
        @Expect(parsed.hasErrors(),false)
        for(message in parsed.diagnostics){@Expect(message.code=="config.unknown",false)}
    }
    @TestCase
    func invalidSourceTypesRetainLowerBoolAndDoNotInventDeclaration() {
        let host=MermaidConfig();host.sequence.forceMenus=Some(true)
        for(value in ["1","\"false\"","null","[]","{}"]){
            let source="---\nconfig: {sequence: {forceMenus: "+value+"}}\n---\nsequenceDiagram\nA->>B: hi"
            let parsed=MermaidSourcePreprocessor().prepare(source,options:MermaidParseOptions(config:host))
            @Expect(parsed.config.sequence.forceMenus,Some(true));@Expect(parsed.hasErrors(),false)
            @Expect(match(parsed.declaration("sequence.forceMenus").getOrThrow().origin){case MermaidConfigOrigin.Host=>true;case _=>false},true)
            var valueWarning=false
            for(message in parsed.diagnostics){if(message.code=="config.value"){valueWarning=true};@Expect(message.code=="config.unknown",false)}
            @Expect(valueWarning,true)
        }
    }
    @TestCase
    func initWinsFrontmatterAndFreshContextRetainsHostMetadata() {
        let source="---\nconfig: {sequence: {forceMenus: false}}\n---\n%%{init: {'sequence': {'forceMenus': true}}}%%\nsequenceDiagram\nA->>B: hi"
        let parsed=MermaidSourcePreprocessor().prepare(source)
        @Expect(parsed.config.sequence.forceMenus,Some(true))
        @Expect(match(parsed.declaration("sequence.forceMenus").getOrThrow().origin){case MermaidConfigOrigin.Init(_)=>true;case _=>false},true)
        let copy=parsed.config;copy.sequence.forceMenus=Some(false)
        @Expect(parsed.config.sequence.forceMenus,Some(true))
        let host=MermaidConfig();host.sequence.forceMenus=Some(false)
        let plain=MermaidSourcePreprocessor().prepare("sequenceDiagram\nA->>B: hi",options:MermaidParseOptions(config:host))
        @Expect(plain.config.sequence.forceMenus,Some(false));@Expect(plain.isExplicit("sequence.forceMenus"),true)
        @Expect(match(plain.declaration("sequence.forceMenus").getOrThrow().origin){case MermaidConfigOrigin.Host=>true;case _=>false},true)
    }
}
