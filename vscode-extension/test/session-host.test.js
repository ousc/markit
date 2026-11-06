'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const { EventEmitter } = require('node:events');
const { SessionHost } = require('../src/session');
const tick = () => new Promise(resolve => setImmediate(resolve));
const deferred = () => { let resolve, reject; const promise = new Promise((a,b) => { resolve=a; reject=b; }); return { promise, resolve, reject }; };
class Client extends EventEmitter {
  constructor({ openVersion = 0 } = {}) { super(); this.calls=[]; this.records=new Map(); this.id=0; this.openVersion=openVersion; this.epoch='worker-1'; }
  async start() { return { workerEpoch:this.epoch, code:'OK' }; }
  request(method, fields) {
    const id='r'+(++this.id); this.calls.push({id,method,fields});
    const completion=Promise.resolve().then(async () => {
      if (this.handle) { const value = await this.handle(method, fields, id); if(value) return value; }
      if(method==='workspace/open') return {code:'OK',result:{workspaceId:'workspace-1',projects:[{projectId:'project-1',title:'Docs',workspaceRoot:process.cwd(),languages:['en','zh']}]}};
      if(method==='document/open') {
        const n=this.records.size+1, r={sourceVersion:this.openVersion,parseVersion:this.openVersion,contextVersion:0,
          result:{sessionId:'s'+n,documentId:'d'+n,projectId:fields.projectId||'project-1',language:'en',hasSavedLanguage:true}};
        this.records.set(fields.uri,r); return {code:'OK',...r};
      }
      const r=this.records.get(fields.uri);
      if(method==='document/change') { assert.equal(fields.baseVersion,r.sourceVersion); r.sourceVersion++; r.contextVersion++; return {code:'OK',...r,result:{sourceDamage:[]}}; }
      if(method==='document/flush'||method==='resync') return {code:'COMMITTED',...r};
      if(method==='workspace/language') return {code:'OK',result:{language:fields.language,invalidatedDocuments:['d1']}};
      if(method==='workspace/files'||method==='workspace/config') return {code:'OK',result:{invalidatedDocuments:[]}};
      if(method==='cancel') return {code:'CANCELLED'};
      if(method==='document/close') this.records.delete(fields.uri);
      return {code:'OK'};
    });
    return {id,completion};
  }
  async dispose() { this.closed=true; }
}
function document(name='a.md', text='alpha😀') {
  return {uri:{fsPath:require('node:path').resolve(name)},version:4,reads:0,
    getText() { this.reads++; return text; }, setText(value) { text=value; }};
}
async function fixture(options={}) {
  const client=options.client||new Client(options), posted=[], failures=[];
  const host=new SessionHost({roots:[process.cwd()],client,postMessage:async message=>{posted.push(message);return true;},debounceMs:0});
  host.on('failure',e=>failures.push(e)); host.scheduler.pause();
  const doc=document(),record=await host.show(doc); await host.setReady(); host.scheduler.pause();
  return {client,host,doc,record,posted,failures};
}
function transaction(host,record,{base=-1,target=0,source=record.sourceVersion,context=0,initialize=base===-1,requestId='flush',renderEpoch=0}={}) {
  return {begin:{workerEpoch:host.workerEpoch,workspaceId:host.workspaceId,sessionId:record.sessionId,documentId:record.documentId,
    requestId,sourceVersion:source,parseVersion:source,contextVersion:context,renderEpoch,baseRenderRevision:base,targetRenderRevision:target},
    transaction:{operations:[{op:initialize?'initialize':'textSplice'}]},commit:{phase:'commit'}};
}
function ack(host,tx) {
  const b=tx.begin;
  return host.applied({view:host.view(),sourceVersion:b.sourceVersion,contextVersion:b.contextVersion,renderEpoch:b.renderEpoch,renderRevision:b.targetRenderRevision});
}
test('source ACK FIFO maps jumping editor versions to authoritative open version; flush alone coalesces',async t=>{
  const f=await fixture({openVersion:1}); t.after(()=>f.host.dispose());
  assert.equal(f.record.sourceVersion,1); assert.equal(f.record.versions.get(1),4);
  const gate=deferred(); let changes=0;
  f.client.handle=async(method)=>{ if(method==='document/change' && changes++===0) await gate.promise; };
  f.doc.version=9;
  const first=f.host.change(f.doc,[{rangeOffset:0,rangeLength:1,text:'中'}]);
  f.doc.version=13;
  const second=f.host.change(f.doc,[{rangeOffset:2,rangeLength:0,text:'😀'}]);
  await tick(); assert.equal(f.client.calls.filter(x=>x.method==='document/change').length,1);
  gate.resolve(); await Promise.all([first,second]);
  assert.deepEqual(f.client.calls.filter(x=>x.method==='document/change').map(x=>[x.fields.baseVersion,x.fields.newVersion]),[[1,2],[2,3]]);
  assert.equal(f.record.versions.get(2),9); assert.equal(f.record.versions.get(3),13);
  assert.equal(f.doc.reads,1,'normal changes never read whole editor source');
  assert.equal(f.host.scheduler.pending.size,1,'flush only has a trailing marker, not a source batch');
});
test('same-old-source multiedits are sorted without losing any accepted change',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose()); f.doc.version=20;
  await f.host.change(f.doc,[{rangeOffset:5,rangeLength:0,text:'X'},{rangeOffset:0,rangeLength:1,text:'日'}]);
  assert.deepEqual(f.client.calls.at(-1).fields.edits,[{startUtf16:0,endUtf16:1,text:'日'},{startUtf16:5,endUtf16:5,text:'X'}]);
  assert.throws(()=>f.host.change({...f.doc,version:21},[{rangeOffset:1,rangeLength:3,text:''},{rangeOffset:2,rangeLength:1,text:''}]),/Invalid editor/);
});
test('edits during first publication wait for its render base', async t => {
  const f = await fixture(); t.after(() => f.host.dispose());
  const finish = deferred();
  let first;
  f.client.handle = async (method, fields, requestId) => {
    if (method !== 'document/flush') return;
    first = transaction(f.host, f.record, { requestId });
    f.client.emit('transaction', first);
    return finish.promise;
  };
  const flushing = f.host.flush();
  await tick();
  assert(ack(f.host, first));
  f.doc.version++;
  const change = f.host.change(f.doc, [{ rangeOffset: 0, rangeLength: 1, text: 'A' }]);
  await tick();
  assert(!f.client.calls.some(call => call.method === 'document/change'));
  const last = transaction(f.host, f.record, { base: 0, target: 1, requestId: first.begin.requestId });
  f.client.emit('transaction', last);
  finish.resolve({ code: 'COMMITTED', sourceVersion: 0, result: { renderRevision: 1 } });
  await Promise.all([flushing, change]);
  await f.host.outgoing;
  assert(ack(f.host, last));
  assert.equal(f.record.sourceVersion, 1);
});
test('ahead source ACK does not discard legal older server commits; applied remains DOM-owned',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());
  const initial=transaction(f.host,f.record);f.client.emit('transaction',initial);await tick();
  assert.equal(f.record.receivedRevision,0); assert.equal(f.record.applied,undefined);
  assert(ack(f.host,initial));
  f.doc.version=7;await f.host.change(f.doc,[{rangeOffset:0,rangeLength:1,text:'A'}]);
  f.doc.version=8;await f.host.change(f.doc,[{rangeOffset:1,rangeLength:1,text:'B'}]);
  const old=transaction(f.host,f.record,{base:0,target:1,source:1,context:1,initialize:false});
  const latest=transaction(f.host,f.record,{base:1,target:2,source:2,context:2,initialize:false});
  f.client.emit('transaction',old);f.client.emit('transaction',latest);await tick();
  assert.equal(f.record.receivedRevision,2);assert.equal(f.record.applied.renderRevision,0);
  assert.equal(f.posted.filter(x=>x.type==='transaction').length,3);
  assert(ack(f.host,old));assert.equal(f.host.interaction({view:f.host.view(),sourceVersion:1,renderRevision:1}),undefined);
  assert(ack(f.host,latest));assert.equal(f.host.interaction({view:f.host.view(),sourceVersion:2,renderRevision:2}),f.record);
  assert.equal(ack(f.host,old),false,'late applied acknowledgement cannot regress cursor');
});
test('switching view isolates legal background commits; return uses explicit last-applied resync',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());
  const initial=transaction(f.host,f.record);f.client.emit('transaction',initial);await tick();ack(f.host,initial);
  const oldView=f.host.view(),b=document('b.md');await f.host.show(b);const other=f.host.active;
  const background=transaction(f.host,f.record,{base:0,target:1,initialize:false});
  f.client.emit('transaction',background);await tick();
  assert.equal(f.record.receivedRevision,1);assert.equal(f.host.active,other);
  assert.equal(f.posted.filter(x=>x.type==='transaction').length,1);
  assert.equal(f.host.interaction({view:oldView,sourceVersion:0,renderRevision:0}),undefined);
  await f.host.show(f.doc);assert(f.record.needsResync);await f.host.flush(f.record.key);
  const request=f.client.calls.findLast(x=>x.method==='resync');assert.equal(request.fields.lastRenderRevision,-1);
});
test('received chain gaps request resync without claiming DOM application',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());
  f.client.emit('transaction',transaction(f.host,f.record,{base:7,target:8,initialize:false}));
  await tick();assert.equal(f.record.receivedRevision,8);assert.equal(f.record.applied,undefined);assert(f.record.needsResync);
  assert.equal(f.posted.filter(x=>x.type==='transaction').length,0);
});
test('native E_BACKPRESSURE retries the unchanged batch; local accepted-write semantics are transport-owned',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());let count=0;
  f.client.handle=async(method)=>method==='document/change'&&count++===0?{code:'E_BACKPRESSURE'}:undefined;
  f.doc.version=5;await f.host.change(f.doc,[{rangeOffset:0,rangeLength:1,text:'a'}]);
  const requests=f.client.calls.filter(x=>x.method==='document/change');
  assert.equal(requests.length,2);assert.deepEqual(requests[0].fields,requests[1].fields);
  assert.equal(f.record.sourceVersion,1);assert.equal(f.doc.reads,1);
});
test('hidden view accepts edits without rendering and resumes with pending flush',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());
  f.host.setVisible(false);f.doc.version=6;
  await f.host.change(f.doc,[{rangeOffset:0,rangeLength:1,text:'A'}]);
  assert.equal(f.record.sourceVersion,1);assert.equal(f.client.calls.filter(x=>x.method==='document/flush').length,0);
  f.host.setVisible(true);f.host.scheduler.pause();assert.equal(f.host.scheduler.pending.size,1);
});
test('CHOICE passes only actual worker candidates; background ownership does not invoke a picker',async t=>{
  const client=new Client();let opens=0;
  const candidates=[{projectId:'pA',title:'A'},{projectId:'pB',title:'B'}];
  client.handle=async(method,fields)=>method==='document/open'&&!fields.projectId?{code:'CHOICE',result:{candidates}}:undefined;
  const host=new SessionHost({roots:[process.cwd()],client});host.on('failure',()=>{});t.after(()=>host.dispose());
  await assert.rejects(host.open(document('background.md')),e=>e.code==='CHOICE');
  const record=await host.show(document(),async values=>{opens++;assert.equal(values,candidates);return 'pB';});
  assert.equal(opens,1);assert.equal(record.projectId,'pB');
});
test('language/config waits for source ACK without rewriting editor source; same language is sent to persist choice',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());
  await f.host.language('en');
  assert.equal(f.client.calls.at(-1).method,'workspace/language');assert(f.record.hasSavedLanguage);assert.equal(f.doc.reads,1);
  await f.host.files([{uri:f.doc.uri.fsPath,version:7,kind:'changed'}]);
  assert.equal(f.client.calls.at(-1).method,'workspace/files');assert.equal(f.doc.reads,1);
});

