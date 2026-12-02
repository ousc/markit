package mermaid4cj.tests
import std.collection.ArrayList
import std.unittest.*
import std.unittest.testmacro.*
import mermaid4cj.core.*
import mermaid4cj.parser.{StateDiagramParser,MermaidSourcePreprocessor}

private func stateTestNode(diagram: StateDiagram,id: String): StateNode {
    for(node in diagram.nodes){if(node.id==id){match(node.identityKind){case StateIdentityKind.Author=>return node;case _=>()}}}
    throw IllegalStateException("Missing author State "+id)
}
private func stateTestDirection(value: StateDirection): String {return match(value){case StateDirection.TB=>"TB";case StateDirection.BT=>"BT";case StateDirection.LR=>"LR";case StateDirection.RL=>"RL"}}
private func stateTestData(view: StateDataView,id: String): StateDataNode {for(node in view.nodes){if(node.id==id){return node}};throw IllegalStateException("Missing data State "+id)}
private func stateTestLabel(value: ?StateDescriptionValue): String {return match(value){case Some(StateDescriptionValue.Text(text))=>text;case Some(StateDescriptionValue.Lines(lines))=>if(lines.isEmpty()){""}else{lines[0]};case _=>""}}
@Test
@Tag[MermaidStateSemantics]
class MermaidStateSemanticTests {
 @TestCase
 func bothHeadersPreserveAuthorRootAndTypedVirtualRoot(){
  for(header in ["stateDiagram","stateDiagram-v2"]){let parsed=StateDiagramParser().parse(header+"\nroot\nroot --> A\n")
   @Expect(parsed.hasErrors(),false);@Expect(parsed.diagram.nodes.size,2)
   @Expect(stateTestNode(parsed.diagram,"root").id,"root")
   @Expect(parsed.diagram.scopes[0].ownerId,None<String>)
   let data=parsed.diagram.data(parsed.context);@Expect(data.nodes.size,2);@Expect(data.edges[0].source,"root")
  }
 }
 @TestCase
 func ordinaryIdsRemainGlobalWhileDeclarationsKeepBothScopes(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nstate First {\nA : First A\n}\nstate Second {\nA : Second A\n}\n")
  @Expect(parsed.hasErrors(),false);let node=stateTestNode(parsed.diagram,"A");let facts=node.facts.getOrThrow()
  @Expect(facts.declarations.size,2);@Expect(facts.declarations[0].scope.ownerId,Some("First"));@Expect(facts.declarations[1].scope.ownerId,Some("Second"))
  @Expect(node.parentId,Some("Second"));@Expect(stateTestData(parsed.diagram.data(parsed.context),"A").parentId,Some("Second"))
 }
 @TestCase
 func pseudostatesSeparateScopesAndReuseWithinOneScope(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\n[*] --> A\n[*] --> B\nstate Foo {\n[*] --> A\nA --> [*]\n}\nstate Foo {\n[*] --> B\n}\n")
  @Expect(parsed.hasErrors(),false);let data=parsed.diagram.data(parsed.context)
  @Expect(data.edges.size,5);@Expect(data.edges[0].source,data.edges[1].source)
  @Expect(data.edges[0].source!=data.edges[2].source,true);@Expect(data.edges[2].source!=data.edges[4].source,true)
  @Expect(data.edges[2].source!=data.edges[3].target,true)
  for(source in ["stateDiagram-v2\n[*] --> A\nnote right of [*]: Start note\n",
    "stateDiagram-v2\nstate \"Alias star\" as [*]\n[*] --> A\n",
    "stateDiagram-v2\nstate [*]\n[*] --> A\n"]){
    let special=StateDiagramParser().parse(source);@Expect(special.hasErrors(),false)
    @Expect(special.diagram.nodes.size,2)
    @Expect(match(special.diagram.nodes[0].identityKind){case StateIdentityKind.Start(scope)=>scope==0;case _=>false},true)
    var literal=false;for(node in special.diagram.nodes){if(node.id=="[*]"){literal=true}}
    @Expect(literal,false)
  }
  let onlyNote=StateDiagramParser().parse("stateDiagram-v2\nnote right of [*]: Start note\n")
  @Expect(onlyNote.hasErrors(),false);@Expect(onlyNote.diagram.nodes.size,1)
  @Expect(match(onlyNote.diagram.nodes[0].identityKind){case StateIdentityKind.Start(scope)=>scope==0;case _=>false},true)
  @Expect(match(onlyNote.diagram.nodes[0].kind){case StateNodeKind.Start=>true;case _=>false},true)
  // Fixed dataFetcher overrides the start shape with undefined note-only type.
  // Keep this raw producer view; Task24 uses the typed identity for actual drawing.
  @Expect(stateTestData(onlyNote.diagram.data(onlyNote.context),"root_start").shape.isNone(),true)
  let clicked=StateDiagramParser().parse("stateDiagram-v2\n[*] --> A\nclick [*] \"https://example.com\" \"Start\"\n")
  @Expect(clicked.hasErrors(),false);@Expect(clicked.diagram.nodes.size,2)
  let target=match(clicked.diagram.clicks[0].target){case StateClickTarget.Declaration(value)=>value;case _=>throw IllegalStateException("Expected parsed target declaration")}
  @Expect(target.id,"[*]");@Expect(target.start.isNone(),true)
  @Expect(match(target.identityKind){case StateIdentityKind.Start(scope)=>scope==0;case _=>false},true)
  @Expect(StateIdentityView(clicked.diagram).find(target.id,target.identityKind).isSome(),true)
 }
 @TestCase
 func lateAuthorCollisionKeepsTypedParsedEndpointsAndManualAuthorEndpoints(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\n[*] --> A\nA --> [*]\n")
  @Expect(parsed.hasErrors(),false)
  let synthetic=parsed.diagram.nodes[0];@Expect(synthetic.id,"root_start")
  parsed.diagram.nodes.add(StateNode("root_start",label:"Late author"))
  parsed.diagram.transitions.add(StateTransition("root_start","A",label:"manual author"))
  let data=parsed.diagram.data(parsed.context)
  @Expect(data.nodes.size,4);@Expect(data.edges.size,3)
  @Expect(data.edges[0].source!=data.edges[2].source,true);@Expect(data.edges[2].source,"root_start")
  @Expect(stateTestLabel(stateTestData(data,"root_start").label),"Late author")
  @Expect(synthetic.id,"root_start");@Expect(refEq(data.nodes[0].sourceNode.getOrThrow(),synthetic),true)
  let drawing=stateLegacyDrawingDiagram(parsed.diagram)
  @Expect(drawing.diagram.nodes.size,4);@Expect(drawing.diagram.transitions.size,3)
  @Expect(drawing.diagram.transitions[0].source!=drawing.diagram.transitions[2].source,true)
  @Expect(drawing.authorId(drawing.diagram.transitions[0].source),None<String>)
  @Expect(drawing.authorId(drawing.diagram.transitions[2].source),Some("root_start"))
  @Expect(drawing.diagram.transitions[0].source.startsWith("state-node-"),true)
 }
 @TestCase
 func regionAndNoteAuxiliaryNamesNeverOverwriteAuthors(){
  let regions=StateDiagramParser().parse("stateDiagram-v2\nstate \"Author tail\" as state-region-1\nstate \"Author separator\" as divider-id-1\nstate Foo {\nA\n--\nB\n}\n")
  @Expect(regions.hasErrors(),false);let rd=regions.diagram.data(regions.context)
  @Expect(stateTestLabel(stateTestData(rd,"state-region-1").label),"Author tail")
  @Expect(stateTestLabel(stateTestData(rd,"divider-id-1").label),"Author separator")
  let notes=StateDiagramParser().parse("stateDiagram-v2\nstate \"Author note\" as A----note-0\nstate \"Author group\" as A----parent\nA\nnote right of A: Body\n")
  @Expect(notes.hasErrors(),false);let nd=notes.diagram.data(notes.context)
  @Expect(stateTestLabel(stateTestData(nd,"A----note-0").label),"Author note")
  @Expect(stateTestLabel(stateTestData(nd,"A----parent").label),"Author group")
  @Expect(nd.nodes.size,5);@Expect(nd.edges.size,1)
 }
 @TestCase
 func forkJoinChoiceAndConcurrentRegionsKeepTypedKinds(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nstate F <<fork>>\nstate J <<join>>\nstate C <<choice>>\nstate Group {\nA\n--\nB\n}\nF --> C\nC --> J\n")
  @Expect(parsed.hasErrors(),false)
  @Expect(match(stateTestNode(parsed.diagram,"F").kind){case StateNodeKind.Fork=>true;case _=>false},true)
  @Expect(match(stateTestNode(parsed.diagram,"J").kind){case StateNodeKind.Join=>true;case _=>false},true)
  @Expect(match(stateTestNode(parsed.diagram,"C").kind){case StateNodeKind.Choice=>true;case _=>false},true)
  var regions:Int64=0;for(node in parsed.diagram.nodes){match(node.identityKind){case StateIdentityKind.ConcurrentRegion(_,_)=>regions++;case _=>()}}
  @Expect(regions,2)
 }
 @TestCase
 func descriptionArrayAndLiveMutationHaveOneAuthorityAndHonestOrigins(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nstate \"Title\" as A: extra\n")
  @Expect(parsed.hasErrors(),false);let node=stateTestNode(parsed.diagram,"A");let declaration=node.facts.getOrThrow().declarations[0]
  let lines=match(declaration.description){case Some(StateDescriptionValue.Lines(value))=>value;case _=>throw IllegalStateException("Expected alias descriptions")}
  @Expect(lines.size,2);@Expect(declaration.descriptionSpans.size,2);@Expect(node.label,"Title")
  lines[0]="Changed";@Expect(node.label,"Changed");@Expect(declaration.descriptionSpan.isNone(),true)
  @Expect(declaration.descriptionSpans.size,0);@Expect(declaration.statementSpan.isNone(),true)
  @Expect(stateTestLabel(stateTestData(parsed.diagram.data(parsed.context),"A").label),"Changed")
 }
 @TestCase
 func defaultDeclarationIdentityPreservesCaseAndStandaloneClassesWork(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nclassDef DEFAULT fill:red\nclassDef Foo fill:blue\nclassDef foo stroke:green\nA:::Foo\nclass A foo\n")
  @Expect(parsed.hasErrors(),false);@Expect(parsed.diagram.classes.size,3)
  @Expect(parsed.diagram.classes[0].id,"DEFAULT");@Expect(parsed.diagram.classes[0].isDefault,true)
  @Expect(parsed.diagram.classes[1].id,"Foo");@Expect(parsed.diagram.classes[2].id,"foo")
  let facts=stateTestNode(parsed.diagram,"A").facts.getOrThrow()
  @Expect(facts.classes[0],"Foo");@Expect(facts.classes[1],"foo")
  facts.classes.clear();facts.classes.add("foo")
  let data=stateTestData(parsed.diagram.data(parsed.context),"A")
  @Expect(data.cssClasses.startsWith("foo "),true)
  @Expect(data.cssCompiledStyles.size,1);@Expect(data.cssCompiledStyles[0],"stroke:green")
 }
 @TestCase
 func stylesUseCurrentCanonicalArraysAndInvalidateChangedSourceOrigins(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nclassDef x fill:red,color:blue\nA:::x\nstyle A fill:green,stroke:black;\n")
  @Expect(parsed.hasErrors(),false);let node=stateTestNode(parsed.diagram,"A");let facts=node.facts.getOrThrow()
  @Expect(facts.styles[0],"fill:green");@Expect(parsed.diagram.classes[0].textStyles[0],"fill:blue")
  parsed.diagram.classes[0].styles[0]="fill:orange";facts.styles.clear();facts.styles.add("fill:purple")
  @Expect(parsed.diagram.classes[0].sourceSpan.isNone(),true)
  let data=stateTestData(parsed.diagram.data(parsed.context),"A")
  @Expect(data.cssStyles[0],"fill:purple");@Expect(data.cssCompiledStyles[0],"fill:orange")
  let history=parsed.diagram.styleDeclarations[0];@Expect(history.sourceSpan.isSome(),true)
  history.declarations[0]="fill:pink";@Expect(history.sourceSpan.isNone(),true)
  @Expect(stateTestData(parsed.diagram.data(parsed.context),"A").cssStyles[0],"fill:purple")
 }
 @TestCase
 func notesKeepFirstCharacterEmojiAndMutationClearsOnlyItsOrigin(){
  for(separator in [":",": "]){let parsed=StateDiagramParser().parse("stateDiagram-v2\nA\nnote right of A"+separator+"😀x\n")
   @Expect(parsed.hasErrors(),false);let note=stateTestNode(parsed.diagram,"A").facts.getOrThrow().declarations[1].note.getOrThrow()
   @Expect(note.text,"😀x");@Expect(note.textSpan.isSome(),true)
   note.text="Changed";@Expect(note.textSpan.isNone(),true);@Expect(note.sourceSpan.isNone(),true)
   let data=parsed.diagram.data(parsed.context);var found=false
   for(node in data.nodes){if(node.sourceNote.isSome()){if(match(node.shape){case Some(StateDataShape.Note)=>true;case _=>false}){found=true;@Expect(stateTestLabel(node.label),"Changed")}}}
   @Expect(found,true)
  }
 }
 @TestCase
 func clickTargetsKeepDeclarationIdentityRawQuotesAndLiveDerivedUrl(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nA\nclick A \"https://example.com/path\" \"Tip 😀\"\nclick A href \"https://example.org/next\"\n")
  @Expect(parsed.hasErrors(),false);@Expect(parsed.diagram.clicks.size,2)
  let first=parsed.diagram.clicks[0];@Expect(first.rawUrl,"\"https://example.com/path\"");@Expect(first.url,"https://example.com/path")
  @Expect(first.rawTooltip,"\"Tip 😀\"");@Expect(first.tooltip,"Tip 😀")
  @Expect(match(first.target){case StateClickTarget.Declaration(_)=>true;case _=>false},true)
  first.rawUrl="\"https://changed.example\"";@Expect(first.url,"https://changed.example");@Expect(first.urlSpan.isNone(),true);@Expect(first.sourceSpan.isNone(),true)
  @Expect(first.tooltipSpan.isSome(),true)
  let manual=StateClick(StateClickTarget.ManualId("A"),"https://manual.example","",parsed.diagram.scopes[0],99)
  parsed.diagram.clicks.add(manual);@Expect(manual.id,"A")
 }
 @TestCase
 func firstRootDirectionAndLastLayoutDirectionsRemainDistinct(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\ndirection LR\ndirection RL\nstate Group {\ndirection BT\ndirection LR\nA\n}\n")
  @Expect(parsed.hasErrors(),false);@Expect(stateTestDirection(parsed.diagram.direction),"LR")
  @Expect(stateTestDirection(parsed.diagram.data(parsed.context).direction),"RL")
  @Expect(stateTestDirection(stateTestData(parsed.diagram.data(parsed.context),"Group").direction.getOrThrow()),"LR")
 }
 @TestCase
 func floatingHideAndScaleKeepIntentWithoutInventedOrdinaryNodes(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nhide empty description\nscale 350 width\nA --> B\nnote \"Floating text\" as N1\n")
  @Expect(parsed.hasErrors(),false);@Expect(parsed.diagram.nodes.size,2);@Expect(parsed.diagram.transitions.size,1)
  @Expect(parsed.diagram.floatingNotes.size,1);@Expect(parsed.diagram.floatingNotes[0].id,"N1");@Expect(parsed.diagram.floatingNotes[0].text,"Floating text")
  @Expect(parsed.context.config.state.useWidth,Some(350.0));@Expect(match(parsed.context.declaration("state.useWidth").getOrThrow().origin){case MermaidConfigOrigin.Body=>true;case _=>false},true)
  let source=parsed.diagram.floatingNotes[0];source.text="Changed";@Expect(source.textSpan.isNone(),true)
  let host=MermaidConfig();host.state.useWidth=Some(640.0)
  let fresh=MermaidSourcePreprocessor().prepare(parsed.context.original,options:MermaidParseOptions(config:host))
  let rebound=parsed.rebind(fresh);@Expect(rebound.context.config.state.useWidth,Some(640.0))
 }
 @TestCase
 func bareStateRetainsWholeTokenAndDoesNotCreateSecondDirective(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nstate Unused\n")
  @Expect(parsed.hasErrors(),false);@Expect(parsed.diagram.nodes.size,1);@Expect(parsed.diagram.sourceDirectives.size,0)
  let node=stateTestNode(parsed.diagram,"Unused");let declaration=node.facts.getOrThrow().declarations[0]
  @Expect(match(declaration.role){case StateDeclarationRole.BareState=>true;case _=>false},true)
  @Expect(parsed.context.original[declaration.idSpan.getOrThrow().startByte..declaration.idSpan.getOrThrow().endByte],"Unused")
 }
 @TestCase
 func lexicalFailureStopsBeforeRootMaterializationAndKeepsTypedError(){
  for(source in ["stateDiagram-v2\nA --> Kept\nclassDef 😀 fill:red\n","stateDiagram-v2\nA --> Kept\nstate invalid multiple words {\nA\n}\n"]){
   let parsed=StateDiagramParser().parse(source);@Expect(parsed.hasErrors(),true);@Expect(parsed.diagram.nodes.size,0)
   var error=false;for(value in parsed.structuredDiagnostics){if(match(value.severity){case MermaidDiagnosticSeverity.Error=>true;case _=>false}){error=true;@Expect(value.span.startByte>=0,true);@Expect(value.span.endByte<=source.size,true)}}
   @Expect(error,true)
  }
 }
 @TestCase
 func multipleGroupDescriptionsKeepObservablePartialAndPreciseErrorOrigin(){
  let source="stateDiagram-v2\nstate Group {\nA\n}\nGroup: title\nGroup: second\n"
  let parsed=StateDiagramParser().parse(source);@Expect(parsed.hasErrors(),true)
  @Expect(parsed.diagram.nodes.size,2);let data=parsed.diagram.data(parsed.context)
  @Expect(data.nodes.size,2);@Expect(data.diagnostics.size,1)
  let span=data.diagnostics[0].span;@Expect(source[span.startByte..span.endByte],"second")
  @Expect(stateTestData(data,"Group").descriptionOrigins.size,1)
  let group=stateTestNode(parsed.diagram,"Group").facts.getOrThrow()
  group.declarations[1].description=Some(StateDescriptionValue.Text("Changed first"))
  group.declarations[2].description=Some(StateDescriptionValue.Text("Changed second"))
  let changed=parsed.diagram.data(parsed.context)
  @Expect(changed.diagnostics.size,0);@Expect(changed.unpositionedDiagnostics.size,1)
  @Expect(changed.unpositionedDiagnostics[0][1],"state.group.description")
  @Expect(match(changed.unpositionedDiagnostics[0][0]){case MermaidDiagnosticSeverity.Error=>true;case _=>false},true)
 }
 @TestCase
 func deletingCanonicalNodeNeverReplaysHistoricalDeclarations(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nA --> B\n")
  @Expect(parsed.hasErrors(),false);parsed.diagram.nodes.remove(at:1)
  let data=parsed.diagram.data(parsed.context);@Expect(data.nodes.size,1);@Expect(data.nodes[0].id,"A")
  @Expect(data.edges.size,0);@Expect(data.diagnostics[0].code,"state.edge.endpoint")
  parsed.diagram.transitions.add(StateTransition("A","Missing"))
  let manualMissing=parsed.diagram.data(parsed.context)
  @Expect(manualMissing.unpositionedDiagnostics.size,1)
  @Expect(manualMissing.unpositionedDiagnostics[0][1],"state.edge.endpoint")
  @Expect(match(manualMissing.unpositionedDiagnostics[0][0]){case MermaidDiagnosticSeverity.Warning=>true;case _=>false},true)
  // The existing positioned parsed-edge error keeps its own true source span;
  // the new manual edge has no fabricated byte-zero structured diagnostic.
  @Expect(manualMissing.diagnostics.size,1)
  parsed.diagram.nodes.add(StateNode("C",label:"Manual"));parsed.diagram.transitions.clear();parsed.diagram.transitions.add(StateTransition("A","C"))
  let next=parsed.diagram.data(parsed.context);@Expect(next.nodes.size,2);@Expect(next.edges[0].target,"C")
 }
 @TestCase
 func bomCrLfMetadataCommentsAndSpansUseOriginalUtf8Bytes(){
  let source="\u{FEFF}---\r\ntitle: Front\r\n---\r\n%%{init:{\"state\":{\"padding\":19}}}%%\r\nstateDiagram-v2\r\naccTitle\r\n: Caption😀\r\naccDescr {\r\n first\r\n%% removed\r\n last\r\n}\r\n甲 --> 乙: 文本😀\r\n"
  let parsed=StateDiagramParser().parse(source);@Expect(parsed.hasErrors(),false)
  @Expect(parsed.context.original,source);@Expect(parsed.context.metadata.title,Some("Front"));@Expect(parsed.context.metadata.accTitle,Some("Caption😀"))
  @Expect(parsed.context.metadata.accDescription,Some("first\nlast"));@Expect(parsed.context.body.contains("%% removed"),false)
  @Expect(parsed.context.config.state.padding,Some(19.0));let edge=parsed.diagram.transitions[0]
  let first=edge.sourceSpan.getOrThrow();let second=edge.targetSpan.getOrThrow();let label=edge.labelSpan.getOrThrow()
  @Expect(source[first.startByte..first.endByte],"甲");@Expect(source[second.startByte..second.endByte],"乙");@Expect(source[label.startByte..label.endByte],"文本😀")
 }
 @TestCase
 func safeDrawingIdsDoNotReplaceCanonicalAuthorIdsOrParents(){
  let parsed=StateDiagramParser().parse("stateDiagram-v2\nstate Foo {\n[*] --> A\n}\nroot_start\n")
  @Expect(parsed.hasErrors(),false);let drawing=stateLegacyDrawingDiagram(parsed.diagram)
  var childFound=false
  for(node in drawing.diagram.nodes){if(drawing.authorId(node.id)==Some("A")){childFound=true;@Expect(node.parentId.isSome(),true);@Expect(drawing.authorId(node.parentId.getOrThrow()),Some("Foo"))}}
  @Expect(childFound,true);@Expect(stateTestNode(parsed.diagram,"A").parentId,Some("Foo"));@Expect(stateTestNode(parsed.diagram,"root_start").id,"root_start")
 }
 @TestCase
 func manualConstructorsAndEmptyFactsRemainVisibleAndMutable(){
  let nodes=ArrayList<StateNode>();nodes.add(StateNode("A",label:"Old label"));nodes.add(StateNode("B",facts:Some(StateNodeFacts())))
  let edges=ArrayList<StateTransition>();edges.add(StateTransition("A","B",label:"Old edge"))
  let diagram=StateDiagram("manual",nodes:nodes,transitions:edges);let parsed=StateParseResult(diagram)
  let data=diagram.data(parsed.context);@Expect(data.nodes.size,2);@Expect(data.edges.size,1)
  @Expect(stateTestLabel(data.nodes[0].label),"Old label");@Expect(data.nodes[1].id,"B")
 }
}
