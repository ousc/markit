package mermaid4cj.tests
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.ClassDiagramParser

@Test
@Tag[Mermaid4cj]
class MermaidClassSemanticTests {
    @TestCase
    func class01301EmptyAndDuplicateDeclarationsPreserveFirstInsertion() {
        let source="classDiagram\nclass A {}\nclass A\nclass B\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.classes.size,2)
        @Expect(parsed.diagram.classes[0].id,"A")
        @Expect(parsed.diagram.classes[0].members.size,0)
        @Expect(parsed.diagram.classes[1].id,"B")
    }
    @TestCase
    func class01302AllAnnotationsAndMembersRetainOrder() {
        let source="classDiagram\nclass A <<interface>> {\n<<service>>\n+x int\n+f() int\n}\n<<abstract>> A\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        let node=parsed.diagram.classes[0]
        @Expect(node.annotations.toArray(),["interface","service","abstract"])
        @Expect(node.annotation.getOrThrow(),"interface")
        @Expect(node.members.size,2)
        @Expect(node.attributes.size,1)
        @Expect(node.methods.size,1)
    }
    @TestCase
    func class01303MemberFieldsAndLiveDisplayMatchActualDb() {
        let source="classDiagram\nclass A {\n+name String$\n#count int*\n~get(List~K, V~ p)$ List~List~T~~\n-f() DateTime*\n}\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        let node=parsed.diagram.classes[0];let method=node.methods[0]
        @Expect(method.id.getOrThrow(),"get")
        @Expect(method.visibility,"~")
        @Expect(method.parameters.getOrThrow(),"List~K, V~ p")
        @Expect(method.returnType.getOrThrow(),"List~List~T~~")
        @Expect(method.classifier,"$")
        @Expect(method.text,"~get(List<K, V> p) : List<List<T>>")
        @Expect(method.displayText,method.text)
        @Expect(method.cssStyle,"text-decoration:underline;")
        @Expect(method.dbText,"\\~get(List&lt;K, V&gt; p) : List&lt;List&lt;T&gt;&gt;")
        @Expect(node.attributes[0].parameters.isNone(),true)
        @Expect(node.attributes[0].returnType.isNone(),true)
    }
    @TestCase
    func class01304IndependentEndpointMarkersAndCardinality() {
        let source="classDiagram\nA \"1\" <|..|> \"many\" B : inherited\nA *--o B : objects\nA ()--() B : both\nA <-- B\nA -- B\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        let relation=parsed.diagram.relations[0]
        @Expect(relation.source,"A")
        @Expect(relation.target,"B")
        @Expect(relation.dbStartMarker,"extension")
        @Expect(relation.dbEndMarker,"extension")
        @Expect(relation.dashed,true)
        @Expect(relation.startCardinality,"1")
        @Expect(relation.endCardinality,"many")
        @Expect(relation.title.getOrThrow(),"inherited")
        @Expect(parsed.diagram.relations[4].title.isNone(),true)
    }
    @TestCase
    func class01305LollipopInterfacesDoNotInventClasses() {
        let source="classDiagram\nService --() Label\nLabel ()-- Consumer\nclass Service\nclass Consumer\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.classes.size,2)
        @Expect(parsed.diagram.interfaces.size,2)
        @Expect(parsed.diagram.interfaces[0].id,"interface0")
        @Expect(parsed.diagram.interfaces[0].label,"Label")
        @Expect(parsed.diagram.interfaces[0].classId,"Service")
        @Expect(parsed.diagram.relations[0].target,"interface0")
        @Expect(parsed.diagram.relations[1].source,"interface1")
    }
    @TestCase
    func class01306QualifiedNamespacePromotionAndNoteMembership() {
        let source="classDiagram\nnamespace A.B {\nclass First\nnote for First \"inside\"\n}\nnamespace A[\"Root\"] {\nclass Second\nnamespace B {\nclass Third\n}\n}\nclass First\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.namespaces.size,2)
        @Expect(parsed.diagram.namespaces[0].id,"A")
        @Expect(parsed.diagram.namespaces[0].label,"Root")
        @Expect(parsed.diagram.namespaces[0].explicit,true)
        @Expect(parsed.diagram.namespaces[1].id,"A.B")
        @Expect(parsed.diagram.namespaces[1].parentId.getOrThrow(),"A")
        @Expect(parsed.diagram.notes[0].namespaceId.getOrThrow(),"A.B")
        @Expect(parsed.diagram.namespaces[1].classIds.toArray(),["First","Third"])
    }
    @TestCase
    func class01307RepeatedClassNamespaceAssociationIsRetained() {
        let source="classDiagram\nnamespace A {\nclass Item\n}\nnamespace B {\nclass Item\n}\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.classes.size,1)
        @Expect(parsed.diagram.classes[0].namespaceId.getOrThrow(),"B")
        @Expect(parsed.diagram.namespaces[0].classIds.toArray(),["Item"])
        @Expect(parsed.diagram.namespaces[1].classIds.toArray(),["Item"])
    }
    @TestCase
    func class01308FixedStyleSubstringAndAccumulation() {
        let source="classDiagram\nclass A:::pinkBold\nclassDef pink fill:red\nclassDef pink color:blue\nclassDef pink stroke:black\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.classes[0].cssClasses,"default pinkBold")
        @Expect(parsed.diagram.classes[0].styles.toArray(),["fill:red","color:blue","stroke:black"])
        @Expect(parsed.diagram.styleDefinitions.size,1)
        @Expect(parsed.diagram.styleDefinitions[0].styles.size,3)
    }
    @TestCase
    func class01309UnknownStyleDoesNotCreateFakeClass() {
        let source="classDiagram\nstyle Missing fill:red\ncssClass \"Missing\" pink\nclassDef pink fill:red\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.classes.size,0)
        @Expect(parsed.diagram.styleDefinitions.size,1)
    }
    @TestCase
    func class01310StaticCallbackArgumentsPreserveRealSplit() {
        let source="classDiagram\nclass A\nclick A call fn(a,\"b,c\",d)\nclick A call fn(a,\"broken,b,c)\nclick A call fn(  )\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        let node=parsed.diagram.classes[0]
        @Expect(node.haveCallback.getOrThrow(),true)
        @Expect(node.callbacks.size,3)
        @Expect(node.callbacks[0].arguments,["a","b,c","d"])
        @Expect(node.callbacks[1].arguments,["a,\"broken","b","c"])
        @Expect(node.callbacks[2].arguments,["A"])
        @Expect(node.callbacks[2].rawArguments.isNone(),true)
    }
    @TestCase
    func class01311NumericInteractionIdRuleMatchesActualDb() {
        let source="classDiagram\nclass 123\nclass classId-123\nlink 123 \"https://example.test\" _blank\ncssClass \"123\" custom\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.classes[0].link.isNone(),true)
        @Expect(parsed.diagram.classes[1].link.getOrThrow(),"https://example.test")
        @Expect(parsed.diagram.classes[1].linkTarget.getOrThrow(),"_blank")
        @Expect(parsed.diagram.classes[1].cssClasses,"default clickable custom")
    }
    @TestCase
    func class01312UnicodeOriginalSpansRemainByteAccurate() {
        let source="classDiagram\nclass `甲😀`[\"项目 &amp; #35;\"]\n`甲😀` : +字段 int\n`甲😀` \"一\" --> \"多\" 乙 : 关联\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.context.original,source)
        @Expect(parsed.diagram.classes[0].id,"甲😀")
        @Expect(parsed.diagram.relations[0].startCardinality,"一")
        @Expect(parsed.diagram.relations[0].endCardinality,"多")
        let member=parsed.diagram.classes[0].members[0];let span=member.sourceSpan.getOrThrow()
        @Expect(source[span.startByte..span.endByte].contains("字段"),true)
        @Expect(member.rawText,"+字段 int")
    }
    @TestCase
    func class01313MemberTokenSpansAreNotWholeClassBlocks() {
        let source="classDiagram\nclass A <<interface>> {\n<<service>>\n+x int\n+f() int\n}\n<<abstract>> A\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        let first=parsed.diagram.classes[0].members[0].sourceSpan.getOrThrow()
        let second=parsed.diagram.classes[0].members[1].sourceSpan.getOrThrow()
        @Expect(source[first.startByte..first.endByte].contains("+x int"),true)
        @Expect(source[first.startByte..first.endByte].contains("+f()"),false)
        @Expect(first.endByte<=second.startByte,true)
    }
    @TestCase
    func class01314RealDbFailureRetainsEarlierClassAndPosition() {
        let source="classDiagram\n<<interface>> Missing\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),true)
        @Expect(parsed.diagram.classes.size,0)
        @Expect(parsed.structuredDiagnostics.size,1)
        @Expect(parsed.structuredDiagnostics[0].code,"class.db.class-missing")
        @Expect(parsed.structuredDiagnostics[0].span.endByte>parsed.structuredDiagnostics[0].span.startByte,true)
        let partialSource="classDiagram\nclass Kept\n<<interface>> Missing\n"
        let partial=ClassDiagramParser().parse(partialSource)
        @Expect(partial.hasErrors(),true)
        @Expect(partial.diagram.classes.size,1)
        @Expect(partial.diagram.classes[0].id,"Kept")
        @Expect(partial.structuredDiagnostics[0].code,"class.db.class-missing")
        let failedSpan=partial.structuredDiagnostics[0].span
        @Expect(partialSource[failedSpan.startByte..failedSpan.endByte],"<<interface>> Missing")
        for(tail in ["class A😀","class A; class B","class A#35;"]){
            let invalid=ClassDiagramParser().parse("classDiagram\nclass Kept\n"+tail+"\n")
            @Expect(invalid.hasErrors(),true)
            @Expect(invalid.diagram.classes.size,1)
            @Expect(invalid.diagram.classes[0].id,"Kept")
            @Expect(invalid.structuredDiagnostics[0].code,"class.lexical")
        }
        for(raw in ["<script>()</script> value","<style>()</style> value"]){
            let failed=ClassDiagramParser().parse("classDiagram\nclass A {\n+earlier int\n"+raw+"\n+later int\n}\n")
            @Expect(failed.hasErrors(),true)
            @Expect(failed.diagram.classes.size,1)
            @Expect(failed.diagram.classes[0].members.size,1)
            @Expect(failed.diagram.classes[0].members[0].id.getOrThrow(),"earlier int")
            @Expect(failed.structuredDiagnostics[0].code,"class.member.invalid")
            let direct=ClassDiagramParser().parse("classDiagram\nclass A\nA : "+raw+"\n")
            @Expect(direct.hasErrors(),false)
            @Expect(direct.diagram.classes[0].members[0].isMethod,false)
            @Expect(direct.diagram.classes[0].members[0].id.getOrThrow(),"value")
        }
    }
    @TestCase
    func class01315FixedDirectionLexerPriorityIsPreserved() {
        let source="classDiagram\nclass A\nnote \"text direction LR ignored suffix\"\n"
        let parsed=ClassDiagramParser().parse(source,options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagram.direction,"LR")
        @Expect(parsed.diagram.notes.size,0)
        @Expect(parsed.diagram.classes.size,1)
    }
    @TestCase
    func class01316LegacyManualConstructorsAndTypedWarningRebind() {
        let member=ClassMember("+manual List~T~$",false)
        @Expect(member.text,"+manual List~T~$")
        @Expect(member.dbText,member.text)
        @Expect(member.id.isNone(),true)
        @Expect(member.sourceSpan.isNone(),true)
        let members=ArrayList<ClassMember>();let annotations=ArrayList<String>()
        let node=ClassDef("Manual",label:"Alias",genericType:Some("T"),members:members,annotations:annotations)
        @Expect(node.attributes.size,0)
        @Expect(node.methods.size,0)
        members.add(ClassMember("field int",false));members.add(ClassMember("f()",true))
        @Expect(node.members.size,2)
        @Expect(node.attributes.size,1)
        @Expect(node.methods.size,1)
        @Expect(node.annotation.isNone(),true)
        annotations.add("interface");annotations.add("service")
        @Expect(node.annotation.getOrThrow(),"interface")
        @Expect(node.dbText,"Alias<T>")
        node.label="Renamed"
        @Expect(node.dbText,"Renamed<T>")
        @Expect(ClassDef("Car",genericType:Some("T")).genericDisplayType,"T")
        @Expect(ClassDef("Car",genericType:Some("T~T~")).genericDisplayType,"T<T>")
        let old=ClassDiagramParser().parse("classDiagram\nclass A",options:MermaidParseOptions(nowMillis:Some(0),timeZone:Some("UTC")))
        let warning=MermaidDiagnostic("class.test.warning","typed body warning",MermaidSourceSpan(13,20),MermaidDiagnosticSeverity.Warning)
        let parsed=ClassParseResult(old.diagram,context:Some(old.context),bodyDiagnostics:[warning])
        @Expect(parsed.hasErrors(),false)
        @Expect(parsed.diagnostics.isEmpty(),true)
        @Expect(parsed.structuredDiagnostics.size,1)
        let rebound=parsed.rebind(old.context)
        @Expect(rebound.structuredDiagnostics.size,1)
        @Expect(rebound.structuredDiagnostics[0].code,"class.test.warning")
    }
}
