'use strict';
const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs/promises'),os=require('node:os'),path=require('node:path');
const {SessionHost}=require('../src/session');
const {stage}=require('../media/native-view');
const blank=()=>({nodes:new Map(),parents:new Map(),history:[],version:-1});
function editor(file,text){return {uri:{fsPath:file},version:4,reads:0,getText(){this.reads++;return text;},update(next,version){text=next;this.version=version;}};}
test('actual SessionHost uses one worker, native project choice/language, progressive transactions and cold typed records',
 {skip:!process.env.MARKIT_TEST_BINARY,timeout:120000},async t=>{
  const root=await fs.mkdtemp(path.join(os.tmpdir(),'markit-session-host-'));
  const fence=String.fromCharCode(96).repeat(3);
  const source='# 标题:en{Title}:\r\n\r\n:{alpha😀}:\r\n\r\n'+fence+'text\r\ncold-native-body\r\n'+fence+'\r\n';
  const current=path.join(root,'page.md');
  await fs.writeFile(path.join(root,'markit.json'),JSON.stringify({format:'website',title:'Docs',codeBlock:{enabled:false},i18n:{default:'zh',target:'en'},
    heading:{number:{enabled:false}},summary:[{file:'markit.md',showDrafts:false}]}));
  await fs.writeFile(path.join(root,'markit.md'),'- [Page](page.md)\r\n- [Other](other.md)\r\n');
  await fs.writeFile(current,source);await fs.writeFile(path.join(root,'other.md'),'# Other\r\n\r\nother body\r\n');
  const messages=[],errors=[],states=[],doc=editor(current,source);
  let host,state=blank(),identity;
  host=new SessionHost({roots:[root],executable:process.env.MARKIT_TEST_BINARY,debounceMs:0,postMessage:async message=>{
    messages.push(structuredClone(message));
    if(message.type==='init'){
      const next=JSON.stringify(message.view);
      if(identity!==next){identity=next;state=blank();}
    }
    if(message.type==='transaction'){
      state=stage(state,message.transaction);states.push(state);
      const b=message.begin;
      assert(host.applied({view:message.view,sourceVersion:b.sourceVersion,contextVersion:b.contextVersion,renderEpoch:b.renderEpoch,renderRevision:b.targetRenderRevision}));
    }
    return true;
  }});
  host.on('failure',e=>errors.push(e));host.scheduler.pause();
  t.after(async()=>{await host.dispose();await fs.rm(root,{recursive:true,force:true,maxRetries:3});});
  const record=await host.show(doc);await host.setReady();host.scheduler.pause();
  const pid=host.client.connection.child.pid,openedVersion=record.sourceVersion;
  assert.equal(messages.filter(m=>m.type==='transaction').length,0);
  await host.flush();await host.outgoing;
  assert(messages.filter(m=>m.type==='transaction').length>1,'first page consists of real independent commits');
  assert.equal(record.applied.sourceVersion,openedVersion);
  const cold=[...state.nodes.values()].find(n=>n.type==='text'&&n.text.includes('cold-native-body'));
  assert(cold,'actual native cold text is installed');
  const before=messages.length,at=source.indexOf('alpha')+1,next=source.slice(0,at)+'X'+source.slice(at+1);
  doc.update(next,17);await host.change(doc,[{rangeOffset:at,rangeLength:1,text:'X'}]);host.scheduler.pause();
  assert.equal(record.sourceVersion,openedVersion+1);assert.equal(record.versions.get(record.sourceVersion),17);
  assert.equal(messages.slice(before).filter(m=>m.type==='transaction').length,0,'ACK does not itself render');
  await host.flush();await host.outgoing;
  const changed=messages.slice(before).filter(m=>m.type==='transaction');
  assert(changed.length>0);assert(changed.every(m=>!m.transaction.operations.some(o=>o.op==='initialize')));
  assert(changed.every(m=>!JSON.stringify(m.transaction).includes('cold-native-body')));
  assert.equal(state.nodes.get(cold.nodeId),cold);assert.equal(doc.reads,1);
  await host.language('en');host.scheduler.pause();await host.flush();await host.outgoing;
  const saved=JSON.parse(await fs.readFile(path.join(root,'.config/.markit-current-lang.json'),'utf8'));
  assert(Object.values(saved.projects).some(p=>p.language==='en'));
  const other=editor(path.join(root,'other.md'),'# Other\r\n\r\nother body\r\n');
  await host.show(other);host.scheduler.pause();await host.flush();await host.outgoing;
  await host.show(doc);host.scheduler.pause();await host.flush();await host.outgoing;
  assert.equal(host.active,record);assert.equal(host.active.applied.sourceVersion,record.sourceVersion);
  assert.equal(doc.reads,1,'return to an open document retains its acknowledged source');
  assert.equal(host.client.connection.child.pid,pid);assert.deepEqual(errors,[]);
});
