'use strict';
const test=require('node:test'),assert=require('node:assert/strict');
const {harness,until,turn}=require('./helpers/extension-host-harness');
test('actual preview waits for language choice before first flush, persists same language, then uses delta events only',async t=>{
  const h=harness();t.after(()=>h.dispose());
  const opening=h.commands.get('markit.preview')();
  await until(()=>h.chooseLanguage);
  assert.equal(h.clients.length,1);assert.equal(h.clients[0].calls.filter(c=>c.method==='document/flush').length,0);
  h.chooseLanguage({label:'en'});await opening;
  await until(()=>h.posted.some(m=>m.type==='transaction'));
  await until(()=>h.host.active.applied);
  assert.equal(h.clients[0].calls.filter(c=>c.method==='workspace/language').length,1);
  assert.equal(h.doc.fullReads,1);
  h.doc.update('Alpha😀',12);
  h.events.change({document:h.doc,contentChanges:[{rangeOffset:0,rangeLength:1,text:'A'}]});
  await until(()=>h.host.active.sourceVersion===2);await until(()=>h.host.active.applied?.sourceVersion===2);
  assert.equal(h.doc.fullReads,1);assert.equal(h.clients.length,1);
  const changes=h.clients[0].calls.filter(c=>c.method==='document/change');
  assert.equal(changes.length,1);assert.equal(changes[0].fields.baseVersion,1);
  assert.equal(h.posted.filter(m=>m.type==='content'||m.type==='preview-batch').length,0);
});
test('spinner remains busy after worker terminal until DOM applied, and source-copy uses a bounded current range',async t=>{
  const h=harness({saved:true});h.holdApplied(true);t.after(()=>h.dispose());
  await h.commands.get('markit.preview')();
  await until(()=>h.posted.some(m=>m.type==='transaction'));
  await until(()=>!h.host.active.flushTicket);
  const last=h.posted.filter(m=>m.type==='status').at(-1);assert.equal(last.busy,true);
  const tx=h.posted.findLast(m=>m.type==='transaction');h.apply(tx);
  await until(()=>h.posted.filter(m=>m.type==='status').at(-1)?.busy===false);
  const identity={view:h.host.view(),sourceVersion:1,renderRevision:tx.begin.targetRenderRevision};
  h.receive({type:'copy',...identity,mode:'source',startUtf16:0,endUtf16:3});
  await until(()=>h.clipboard.length===1);assert.equal(h.clipboard[0],'alp');assert.equal(h.doc.fullReads,1);
  h.receive({type:'copy',...identity,mode:'visible',text:'Rendered 中文😀'});
  await until(()=>h.clipboard.length===2);assert.equal(h.clipboard[1],'Rendered 中文😀');
  h.doc.version=8;
  h.receive({type:'copy',...identity,mode:'source',startUtf16:0,endUtf16:3});
  await turn();assert.equal(h.clipboard.length,2,'stale native source cannot read current editor text');
});
test('trust and background editor changes do not launch a process or prompt for language',async t=>{
  const h=harness({trusted:false});t.after(()=>h.dispose());
  h.events.active({document:h.doc});h.events.change({document:h.doc,contentChanges:[{rangeOffset:0,rangeLength:0,text:'x'}]});
  await turn();assert.equal(h.clients.length,0);assert.equal(h.chooseLanguage,undefined);
  await h.commands.get('markit.preview')();assert.equal(h.clients.length,0);
});
test('stale view interaction never reaches clipboard/editor and hidden changes still ACK',async t=>{
  const h=harness({saved:true});t.after(()=>h.dispose());await h.commands.get('markit.preview')();
  await until(()=>h.host.active.applied);
  const record=h.host.active,old={...h.host.view(),generation:h.host.generation-1};
  h.receive({type:'copy',view:old,sourceVersion:record.sourceVersion,renderRevision:record.applied.renderRevision,mode:'visible',text:'bad'});
  await turn();assert.equal(h.clipboard.length,0);
  h.panel.visible=false;h.events.viewState();h.doc.update('Xalpha😀',9);
  h.events.change({document:h.doc,contentChanges:[{rangeOffset:0,rangeLength:0,text:'X'}]});
  await until(()=>record.sourceVersion===2);assert.equal(h.doc.fullReads,1);
});

test('dirty Summary is supplied once before open and later config events reconstruct input from UTF16 deltas',async t=>{
  const h=harness({saved:true});t.after(()=>h.dispose());
  const path=require('node:path'),folder=path.dirname(h.doc.uri.fsPath);
  let config='{"title":"Docs"}',configReads=0,summaryReads=0;
  const configDoc={uri:{scheme:'file',fsPath:path.join(folder,'markit.json')},languageId:'json',version:1,isDirty:false,
    getText(){configReads++;return config;}};
  const summaryDoc={uri:{scheme:'file',fsPath:path.join(folder,'markit.md')},languageId:'markdown',version:2,isDirty:true,
    getText(){summaryReads++;return '- [Unsaved](page.md)\n';}};
  h.documents.push(configDoc,summaryDoc);
  await h.commands.get('markit.preview')();await until(()=>h.host.active.applied);
  assert.equal(summaryReads,1);
  const files=h.clients[0].calls.find(c=>c.method==='workspace/files');
  assert.equal(files.fields.events[0].text,'- [Unsaved](page.md)\n');
  assert(h.clients[0].calls.indexOf(files)<h.clients[0].calls.findIndex(c=>c.method==='document/open'));
  config='{"title":"New"}';configDoc.version=8;configDoc.isDirty=true;
  h.events.change({document:configDoc,contentChanges:[{rangeOffset:10,rangeLength:4,text:'New'}]});
  await until(()=>h.clients[0].calls.some(c=>c.method==='workspace/config'));
  assert.equal(h.clients[0].calls.findLast(c=>c.method==='workspace/config').fields.content,config);
  config='{"title":"Next"}';configDoc.version=20;
  h.events.change({document:configDoc,contentChanges:[{rangeOffset:10,rangeLength:3,text:'Next'}]});
  await until(()=>h.clients[0].calls.filter(c=>c.method==='workspace/config').length===2);
  assert.equal(h.clients[0].calls.findLast(c=>c.method==='workspace/config').fields.content,config);
  assert.equal(configReads,1,'normal JSON changes do not recapture complete editor text');
  assert.equal(h.doc.fullReads,1);
});
