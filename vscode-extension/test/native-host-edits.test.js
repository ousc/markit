'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs/promises'),os=require('node:os'),path=require('node:path');
const {harness,until}=require('./helpers/extension-host-harness');
test('real extension events keep one worker and ACK every UTF16 change without reading or mirroring complete Markdown',
 {skip:!process.env.MARKIT_TEST_BINARY,timeout:120000},async t=>{
  const root=await fs.mkdtemp(path.join(os.tmpdir(),'markit-editor-worker-')),fence=String.fromCharCode(96).repeat(3);
  const initialText=':{alpha😀}:\r\n\r\n'+fence+'text\r\ncold-extension-body\r\n'+fence+'\r\n';
  await fs.writeFile(path.join(root,'markit.json'),JSON.stringify({format:'website',codeBlock:{enabled:false},i18n:{default:'en',target:'en'},
    heading:{number:{enabled:false}},summary:[{file:'markit.md',showDrafts:false}]}));
  await fs.writeFile(path.join(root,'markit.md'),'- [Page](page.md)\r\n');await fs.writeFile(path.join(root,'page.md'),initialText);
  const h=harness({root,nativeExecutable:process.env.MARKIT_TEST_BINARY,initialText});
  t.after(async()=>{await h.dispose();await fs.rm(root,{recursive:true,force:true,maxRetries:3});});
  const opening=h.commands.get('markit.preview')();
  await until(()=>h.chooseLanguage);h.chooseLanguage({label:'en'});await opening;await until(()=>h.host.active.applied);
  const host=h.host,record=host.active,pid=host.client.connection.child.pid,base=record.sourceVersion;
  await until(()=>[...h.nativeState.nodes.values()].some(n=>n.type==='text'&&n.text.includes('cold-extension-body')));
  const cold=[...h.nativeState.nodes.values()].find(n=>n.type==='text'&&n.text.includes('cold-extension-body'));assert(cold);
  let source=initialText;
  const at=source.indexOf('alpha')+1;
  source=source.slice(0,at)+'中'+source.slice(at+1);h.doc.update(source,10);
  h.events.change({document:h.doc,contentChanges:[{rangeOffset:at,rangeLength:1,text:'中'}]});
  const nextAt=source.indexOf('alpha')<0?source.indexOf('pha'):source.indexOf('alpha')+2;
  source=source.slice(0,nextAt)+'😀'+source.slice(nextAt);h.doc.update(source,21);
  h.events.change({document:h.doc,contentChanges:[{rangeOffset:nextAt,rangeLength:0,text:'😀'}]});
  await until(()=>record.sourceVersion===base+2);await until(()=>record.applied?.sourceVersion===base+2);
  assert.equal(record.versions.get(base+1),10);assert.equal(record.versions.get(base+2),21);
  assert.equal(h.doc.fullReads,1);assert.equal(h.clients.length,1);assert.equal(host.client.connection.child.pid,pid);
  assert.equal(h.nativeState.nodes.get(cold.nodeId),cold);
  const transactions=h.posted.filter(m=>m.type==='transaction'&&m.begin.sourceVersion>base);
  assert(transactions.length>0);assert(transactions.every(m=>!m.transaction.operations.some(o=>o.op==='initialize')));
  assert(transactions.every(m=>!JSON.stringify(m.transaction).includes('cold-extension-body')));
  assert([...h.nativeState.nodes.values()].some(n=>n.type==='text'&&n.text.includes('中😀')));
});
