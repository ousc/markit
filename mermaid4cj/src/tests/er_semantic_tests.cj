package mermaid4cj.tests
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.{ErDiagramParser,MermaidSourcePreprocessor}

private func erCardName(value: ErCardinality): String {return match(value){case ErCardinality.ZeroOrOne=>"ZERO_OR_ONE";case ErCardinality.ExactlyOne=>"ONLY_ONE";case ErCardinality.ZeroOrMore=>"ZERO_OR_MORE";case ErCardinality.OneOrMore=>"ONE_OR_MORE";case ErCardinality.MdParent=>"MD_PARENT"}}
private func erDirectionName(value: ErDirection): String {return match(value){case ErDirection.TB=>"TB";case ErDirection.BT=>"BT";case ErDirection.LR=>"LR";case ErDirection.RL=>"RL"}}
@Test
@Tag[MermaidErSemantics]
class MermaidErSemanticTests {
 @TestCase
 func aliasesAttributesKeysAndCommentsUseOneOrderedModel(){
  @Expect(ErDiagramParser().parse("erDiagram\nA[One]\nA[Two]\nA {\nint first PK,FK\nstring? middleName UK \"comment\"\nList~T~[] values\n}\nA ||--o{ B : owns\n").hasErrors(),true)
  let parsed=ErDiagramParser().parse("erDiagram\nA[\"One\"]\nA[\"Two\"]\nA {\nint first PK,FK\nstring? middleName UK \"comment\"\nList~T~[] values\n}\nA ||--o{ B : owns\n")
  @Expect(parsed.hasErrors(),false)
  @Expect(parsed.diagram.entities.size,2)
  let node=parsed.diagram.entities[0]
  @Expect(node.id,"A");@Expect(node.dbId,"entity-A-0");@Expect(node.alias,"One");@Expect(node.label,"One")
  @Expect(node.attributes.size,3)
  @Expect(node.attributes[0].attributeType,"int");@Expect(node.attributes[0].name,"first");@Expect(node.attributes[0].key,"PK,FK")
  @Expect(node.attributes[1].attributeType,"string?");@Expect(node.attributes[1].comment,"comment")
  @Expect(node.attributes[2].attributeType,"List~T~[]")
  node.alias="Changed";@Expect(node.label,"Changed")
 }
 @TestCase
 func fifthCardinalityAliasesAndIdentificationRemainTyped(){
  let parsed=ErDiagramParser().parse("erDiagram\nA u--o{ B : parent\nB 1-.0+ C : mixed\nC |o..|| A : back\n")
  @Expect(parsed.hasErrors(),false);@Expect(parsed.diagram.relationships.size,3)
  let first=parsed.diagram.relationships[0]
  @Expect(erCardName(first.sourceCardinality),"MD_PARENT");@Expect(erCardName(first.targetCardinality),"ZERO_OR_MORE")
  @Expect(first.entityA,"entity-A-0");@Expect(first.entityB,"entity-B-1");@Expect(first.identifying,true)
  @Expect(parsed.diagram.relationships[1].identifying,false);@Expect(parsed.diagram.relationships[2].identifying,false)
  @Expect(erCardName(parsed.diagram.relationships[2].sourceCardinality),"ZERO_OR_ONE")
 }
 @TestCase
 func groupsRetainPostorderParentsAndActualContainerEndpointIdentity(){
  let parsed=ErDiagramParser().parse("erDiagram\nsubgraph Outer [Outer Group]\nA\nsubgraph Inner [Inner Group]\ndirection RL\nB\nend\nC\nend\nOuter ||--o{ Inner : contains\n")
  @Expect(parsed.hasErrors(),false);let value=parsed.diagram
  @Expect(value.subgraphs.size,2)
  @Expect(value.subgraphs[0].id,"Inner");@Expect(value.subgraphs[0].declarationIndex,1)
  @Expect(value.subgraphs[1].id,"Outer");@Expect(value.subgraphs[1].declarationIndex,0)
  @Expect(erDirectionName(value.subgraphs[0].direction.getOrThrow()),"RL")
  @Expect(value.parentOf("B"),Some("Inner"));@Expect(value.parentOf("Inner"),Some("Outer"))
  @Expect(value.relationships[0].entityA,"Outer");@Expect(value.relationships[0].entityB,"Inner")
  @Expect(value.entities.size,5)
  @Expect(value.isVisibleEntity(value.entities[3]),false)
  @Expect(value.isVisibleEntity(value.entities[4]),false)
 }
 @TestCase
 func classDefinitionsAndAssignmentsKeepActualOrderAndMutableAuthority(){
  @Expect(ErDiagramParser().parse("erDiagram\nclassDef default fill:gray,color:black\nclassDef one fill:red,color:blue\nclassDef one stroke:black\nA:::one,two\nclassDef two fill:green,color:orange\nclass A one\nstyle A fill:purple,stroke-width:3px;\n").hasErrors(),true)
  let parsed=ErDiagramParser().parse("erDiagram\nclassDef default fill:gray,color:black\nclassDef firstStyle fill:red,color:blue\nclassDef firstStyle stroke:black\nA:::firstStyle,secondStyle\nclassDef secondStyle fill:green,color:orange\nclass A firstStyle\nstyle A fill:purple,stroke-width:3px;\n")
  @Expect(parsed.hasErrors(),false);let value=parsed.diagram
  @Expect(value.classes.size,3)
  @Expect(value.classes[1].id,"firstStyle");@Expect(value.classes[1].styles.size,3)
  @Expect(value.classes[1].textStyles.size,1);@Expect(value.classes[1].textStyles[0],"color:blue")
  @Expect(value.entities[0].cssClasses,"default firstStyle secondStyle firstStyle")
  @Expect(value.entities[0].cssStyles[0],"fill:purple")
  value.classes[1].styles[0]="fill:orange"
  @Expect(value.compiledDeclarations(["firstStyle"])[0],"fill:orange")
  value.entities[0].cssClasses="secondStyle"
  @Expect(value.entities[0].cssClasses,"secondStyle")
  @Expect(value.classAssignments.size,2)
 }
 @TestCase
 func bomCrLfMetadataAndLabelSpansReferToOriginalBytes(){
  let source="﻿---\r\ntitle: Front\r\n---\r\n%%{init:{\"er\":{\"fontSize\":19}}}%%\r\nerDiagram\r\naccTitle: Caption😀\r\naccDescr {\r\n  first\r\n    second\r\n}\r\nA ||--o{ B : \"rélation😀\"\r\n"
  let parsed=ErDiagramParser().parse(source)
  @Expect(parsed.hasErrors(),false)
  @Expect(parsed.context.original,source);@Expect(parsed.diagram.entities.size,2)
  @Expect(parsed.context.metadata.title,Some("Front"));@Expect(parsed.context.metadata.accTitle,Some("Caption😀"))
  @Expect(parsed.context.metadata.accDescription,Some("first\nsecond"))
  @Expect(parsed.context.body.contains("accTitle"),true)
  let meta=parsed.context.metadata.accTitleSpan.getOrThrow()
  @Expect(meta.startByte,source.indexOf("accTitle").getOrThrow())
  @Expect(meta.endByte,source.indexOf("\r\naccDescr").getOrThrow())
  let label=parsed.diagram.relationships[0].labelSpan.getOrThrow()
  @Expect(source[label.startByte..label.endByte],"rélation😀")
  @Expect(parsed.context.config.er.fontSize,Some(19))
  let quotedSource="﻿---\r\ntitle: Front\r\nconfig: {er: {nodeSpacing: 77}}\r\n---\r\n%%{init:{\"er\":{\"fontSize\":19}}}%%\r\nerDiagram\r\n\"甲😀\" ||--o{ \"乙😀\" : \"关系😀\"\r\n"
  let quoted=ErDiagramParser().parse(quotedSource)
  @Expect(quoted.hasErrors(),false);@Expect(quoted.diagram.relationships.size,1)
  let edge=quoted.diagram.relationships[0]
  let sourceSpan=edge.sourceSpan.getOrThrow();let targetSpan=edge.targetSpan.getOrThrow()
  let roleSpan=edge.labelSpan.getOrThrow();let specSpan=edge.specificationSpan.getOrThrow()
  let statementSpan=edge.statementSpan.getOrThrow()
  @Expect(quotedSource[sourceSpan.startByte..sourceSpan.endByte],"甲😀")
  @Expect(quotedSource[targetSpan.startByte..targetSpan.endByte],"乙😀")
  @Expect(quotedSource[roleSpan.startByte..roleSpan.endByte],"关系😀")
  @Expect(quotedSource[specSpan.startByte..specSpan.endByte],"||--o{")
  @Expect(quotedSource[statementSpan.startByte..statementSpan.endByte],"\"甲😀\" ||--o{ \"乙😀\" : \"关系😀\"")
 }
 @TestCase
 func invalidAttributeKeepsCompletedPrefixAndTypedOriginalErrorWithoutThrow(){
  let source="erDiagram\nA\nB {\n string\n}\nC\n"
  let parsed=ErDiagramParser().parse(source)
  @Expect(parsed.hasErrors(),true);@Expect(parsed.diagram.entities.size,1);@Expect(parsed.diagram.entities[0].id,"A")
  @Expect(parsed.diagnostics[0].contains("malformed erDiagram attribute"),true)
  let messages=parsed.structuredDiagnostics
  @Expect(messages.size,1);@Expect(messages[0].code,"er.syntax")
  @Expect(source[messages[0].span.startByte..messages[0].span.endByte],"}")
  @Expect(parsed.bodyParsed,true)
  // Original fixed lexer throws before pending style/class/group actions reduce.
  for(lexicalSource in ["erDiagram\nKept\nstyle Kept fill:red!\n",
"erDiagram\nKept\nclassDef pending fill:red@\n",
"erDiagram\nKept\nsubgraph Pending\nstyle Kept fill:red\u{0}\nend\n"
  ]) {
   let failed=ErDiagramParser().parse(lexicalSource)
   @Expect(failed.hasErrors(),true);@Expect(failed.diagram.entities.size,1)
   @Expect(failed.diagram.entities[0].id,"Kept");@Expect(failed.diagram.entities[0].cssStyles.isEmpty(),true)
   @Expect(failed.diagram.classes.isEmpty(),true);@Expect(failed.diagram.subgraphs.isEmpty(),true)
   @Expect(failed.structuredDiagnostics[0].code,"er.lexical")
  }
 }
 @TestCase
 func warningsRemainNonfatalAndPreparationFactSurvivesRebind(){
  let source="%%{init:{\"er\":{\"fontSize\":\"bad\"}}}%%\nerDiagram\nA\n"
  let parsed=ErDiagramParser().parse(source)
  @Expect(parsed.hasErrors(),false);@Expect(parsed.bodyParsed,true)
  @Expect(parsed.structuredDiagnostics.size>0,true)
  let fresh=MermaidSourcePreprocessor().prepare(source)
  let rebound=parsed.rebind(fresh)
  @Expect(rebound.hasErrors(),false);@Expect(rebound.diagram.entities.size,1)
  let skipped=ErParseResult(parsed.diagram,context:Some(fresh),bodyParsed:false)
  @Expect(skipped.rebind(fresh).bodyParsed,false)
  @Expect(ErParseResult(parsed.diagram).bodyParsed,true)
 }
 @TestCase
 func manualConstructorsAndLiveKeysSupportEmptyDirectDbModelFacts(){
  let keys=ArrayList<String>();keys.add("PK");keys.add("FK")
  let attribute=ErAttribute("int","id",keys:Some(keys))
  @Expect(attribute.key,"PK,FK");keys[0]="UK";@Expect(attribute.key,"UK,FK")
  @Expect(ErAttribute("int","id",key:"PK, FK").key,"PK, FK")
  let names=ArrayList<String>();names.add("A")
  let group=ErSubgraph("sub1","",members:names,labelKind:ErLabelKind.Text)
  @Expect(group.title,"");@Expect(group.members[0],"A")
  let entities=ArrayList<ErEntity>();entities.add(ErEntity("A",label:"Old"))
  let groups=ArrayList<ErSubgraph>();groups.add(group)
  let manual=ErDiagram("erDiagram",entities:entities,subgraphs:groups)
  @Expect(manual.entities[0].label,"Old");@Expect(manual.parentOf("A"),Some("sub1"))
  @Expect(manual.entities[0].dbId,"A")
  names[0]="B";@Expect(manual.parentOf("A").isNone(),true);@Expect(manual.parentOf("B"),Some("sub1"))
 }
}