test('explicit refresh reopens a rejected batch from current buffer without replaying the failed change',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());
  let reject=true;
  f.client.handle=async(method)=>method==='document/change'&&reject?{code:'E_REQUEST',message:'native endpoint rejected'}:undefined;
  f.doc.setText('latest accepted editor buffer');f.doc.version=30;
  await f.host.change(f.doc,[{rangeOffset:0,rangeLength:1,text:'L'}]);
  assert(f.record.desynchronized);assert.equal(f.doc.reads,1);
  reject=false;await f.host.flush(f.record.key,true);
  assert.equal(f.doc.reads,2,'only explicit resync captures the current complete buffer');
  assert.equal(f.client.calls.filter(x=>x.method==='document/change').length,1,'uncertain/failed change is never blindly replayed');
  const reopened=f.client.calls.filter(x=>x.method==='document/open').at(-1);
  assert.equal(reopened.fields.text,'latest accepted editor buffer');assert.notEqual(f.host.active,f.record);
  assert.equal(f.host.active.desynchronized,undefined);
  assert.equal(f.client.calls.at(-1).method,'resync','a reopened source must actually request a fresh display');
  assert.equal(f.client.calls.at(-1).fields.lastRenderRevision,-1);
});
test('terminal COMMITTED cannot stop busy before the matching latest DOM acknowledgement',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());const statuses=[];f.host.on('status',s=>statuses.push(s));
  let last;
  f.client.handle=async(method,fields,id)=>{
    if(method!=='document/flush')return;
    last=transaction(f.host,f.record,{requestId:id});f.client.emit('transaction',last);
    return {code:'COMMITTED',sourceVersion:f.record.sourceVersion,result:{renderRevision:0}};
  };
  await f.host.flush();await tick();assert.equal(statuses.at(-1).busy,true);
  assert(ack(f.host,last));assert.equal(statuses.at(-1).busy,false);
  f.doc.version=5;const pending=f.host.change(f.doc,[{rangeOffset:0,rangeLength:1,text:'A'}]);
  assert.equal(statuses.at(-1).busy,true,'typing starts busy before ACK and debounce');
  await pending;assert.equal(statuses.at(-1).busy,true);
});

test('media resync-needed uses its actual applied revision rather than a received-but-unapplied commit',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());
  const first=transaction(f.host,f.record);f.client.emit('transaction',first);await tick();ack(f.host,first);
  f.client.emit('transaction',transaction(f.host,f.record,{base:0,target:1,initialize:false}));await tick();
  await f.host.resync({view:f.host.view(),renderRevision:0,reason:'E_DOM_APPLY'});
  const request=f.client.calls.findLast(c=>c.method==='resync');assert(request);assert.equal(request.fields.lastRenderRevision,0);
  assert.equal(f.record.applied.renderRevision,0);assert.equal(f.record.receivedRevision,1);
});

test('old queued workspace work cannot cross a new worker epoch that reused workspace-1',async t=>{
  const f=await fixture();t.after(()=>f.host.dispose());
  const gate=deferred();f.host.control=gate.promise;
  const pending=f.host.files([{uri:f.doc.uri.fsPath,version:1,kind:'changed'}]);
  await tick();f.host.workerEpoch='worker-2';gate.resolve();
  await assert.rejects(pending,e=>e.code==='E_CANCELLED');
  assert.equal(f.client.calls.filter(c=>c.method==='workspace/files').length,0);
});
